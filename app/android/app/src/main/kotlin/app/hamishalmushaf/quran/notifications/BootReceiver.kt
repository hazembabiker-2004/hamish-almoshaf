package app.hamishalmushaf.quran.notifications

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * إعادة جدولة الإشعارات بعد ما يمحو المنبهات: إقلاع الجهاز،
 * تحديث التطبيق، تغيير ساعة الجهاز أو منطقته الزمنية.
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
            -> NotificationScheduler.rescheduleAll(context)
        }
    }
}
