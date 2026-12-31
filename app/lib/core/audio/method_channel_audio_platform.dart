/// تنفيذ عقود المنصة عبر قنوات Flutter الأصلية.
///
/// يقابل هذا الملف كود Kotlin في حزمة audio: خدمة أمامية
/// واحدة بمشغل MediaPlayer واحد وإشعار تحكم (تشغيل وإيقاف
/// والتالي والسابق) يعمل داخل التطبيق وفي الخلفية وبعد الخروج
/// منه، وتنزيل إلى MediaStore أو المجلد العام على الأقدم.
/// بلا أي حزمة خارجية، حماية لسقف حجم التطبيق وبناء APK
/// اليدوي.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_platform.dart';

/// أسماء القنوات المشتركة حرفياً مع كود Kotlin.
abstract final class AudioChannels {
  /// قناة أوامر المشغل.
  static const String player = 'app.hamishalmushaf.quran/audio';

  /// قناة أحداث المشغل.
  static const String playerEvents = 'app.hamishalmushaf.quran/audio_events';

  /// قناة أوامر التنزيل.
  static const String downloads = 'app.hamishalmushaf.quran/downloads';

  /// قناة أحداث تقدم التنزيل.
  static const String downloadEvents =
      'app.hamishalmushaf.quran/download_events';
}

Map<String, Object?> _asMap(Object? value) {
  if (value is Map<Object?, Object?>) {
    return value.map(
      (Object? key, Object? entry) =>
          MapEntry<String, Object?>(key.toString(), entry),
    );
  }
  return const <String, Object?>{};
}

int _asInt(Object? value) => value is num ? value.toInt() : 0;

String _asString(Object? value) => value is String ? value : '';

PlaybackStatus _statusFromName(String name) {
  return switch (name) {
    'loading' => PlaybackStatus.loading,
    'playing' => PlaybackStatus.playing,
    'paused' => PlaybackStatus.paused,
    'completed' => PlaybackStatus.completed,
    'error' => PlaybackStatus.error,
    _ => PlaybackStatus.idle,
  };
}

DownloadStatus _downloadStatusFromName(String name) {
  return switch (name) {
    'completed' => DownloadStatus.completed,
    'cancelled' => DownloadStatus.cancelled,
    'error' => DownloadStatus.error,
    _ => DownloadStatus.downloading,
  };
}

AudioSourceKind _kindFromName(String name) {
  return switch (name) {
    'localFile' => AudioSourceKind.localFile,
    'mediaStore' => AudioSourceKind.mediaStore,
    _ => AudioSourceKind.remote,
  };
}

DownloadedAudioFile _fileFromMap(Map<String, Object?> map) {
  return DownloadedAudioFile(
    fileName: _asString(map['fileName']),
    uri: _asString(map['uri']),
    sizeBytes: _asInt(map['sizeBytes']),
    kind: _kindFromName(_asString(map['kind'])),
  );
}

/// مقطع كما يعبر القناة إلى الأصلي وكما يعود منه في أحداث
/// الحالة، بكل ما يحتاجه إشعار التحكم وقائمة الخلفية: العنوان
/// والقارئ والسورة والآية وقص الآية الحية وترويسات المصدر.
Map<String, Object?> _trackToMap(AudioTrack track) {
  return <String, Object?>{
    'id': track.id,
    'kind': track.kind.name,
    'uri': track.uri,
    'title': track.title,
    'reciterName': track.reciterName,
    'reciterId': track.reciterId,
    'reciterPhotoAsset': track.reciterPhotoAsset,
    'surahNumber': track.surahNumber,
    'surahName': track.surahName,
    'ayahNumber': track.ayahNumber,
    'headers': track.headers,
    'clipStartMs': track.clipStart?.inMilliseconds,
    'clipEndMs': track.clipEnd?.inMilliseconds,
    'skipId3': track.skipId3,
  };
}

