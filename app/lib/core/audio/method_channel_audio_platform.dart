/// تنفيذ عقود المنصة عبر قنوات Flutter الأصلية.
///
/// يقابل هذا الملف كود Kotlin في MainActivity.kt: مشغل MediaPlayer
/// أصلي وتنزيل إلى MediaStore أو المجلد العام على الأقدم. بلا أي
/// حزمة خارجية، حماية لسقف حجم التطبيق وبناء APK اليدوي.
library;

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

Future<T> _guard<T>(Future<T> Function() action) async {
  try {
    return await action();
  } on PlatformException catch (error) {
    throw _exceptionFromPlatform(error);
  } on MissingPluginException {
    throw const AudioException(
      'محرك الصوت غير متاح على هذا الجهاز.',
      code: 'missing_plugin',
    );
  }
}

/// مشغل MediaPlayer الأصلي عبر قناتي أوامر وأحداث.
final class MethodChannelAudioEnginePlatform implements AudioEnginePlatform {
  /// ينشئ التنفيذ بقنواته الافتراضية، أو بقنوات محقونة للاختبار.
  MethodChannelAudioEnginePlatform({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methods = methodChannel ?? const MethodChannel(AudioChannels.player),
        _eventsChannel =
            eventChannel ?? const EventChannel(AudioChannels.playerEvents);

  final MethodChannel _methods;
  final EventChannel _eventsChannel;

  @override
  Stream<EngineEvent> get events {
    return _eventsChannel.receiveBroadcastStream().map(_eventFromPlatform);
  }

  EngineEvent _eventFromPlatform(Object? raw) {
    final Map<String, Object?> map = _asMap(raw);
    final Duration position = Duration(milliseconds: _asInt(map['positionMs']));
    final Duration duration = Duration(milliseconds: _asInt(map['durationMs']));
    return switch (_asString(map['type'])) {
      'completed' => EngineCompletedEvent(
          position: position,
          duration: duration,
        ),
      'error' => EngineErrorEvent(
          message: 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
          code: _asString(map['code']).isEmpty
              ? 'playback_failed'
              : _asString(map['code']),
        ),
      _ => EngineStateEvent(
          status: _statusFromName(_asString(map['status'])),
          position: position,
          duration: duration,
        ),
    };
  }

  @override
  Future<void> load(AudioTrack track) {
    return _guard<void>(() async {
      await _methods.invokeMethod<void>('load', <String, Object?>{
        'kind': track.kind.name,
        'uri': track.uri,
        'title': track.title,
        'headers': track.headers,
        // قص الآية الحية بمواضع مطلقة داخل ملف السورة، أو
        // غائبان لتشغيل الملف كله؛ يقفز الأصلي للبداية ويقف
        // عند النهاية ويرسل انتهاء المقطع.
        'clipStartMs': track.clipStart?.inMilliseconds,
        'clipEndMs': track.clipEnd?.inMilliseconds,
      });
    });
  }

  @override
  Future<void> play() {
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
final class MethodChannelDownloadPlatform implements DownloadPlatform {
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
    return _eventsChannel.receiveBroadcastStream().map(_progressFromPlatform);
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
