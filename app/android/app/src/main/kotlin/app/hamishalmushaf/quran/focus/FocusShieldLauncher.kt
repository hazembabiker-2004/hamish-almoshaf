package app.hamishalmushaf.quran.focus

import android.content.Context
import android.content.Intent
import android.provider.Settings

/**
 * إطلاق شاشة الحجب عند رصد المحظور مفتوحاً: مراقبة
 * الاستعمال في [FocusService] تمر هنا وحدها، فالحكم واحد
 * مهما كان طريق الفتح: أيقونة أو إشعار أو رابط أو نافذة
 * صغيرة أو نصف شاشة أو أخيرة، بقدر ما ترصده أحداث
 * الاستعمال وحدها بلا خدمة إمكانية وصول.
 *
 * لا تظهر الشاشة فوق مكالمة أو طوارئ أو منبه أو مواقيت أو
 * نظام، ولا فوق تطبيقنا نفسه، ولا تعاد فوق نفسها وهي ظاهرة.
 * حدود صادقة: فقاعة عائمة أو نافذة صورة داخل صورة لتطبيق
 * محظور قد تبقى فوق الشاشة لأن النظام لا يعطي تطبيقاً آخر
 * إغلاقها، وإيقاف التطبيق قسراً وإلغاء تثبيته وسحب الأذونات
 * من الإعدادات بيد المستخدم دائماً؛ لا وعد بقفل مطلق.
 */
internal object FocusShieldLauncher {

    private const val THROTTLE_MILLIS = 1_000L

    @Volatile
    private var lastShieldAtMillis = 0L

    @Volatile
    private var lastShieldPackage: String? = null

    /**
     * يعرض شاشة الحجب فوق [packageName] إن كانت جلسة سارية
     * وهو من المحظورين وليس مما لا يحظر أبداً. يعيد هل أطلق
     * الشاشة أو بديلها الآن.
     */
    fun maybeShow(context: Context, packageName: String): Boolean {
        val now = System.currentTimeMillis()
        val session = FocusStore.load(context) ?: return false
        if (!session.isActive(context)) {
            FocusSessionManager.onTimeExpired(context)
            return false
        }
        if (packageName !in session.blockedPackages) return false
        if (packageName == context.packageName) return false
        if (FocusGuard.isNeverBlocked(context, packageName)) return false
        if (FocusGuard.isCallInProgress(context)) return false
        if (FocusShieldActivity.isShowing) return false
        if (packageName == lastShieldPackage &&
            now - lastShieldAtMillis < THROTTLE_MILLIS
        ) {
            return false
        }
        lastShieldPackage = packageName
        lastShieldAtMillis = now
        val labels = session.blockedPackages
            .map { appLabel(context, it) }
            .sortedBy { it.lowercase() }
        show(context, appLabel(context, packageName), labels)
        return true
    }

    private fun show(context: Context, blockedLabel: String, blockedLabels: List<String>) {
        if (Settings.canDrawOverlays(context)) {
            // إذن الظهور فوق التطبيقات يعفي أيضاً من قيود
            // إطلاق النشاط من الخلفية، فتظهر الشاشة الكاملة
            // مباشرة فوق أي طريق فتح.
            try {
                context.startActivity(
                    Intent(context, FocusShieldActivity::class.java)
                        .putExtra(FocusShieldActivity.EXTRA_BLOCKED_LABEL, blockedLabel)
                        .putStringArrayListExtra(
                            FocusShieldActivity.EXTRA_BLOCKED_LABELS,
                            ArrayList(blockedLabels),
                        )
                        .addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS,
                        ),
                )
                return
            } catch (_: RuntimeException) {
                // يسقط إلى الإشعار العالي البديل أدناه.
            }
        }
        FocusNotifications.notifyShieldFallback(context, blockedLabel)
    }

    private fun appLabel(context: Context, packageName: String): String =
        try {
            val info = context.packageManager.getApplicationInfo(packageName, 0)
            context.packageManager.getApplicationLabel(info).toString()
        } catch (_: RuntimeException) {
            packageName
        }
}
