package app.hamishalmushaf.quran.focus

import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder

/**
 * الخدمة الأمامية التي تراقب النوافذ الظاهرة أثناء التركيز.
 *
 * تعرف الظاهر من أحداث UsageStats بدورة حياة كل نشاط لا
 * بآخر مستأنف فقط: المستأنف ظاهر، والموقوف مؤقتاً بلا
 * إيقاف كامل ظاهر أيضاً (نصف شاشة ثانٍ، نافذة صغيرة، صورة
 * داخل صورة، أو تحت ستارة إشعارات)، والموقوف كاملاً غائب.
 * فإذا كان أي ظاهر من المحظورين أغلق بشاشة الحجب مهما كان
 * طريق فتحه: أيقونة أو إشعار أو رابط أو أخيرة أو تقسيم.
 * وحارس النوافذ [FocusAccessibilityService] إن فعّله
 * المستخدم يغلق اللحظة نفسها بلا انتظار دورة مراقبة.
 *
 * تبقى بعد إغلاق واجهة التطبيق لأنها خدمة أمامية بإشعار
 * دائم، ويعيدها النظام بـSTART_STICKY إن قتلت العملية،
 * ويستأنفها مستقبل الإقلاع بعد إعادة التشغيل.
 *
 * حدود صادقة: أحداث الاستعمال تتأخر نحو ثانية فقد يلمح
 * المحظور لحظة قبل الشاشة، وفقاعة عائمة أو صورة داخل
 * صورة قد تبقى فوق شاشة الحجب لأن النظام لا يعطي تطبيقاً
 * آخر إغلاقها، وبعض واجهات المصنّعين تقتل الخدمات رغم
 * ذلك؛ لا وعد بقفل مطلق أبداً.
 */
internal class FocusService : Service() {

    private var thread: HandlerThread? = null
    private var handler: Handler? = null

    /** حزم نوافذها ظاهرة الآن: مستأنفة أو موقوفة مؤقتاً فقط. */
    private val visiblePackages = LinkedHashSet<String>()

    /** آخر حزمة استؤنفت أو لمست، وهي وجه الشاشة الآن. */
    private var topPackage: String? = null

