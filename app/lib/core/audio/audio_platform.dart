/// عقود المنصة المجردة لمحرك الصوت والتنزيل.
///
/// الخدمات تعتمد على هذه الواجهات فقط، فيمكن اختبار منطق الحالة
/// والانتقال التلقائي والتنزيل بمحاكاة كاملة دون جهاز. التنفيذ
/// الحقيقي في `method_channel_audio_platform.dart` ويقابله كود
/// Kotlin أصلي بلا أي تبعية خارجية: خدمة أمامية واحدة بمشغل
/// واحد وإشعار تحكم، تعمل داخل التطبيق وفي الخلفية وبعد
/// الخروج منه، وحالتها هي حالة الشاشات نفسها.
library;

import 'package:hamish_almushaf/core/audio/audio_models.dart';

/// حدث من المشغل الأصلي إلى خدمة المشغل.
sealed class EngineEvent {
  const EngineEvent();
}

/// تغيّرت حالة المشغل الأصلي أو موضعه أو مدته.
///
/// يحمل [track] المقطع الحالي كما يعرفه الأصلي، فإذا انتقل
/// الأصلي وحده إلى التالي أو السابق من إشعار التحكم أو سماعة
/// الرأس تبنّت الخدمة المقطع الجديد فلا تنفصل حالة الشاشات عن
/// حالة الخلفية أبداً.
final class EngineStateEvent extends EngineEvent {
  const EngineStateEvent({
    required this.status,
    required this.position,
    required this.duration,
    this.trackId,
    this.track,
    this.speed = 1,
    this.hasNext = false,
    this.hasPrevious = false,
    this.queueIndex = -1,
    this.queueLength = 0,
    this.bufferedPosition = Duration.zero,
    this.buffering = false,
  });

  /// الحالة الجديدة كما يراها المشغل الأصلي.
  final PlaybackStatus status;

  /// الموضع الحالي داخل المقطع.
  final Duration position;

  /// مدة المقطع الكلية، وصفر إن لم تعرف بعد.
  final Duration duration;

  /// معرّف المقطع الحالي عند الأصلي إن أرسله.
  final String? trackId;

  /// المقطع الحالي كاملاً عند الأصلي إن أرسله، لتبنّي انتقال
  /// الخلفية (التالي/السابق من الإشعار) في حالة واحدة.
  final AudioTrack? track;

  /// بيانات المشغل الكاملة من الأصلي نفسه، حتى لا تختلف
  /// الشاشات عن الإشعار وشاشة القفل والودجت.
  final double speed;
  final bool hasNext;
  final bool hasPrevious;
  final int queueIndex;
  final int queueLength;
  final Duration bufferedPosition;

  /// بيانات الصوت توقفت مؤقتاً وهو في حالة تشغيل عند الأصلي؛
  /// الموضع المبلغ لا يتقدم حتى تنتهي، فتقف المتابعة عنده.
  final bool buffering;
}

/// انتهى المقطع الحالي طبيعياً حتى آخره، ولم ينتقل الأصلي
/// وحده إلى مقطع تالٍ في قائمته.
final class EngineCompletedEvent extends EngineEvent {
  const EngineCompletedEvent({
    required this.position,
    required this.duration,
    this.trackId,
  });

  /// الموضع النهائي، وهو المدة عادة.
  final Duration position;

  /// مدة المقطع الكلية.
  final Duration duration;

  /// معرّف المقطع المنتهي إن أرسله الأصلي.
  final String? trackId;
}

/// تعذّر على المشغل الأصلي متابعة المقطع الحالي.
final class EngineErrorEvent extends EngineEvent {
  const EngineErrorEvent({required this.message, this.code, this.trackId});

  /// رسالة عربية صالحة للعرض.
  final String message;

  /// رمز تقني ثابت للتشخيص.
  final String? code;

  /// معرّف المقطع الذي أخطأ إن أرسله الأصلي، فلا يخطئ مقطع
  /// جديد بخطأ متأخر من مقطع استبدل.
  final String? trackId;
}

/// طلب تحكم من خارج التطبيق (إشعار أو سماعة) لا يملك الأصلي
/// مقطعاً له في قائمته، فتقرره الخدمة بردّ نداء التالي أو
/// السابق أو سجل ما شغّل. [command] إما `next` أو `previous`.
final class EngineCommandEvent extends EngineEvent {
  const EngineCommandEvent(this.command);

