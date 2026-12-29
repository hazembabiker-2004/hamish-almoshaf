package app.hamishalmushaf.quran.push

import android.app.Service
import android.content.Intent
import android.os.IBinder
import app.hamishalmushaf.quran.notifications.NotificationChannels
import app.hamishalmushaf.quran.notifications.NotificationPoster

/**
 * بديل بلا Firebase: يدخل البناء فقط عند غياب google-services.json
 * محلياً (Gradle والبناء اليدوي معاً)، فلا تنكسر الترجمة بلا تبعية
 * firebase-messaging ويبقى التطبيق كاملاً بالإشعارات المحلية.
 * عند وجود الملف تدخل النسخة الأساسية الممتدة من
 * FirebaseMessagingService بدلاً من هذه، ولا تجتمع النسختان أبداً.
 *
 * إن وصلته رسالة رغم غياب Firebase يعرضها بالعارض الغني
 * نفسه على قناة المناسبات، بالأيقونة الرسمية وRTL والأزرار،
 * ككل إشعار آخر في التطبيق تماماً.
 */
class HamishPushService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val extras = intent?.extras
        val title = extras?.getString("gcm.notification.title")
            ?: extras?.getString("title")
        val body = extras?.getString("gcm.notification.body")
            ?: extras?.getString("body")
        if (!title.isNullOrBlank() || !body.isNullOrBlank()) {
            NotificationPoster.show(
                this,
                (System.currentTimeMillis() % Int.MAX_VALUE).toInt(),
                NotificationChannels.OCCASIONS,
                title ?: "هامش المصحف",
                body ?: "",
                extras?.getString("subText") ?: "",
                extras?.getString("section") ?: "",
                extras?.getString("listenSection") ?: "",
                extras?.getString("snoozeMinutes")?.toIntOrNull() ?: 15,
                System.currentTimeMillis(),
            )
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }
}
