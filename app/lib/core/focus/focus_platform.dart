import 'package:hamish_almushaf/core/focus/focus_models.dart';

/// عقد منصة وضع التركيز الصارم؛ تنفيذه الأصلي في أندرويد
/// عبر MethodChannel باسم `app.hamishalmushaf.quran/focus`
/// (العقد الكامل في README.md بجانب هذا الملف).
abstract interface class FocusPlatform {
  /// حالة الأذونات الستة الآن، بلا طلب أي منها.
  Future<FocusPermissionStatus> permissionStatus();

  /// يفتح صفحة الإذن في الإعدادات مباشرة، أو نافذة الإشعارات
  /// النظامية. لا يستدعى إلا عند أول ضغط على البدء، واحداً
  /// واحداً بعد شرح. يعيد هل انطلق الطلب أو فتحت الصفحة؛
  /// المنح يتحقق منه بإعادة [permissionStatus] عند العودة.
  Future<bool> openPermissionSettings(FocusPermission permission);

  /// التطبيقات القابلة للفتح للاختيار منها، موسومة بما لا
  /// يحظر أبداً (مكالمات وطوارئ ومنبهات ومواقيت ونظام).
  Future<List<FocusAppInfo>> launchableApps();

  /// يبدأ جلسة حظر حقيقية بخدمة أمامية تراقب التطبيق الأمامي.
  /// يرمي [FocusException] برمز ثابت إن نقص إذن إلزامي أو لم
  /// يبق تطبيق يجوز حظره أو خرجت المدة عن حدها.
  Future<FocusSessionStatus> startSession(FocusStartRequest request);

  /// طلب إنهاء قديم التوافق فقط: أثناء جلسة سارية يرفض دائماً
  /// بـSESSION_LOCKED_UNTIL_END ولا يغير شيئاً، وإن لم توجد
  /// جلسة أعاد الحالة الخاملة. لا توجد طريقة إيقاف مبكر.
  Future<FocusSessionStatus> stopSession();

  /// حالة الجلسة، ويستأنفها الأصلي إن قتلت خدمتها واجهة
  /// المصنّع أو حجب بدؤها التلقائي بعد الإقلاع.
  Future<FocusSessionStatus> sessionStatus();
}

/// خطأ تركيز برمز ثابت من الأصلي أو من التحقق المحلي.
final class FocusException implements Exception {
  const FocusException(this.code, this.messageAr);

  /// PERMISSION_MISSING أو NO_BLOCKED_APPS أو INVALID_DURATION
  /// أو INVALID_PERMISSION أو PLATFORM_UNAVAILABLE أو
  /// SESSION_LOCKED_UNTIL_END أو SESSION_ALREADY_ACTIVE.
  final String code;
  final String messageAr;

  @override
  String toString() => 'FocusException($code): $messageAr';
}
