package app.hamishalmushaf.quran.update

import android.app.Activity
import android.os.Build
import com.google.android.play.core.appupdate.AppUpdateInfo
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.ActivityResult
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * تحديث التطبيق عبر Google Play وحده، من جهة النظام.
 *
 * بقرار حازم ألغي المحدّث الداخلي المباشر وإذن التثبيت
 * حالياً لكي لا تحصل مشاكل: لا تنزيل APK ذاتياً، ولا
 * مثبت نظام Android، ولا إذن تثبيت حزم، ولا
 * فحص GitHub للتنزيل، ولا تحديث ذاتي خارج Google Play
 * أبداً. كل إصدار كبيراً أو صغيراً ينشر في GitHub
 * أيضاً، لكن تحديث التطبيق نفسه بـGoogle Play In-App
 * Updates الرسمي وحده داخل التطبيق: مرن للبسيط ينزّل
 * في الخلفية بمواصلة الاستعمال ثم يكمل بإعادة تشغيل
 * بضغط المستخدم، وفوري للكبير بواجهة Play الكاملة.
 *
 * إن لم يرفع التطبيق إلى Google Play بعد أو لم تثبّت
 * هذه النسخة منه، أعاد الفحص حالة غير محسومة بصدق
 * وعرضتها الواجهة كما هي، بلا بديل ذاتي. إشعار
 * Firebase بميزة قادمة يبقى إعلاناً وحده
 * (AppUpdateSync) يفتح قسم التحديث فيفحص Play هنا.
 */
