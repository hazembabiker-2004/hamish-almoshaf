package app.hamishalmushaf.quran.widgets

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * مستقبل منبهات تحديث الودجتات الداخلية وحده (حدّ الصلاة
 * والتحديث الدوري في [WidgetUpdateScheduler])، غير مصدّر
 * فلا يرسله إلا منبهنا. عند إطلاقه يعيد حساب البيانات
 * أصلياً ويرسم كل الودجتات ويسلّح الحدّ التالي، بلا فتح
 * واجهة التطبيق أبداً.
 */
class WidgetUpdateReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_REFRESH) {
            WidgetUpdateScheduler.refreshAll(context)
        }
    }

    companion object {
        const val ACTION_REFRESH =
            "app.hamishalmushaf.quran.widgets.REFRESH"
    }
}
