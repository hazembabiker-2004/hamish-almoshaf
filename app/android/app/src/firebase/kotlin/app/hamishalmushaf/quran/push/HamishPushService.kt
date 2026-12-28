package app.hamishalmushaf.quran.push

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import app.hamishalmushaf.quran.MainActivity
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.notifications.NotificationChannels
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * استقبال دفع Firebase Cloud Messaging فعلياً.
 *
 * تدخل هذه النسخة البناء فقط عند وجود google-services.json محلياً
 * خارج Git (عندها تدخل تبعية firebase-messaging وموارد
 * google_app_id وغيرها). بدونه يستبدلها البناء بالبديل في
 * src/noFirebase فلا تنكسر الترجمة ويبقى التطبيق كاملاً محلياً.
 * يعرض الإشعار على قناة المناسبات المحلية نفسها فلا يكسر
 * الإشعارات المحلية ولا يكررها. رسائل notification في الخلفية
 * يعرضها النظام بنفسه على القناة الافتراضية في المانيفست، وهذه
 * الخدمة تعالج ما يصل التطبيق في المقدمة ورسائل البيانات.
 */
class HamishPushService : FirebaseMessagingService() {
    override fun onCreate() {
        super.onCreate()
        // مزوّد التهيئة التلقائية معطّل حتى لا يمس إقلاع
        // التطبيق؛ تهيئة يدوية آمنة هنا عند وصول دفع فقط.
        runCatching {
            if (FirebaseApp.getApps(this).isEmpty()) {
                FirebaseApp.initializeApp(this)
            }
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val title = message.notification?.title ?: message.data["title"]
        val body = message.notification?.body ?: message.data["body"]
        if (!title.isNullOrBlank() || !body.isNullOrBlank()) {
            show(title ?: "هامش المصحف", body ?: "")
        }
    }

    override fun onNewToken(token: String) {
        // لا خادم خاصاً بنا يرسل إليه الرمز: الاشتراك في مواضيع
        // المناسبات والتحديثات وحده طريق الإرسال، فلا يحفظ الرمز
        // ولا يرسل إلى أي جهة.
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
