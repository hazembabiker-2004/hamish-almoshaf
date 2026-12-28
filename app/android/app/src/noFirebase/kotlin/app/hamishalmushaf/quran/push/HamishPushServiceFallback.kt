package app.hamishalmushaf.quran.push

import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder
import androidx.core.app.NotificationCompat
import app.hamishalmushaf.quran.MainActivity
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.notifications.NotificationChannels

/**
 * بديل بلا Firebase: يدخل البناء فقط عند غياب google-services.json
 * محلياً (Gradle والبناء اليدوي معاً)، فلا تنكسر الترجمة بلا تبعية
 * firebase-messaging ويبقى التطبيق كاملاً بالإشعارات المحلية.
 * عند وجود الملف تدخل النسخة الأساسية الممتدة من
 * FirebaseMessagingService بدلاً من هذه، ولا تجتمع النسختان أبداً.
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
            show(title ?: "هامش المصحف", body ?: "")
        }
        stopSelf(startId)
        return START_NOT_STICKY
    }

    private fun show(title: String, body: String) {
        NotificationChannels.ensureCreated(this)
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = NotificationCompat.Builder(this, NotificationChannels.RAMADAN)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        val manager = getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        manager.notify((System.currentTimeMillis() % Int.MAX_VALUE).toInt(), notification)
    }
}
