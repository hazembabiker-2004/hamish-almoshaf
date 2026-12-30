package app.hamishalmushaf.quran.focus

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import app.hamishalmushaf.quran.notifications.NotificationVibration

/**
 * إشعارات التركيز المحلية: إشعار الخدمة الأمامية الدائم أثناء
 * الجلسة، وإشعار انتهاء الوقت ورفع الحظر. كلها محلية بلا خادم.
 */
internal object FocusNotifications {

    const val ONGOING_ID = 48152
    const val ENDED_ID = 48153
    const val SHIELD_ID = 48154

    private const val CHANNEL_ONGOING = "hamish_focus_ongoing"
    private const val CHANNEL_ENDED = "hamish_focus_ended"
    private const val CHANNEL_SHIELD = "hamish_focus_shield"

    fun ensureChannels(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ONGOING,
                "وضع التركيز الصارم",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "يبقى ظاهراً ما دامت جلسة التركيز تعمل"
                setShowBadge(false)
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ENDED,
                "انتهاء التركيز",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "ينبهك عند انتهاء وقت التركيز ورفع الحظر"
            },
        )
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL_SHIELD,
                "تنبيه الحظر",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "يظهر إن فتح تطبيق محظور وتعذر إظهار شاشة التركيز"
                setShowBadge(false)
            },
        )
    }

    private fun smallIcon(context: Context): Icon {
        val iconRes = context.applicationInfo.icon
        return if (iconRes != 0) {
            Icon.createWithResource(context, iconRes)
        } else {
            Icon.createWithResource(context, android.R.drawable.sym_def_app_icon)
        }
    }

    private fun openAppIntent(context: Context): PendingIntent {
        val launch = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
        return PendingIntent.getActivity(
            context,
            0,
            launch ?: Intent(),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** إشعار الخدمة الأمامية: يبين أن الحظر يعمل ومتى ينتهي. */
    fun ongoing(context: Context, endsAtMillis: Long): Notification {
        ensureChannels(context)
        val remainingMinutes =
            ((endsAtMillis - System.currentTimeMillis()) / 60_000L)
                .coerceAtLeast(0L)
        return Notification.Builder(context, CHANNEL_ONGOING)
            .setSmallIcon(smallIcon(context))
            .setContentTitle("الحجب يعمل حتى ينتهي وقته")
            .setContentText(
                "بقي نحو $remainingMinutes دقيقة، ولا إيقاف مبكراً من التطبيق",
            )
            .setStyle(
                Notification.BigTextStyle().bigText(
                    "بقي نحو $remainingMinutes دقيقة. المكالمات والطوارئ " +
                        "والمنبهات ومواقيت الصلاة تعمل كالعادة.",
                ),
            )
            .setContentIntent(openAppIntent(context))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_SERVICE)
            .build()
    }

    /** إشعار رفع الحظر فور انتهاء الوقت. */
    fun notifyEnded(context: Context) {
        ensureChannels(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        val notification = Notification.Builder(context, CHANNEL_ENDED)
            .setSmallIcon(smallIcon(context))
            .setContentTitle("انتهى وقت التركيز")
            .setContentText("رفع الحظر عن التطبيقات المختارة، تقبل الله وردك")
            .setContentIntent(openAppIntent(context))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .build()
        try {
            manager.notify(ENDED_ID, notification)
            NotificationVibration.vibrate(context)
        } catch (_: SecurityException) {
            // إذن الإشعارات مسحوب؛ رفع الحظر نفسه لا يتوقف عليه.
        }
    }

    /**
     * بديل صادق إن سحب إذن الظهور فوق التطبيقات أثناء الجلسة:
     * إشعار عالٍ ظاهر يفتح شاشة التركيز عند ضغطه فقط، بلا
     * إشعار ملء شاشة. لا يدّعى هنا حظر كامل بلا إذن الظهور.
     */
    fun notifyShieldFallback(context: Context, blockedLabel: String) {
        ensureChannels(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        val shieldIntent = Intent(context, FocusShieldActivity::class.java)
            .putExtra(FocusShieldActivity.EXTRA_BLOCKED_LABEL, blockedLabel)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
        val openShield = PendingIntent.getActivity(
            context,
            1,
            shieldIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = Notification.Builder(context, CHANNEL_SHIELD)
            .setSmallIcon(smallIcon(context))
            .setContentTitle("هذا التطبيق محظور أثناء التركيز")
            .setContentText("«$blockedLabel» ينتظر حتى ينتهي وقت وردك")
            .setContentIntent(openShield)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
        try {
            manager.notify(SHIELD_ID, builder.build())
            NotificationVibration.vibrate(context)
        } catch (_: SecurityException) {
            // بلا إذن إشعارات لا بديل مرئياً؛ تبقى الخدمة والعدّاد.
        }
    }

    fun cancelShieldFallback(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        manager.cancel(SHIELD_ID)
    }
}
