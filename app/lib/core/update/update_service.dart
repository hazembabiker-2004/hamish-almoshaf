/// خدمة تحديث «هامش المصحف» داخل التطبيق: فحص أحدث
/// إصدار رسمي، وتنزيل ملفه داخل التطبيق بتقدم ظاهر
/// وإلغاء، وتحقق الحجم وبصمة SHA-256 المعلنة قبل أي
/// تثبيت. لا تفتح GitHub ولا Google Play ولا أي متصفح؛
/// التثبيت وحده يمر بمثبت نظام Android بعد تحقق الأصلي
/// من الحزمة ورقم البناء وتوقيع الشهادة (update_platform).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hamish_almushaf/core/update/update_models.dart';
import 'package:hamish_almushaf/core/update/update_platform.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// جالب JSON قابل للحقن في الاختبارات بلا شبكة.
typedef UpdateJsonFetcher = Future<Object?> Function(Uri uri);

/// فاتح تيار تنزيل قابل للحقن في الاختبارات بلا شبكة.
typedef UpdateDownloadOpener = Future<UpdateDownloadStream> Function(Uri uri);

/// تيار بايتات التنزيل وحجمه الكلي إن أعلنه الخادم.
final class UpdateDownloadStream {
  const UpdateDownloadStream({required this.bytes, this.totalBytes});

  final Stream<List<int>> bytes;
  final int? totalBytes;
}

/// تقدم تنزيل واحد: ما نزل من الحجم المعلن كله.
final class UpdateDownloadProgress {
  const UpdateDownloadProgress({
    required this.receivedBytes,
    required this.totalBytes,
  });

  final int receivedBytes;
  final int totalBytes;

  /// النسبة 0..1، وصفر إن لم يعرف الحجم.
  double get fraction =>
      totalBytes <= 0 ? 0 : (receivedBytes / totalBytes).clamp(0, 1);
}

/// إلغاء تنزيل جارٍ بضغط المستخدم.
final class UpdateCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

/// فشل تنزيل أو تحقق، برسالة عربية بسيطة صادقة.
final class UpdateDownloadException implements Exception {
  const UpdateDownloadException(this.messageAr);

  final String messageAr;

  @override
  String toString() => messageAr;
}

/// خدمة الفحص والتنزيل والتحقق، بلا واجهة.
final class AppUpdateService {
  AppUpdateService({
    UpdateJsonFetcher? jsonFetcher,
    UpdateDownloadOpener? downloadOpener,
    Future<Directory> Function()? updatesDirectory,
  })  : _jsonFetcher = jsonFetcher ?? _fetchJson,
        _downloadOpener = downloadOpener ?? _openDownload,
        _updatesDirectory = updatesDirectory ?? _defaultUpdatesDirectory;

  final UpdateJsonFetcher _jsonFetcher;
  final UpdateDownloadOpener _downloadOpener;
  final Future<Directory> Function() _updatesDirectory;

  static const String _lastCheckKey = 'hamish_update_last_check_ms';
  static const String _dismissedKey = 'hamish_update_dismissed_version';

  /// مهلة الفحص التلقائي عند فتح التطبيق، فلا طلب شبكة
  /// عند كل فتح؛ الفحص اليدوي من الإعدادات بلا مهلة.
  static const Duration autoCheckInterval = Duration(hours: 12);

  /// يفحص أحدث إصدار رسمي ويقارنه بالمثبت [current].
  /// الفشل نتيجة صادقة لا استثناء، فلا يكسر فتح التطبيق.
  Future<UpdateCheckResult> check(AppVersionNumber current) async {
    if (!kInAppUpdateEnabled) {
      return UpdateUpToDate(current);
    }
    try {
      final Object? json = await _jsonFetcher(latestReleaseApiUri)
          .timeout(const Duration(seconds: 20));
      final AppUpdateRelease? release = parseLatestReleaseJson(json);
      if (release == null) {
        return const UpdateCheckFailed(
          'تعذر قراءة أحدث إصدار الآن. حاول مرة أخرى بعد قليل.',
        );
      }
      if (!release.isNewerThan(current)) {
        return UpdateUpToDate(current);
      }
      return UpdateAvailable(release);
    } on TimeoutException {
      return const UpdateCheckFailed(
        'طال الاتصال بمصدر التحديث. تحقق من الإنترنت وحاول مرة أخرى.',
      );
    } on Object {
      return const UpdateCheckFailed(
        'تعذر فحص التحديث الآن. تحقق من الإنترنت وحاول مرة أخرى.',
      );
    }
  }