AudioTrack? _trackFromMap(Object? raw) {
  if (raw == null) {
    return null;
  }
  final Map<String, Object?> map = _asMap(raw);
  final String id = _asString(map['id']);
  final String uri = _asString(map['uri']);
  if (id.isEmpty || uri.isEmpty) {
    return null;
  }
  final Object? clipStartRaw = map['clipStartMs'];
  final Object? clipEndRaw = map['clipEndMs'];
  final Object? headersRaw = map['headers'];
  return AudioTrack(
    id: id,
    title: _asString(map['title']),
    uri: uri,
    kind: _kindFromName(_asString(map['kind'])),
    reciterName:
        map['reciterName'] is String ? map['reciterName']! as String : null,
    reciterId: map['reciterId'] is String ? map['reciterId']! as String : null,
    reciterPhotoAsset: map['reciterPhotoAsset'] is String
        ? map['reciterPhotoAsset']! as String
        : null,
    surahNumber:
        map['surahNumber'] is num ? (map['surahNumber']! as num).toInt() : null,
    surahName: map['surahName'] is String ? map['surahName']! as String : null,
    ayahNumber:
        map['ayahNumber'] is num ? (map['ayahNumber']! as num).toInt() : null,
    headers: headersRaw is Map<Object?, Object?>
        ? headersRaw.map(
            (Object? key, Object? value) =>
                MapEntry<String, String>(key.toString(), value.toString()),
          )
        : const <String, String>{},
    clipStart: clipStartRaw is num
        ? Duration(milliseconds: clipStartRaw.toInt())
        : null,
    clipEnd:
        clipEndRaw is num ? Duration(milliseconds: clipEndRaw.toInt()) : null,
    skipId3: map['skipId3'] == true,
  );
}

AudioException _exceptionFromPlatform(PlatformException error) {
  final String message = switch (error.code) {
    'cancelled' => 'ألغي التنزيل.',
    'permission_denied' => 'لم يمنح الإذن اللازم لحفظ الملف في ذاكرة الهاتف.',
    'no_track' => 'لا توجد تلاوة محمّلة للتشغيل.',
    'download_failed' => 'تعذّر إكمال التنزيل، حاول مرة أخرى.',
    'playback_failed' => 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
    _ => 'حدث خطأ غير متوقع، حاول مرة أخرى.',
  };
  return AudioException(message, code: error.code);
}

