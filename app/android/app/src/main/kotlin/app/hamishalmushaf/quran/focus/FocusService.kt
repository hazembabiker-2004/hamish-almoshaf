package app.hamishalmushaf.quran.focus

import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder

/**
 * الخدمة الأمامية التي تراقب التطبيق المفتوح أثناء التركيز،
 * بمعرفة التطبيق المفتوح والظهور فوقه فقط، وبلا أي خدمة
 * إمكانية وصول في هذا التطبيق أبداً.
 *
 * تعرف الظاهر من أحداث UsageStats بدورة حياة كل نشاط لا
 * بآخر مستأنف فقط: المستأنف ظاهر، والموقوف مؤقتاً بلا
 * إيقاف كامل ظاهر أيضاً (نصف شاشة ثانٍ، نافذة صغيرة، صورة
 * داخل صورة، أو تحت ستارة إشعارات)، والموقوف كاملاً غائب. فإذا كان أي ظاهر من المحظورين أغلق بشاشة
 * الحجب مهما كان طريق فتحه بقدر ما ترصده الأحداث: أيقونة
 * أو إشعار أو رابط من تطبيق آخر أو أخيرة أو تقسيم شاشة.
 *
 * المراقبة سريعة بقدر الإمكان بلا إمكانية وصول: دورة كل
 * 150ms أثناء الجلسة وحدها، وكل دورة تعيد مسح آخر ثلاث
 * ثوانٍ متداخلة مع إزالة المكرر، فلا يفوت حدث وصل متأخراً
 * من النظام، وفحص فوري عند إضاءة الشاشة وفتح قفلها فلا
 * ينتظر فتحٌ من إشعار على شاشة مطفأة دورة كاملة.
 *
 * تبقى بعد إغلاق واجهة التطبيق لأنها خدمة أمامية بإشعار
 * دائم، ويعيدها النظام بـSTART_STICKY إن قتلت العملية،
 * ويستأنفها مستقبل الإقلاع بعد إعادة التشغيل.
 *
 * حدود صادقة لحد نصف الشاشة وما يشبهه: أحداث الاستعمال قد
 * تتأخر عن الظهور الفعلي فقد يلمح المحظور لحظة قصيرة قبل
 * شاشة الحجب، ولا سبيل بلا إمكانية وصول إلى لحظة الظهور
 * نفسها. المحظور في نصف الشاشة الثاني يرصد ما دام موقوفاً
 * مؤقتاً بلا إيقاف كامل فيحجب، إلا إن كان وجه الشاشة
 * مكالمة أو طوارئ أو منبهاً أو مواقيت أو إعدادات فلا شاشة
 * حجب فوقها أبداً ولو كان المحظور بجانبها في نصف آخر،
 * فيبقى ظاهراً حتى يظهر وحده أو يزول وجه الشاشة ذاك.
 * وفقاعة عائمة أو صورة داخل صورة قد تبقى فوق شاشة الحجب
 * لأن النظام لا يعطي تطبيقاً آخر إغلاقها، وبعض واجهات
 * المصنّعين تقتل الخدمات رغم ذلك؛ لا وعد بقفل مطلق أبداً.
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
    private var lastNotificationMinute = -1L

    /**
     * مفاتيح أحداث عولجت في نافذة التداخل ووقتها، فإعادة
     * مسح الثواني الأخيرة لا تكرر أثر حدث واحد مرتين.
     */
    private val processedEvents = LinkedHashMap<String, Long>()

    /**
     * آخر وقت حدث طبق على كل حزمة؛ حدث يصل متأخراً أقدم من
     * حدث طبق بعده على الحزمة نفسها باطل فلا يعيد إظهار
     * محظور أغلق فعلاً.
     */
    private val lastAppliedByPackage = HashMap<String, Long>()

    /**
     * إضاءة الشاشة وفتح قفلها: فحص فوري لا ينتظر الدورة،
     * فالفتح من إشعار على شاشة مطفأة يرصد عند أول لحظة.
     */
    private val wakeReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            handler?.removeCallbacks(watch)
            handler?.post(watch)
        }
    }
    private var wakeReceiverRegistered = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val session = FocusStore.load(this)
        val endsAt = session?.effectiveEndsAtMillis(this)
            ?: System.currentTimeMillis()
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
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(
                    wakeReceiver, filter, Context.RECEIVER_NOT_EXPORTED,
                )
            } else {
                @Suppress("UnspecifiedRegisterReceiverFlag")
                registerReceiver(wakeReceiver, filter)
            }
            wakeReceiverRegistered = true
        } catch (_: RuntimeException) {
            // بلا مستقبل إيقاظ تبقى الدورة السريعة وحدها.
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val session = FocusStore.load(this)
        if (session == null || !session.isActive(this)) {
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
        if (session?.isActive(this) == true) {
            try {
                start(this)
            } catch (_: RuntimeException) {
                // قيد إطلاق خلفي؛ لا انهيار ولا ادعاء استمرار.
            }
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        if (wakeReceiverRegistered) {
            try {
                unregisterReceiver(wakeReceiver)
            } catch (_: RuntimeException) {
                // مسجل أصلاً من النظام؛ لا شيء يحرر.
            }
            wakeReceiverRegistered = false
        }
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
            if (!session.isActive(this@FocusService)) {
                // احتياط منبه الانتهاء: الرفع عند أول دورة بعد الوقت.
                FocusSessionManager.onTimeExpired(this@FocusService)
                return
            }
            refreshOngoingNotification(session)
            checkVisible(session, now)
            handler?.postDelayed(this, POLL_MILLIS)
        }
    }

    /** إشعار دائم بعدّاد دقائق صادق، بلا أي فعل إيقاف مبكر. */
    private fun refreshOngoingNotification(session: FocusStore.Session) {
        val minute = session.remainingMillis(this) / 60_000L
        if (minute == lastNotificationMinute) return
        lastNotificationMinute = minute
        val manager = getSystemService(Context.NOTIFICATION_SERVICE)
            as? android.app.NotificationManager ?: return
        try {
            manager.notify(
                FocusNotifications.ONGOING_ID,
                FocusNotifications.ongoing(
                    this,
                    session.effectiveEndsAtMillis(this),
                ),
            )
        } catch (_: RuntimeException) {
            // إشعار الخدمة الأصلي يبقى؛ الحجب لا يتوقف على تحديثه.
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
     * أو قبل إحياء الخدمة، ثم كل دورة من ثلاث ثوانٍ قبل
     * آخر حدث عولج، فحدثٌ سلّمه النظام متأخراً داخل هذه
     * النافذة لا يفوت. المكرر يزال بمفتاحه، والمتأخر
     * الأقدم من حدث طبق بعده على حزمته يهمل فلا يحيي
     * محظوراً أغلق.
     */
    private fun updateVisible(now: Long) {
        val usage = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return
        val begin = if (seeded) {
            (lastEventMillis - OVERLAP_MILLIS).coerceAtLeast(0L)
        } else {
            now - SEED_WINDOW_MILLIS
        }
        val events = try {
            usage.queryEvents(begin, now)
        } catch (_: RuntimeException) {
            return
        }
        // مفاتيح أقدم من نافذة التداخل لا تعاد رؤيتها.
        val pruneBefore = now - OVERLAP_MILLIS
        processedEvents.entries.removeAll { it.value < pruneBefore }
        val event = UsageEvents.Event()
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val packageName = event.packageName ?: continue
            val key = "${event.timeStamp}|$packageName|" +
                "${event.eventType}|${event.className}"
            if (processedEvents.put(key, event.timeStamp) != null) {
                continue
            }
            val lastApplied = lastAppliedByPackage[packageName] ?: 0L
            if (event.timeStamp < lastApplied) {
                continue
            }
            lastAppliedByPackage[packageName] = event.timeStamp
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
        private const val POLL_MILLIS = 150L
        private const val OVERLAP_MILLIS = 3_000L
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
