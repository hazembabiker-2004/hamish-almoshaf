/// خدمة تنزيل التلاوات إلى ذاكرة الهاتف العامة الظاهرة.
///
/// الملفات تحفظ في Music/هامش المصحف: عبر MediaStore على
/// Android 10 فأحدث، وفي المجلد العام نفسه بإذن على الأقدم
/// (minSdk 26). تبقى الملفات بعد حذف التطبيق لأنها ليست في
/// مساحته الخاصة، وتظهر في تطبيقات الصوت والملفات.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/archive_fallback.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_platform.dart';
import 'package:hamish_almushaf/core/audio/method_channel_audio_platform.dart';

/// خدمة التنزيل الواحدة؛ احصل عليها من [DownloadService.instance].
final class DownloadService {
  DownloadService._(
    this._platform, {
    ArchiveMetadataFetcher archiveFetcher = fetchArchiveMetadata,
  }) : _archiveFetcher = archiveFetcher {
    _subscription = _platform.progress.listen(
      _onPlatformProgress,
      onError: _onPlatformError,
    );
  }

  /// نسخة الاختبار بمنصة محاكاة، لا تستعمل في التطبيق.
  @visibleForTesting
  DownloadService.withPlatform(
    DownloadPlatform platform, {
    ArchiveMetadataFetcher archiveFetcher = fetchArchiveMetadata,
  }) : this._(platform, archiveFetcher: archiveFetcher);

  static DownloadService? _instance;

  /// النسخة الوحيدة في التطبيق، تنشأ عند أول استعمال.
  static DownloadService get instance {
    return _instance ??= DownloadService._(MethodChannelDownloadPlatform());
  }

  /// يلغي اشتراك النسخة الوحيدة ومؤقتات قناتها ويصفّرها،
  /// للاختبارات وحدها كما في خدمة المشغل.
  @visibleForTesting
  static Future<void> resetForTesting() async {
    final DownloadService? current = _instance;
    _instance = null;
    await current?._subscription.cancel();
    await current?._allProgress.close();
  }

  /// اسم مجلد الحفظ داخل Music العام.
  static const String folderName = 'هامش المصحف';

  final DownloadPlatform _platform;
  final ArchiveMetadataFetcher _archiveFetcher;
  final StreamController<DownloadProgress> _allProgress =
      StreamController<DownloadProgress>.broadcast();
  final Map<String, _ActiveDownload> _active = <String, _ActiveDownload>{};
  late final StreamSubscription<DownloadProgress> _subscription;
  bool _disposed = false;

  /// تقدم كل التنزيلات، لمن أراد مراقبة عامة من شاشة واحدة.
  Stream<DownloadProgress> get progressStream => _allProgress.stream;

  /// هل يوجد تنزيل جارٍ لهذا الملف الآن؟
  bool isDownloading(String fileName) {
    return _active.containsKey(sanitizeFileName(fileName));
  }

