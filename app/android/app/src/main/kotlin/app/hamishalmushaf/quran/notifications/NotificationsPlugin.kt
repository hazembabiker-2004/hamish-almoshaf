package app.hamishalmushaf.quran.notifications

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * عقد MethodChannel للإشعارات المحلية، اسمه حرفياً
 * `app.hamishalmushaf.quran/notifications` (العقد الكامل في
 * lib/core/notifications/README.md).
 *
 * التسجيل من MainActivity بسطر واحد، وتمرر نتيجة إذن
 * الإشعارات إليه بسطر ثانٍ، كما في README؛ هذا الملف لا يعدل
 * MainActivity بنفسه احتراماً لحدود الوكلاء.
 *
 * إذن الإشعارات لا يطلب إلا حين يستدعي Dart
 * requestNotificationPermission: عند تفعيل المستخدم
 * للإشعارات، أو في تدفق أذونات أول فتح واحداً واحداً.
 */
class NotificationsPlugin private constructor(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    /** نتيجة طلب إذن جارٍ، تكمل عند رد المستخدم. */
    private var pendingPermissionResult: MethodChannel.Result? = null

    private val context: Context get() = activity.applicationContext

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionStatus" -> result.success(permissionStatus())
            "requestNotificationPermission" -> requestPermission(result)
            "openExactAlarmSettings" -> result.success(openExactAlarmSettings())
            "openNotificationSettings" ->
                result.success(openNotificationSettings())
            "schedule" -> schedule(call, result)
            "cancel" -> cancel(call, result)
            "cancelChannel" -> cancelChannel(call, result)
            "cancelAll" ->
                result.success(NotificationScheduler.cancelAll(context))
            "getScheduled" -> result.success(
                NotificationStore.loadAll(context).map { item ->
                    mapOf(
                        "id" to item.id,
                        "channel" to item.channelId,
                        "title" to item.title,
                        "body" to item.body,
                        "triggerAtMillis" to item.triggerAtMillis,
                        "subText" to item.subText,
                        "section" to item.section,
                        "listenSection" to item.listenSection,
                        "snoozeMinutes" to item.snoozeMinutes,
                        "snoozed" to item.snoozed,
                        "repeatEveryMinutes" to item.repeatEveryMinutes,
                        "quietNight" to item.quietNight,
                        "quietStartMinutes" to item.quietStartMinutes,
                        "quietEndMinutes" to item.quietEndMinutes,
                        "poolIndex" to item.poolIndex,
                        "adhanFilePath" to item.adhanFilePath,
                        "adhanMuezzinNameAr" to item.adhanMuezzinNameAr,
                        "dhikrPool" to item.dhikrPool.map { dhikr ->
                            mapOf(
                                "text" to dhikr.text,
                                "source" to dhikr.source,
                                "repeat" to dhikr.repeat,
                            )
                        },
                    )
                },
            )
            "showNow" -> showNow(call, result)
            else -> result.notImplemented()
        }
    }

    /**
     * يكمل طلب الإذن الجاري؛ يناديه MainActivity من
     * onRequestPermissionsResult. يعيد true إن كان الطلب لنا.
     */
    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_POST_NOTIFICATIONS) {
            return false
        }
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
        return true
    }

    private fun notificationsGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            return true
        }
        return context.checkSelfPermission(
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun permissionStatus(): Map<String, Any> = mapOf(
        "notificationsGranted" to notificationsGranted(),
        "exactAlarmsAllowed" to NotificationScheduler.canScheduleExact(context),
        "sdkInt" to Build.VERSION.SDK_INT,
    )

    private fun requestPermission(result: MethodChannel.Result) {
        if (notificationsGranted()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error(
                "permission_in_progress",
                "طلب إذن إشعارات جارٍ أصلاً",
                null,
            )
            return
        }
        pendingPermissionResult = result
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_POST_NOTIFICATIONS,
        )
    }

    /**
     * يفتح شاشة منح المنبهات الدقيقة (Android 12+)؛ يعيد false
     * إن لا حاجة أو لا شاشة، فلا يوهم Dart بفتح لم يحدث. لا
     * يفتح تلقائياً أبداً: Dart يعرضه على المستخدم أولاً.
     */
    private fun openExactAlarmSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            NotificationScheduler.canScheduleExact(context)
        ) {
            return false
        }
        val intent = Intent(
            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
            Uri.parse("package:${context.packageName}"),
        )
        return try {
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openNotificationSettings(): Boolean {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        return try {
            activity.startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    /**
     * يجدول قائمة إشعارات جاهزة من Dart. الماضي يرفض ويعدّ في
     * skippedPast ولا يعرض فوراً، والفاسد يرفض بخطأ صريح حتى
     * لا يختفي إشعار بصمت. يعيد كم جدول وكم كان دقيقاً وكم
     * غير دقيق، ليخبر Dart المستخدم بصدق عن الدقة.
     */
    private fun schedule(call: MethodCall, result: MethodChannel.Result) {
        val rawItems = call.argument<List<*>>("items")
        if (rawItems == null) {
            result.error("bad_args", "schedule بلا items", null)
            return
        }
        val now = System.currentTimeMillis()
        var scheduled = 0
        var exact = 0
        var inexact = 0
        var skippedPast = 0
        for (raw in rawItems) {
            val map = raw as? Map<*, *>
            val item = map?.let {
                ScheduledNotification.fromJson(JSONObject(it))
            }
            if (item == null) {
                result.error("bad_item", "عنصر إشعار فاسد: $raw", null)
                return
            }
            if (item.triggerAtMillis <= now) {
                skippedPast++
                continue
            }
            if (NotificationScheduler.schedule(context, item)) {
                exact++
            } else {
                inexact++
            }
            scheduled++
        }
        result.success(
            mapOf(
                "scheduled" to scheduled,
                "exact" to exact,
                "inexact" to inexact,
                "skippedPast" to skippedPast,
            ),
        )
    }

    private fun cancel(call: MethodCall, result: MethodChannel.Result) {
        val ids = call.argument<List<*>>("ids")
        if (ids == null) {
            result.error("bad_args", "cancel بلا ids", null)
            return
        }
        var cancelled = 0
        for (raw in ids) {
            val id = (raw as? Number)?.toInt() ?: continue
            NotificationScheduler.cancel(context, id)
            cancelled++
        }
        result.success(cancelled)
    }

    private fun cancelChannel(call: MethodCall, result: MethodChannel.Result) {
        val channel = call.argument<String>("channel")
            ?.let { NotificationChannels.normalize(it) }
        if (channel == null) {
            result.error("bad_args", "قناة غير معروفة", null)
            return
        }
        result.success(NotificationScheduler.cancelChannel(context, channel))
    }

    /** عرض فوري لتجربة الإعدادات؛ false إن الإذن مرفوض. */
    private fun showNow(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<Number>("id")?.toInt()
        val channel = call.argument<String>("channel")
            ?.let { NotificationChannels.normalize(it) }
        val title = call.argument<String>("title")
        val body = call.argument<String>("body") ?: ""
        if (id == null || channel == null || title.isNullOrBlank()) {
            result.error("bad_args", "showNow ناقص الحقول", null)
            return
        }
        result.success(
            NotificationPoster.show(
                context,
                id,
                channel,
                title,
                body,
                call.argument<String>("subText") ?: "",
                call.argument<String>("section") ?: "",
                call.argument<String>("listenSection") ?: "",
                call.argument<Number>("snoozeMinutes")?.toInt() ?: 0,
                System.currentTimeMillis(),
            ),
        )
    }

    companion object {
        /** اسم القناة حرفياً كما في Dart. */
        const val CHANNEL_NAME = "app.hamishalmushaf.quran/notifications"

        private const val REQUEST_POST_NOTIFICATIONS = 18441

        /**
         * يسجل المعالج على محرك Flutter ويعيد النسخة ليمرر لها
         * MainActivity نتيجة طلب الإذن. انظر README للتكامل.
         */
        fun register(
            messenger: BinaryMessenger,
            activity: Activity,
        ): NotificationsPlugin {
            val plugin = NotificationsPlugin(activity)
            MethodChannel(messenger, CHANNEL_NAME)
                .setMethodCallHandler(plugin)
            NotificationChannels.ensureCreated(activity.applicationContext)
            return plugin
        }
    }
}