    /** آخر وقت حدث استعمال عولج، فلا يعاد مسح التاريخ كله. */
    private var lastEventMillis = 0L
    private var seeded = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val session = FocusStore.load(this)
        val endsAt = session?.endsAtMillis ?: System.currentTimeMillis()
        val notification = FocusNotifications.ongoing(this, endsAt)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                FocusNotifications.ONGOING_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(FocusNotifications.ONGOING_ID, notification)
        }
        val worker = HandlerThread("hamish-focus-watch").apply { start() }
        thread = worker
        handler = Handler(worker.looper)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val session = FocusStore.load(this)
        if (session == null || !session.isActiveAt(System.currentTimeMillis())) {
            if (session != null) {
                FocusSessionManager.onTimeExpired(this)
            }
            stopSelf()
            return START_NOT_STICKY
        }
        handler?.removeCallbacks(watch)
        handler?.post(watch)
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // إغلاق التطبيق من الأخيرة لا ينهي التركيز: الخدمة
        // الأمامية تستمر، ويحاول استئنافها إن قتلها النظام مع
        // المهمة. قد ترفض بعض الأجهزة الإطلاق من الخلفية؛ عندها
        // يستأنفها منبه الانتهاء أو فتح التطبيق أو الإقلاع.
        val session = FocusStore.load(this)
        if (session?.isActiveAt(System.currentTimeMillis()) == true) {
            try {
                start(this)
            } catch (_: RuntimeException) {
                // قيد إطلاق خلفي؛ لا انهيار ولا ادعاء استمرار.
            }
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        handler?.removeCallbacks(watch)
        thread?.quitSafely()
        handler = null
        thread = null
        super.onDestroy()
    }

    private val watch = object : Runnable {
        override fun run() {
            val session = FocusStore.load(this@FocusService)
            val now = System.currentTimeMillis()
            if (session == null) {
                stopSelf()
                return
            }
            if (!session.isActiveAt(now)) {
                // احتياط منبه الانتهاء: الرفع عند أول دورة بعد الوقت.
                FocusSessionManager.onTimeExpired(this@FocusService)
                return
            }
            checkVisible(session, now)
            handler?.postDelayed(this, POLL_MILLIS)
        }
    }

    private fun checkVisible(session: FocusStore.Session, now: Long) {
        updateVisible(now)
        // وجه الشاشة مكالمة أو طوارئ أو منبه أو مواقيت أو
        // إعدادات: لا شاشة حجب فوقها أبداً، ولو كان محظور
        // موقوفاً مؤقتاً خلفها. أما الرئيسية وستارة النظام
        // وتطبيقنا فقد تطفو فوقها نافذة محظورة صغيرة أو نصف
        // شاشة، والمحظور في الخلفية العادية موقوف كاملاً
        // فلا يظهر في مجموعة الظاهر أصلاً.
        val top = topPackage
        if (top != null && top != packageName &&
            top != SYSTEM_UI_PACKAGE &&
            !FocusGuard.isHomePackage(this, top) &&
            FocusGuard.isNeverBlocked(this, top)
        ) {
            return
        }
        if (FocusGuard.isCallInProgress(this)) return
        // أي محظور ظاهر يغلق، لا وجه الشاشة وحده: نصف ثانٍ
        // أو نافذة صغيرة أو تحت ستارة أو أخيرة.
        for (visible in visiblePackages) {
            if (visible in session.blockedPackages &&
                FocusShieldLauncher.maybeShow(this, visible)
            ) {
                return
            }
        }
    }

    /**
     * يحدث مجموعة الظاهر من أحداث الاستعمال: أول مرة من
     * نصف ساعة مضت حتى يعرف ما كان مفتوحاً قبل بدء الجلسة
     * أو قبل إحياء الخدمة، ثم من آخر حدث عولج وحده.
     */
    private fun updateVisible(now: Long) {
        val usage = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return
        val begin = if (seeded) {
            lastEventMillis
        } else {
            now - SEED_WINDOW_MILLIS
        }
        val events = try {
            usage.queryEvents(begin, now)
        } catch (_: RuntimeException) {
            return
        }
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val packageName = event.packageName ?: continue
            if (event.timeStamp > lastEventMillis) {
                lastEventMillis = event.timeStamp
            }
            when (event.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED,
                UsageEvents.Event.USER_INTERACTION,
                UsageEvents.Event.SHORTCUT_INVOCATION -> {
                    visiblePackages.add(packageName)
                    topPackage = packageName
                }
                UsageEvents.Event.ACTIVITY_PAUSED -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        // موقوف مؤقتاً بلا إيقاف كامل: نافذته
                        // ما تزال ظاهرة (نصف شاشة أو صغيرة أو
                        // ستارة)، ويزيله حدث الإيقاف الكامل.
                        visiblePackages.add(packageName)
                    } else {
                        // قبل Android 10 لا حدث إيقاف كامل،
                        // فالإيقاف المؤقت هو الغياب نفسه.
                        visiblePackages.remove(packageName)
                    }
                }
                UsageEvents.Event.ACTIVITY_STOPPED -> {
                    visiblePackages.remove(packageName)
                    if (topPackage == packageName) {
                        topPackage = visiblePackages.lastOrNull()
                    }
                }
                else -> Unit
            }
        }
        seeded = true
    }

    companion object {
        private const val POLL_MILLIS = 400L
        private const val SEED_WINDOW_MILLIS = 30 * 60_000L
        private const val SYSTEM_UI_PACKAGE = "com.android.systemui"

        fun start(context: Context) {
            val intent = Intent(context, FocusService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, FocusService::class.java))
        }
    }
}
