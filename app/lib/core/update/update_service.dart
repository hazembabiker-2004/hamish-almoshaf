/// خدمة تحديث «هامش المصحف» عبر Google Play وحده:
/// اختيار تدفق Play In-App Updates الرسمي مرناً أو
/// فورياً بحسب تصنيف الإصدار وأولويته في Play، ومهلة
/// الفحص التلقائي عند الفتح، وتأجيل إصدار بعينه.
///
/// لا فحص GitHub ولا تنزيل APK ولا مثبت نظام هنا ولا
/// في أي مكان: كل إصدار كبيراً أو صغيراً ينشر في
/// GitHub أيضاً، لكن تحديث التطبيق نفسه من Google
/// Play وحده داخل التطبيق، وإشعار Firebase يعلن
/// الميزة القادمة وتصنيفها فقط.
library;

import 'package:hamish_almushaf/core/update/update_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خدمة قرار التحديث ومهلته وتأجيله، بلا واجهة وبلا شبكة.
final class AppUpdateService {
  AppUpdateService();

  static const String _lastCheckKey = 'hamish_play_update_last_check_ms';
  static const String _dismissedKey = 'hamish_play_update_dismissed_code';

  /// مهلة الفحص التلقائي عند فتح التطبيق، فلا إزعاج
  /// عند كل فتح؛ الفحص اليدوي من الإعدادات بلا مهلة،
  /// وتحديث Play جارٍ أو منزل يظهر فوراً بلا مهلة.
  static const Duration autoCheckInterval = Duration(hours: 12);

  /// أولوية Play التي يعامل عندها التحديث كبيراً فورياً
  /// ولو أعلن الإشعار تصنيفه بسيطاً؛ إرشاد Play الرسمي
  /// أن الأولوية العالية (4 فأكثر من 5) للفوري.
  static const int immediatePriority = 4;

  /// أيام بقاء التحديث متاحاً في Play بلا تحديث، بعدها
  /// يصعّد البسيط المرن إلى فوري عند فتح التطبيق حتى
  /// لا يبقى المستخدم على نسخة قديمة طويلاً.
  static const int escalateAfterStalenessDays = 7;

  /// يختار تدفق Play بحسب حجم الإصدار وتصنيفه: الكبير
  /// المعلن في إشعار الميزة أو عالي الأولوية في Play
  /// فوري، والبسيط مرن ينزّل في الخلفية بلا إغلاق،
  /// وبسيط طال بقاؤه متاحاً يصعّد فورياً. إن لم يسمح
  /// Play بالمختار سمح بالآخر وحده إن أتاحه، فلا يبدأ
  /// تدفق يرفضه Play ولا يترك تحديث متاح بلا طريق.
  PlayUpdateFlow? chooseFlow(
    PlayUpdateState state, {
    FeatureAnnouncement? announcement,
  }) {
    if (!state.updateAvailable &&
        state.availability != PlayUpdateAvailability.inProgress) {
      return null;
    }
    final bool major = announcement?.kind == UpdateKind.major ||
        state.updatePriority >= immediatePriority ||
        (state.stalenessDays ?? 0) >= escalateAfterStalenessDays;
    final PlayUpdateFlow preferred =
        major ? PlayUpdateFlow.immediate : PlayUpdateFlow.flexible;
    if (state.allows(preferred)) {
      return preferred;
    }
    final PlayUpdateFlow other = preferred == PlayUpdateFlow.immediate
        ? PlayUpdateFlow.flexible
        : PlayUpdateFlow.immediate;
    return state.allows(other) ? other : null;
  }

  /// هل حان الفحص التلقائي عند هذا الفتح؟
  Future<bool> shouldAutoCheck({DateTime? now}) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int last = prefs.getInt(_lastCheckKey) ?? 0;
      final int at = (now ?? DateTime.now()).millisecondsSinceEpoch;
      return at - last >= autoCheckInterval.inMilliseconds;
    } on Object {
      return false;
    }
  }

  /// يسجل وقت فحص Play فعلي حتى لا يتكرر تلقائياً بلا داعٍ.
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

  /// أجّل المستخدم إصدار Play هذا بعينه برقم بنائه؛
  /// إصدار أحدث منه يعرض من جديد، والفحص اليدوي من
  /// الإعدادات يعرضه دائماً، والمنزّل الجاهز لا يؤجل.
  Future<void> dismissVersionCode(int versionCode) async {
    if (versionCode <= 0) {
      return;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_dismissedKey, versionCode);
    } on Object {
      // تعذر الحفظ لا يكسر شيئاً.
    }
  }

  /// هل أجّل المستخدم إصدار Play هذا بعينه من قبل؟
  Future<bool> isDismissed(int versionCode) async {
    if (versionCode <= 0) {
      return false;
    }
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_dismissedKey) == versionCode;
    } on Object {
      return false;
    }
  }
}
