package app.hamishalmushaf.quran.notifications

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import app.hamishalmushaf.quran.lectures.LectureFeedSync
import app.hamishalmushaf.quran.update.AppUpdateSync
import app.hamishalmushaf.quran.widgets.WidgetUpdateScheduler

/**
 * إعادة جدولة الإشعارات والودجتات بعد ما يمحو المنبهات:
 * إقلاع الجهاز، تحديث التطبيق، تغيير ساعة الجهاز أو
 * منطقته الزمنية أو تبدل اليوم. الودجتات يعاد حساب
 * بياناتها أصلياً ورسمها وتسليح منبهاتها هنا فتعمل بعد
 * إعادة تشغيل الهاتف بلا فتح التطبيق؛ بصدق، قبل فتح قفل
 * الجهاز قد تبقى آخر قصاصة مرسومة، والإيقاف القسري يوقف
 * كل شيء حتى يفتح المستخدم التطبيق.
 *
 * بصدق: يعيد تسليح ما بقي في المخزن فقط. إن بقي الجهاز مطفأ
 * أو لم يفتح التطبيق حتى نفد أفق الأيام المجدولة من Dart، لا
 * إشعارات جديدة حتى يفتح التطبيق فيجدد الأفق؛ لا خادم يوقظنا
 * ولا ندّعي غير ذلك.
 */
class BootReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            // تبدل اليوم قد لا يسلّم لمستقبل مانيفست من
            // Android 8؛ ضمانته منبه منتصف الليل في
            // WidgetUpdateScheduler وهذا زيادة إن وصل.
            Intent.ACTION_DATE_CHANGED,
            // إقلاع سريع عند بعض الشركات بدل BOOT_COMPLETED.
            "android.intent.action.QUICKBOOT_POWERON",
            -> {
                NotificationScheduler.rescheduleAll(context)
                WidgetUpdateScheduler.refreshAll(context)
                // فحص جديد المحاضرات الدوري يستأنف بعد الإقلاع.
                LectureFeedSync.schedule(context)
                // وفحص تحديث التطبيق الدوري وإشعاره عند أحدث.
                AppUpdateSync.schedule(context)
            }
        }
    }
}
