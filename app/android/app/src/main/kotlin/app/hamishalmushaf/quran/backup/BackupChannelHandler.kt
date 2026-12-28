package app.hamishalmushaf.quran.backup

import android.Manifest
import android.app.Activity
import android.content.ContentUris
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
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileNotFoundException
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * قناة النسخ الاحتياطي الأصلية `app.hamishalmushaf.quran/backup`
 * (العقد في lib/core/backup/README.md): ملف JSON واحد في ذاكرة
 * الهاتف العامة `Download/هامش المصحف` يبقى بعد حذف التطبيق
 * ويظهر في تطبيق الملفات. بلا حساب وبلا شبكة وبلا أي خادم.
 *
 * Android 10 فأحدث: MediaStore Downloads بمسار نسبي وIS_PENDING
 * أثناء الكتابة، بلا إذن تخزين. Android 8 و9 (minSdk 26):
 * المجلد العام نفسه بإذن WRITE_EXTERNAL_STORAGE الموجود في
 * المانيفست بـmaxSdkVersion=28، يطلب عند أول كتابة فقط مثل
 * معالج التنزيلات، ومسح وسائط بعد الكتابة. السرد لا يطلب إذناً
 * أبداً: يعيد ما يراه النظام فقط بصدق، وpickBackup بمنتقي
 * ملفات النظام هو طريق الوصول المضمون لنسخة من تثبيت سابق أو
 * هاتف آخر، بمنح قراءة مؤقت بلا إذن دائم.
 *
 * أخطاء المنصة برموز ثابتة ورسائل عربية تعرض كما هي:
 * permission_denied وnot_found وfile_too_large وio_error.
 * سقف القراءة 8MiB كما في صيغة Dart.
 */
class BackupChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private val permissionCallbacks =
        ConcurrentHashMap<Int, (Boolean) -> Unit>()
    private var nextPermissionCode = PERMISSION_CODE_BASE

    /** نتيجة pickBackup المعلقة حتى يعود منتقي ملفات النظام. */
    @Volatile
    private var pendingPickResult: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "writeBackup" -> writeBackup(call, result)
            "listBackups" -> listBackups(result)
            "readBackup" -> readBackup(call, result)
            "pickBackup" -> pickBackup(result)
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

    /** يمرره MainActivity؛ يعيد true إن كان الرد لمنتقي النسخ. */
    fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ): Boolean {
        if (requestCode != PICK_REQUEST_CODE) return false
        val result = pendingPickResult
        pendingPickResult = null
        if (result == null) return true
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            // إلغاء المستخدم ليس خطأ: null كما في العقد.
            result.success(null)
            return true
        }
        executor.execute {
            try {
                val displayName = queryDisplayName(uri)
                    ?: uri.lastPathSegment
                    ?: "hamish-backup.json"
                val bytes = readCapped(uri)
                replySuccess(
                    result,
                    mapOf("displayName" to displayName, "bytes" to bytes),
                )
            } catch (error: BackupError) {
                replyError(result, error.code, error.message)
            } catch (error: Exception) {
                replyError(result, "io_error", MSG_READ_FAILED)
            }
        }
        return true
    }

    private fun writeBackup(call: MethodCall, result: MethodChannel.Result) {
        val fileName = simpleFileName(call.argument<String>("fileName"))
        val bytes = call.argument<ByteArray>("bytes")
        if (fileName == null || bytes == null) {
            result.error("io_error", MSG_WRITE_INVALID, null)
            return
        }
        if (bytes.size > MAX_BACKUP_BYTES) {
            result.error("file_too_large", MSG_TOO_LARGE, null)
            return
        }
        val begin = {
            executor.execute {
                try {
                    val stored = if (Build.VERSION.SDK_INT >= 29) {
                        writeViaMediaStore(fileName, bytes)
                    } else {
                        writeLegacy(fileName, bytes)
                    }
                    replySuccess(result, stored)
                } catch (error: BackupError) {
                    replyError(result, error.code, error.message)
                } catch (error: SecurityException) {
                    replyError(result, "permission_denied", MSG_PERMISSION)
                } catch (error: Exception) {
                    replyError(result, "io_error", MSG_WRITE_FAILED)
                }
            }
        }
        if (Build.VERSION.SDK_INT < 29 &&
            !hasPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        ) {
            // أول كتابة على Android 8 و9 فقط: يطلب الإذن هنا،
            // لا عند فتح التطبيق ولا عند فتح شاشة النسخ.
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

    private fun listBackups(result: MethodChannel.Result) {
        executor.execute {
            try {
                val files = if (Build.VERSION.SDK_INT >= 29) {
                    listViaMediaStore()
                } else {
                    listLegacy()
                }
                replySuccess(result, files)
            } catch (error: SecurityException) {
                // حجب النظام بلا إذن قراءة: يعاد ما يرى فقط،
                // وهو هنا لا شيء، بصدق وبلا طلب إذن من السرد.
                replySuccess(result, emptyList<Map<String, Any>>())
            } catch (error: Exception) {
                replyError(result, "io_error", MSG_LIST_FAILED)
            }
        }
    }

    private fun readBackup(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")?.trim().orEmpty()
        if (id.isEmpty()) {
            result.error("not_found", MSG_NOT_FOUND, null)
            return
        }
        executor.execute {
            try {
                val bytes = if (id.startsWith("content://")) {
                    readCapped(Uri.parse(id))
                } else {
                    readLegacyFile(id)
                }
                replySuccess(result, bytes)
            } catch (error: BackupError) {
                replyError(result, error.code, error.message)
            } catch (error: FileNotFoundException) {
                replyError(result, "not_found", MSG_NOT_FOUND)
            } catch (error: SecurityException) {
                replyError(result, "permission_denied", MSG_PERMISSION)
            } catch (error: Exception) {
                replyError(result, "io_error", MSG_READ_FAILED)
            }
        }
    }

    private fun pickBackup(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("io_error", MSG_PICK_BUSY, null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            // النوع application/json، ومعه */* احتياطاً حتى يظهر
            // الملف ولو سماه مدير ملفات بنوع آخر؛ التحقق الصارم
            // من الصيغة والبصمة في Dart يرفض أي ملف غير نسخة.
            type = MIME_JSON
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(MIME_JSON, "*/*"))
        }
        pendingPickResult = result
        try {
            activity.startActivityForResult(intent, PICK_REQUEST_CODE)
        } catch (error: Exception) {
            pendingPickResult = null
            result.error("io_error", MSG_PICK_FAILED, null)
        }
    }

    // ---- Android 10 فأحدث: MediaStore Downloads ----

    private fun writeViaMediaStore(
        fileName: String,
        bytes: ByteArray,
    ): Map<String, Any> {
        val resolver = activity.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, MIME_JSON)
            put(MediaStore.Downloads.RELATIVE_PATH, RELATIVE_PATH)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw BackupError("io_error", MSG_WRITE_FAILED)
        try {
            val output = resolver.openOutputStream(uri, "w")
                ?: throw IOException("open output failed")
            output.use { it.write(bytes) }
            val publish = ContentValues().apply {
                put(MediaStore.Downloads.IS_PENDING, 0)
            }
            resolver.update(uri, publish, null, null)
        } catch (error: Exception) {
            // فشل الكتابة يحذف الصف الناقص فلا يبقى ملف معلق.
            try {
                resolver.delete(uri, null, null)
            } catch (ignored: Exception) {
                // الحذف نفسه فشل؛ الخطأ الأصلي هو الذي يعرض.
            }
            throw error
        }
        return describeMediaStoreRow(uri, fileName, bytes.size.toLong())
    }

    private fun listViaMediaStore(): List<Map<String, Any>> {
        val projection = arrayOf(
            MediaStore.Downloads._ID,
            MediaStore.Downloads.DISPLAY_NAME,
            MediaStore.Downloads.SIZE,
            MediaStore.Downloads.DATE_MODIFIED,
            MediaStore.Downloads.RELATIVE_PATH,
        )
        val files = mutableListOf<Map<String, Any>>()
        activity.contentResolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI,
            projection,
            "${MediaStore.Downloads.RELATIVE_PATH} LIKE ? AND " +
                "${MediaStore.Downloads.DISPLAY_NAME} LIKE ?",
            arrayOf("$RELATIVE_PATH%", "$FILE_PREFIX%$FILE_SUFFIX"),
            "${MediaStore.Downloads.DATE_MODIFIED} DESC",
        )?.use { cursor ->
            val idIndex = cursor.getColumnIndexOrThrow(MediaStore.Downloads._ID)
            val nameIndex =
                cursor.getColumnIndexOrThrow(MediaStore.Downloads.DISPLAY_NAME)
            val sizeIndex = cursor.getColumnIndexOrThrow(MediaStore.Downloads.SIZE)
            val modifiedIndex =
                cursor.getColumnIndexOrThrow(MediaStore.Downloads.DATE_MODIFIED)
            val pathIndex =
                cursor.getColumnIndexOrThrow(MediaStore.Downloads.RELATIVE_PATH)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameIndex) ?: continue
                val path = cursor.getString(pathIndex)?.trimEnd('/') ?: continue
                if (path != RELATIVE_PATH ||
                    !name.startsWith(FILE_PREFIX) ||
                    !name.endsWith(FILE_SUFFIX)
                ) {
                    continue
                }
                val uri = ContentUris.withAppendedId(
                    MediaStore.Downloads.EXTERNAL_CONTENT_URI,
                    cursor.getLong(idIndex),
                )
                files += mapOf(
                    "id" to uri.toString(),
                    "displayName" to name,
                    "sizeBytes" to cursor.getLong(sizeIndex),
                    // DATE_MODIFIED بالثواني؛ العقد بالملي ثانية.
                    "modifiedAtMs" to cursor.getLong(modifiedIndex) * 1000L,
                )
            }
        }
        return files
    }

    private fun describeMediaStoreRow(
        uri: Uri,
        fallbackName: String,
        fallbackSize: Long,
    ): Map<String, Any> {
        var name = fallbackName
        var size = fallbackSize
        var modifiedMs = System.currentTimeMillis()
        try {
            activity.contentResolver.query(
                uri,
                arrayOf(
                    MediaStore.Downloads.DISPLAY_NAME,
                    MediaStore.Downloads.SIZE,
                    MediaStore.Downloads.DATE_MODIFIED,
                ),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    cursor.getString(0)?.let { name = it }
                    if (!cursor.isNull(1)) size = cursor.getLong(1)
                    if (!cursor.isNull(2)) modifiedMs = cursor.getLong(2) * 1000L
                }
            }
        } catch (ignored: Exception) {
            // الوصف الاحتياطي من الاسم والحجم المكتوبين فعلاً.
        }
        return mapOf(
            "id" to uri.toString(),
            "displayName" to name,
            "sizeBytes" to size,
            "modifiedAtMs" to modifiedMs,
        )
    }

    // ---- Android 8 و9: المجلد العام نفسه ----

    private fun legacyDirectory(): File {
        val downloads = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_DOWNLOADS,
        )
        return File(downloads, FOLDER_NAME)
    }

    private fun writeLegacy(fileName: String, bytes: ByteArray): Map<String, Any> {
        val directory = legacyDirectory()
        if (!directory.exists() && !directory.mkdirs()) {
            throw BackupError("io_error", MSG_WRITE_FAILED)
        }
        // اسم مميز بلاحقة رقمية إن وجد الملف، فلا تستبدل نسخة
        // سابقة للمستخدم أبداً (تصديران في الثانية نفسها مثلاً).
        val target = uniqueLegacyFile(directory, fileName)
        val part = File(directory, ".${target.name}.part")
        try {
            FileOutputStream(part).use { it.write(bytes) }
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
            arrayOf(MIME_JSON),
            null,
        )
        return mapOf(
            "id" to target.absolutePath,
            "displayName" to target.name,
            "sizeBytes" to target.length(),
            "modifiedAtMs" to target.lastModified(),
        )
    }

    private fun listLegacy(): List<Map<String, Any>> {
        val directory = legacyDirectory()
        // بلا إذن قراءة يعيد listFiles فراغاً أو null: يعاد ما
        // يرى فقط بصدق، ولا يطلب إذن من السرد.
        val children = try {
            directory.listFiles()
        } catch (error: SecurityException) {
            null
        } ?: return emptyList()
        return children
            .filter { file ->
                file.isFile &&
                    file.name.startsWith(FILE_PREFIX) &&
                    file.name.endsWith(FILE_SUFFIX)
            }
            .sortedByDescending { it.lastModified() }
            .map { file ->
                mapOf(
                    "id" to file.absolutePath,
                    "displayName" to file.name,
                    "sizeBytes" to file.length(),
                    "modifiedAtMs" to file.lastModified(),
                )
            }
    }

    private fun readLegacyFile(path: String): ByteArray {
        val file = File(path)
        if (!file.isFile) {
            throw BackupError("not_found", MSG_NOT_FOUND)
        }
        if (Build.VERSION.SDK_INT < 29 &&
            !hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE) &&
            !hasPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        ) {
            throw BackupError("permission_denied", MSG_PERMISSION)
        }
        if (file.length() > MAX_BACKUP_BYTES) {
            throw BackupError("file_too_large", MSG_TOO_LARGE)
        }
        return file.inputStream().use { readCapped(it) }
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

    // ---- قراءة بسقف ومساعدات ----

    private fun readCapped(uri: Uri): ByteArray {
        val input = activity.contentResolver.openInputStream(uri)
            ?: throw BackupError("not_found", MSG_NOT_FOUND)
        return input.use { readCapped(it) }
    }

    private fun readCapped(input: InputStream): ByteArray {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(BUFFER_BYTES)
        var total = 0L
        while (true) {
            val read = input.read(buffer)
            if (read < 0) break
            total += read
            if (total > MAX_BACKUP_BYTES) {
                throw BackupError("file_too_large", MSG_TOO_LARGE)
            }
            output.write(buffer, 0, read)
        }
        return output.toByteArray()
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            activity.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst() && !cursor.isNull(0)) {
                    cursor.getString(0)
                } else {
                    null
                }
            }
        } catch (ignored: Exception) {
            null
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

    private class BackupError(
        val code: String,
        override val message: String,
    ) : Exception(message)

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/backup"

        private const val FOLDER_NAME = "هامش المصحف"
        private const val RELATIVE_PATH = "Download/$FOLDER_NAME"
        private const val MIME_JSON = "application/json"
        private const val FILE_PREFIX = "hamish-backup-"
        private const val FILE_SUFFIX = ".json"
        private const val MAX_BACKUP_BYTES = 8L * 1024L * 1024L
        private const val BUFFER_BYTES = 64 * 1024

        // رموز طلب بعيدة عن معالج التنزيلات (7300 و7310).
        private const val PERMISSION_CODE_BASE = 7400
        private const val PICK_REQUEST_CODE = 7410

        private const val MSG_PERMISSION =
            "لم يمنح الإذن اللازم للوصول إلى ذاكرة الهاتف العامة."
        private const val MSG_NOT_FOUND = "ملف النسخة غير موجود."
        private const val MSG_TOO_LARGE =
            "ملف النسخة أكبر من الحد المسموح، فلم يقرأ."
        private const val MSG_WRITE_INVALID =
            "اسم ملف النسخة أو محتواها غير سليم، فلم يحفظ شيء."
        private const val MSG_WRITE_FAILED =
            "تعذّر حفظ النسخة في ذاكرة الهاتف العامة."
        private const val MSG_LIST_FAILED =
            "تعذّرت قراءة قائمة النسخ المحفوظة."
        private const val MSG_READ_FAILED =
            "تعذّرت قراءة ملف النسخة المختار."
        private const val MSG_PICK_BUSY = "منتقي الملفات مفتوح أصلاً."
        private const val MSG_PICK_FAILED = "تعذّر فتح منتقي ملفات النظام."
    }
}