/// ينفذ أمر قناة، ويعيد المحاولة إن غابت القناة الأصلية
/// لحظة الإقلاع: قنواتنا تسجل بعد أول إطار واستقرار
/// الواجهة (حماية إقلاع 0.1.5)، فأمر يصل قبل تسجيلها
/// لم ينفذ أصلاً وإعادته آمنة، وبها يعمل ضغط التشغيل
/// المبكر بدل خطأ «المحرك غير متاح». بعد مهلة التسجيل
/// بزمن يعلن التعذر بصدق كما كان.
Future<T> _guard<T>(Future<T> Function() action) async {
  for (int attempt = 0;; attempt++) {
    try {
      return await action();
    } on PlatformException catch (error) {
      throw _exceptionFromPlatform(error);
    } on MissingPluginException {
      if (attempt >= 16) {
        throw const AudioException(
          'محرك الصوت غير متاح على هذا الجهاز.',
          code: 'missing_plugin',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
}

/// بث أحداث قناة ينجو من سباق تسجيلها الأصلي المؤجل.
///
/// السبب الجذري لتعطل المشغل الداخلي وعدم اتساقه على
/// الجهاز: خدمة المشغل الواحدة تنشأ مع أول إطار وتستمع
/// لقناة الأحداث قبل أن يسجلها الأصلي (تسجيل مؤجل نحو
/// ثانية ونصف بعد الإقلاع). فشل تفعيل EventChannel لا
/// يصل خطأً في البث أبداً؛ Flutter يبتلعه في FlutterError
/// وحده (انظر receiveBroadcastStream في platform_channel)،
/// فمن انتظر onError ليعيد الاستماع انتظر للأبد: الأوامر
/// تصل بعد التسجيل فيعمل الصوت، لكن لا حالة ولا موضع
/// ولا انتهاء يعود إلى Dart، فتبقى الشاشات عالقة في
/// «جارٍ التجهيز» والتظليل واقفاً وزر التبديل معكوساً.
/// اختبار يحاكي الفشل بـsink.error يمرّ وهو لا يشبه
/// الجهاز؛ المحاكاة الصادقة غياب المعالج أصلاً.
///
/// هنا يعاد الاستماع دورياً بلا انتظار أي خطأ، حتى يصل
/// أول حدث حقيقي (الأصلي يرسل حالته فور قبول الاستماع)
/// أو تنفد المحاولات، فيبقى آخر استماع حياً كما هو.
/// إلغاء الاستماع السابق ينتظر اكتماله قبل الجديد، فلا
/// يمحو إلغاء متأخر معالج رسائل الاستماع الجديد. خطأ
/// بعد أول حدث حقيقي يمرر كما هو.
Stream<T> _resilientEvents<T>(
  EventChannel channel,
  T Function(Object? raw) map, {
  required int maxAttempts,
}) {
  // ignore: close_sinks
  late StreamController<T> controller;
  StreamSubscription<Object?>? subscription;
  Timer? retryTimer;
  bool cancelled = false;
  bool gotEvent = false;
  bool subscribing = false;
  int attempts = 0;

  Future<void> subscribe() async {
    if (cancelled || gotEvent || subscribing || attempts >= maxAttempts) {
      return;
    }
    subscribing = true;
    attempts++;
    final StreamSubscription<Object?>? old = subscription;
    subscription = null;
    // انتظر إلغاء السابق: إلغاؤه يصفّر معالج رسائل القناة،
    // ولو جرى بعد بدء الجديد لمحا معالجه فمات البث صامتاً.
    await old?.cancel();
    subscribing = false;
    if (cancelled || gotEvent) {
      return;
    }
    subscription = channel.receiveBroadcastStream().listen(
      (Object? raw) {
        gotEvent = true;
        retryTimer?.cancel();
        if (!controller.isClosed) {
          controller.add(map(raw));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        // خطأ مرسل من الأصلي نفسه (sink.error) لا فشل
        // تفعيل؛ قبل أول حدث تعالجه إعادة الاستماع
        // الدورية، وبعده يمرر كما هو.
        if (gotEvent &&
            error is! MissingPluginException &&
            !controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      },
    );
  }

  void start() {
    unawaited(subscribe());
    // إعادة استماع دورية حتى أول حدث حقيقي: هي وحدها
    // تنجو من فشل التفعيل الصامت، لأن لا خطأ يصل البث
    // أصلاً لينبّه أحداً. نصف ثانية بين المحاولات تكفي
    // تسجيلاً مؤجلاً ثانية ونصفاً في أربع محاولات.
    retryTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (cancelled || gotEvent || attempts >= maxAttempts) {
        retryTimer?.cancel();
        return;
      }
      unawaited(subscribe());
    });
  }

  // لا يغلق المتحكم من onCancel: إغلاقه هناك يدور مع
  // إلغاء المستمع، وحياته مربوطة باستماعه وحده أصلاً.
  controller = StreamController<T>(
    onListen: start,
    onCancel: () async {
      cancelled = true;
      retryTimer?.cancel();
      await subscription?.cancel();
    },
  );
  return controller.stream;
}

/// مشغل الخدمة الأمامية الأصلي عبر قناتي أوامر وأحداث،
/// بقائمته التي يعرف بها التالي والسابق في الخلفية.
final class MethodChannelAudioEnginePlatform
    implements QueueAudioEnginePlatform {
  /// ينشئ التنفيذ بقنواته الافتراضية، أو بقنوات محقونة للاختبار.
  MethodChannelAudioEnginePlatform({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methods = methodChannel ?? const MethodChannel(AudioChannels.player),
        _eventsChannel =
            eventChannel ?? const EventChannel(AudioChannels.playerEvents);

  final MethodChannel _methods;
  final EventChannel _eventsChannel;

  /// صدر أمر تشغيل في هذه الجلسة: به وحده يبدأ استطلاع
  /// الحالة الاحتياطي، فلا استطلاع قبل أي تشغيل أصلاً.
  bool _commandIssued = false;

  /// يبدأ استطلاع الحالة عند أول أمر تشغيل وحده، فلا مؤقت
  /// دوري يعيش قبل أي تشغيل أصلاً.
  void Function()? _ensurePolling;

  void _markCommand() {
    _commandIssued = true;
    _ensurePolling?.call();
  }

  /// أحداث المشغل: قناة الأحداث أولاً، واستطلاع حالة عبر
  /// قناة الأوامر احتياطاً لا يموت صامتاً أبداً.
  ///
  /// قناة الأحداث تنجو من سباق التسجيل المؤجل بإعادة
  /// الاستماع حتى أول حدث (انظر _resilientEvents)، لكن
  /// موتها بعد ذلك لأي سبب (إعادة بناء النشاط مثلاً)
  /// كان يجمّد الشاشات والتتبع والصوت يعمل. هنا إن
  /// انقطعت أحداثها أكثر من ٧٠٠ms أثناء تحميل أو تشغيل
  /// سئل الأصلي عن حالته كل ٢٥٠ms عبر قناة الأوامر
  /// نفسها التي يصلها التشغيل، فتصل الحالة والموضع
  /// والانتهاء على أي حال ويتحرك التتبع مع القارئ.
  /// ما دامت الأحداث حية (نبض ١٠٠ms) لا استطلاع أصلاً،
  /// وحالة مطابقة لآخر ما عرض لا تعاد فلا زحمة بناء.
  @override
  Stream<EngineEvent> get events {
    // ignore: close_sinks
    late StreamController<EngineEvent> controller;
    StreamSubscription<EngineEvent>? subscription;
    Timer? pollTimer;
    DateTime? lastEventAt;
    PlaybackStatus? lastStatus;
    String? lastSignature;
    bool polling = false;
    bool cancelled = false;

    String signatureOf(EngineStateEvent event) =>
        '${event.status.name}|${event.track?.id ?? event.trackId}|'
        '${event.position.inMilliseconds}|${event.duration.inMilliseconds}|'
        '${event.buffering}|${event.speed}|${event.hasNext}|'
        '${event.hasPrevious}|${event.queueIndex}|${event.queueLength}';

    void emit(EngineEvent event, {required bool fromChannel}) {
      if (fromChannel) {
        lastEventAt = DateTime.now();
      }
      if (event is EngineStateEvent) {
        lastStatus = event.status;
        lastSignature = signatureOf(event);
      }
      if (!controller.isClosed) {
        controller.add(event);
      }
    }

    Future<void> poll() async {
      if (cancelled || polling || !_commandIssued) {
        return;
      }
      final bool active = lastStatus == null ||
          lastStatus == PlaybackStatus.playing ||
          lastStatus == PlaybackStatus.loading;
      final DateTime? seen = lastEventAt;
      final bool stale = seen == null ||
          DateTime.now().difference(seen) > const Duration(milliseconds: 700);
      if (!active || !stale) {
        return;
      }
      polling = true;
      try {
        final Object? raw = await _methods.invokeMethod<Object?>('getState');
        if (cancelled || raw == null) {
          return;
        }
        final EngineEvent event = _eventFromPlatform(raw);
        if (event is EngineStateEvent && signatureOf(event) == lastSignature) {
          return;
        }
        emit(event, fromChannel: false);
      } on Object {
        // القناة لم تسجل بعد أو غابت: المحاولة التالية
        // بعد ربع ثانية، ولا خطأ يعرض للمستخدم من احتياط.
      } finally {
        polling = false;
      }
    }

    controller = StreamController<EngineEvent>(
      onListen: () {
        subscription = _resilientEvents(
          _eventsChannel,
          _eventFromPlatform,
          // الأصلي يرسل حالته فور قبول الاستماع، فإعادة
          // الاستماع حتى أول حدث تغطي تأخر تسجيل بأي طول
          // معقول (٨٠ محاولة في ٤٠ ثانية) ثم يبقى آخر
          // استماع حياً ويحمل الاستطلاع الاحتياطي الباقي.
          maxAttempts: 80,
        ).listen(
          (EngineEvent event) => emit(event, fromChannel: true),
          onError: (Object error, StackTrace stackTrace) {
            if (!controller.isClosed) {
              controller.addError(error, stackTrace);
            }
          },
        );
        // الاستطلاع يبدأ عند أول أمر تشغيل وحده: قبل أي
        // تشغيل لا حالة تنتظر ولا مؤقت دوري يعيش عبثاً.
        _ensurePolling = () {
          if (cancelled || pollTimer != null) {
            return;
          }
          pollTimer = Timer.periodic(
            const Duration(milliseconds: 250),
            (_) => unawaited(poll()),
          );
        };
        if (_commandIssued) {
          _ensurePolling!();
        }
      },
      onCancel: () async {
        cancelled = true;
        _ensurePolling = null;
        pollTimer?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }

  EngineEvent _eventFromPlatform(Object? raw) {
    final Map<String, Object?> map = _asMap(raw);
    final Duration position = Duration(milliseconds: _asInt(map['positionMs']));
    final Duration duration = Duration(milliseconds: _asInt(map['durationMs']));
    return switch (_asString(map['type'])) {
      'completed' => EngineCompletedEvent(
          position: position,
          duration: duration,
          trackId: _asString(map['trackId']).isEmpty
              ? null
              : _asString(map['trackId']),
        ),
      'command' => EngineCommandEvent(_asString(map['command'])),
      'error' => EngineErrorEvent(
          message: 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
          code: _asString(map['code']).isEmpty
              ? 'playback_failed'
              : _asString(map['code']),
          trackId: _asString(map['trackId']).isEmpty
              ? null
              : _asString(map['trackId']),
        ),
      _ => EngineStateEvent(
          status: _statusFromName(_asString(map['status'])),
          position: position,
          duration: duration,
          trackId: _asString(map['trackId']).isEmpty
              ? null
              : _asString(map['trackId']),
          track: _trackFromMap(map['track']),
          speed: map['speed'] is num ? (map['speed']! as num).toDouble() : 1,
          hasNext: map['hasNext'] == true,
          hasPrevious: map['hasPrevious'] == true,
          queueIndex: map['queueIndex'] is num ? _asInt(map['queueIndex']) : -1,
          queueLength: _asInt(map['queueLength']),
          bufferedPosition:
              Duration(milliseconds: _asInt(map['bufferedPositionMs'])),
          buffering: map['buffering'] == true,
        ),
    };
  }

  @override
  Future<void> load(AudioTrack track) {
    _markCommand();
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('load', _trackToMap(track));
    });
  }

  @override
  Future<void> setQueue(
    List<AudioTrack> tracks,
    int index, {
    bool autoplay = true,
  }) {
    _markCommand();
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('setQueue', <String, Object?>{
        'tracks': <Map<String, Object?>>[
          for (final AudioTrack track in tracks) _trackToMap(track),
        ],
        'index': index,
        'autoplay': autoplay,
      });
    });
  }

  @override
  Future<void> setQueueContext({
    required String currentId,
    AudioTrack? previous,
    AudioTrack? next,
  }) {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('setQueueContext', <String, Object?>{
        'currentId': currentId,
        'previous': previous == null ? null : _trackToMap(previous),
        'next': next == null ? null : _trackToMap(next),
      });
    });
  }

  @override
  Future<void> next() {
    _markCommand();
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('next');
    });
  }

  @override
  Future<void> previous() {
    _markCommand();
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('previous');
    });
  }

  @override
  Future<void> play() {
    _markCommand();
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('play');
    });
  }

  @override
  Future<void> pause() {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('pause');
    });
  }

  @override
  Future<void> stop() {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('stop');
    });
  }

  @override
  Future<void> seek(Duration position) {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('seek', <String, Object?>{
        'positionMs': position.inMilliseconds,
      });
    });
  }

  @override
  Future<void> setSpeed(double speed) {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('setSpeed', <String, Object?>{
        'speed': speed,
      });
    });
  }

  @override
  Future<void> dispose() {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('dispose');
    });
  }
}

