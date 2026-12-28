package app.hamishalmushaf.quran.focus

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * بدء جلسة التركيز وإنهاؤها: الحفظ، منبه الانتهاء الدقيق،
 * عدم الإزعاج الاختياري، وإطلاق الخدمة الأمامية أو إيقافها.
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

    sealed class StartResult {
        data class Started(val session: FocusStore.Session) : StartResult()
        data class Rejected(val code: String, val message: String) : StartResult()
    }

    fun start(
        context: Context,
        minutes: Int,
        requestedPackages: List<String>,
        enableDoNotDisturb: Boolean,
    ): StartResult {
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

        val session = FocusStore.Session(
            startedAtMillis = now,
            endsAtMillis = now + minutes * 60_000L,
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
     * إنهاء مبكر من داخل التطبيق بيد المستخدم. شاشة الحظر نفسها
     * لا تعرض زر إنهاء احتكاكاً مقصوداً، لكن لا قفل مطلقاً:
     * الإعدادات وإيقاف التطبيق قسراً متاحان دائماً من النظام.
     */
    fun stopEarly(context: Context) {
        finish(context, notify = false)
    }

    /** انتهى الوقت: رفع الحظر فوراً وإشعار محلي. */
    fun onTimeExpired(context: Context) {
        val session = FocusStore.load(context) ?: return
        if (session.endsAtMillis > System.currentTimeMillis()) {
            // منبه مبكر بعد تغيير ساعة الجهاز؛ يعاد جدولة الحقيقي.
            scheduleEndAlarm(context, session.endsAtMillis)
            FocusService.start(context)
            return
        }
        finish(context, notify = true)
    }

    /**
     * استئناف بعد الإقلاع أو تحديث التطبيق أو تغيير الساعة:
     * جلسة سارية تستأنف خدمتها ومنبهها، ومنتهية ترفع حظرها
     * وتنبه إن كان انتهاؤها قريباً لم يعلن بعد.
     */
    fun resumeIfNeeded(context: Context) {
        val session = FocusStore.load(context) ?: return
        val now = System.currentTimeMillis()
        if (session.isActiveAt(now)) {
            scheduleEndAlarm(context, session.endsAtMillis)
            FocusService.start(context)
        } else {
            finish(context, notify = true)
        }
    }

    private fun finish(context: Context, notify: Boolean) {
        val session = FocusStore.load(context)
        cancelEndAlarm(context)
        if (session?.doNotDisturbApplied == true) {
            restoreDoNotDisturb(context, session.previousInterruptionFilter)
        }
        FocusStore.clear(context)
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
        val now = System.currentTimeMillis()
        val session = FocusStore.load(context)
        val active = session?.isActiveAt(now) == true
        return mapOf(
            "active" to active,
            "startedAtMillis" to (session?.startedAtMillis ?: 0L),
            "endsAtMillis" to (session?.endsAtMillis ?: 0L),
            "remainingMillis" to (session?.remainingMillis(now) ?: 0L),
            "blockedPackages" to (session?.blockedPackages?.toList() ?: emptyList()),
            "doNotDisturbApplied" to (session?.doNotDisturbApplied ?: false),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }
}
