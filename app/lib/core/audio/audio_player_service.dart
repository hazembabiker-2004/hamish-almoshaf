/// خدمة المشغل الواحد في «هامش المصحف».
///
/// نسخة واحدة لحالة واحدة في التطبيق كله: تشغيل من رابط مباشر أو
/// ملف محلي، إيقاف مؤقت واستئناف وإيقاف، موضع ومدة عبر بثوث،
/// سرعة تشغيل، وانتقال تلقائي للمقطع التالي عبر رد نداء يقرره
/// المستدعي (سورة بعد سورة أو آية بعد آية).
///
/// مقطع الآية المقصوص (`clipStart/clipEnd`) يبدأ من بدايته داخل
/// ملف السورة ويقف عند نهايته كأنه انتهى، وموضع الحالة ومدتها
/// ونقلها كلها داخل المقطع وحده؛ المحرك الأصلي ينفذ القص
/// بمواضع مطلقة داخل الملف، وهذه الخدمة تترجم بينهما وتفرض
/// النهاية أيضاً إن تجاوزها حدث من المنصة.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_platform.dart';
import 'package:hamish_almushaf/core/audio/method_channel_audio_platform.dart';

/// يقرر المقطع التالي بعد انتهاء [finished]، أو يعيد `null`
/// لينتهي التشغيل عند هذا المقطع. قد يكون غير متزامن إن احتاج
/// جلب رابط المقطع التالي أو فحص ملفه المحفوظ.
typedef NextTrackProvider = FutureOr<AudioTrack?> Function(AudioTrack finished);

/// المشغل الواحد؛ احصل عليه من [AudioPlayerService.instance].
final class AudioPlayerService {
  AudioPlayerService._(this._platform) {
    _subscription = _platform.events.listen(
      _onEngineEvent,
      onError: _onEngineStreamError,
    );
  }

  /// نسخة الاختبار بمنصة محاكاة، لا تستعمل في التطبيق.
  @visibleForTesting
  AudioPlayerService.withPlatform(AudioEnginePlatform platform)
      : this._(platform);

  static AudioPlayerService? _instance;

  /// النسخة الوحيدة في التطبيق، تنشأ عند أول استعمال.
  static AudioPlayerService get instance {
    return _instance ??= AudioPlayerService._(
      MethodChannelAudioEnginePlatform(),
    );
  }

  /// أدنى سرعة تشغيل مسموحة.
  static const double minSpeed = 0.5;

  /// أعلى سرعة تشغيل مسموحة.
  static const double maxSpeed = 2;

  final AudioEnginePlatform _platform;
  final StreamController<PlayerSnapshot> _states =
      StreamController<PlayerSnapshot>.broadcast();
  late final StreamSubscription<EngineEvent> _subscription;

  PlaybackStatus _status = PlaybackStatus.idle;
  AudioTrack? _track;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _speed = 1;
  String? _errorMessage;
  NextTrackProvider? _nextTrackProvider;
  bool _advancing = false;

  /// انتهى المقطع الحالي وعولج انتهاؤه، فلا يعالج حدث انتهاء
  /// ثانٍ متأخر من المنصة فيتخطى مقطعاً. يصفّر عند تشغيل جديد
  /// أو استئناف بعد انتهاء أو نقل لما قبل النهاية.
  bool _completionHandled = false;
  bool _disposed = false;

  /// لقطة الحالة الحالية فوراً، دون انتظار البث.
  PlayerSnapshot get snapshot {
    return PlayerSnapshot(
      status: _status,
      track: _track,
      position: _position,
      duration: _duration,
      speed: _speed,
      errorMessage: _errorMessage,
    );
  }

