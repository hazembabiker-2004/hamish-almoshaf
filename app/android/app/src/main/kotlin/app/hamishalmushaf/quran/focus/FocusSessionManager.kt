package app.hamishalmushaf.quran.focus

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock

/**
 * بدء التزام الحجب وانتهاؤه بوقته وحده: الحفظ، منبه الانتهاء،
 * عدم الإزعاج الاختياري، وإطلاق الخدمة الأمامية أو إيقافها.
 * لا إنهاء مبكر ولا تقصير ولا استبدال بجلسة أخرى أثناء السريان،
 * من الواجهة أو من أي واجهة برمجية داخل التطبيق.
 *
 * رفع الحظر عند انتهاء الوقت لا يعتمد على بقاء واجهة التطبيق:
 * منبه دقيق (أو تقريبي إن رفض إذنه) يوقظ مستقبل الانتهاء،
 * والخدمة نفسها تتحقق من الوقت في كل دورة مراقبة احتياطاً.
 */
internal object FocusSessionManager {

    const val ACTION_SESSION_ENDED = "app.hamishalmushaf.quran.focus.SESSION_ENDED"
    const val ACTION_END_ALARM = "app.hamishalmushaf.quran.focus.END_ALARM"

    const val MIN_MINUTES = 5
    const val MAX_MINUTES = 480

    /** الجاهزة مع الموجودة: ٥ و١٥ و٣٠ و٤٥ وساعة وأكثر لساعتين فأعلى. */
    val PRESET_MINUTES = listOf(5, 15, 30, 45, 60, 90, 120, 180, 240, 360, 480)

    sealed class StartResult {
        data class Started(val session: FocusStore.Session) : StartResult()
        data class Rejected(val code: String, val message: String) : StartResult()
    }

    fun start(
        context: Context,
        minutes: Int,
        requestedPackages: List<String>,
        enableDoNotDisturb: Boolean,
        commitUntilEnd: Boolean = true,
    ): StartResult {
        if (!commitUntilEnd) {
            return StartResult.Rejected(
                "SESSION_LOCKED_UNTIL_END",
                "بدء الحجب التزام حتى ينتهي وقته، ولا يوجد إيقاف مبكر",
            )
        }
        if (FocusStore.loadActive(context) != null) {
            return StartResult.Rejected(
                "SESSION_ALREADY_ACTIVE",
                "الحجب يعمل الآن ولا يستبدل ولا يقصّر حتى ينتهي وقته",
            )
        }
        if (minutes !in MIN_MINUTES..MAX_MINUTES) {
            return StartResult.Rejected(
                "INVALID_DURATION",
                "مدة التركيز بين $MIN_MINUTES و$MAX_MINUTES دقيقة",
            )
        }
        val status = FocusPermissions.status(context)
        val missingRequired = FocusPermissions.REQUIRED
            .filter { status[it] != true }
        if (missingRequired.isNotEmpty()) {
            return StartResult.Rejected(
                "PERMISSION_MISSING",
                "أذونات لازمة للحظر غير ممنوحة: ${missingRequired.joinToString()}",
            )
        }
        // ما لا يحظر أبداً يصفّى هنا أيضاً، لا في الواجهة فقط.
        val blocked = requestedPackages
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .distinct()
            .filter { !FocusGuard.isNeverBlocked(context, it) }
            .toSet()
        if (blocked.isEmpty()) {
            return StartResult.Rejected(
                "NO_BLOCKED_APPS",
                "اختر تطبيقاً واحداً على الأقل يجوز حظره",
            )
        }

        val now = System.currentTimeMillis()
        var dndApplied = false
        var previousFilter = -1
        if (enableDoNotDisturb && FocusPermissions.hasDoNotDisturbAccess(context)) {
            val applied = applyDoNotDisturb(context)
            dndApplied = applied.first
            previousFilter = applied.second
        }

        val durationMillis = minutes * 60_000L
        val session = FocusStore.Session(
            startedAtMillis = now,
            endsAtMillis = now + durationMillis,
            endsElapsedRealtimeMillis =
                SystemClock.elapsedRealtime() + durationMillis,
            bootCount = FocusStore.bootCount(context),
            durationMinutes = minutes,
            blockedPackages = blocked,
            doNotDisturbApplied = dndApplied,
            previousInterruptionFilter = previousFilter,
        )
        FocusStore.save(context, session)
        scheduleEndAlarm(context, session.endsAtMillis)
        FocusService.start(context)
        return StartResult.Started(session)
    }

    /**
     * طلب إيقاف من أي عميل قديم: يرفض أثناء السريان ولا يغير
     * الجلسة أو منبهها أو خدمتها. يعيد true إن رفض لأنه مقفل.
     * لا وعد هنا بتجاوز إعدادات نظام الهاتف نفسها.
     */
    fun rejectEarlyStop(context: Context): Boolean =
        FocusStore.loadActive(context) != null

    /** انتهى الوقت فعلاً: رفع الحظر فوراً وإشعار محلي. */
    fun onTimeExpired(context: Context) {
        val session = FocusStore.load(context) ?: return
        if (session.isActive(context)) {
            // منبه مبكر أو تغيير ساعة: يعاد جدولة النهاية الفعلية
            // ولا يرفع الحجب قبل انقضاء المدة.
            scheduleEndAlarm(context, session.effectiveEndsAtMillis(context))
            FocusService.start(context)
            return
        }
        finishAfterExpiry(context, notify = true)
    }

    /**
     * استئناف بعد الإقلاع أو تحديث التطبيق أو تغيير الساعة:
     * جلسة سارية تستأنف خدمتها ومنبهها، ومنتهية ترفع حظرها
     * وتنبه إن كان انتهاؤها قريباً لم يعلن بعد.
     */
    fun resumeIfNeeded(context: Context) {
        val session = FocusStore.load(context) ?: return
        if (session.isActive(context)) {
            scheduleEndAlarm(context, session.effectiveEndsAtMillis(context))
            FocusService.start(context)
        } else {
            finishAfterExpiry(context, notify = true)
        }
    }

