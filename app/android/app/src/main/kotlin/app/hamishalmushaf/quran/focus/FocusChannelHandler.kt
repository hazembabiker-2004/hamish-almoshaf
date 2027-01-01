package app.hamishalmushaf.quran.focus

import android.app.Activity
import android.content.Intent
import android.content.pm.ApplicationInfo
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * معالج قناة وضع التركيز الصارم بين Dart والأصلي.
 *
 * العقد الكامل في lib/core/focus/README.md. التسجيل سطر واحد
 * يضيفه المدمج في MainActivity (خارج حدود هذا الوكيل):
 *
 *     MethodChannel(messenger, FocusChannelHandler.CHANNEL)
 *         .setMethodCallHandler(FocusChannelHandler(this))
 *
 * ولا إذن يطلب من هنا تلقائياً: openPermissionSettings لا
 * يستدعى إلا من الواجهة عند أول ضغط على البدء، واحداً واحداً.
 */
internal class FocusChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionStatus" ->
                result.success(FocusPermissions.status(activity))

            "openPermissionSettings" -> {
                val permission = call.argument<String>("permission")
                if (permission == null || permission !in FocusPermissions.ORDER) {
                    result.error(
                        "INVALID_PERMISSION",
                        "إذن غير معروف: $permission",
                        FocusPermissions.ORDER,
                    )
                } else {
                    result.success(
                        FocusPermissions.openSettings(activity, permission),
                    )
                }
            }

            // قراءة التطبيقات على خيط خلفي: كانت على الخيط الرئيسي
            // فتجمد التطبيق كله عند فتح قسم التركيز.
            "listLaunchableApps" -> appsExecutor.execute {
                val apps = try {
                    listLaunchableApps()
                } catch (_: Throwable) {
                    emptyList()
                }
                activity.runOnUiThread { result.success(apps) }
            }

            "startSession" -> startSession(call, result)

            "stopSession" -> {
                if (FocusSessionManager.rejectEarlyStop(activity)) {
                    result.error(
                        "SESSION_LOCKED_UNTIL_END",
                        "الحجب مستمر حتى ينتهي وقته، والمكالمات والطوارئ " +
                            "والمنبهات ومواقيت الصلاة تعمل كالعادة",
                        FocusSessionManager.statusMap(activity),
                    )
                } else {
                    result.success(FocusSessionManager.statusMap(activity))
                }
            }

            "getSessionStatus" -> {
                // فتح التطبيق أو الإعدادات فرصة استئناف إن قتلت
                // واجهة المصنّع الخدمة أو حجب بدءها التلقائي.
                try {
                    FocusSessionManager.resumeIfNeeded(activity)
                } catch (_: RuntimeException) {
                    // تبقى الحالة المحفوظة هي الجواب الصادق.
                }
                result.success(FocusSessionManager.statusMap(activity))
            }

            else -> result.notImplemented()
        }
    }

    private fun startSession(call: MethodCall, result: MethodChannel.Result) {
        val minutes = call.argument<Int>("minutes")
        val blocked = call.argument<List<String>>("blockedPackages")
        // عدم الإزعاج اختيار صريح وحده؛ غيابه يعني بقية الهاتف طبيعية.
        val enableDnd = call.argument<Boolean>("enableDoNotDisturb") ?: false
        val commitUntilEnd = call.argument<Boolean>("commitUntilEnd") ?: true
        if (minutes == null || blocked == null) {
            result.error(
                "INVALID_ARGUMENT",
                "minutes وblockedPackages لازمان لبدء التركيز",
                null,
            )
            return
        }
        when (val outcome = FocusSessionManager.start(
            activity, minutes, blocked, enableDnd, commitUntilEnd,
        )) {
            is FocusSessionManager.StartResult.Started ->
                result.success(FocusSessionManager.statusMap(activity))
            is FocusSessionManager.StartResult.Rejected ->
                result.error(outcome.code, outcome.message, null)
        }
    }

    /**
     * التطبيقات القابلة للفتح من المشغّل ليختار منها المستخدم،
     * بلا إذن QUERY_ALL_PACKAGES المقيد في المتجر: رؤية
     * المشغّل تأتي من <queries> في مقتطف المانيفست. كل تطبيق
     * موسوم إن كان مما لا يحظر أبداً وسبب ذلك، فتعطله الواجهة
     * بشرح لا بإخفاء.
     */
    private fun listLaunchableApps(): List<Map<String, Any?>> {
        val launcher = Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
        @Suppress("DEPRECATION")
        val resolved = activity.packageManager
            .queryIntentActivities(launcher, 0)
        val reasons = FocusGuard.neverBlockReasons(activity)
        val byPackage = LinkedHashMap<String, Map<String, Any?>>()
        for (info in resolved) {
            val appInfo = info.activityInfo?.applicationInfo ?: continue
            val packageName = appInfo.packageName ?: continue
            if (byPackage.containsKey(packageName)) continue
            val reason = reasons[packageName]
                ?: FocusGuard.neverBlockReason(activity, packageName)
            byPackage[packageName] = mapOf(
                "packageName" to packageName,
                "label" to activity.packageManager
                    .getApplicationLabel(appInfo).toString(),
                "category" to categoryName(appInfo.category),
                "isSystem" to
                    (appInfo.flags and ApplicationInfo.FLAG_SYSTEM != 0),
                "neverBlocked" to (reason != null),
                "neverBlockReason" to reason,
            )
        }
        return byPackage.values.sortedBy {
            (it["label"] as? String)?.lowercase() ?: ""
        }
    }

    /** فئة التطبيق كما أعلنها مطوره، لتجميع الواجهة اختيارياً. */
    private fun categoryName(category: Int): String = when (category) {
        ApplicationInfo.CATEGORY_SOCIAL -> "social"
        ApplicationInfo.CATEGORY_GAME -> "game"
        ApplicationInfo.CATEGORY_VIDEO -> "video"
        ApplicationInfo.CATEGORY_AUDIO -> "audio"
        ApplicationInfo.CATEGORY_IMAGE -> "image"
        ApplicationInfo.CATEGORY_NEWS -> "news"
        ApplicationInfo.CATEGORY_MAPS -> "maps"
        ApplicationInfo.CATEGORY_PRODUCTIVITY -> "productivity"
        else -> "undefined"
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/focus"
        private val appsExecutor = Executors.newSingleThreadExecutor()
    }
}