class AppUpdateChannelHandler(private val activity: Activity) :
    MethodChannel.MethodCallHandler {

    private val updateManager: AppUpdateManager =
        AppUpdateManagerFactory.create(activity)

    /**
     * متابعة تنزيل Play المرن: عند اكتماله إشعار جاهزية
     * يفتح قسم التحديث ليكمله المستخدم بإعادة التشغيل،
     * ولو كان اللوح مغلقاً. لا إكمال صامتاً أبداً.
     */
    private val installListener = InstallStateUpdatedListener { state ->
        if (state.installStatus() == InstallStatus.DOWNLOADED) {
            AppUpdateSync.notifyPlayUpdateDownloaded(activity)
        }
    }

    init {
        runCatching { updateManager.registerListener(installListener) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installedInfo" -> result.success(installedInfo())
            // إلغاء فحص ذاتي مجدول من بناء سابق وملفاته؛
            // يستدعيه Dart عند فتح التطبيق.
            "cancelLegacySelfUpdate" -> {
                AppUpdateSync.cancelLegacySelfUpdate(activity)
                result.success(true)
            }
            // اسم الجدولة القديم من بناء سابق: معناه اليوم
            // إلغاء الذاتي وحده، فلا يجدول شيئاً أبداً.
            "scheduleBackgroundCheck" -> {
                AppUpdateSync.cancelLegacySelfUpdate(activity)
                result.success(true)
            }
            "checkPlayUpdate" -> checkPlayUpdate(result)
            "startPlayUpdate" -> startPlayUpdate(
                call.argument<String>("flow") ?: "flexible",
                result,
            )
            "completePlayUpdate" -> completePlayUpdate(result)
            "featureAnnouncement" -> result.success(
                AppUpdateSync.featureAnnouncement(activity),
            )
            else -> result.notImplemented()
        }
    }

    private fun installedInfo(): Map<String, Any?> {
        val info = runCatching {
            activity.packageManager.getPackageInfo(activity.packageName, 0)
        }.getOrNull()
        return mapOf(
            "versionName" to (info?.versionName ?: ""),
            "versionCode" to (info?.let { versionCodeOf(it) } ?: 0L),
            "packageName" to activity.packageName,
            "installerPackage" to installerPackage(),
        )
    }

    /** حزمة المثبّت الذي جاءت منه هذه النسخة، إن عرفت. */
    private fun installerPackage(): String {
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                activity.packageManager
                    .getInstallSourceInfo(activity.packageName)
                    .installingPackageName
            } else {
                @Suppress("DEPRECATION")
                activity.packageManager
                    .getInstallerPackageName(activity.packageName)
            }
        }.getOrNull().orEmpty()
    }

    private fun versionCodeOf(
        info: android.content.pm.PackageInfo,
    ): Long {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    /**
     * فحص Google Play وحده عن إصدار أحدث لهذه النسخة
     * وحالة تحديث جارٍ. تعذر Play (لم يرفع التطبيق
     * إليه بعد، أو النسخة ليست منه، أو خدمته غائبة)
     * حالة غير محسومة بصدق، لا ادعاء أن النسخة أحدث.
     */
    private fun checkPlayUpdate(result: MethodChannel.Result) {
        var replied = false
        fun reply(value: Map<String, Any?>) {
            if (!replied) {
                replied = true
                result.success(value)
            }
        }
        runCatching {
            updateManager.appUpdateInfo
                .addOnSuccessListener { info -> reply(stateMap(info)) }
                .addOnFailureListener { reply(unknownStateMap()) }
        }.onFailure { reply(unknownStateMap()) }
    }

    private fun unknownStateMap(): Map<String, Any?> = mapOf(
        "availability" to "unknown",
        "availableVersionCode" to 0,
        "updatePriority" to 0,
        "stalenessDays" to -1,
        "flexibleAllowed" to false,
        "immediateAllowed" to false,
        "installStatus" to "unknown",
        "bytesDownloaded" to 0L,
        "totalBytesToDownload" to 0L,
    )

    private fun stateMap(info: AppUpdateInfo): Map<String, Any?> = mapOf(
        "availability" to when (info.updateAvailability()) {
            UpdateAvailability.UPDATE_AVAILABLE -> "available"
            UpdateAvailability.UPDATE_NOT_AVAILABLE -> "notAvailable"
            UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS ->
                "inProgress"
            else -> "unknown"
        },
        "availableVersionCode" to info.availableVersionCode(),
        "updatePriority" to info.updatePriority(),
        "stalenessDays" to (info.clientVersionStalenessDays() ?: -1),
        "flexibleAllowed" to info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE),
        "immediateAllowed" to
            info.isUpdateTypeAllowed(AppUpdateType.IMMEDIATE),
        "installStatus" to when (info.installStatus()) {
            InstallStatus.PENDING -> "pending"
            InstallStatus.DOWNLOADING -> "downloading"
            InstallStatus.DOWNLOADED -> "downloaded"
            InstallStatus.INSTALLING -> "installing"
            InstallStatus.INSTALLED -> "installed"
            InstallStatus.FAILED -> "failed"
            InstallStatus.CANCELED -> "canceled"
            InstallStatus.REQUIRES_UI_INTENT -> "requiresUiIntent"
            else -> "unknown"
        },
        "bytesDownloaded" to info.bytesDownloaded(),
        "totalBytesToDownload" to info.totalBytesToDownload(),
    )

    /**
     * بدء تدفق Play الرسمي داخل التطبيق. معلومة تحديث
     * Play تستعمل مرة واحدة، فيعاد فحصها لحظة البدء،
     * ولا يبدأ تدفق لا يسمح به Play لهذا التحديث؛ إن
     * منع المختار وأتاح الآخر بدأ الآخر وأعلن فعلياً.
     */
    private fun startPlayUpdate(
        requestedFlow: String,
        result: MethodChannel.Result,
    ) {
        var replied = false
        fun reply(outcome: String, flow: String, message: String = "") {
            if (!replied) {
                replied = true
                result.success(
                    mapOf(
                        "outcome" to outcome,
                        "flow" to flow,
                        "message" to message,
                    ),
                )
            }
        }
        val requestedType = if (requestedFlow == "immediate") {
            AppUpdateType.IMMEDIATE
        } else {
            AppUpdateType.FLEXIBLE
        }
        runCatching {
            updateManager.appUpdateInfo
                .addOnSuccessListener { info ->
                    if (info.installStatus() == InstallStatus.DOWNLOADED) {
                        // منزل جاهز عند Play: قسم التحديث
                        // يعرض إكماله بإعادة التشغيل.
                        reply("started", "flexible")
                        return@addOnSuccessListener
                    }
                    val availability = info.updateAvailability()
                    if (availability != UpdateAvailability.UPDATE_AVAILABLE &&
                        availability !=
                        UpdateAvailability.DEVELOPER_TRIGGERED_UPDATE_IN_PROGRESS
                    ) {
                        reply(
                            "notAvailable",
                            requestedFlow,
                            "لا إصدار أحدث في Google Play لهذه " +
                                "النسخة الآن، ولا تحديث ذاتي خارج Play.",
                        )
                        return@addOnSuccessListener
                    }
                    val otherType = if (requestedType ==
                        AppUpdateType.IMMEDIATE
                    ) {
                        AppUpdateType.FLEXIBLE
                    } else {
                        AppUpdateType.IMMEDIATE
                    }
                    val type = when {
                        info.isUpdateTypeAllowed(requestedType) ->
                            requestedType
                        info.isUpdateTypeAllowed(otherType) -> otherType
                        else -> {
                            reply(
                                "notAllowed",
                                requestedFlow,
                                "Google Play لا يتيح تدفق تحديث " +
                                    "لهذه النسخة الآن، ولا تحديث " +
                                    "ذاتي خارج Play.",
                            )
                            return@addOnSuccessListener
                        }
                    }
                    val flowName = if (type == AppUpdateType.IMMEDIATE) {
                        "immediate"
                    } else {
                        "flexible"
                    }
                    runCatching {
                        updateManager.startUpdateFlow(
                            info,
                            activity,
                            AppUpdateOptions.newBuilder(type).build(),
                        ).addOnSuccessListener { resultCode ->
                            when (resultCode) {
                                Activity.RESULT_OK ->
                                    reply("started", flowName)
                                Activity.RESULT_CANCELED ->
                                    reply("cancelled", flowName)
                                ActivityResult.RESULT_IN_APP_UPDATE_FAILED ->
                                    reply(
                                        "failed",
                                        flowName,
                                        "تعذر تحديث Google Play " +
                                            "الآن. حاول مرة أخرى.",
                                    )
                                else -> reply(
                                    "failed",
                                    flowName,
                                    "تعذر تحديث Google Play " +
                                        "الآن. حاول مرة أخرى.",
                                )
                            }
                        }.addOnFailureListener {
                            reply(
                                "failed",
                                flowName,
                                "تعذر بدء تحديث Google Play " +
                                    "الآن. حاول مرة أخرى.",
                            )
                        }
                    }.onFailure {
                        reply(
                            "failed",
                            flowName,
                            "تعذر بدء تحديث Google Play الآن. " +
                                "حاول مرة أخرى.",
                        )
                    }
                }
                .addOnFailureListener {
                    reply(
                        "failed",
                        requestedFlow,
                        "تعذر فحص Google Play الآن؛ قد لا يكون " +
                            "التطبيق رفع إليه بعد، ولا تحديث " +
                            "ذاتي خارج Play حالياً.",
                    )
                }
        }.onFailure {
            reply(
                "failed",
                requestedFlow,
                "تعذر بدء تحديث Google Play الآن. حاول مرة أخرى.",
            )
        }
    }

    /**
     * إكمال تحديث Play المرن المنزّل: Play يثبّت ويعيد
     * تشغيل التطبيق. بضغط المستخدم وحده من قسم التحديث.
     */
    private fun completePlayUpdate(result: MethodChannel.Result) {
        var replied = false
        fun reply(value: Boolean) {
            if (!replied) {
                replied = true
                result.success(value)
            }
        }
        runCatching {
            updateManager.completeUpdate()
                .addOnSuccessListener { reply(true) }
                .addOnFailureListener { reply(false) }
        }.onFailure { reply(false) }
    }

    companion object {
        /** اسم القناة حرفياً كما في Dart. */
        const val CHANNEL = "app.hamishalmushaf.quran/app_update"
    }
}