  /// `next` أو `previous`.
  final String command;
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

  /// يوقف الصوت ويغلق المشغل في كل مكان معاً: لا مقطع يبقى
  /// في إشعار التحكم أو شاشة القفل أو الجلسة المحفوظة، فلا
  /// حالة ظاهرة في موضع ومخفية في آخر.
  Future<void> stop();

  /// ينقل موضع التشغيل داخل المقطع الحالي.
  Future<void> seek(Duration position);

  /// يضبط سرعة التشغيل بين 0.5 و2.
  Future<void> setSpeed(double speed);

  /// يحرر المشغل الأصلي وموارده.
  Future<void> dispose();
}

/// عقد قائمة التشغيل عند الأصلي، فوق عقد المشغل الأساسي.
///
/// به يعرف الأصلي التالي والسابق فينتقل إليهما من إشعار
/// التحكم وسماعة الرأس وعند انتهاء المقطع ولو أغلق التطبيق
/// وخرج المستخدم منه، ثم يخبر الخدمة بالمقطع الجديد في حدث
/// الحالة فتبقى حالة واحدة. منصة بلا هذا العقد (محاكاة
/// الاختبارات) تعمل بالعقد الأساسي وانتقال الخدمة وحده.
abstract interface class QueueAudioEnginePlatform extends AudioEnginePlatform {
  /// يضبط قائمة التشغيل كاملة ويحمّل مقطع [index] منها،
  /// ويبدأ صوته إن كان [autoplay].
  Future<void> setQueue(
    List<AudioTrack> tracks,
    int index, {
    bool autoplay = true,
  });

  /// يضبط جاري المقطع الحالي وحدهما: السابق والتالي حول
  /// [currentId]، بلا مقاطعة ما يعمل الآن. به تسبق الخدمة
  /// حلّ التالي والسابق وترسلهما للأصلي قبل الحاجة إليهما.
  Future<void> setQueueContext({
    required String currentId,
    AudioTrack? previous,
    AudioTrack? next,
  });

  /// المقطع التالي في قائمة الأصلي، أو طلب تحكم للخدمة إن
  /// لم يوجد تالٍ معروف عنده.
  Future<void> next();

  /// المقطع السابق في قائمة الأصلي، أو إعادة أول الحالي إن
  /// تجاوز موضعه ثواني، أو طلب تحكم للخدمة إن لم يوجد سابق.
  Future<void> previous();
}

/// عقد التنزيل إلى ذاكرة الهاتف العامة الظاهرة في
/// Music/هامش المصحف، بحيث يبقى الملف بعد حذف التطبيق.
abstract interface class DownloadPlatform {
  /// تقدم كل التنزيلات الجارية والمنتهية، يرشّح بمعرّف التنزيل.
  Stream<DownloadProgress> get progress;

  /// ينزّل [url] إلى [fileName] في المجلد العام، ويكمل بالملف
  /// المحفوظ أو يرمي [AudioException]. التقدم يصل عبر [progress]،
  /// والإلغاء يرمي برمز `cancelled`. [headers] ترويسات المصدر
  /// عند حاجته، مثل Referer الذي يشترطه IslamWeb وإلا ردّ
  /// صفحة لا صوتاً فلا يحفظها التنزيل على أنها تلاوة.
  ///
  /// إن وجد ملف بالاسم نفسه استبدل بالتنزيل الجديد عند اكتماله.
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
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

/// قدرة إضافية لمنصة التنزيل: حفظ ملف محلي جاهز على الهاتف
/// (ملف آية مفرد جلب بنطاقه من حزمة مصدره وتحقق من بصمته)
/// إلى المجلد العام نفسه بايتاً ببايت بلا أي تعديل، فلا
/// يحتاج رابطاً مباشراً ولا يعاد جلبه. عقد منفصل حتى لا
/// تنكسر منصات لا تدعمه؛ خدمة التنزيل تتحقق منه قبل النداء.
abstract interface class LocalFileDownloadPlatform {
  /// ينسخ [sourcePath] إلى [fileName] في Music/هامش المصحف
  /// ويكمل بالملف المحفوظ أو يرمي [AudioException]، والتقدم
  /// والإلغاء كما في [DownloadPlatform.start].
  Future<DownloadedAudioFile> saveLocalFile({
    required String downloadId,
    required String sourcePath,
    required String fileName,
    String? title,
    String? artist,
  });
}
