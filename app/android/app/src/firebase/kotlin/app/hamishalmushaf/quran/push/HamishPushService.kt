package app.hamishalmushaf.quran.push

import app.hamishalmushaf.quran.notifications.NotificationChannels
import app.hamishalmushaf.quran.notifications.NotificationPoster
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
            // إشعار دفع غني كالمحلي تماماً: أيقونة رسمية صغيرة
            // وكبيرة ونص كامل وسطر بيانات وأزرار فتح واستماع
            // وذكر لاحقاً، كلها من بيانات الرسالة إن أرسلت.
            val channel = message.data["channel"]
                ?.let { NotificationChannels.normalize(it) }
                ?: NotificationChannels.OCCASIONS
            NotificationPoster.show(
                this,
                (System.currentTimeMillis() % Int.MAX_VALUE).toInt(),
                channel,
                title ?: "هامش المصحف",
                body ?: "",
                message.data["subText"] ?: "",
                message.data["section"] ?: "",
                message.data["listenSection"] ?: "",
                message.data["snoozeMinutes"]?.toIntOrNull() ?: 15,
                System.currentTimeMillis(),
            )
        }
    }

    override fun onNewToken(token: String) {
        // لا خادم خاصاً بنا يرسل إليه الرمز: الاشتراك في مواضيع
        // المناسبات والتحديثات وحده طريق الإرسال، فلا يحفظ الرمز
        // ولا يرسل إلى أي جهة.
    }

}
