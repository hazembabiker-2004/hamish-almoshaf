package app.hamishalmushaf.quran.focus

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings

/**
 * أذونات وضع التركيز الصارم: فحصها وفتح صفحتها في الإعدادات.
 *
 * لا يطلب أي إذن عند فتح التطبيق ولا عند فتح الإعدادات: الواجهة
 * تستدعي هذا عند أول ضغط على بدء التركيز فقط، واحداً واحداً
 * بشرح قبل كل واحد (النصوص في lib/core/focus)، ثم تعيد الفحص
 * عند عودة المستخدم. الإلزامي للحظر فعلاً اثنان: الوصول إلى
 * الاستعمال لمعرفة التطبيق الأمامي، والظهور فوق التطبيقات
 * لإظهار شاشة التركيز. الباقي يقوّي البقاء والتنبيه ويجوز تخطيه.
 */
internal object FocusPermissions {

    const val USAGE_ACCESS = "usageAccess"
    const val OVERLAY = "overlay"
    const val WINDOW_GUARD = "windowGuard"
    const val DO_NOT_DISTURB = "doNotDisturb"
    const val NOTIFICATIONS = "notifications"
    const val EXACT_ALARMS = "exactAlarms"
    const val BOOT = "boot"

    /** ترتيب الطلب واحداً واحداً كما في عقد Dart. */
    val ORDER = listOf(
        USAGE_ACCESS, OVERLAY, WINDOW_GUARD, DO_NOT_DISTURB,
        NOTIFICATIONS, EXACT_ALARMS, BOOT,
    )

    /** بلا هذين لا حظر حقيقياً، فلا تبدأ الجلسة بدونهما. */
    val REQUIRED = setOf(USAGE_ACCESS, OVERLAY)

    const val REQUEST_NOTIFICATIONS = 48151

    fun status(context: Context): Map<String, Boolean> = mapOf(
        USAGE_ACCESS to hasUsageAccess(context),
        OVERLAY to Settings.canDrawOverlays(context),
        WINDOW_GUARD to hasWindowGuard(context),
        DO_NOT_DISTURB to hasDoNotDisturbAccess(context),
        NOTIFICATIONS to hasNotifications(context),
        EXACT_ALARMS to hasExactAlarms(context),
        BOOT to hasBootPermission(context),
    )

    fun hasUsageAccess(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE)
            as? AppOpsManager ?: return false
        val mode = appOps.checkOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            Process.myUid(),
            context.packageName,
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /**
     * حارس النوافذ مفعّل؟ يفحص قائمة خدمات إمكانية الوصول
     * المفعلة عند النظام، فلا يعتمد على علم محفوظ قد يكذب.
     */
    fun hasWindowGuard(context: Context): Boolean {
        val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE)
            as? android.view.accessibility.AccessibilityManager ?: return false
        val enabled = try {
            manager.getEnabledAccessibilityServiceList(
                android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_GENERIC,
            )
        } catch (_: RuntimeException) {
            return false
        }
        return enabled.any { info ->
            info.resolveInfo.serviceInfo.packageName == context.packageName &&
                info.resolveInfo.serviceInfo.name ==
                FocusAccessibilityService::class.java.name
        }
    }

    fun hasDoNotDisturbAccess(context: Context): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return false
        return manager.isNotificationPolicyAccessGranted
    }

    fun hasNotifications(context: Context): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return false
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun hasExactAlarms(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarms = context.getSystemService(Context.ALARM_SERVICE)
            as? AlarmManager ?: return false
        return alarms.canScheduleExactAlarms()
    }

    /**
     * RECEIVE_BOOT_COMPLETED إذن عادي يمنح بالتثبيت إن أعلن في
     * المانيفست، فلا صفحة منح له في أندرويد الخام. بعض واجهات
     * المصنّعين تضيف «بدء تلقائي» خاصاً بها لا واجهة موحدة له،
     * فيفتح لهذا البند صفحة التطبيق في الإعدادات ليراجعها
     * المستخدم بنفسه، ولا وعد بأن كل جهاز سيستأنف بعد الإقلاع.
     */
    fun hasBootPermission(context: Context): Boolean =
        context.checkSelfPermission(Manifest.permission.RECEIVE_BOOT_COMPLETED) ==
            PackageManager.PERMISSION_GRANTED

    /**
     * يفتح صفحة الإذن مباشرة في الإعدادات، أو يطلب إذن الإشعارات
     * بالنافذة النظامية إن لم يطلب من قبل. يعيد true إن انطلق
     * الطلب أو فتحت الصفحة؛ المنح نفسه يتحقق منه بإعادة الفحص.
     */
    fun openSettings(activity: Activity, permission: String): Boolean {
        val packageUri = Uri.parse("package:${activity.packageName}")
        val intent: Intent = when (permission) {
            USAGE_ACCESS -> Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            OVERLAY -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, packageUri)
            WINDOW_GUARD -> Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
            DO_NOT_DISTURB -> Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
            NOTIFICATIONS -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    activity.checkSelfPermission(
                        Manifest.permission.POST_NOTIFICATIONS,
                    ) != PackageManager.PERMISSION_GRANTED &&
                    !activity.shouldShowRequestPermissionRationale(
                        Manifest.permission.POST_NOTIFICATIONS,
                    )
                ) {
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        REQUEST_NOTIFICATIONS,
                    )
                    return true
                }
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            }
            EXACT_ALARMS -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, packageUri)
                } else {
                    return true
                }
            }
            BOOT -> Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri,
            )
            else -> return false
        }
        return try {
            activity.startActivity(intent)
            true
        } catch (_: RuntimeException) {
            // بعض واجهات المصنّعين لا تعرف الصفحة المخصصة؛
            // صفحة التطبيق العامة أقرب بديل صادق.
            try {
                activity.startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, packageUri),
                )
                true
            } catch (_: RuntimeException) {
                false
            }
        }
    }
}
