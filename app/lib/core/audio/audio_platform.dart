/// عقود المنصة المجردة لمحرك الصوت والتنزيل.
///
/// الخدمات تعتمد على هذه الواجهات فقط، فيمكن اختبار منطق الحالة
/// والانتقال التلقائي والتنزيل بمحاكاة كاملة دون جهاز. التنفيذ
/// الحقيقي في `method_channel_audio_platform.dart` ويقابله كود
/// Kotlin أصلي بلا أي تبعية خارجية.
library;

import 'package:hamish_almushaf/core/audio/audio_models.dart';

/// حدث من المشغل الأصلي إلى خدمة المشغل.
sealed class EngineEvent {
  const EngineEvent();
}

/// تغيّرت حالة المشغل الأصلي أو موضعه أو مدته.
final class EngineStateEvent extends EngineEvent {
  const EngineStateEvent({
    required this.status,
    required this.position,
    required this.duration,
  });

  /// الحالة الجديدة كما يراها المشغل الأصلي.
  final PlaybackStatus status;

  /// الموضع الحالي داخل المقطع.
  final Duration position;

  /// مدة المقطع الكلية، وصفر إن لم تعرف بعد.
  final Duration duration;
}

/// انتهى المقطع الحالي طبيعياً حتى آخره.
final class EngineCompletedEvent extends EngineEvent {
  const EngineCompletedEvent({
    required this.position,
    required this.duration,
  });

  /// الموضع النهائي، وهو المدة عادة.
  final Duration position;

  /// مدة المقطع الكلية.
  final Duration duration;
}

/// تعذّر على المشغل الأصلي متابعة المقطع الحالي.
final class EngineErrorEvent extends EngineEvent {
  const EngineErrorEvent({required this.message, this.code});

  /// رسالة عربية صالحة للعرض.
  final String message;

  /// رمز تقني ثابت للتشخيص.
  final String? code;
}

/// عقد المشغل الأصلي: مقطع واحد في كل مرة، وأوامر مباشرة،
/// وأحداث حالة وموضع ومدة عبر [events].
abstract interface class AudioEnginePlatform {
  /// أحداث الحالة والموضع والانتهاء والخطأ.
  Stream<EngineEvent> get events;

  /// يحمّل مقطعاً جديداً ويستبدل الحالي، دون بدء الصوت وحده.
  Future<void> load(AudioTrack track);

  /// يبدأ الصوت أو يستأنفه من موضعه؛ إن كان التحميل جارياً بدأ
  /// الصوت فور جاهزية المقطع.
  Future<void> play();

  /// يوقف الصوت مؤقتاً في موضعه.
  Future<void> pause();

  /// يوقف الصوت ويعود لأول المقطع مع بقائه محمّلاً.
  Future<void> stop();

  /// ينقل موضع التشغيل داخل المقطع الحالي.
  Future<void> seek(Duration position);

  /// يضبط سرعة التشغيل بين 0.5 و2.
  Future<void> setSpeed(double speed);

  /// يحرر المشغل الأصلي وموارده.
  Future<void> dispose();
}

/// عقد التنزيل إلى ذاكرة الهاتف العامة الظاهرة في
/// Music/هامش المصحف، بحيث يبقى الملف بعد حذف التطبيق.
abstract interface class DownloadPlatform {
  /// تقدم كل التنزيلات الجارية والمنتهية، يرشّح بمعرّف التنزيل.
  Stream<DownloadProgress> get progress;

  /// ينزّل [url] إلى [fileName] في المجلد العام، ويكمل بالملف
  /// المحفوظ أو يرمي [AudioException]. التقدم يصل عبر [progress]،
  /// والإلغاء يرمي برمز `cancelled`.
  ///
  /// إن وجد ملف بالاسم نفسه استبدل بالتنزيل الجديد عند اكتماله.
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
  });

  /// يلغي تنزيلاً جارياً ويحذف أثره الناقص؛ يعيد هل وجد تنزيلاً
  /// جارياً بهذا المعرّف أصلاً.
  Future<bool> cancel(String downloadId);

  /// يبحث عن ملف محفوظ بالاسم في المجلد العام، ويعيد `null` إن
  /// لم يوجد أو لم يكن مرئياً للتطبيق بعد إعادة تثبيته قبل منح
  /// إذن قراءة الصوتيات عبر [requestMediaAccess].
  Future<DownloadedAudioFile?> find(String fileName);

  /// يحذف ملفاً محفوظاً بالاسم؛ يعيد هل حذف فعلاً. على Android
  /// الحديث قد يعرض النظام تأكيداً للمستخدم إن كان الملف من
  /// تثبيت سابق للتطبيق.
  Future<bool> delete(String fileName);

  /// يطلب إذن قراءة الصوتيات المحفوظة في الذاكرة العامة عند
  /// الحاجة إليه فقط، مثلاً بعد إعادة تثبيت التطبيق لرؤية ملفات
  /// منزلة سابقاً. يعيد هل الإذن ممنوح الآن.
  Future<bool> requestMediaAccess();
}
