/// خدمة الأذان الصوتي: تنزيل صوت المؤذن المختار مرة واحدة
/// إلى تخزين التطبيق الخاص، ثم تشغيله عند دخول وقت كل صلاة
/// من الملف المحلي وحده بلا إنترنت نهائياً.
///
/// لا صوت مضمناً في التطبيق حماية لحد ٢٥MB؛ الكتالوج
/// بيانات فقط في adhan_catalog.dart. اختيار مؤذن آخر ينزّل
/// صوته ويستبدل السابق، وإيقاف الأذان يلغي جدولته ويبقي
/// الملف حتى لا يعاد تنزيله عند إعادة التفعيل.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CalculationMethod, City;
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/core/notifications/notifications_service.dart';
import 'package:hamish_almushaf/features/prayer/adhan_catalog.dart';
import 'package:path_provider/path_provider.dart';

/// قناة تشغيل الأذان الأصلية للمعاينة والإيقاف من الواجهة؛
/// التشغيل عند وقت الصلاة نفسه من مستقبِل المنبه أصلياً
/// ولو كان التطبيق مغلقاً.
abstract final class AdhanChannel {
  static const String name = 'app.hamishalmushaf.quran/adhan';
}

/// حصيلة تنزيل أو تفعيل، بصدق كما حدثت.
final class AdhanResult {
  const AdhanResult({required this.ok, required this.messageAr});

  final bool ok;
  final String messageAr;
}

final class AdhanService {
  AdhanService({
    NotificationsService? notificationsService,
    Future<Directory> Function()? supportDirectory,
    HttpClient Function()? httpClient,
    MethodChannel? channel,
  })  : _notifications = notificationsService ?? NotificationsService(),
        _supportDirectory = supportDirectory ?? getApplicationSupportDirectory,
        _httpClient = httpClient ?? HttpClient.new,
        _channel = channel ?? const MethodChannel(AdhanChannel.name);

  final NotificationsService _notifications;
  final Future<Directory> Function() _supportDirectory;
  final HttpClient Function() _httpClient;
  final MethodChannel _channel;

