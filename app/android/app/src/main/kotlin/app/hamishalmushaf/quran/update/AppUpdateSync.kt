package app.hamishalmushaf.quran.update

import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.Context
import app.hamishalmushaf.quran.notifications.NotificationChannels
import app.hamishalmushaf.quran.notifications.NotificationPoster
import java.io.File

/**
 * إعلان ميزة قادمة وإلغاء المحدّث الذاتي القديم.
 *
 * بقرار حازم ألغي المحدّث الداخلي المباشر وإذن التثبيت
 * حالياً لكي لا تحصل مشاكل: لا فحص GitHub للتنزيل، ولا
 * تنزيل APK ذاتياً في الخلفية أو المقدمة، ولا مثبت
 * نظام، ولا تحديث ذاتي خارج Google Play أبداً. التحديث
 * التلقائي داخل التطبيق بـGoogle Play In-App Updates
 * الرسمي وحده (AppUpdateChannelHandler: مرن للبسيط
 * وفوري للكبير)، وكل إصدار كبيراً أو صغيراً ينشر في
 * GitHub أيضاً كما هو.
 *
 * ما يبقى هنا شيئان فقط:
 * - إشعار Firebase بميزة قادمة على موضوع hamish_updates
 *   برسالة بيانات `{type:app_update, version, kind,
 *   featureAr, playUploaded}`: يحفظ الإعلان ويعرض إشعاراً
 *   بالميزة وحدها بلا تكرار، ضغطه يفتح قسم التحديث
 *   داخل التطبيق فيفحص Google Play مباشرة. إن لم يرفع
 *   الإصدار إلى Play بعد قال الإشعار ذلك بصدق، ولا
 *   ينزّل شيئاً بنفسه أبداً.
 * - إلغاء أي فحص خلفي ذاتي مجدول من بناء سابق وحذف
 *   ملفات تحديثه القديمة، حتى لا يبقى يعمل بعد هذا
 *   البناء. يستدعى عند فتح التطبيق وبعد الإقلاع
 *   (BootReceiver) ومن خدمة العمل القديمة نفسها إن
 *   أطلقها النظام مرة أخيرة.
 */
object AppUpdateSync {

    private const val PREFS = "hamish_update_sync"
    private const val KEY_PUSH_FEATURE = "push_feature"
    private const val KEY_PUSH_VERSION = "push_version"
    private const val KEY_PUSH_KIND = "push_kind"
    private const val KEY_PUSH_PLAY_UPLOADED = "push_play_uploaded"
    private const val KEY_NOTIFIED_ANNOUNCEMENT = "notified_announcement"

    /** معرفا عمل الفحص الذاتي القديم؛ يلغيان ولا يجدولان. */
    private const val LEGACY_JOB_PERIODIC = 7103
    private const val LEGACY_JOB_ONCE = 7104

    /** معرف إشعار التحديث الواحد؛ مراحله تستبدل بعضها. */
    private const val NOTIFICATION_ID = 730_000

    /**
     * توافق مع مستدعي الجدولة القدامى (فتح التطبيق
     * والإقلاع): لم يعد يجدول فحصاً ذاتياً، بل يلغي أي
     * فحص مجدول من بناء سابق وينظف ملفاته.
     */
    fun schedule(context: Context) {
        cancelLegacySelfUpdate(context)
    }

    /** إلغاء الفحص الخلفي الذاتي القديم وحذف ملفاته. */
    fun cancelLegacySelfUpdate(context: Context) {
        runCatching {
            val scheduler = context.getSystemService(
                Context.JOB_SCHEDULER_SERVICE,
            ) as? JobScheduler
            scheduler?.cancel(LEGACY_JOB_PERIODIC)
            scheduler?.cancel(LEGACY_JOB_ONCE)
        }
        // ملفات APK التي نزّلها المحدّث الملغي لا تثبّت
        // أبداً بعد اليوم، فلا تبقى تشغل مساحة المستخدم.
        runCatching {
            File(context.filesDir, "updates").deleteRecursively()
        }
    }

    /**
     * دفع Firebase أعلن ميزة قادمة: يحفظ إعلانها ويعرض
     * إشعاراً بها وحدها بلا تكرار عن الإعلان نفسه،
     * ولا ينزّل ولا يثبّت شيئاً؛ التحديث من Google
     * Play وحده عند توفره فيه. إعلان إصدار وصلته
     * النسخة المثبتة فعلاً لا يعرض، فالميزة عندها حاضرة.
     */
    fun onPushAnnouncement(context: Context, data: Map<String, String>) {
        val version = parseVersion(data["version"])?.joinToString(".")
        val feature = data["featureAr"]?.trim().orEmpty()
        if (version == null && feature.isEmpty()) {
            return
        }
        val kind = if (data["kind"] == "major") "major" else "minor"
        val playUploaded = data["playUploaded"] == "true"
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(KEY_PUSH_VERSION, version.orEmpty())
            .putString(KEY_PUSH_FEATURE, feature)
            .putString(KEY_PUSH_KIND, kind)
            .putBoolean(KEY_PUSH_PLAY_UPLOADED, playUploaded)
            .apply()

        val installed = installedVersion(context)
        val announced = parseVersion(version)
        if (installed != null && announced != null &&
            compareVersions(announced, installed) <= 0
        ) {
            return
        }
        val announcementKey = "${version.orEmpty()}|$feature"
        if (prefs.getString(KEY_NOTIFIED_ANNOUNCEMENT, null) ==
            announcementKey
        ) {
            return
        }
        val shown = notifyFeature(
            context,
            version = version,
            feature = feature,
            major = kind == "major",
            playUploaded = playUploaded,
        )
        if (shown) {
            // حظر الإشعارات لا يحفظ معلناً عنه، فيصل عند
            // إعلان لاحق بعد سماح المستخدم.
            prefs.edit()
                .putString(KEY_NOTIFIED_ANNOUNCEMENT, announcementKey)
                .apply()
        }
    }