    /** لا ينادى إلا بعد ثبوت انقضاء المدة في مسارات الانتهاء. */
    private fun finishAfterExpiry(context: Context, notify: Boolean) {
        val session = FocusStore.load(context)
        if (session?.isActive(context) == true) return
        cancelEndAlarm(context)
        if (session?.doNotDisturbApplied == true) {
            restoreDoNotDisturb(context, session.previousInterruptionFilter)
        }
        FocusStore.clearAfterExpiry(context)
        FocusNotifications.cancelShieldFallback(context)
        // شاشة الحظر إن كانت ظاهرة تنسحب فوراً بهذا البث،
        // وتتحقق بنفسها كل ثانية احتياطاً إن فاتها البث.
        context.sendBroadcast(
            Intent(ACTION_SESSION_ENDED).setPackage(context.packageName),
        )
        FocusService.stop(context)
        if (notify && session != null) {
            FocusNotifications.notifyEnded(context)
        }
    }

    private fun endAlarmIntent(context: Context): PendingIntent {
        val intent = Intent(context, FocusEndReceiver::class.java)
            .setAction(ACTION_END_ALARM)
        return PendingIntent.getBroadcast(
            context,
            48155,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun scheduleEndAlarm(context: Context, endsAtMillis: Long) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE)
            as? AlarmManager ?: return
        val pending = endAlarmIntent(context)
        try {
            if (FocusPermissions.hasExactAlarms(context)) {
                alarms.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP, endsAtMillis, pending,
                )
            } else {
                // بلا إذن المنبه الدقيق قد يتأخر الرفع دقائق في
                // وضع السكون؛ دورة مراقبة الخدمة ترفعه عند أول
                // استيقاظ، ويقال هذا للمستخدم بلا تجميل.
                alarms.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP, endsAtMillis, pending,
                )
            }
        } catch (_: SecurityException) {
            alarms.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, endsAtMillis, pending,
            )
        }
    }

    private fun cancelEndAlarm(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE)
            as? AlarmManager ?: return
        alarms.cancel(endAlarmIntent(context))
    }

    /**
     * عدم إزعاج بأولوية تسمح صراحة بالمكالمات من أي شخص
     * والمنبهات والوسائط والتذكيرات والأحداث، فلا يحجب مكالمة
     * ولا منبهاً ولا تنبيه مواقيت مصنفاً تذكيراً أو حدثاً.
     * يعيد (طبق؟، المرشح السابق) ليعاد كما كان عند الانتهاء.
     */
    private fun applyDoNotDisturb(context: Context): Pair<Boolean, Int> {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return false to -1
        val previous = manager.currentInterruptionFilter
        if (previous != NotificationManager.INTERRUPTION_FILTER_ALL) {
            // المستخدم على وضع عدم إزعاج من اختياره؛ لا نلمسه
            // ولا نعيد شيئاً عند الانتهاء.
            return false to previous
        }
        val categories = NotificationManager.Policy.PRIORITY_CATEGORY_ALARMS or
            NotificationManager.Policy.PRIORITY_CATEGORY_CALLS or
            NotificationManager.Policy.PRIORITY_CATEGORY_MEDIA or
            NotificationManager.Policy.PRIORITY_CATEGORY_SYSTEM or
            NotificationManager.Policy.PRIORITY_CATEGORY_REMINDERS or
            NotificationManager.Policy.PRIORITY_CATEGORY_EVENTS
        return try {
            @Suppress("DEPRECATION")
            manager.notificationPolicy = NotificationManager.Policy(
                categories,
                NotificationManager.Policy.PRIORITY_SENDERS_ANY,
                NotificationManager.Policy.PRIORITY_SENDERS_ANY,
                0,
            )
            manager.setInterruptionFilter(
                NotificationManager.INTERRUPTION_FILTER_PRIORITY,
            )
            true to previous
        } catch (_: SecurityException) {
            false to previous
        }
    }

    private fun restoreDoNotDisturb(context: Context, previousFilter: Int) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        if (!manager.isNotificationPolicyAccessGranted) return
        // إن غيّر المستخدم الوضع بنفسه أثناء الجلسة نحترم اختياره.
        if (manager.currentInterruptionFilter !=
            NotificationManager.INTERRUPTION_FILTER_PRIORITY
        ) {
            return
        }
        try {
            manager.setInterruptionFilter(
                if (previousFilter > 0) previousFilter
                else NotificationManager.INTERRUPTION_FILTER_ALL,
            )
        } catch (_: SecurityException) {
            // سحب الإذن أثناء الجلسة؛ يبقى الوضع بيد المستخدم.
        }
    }

    /** حالة الجلسة كما تعود إلى Dart في عقد القناة. */
    fun statusMap(context: Context): Map<String, Any?> {
        val session = FocusStore.load(context)
        val active = session?.isActive(context) == true
        return mapOf(
            "active" to active,
            "startedAtMillis" to (session?.startedAtMillis ?: 0L),
            "endsAtMillis" to
                (session?.effectiveEndsAtMillis(context) ?: 0L),
            "remainingMillis" to (session?.remainingMillis(context) ?: 0L),
            "durationMinutes" to (session?.durationMinutes ?: 0),
            "presetMinutes" to PRESET_MINUTES,
            "canStopEarly" to false,
            "lockedUntilEnd" to active,
            "blockedPackages" to (session?.blockedPackages?.toList() ?: emptyList()),
            "doNotDisturbApplied" to (session?.doNotDisturbApplied ?: false),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }
}