  /// مجلد أصوات الأذان داخل تخزين التطبيق الخاص.
  Future<Directory> _adhanDirectory() async {
    final Directory support = await _supportDirectory();
    final Directory dir = Directory('${support.path}/adhan');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// مسار ملف مؤذن على الهاتف إن نزّل من قبل، وإلا null.
  /// ملف ناقص الحجم لا يعد منزّلاً.
  Future<String?> downloadedPath(AdhanMuezzin muezzin) async {
    final Directory dir = await _adhanDirectory();
    final File file =
        File('${dir.path}/${muezzin.id}.${muezzin.fileExtension}');
    if (file.existsSync() && file.lengthSync() > 50 * 1024) {
      return file.path;
    }
    return null;
  }

  /// هل صوت المؤذن على الهاتف الآن؟
  Future<bool> isDownloaded(AdhanMuezzin muezzin) async =>
      await downloadedPath(muezzin) != null;

  /// ينزّل صوت المؤذن مرة واحدة بمتابعة تقدم ٠..١، ويتحقق
  /// من حجمه وبصمة صوته قبل اعتماده؛ الفاسد يحذف ولا يفعّل
  /// أذاناً صامتاً. يعيد مسار الملف أو null عند الفشل.
  Future<String?> download(
    AdhanMuezzin muezzin, {
    void Function(double fraction)? onProgress,
  }) async {
    final String? existing = await downloadedPath(muezzin);
    if (existing != null) {
      onProgress?.call(1);
      return existing;
    }
    final Directory dir = await _adhanDirectory();
    final File target =
        File('${dir.path}/${muezzin.id}.${muezzin.fileExtension}');
    final File partial = File('${target.path}.part');
    final HttpClient client = _httpClient();
    try {
      final HttpClientRequest request =
          await client.getUrl(Uri.parse(muezzin.audioUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'HamishAlMushaf');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        return null;
      }
      final int total = response.contentLength;
      int received = 0;
      final IOSink sink = partial.openWrite();
      await for (final List<int> chunk in response) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          onProgress?.call((received / total).clamp(0, 1).toDouble());
        }
      }
      await sink.close();
      if (received < 50 * 1024 || !await _looksLikeAudio(partial)) {
        await partial.delete();
        return null;
      }
      await partial.rename(target.path);
      onProgress?.call(1);
      return target.path;
    } on Object {
      if (partial.existsSync()) {
        await partial.delete();
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// بصمة بداية الملف: MP3 أو Ogg أو WebM؛ صفحة خطأ HTML
  /// لا تمر أبداً كأنها أذان.
  Future<bool> _looksLikeAudio(File file) async {
    final List<int> head = await file.openRead(0, 12).first;
    if (head.length < 4) {
      return false;
    }
    final String magic = String.fromCharCodes(head.take(4));
    if (magic == 'OggS' || magic == 'ID3\u0003' || magic.startsWith('ID3')) {
      return true;
    }
    // MP3 بلا وسم: إطار يبدأ بـ 0xFF ثم بتات تزامن.
    if (head[0] == 0xFF && (head[1] & 0xE0) == 0xE0) {
      return true;
    }
    // WebM: توقيع EBML.
    return head[0] == 0x1A && head[1] == 0x45 && head[2] == 0xDF;
  }

  /// الإعدادات الحالية كما هي محفوظة.
  Future<NotificationSettings> settings() => _notifications.loadSettings();

  /// يفعّل الأذان بصوت مؤذن منزّل ويعيد جدولة المواقيت
  /// بمدينة المستخدم وطريقته الحالية؛ إذن الإشعارات يطلب
  /// هنا لأنه فعل تفعيل صريح من المستخدم.
  Future<AdhanResult> enable({
    required AdhanMuezzin muezzin,
    required String filePath,
    required City city,
    required CalculationMethod method,
    required int asrFactor,
  }) async {
    final NotificationSettings current = await settings();
    final NotificationSettings next = current.copyWith(
      adhanEnabled: true,
      adhanMuezzinId: muezzin.id,
      adhanFilePath: filePath,
      adhanMuezzinNameAr: muezzin.nameAr,
    );
    final NotificationsApplyResult result = await _notifications.applySettings(
      next,
      city: city,
      method: method,
      asrFactor: asrFactor,
    );
    if (!result.permissionStatus.notificationsGranted) {
      return const AdhanResult(
        ok: false,
        messageAr: 'حفظ اختيار المؤذن، لكن إذن الإشعارات مرفوض '
            'فلن يظهر تنبيه الصلاة حتى تمنحه من إعدادات الهاتف',
      );
    }
    if (!result.permissionStatus.exactAlarmsAllowed) {
      return const AdhanResult(
        ok: true,
        messageAr: 'فعّل الأذان، لكن إذن المنبهات الدقيقة غير ممنوح '
            'فقد يؤخر النظام الأذان عن وقته؛ امنحه من إعدادات الإشعارات',
      );
    }
    return AdhanResult(
      ok: true,
      messageAr: 'فعّل أذان ${muezzin.nameAr} عند دخول وقت كل صلاة، '
          'ويعمل الآن بلا إنترنت',
    );
  }

  /// يوقف الأذان وحده ويبقي تنبيهات الصلاة كما هي، ويعيد
  /// الجدولة فتلغى منبهات الأذان فوراً.
  Future<void> disable({
    required City city,
    required CalculationMethod method,
    required int asrFactor,
  }) async {
    await stopAll();
    final NotificationSettings current = await settings();
    await _notifications.applySettings(
      current.copyWith(adhanEnabled: false),
      city: city,
      method: method,
      asrFactor: asrFactor,
      requestPermissionIfNeeded: false,
    );
  }

  /// معاينة صوت منزّل من الواجهة بنفس مشغل الأذان الأصلي.
  Future<bool> preview(String filePath, String muezzinNameAr) async {
    try {
      return await _channel.invokeMethod<bool>(
            'preview',
            <String, Object?>{
              'filePath': filePath,
              'muezzinNameAr': muezzinNameAr,
            },
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// إيقاف المعاينة وحدها؛ لا يقطع أذان صلاة يعزف الآن.
  Future<void> stopPreview() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } on PlatformException {
      // لا مشغل يعمل؛ الإيقاف تحصيل حاصل.
    } on MissingPluginException {
      // منصة بلا قناة أذان؛ لا شيء يوقف.
    }
  }

  /// إيقاف أي أذان يعزف الآن، عند إيقاف المستخدم الأذان
  /// الصوتي نفسه صراحة من ورقة المؤذنين.
  Future<void> stopAll() async {
    try {
      await _channel.invokeMethod<bool>('stopAll');
    } on PlatformException {
      // لا مشغل يعمل؛ الإيقاف تحصيل حاصل.
    } on MissingPluginException {
      // منصة بلا قناة أذان؛ لا شيء يوقف.
    }
  }
}
