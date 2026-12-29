/// خدمة المشغل الواحد في «هامش المصحف».
///
/// نسخة واحدة لحالة واحدة في التطبيق كله وفي الخلفية معاً:
/// تشغيل من رابط مباشر أو ملف محلي، إيقاف مؤقت واستئناف
/// وإيقاف، موضع ومدة عبر بثوث، سرعة تشغيل، وانتقال للمقطع
/// التالي والسابق عبر قائمة كاملة أو ردّي نداء يقررهما
/// المستدعي (سورة بعد سورة أو آية بعد آية). الأصلي خدمة
/// أمامية بإشعار تحكم، فالصوت يعمل داخل التطبيق وعند الخروج
/// منه، وانتقاله من الإشعار يتبنّى هنا فلا حالتين أبداً.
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

/// يقرر المقطع السابق قبل [current]، أو يعيد `null` إن لم
/// يوجد سابق. بلا رد نداء يرجع زر السابق إلى آخر ما شغّل في
/// هذه الجلسة من سجل الخدمة، ثم إلى أول المقطع الحالي.
typedef PreviousTrackProvider = FutureOr<AudioTrack?> Function(
  AudioTrack current,
);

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
  PreviousTrackProvider? _previousTrackProvider;

  /// قائمة تشغيل كاملة أرسلت للأصلي إن أعطاها المستدعي،
  /// وموضع الحالي فيها؛ بها ينتقل الأصلي وحده في الخلفية.
  List<AudioTrack>? _queue;
  int _queueIndex = -1;

  /// آخر ما شغّل قبل الحالي في هذه الجلسة، أحدثه آخراً؛
  /// منه يرجع زر السابق إن لم يعط المستدعي رد نداء سابق.
  final List<AudioTrack> _history = <AudioTrack>[];

  /// جارا الحالي المحلولان مسبقاً والمرسلان للأصلي، ليعرف
  /// زر التالي والسابق في الإشعار قبل ضغطهما ولو أغلق التطبيق.
  AudioTrack? _resolvedNext;
  AudioTrack? _resolvedPrevious;
  bool _advancing = false;
  int _nativeQueueIndex = -1;
  int _nativeQueueLength = 0;
  Duration _bufferedPosition = Duration.zero;
  bool? _nativeHasNext;
  bool? _nativeHasPrevious;

  /// انتهى المقطع الحالي وعولج انتهاؤه، فلا يعالج حدث انتهاء
  /// ثانٍ متأخر من المنصة فيتخطى مقطعاً. يصفّر عند تشغيل جديد
  /// أو استئناف بعد انتهاء أو نقل لما قبل النهاية.
  bool _completionHandled = false;

  /// أوقف المستخدم صراحة، فلا تقبل أحداث متأخرة بعده حتى
  /// تشغيل جديد. بلا هذا العلم كان حارس الخمول يبتلع حالة
  /// صوت جارٍ في الخلفية عند إعادة فتح التطبيق فتظهر الواجهة
  /// صامتة والصوت يعمل.
  bool _explicitlyStopped = false;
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
      hasNext: hasNext,
      hasPrevious: hasPrevious,
      queueIndex: _queue == null ? _nativeQueueIndex : _queueIndex,
      queueLength: _queue?.length ?? _nativeQueueLength,
      bufferedPosition: _bufferedPosition,
    );
  }

  /// هل يوجد تالٍ معروف: في القائمة، أو حلّ مسبقاً، أو رد
  /// نداء التالي مضبوط فيحله عند الحاجة؟
  bool get hasNext {
    final List<AudioTrack>? queue = _queue;
    if (queue != null) {
      return _queueIndex >= 0 && _queueIndex + 1 < queue.length;
    }
    return _resolvedNext != null ||
        _nextTrackProvider != null ||
        (_nativeHasNext ?? false);
  }

  /// هل يوجد سابق معروف: في القائمة، أو حلّ مسبقاً، أو رد
  /// نداء السابق، أو سجل ما شغّل في هذه الجلسة؟
  bool get hasPrevious {
    final List<AudioTrack>? queue = _queue;
    if (queue != null) {
      return _queueIndex > 0;
    }
    return _resolvedPrevious != null ||
        _previousTrackProvider != null ||
        _history.isNotEmpty ||
        (_nativeHasPrevious ?? false);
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
  /// سابق، في التطبيق وفي الخلفية بحالة واحدة.
  ///
  /// التالي والسابق بثلاث طرق بترتيب قوتها: [queue] قائمة
  /// كاملة يعرفها الأصلي فينتقل فيها وحده ولو أغلق التطبيق،
  /// أو [nextTrackProvider] و[previousTrackProvider] تحل
  /// الخدمة جاري الحالي منهما مسبقاً وترسلهما للأصلي فيعمل
  /// زرا الإشعار قبل أي ضغط، والسابق بلا رد نداء من سجل ما
  /// شغّل في هذه الجلسة. عند انتهاء المقطع ينتقل الأصلي
  /// لتاليه المعروف، فإن لم يعرف سألت الخدمة رد النداء.
  ///
  /// يرمي [AudioException] إن تعذّر التحميل أو البدء، وتظهر
  /// الحالة نفسها في [stateStream] أيضاً.
  Future<void> playTrack(
    AudioTrack track, {
    NextTrackProvider? nextTrackProvider,
    PreviousTrackProvider? previousTrackProvider,
    List<AudioTrack>? queue,
  }) async {
    _validateClip(track);
    final AudioTrack? before = _track;
    if (before != null && before.id != track.id) {
      _history.removeWhere((AudioTrack item) => item.id == track.id);
      _history.add(before);
      if (_history.length > 50) {
        _history.removeAt(0);
      }
    }
    _track = track;
    _nextTrackProvider = nextTrackProvider;
    _previousTrackProvider = previousTrackProvider;
    _resolvedNext = null;
    _resolvedPrevious = null;
    _bufferedPosition = Duration.zero;
    _nativeHasNext = null;
    _nativeHasPrevious = null;
    _queue = queue == null ? null : List<AudioTrack>.unmodifiable(queue);
    _queueIndex = queue?.indexWhere(
          (AudioTrack item) => item.id == track.id,
        ) ??
        -1;
    if (queue != null && _queueIndex < 0) {
      _queue = null;
    }
    _completionHandled = false;
    _explicitlyStopped = false;
    _status = PlaybackStatus.loading;
    _position = Duration.zero;
    _duration = track.clipDuration ?? Duration.zero;
    _errorMessage = null;
    _emit();
    try {
      final AudioEnginePlatform platform = _platform;
      if (_queue != null && platform is QueueAudioEnginePlatform) {
        await platform.setQueue(_queue!, _queueIndex, autoplay: true);
      } else {
        await platform.load(track);
        if (_speed != 1) {
          await platform.setSpeed(_speed);
        }
        await platform.play();
      }
      if (_speed != 1 && _queue != null) {
        await platform.setSpeed(_speed);
      }
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
    unawaited(_pushQueueContext(track));
  }

  /// يحل جاري [track] من ردّي النداء والسجل ويرسلهما للأصلي،
  /// فلا ينتظر زر التالي أو السابق في الإشعار حلاً وقت ضغطه
  /// ولا يموت بموات واجهة التطبيق. فشل الحل لا يوقف الصوت؛
  /// يبقى انتقال الخدمة عند الانتهاء أو طلب التحكم احتياطاً.
  Future<void> _pushQueueContext(AudioTrack track) async {
    // الحل المسبق لخدمة الأصلي وقائمته وحدهما؛ منصة بلا
    // قائمة لا تستدعي رد النداء قبل انتهاء المقطع أصلاً.
    if (_queue != null || _platform is! QueueAudioEnginePlatform) {
      return;
    }
    AudioTrack? next;
    AudioTrack? previous;
    try {
      next = await _nextTrackProvider?.call(track);
    } on Object {
      next = null;
    }
    try {
      previous = await _previousTrackProvider?.call(track);
    } on Object {
      previous = null;
    }
    previous ??= _history.isEmpty ? null : _history.last;
    if (previous?.id == track.id) {
      previous = null;
    }
    if (next?.id == track.id) {
      next = null;
    }
    // إن تغير الحالي أثناء الحل فلا جاران لمقطع لم يعد يعمل.
    if (_track?.id != track.id) {
      return;
    }
    _resolvedNext = next;
    _resolvedPrevious = previous;
    _emit();
    final AudioEnginePlatform platform = _platform;
    if (platform is QueueAudioEnginePlatform) {
      try {
        await platform.setQueueContext(
          currentId: track.id,
          previous: previous,
          next: next,
        );
      } on Object {
        // الأصلي بلا قائمة الآن؛ انتقال الخدمة يبقى احتياطاً.
      }
    }
  }

  /// المقطع التالي: من قائمة الأصلي أو جاره المحلول إن عرف،
  /// وإلا من رد نداء التالي. بلا تالٍ لا شيء يحدث.
  Future<void> next() async {
    final AudioEnginePlatform platform = _platform;
    if (platform is QueueAudioEnginePlatform &&
        (_queue != null || _resolvedNext != null)) {
      try {
        await platform.next();
        return;
      } on Object catch (error) {
        _setError(error);
        rethrow;
      }
    }
    await _advanceViaProvider();
  }

  /// المقطع السابق: من قائمة الأصلي أو جاره المحلول، وإلا
  /// من رد نداء السابق أو سجل الجلسة، وإلا أول المقطع الحالي.
  Future<void> previous() async {
    final AudioEnginePlatform platform = _platform;
    if (platform is QueueAudioEnginePlatform &&
        (_queue != null || _resolvedPrevious != null)) {
      try {
        await platform.previous();
        return;
      } on Object catch (error) {
        _setError(error);
        rethrow;
      }
    }
    await _goPrevious();
  }

  Future<void> _advanceViaProvider() async {
    final AudioTrack? current = _track;
    final NextTrackProvider? provider = _nextTrackProvider;
    if (current == null || provider == null || _advancing) {
      return;
    }
    _advancing = true;
    try {
      final AudioTrack? next = _resolvedNext ?? await provider(current);
      if (next != null && _track?.id == current.id) {
        await playTrack(
          next,
          nextTrackProvider: provider,
          previousTrackProvider: _previousTrackProvider,
        );
      }
    } on Object catch (error) {
      _setError(error);
    } finally {
      _advancing = false;
    }
  }

  Future<void> _goPrevious() async {
    final AudioTrack? current = _track;
    if (current == null) {
      return;
    }
    // تجاوز أول المقطع بثوانٍ: السابق يعني إعادته من أوله،
    // كما في كل مشغل، لا قفزاً لمقطع قبله.
    if (_position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      if (_status == PlaybackStatus.paused ||
          _status == PlaybackStatus.completed) {
        await resume();
      }
      return;
    }
    AudioTrack? previous;
    try {
      previous = await _previousTrackProvider?.call(current);
    } on Object {
      previous = null;
    }
    if (previous == null && _history.isNotEmpty) {
      previous = _history.removeLast();
    }
    if (previous == null || previous.id == current.id) {
      await seek(Duration.zero);
      return;
    }
    await playTrack(
      previous,
      nextTrackProvider: _nextTrackProvider,
      previousTrackProvider: _previousTrackProvider,
    );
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
    _explicitlyStopped = false;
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
    _explicitlyStopped = true;
    _nextTrackProvider = null;
    _previousTrackProvider = null;
    _queue = null;
    _queueIndex = -1;
    _resolvedNext = null;
    _resolvedPrevious = null;
    _history.clear();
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

  /// تبنّي مقطع انتقل إليه الأصلي وحده من إشعار التحكم أو
  /// سماعة الرأس أو انتهاء سابقه: تصير حالة الخدمة والشاشات
  /// هي حالة الخلفية نفسها، ويحل جارا الجديد ويرسلان للأصلي.
  void _adoptNativeTrack(AudioTrack adopted) {
    final AudioTrack? before = _track;
    if (before != null && before.id != adopted.id) {
      if (_history.isNotEmpty && _history.last.id == adopted.id) {
        _history.removeLast();
      } else {
        _history.removeWhere((AudioTrack item) => item.id == adopted.id);
        _history.add(before);
      }
    }
    _track = adopted;
    _completionHandled = false;
    _resolvedNext = null;
    _resolvedPrevious = null;
    final List<AudioTrack>? queue = _queue;
    if (queue != null) {
      _queueIndex = queue.indexWhere(
        (AudioTrack item) => item.id == adopted.id,
      );
    }
    unawaited(_pushQueueContext(adopted));
  }

  void _onEngineEvent(EngineEvent event) {
    switch (event) {
      case EngineCommandEvent():
        // زر تالٍ أو سابق في الإشعار بلا مقطع معروف عند
        // الأصلي: تحله الخدمة من رد النداء أو السجل.
        if (event.command == 'next') {
          unawaited(_advanceViaProvider());
        } else if (event.command == 'previous') {
          unawaited(_goPrevious());
        }
      case EngineStateEvent():
        final AudioTrack? nativeTrack = event.track;
        if (nativeTrack != null && nativeTrack.id != _track?.id) {
          _adoptNativeTrack(nativeTrack);
        }
        // بعد إيقاف صريح لا تقبل أحداث متأخرة من مقطع سابق،
        // أما صوت الخلفية الجاري عند إعادة فتح التطبيق فيتبنى
        // كما هو فلا تظهر الواجهة صامتة والصوت يعمل.
        if (_explicitlyStopped && event.status != PlaybackStatus.idle) {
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
        _speed = event.speed.clamp(minSpeed, maxSpeed);
        _nativeQueueIndex = event.queueIndex;
        _nativeQueueLength = event.queueLength;
        _nativeHasNext = event.hasNext;
        _nativeHasPrevious = event.hasPrevious;
        _bufferedPosition = _relativePosition(event.bufferedPosition);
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
        if (_explicitlyStopped ||
            _status == PlaybackStatus.idle ||
            _completionHandled) {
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
      // التالي المحلول مسبقاً لإشعار التحكم هو نفسه تالي
      // الانتهاء، فلا يستدعى رد النداء مرتين لمقطع واحد.
      final AudioTrack? next = _resolvedNext ?? await provider(finished);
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
      await playTrack(
        next,
        nextTrackProvider: provider,
        previousTrackProvider: _previousTrackProvider,
      );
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
