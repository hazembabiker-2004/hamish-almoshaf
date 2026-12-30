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
import 'package:hamish_almushaf/core/audio/archive_fallback.dart';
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
  AudioPlayerService._(
    this._platform, {
    ArchiveMetadataFetcher archiveFetcher = fetchArchiveMetadata,
    Duration archiveRetryDelay = const Duration(milliseconds: 800),
  })  : _archiveFetcher = archiveFetcher,
        _archiveRetryDelay = archiveRetryDelay {
    _subscription = _platform.events.listen(
      _onEngineEvent,
      onError: _onEngineStreamError,
    );
  }

  /// نسخة الاختبار بمنصة محاكاة، لا تستعمل في التطبيق.
  @visibleForTesting
  AudioPlayerService.withPlatform(
    AudioEnginePlatform platform, {
    ArchiveMetadataFetcher archiveFetcher = fetchArchiveMetadata,
    Duration archiveRetryDelay = const Duration(milliseconds: 800),
  }) : this._(
          platform,
          archiveFetcher: archiveFetcher,
          archiveRetryDelay: archiveRetryDelay,
        );

  static AudioPlayerService? _instance;

  /// النسخة الوحيدة في التطبيق، تنشأ عند أول استعمال.
  static AudioPlayerService get instance {
    return _instance ??= AudioPlayerService._(
      MethodChannelAudioEnginePlatform(),
    );
  }

  /// يلغي اشتراك النسخة الوحيدة ومؤقتات قناتها ويصفّرها،
  /// للاختبارات وحدها حتى لا تعيش مؤقتات إعادة الاستماع
  /// والاستطلاع بعد انتهاء شجرة الودجت. لا يستعمل في
  /// التطبيق: المشغل يعيش عمر التطبيق كله قصداً.
  @visibleForTesting
  static Future<void> resetForTesting() async {
    final AudioPlayerService? current = _instance;
    _instance = null;
    await current?._subscription.cancel();
    await current?._states.close();
  }

  /// أدنى سرعة تشغيل مسموحة.
  static const double minSpeed = 0.5;

  /// أعلى سرعة تشغيل مسموحة.
  static const double maxSpeed = 2;

  final AudioEnginePlatform _platform;
  final ArchiveMetadataFetcher _archiveFetcher;
  final Duration _archiveRetryDelay;

  /// محاولات بديل archive.org للمقطع الحالي وروابطها
  /// المجربة: شكل الرابط الآخر ثم خادم البيانات الحالي،
  /// سقفها محاولتان فلا حلقة، وتصفّر بتشغيل مقطع جديد.
  String? _archiveRetryTrackId;
  final Set<String> _archiveTriedUrls = <String>{};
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

  /// استئنافات بعد حدث انتهاء مبكر في المقطع الحالي:
  /// انتهاء يصل وموضعه قبل نهاية الآية بمهلة واضحة لا
  /// يكملها ولا ينقل لتاليتها (شكوى حازم: حاج علي يقطع
  /// ولا يكمل) بل يستأنف الصوت من موضعه، بسقف فلا حلقة
  /// إن كان الملف نفسه ناقصاً فعلاً. يصفّر بتشغيل جديد.
  int _prematureCompletionResumes = 0;

  /// أوقف المستخدم صراحة، فلا تقبل أحداث متأخرة بعده حتى
  /// تشغيل جديد. بلا هذا العلم كان حارس الخمول يبتلع حالة
  /// صوت جارٍ في الخلفية عند إعادة فتح التطبيق فتظهر الواجهة
  /// صامتة والصوت يعمل.
  bool _explicitlyStopped = false;
  bool _disposed = false;
  bool _buffering = false;

  /// حلّ جارا الحالي من ردّي النداء واكتمل؛ بعده غياب التالي
  /// أو السابق حقيقة معروفة لا انتظار حل، فلا يفعّل زر لا
  /// يفعل شيئاً (آية الدرس بلا تالٍ مثلاً).
  bool _contextResolved = false;

  /// مقطع طلب تشغيله ولم يقرّ الأصلي بحالته بعد؛ أحداث مقطع
  /// سابق متأخرة في الطريق لا تتبنى فوقه ولا تنهيه ولا تخطئه.
  String? _pendingTrackId;

  /// نية التشغيل الأخيرة: إيقاف مؤقت أو كامل أثناء تحميل مقطع
  /// يلغي بدء صوته عند جاهزيته، وتشغيل جديد يلغي ما قبله.
  int _intent = 0;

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
      buffering: _buffering,
    );
  }

  /// هل يوجد تالٍ معروف: في القائمة، أو حلّ مسبقاً، أو رد
  /// نداء التالي مضبوط فيحله عند الحاجة؟
  bool get hasNext {
    final List<AudioTrack>? queue = _queue;
    if (queue != null) {
      return _queueIndex >= 0 && _queueIndex + 1 < queue.length;
    }
    if (_contextResolved) {
      return _resolvedNext != null;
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
    if (_contextResolved) {
      return _resolvedPrevious != null;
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
    _buffering = false;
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
    if (track.id != _archiveRetryTrackId) {
      _archiveRetryTrackId = track.id;
      _archiveTriedUrls.clear();
    }
    _archiveTriedUrls.add(track.uri);
    final int intent = ++_intent;
    _pendingTrackId = track.id;
    _contextResolved = false;
    _buffering = false;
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
    _prematureCompletionResumes = 0;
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
        // أوقف المستخدم أثناء التحميل: لا يبدأ الصوت عند
        // جاهزيته رغم ضغطه الإيقاف، وتبقى الحالة موقوفة.
        if (intent != _intent) {
          if (_track?.id == track.id && _status == PlaybackStatus.loading) {
            _status = PlaybackStatus.paused;
            _emit();
          }
          return;
        }
        await platform.play();
      }
      if (intent != _intent) {
        return;
      }
      if (_speed != 1 && _queue != null) {
        await platform.setSpeed(_speed);
      }
    } on Object catch (error) {
      // خطأ مقطع استبدل أثناء تحميله لا يخطئ المقطع الجديد.
      if (intent != _intent || _track?.id != track.id) {
        return;
      }
      _pendingTrackId = null;
      _setError(error);
      rethrow;
    }
    if (intent == _intent) {
      unawaited(_pushQueueContext(track));
    }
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
    _contextResolved = true;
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

  /// يربط ردّي التالي والسابق بمقطع يعمل أصلاً بلا مقاطعته،
  /// لمقطع استعيد بعد إغلاق التطبيق أو بدأ من إشعار التحكم
  /// فلا ردّا نداء له في هذه الجلسة. يحل جاريه ويرسلهما
  /// للأصلي فيعمل الانتقال التلقائي وزرا الإشعار بعد أول
  /// انتقال أيضاً، لا خطوة واحدة من قائمة مستعادة وحدها.
  /// لا شيء إن كان الردان مضبوطين أو لا مقطع أو أوقف صراحة.
  void attachTrackProviders({
    NextTrackProvider? nextTrackProvider,
    PreviousTrackProvider? previousTrackProvider,
  }) {
    final AudioTrack? track = _track;
    if (track == null ||
        _explicitlyStopped ||
        _status == PlaybackStatus.idle ||
        _nextTrackProvider != null ||
        _previousTrackProvider != null) {
      return;
    }
    _nextTrackProvider = nextTrackProvider;
    _previousTrackProvider = previousTrackProvider;
    unawaited(_pushQueueContext(track));
  }

  /// المقطع التالي: من قائمة الأصلي أو جاره المحلول إن عرف،
  /// وإلا من رد نداء التالي. بلا تالٍ لا شيء يحدث.
  Future<void> next() async {
    final AudioEnginePlatform platform = _platform;
    if (platform is QueueAudioEnginePlatform &&
        (_queue != null ||
            _resolvedNext != null ||
            (!_contextResolved && (_nativeHasNext ?? false)))) {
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
        (_queue != null ||
            _resolvedPrevious != null ||
            (!_contextResolved && (_nativeHasPrevious ?? false)))) {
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
    final int intent = _intent;
    try {
      final AudioTrack? next = _resolvedNext ?? await provider(current);
      if (next != null && _track?.id == current.id && intent == _intent) {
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
    // يلغي بدء صوت مقطع ما زال يحمّل في playTrack، فلا يبدأ
    // بعد ضغط الإيقاف ولو اكتمل تحميله بعدها بلحظة.
    final int intent = ++_intent;
    try {
      await _platform.pause();
    } on Object catch (error) {
      _setError(error);
      rethrow;
    }
    // أمر أحدث (تشغيل مقطع جديد) تجاوز هذا الإيقاف أثناء
    // انتظاره القناة: لا تقلب حالته موقوفة وصوته يعمل.
    if (intent != _intent) {
      return;
    }
    if (_status == PlaybackStatus.playing ||
        _status == PlaybackStatus.loading) {
      _status = PlaybackStatus.paused;
      _buffering = false;
      _emit();
    }
  }

  /// يستأنف الصوت من موضعه؛ بعد انتهاء المقطع يعيد تشغيله من
  /// أوله (بداية القص لآية حية)، وبعد الإيقاف يبدأ من أوله أيضاً.
  Future<void> resume() async {
    final AudioTrack? track = _track;
    if (track == null || _status == PlaybackStatus.playing) {
      return;
    }
    // بعد إيقاف كامل أغلق الأصلي قائمته وإشعاره، وبعد خطأ لا
    // يستأنف محركه؛ يعاد تحميل المقطع نفسه بردّي ندائه إن
    // بقيا، فزر الاستئناف أو إعادة المحاولة يعمل فعلاً.
    if (_explicitlyStopped || _status == PlaybackStatus.error) {
      _explicitlyStopped = false;
      await playTrack(
        track,
        nextTrackProvider: _nextTrackProvider,
        previousTrackProvider: _previousTrackProvider,
      );
      return;
    }
    _intent++;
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

  /// يوقف الصوت ويغلق المشغل في كل مكان معاً (الشاشات وإشعار
  /// التحكم وشاشة القفل والجلسة المحفوظة)، ويلغي الانتقال
  /// التلقائي المضبوط. يبقى المقطع معروفاً للخدمة وحدها
  /// ليعاد تحميله إن طلب الاستئناف بعدها.
  Future<void> stop() async {
    _intent++;
    _explicitlyStopped = true;
    _pendingTrackId = null;
    _contextResolved = false;
    _buffering = false;
    _nativeHasNext = false;
    _nativeHasPrevious = false;
    _nextTrackProvider = null;
    _previousTrackProvider = null;
    _queue = null;
    _queueIndex = -1;
    _resolvedNext = null;
    _resolvedPrevious = null;
    _history.clear();
    Object? failure;
    try {
      await _platform.stop();
    } on Object catch (error) {
      failure = error;
    }
    // ولو تعذر الإغلاق على الأصلي لا تبقى الواجهة تدعي تشغيلاً
    // لا يسمعه المستخدم؛ الخطأ يرمى بعد إخلاء الحالة.
    _status = PlaybackStatus.idle;
    _position = Duration.zero;
    _errorMessage = null;
    _emit();
    if (failure != null) {
      Error.throwWithStackTrace(failure, StackTrace.current);
    }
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
      if (_status == PlaybackStatus.completed) {
        _status = PlaybackStatus.paused;
      }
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
    _buffering = false;
    _contextResolved = false;
    _resolvedNext = null;
    _resolvedPrevious = null;
    final List<AudioTrack>? queue = _queue;
    if (queue != null) {
      _queueIndex = queue.indexWhere(
        (AudioTrack item) => item.id == adopted.id,
      );
    }
    // بلا ردّي نداء في هذه الجلسة (استعادة بعد إغلاق) قائمة
    // الأصلي المستعادة هي الحقيقة؛ دفع سياق فارغ يمحو تاليها.
    // البوابة تربط الردين بعدها بـattachTrackProviders فيحل
    // الجاران من جديد بلا مساس بما يعمل.
    if (_nextTrackProvider != null || _previousTrackProvider != null) {
      unawaited(_pushQueueContext(adopted));
    }
  }

  /// هل حدث الانتهاء مبكر: موضعه داخل المقطع قبل نهايته
  /// بأكثر من مهلة سماح، ومدته معروفة؟ مقطع مقصوص نهايته
  /// طول قصه، وملف آية مفرد أو سورة نهايته مدته. انتهاء
  /// عند النهاية أو قربها إكمال حقيقي لا يمس.
  bool _isPrematureCompletion(Duration position, Duration duration) {
    final AudioTrack? track = _track;
    final Duration end =
        track != null && track.hasClip ? track.clipDuration! : duration;
    if (end <= Duration.zero || _prematureCompletionResumes >= 3) {
      return false;
    }
    final Duration relative = _relativePosition(position);
    return relative < end - const Duration(milliseconds: 600);
  }

  /// انتهاء مبكر لا يكمل الآية ولا ينقل عنها: الصوت
  /// يستأنف من موضعه والحالة تبقى تشغيلاً، فتكمل الآية
  /// كاملة قبل أي تكرار أو انتقال لتاليتها.
  void _resumeAfterPrematureCompletion(Duration position) {
    _prematureCompletionResumes++;
    _position = _relativePosition(position);
    _buffering = false;
    _status = PlaybackStatus.playing;
    _emit();
    unawaited(_platform.play().catchError((Object _) {}));
  }

  void _onEngineEvent(EngineEvent event) {
    switch (event) {
      case EngineCommandEvent():
        // زر تالٍ أو سابق في الإشعار بلا مقطع معروف عند
        // الأصلي: تحله الخدمة من رد النداء أو السجل. أثناء
        // تحميل مقطع جديد أو بعد إيقاف صريح الطلب لمقطع سابق
        // فلا يقفز بالمقطع الجديد قبل بدئه.
        if (_explicitlyStopped || _pendingTrackId != null) {
          return;
        }
        if (event.command == 'next') {
          unawaited(_advanceViaProvider());
        } else if (event.command == 'previous') {
          unawaited(_goPrevious());
        }
      case EngineStateEvent():
        final AudioTrack? nativeTrack = event.track;
        // حدث حالة متأخر لمقطع سابق أثناء تحميل مقطع جديد:
        // لا يتبنى فوقه، وإلا رجعت الشاشات للسابق والصوت
        // للجديد. إقرار الأصلي بالجديد ينهي الانتظار.
        if (_pendingTrackId != null &&
            nativeTrack != null &&
            nativeTrack.id != _pendingTrackId) {
          return;
        }
        if (nativeTrack != null && nativeTrack.id == _pendingTrackId) {
          _pendingTrackId = null;
        }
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
        // فرض نهاية القص هنا أيضاً: حدث موضع بلغ النهاية
        // بهامش ذيلها وهو يعمل يعني انتهت الآية ولو تأخر
        // حدث انتهاء المنصة، فيوقف الصوت ولا يتسرب لما بعد
        // الآية. الهامش 150ms يخرج ذيل الآية من مخزن
        // الإخراج فلا يقطع آخرها، ووقف ما بين الآيتين داخل
        // مدة الآية نفسها فلا يبلغ أول كلمة من تاليتها.
        if (track != null &&
            track.hasClip &&
            event.status == PlaybackStatus.playing &&
            event.position >=
                track.clipEnd! + const Duration(milliseconds: 150)) {
          if (_completionHandled) {
            return;
          }
          _completionHandled = true;
          _position = track.clipDuration!;
          _duration = track.clipDuration!;
          _buffering = false;
          // تالٍ معروف عند الأصلي في قائمته: ينتقل وحده وحدث
          // حالته يتبنى هنا؛ إيقافه وتقديمه من الخدمة معاً
          // كانا يتخطيان مقطعاً. بلا تالٍ عند الأصلي تفرض
          // الخدمة النهاية وتقدم من رد النداء أو تكمل.
          final bool nativeWillAdvance = _resolvedNext != null ||
              (_queue != null && hasNext) ||
              (!_contextResolved && (_nativeHasNext ?? false));
          if (nativeWillAdvance) {
            _status = PlaybackStatus.loading;
            _emit();
            return;
          }
          unawaited(_platform.pause().catchError((Object _) {}));
          unawaited(_advanceAfterCompletion());
          return;
        }
        if (event.status == PlaybackStatus.completed &&
            _isPrematureCompletion(event.position, event.duration)) {
          _resumeAfterPrematureCompletion(event.position);
          return;
        }
        _status = event.status;
        _buffering = event.buffering && event.status == PlaybackStatus.playing;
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
        // اكتمال وصل حالةً لا حدث انتهاء: استطلاع المنصة
        // الاحتياطي إن انقطعت قناة الأحداث يرد الحالة
        // الجارية وحدها، فبدون هذا يقف الانتقال التالي
        // عند آخر مقطع ولو عرف تاليه. علم الاكتمال يمنع
        // معالجته مرتين إن وصل حدث الانتهاء بعده أيضاً،
        // وغياب رد النداء (تبنّي حالة عند فتح التطبيق)
        // يبقيه مكتملاً كما هو بلا انتقال مفاجئ.
        if (event.status == PlaybackStatus.completed &&
            !_explicitlyStopped &&
            !_completionHandled &&
            _pendingTrackId == null &&
            _track != null) {
          _completionHandled = true;
          unawaited(_advanceAfterCompletion());
        }
      case EngineCompletedEvent():
        // انتهاء متأخر لمقطع استبدل لا ينهي المقطع الجديد
        // ولا يقفز به لتاليه قبل أن يبدأ.
        if (event.trackId != null &&
            _track != null &&
            event.trackId != _track!.id) {
          return;
        }
        if (_explicitlyStopped ||
            _status == PlaybackStatus.idle ||
            _completionHandled) {
          return;
        }
        if (_isPrematureCompletion(event.position, event.duration)) {
          _resumeAfterPrematureCompletion(event.position);
          return;
        }
        _completionHandled = true;
        _buffering = false;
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
        if (event.trackId != null &&
            _track != null &&
            event.trackId != _track!.id) {
          return;
        }
        if (_explicitlyStopped) {
          return;
        }
        // ملف archive.org تعذر بشكله الحالي (مباشراً كان
        // أو قانونياً) لا يخطئ المقطع فوراً: يجرب شكله
        // الآخر ثم خادم بياناته الحالي، فملفات عبد الحليم
        // الثقيلة كانت تخطئ كثيراً بمهلة عقدة بطيئة.
        // الحالة تبقى تحميلاً أثناء البديل فلا وميض خطأ،
        // وموضع ما سمع يعاد إليه بعد نجاح البديل.
        final AudioTrack? failed = _track;
        if (failed != null &&
            failed.kind == AudioSourceKind.remote &&
            _queue == null &&
            _archiveTriedUrls.length <= 3 &&
            parseArchiveFileUrl(failed.uri) != null) {
          _buffering = false;
          _status = PlaybackStatus.loading;
          _errorMessage = null;
          _emit();
          unawaited(_retryArchiveAlternate(failed, event.message));
          return;
        }
        _pendingTrackId = null;
        _buffering = false;
        _status = PlaybackStatus.error;
        _errorMessage = event.message;
        _emit();
    }
  }

  /// يعيد تشغيل مقطع archive.org الفاشل برابط شكله
  /// الآخر أو خادم بياناته الحالي، من موضعه الذي بلغه،
  /// أو يعلن الخطأ الأصلي إن لم يبق بديل أو استبدل
  /// المقطع أو أوقف المستخدم أثناء الحل.
  Future<void> _retryArchiveAlternate(
    AudioTrack failed,
    String errorMessage,
  ) async {
    final Duration resumeAt = _position;
    final int intent = _intent;
    await Future<void>.delayed(_archiveRetryDelay);
    final String? alternate = await alternateArchiveUrl(
      failed.uri,
      tried: _archiveTriedUrls,
      fetcher: _archiveFetcher,
    );
    if (_explicitlyStopped || intent != _intent || _track?.id != failed.id) {
      return;
    }
    // استنفدت أشكال الرابط وما زال تجاوز وسم ID3 مضبوطاً:
    // آخر محاولة الرابط نفسه بلا تجاوز، فعطل آلية التجاوز
    // وحدها لا يقتل تلاوة كانت تعمل قبلها.
    final String? retryUri = alternate ?? (failed.skipId3 ? failed.uri : null);
    if (retryUri == null) {
      _pendingTrackId = null;
      _status = PlaybackStatus.error;
      _errorMessage = errorMessage;
      _emit();
      return;
    }
    final AudioTrack retry = AudioTrack(
      id: failed.id,
      title: failed.title,
      uri: retryUri,
      kind: failed.kind,
      reciterName: failed.reciterName,
      reciterId: failed.reciterId,
      reciterPhotoAsset: failed.reciterPhotoAsset,
      surahNumber: failed.surahNumber,
      surahName: failed.surahName,
      ayahNumber: failed.ayahNumber,
      clipStart: failed.clipStart,
      clipEnd: failed.clipEnd,
      headers: failed.headers,
      skipId3: alternate != null && failed.skipId3,
    );
    try {
      await playTrack(
        retry,
        nextTrackProvider: _nextTrackProvider,
        previousTrackProvider: _previousTrackProvider,
      );
      if (resumeAt > const Duration(seconds: 2) &&
          _track?.id == failed.id &&
          !_explicitlyStopped) {
        await seek(resumeAt);
      }
    } on Object {
      // خطأ التحميل نفسه أعلن حالة في playTrack، وبديل
      // آخر إن بقي يأتي من حدث خطأ الأصلي لا من هنا.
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
    final int intent = _intent;
    try {
      // التالي المحلول مسبقاً لإشعار التحكم هو نفسه تالي
      // الانتهاء، فلا يستدعى رد النداء مرتين لمقطع واحد.
      final AudioTrack? next = _resolvedNext ?? await provider(finished);
      // إن أوقف المستخدم مؤقتاً أو كلياً أثناء انتظار الرد
      // فلا انتقال بعدها ولا صوت يبدأ رغم إيقافه.
      if (_nextTrackProvider == null || intent != _intent) {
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
