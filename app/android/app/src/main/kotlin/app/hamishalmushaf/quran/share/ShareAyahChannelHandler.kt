package app.hamishalmushaf.quran.share

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * قناة «مشاركة الآية صورة» الأصلية
 * `app.hamishalmushaf.quran/share_ayah` (العقد في
 * lib/features/share_ayah/CONTRACT.md).
 *
 * saveImage: حفظ PNG في ذاكرة الهاتف العامة
 * `Pictures/هامش المصحف` لتبقى بعد حذف التطبيق وتظهر في
 * المعرض. Android 10 فأحدث: MediaStore Images بمسار نسبي
 * وIS_PENDING أثناء الكتابة، بلا إذن تخزين، وإن وجد ملف
 * بالاسم نفسه أضاف النظام لاحقة رقمية فلا تستبدل صورة سابقة.
 * Android 8 و9: المجلد العام نفسه بإذن WRITE_EXTERNAL_STORAGE
 * الموجود في المانيفست بـmaxSdkVersion=28 يطلب عند أول حفظ
 * فقط، واسم مميز بلاحقة رقمية، ثم مسح وسائط.
 *
 * shareImage: كتابة في `cacheDir/share_ayah/` الخاص بالتطبيق
 * فلا تترك المشاركة نسخة في المعرض، ومعرف content:// عبر
 * FileProvider بسلطة `${applicationId}.fileprovider` وملف
 * res/xml/file_paths.xml فيه cache-path واحد فقط، ثم
 * ACTION_SEND بنوع image/png ونص النسبة مرافقاً وعلم منح
 * القراءة، ونافذة اختيار النظام بعنوان Dart.
 *
 * أخطاء المنصة برموز ثابتة: permission_denied وsave_failed
 * وshare_failed وinvalid_arguments، ورسائل عربية صادقة.
 */
class ShareAyahChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private val permissionCallbacks =
        ConcurrentHashMap<Int, (Boolean) -> Unit>()
    private var nextPermissionCode = PERMISSION_CODE_BASE

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "saveImage" -> saveImage(call, result)
            "shareImage" -> shareImage(call, result)
            else -> result.notImplemented()
        }
    }

    /** يمرره MainActivity؛ يعيد true إن كان الرد لطلب إذننا. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        val callback = permissionCallbacks.remove(requestCode) ?: return false
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        callback(granted)
        return true
    }

    private fun saveImage(call: MethodCall, result: MethodChannel.Result) {
        val fileName = simpleFileName(call.argument<String>("fileName"))
        val pngBytes = call.argument<ByteArray>("pngBytes")
        val mimeType = call.argument<String>("mimeType")
        if (fileName == null || pngBytes == null || pngBytes.isEmpty() ||
            mimeType != MIME_PNG
        ) {
            result.error("invalid_arguments", MSG_INVALID, null)
            return
        }
        val begin = {
            executor.execute {
                try {
                    val saved = if (Build.VERSION.SDK_INT >= 29) {
                        saveViaMediaStore(fileName, pngBytes)
                    } else {
                        saveLegacy(fileName, pngBytes)
                    }
                    replySuccess(result, saved)
                } catch (error: SecurityException) {
                    replyError(result, "permission_denied", MSG_PERMISSION)
                } catch (error: Exception) {
                    replyError(result, "save_failed", MSG_SAVE_FAILED)
                }
            }
        }
        if (Build.VERSION.SDK_INT < 29 &&
            !hasPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        ) {
            // أول حفظ على Android 8 و9 فقط: يطلب الإذن هنا،
            // لا عند فتح التطبيق ولا عند فتح لوح المشاركة.
            requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
            ) { granted ->
                if (granted) {
                    begin()
                } else {
                    result.error("permission_denied", MSG_PERMISSION, null)
                }
            }
        } else {
            begin()
        }
    }

    private fun shareImage(call: MethodCall, result: MethodChannel.Result) {
        val fileName = simpleFileName(call.argument<String>("fileName"))
        val pngBytes = call.argument<ByteArray>("pngBytes")
        val mimeType = call.argument<String>("mimeType")
        val chooserTitle = call.argument<String>("chooserTitle").orEmpty()
        val text = call.argument<String>("text").orEmpty()
        if (fileName == null || pngBytes == null || pngBytes.isEmpty() ||
            mimeType != MIME_PNG
        ) {
            result.error("invalid_arguments", MSG_INVALID, null)
            return
        }
        executor.execute {
            val uri = try {
                val directory = File(activity.cacheDir, CACHE_FOLDER)
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IOException("mkdir failed")
                }
                val file = File(directory, fileName)
                FileOutputStream(file).use { it.write(pngBytes) }
                FileProvider.getUriForFile(
                    activity,
                    "${activity.packageName}.fileprovider",
                    file,
                )
            } catch (error: Exception) {
                replyError(result, "share_failed", MSG_SHARE_FAILED)
                return@execute
            }
            mainHandler.post {
                try {
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = MIME_PNG
                        putExtra(Intent.EXTRA_STREAM, uri)
                        putExtra(Intent.EXTRA_TEXT, text)
                        // منح القراءة للمعرف وحده، وClipData حتى
                        // يصل المنح إلى التطبيق المختار من النافذة.
                        clipData = ClipData.newUri(
                            activity.contentResolver,
                            fileName,
                            uri,
                        )
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    val chooser = Intent.createChooser(send, chooserTitle)
                    chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    activity.startActivity(chooser)
                    result.success(true)
                } catch (error: Exception) {
                    result.error("share_failed", MSG_SHARE_FAILED, null)
                }
            }
        }
    }

    // ---- Android 10 فأحدث: MediaStore Images ----

    private fun saveViaMediaStore(
        fileName: String,
        pngBytes: ByteArray,
    ): Map<String, Any> {
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, MIME_PNG)
            put(MediaStore.Images.Media.RELATIVE_PATH, RELATIVE_PATH)
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        // إن وجد ملف بالاسم نفسه في المجلد أضاف النظام لاحقة
        // رقمية لاسم الجديد، فلا تستبدل صورة سابقة للمستخدم.
        val uri = resolver.insert(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            values,
        ) ?: throw IOException("insert failed")
        try {
            val output = resolver.openOutputStream(uri, "w")
                ?: throw IOException("open output failed")
            output.use { it.write(pngBytes) }
            val publish = ContentValues().apply {
                put(MediaStore.Images.Media.IS_PENDING, 0)
            }
            resolver.update(uri, publish, null, null)
        } catch (error: Exception) {
            // فشل الكتابة يحذف الصف الناقص فلا تبقى صورة معلقة.
            try {
                resolver.delete(uri, null, null)
            } catch (ignored: Exception) {
                // الحذف نفسه فشل؛ الخطأ الأصلي هو الذي يعرض.
            }
            throw error
        }
        return mapOf(
            "uri" to uri.toString(),
            "displayPath" to RELATIVE_PATH,
            "sizeBytes" to pngBytes.size.toLong(),
        )
    }

    // ---- Android 8 و9: المجلد العام نفسه ----

    private fun saveLegacy(
        fileName: String,
        pngBytes: ByteArray,
    ): Map<String, Any> {
        val pictures = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_PICTURES,
        )
        val directory = File(pictures, FOLDER_NAME)
        if (!directory.exists() && !directory.mkdirs()) {
            throw IOException("mkdir failed")
        }
        // اسم مميز بلاحقة رقمية إن وجد الملف، فلا تستبدل صورة
        // سابقة للمستخدم أبداً.
        val target = uniqueLegacyFile(directory, fileName)
        val part = File(directory, ".${target.name}.part")
        try {
            FileOutputStream(part).use { it.write(pngBytes) }
            if (!part.renameTo(target)) {
                throw IOException("rename failed")
            }
        } catch (error: Exception) {
            part.delete()
            throw error
        }
        MediaScannerConnection.scanFile(
            activity,
            arrayOf(target.absolutePath),
            arrayOf(MIME_PNG),
            null,
        )
        return mapOf(
            "uri" to Uri.fromFile(target).toString(),
            "displayPath" to RELATIVE_PATH,
            "sizeBytes" to target.length(),
        )
    }

    private fun uniqueLegacyFile(directory: File, fileName: String): File {
        val first = File(directory, fileName)
        if (!first.exists()) return first
        val dot = fileName.lastIndexOf('.')
        val stem = if (dot > 0) fileName.substring(0, dot) else fileName
        val extension = if (dot > 0) fileName.substring(dot) else ""
        var suffix = 1
        while (true) {
            val candidate = File(directory, "$stem ($suffix)$extension")
            if (!candidate.exists()) return candidate
            suffix++
        }
    }

    /** اسم ملف بسيط بلا مسار؛ أي فصل مسار يرفض ولا يفسر. */
    private fun simpleFileName(raw: String?): String? {
        val name = raw?.trim().orEmpty()
        if (name.isEmpty() || name.contains('/') || name.contains('\\') ||
            name == "." || name == ".."
        ) {
            return null
        }
        return name
    }

    private fun hasPermission(permission: String): Boolean {
        return activity.checkSelfPermission(permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun requestPermissions(
        permissions: Array<String>,
        callback: (Boolean) -> Unit,
    ) {
        if (permissions.all { hasPermission(it) }) {
            callback(true)
            return
        }
        val code = nextPermissionCode++
        permissionCallbacks[code] = callback
        activity.requestPermissions(permissions, code)
    }

    private fun replySuccess(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun replyError(
        result: MethodChannel.Result,
        code: String,
        message: String,
    ) {
        mainHandler.post { result.error(code, message, null) }
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/share_ayah"

        private const val FOLDER_NAME = "هامش المصحف"
        private const val RELATIVE_PATH = "Pictures/$FOLDER_NAME"
        private const val CACHE_FOLDER = "share_ayah"
        private const val MIME_PNG = "image/png"

        // رمز طلب بعيد عن معالج التنزيلات (7300) والنسخ (7400).
        private const val PERMISSION_CODE_BASE = 7420

        private const val MSG_INVALID =
            "الصورة غير جاهزة بعد، حاول مرة أخرى."
        private const val MSG_PERMISSION =
            "لم يمنح الإذن اللازم لحفظ الصورة في ذاكرة الهاتف."
        private const val MSG_SAVE_FAILED =
            "تعذّر حفظ الصورة في ذاكرة الهاتف، حاول مرة أخرى."
        private const val MSG_SHARE_FAILED =
            "تعذّرت مشاركة الصورة، حاول مرة أخرى."
    }
}
