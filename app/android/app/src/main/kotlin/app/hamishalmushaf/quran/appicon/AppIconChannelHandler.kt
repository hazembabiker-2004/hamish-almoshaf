package app.hamishalmushaf.quran.appicon

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * تبديل أيقونة الهاتف مع لون التطبيق عبر activity-alias.
 *
 * العقد من Dart: قناة [CHANNEL] وطريقة `setIcon` بوسيطة
 * `choice` واحدة (`paper` أو `mist` أو `mosque` أو `ink`)،
 * والرد true عند التبديل وfalse عند أي تعذر بلا خطأ للمستخدم.
 * يفعّل مكوّن اللون المختار أولاً ثم يعطّل البقية، كلها
 * بـ[DONT_KILL_APP][PackageManager.DONT_KILL_APP] حتى لا يقتل
 * التطبيق الجاري ولا تبقى أيقونتان في المشغّل. ظهور الأيقونة
 * الجديدة فوراً بيد مشغّل الهاتف، فقد يتأخر حتى يعيد قراءتها.
 */
internal class AppIconChannelHandler(
    context: Context,
) : MethodChannel.MethodCallHandler {

    private val appContext = context.applicationContext

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != METHOD_SET_ICON) {
            result.notImplemented()
            return
        }
        result.success(setIcon(call.argument<String>("choice")))
    }

    private fun setIcon(choice: String?): Boolean {
        val targetName = COMPONENTS[choice] ?: return false
        val packageManager = appContext.packageManager
        val components = COMPONENTS.values.map { name ->
            ComponentName(appContext.packageName, name)
        }
        val target = ComponentName(appContext.packageName, targetName)
        return try {
            // التفعيل أولاً: لا لحظة بلا أيقونة في المشغّل.
            packageManager.setComponentEnabledSetting(
                target,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            components.filter { it != target }.forEach { component ->
                packageManager.setComponentEnabledSetting(
                    component,
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            isEnabled(packageManager, target) &&
                components.filter { it != target }
                    .none { isEnabled(packageManager, it) }
        } catch (_: RuntimeException) {
            false
        }
    }

    private fun isEnabled(
        packageManager: PackageManager,
        component: ComponentName,
    ): Boolean = when (packageManager.getComponentEnabledSetting(component)) {
        PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
        PackageManager.COMPONENT_ENABLED_STATE_DEFAULT,
        -> true
        else -> false
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/app_icon"
        private const val METHOD_SET_ICON = "setIcon"

        /** معرف اللون إلى مكوّنه؛ الورق هو النشاط الأصلي نفسه. */
        private val COMPONENTS = linkedMapOf(
            "paper" to "app.hamishalmushaf.quran.MainActivity",
            "mist" to "app.hamishalmushaf.quran.MainActivityMist",
            "mosque" to "app.hamishalmushaf.quran.MainActivityMosque",
            "ink" to "app.hamishalmushaf.quran.MainActivityInk",
        )
    }
}
