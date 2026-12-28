package app.hamishalmushaf.quran.notifications

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import app.hamishalmushaf.quran.R

/**
 * يعرض الإشعار عند إطلاق منبهه، ثم يحذفه من المخزن لأنه
 * إشعار مرة واحدة؛ الجدولة التالية مسؤولية Dart عند فتح
 * التطبيق أو تغيير الإعدادات (أفق أيام معلوم في العقد).
 */
class NotificationReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, Int.MIN_VALUE)
        val channel = intent.getStringExtra(EXTRA_CHANNEL) ?: return
        val title = intent.getStringExtra(EXTRA_TITLE) ?: return
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        if (id == Int.MIN_VALUE || channel !in NotificationChannels.ALL) {
            return
        }
        NotificationStore.remove(context, id)
        NotificationPoster.show(context, id, channel, title, body)
    }

    companion object {
        const val EXTRA_ID = "hamish_notification_id"
        const val EXTRA_CHANNEL = "hamish_notification_channel"
        const val EXTRA_TITLE = "hamish_notification_title"
        const val EXTRA_BODY = "hamish_notification_body"
    }
}

/**
 * بناء الإشعار وعرضه، مشترك بين مستقبِل المنبه والعرض الفوري
 * للتجربة من الإعدادات. بلا androidx: Notification.Builder
 * الأصلي يكفي لأن minSdk 26 والقنوات موجودة من Android 8.
 */
object NotificationPoster {

    /** لون المسجد من هوية التطبيق (AppColors.mosque). */
    private const val ACCENT_COLOR = 0xFF17573A.toInt()

    /**
     * يعرض الإشعار الآن؛ يعيد false بصدق إن كان إذن الإشعارات
     * مرفوضاً (Android 13+) فلا يعرض النظام شيئاً أصلاً، بدل
     * ادعاء عرض لم يحدث.
     */
    fun show(
        context: Context,
        id: Int,
        channelId: String,
        title: String,
        body: String,
    ): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        NotificationChannels.ensureCreated(context)
        val openApp = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
        val contentIntent = openApp?.let { launch ->
            PendingIntent.getActivity(
                context,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val notification = Notification.Builder(context, channelId)
            .setSmallIcon(R.drawable.ic_stat_hamish)
            .setColor(ACCENT_COLOR)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setCategory(Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .apply {
                if (contentIntent != null) {
                    setContentIntent(contentIntent)
                }
            }
            .build()
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager
        manager.notify(id, notification)
        return true
    }
}
