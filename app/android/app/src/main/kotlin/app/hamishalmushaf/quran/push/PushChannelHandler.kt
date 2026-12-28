package app.hamishalmushaf.quran.push

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * جسر Firebase بالانعكاس: بلا مكتبة Firebase في البناء الحالي
 * يعلن notConfigured بصدق، وعند وصول google-services.json
 * وإعادة البناء تدخل التبعية شرطياً فيعمل الاشتراك فعلياً.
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
        return id != 0 && runCatching {
            Class.forName("com.google.firebase.messaging.FirebaseMessaging")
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
        ensureInitialized(context)
        val messagingClass =
            Class.forName("com.google.firebase.messaging.FirebaseMessaging")
        val instance = messagingClass.getMethod("getInstance").invoke(null)
        val method = if (subscribe) "subscribeToTopic" else "unsubscribeFromTopic"
        messagingClass.getMethod(method, String::class.java).invoke(instance, name)
        true
    }.getOrDefault(false)
}