  /// هل حان الفحص التلقائي عند هذا الفتح؟
  Future<bool> shouldAutoCheck({DateTime? now}) async {
    if (!kInAppUpdateEnabled) {
      return false;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int last = prefs.getInt(_lastCheckKey) ?? 0;
      final int at = (now ?? DateTime.now()).millisecondsSinceEpoch;
      return at - last >= autoCheckInterval.inMilliseconds;
    } on Object {
      return false;
    }
  }

  /// يسجل وقت فحص فعلي حتى لا يتكرر تلقائياً بلا داعٍ.
  Future<void> markChecked({DateTime? now}) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _lastCheckKey,
        (now ?? DateTime.now()).millisecondsSinceEpoch,
      );
    } on Object {
      // تعذر الحفظ لا يكسر الفحص ولا التطبيق.
    }
  }

  /// أجّل المستخدم هذا الإصدار بعينه؛ إصدار أحدث منه
  /// يعرض من جديد، والفحص اليدوي يعرضه دائماً.
  Future<void> dismissVersion(AppVersionNumber version) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dismissedKey, version.toString());
    } on Object {
      // تعذر الحفظ لا يكسر شيئاً.
    }
  }

  /// هل أجّل المستخدم هذا الإصدار بعينه من قبل؟
  Future<bool> isDismissed(AppVersionNumber version) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getString(_dismissedKey) == version.toString();
    } on Object {
      return false;
    }
  }

  /// ينزّل ملف الإصدار داخل التطبيق بتقدم [onProgress]،
  /// ويتحقق من حجمه المعلن وبصمته المعلنة إن وجدت،
  /// ويعيد ملفاً جاهزاً لتحقق الأصلي ثم مثبت النظام.
  /// أي فشل أو إلغاء يحذف الجزئي فلا يبقى ملف ناقص
  /// يظن جاهزاً. ملف سابق مكتمل متحقق يعاد استعماله.
  Future<File> download(
    AppUpdateRelease release, {
    void Function(UpdateDownloadProgress progress)? onProgress,
    UpdateCancelToken? cancelToken,
  }) async {
    if (!isAllowedUpdateUri(release.asset.downloadUri)) {
      throw const UpdateDownloadException(
        'رابط التحديث ليس من المصدر الرسمي، فأوقفنا التنزيل.',
      );
    }
    final Directory dir = await _updatesDirectory();
    dir.createSync(recursive: true);
    final String safeName =
        release.asset.name.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_');
    final File target = File(
      '${dir.path}/hamish-${release.version}-$safeName',
    );
    if (target.existsSync() &&
        await _verifyFile(target, release, deleteOnMismatch: true)) {
      onProgress?.call(
        UpdateDownloadProgress(
          receivedBytes: release.asset.sizeBytes,
          totalBytes: release.asset.sizeBytes,
        ),
      );
      return target;
    }
    final File partial = File('${target.path}.part');
    if (partial.existsSync()) {
      partial.deleteSync();
    }
    final UpdateDownloadStream stream =
        await _downloadOpener(release.asset.downloadUri);
    final IOSink sink = partial.openWrite();
    int received = 0;
    try {
      await for (final List<int> chunk in stream.bytes) {
        if (cancelToken?.isCancelled ?? false) {
          throw const UpdateDownloadException('ألغيت التنزيل.');
        }
        received += chunk.length;
        if (received > release.asset.sizeBytes) {
          throw const UpdateDownloadException(
            'حجم الملف المنزّل لا يطابق المعلن، فحذفناه ولم نثبّت شيئاً.',
          );
        }
        sink.add(chunk);
        onProgress?.call(
          UpdateDownloadProgress(
            receivedBytes: received,
            totalBytes: release.asset.sizeBytes,
          ),
        );
      }
      await sink.flush();
      await sink.close();
    } on Object {
      try {
        await sink.close();
      } on Object {
        // الإغلاق الثاني بعد خطأ لا يخفي السبب الأصلي.
      }
      if (partial.existsSync()) {
        partial.deleteSync();
      }
      rethrow;
    }
    if (!await _verifyFile(partial, release, deleteOnMismatch: true)) {
      throw const UpdateDownloadException(
        'بصمة الملف المنزّل لا تطابق المعلنة، فحذفناه ولم نثبّت شيئاً.',
      );
    }
    if (target.existsSync()) {
      target.deleteSync();
    }
    return partial.renameSync(target.path);
  }

  /// تحقق الحجم المعلن وبصمة SHA-256 المعلنة إن وجدت.
  Future<bool> _verifyFile(
    File file,
    AppUpdateRelease release, {
    required bool deleteOnMismatch,
  }) async {
    bool ok = file.lengthSync() == release.asset.sizeBytes;
    final String? expected = release.asset.sha256;
    if (ok && expected != null) {
      final Digest digest = await sha256.bind(file.openRead()).first;
      ok = digest.toString() == expected;
    }
    if (!ok && deleteOnMismatch && file.existsSync()) {
      file.deleteSync();
    }
    return ok;
  }

  static Future<Directory> _defaultUpdatesDirectory() async {
    // المجلد من الأصلي نفسه حتى يطابق ما يقبله تحقق
    // التثبيت حرفياً؛ ودعم التطبيق بديل عند غياب القناة.
    final String? native = await AppUpdatePlatform().updatesDirectory();
    if (native != null && native.isNotEmpty) {
      return Directory(native);
    }
    final Directory support = await getApplicationSupportDirectory();
    return Directory('${support.path}/updates');
  }

  static HttpClient _client() {
    return HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..userAgent = 'HamishAlmushaf-Update';
  }

  /// كل تحويلة في الطريق يجب أن تبقى على مضيف رسمي.
  static void _ensureRedirectsAllowed(HttpClientResponse response) {
    for (final RedirectInfo redirect in response.redirects) {
      if (!isAllowedUpdateUri(redirect.location)) {
        throw const UpdateDownloadException(
          'حوّل مصدر التحديث إلى مكان غير رسمي، فأوقفنا التنزيل.',
        );
      }
    }
  }

  static Future<Object?> _fetchJson(Uri uri) async {
    final HttpClient client = _client();
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers
          .set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 20));
      _ensureRedirectsAllowed(response);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${response.statusCode}', uri: uri);
      }
      final String body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 20));
      return jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }

  static Future<UpdateDownloadStream> _openDownload(Uri uri) async {
    final HttpClient client = _client();
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 30));
      _ensureRedirectsAllowed(response);
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateDownloadException(
          'تعذر تنزيل التحديث الآن (رد ${response.statusCode}). '
          'حاول مرة أخرى.',
        );
      }
      final int total = response.contentLength;
      // العميل يغلق عند انتهاء التيار أو خطئه، فلا اتصال
      // معلق بعد إلغاء أو اكتمال.
      final Stream<List<int>> bytes = response.transform(
        StreamTransformer<List<int>, List<int>>.fromHandlers(
          handleDone: (EventSink<List<int>> sink) {
            sink.close();
            client.close(force: true);
          },
          handleError: (
            Object error,
            StackTrace stack,
            EventSink<List<int>> sink,
          ) {
            sink.addError(error, stack);
            client.close(force: true);
          },
        ),
      );
      return UpdateDownloadStream(
        bytes: bytes,
        totalBytes: total > 0 ? total : null,
      );
    } on Object {
      client.close(force: true);
      rethrow;
    }
  }
}
