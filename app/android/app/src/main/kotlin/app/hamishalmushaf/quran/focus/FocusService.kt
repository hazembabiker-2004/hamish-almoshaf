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
import android.provider.Settings

/**
 * الخدمة الأمامية التي تراقب التطبيق الأمامي أثناء التركيز.
 *
 * تعرف التطبيق الأمامي من أحداث UsageStats (آخر نشاط استؤنف)،
 * فإذا كان من المختارين للحظر ولم يكن مما لا يحظر أبداً أظهرت
 * شاشة تركيز كاملة فوقه. تبقى بعد إغلاق واجهة التطبيق لأنها
 * خدمة أمامية بإشعار دائم، ويعيدها النظام بـSTART_STICKY إن
 * قتلت العملية، ويستأنفها مستقبل الإقلاع بعد إعادة التشغيل.
 *
 * حدود صادقة: أحداث الاستعمال تتأخر نحو ثانية، فقد يلمح
 * المستخدم التطبيق المحظور لحظة قبل الشاشة. وبعض واجهات
 * المصنّعين تقتل الخدمات رغم ذلك؛ لا وعد بقفل مطلق أبداً.
 */
internal class FocusService : Service() {

    private var thread: HandlerThread? = null
    private var handler: Handler? = null
    private var lastForegroundPackage: String? = null
    private var lastShieldAtMillis = 0L
    private var lastShieldPackage: String? = null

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
            checkForeground(session, now)
            handler?.postDelayed(this, POLL_MILLIS)
        }
    }

    private fun checkForeground(session: FocusStore.Session, now: Long) {
        val foreground = foregroundPackage(now) ?: return
        lastForegroundPackage = foreground
        if (foreground !in session.blockedPackages) return
        if (FocusGuard.isNeverBlocked(this, foreground)) return
        if (FocusGuard.isCallInProgress(this)) return
        if (FocusShieldActivity.isShowing) return
        // لا إغراق بإطلاق الشاشة كل دورة فوق التطبيق نفسه.
        if (foreground == lastShieldPackage &&
            now - lastShieldAtMillis < SHIELD_THROTTLE_MILLIS
        ) {
            return
        }
        lastShieldPackage = foreground
        lastShieldAtMillis = now
        showShield(foreground)
    }

    private fun showShield(blockedPackage: String) {
        val label = appLabel(blockedPackage)
        if (Settings.canDrawOverlays(this)) {
            // إذن الظهور فوق التطبيقات يعفي أيضاً من قيود إطلاق
            // النشاط من الخلفية، فتظهر الشاشة الكاملة مباشرة.
            try {
                startActivity(
                    Intent(this, FocusShieldActivity::class.java)
                        .putExtra(FocusShieldActivity.EXTRA_BLOCKED_LABEL, label)
                        .addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS,
                        ),
                )
                return
            } catch (_: RuntimeException) {
                // يسقط إلى إشعار ملء الشاشة البديل أدناه.
            }
        }
        FocusNotifications.notifyShieldFallback(this, label)
    }

    private fun appLabel(packageName: String): String = try {
        val info = packageManager.getApplicationInfo(packageName, 0)
        packageManager.getApplicationLabel(info).toString()
    } catch (_: RuntimeException) {
        packageName
    }

    /**
     * آخر حزمة استؤنف نشاطها بحسب أحداث الاستعمال. النافذة
     * قصيرة ومتداخلة مع كل دورة حتى لا يفوت حدث بين دورتين.
     */
    private fun foregroundPackage(now: Long): String? {
        val usage = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return lastForegroundPackage
        val events = try {
            usage.queryEvents(now - QUERY_WINDOW_MILLIS, now)
        } catch (_: RuntimeException) {
            return lastForegroundPackage
        }
        val event = UsageEvents.Event()
        var foreground = lastForegroundPackage
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val resumed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
            } else {
                @Suppress("DEPRECATION")
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            }
            if (resumed && event.packageName != null) {
                foreground = event.packageName
            }
        }
        return foreground
    }

    companion object {
        private const val POLL_MILLIS = 700L
        private const val QUERY_WINDOW_MILLIS = 15_000L
        private const val SHIELD_THROTTLE_MILLIS = 3_000L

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