    /** أحدث إعلان ميزة محفوظ لقسم التحديث، أو null. */
    fun featureAnnouncement(context: Context): Map<String, Any?>? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val version = prefs.getString(KEY_PUSH_VERSION, "").orEmpty()
        val feature = prefs.getString(KEY_PUSH_FEATURE, "").orEmpty()
        if (version.isEmpty() && feature.isEmpty()) {
            return null
        }
        return mapOf(
            "version" to version,
            "kind" to (prefs.getString(KEY_PUSH_KIND, "minor") ?: "minor"),
            "featureAr" to feature,
            "playUploaded" to prefs.getBoolean(KEY_PUSH_PLAY_UPLOADED, false),
        )
    }

    /**
     * تحديث Play المرن اكتمل تنزيله عند Play نفسه:
     * إشعار جاهزية ضغطه يفتح قسم التحديث ليكمله
     * المستخدم بإعادة التشغيل، بلا تثبيت صامت.
     */
    fun notifyPlayUpdateDownloaded(context: Context) {
        NotificationPoster.show(
            context = context,
            id = NOTIFICATION_ID,
            channelId = NotificationChannels.APP_UPDATE,
            title = "اكتمل تنزيل تحديث هامش المصحف",
            body = "نزّل Google Play التحديث في الخلفية وهو " +
                "جاهز. اضغط الإشعار لإكماله وإعادة تشغيل " +
                "التطبيق بالإصدار الجديد.",
            subText = "هامش المصحف · تحديث Google Play",
            section = "update",
            snoozeMinutes = 15,
            openActionLabel = "أكمل التحديث",
        )
    }

    /** إشعار الميزة القادمة الغني، صادقاً عن رفع Play. */
    private fun notifyFeature(
        context: Context,
        version: String?,
        feature: String,
        major: Boolean,
        playUploaded: Boolean,
    ): Boolean {
        val featureText = feature.ifEmpty { "تحسينات جديدة" }
        val title = if (version != null) {
            "ميزة قادمة لهامش المصحف $version"
        } else {
            "ميزة قادمة لهامش المصحف"
        }
        val body = buildString {
            append("الميزة الجديدة: $featureText\n")
            append(
                when {
                    !playUploaded ->
                        "لم ترفع إلى Google Play بعد، فلا " +
                            "تحديث ذاتي حالياً. عند رفعها " +
                            "سيصلك التحديث تلقائياً عبر " +
                            "Google Play داخل التطبيق."
                    major ->
                        "ميزة كبيرة: سيصلك تحديثها فورياً " +
                            "عبر Google Play داخل التطبيق. " +
                            "اضغط الإشعار لفحصه الآن."
                    else ->
                        "سيصلك تحديثها عبر Google Play " +
                            "داخل التطبيق وينزّل في الخلفية " +
                            "بلا إغلاقه. اضغط الإشعار لفحصه الآن."
                },
            )
        }
        return NotificationPoster.show(
            context = context,
            id = NOTIFICATION_ID,
            channelId = NotificationChannels.APP_UPDATE,
            title = title,
            body = body,
            subText = "هامش المصحف · ميزة قادمة · تحديث Google Play",
            section = "update",
            snoozeMinutes = 15,
            openActionLabel = "اعرض التحديث",
        )
    }

    /** إصدار المثبت فعلاً من النظام، أو null إن لم يقرأ. */
    private fun installedVersion(context: Context): List<Int>? =
        runCatching {
            parseVersion(
                context.packageManager
                    .getPackageInfo(context.packageName, 0).versionName,
            )
        }.getOrNull()

    /** رقم إصدار دلالي ثلاثي من وسم أو اسم نسخة. */
    private fun parseVersion(raw: String?): List<Int>? {
        var text = raw?.trim().orEmpty()
        if (text.startsWith("v") || text.startsWith("V")) {
            text = text.substring(1)
        }
        text = text.substringBefore('+').substringBefore('-')
        val parts = text.split('.')
        if (parts.size != 3) {
            return null
        }
        val numbers = parts.map { it.toIntOrNull() ?: return null }
        if (numbers.any { it < 0 }) {
            return null
        }
        return numbers
    }

    private fun compareVersions(a: List<Int>, b: List<Int>): Int {
        for (i in 0..2) {
            if (a[i] != b[i]) {
                return a[i].compareTo(b[i])
            }
        }
        return 0
    }
}

/**
 * خدمة عمل الفحص الذاتي القديمة: تبقى معلنة في
 * المانيفست حتى يلغي النظام عملها المجدول من بناء
 * سابق بأمان، وإن أطلقها مرة أخيرة ألغت نفسها وملفات
 * المحدّث الملغي ولم تفحص شيئاً.
 */
class AppUpdateSyncJobService : JobService() {

    override fun onStartJob(params: JobParameters?): Boolean {
        AppUpdateSync.cancelLegacySelfUpdate(applicationContext)
        jobFinished(params, false)
        return false
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        return false
    }
}
