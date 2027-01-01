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
 * قاعدة الحجب صارمة وبسيطة: لا تظهر شاشة التركيز إلا إذا
 * كان وجه الشاشة نفسه — آخر تطبيق استؤنف ولم يوقف بعد —
 * من التطبيقات التي اختارها المستخدم بنفسه. كل ما عداها
 * يعمل طبيعياً تماماً: الشاشة الرئيسية، الإعدادات، المكالمات
 * والطوارئ والمنبهات ومواقيت الصلاة، هامش المصحف نفسه،
 * وأي تطبيق لم يختره المستخدم. وإن لم يختر تطبيقاً فلا
 * جلسة ولا حجب لأي شيء أصلاً.
 *
 * الإيقاف المؤقت يعني الغياب لا الظهور: تطبيق أوقف مؤقتاً
 * خلف شاشة التركيز أو خلف الرئيسية أو خلف تطبيق آخر ليس
 * وجه الشاشة، فلا يعيد إطلاق شاشة التركيز فوق الرئيسية
 * ولا فوق أي تطبيق مسموح. هذا هو إصلاح عطل «يوقف الجهاز
 * كله»: كان الموقوف مؤقتاً يعد ظاهراً بلا انتهاء، وكانت
 * الرئيسية وتطبيقنا وستارة النظام مستثناة من الإعفاء،
 * فكل هروب إلى الرئيسية أعاد شاشة الحجب فوقها فوراً.
 *
 * حدود صادقة: في تقسيم الشاشة لا يحجب النصف المختار إلا
 * حين يصبح وجه الشاشة بلمسه أو فتحه، ونافذة صورة داخل
 * صورة أو فقاعة عائمة لتطبيق مختار قد تبقى ظاهرة لأن
 * النظام لا يعطي تطبيقاً آخر إغلاقها، وأحداث الاستعمال قد
 * تتأخر لحظة قصيرة عن الظهور الفعلي. بعض واجهات المصنّعين
 * تقتل الخدمات رغم ذلك؛ لا وعد بقفل مطلق أبداً، وإعدادات
 * الهاتف وإيقاف التطبيق قسراً بيد المستخدم دائماً.
 */
internal class FocusService : Service() {

    private var thread: HandlerThread? = null
    private var handler: Handler? = null

    /**
     * وجه الشاشة الآن وحده: آخر حزمة استؤنفت ولم توقف بعد.
     * الإيقاف المؤقت أو الكامل يفرّغه، فلا حزمة قديمة تعيد
     * الحجب فوق الرئيسية أو فوق تطبيق مسموح.
     */
    private var foregroundPackage: String? = null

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
            checkForeground(session, now)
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

    private fun checkForeground(session: FocusStore.Session, now: Long) {
        if (session.blockedPackages.isEmpty()) return
        updateForeground(session, now)
        val foreground = foregroundPackage ?: return
        // المختار فقط حصراً: غير المختار يعمل طبيعياً مهما كان.
        if (foreground !in session.blockedPackages) return
        // وما لا يحظر أبداً لا يحظر ولو وصل لقائمة قديمة:
        // مكالمات وطوارئ ومنبهات ومواقيت ورئيسية وإعدادات
        // نظام وهامش المصحف نفسه.
        if (foreground == packageName) return
        if (foreground == SYSTEM_UI_PACKAGE) return
        if (FocusGuard.isHomePackage(this, foreground)) return
        if (FocusGuard.isNeverBlocked(this, foreground)) return
        if (FocusGuard.isCallInProgress(this)) return
        FocusShieldLauncher.maybeShow(this, foreground)
    }

    /**
     * يحدث وجه الشاشة من أحداث الاستعمال: الاستئناف وحده
     * يجعل الحزمة وجه الشاشة، وإيقافها المؤقت أو الكامل
     * يفرّغه إن كانت هي الوجه. لا لمس ولا اختصار ولا إيقاف
     * مؤقت يصنع وجهاً، فلا حدث قديم أو خلفي يحجب شيئاً.
     *
     * أول مرة يمسح منذ بدء الجلسة (بسقف ساعتين) حتى يعرف
     * وجه الشاشة إن أعيد إحياء الخدمة وسط الجلسة؛ ولأن
     * الإيقاف يفرّغ، فآخر حدث هو الحكم: مختار استؤنف ثم
     * أوقف خلف الرئيسية لا يبقى وجهاً ولا يحجبها. ثم كل
     * دورة من ثلاث ثوانٍ قبل آخر حدث عولج، فحدث سلّمه
     * النظام متأخراً داخل النافذة لا يفوت، والمكرر يزال
     * بمفتاحه، والمتأخر الأقدم من حدث طبق بعده على حزمته
     * يهمل فلا يحيي وجهاً غاب.
     */
    private fun updateForeground(session: FocusStore.Session, now: Long) {
        val usage = getSystemService(Context.USAGE_STATS_SERVICE)
            as? UsageStatsManager ?: return
        val begin = if (seeded) {
            (lastEventMillis - OVERLAP_MILLIS).coerceAtLeast(0L)
        } else {
            maxOf(session.startedAtMillis, now - SEED_WINDOW_MILLIS)
        }
        val events = try {
            usage.queryEvents(begin, now)
        } catch (_: RuntimeException) {
            return
        }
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
                UsageEvents.Event.ACTIVITY_RESUMED ->
                    foregroundPackage = packageName
                UsageEvents.Event.ACTIVITY_PAUSED,
                UsageEvents.Event.ACTIVITY_STOPPED -> {
                    if (foregroundPackage == packageName) {
                        foregroundPackage = null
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
        private const val SEED_WINDOW_MILLIS = 2 * 60 * 60_000L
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