/// تنزيل أصلي إلى Music/هامش المصحف عبر قناتي أوامر وأحداث.
final class MethodChannelDownloadPlatform
    implements DownloadPlatform, LocalFileDownloadPlatform {
  /// ينشئ التنفيذ بقنواته الافتراضية، أو بقنوات محقونة للاختبار.
  MethodChannelDownloadPlatform({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methods =
            methodChannel ?? const MethodChannel(AudioChannels.downloads),
        _eventsChannel =
            eventChannel ?? const EventChannel(AudioChannels.downloadEvents);

  final MethodChannel _methods;
  final EventChannel _eventsChannel;

  @override
  Stream<DownloadProgress> get progress {
    // السباق نفسه وقناة التنزيل تسجل مع قناة المشغل معاً.
    return _resilientEvents(
      _eventsChannel,
      _progressFromPlatform,
      // لا حدث أول عند قبول الاستماع هنا، فإعادة الاستماع
      // تغطي تأخر التسجيل وحده (٨ محاولات في ٤ ثوانٍ) ثم
      // يبقى آخر استماع حياً لتقدم التنزيل كله.
      maxAttempts: 8,
    );
  }

  DownloadProgress _progressFromPlatform(Object? raw) {
    final Map<String, Object?> map = _asMap(raw);
    final int total = _asInt(map['totalBytes']);
    final DownloadStatus status = _downloadStatusFromName(
      _asString(map['status']),
    );
    final Object? fileRaw = map['file'];
    return DownloadProgress(
      downloadId: _asString(map['downloadId']),
      fileName: _asString(map['fileName']),
      receivedBytes: _asInt(map['receivedBytes']),
      totalBytes: total > 0 ? total : null,
      status: status,
      file: fileRaw == null ? null : _fileFromMap(_asMap(fileRaw)),
      errorMessage: status == DownloadStatus.error
          ? 'تعذّر إكمال التنزيل، حاول مرة أخرى.'
          : null,
    );
  }

  @override
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
  }) {
    return _guard<DownloadedAudioFile>(() async {
      final Object? result = await _methods.invokeMethod<Object?>(
        'startDownload',
        <String, Object?>{
          'downloadId': downloadId,
          'url': url.toString(),
          'fileName': fileName,
          'title': title,
          'artist': artist,
          'headers': headers,
        },
      );
      return _fileFromMap(_asMap(result));
    });
  }

  @override
  Future<DownloadedAudioFile> saveLocalFile({
    required String downloadId,
    required String sourcePath,
    required String fileName,
    String? title,
    String? artist,
  }) {
    return _guard<DownloadedAudioFile>(() async {
      final Object? result = await _methods.invokeMethod<Object?>(
        'saveLocalFile',
        <String, Object?>{
          'downloadId': downloadId,
          'sourcePath': sourcePath,
          'fileName': fileName,
          'title': title,
          'artist': artist,
        },
      );
      return _fileFromMap(_asMap(result));
    });
  }

  @override
  Future<bool> cancel(String downloadId) {
    return _guard<bool>(() async {
      final bool? result = await _methods.invokeMethod<bool>(
        'cancelDownload',
        <String, Object?>{'downloadId': downloadId},
      );
      return result ?? false;
    });
  }

  @override
  Future<DownloadedAudioFile?> find(String fileName) {
    return _guard<DownloadedAudioFile?>(() async {
      final Object? result = await _methods.invokeMethod<Object?>(
        'findDownload',
        <String, Object?>{'fileName': fileName},
      );
      if (result == null) {
        return null;
      }
      return _fileFromMap(_asMap(result));
    });
  }

  @override
  Future<bool> delete(String fileName) {
    return _guard<bool>(() async {
      final bool? result = await _methods.invokeMethod<bool>(
        'deleteDownload',
        <String, Object?>{'fileName': fileName},
      );
      return result ?? false;
    });
  }

  @override
  Future<bool> requestMediaAccess() {
    return _guard<bool>(() async {
      final bool? result = await _methods.invokeMethod<bool>(
        'requestMediaAccess',
      );
      return result ?? false;
    });
  }
}
