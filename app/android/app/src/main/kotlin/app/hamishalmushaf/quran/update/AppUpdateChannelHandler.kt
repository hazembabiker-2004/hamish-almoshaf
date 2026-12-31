package app.hamishalmushaf.quran.update

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

/**
 * تحديث التطبيق داخل التطبيق نفسه، من جهة النظام.
 *
 * Dart يفحص أحدث إصدار رسمي وينزّل ملفه بتقدم ويتحقق
 * من حجمه وبصمته المعلنة؛ وهنا قبل فتح مثبت النظام
 * نتحقق من الملف نفسه: اسم حزمته هو حزمة هذا التطبيق،
 * ورقم بنائه أعلى من المثبت فعلاً، وبصمة شهادة توقيعه
 * مطابقة لشهادة المثبت حالياً. أي اختلاف يرفض فلا يفتح
 * المثبت أصلاً. التثبيت نفسه بمثبت نظام Android وحده
 * وبإذن المستخدم وتأكيده، بلا تثبيت صامت أبداً، وبلا
 * فتح GitHub أو Google Play أو متصفح في أي خطوة.
 *
 * إذن REQUEST_INSTALL_PACKAGES في المانيفست، ومن
 * Android 8 يمنح المستخدم هذا التطبيق إذن التثبيت من
 * صفحة النظام الخاصة به؛ نفتحها بضغطه وحده.
 */
class AppUpdateChannelHandler(private val activity: Activity) :
    MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installedInfo" -> result.success(installedInfo())
            "canRequestInstalls" -> result.success(canRequestInstalls())
            "updatesDirectory" -> result.success(
                File(activity.filesDir, "updates").absolutePath,
            )
            "openInstallPermissionSettings" ->
                result.success(openInstallPermissionSettings())
            "installApk" -> result.success(
                installApk(call.argument<String>("path") ?: ""),
            )
            else -> result.notImplemented()
        }
    }

    private fun installedInfo(): Map<String, Any?> {
        val info = runCatching {
            packageInfo(activity.packageName)
        }.getOrNull()
        return mapOf(
            "versionName" to (info?.versionName ?: ""),
            "versionCode" to (info?.let { versionCodeOf(it) } ?: 0L),
            "packageName" to activity.packageName,
            "signingSha256" to info?.let {
                signingDigests(it).firstOrNull()
            },
        )
    }

    private fun canRequestInstalls(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            activity.packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    private fun openInstallPermissionSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}"),
                ),
            )
            true
        } catch (_: Throwable) {
            false
        }
    }

    /**
     * تحقق ثم فتح مثبت النظام. النتيجة خريطة بحصيلة
     * ورسالة عربية بسيطة عند الرفض أو الفشل.
     */
    private fun installApk(path: String): Map<String, Any?> {
        fun outcome(name: String, message: String = ""): Map<String, Any?> =
            mapOf("outcome" to name, "message" to message)

        val file = File(path)
        // الملف المقبول وحده ما نزّله التطبيق في مجلد
        // تحديثاته الخاص؛ لا ملف آخر يمر من هذه القناة.
        val updatesDir = File(activity.filesDir, "updates").canonicalFile
        val canonical = runCatching { file.canonicalFile }.getOrNull()
            ?: return outcome("rejected", "تعذر قراءة ملف التحديث.")
        if (!canonical.path.startsWith(updatesDir.path + File.separator) ||
            !canonical.isFile || canonical.length() <= 0L
        ) {
            return outcome("rejected", "ملف التحديث غير صالح، فلم نثبّت شيئاً.")
        }
        val archive = archiveInfo(canonical.path)
            ?: return outcome(
                "rejected",
                "ملف التحديث ليس حزمة تطبيق صالحة، فلم نثبّت شيئاً.",
            )
        if (archive.packageName != activity.packageName) {
            return outcome(
                "rejected",
                "ملف التحديث ليس لهذا التطبيق، فلم نثبّت شيئاً.",
            )
        }
        val installed = runCatching {
            packageInfo(activity.packageName)
        }.getOrNull() ?: return outcome(
            "failed",
            "تعذر قراءة النسخة المثبتة الآن. حاول مرة أخرى.",
        )
        if (versionCodeOf(archive) <= versionCodeOf(installed)) {
            return outcome(
                "rejected",
                "هذا الملف ليس أحدث من نسختك المثبتة، فلم نثبّت شيئاً.",
            )
        }
        val archiveDigests = signingDigests(archive)
        val installedDigests = signingDigests(installed)
        if (archiveDigests.isEmpty() || installedDigests.isEmpty() ||
            archiveDigests.intersect(installedDigests.toSet()).isEmpty()
        ) {
            return outcome(
                "rejected",
                "توقيع ملف التحديث لا يطابق توقيع نسختك، فلم نثبّت شيئاً.",
            )
        }
        if (!canRequestInstalls()) {
            return outcome(
                "installPermissionNeeded",
                "اسمح لهذا التطبيق بتثبيت التحديث من إعدادات النظام، " +
                    "ثم عد واضغط التثبيت.",
            )
        }
        return try {
            val uri = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.fileprovider",
                canonical,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, APK_MIME)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            outcome("installerOpened")
        } catch (_: Throwable) {
            outcome(
                "failed",
                "تعذر فتح مثبت النظام الآن. حاول مرة أخرى.",
            )
        }
    }

    private fun packageInfo(packageName: String): PackageInfo {
        val manager = activity.packageManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            manager.getPackageInfo(
                packageName,
                PackageManager.PackageInfoFlags.of(signingFlags().toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            manager.getPackageInfo(packageName, signingFlags())
        }
    }

    private fun archiveInfo(path: String): PackageInfo? {
        val manager = activity.packageManager
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                manager.getPackageArchiveInfo(
                    path,
                    PackageManager.PackageInfoFlags.of(signingFlags().toLong()),
                )
            } else {
                @Suppress("DEPRECATION")
                manager.getPackageArchiveInfo(path, signingFlags())
            }
        }.getOrNull()
    }

    private fun signingFlags(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            @Suppress("DEPRECATION")
            PackageManager.GET_SIGNATURES
        }
    }

    private fun versionCodeOf(info: PackageInfo): Long {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    /** بصمات SHA-256 لشهادات توقيع حزمة، سداسية صغيرة. */
    private fun signingDigests(info: PackageInfo): List<String> {
        val signatures: Array<Signature> =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.signingInfo?.apkContentsSigners ?: emptyArray()
            } else {
                @Suppress("DEPRECATION")
                info.signatures ?: emptyArray()
            }
        return signatures.map { signature ->
            MessageDigest.getInstance("SHA-256")
                .digest(signature.toByteArray())
                .joinToString("") { byte -> "%02x".format(byte) }
        }
    }

    companion object {
        /** اسم القناة حرفياً كما في Dart. */
        const val CHANNEL = "app.hamishalmushaf.quran/app_update"

        private const val APK_MIME =
            "application/vnd.android.package-archive"
    }
}
