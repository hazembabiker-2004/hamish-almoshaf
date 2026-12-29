package app.hamishalmushaf.quran.push

import android.content.Context
import app.hamishalmushaf.quran.notifications.NotificationChannels
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * جسر Firebase بالانعكاس في 0.1.7: التبعية وموارد الإعداد
 * تدخلان من سر GitHub فقط، والتهيئة يدوية هنا عند اشتراك
 * المستخدم في مواضيع المناسبات والتحديثات فقط، لا عند إقلاع
 * التطبيق ولا عند مجرد فتح الإعدادات. بلا ملف إعداد يعلن
 * notConfigured بصدق ويبقى التطبيق كاملاً بالإشعارات المحلية.
 * لا مفتاح ولا ملف إعداد في المستودع العام أبداً.
 */
object PushChannelHandler {
    const val CHANNEL = "app.hamishalmushaf.quran/push"

    fun register(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> result.success(if (configured(context)) "ready" else "notConfigured")
                "subscribe", "unsubscribe" -> {
                    val topics = call.argument<List<String>>("topics") ?: emptyList()
                    result.success(
                        topics.all { topic(context, it, call.method == "subscribe") },
                    )
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun configured(context: Context): Boolean {
        val id = context.resources.getIdentifier(
            "google_app_id", "string", context.packageName,
        )
        // فحص وجود الكلاس وحده بلا تهيئته: فتح الإعدادات لا
        // يهيئ Firebase، والتهيئة عند التفعيل فقط أسفل.
        return id != 0 && runCatching {
            Class.forName(
                "com.google.firebase.messaging.FirebaseMessaging",
                false,
                context.classLoader,
            )
        }.isSuccess
    }

    /**
     * تهيئة Firebase يدوياً هنا فقط: مزوّد التهيئة التلقائية
     * معطّل في المانيفست فلا يمس إقلاع التطبيق أبداً، وأول
     * اشتراك يهيئه من موارد google-services المدمجة.
     */
    private fun ensureInitialized(context: Context) {
        val appClass = Class.forName("com.google.firebase.FirebaseApp")
        val apps = appClass.getMethod("getApps", Context::class.java)
            .invoke(null, context) as List<*>
        if (apps.isEmpty()) {
            appClass.getMethod("initializeApp", Context::class.java)
                .invoke(null, context)
        }
    }

    private fun topic(
        context: Context,
        name: String,
        subscribe: Boolean,
    ): Boolean = runCatching {
        // قناة الدفع الافتراضية في المانيفست تنشأ قبل الاشتراك
        // حتى يعرض النظام رسائل الخلفية عليها ولا تضيع لغيابها.
        NotificationChannels.ensureCreated(context)
        ensureInitialized(context)
        val messagingClass =
            Class.forName("com.google.firebase.messaging.FirebaseMessaging")
        val instance = messagingClass.getMethod("getInstance").invoke(null)
        val method = if (subscribe) "subscribeToTopic" else "unsubscribeFromTopic"
        messagingClass.getMethod(method, String::class.java).invoke(instance, name)
        true
    }.getOrDefault(false)
}
