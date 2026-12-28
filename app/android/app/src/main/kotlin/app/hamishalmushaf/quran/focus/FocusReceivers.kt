package app.hamishalmushaf.quran.focus

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * مستقبل منبه انتهاء الوقت: يرفع الحظر وينبه محلياً ولو كانت
 * واجهة التطبيق مغلقة والعملية مقتولة، فالمنبه يوقظ العملية.
 */
internal class FocusEndReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        FocusSessionManager.onTimeExpired(context)
    }
}

/**
 * مستقبل الإقلاع وتحديث التطبيق وتغيير الساعة: جلسة تركيز
 * سارية تستأنف بعد إعادة التشغيل خدمتها ومنبه انتهائها،
 * ومنتهية أثناء الإطفاء يرفع حظرها وينبه عند الإقلاع.
 *
 * إطلاق خدمة أمامية من مستقبل BOOT_COMPLETED مستثنى من قيود
 * الإطلاق من الخلفية في أندرويد الخام؛ واجهات بعض المصنّعين
 * قد تحجب البدء التلقائي أصلاً، فيبقى الاستئناف عند فتح
 * التطبيق احتياطاً ولا وعد مطلقاً.
 */
internal class FocusBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.intent.action.QUICKBOOT_POWERON",
            -> {
                try {
                    FocusSessionManager.resumeIfNeeded(context)
                } catch (_: RuntimeException) {
                    // قيد مصنّع على البدء التلقائي؛ الجلسة محفوظة
                    // وتستأنف عند فتح التطبيق أو منبه الانتهاء.
                }
            }
        }
    }
}