  /// بث الحالة الكاملة؛ كل مستمع جديد يتلقى اللقطة الحالية أولاً
  /// ثم كل تغيير بعدها.
  Stream<PlayerSnapshot> get stateStream {
    late StreamController<PlayerSnapshot> controller;
    StreamSubscription<PlayerSnapshot>? subscription;
    controller = StreamController<PlayerSnapshot>(
      onListen: () {
        controller.add(snapshot);
        subscription = _states.stream.listen(
          controller.add,
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await subscription?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  /// بث موضع التشغيل وحده، للشريط الزمني.
  Stream<Duration> get positionStream {
    return stateStream.map((PlayerSnapshot state) => state.position).distinct();
  }

  /// بث مدة المقطع وحدها.
  Stream<Duration> get durationStream {
    return stateStream.map((PlayerSnapshot state) => state.duration).distinct();
  }

  /// هل الصوت يعمل الآن؟
  bool get isPlaying => _status == PlaybackStatus.playing;

  /// المقطع الحالي إن وجد.
  AudioTrack? get currentTrack => _track;

  void _emit() {
    if (!_disposed && !_states.isClosed) {
      _states.add(snapshot);
    }
  }

  void _setError(Object error) {
    _status = PlaybackStatus.error;
    _errorMessage = error is AudioException
        ? error.message
        : 'تعذّر تشغيل التلاوة، حاول مرة أخرى.';
    _emit();
  }

  /// يحمّل [track] ويبدأ تشغيله فور جاهزيته، مستبدلاً أي مقطع
  /// سابق. عند انتهائه يسأل [nextTrackProvider] عن التالي فيشغّله
  /// تلقائياً بنفس الرد، حتى يعيد `null`.
  ///
  /// يرمي [AudioException] إن تعذّر التحميل أو البدء، وتظهر
  /// الحالة نفسها في [stateStream] أيضاً.
  Future<void> playTrack(
    AudioTrack track, {
    NextTrackProvider? nextTrackProvider,
  }) async {
    _validateClip(track);
    _track = track;
    _nextTrackProvider = nextTrackProvider;
    _completionHandled = false;
    _status = PlaybackStatus.loading;
    _position = Duration.zero;
    _duration = track.clipDuration ?? Duration.zero;
    _errorMessage = null;
    _emit();
    try {
      await _platform.load(track);
      if (_speed != 1) {
        await _platform.setSpeed(_speed);
      }
      await _platform.play();
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
  }

  /// يوقف الصوت مؤقتاً في موضعه إن كان يعمل أو يحمّل.
  Future<void> pause() async {
    if (_status != PlaybackStatus.playing &&
        _status != PlaybackStatus.loading) {
      return;
    }
    try {
      await _platform.pause();
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
  }

  /// يستأنف الصوت من موضعه؛ بعد انتهاء المقطع يعيد تشغيله من
  /// أوله (بداية القص لآية حية)، وبعد الإيقاف يبدأ من أوله أيضاً.
  Future<void> resume() async {
    if (_track == null || _status == PlaybackStatus.playing) {
      return;
    }
    try {
      if (_status == PlaybackStatus.completed) {
        _completionHandled = false;
        await _platform.seek(_track?.clipStart ?? Duration.zero);
        _position = Duration.zero;
      }
      _status = PlaybackStatus.loading;
      _errorMessage = null;
      _emit();
      await _platform.play();
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
  }

  /// زر واحد للتشغيل والإيقاف المؤقت بحسب الحالة الحالية.
  Future<void> togglePlayPause() async {
    if (isPlaying || _status == PlaybackStatus.loading) {
      await pause();
    } else {
      await resume();
    }
  }

  /// يوقف الصوت ويعود لأول المقطع، ويلغي الانتقال التلقائي
  /// المضبوط للمقطع الحالي. يبقى المقطع معروفاً للشاشة.
  Future<void> stop() async {
    _nextTrackProvider = null;
    try {
      await _platform.stop();
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
    _status = PlaybackStatus.idle;
    _position = Duration.zero;
    _errorMessage = null;
    _emit();
  }

  /// ينقل موضع التشغيل داخل المقطع الحالي، مقيّداً بحدود المدة
  /// إن عرفت. لمقطع مقصوص الموضع داخل الآية وحدها، ويترجم
  /// لموضع مطلق داخل ملف السورة قبل إرساله للمنصة.
  Future<void> seek(Duration position) async {
    Duration target = position < Duration.zero ? Duration.zero : position;
    if (_duration > Duration.zero && target > _duration) {
      target = _duration;
    }
    try {
      await _platform.seek((_track?.clipStart ?? Duration.zero) + target);
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
    _position = target;
    if (_duration == Duration.zero || target < _duration) {
      _completionHandled = false;
    }
    _emit();
  }

  /// يضبط سرعة التشغيل بين [minSpeed] و[maxSpeed]، وتبقى مطبقة
  /// على المقاطع التالية حتى تغيّر.
  Future<void> setSpeed(double speed) async {
    if (speed < minSpeed || speed > maxSpeed) {
      throw ArgumentError.value(
        speed,
        'speed',
        'سرعة التشغيل بين $minSpeed و$maxSpeed',
      );
    }
    _speed = speed;
    _emit();
    if (_track != null) {
      try {
        await _platform.setSpeed(speed);
      } on Object catch (error) {
        _setError(error);
        rethrow;
      }
    }
  }

  /// قص صالح أو لا قص أصلاً؛ نصف قص أو نهاية قبل بداية خطأ
  /// برمجي يرمى قبل تحميل أي صوت فلا يشغّل ملف كامل ادعاء آية.
  static void _validateClip(AudioTrack track) {
    final Duration? start = track.clipStart;
    final Duration? end = track.clipEnd;
    if ((start == null) != (end == null)) {
      throw ArgumentError(
        'clipStart وclipEnd يضبطان معاً أو يغيبان معاً',
      );
    }
    if (start != null && (start < Duration.zero || end! <= start)) {
      throw ArgumentError('نهاية المقطع المقصوص يجب أن تكون بعد بدايته');
    }
  }

  /// موضع المنصة المطلق داخل الملف مترجماً داخل المقطع المقصوص،
  /// أو كما هو لملف يشغّل كله.
  Duration _relativePosition(Duration absolute) {
    final AudioTrack? track = _track;
    if (track == null || !track.hasClip) {
      return absolute;
    }
    final Duration relative = absolute - track.clipStart!;
    if (relative < Duration.zero) {
      return Duration.zero;
    }
    final Duration length = track.clipDuration!;
    return relative > length ? length : relative;
  }

  void _onEngineEvent(EngineEvent event) {
    switch (event) {
      case EngineStateEvent():
        // بعد إيقاف صريح لا تقبل أحداث متأخرة من مقطع سابق.
        if (_status == PlaybackStatus.idle && _position == Duration.zero) {
          return;
        }
        final AudioTrack? track = _track;
        // فرض نهاية القص هنا أيضاً: حدث موضع بلغ النهاية وهو
        // يعمل يعني انتهت الآية ولو تأخر حدث انتهاء المنصة،
        // فيوقف الصوت ولا يتسرب لما بعد الآية.
        if (track != null &&
            track.hasClip &&
            event.status == PlaybackStatus.playing &&
            event.position >= track.clipEnd!) {
          if (_completionHandled) {
            return;
          }
          _completionHandled = true;
          _position = track.clipDuration!;
          _duration = track.clipDuration!;
          unawaited(_platform.pause().catchError((Object _) {}));
          unawaited(_advanceAfterCompletion());
          return;
        }
        _status = event.status;
        _position = _relativePosition(event.position);
        if (track != null && track.hasClip) {
          _duration = track.clipDuration!;
        } else if (event.duration > Duration.zero) {
          _duration = event.duration;
        }
        if (event.status != PlaybackStatus.error) {
          _errorMessage = null;
        }
        _emit();
      case EngineCompletedEvent():
        if (_status == PlaybackStatus.idle || _completionHandled) {
          return;
        }
        _completionHandled = true;
        _position = _relativePosition(event.position);
        final AudioTrack? track = _track;
        if (track != null && track.hasClip) {
          _duration = track.clipDuration!;
          _position = _duration;
        } else if (event.duration > Duration.zero) {
          _duration = event.duration;
        }
        unawaited(_advanceAfterCompletion());
      case EngineErrorEvent():
        _status = PlaybackStatus.error;
        _errorMessage = event.message;
        _emit();
    }
  }

  void _onEngineStreamError(Object error) {
    _setError(error);
  }

  Future<void> _advanceAfterCompletion() async {
    if (_advancing) {
      return;
    }
    final AudioTrack? finished = _track;
    final NextTrackProvider? provider = _nextTrackProvider;
    if (finished == null || provider == null) {
      _status = PlaybackStatus.completed;
      _emit();
      return;
    }
    _advancing = true;
    _status = PlaybackStatus.loading;
    _emit();
    try {
      final AudioTrack? next = await provider(finished);
      // إن أوقف المستخدم أثناء انتظار الرد فلا انتقال بعدها.
      if (_nextTrackProvider == null) {
        _status = PlaybackStatus.completed;
        _emit();
        return;
      }
      if (next == null) {
        _status = PlaybackStatus.completed;
        _position = _duration;
        _emit();
        return;
      }
      await playTrack(next, nextTrackProvider: provider);
    } on Object catch (error) {
      _setError(error);
    } finally {
      _advancing = false;
    }
  }

  /// يحرر المنصة والبثوث؛ للاختبارات وإغلاق التطبيق فقط، فالنسخة
  /// الوحيدة تعيش عمر التطبيق عادة.
  Future<void> dispose() async {
    _disposed = true;
    await _subscription.cancel();
    try {
      await _platform.dispose();
    } on Object {
      // التحرير لا يرمي أبداً، حتى إن غابت المنصة أصلاً.
    }
    await _states.close();
    if (identical(_instance, this)) {
      _instance = null;
    }
  }
}
