package app.hamishalmushaf.quran.notifications

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * جدولة الإشعارات بـ AlarmManager المحلي، بلا أي خدمة خارجية.
 *
 * الدقة بصدق: من Android 12 لا منبه دقيق إلا بإذن
 * SCHEDULE_EXACT_ALARM الذي يمنحه المستخدم من إعدادات النظام.
 * عند وجود الإذن نستعمل setExactAndAllowWhileIdle فيصل التنبيه
 * في وقته ولو الجهاز نائماً؛ وعند غيابه نستعمل
 * setAndAllowWhileIdle غير الدقيق، وقد يؤخره النظام ويجمعه مع
 * غيره توفيراً للبطارية، فلا ندّعي دقة لا نملكها. تعيد
 * [schedule] هل كان المنبه دقيقاً ليعرف Dart ويخبر المستخدم.
 */
object NotificationScheduler {

    /** هل يسمح النظام الآن بمنبهات دقيقة لهذا التطبيق؟ */
    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            return true
        }
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return alarms.canScheduleExactAlarms()
    }

    /**
     * يسلّح منبه إشعار واحد ويحفظه في المخزن لإعادة الإقلاع.
     * يعيد true إن كان المنبه دقيقاً وfalse إن كان غير دقيق.
     * الإشعار الماضي وقته لا يجدول هنا؛ يرفضه المستدعي قبله.
     */
    fun schedule(context: Context, item: ScheduledNotification): Boolean {
        NotificationChannels.ensureCreated(context)
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context, item)
        val exact = canScheduleExact(context)
        if (exact) {
            alarms.setExactAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                item.triggerAtMillis,
                pending,
            )
        } else {
            alarms.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                item.triggerAtMillis,
                pending,
            )
        }
        NotificationStore.upsert(context, item)
        return exact
    }

    /**
     * يلغي منبه معرف واحد ويحذفه من المخزن، ويحذف نسخته
     * المعروضة من درج الإشعارات إن كانت ظهرت أصلاً.
     */
    fun cancel(context: Context, id: Int) {
        cancelAlarm(context, id)
        dismissDisplayed(context, id)
        NotificationStore.remove(context, id)
    }

    /** حذف إشعار معروض من الدرج بمعرفه، بلا مساس بجدولته. */
    fun dismissDisplayed(context: Context, id: Int) {
        val manager = context.getSystemService(
            Context.NOTIFICATION_SERVICE,
        ) as NotificationManager
        manager.cancel(id)
    }

    /** يلغي كل منبهات قناة واحدة؛ يعيد عدد الملغى. */
    fun cancelChannel(context: Context, channelId: String): Int {
        // معرف قناة قديمة يلغي فئته الحالية، والمخزن محول
        // إلى الحالية عند قراءته أصلاً.
        val current = NotificationChannels.normalize(channelId) ?: return 0
        val removed = NotificationStore.removeChannel(context, current)
        removed.forEach {
            cancelAlarm(context, it.id)
            dismissDisplayed(context, it.id)
        }
        return removed.size
    }

    /** يلغي كل المنبهات ويفرغ المخزن؛ يعيد عدد الملغى. */
    fun cancelAll(context: Context): Int {
        val removed = NotificationStore.clear(context)
        removed.forEach {
            cancelAlarm(context, it.id)
            dismissDisplayed(context, it.id)
        }
        return removed.size
    }

    /**
     * يعيد تسليح كل ما في المخزن بعد الإقلاع أو تغيير الساعة:
     * المستقبل يعاد جدولةً، والماضي يرمى بصمت ولا يعرض متأخراً
     * لأن تنبيه صلاة فاتت لا نفع فيه ويزعج. يعيد عدد المعاد.
     */
    fun rescheduleAll(context: Context): Int {
        val now = System.currentTimeMillis()
        val stored = NotificationStore.loadAll(context)
        var rearmed = 0
        for (item in stored) {
            when {
                item.triggerAtMillis > now -> {
                    schedule(context, item)
                    rearmed++
                }
                // سلسلة «ذكر كل ٣ دقائق» فات موعدها والجهاز
                // مطفأ أو الساعة تبدلت: تستأنف بذكر جديد بعد
                // فترتها من الآن، مؤجلة لنهاية الهدوء الليلي،
                // فلا تموت حتى يفتح التطبيق.
                item.repeatEveryMinutes > 0 -> {
                    val next = item.nextInChain(now)
                    if (next != null) {
                        schedule(context, next)
                        rearmed++
                    } else {
                        NotificationStore.remove(context, item.id)
                    }
                }
                else -> NotificationStore.remove(context, item.id)
            }
        }
        return rearmed
    }

    private fun cancelAlarm(context: Context, id: Int) {
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, NotificationReceiver::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
        )
        if (pending != null) {
            alarms.cancel(pending)
            pending.cancel()
        }
    }

    private fun pendingIntent(
        context: Context,
        item: ScheduledNotification,
    ): PendingIntent {
        val intent = Intent(context, NotificationReceiver::class.java)
            .putExtra(NotificationReceiver.EXTRA_ID, item.id)
            .putExtra(NotificationReceiver.EXTRA_CHANNEL, item.channelId)
            .putExtra(NotificationReceiver.EXTRA_TITLE, item.title)
            .putExtra(NotificationReceiver.EXTRA_BODY, item.body)
            .putExtra(NotificationReceiver.EXTRA_SUB_TEXT, item.subText)
            .putExtra(NotificationReceiver.EXTRA_SECTION, item.section)
            .putExtra(
                NotificationReceiver.EXTRA_LISTEN_SECTION,
                item.listenSection,
            )
            .putExtra(
                NotificationReceiver.EXTRA_SNOOZE_MINUTES,
                item.snoozeMinutes,
            )
            .putExtra(
                NotificationReceiver.EXTRA_TRIGGER_AT,
                item.triggerAtMillis,
            )
            .putExtra(
                NotificationReceiver.EXTRA_REPEAT_EVERY,
                item.repeatEveryMinutes,
            )
            .putExtra(
                NotificationReceiver.EXTRA_QUIET_NIGHT,
                item.quietNight,
            )
            .putExtra(
                NotificationReceiver.EXTRA_QUIET_START,
                item.quietStartMinutes,
            )
            .putExtra(
                NotificationReceiver.EXTRA_QUIET_END,
                item.quietEndMinutes,
            )
            .putExtra(
                NotificationReceiver.EXTRA_ADHAN_FILE,
                item.adhanFilePath,
            )
            .putExtra(
                NotificationReceiver.EXTRA_ADHAN_MUEZZIN,
                item.adhanMuezzinNameAr,
            )
        return PendingIntent.getBroadcast(
            context,
            item.id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