  /// ينظّف اسم ملف مقترحاً ليصلح اسماً واحداً في المجلد العام:
  /// يزيل فواصل المسارات والرموز الممنوعة، ويضمن امتداد `.mp3`.
  ///
  /// يرمي [ArgumentError] إن لم يبق من الاسم شيء صالح.
  static String sanitizeFileName(String proposed) {
    String name = proposed.trim();
    name = name.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1F]'), '-');
    name = name.replaceAll(RegExp(r'\s+'), ' ').trim();
    name = name.replaceAll(RegExp(r'^\.+'), '').trim();
    if (name.toLowerCase().endsWith('.mp3')) {
      name = name.substring(0, name.length - 4).trim();
    } else {
      final int dot = name.lastIndexOf('.');
      if (dot > 0) {
        name = name.substring(0, dot).trim();
      }
    }
    name = name.replaceAll(RegExp(r'^[-.\s]+|[-.\s]+$'), '');
    if (name.isEmpty) {
      throw ArgumentError.value(proposed, 'fileName', 'اسم ملف غير صالح');
    }
    return '$name.mp3';
  }

  /// يبدأ تنزيل [url] إلى [fileName] في Music/هامش المصحف ويبث
  /// تقدمه حتى حالة نهائية واحدة ثم يغلق البث: مكتمل مع الملف
  /// المحفوظ، أو ملغي، أو خطأ برسالة عربية.
  ///
  /// طلب تنزيل الملف نفسه أثناء جريانه يعيد البث نفسه لا تنزيلاً
  /// ثانياً. [title] و[artist] يكتبان في بيانات الملف الوصفية
  /// ليظهر مرتباً في تطبيقات الصوت.
  Stream<DownloadProgress> download({
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
  }) {
    final String cleanName = sanitizeFileName(fileName);
    final _ActiveDownload? existing = _active[cleanName];
    if (existing != null) {
      return existing.stream;
    }
    final _ActiveDownload active = _ActiveDownload(
      cleanName,
      StreamController<DownloadProgress>.broadcast(),
    );
    _active[cleanName] = active;
    unawaited(_run(active, url, title, artist, headers));
    return active.stream;
  }

  /// مثل [download] لكن يكمل بالملف المحفوظ وحده، ويرمي
  /// [AudioException] عند الإلغاء أو الخطأ. [onProgress] يستدعى
  /// مع كل تقدم إن أعطي.
  Future<DownloadedAudioFile> downloadToFile({
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
    void Function(DownloadProgress progress)? onProgress,
  }) async {
    await for (final DownloadProgress progress in download(
      url: url,
      fileName: fileName,
      title: title,
      artist: artist,
      headers: headers,
    )) {
      onProgress?.call(progress);
      switch (progress.status) {
        case DownloadStatus.completed:
          final DownloadedAudioFile? file = progress.file;
          if (file == null) {
            throw const AudioException(
              'تعذّر إكمال التنزيل، حاول مرة أخرى.',
              code: 'missing_file',
            );
          }
          return file;
        case DownloadStatus.cancelled:
          throw const AudioException('ألغي التنزيل.', code: 'cancelled');
        case DownloadStatus.error:
          throw AudioException(
            progress.errorMessage ?? 'تعذّر إكمال التنزيل، حاول مرة أخرى.',
            code: 'download_failed',
          );
        case DownloadStatus.downloading:
          break;
      }
    }
    throw const AudioException(
      'تعذّر إكمال التنزيل، حاول مرة أخرى.',
      code: 'download_failed',
    );
  }

  /// يحفظ ملفاً محلياً جاهزاً على الهاتف إلى [fileName] في
  /// Music/هامش المصحف بايتاً ببايت، ويبث تقدمه كما
  /// [download] حتى حالة نهائية واحدة. به يصدّر ملف آية
  /// مفرد جلب بنطاقه من حزمة مصدره وتحقق من بصمته إلى
  /// ذاكرة الهاتف العامة، فلا رابط مباشر له ولا يعاد جلبه
  /// ولا يمس بايت منه. طلب حفظ الملف نفسه أثناء جريانه
  /// يعيد البث نفسه، والإلغاء بـ[cancel] كما التنزيل.
  Stream<DownloadProgress> saveLocalFile({
    required String sourcePath,
    required String fileName,
    String? title,
    String? artist,
  }) {
    final String cleanName = sanitizeFileName(fileName);
    final _ActiveDownload? existing = _active[cleanName];
    if (existing != null) {
      return existing.stream;
    }
    final _ActiveDownload active = _ActiveDownload(
      cleanName,
      StreamController<DownloadProgress>.broadcast(),
    );
    _active[cleanName] = active;
    unawaited(_runLocal(active, sourcePath, title, artist));
    return active.stream;
  }

  Future<void> _runLocal(
    _ActiveDownload active,
    String sourcePath,
    String? title,
    String? artist,
  ) async {
    try {
      final DownloadPlatform platform = _platform;
      if (platform is! LocalFileDownloadPlatform) {
        throw const AudioException(
          'تعذّر حفظ الملف في ذاكرة الهاتف الآن، حاول مرة أخرى.',
          code: 'local_save_unsupported',
        );
      }
      final DownloadedAudioFile file =
          await (platform as LocalFileDownloadPlatform).saveLocalFile(
        downloadId: active.fileName,
        sourcePath: sourcePath,
        fileName: active.fileName,
        title: title,
        artist: artist,
      );
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: file.fileName,
          receivedBytes: file.sizeBytes,
          totalBytes: file.sizeBytes,
          status: DownloadStatus.completed,
          file: file,
        ),
      );
    } on AudioException catch (error) {
      final bool cancelled = error.code == 'cancelled';
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: active.fileName,
          receivedBytes: active.receivedBytes,
          totalBytes: active.totalBytes,
          status: cancelled ? DownloadStatus.cancelled : DownloadStatus.error,
          errorMessage: cancelled ? null : error.message,
        ),
      );
    } on Object {
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: active.fileName,
          receivedBytes: active.receivedBytes,
          totalBytes: active.totalBytes,
          status: DownloadStatus.error,
          errorMessage: 'تعذّر إكمال التنزيل، حاول مرة أخرى.',
        ),
      );
    }
  }

  Future<void> _run(
    _ActiveDownload active,
    Uri url,
    String? title,
    String? artist,
    Map<String, String> headers,
  ) async {
    try {
      DownloadedAudioFile file;
      try {
        file = await _platform.start(
          downloadId: active.fileName,
          url: url,
          fileName: active.fileName,
          title: title,
          artist: artist,
          headers: headers,
        );
      } on AudioException catch (error) {
        // ملف archive.org تعذر بشكله الحالي يجرب شكله
        // الآخر أو خادم بياناته الحالي مرة واحدة، فلا
        // يفشل تنزيل ملف ثقيل لعقدة بطيئة وحدها. الإلغاء
        // لا يعاد أبداً.
        final String? alternate = error.code == 'cancelled'
            ? null
            : await alternateArchiveUrl(
                url.toString(),
                tried: <String>{url.toString()},
                fetcher: _archiveFetcher,
              );
        if (alternate == null) {
          rethrow;
        }
        active.receivedBytes = 0;
        active.totalBytes = null;
        file = await _platform.start(
          downloadId: active.fileName,
          url: Uri.parse(alternate),
          fileName: active.fileName,
          title: title,
          artist: artist,
          headers: headers,
        );
      }
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: file.fileName,
          receivedBytes: file.sizeBytes,
          totalBytes: file.sizeBytes,
          status: DownloadStatus.completed,
          file: file,
        ),
      );
    } on AudioException catch (error) {
      final bool cancelled = error.code == 'cancelled';
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: active.fileName,
          receivedBytes: active.receivedBytes,
          totalBytes: active.totalBytes,
          status: cancelled ? DownloadStatus.cancelled : DownloadStatus.error,
          errorMessage: cancelled ? null : error.message,
        ),
      );
    } on Object {
      _finish(
        active,
        DownloadProgress(
          downloadId: active.fileName,
          fileName: active.fileName,
          receivedBytes: active.receivedBytes,
          totalBytes: active.totalBytes,
          status: DownloadStatus.error,
          errorMessage: 'تعذّر إكمال التنزيل، حاول مرة أخرى.',
        ),
      );
    }
  }

  void _onPlatformProgress(DownloadProgress progress) {
    final _ActiveDownload? active = _active[progress.downloadId];
    if (active == null || active.finished) {
      return;
    }
    active.receivedBytes = progress.receivedBytes;
    active.totalBytes = progress.totalBytes;
    if (progress.status == DownloadStatus.downloading) {
      _publish(active, progress);
    }
    // الحالات النهائية تنشر من _run عند حسم مستقبل المنصة، حتى
    // لا تسبق إحداها الأخرى ولا تتكرر.
  }

  void _onPlatformError(Object error) {
    // أخطاء بث التقدم لا تلغي تنزيلاً؛ مستقبل كل تنزيل يحسمه.
  }

  void _publish(_ActiveDownload active, DownloadProgress progress) {
    if (_disposed) {
      return;
    }
    if (!active.controller.isClosed) {
      active.controller.add(progress);
    }
    if (!_allProgress.isClosed) {
      _allProgress.add(progress);
    }
  }

  void _finish(_ActiveDownload active, DownloadProgress progress) {
    if (active.finished) {
      return;
    }
    active.finished = true;
    _active.remove(active.fileName);
    _publish(active, progress);
    unawaited(active.controller.close());
  }

  /// يلغي تنزيلاً جارياً لهذا الملف ويحذف أثره الناقص؛ يعيد هل
  /// وجد تنزيلاً جارياً أصلاً. يصل الإلغاء لبث التقدم حالة نهائية.
  Future<bool> cancel(String fileName) async {
    final String cleanName = sanitizeFileName(fileName);
    if (!_active.containsKey(cleanName)) {
      return false;
    }
    return _platform.cancel(cleanName);
  }

  /// يفحص وجود ملف محفوظ بالاسم في Music/هامش المصحف ويعيد
  /// بياناته، أو `null` إن لم يوجد أو لم يكن مرئياً بعد إعادة
  /// تثبيت التطبيق قبل [requestMediaAccess].
  Future<DownloadedAudioFile?> findDownloaded(String fileName) {
    return _platform.find(sanitizeFileName(fileName));
  }

  /// يحذف ملفاً محفوظاً بالاسم من الذاكرة العامة؛ يعيد هل حذف
  /// فعلاً. يرمي [StateError] إن كان تنزيله جارياً، فألغِه أولاً.
  Future<bool> deleteDownloaded(String fileName) async {
    final String cleanName = sanitizeFileName(fileName);
    if (_active.containsKey(cleanName)) {
      throw StateError('التنزيل جارٍ لهذا الملف، ألغه قبل حذفه');
    }
    return _platform.delete(cleanName);
  }

  /// يطلب إذن قراءة الصوتيات المحفوظة عند الحاجة فقط، مثلاً بعد
  /// إعادة تثبيت التطبيق لرؤية ملفات منزلة سابقاً وحذفها. يعيد
  /// هل الإذن ممنوح الآن.
  Future<bool> requestMediaAccess() {
    return _platform.requestMediaAccess();
  }

  /// يحرر البثوث؛ للاختبارات وإغلاق التطبيق فقط.
  Future<void> dispose() async {
    _disposed = true;
    await _subscription.cancel();
    for (final _ActiveDownload active in _active.values) {
      await active.controller.close();
    }
    _active.clear();
    await _allProgress.close();
    if (identical(_instance, this)) {
      _instance = null;
    }
  }
}

final class _ActiveDownload {
  _ActiveDownload(this.fileName, this.controller);

  final String fileName;
  final StreamController<DownloadProgress> controller;

  /// بث التقدم نفسه يعاد لكل طالب للملف ذاته أثناء تنزيله.
  late final Stream<DownloadProgress> stream = controller.stream;
  int receivedBytes = 0;
  int? totalBytes;
  bool finished = false;
}
