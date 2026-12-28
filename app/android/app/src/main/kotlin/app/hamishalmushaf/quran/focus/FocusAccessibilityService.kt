package app.hamishalmushaf.quran.focus

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo

/**
 * حارس النوافذ في وضع التركيز: يرى ظهور نافذة أي تطبيق
 * لحظة ظهورها، فيغلق المحظور بشاشة الحجب مهما كان طريق
 * فتحه: أيقونة، إشعار، رابط من تطبيق آخر، نصف شاشة، نافذة
 * حرة أو صغيرة، فقاعة، أو من الأخيرة. هذا ما لا تراه
 * أحداث الاستعمال وحدها، لأن نصف الشاشة الثاني موقوف
 * مؤقتاً في دورة حياته وإن كان ظاهراً للعين.
 *
 * لا يقرأ محتوى أي تطبيق ولا يكتب فيه ولا ينقر شيئاً:
 * إعداداته بلا استرجاع محتوى، وكل ما يفعله معرفة حزمة
 * النافذة الظاهرة وإطلاق شاشة الحجب، والرجوع للشاشة
 * الرئيسية إن ظهر المحظور في نافذة جزئية (نصف شاشة أو
 * حرة) حتى لا تبقى نصفاً ظاهراً بجانب شاشة الحجب.
 * المكالمات والطوارئ والمنبهات والمواقيت لا يحجبها أبداً
 * بحكم [FocusShieldLauncher] الواحد.
 *
 * اختياري في مسار الأذونات لأن بعض الهواتف تقيد تفعيله
 * للتطبيقات المثبتة من خارج المتجر؛ بدونه يعمل حظر أحداث
 * الاستعمال، وقد تفلت نافذة جزئية كما يقول شرح الإذن.
 */
internal class FocusAccessibilityService : AccessibilityService() {

    override fun onServiceConnected() {
        super.onServiceConnected()
        checkWindows()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED,
            AccessibilityEvent.TYPE_WINDOWS_CHANGED -> {
                val packageName = event.packageName?.toString()
                if (!packageName.isNullOrBlank() && isBlockedNow(packageName)) {
                    // إغلاق الجزئي أولاً ثم شاشة الحجب، فلا
                    // تغطي الشاشة الرئيسية شاشة الحجب بعدها.
                    leavePartialWindow(packageName)
                    FocusShieldLauncher.maybeShow(this, packageName)
                    return
                }
                checkWindows()
            }
            else -> Unit
        }
    }

    override fun onInterrupt() {
        // لا شيء يقاطع؛ الحارس لا يتكلم ولا ينقر.
    }

    /**
     * يفحص النوافذ الظاهرة الآن كلها، لا آخر نافذة فقط:
     * نصفا الشاشة والنافذة الصغيرة والفقاعة نوافذ قائمة
     * معاً، فأي محظور بينها يغلق.
     */
    private fun checkWindows() {
        val session = FocusStore.load(this) ?: return
        if (!session.isActiveAt(System.currentTimeMillis())) return
        val currentWindows = try {
            windows
        } catch (_: RuntimeException) {
            null
        } ?: return
        for (window in currentWindows) {
            val root = try {
                window.root
            } catch (_: RuntimeException) {
                null
            }
            val packageName = root?.packageName?.toString() ?: continue
            if (isBlockedNow(packageName)) {
                leavePartialWindow(packageName, window)
                FocusShieldLauncher.maybeShow(this, packageName)
                return
            }
        }
    }

    /** محظور في جلسة سارية وليس مما لا يحظر أبداً؟ */
    private fun isBlockedNow(packageName: String): Boolean {
        val session = FocusStore.load(this) ?: return false
        return session.isActiveAt(System.currentTimeMillis()) &&
            packageName in session.blockedPackages &&
            packageName != this.packageName &&
            !FocusGuard.isNeverBlocked(this, packageName) &&
            !FocusGuard.isCallInProgress(this)
    }

    /**
     * محظور في نافذة جزئية: الرجوع للرئيسية ينهي تقسيم
     * الشاشة والنافذة الحرة فلا يبقى نصفه ظاهراً، ثم شاشة
     * الحجب فوقه. النافذة الكاملة تكفيها شاشة الحجب وحدها،
     * وفقاعة أو صورة داخل صورة قد تبقى فوقها لأن النظام لا
     * يعطي تطبيقاً آخر إغلاقها، ولا ادعاء غير ذلك.
     */
    private fun leavePartialWindow(
        packageName: String,
        knownWindow: AccessibilityWindowInfo? = null,
    ) {
        val window = knownWindow ?: try {
            windows?.firstOrNull {
                it.root?.packageName?.toString() == packageName
            }
        } catch (_: RuntimeException) {
            null
        } ?: return
        if (window.type != AccessibilityWindowInfo.TYPE_APPLICATION) return
        val bounds = Rect()
        window.getBoundsInScreen(bounds)
        val metrics = resources.displayMetrics
        val partial = bounds.width() < metrics.widthPixels ||
            bounds.height() < metrics.heightPixels
        if (partial) {
            performGlobalAction(GLOBAL_ACTION_HOME)
        }
    }
}
