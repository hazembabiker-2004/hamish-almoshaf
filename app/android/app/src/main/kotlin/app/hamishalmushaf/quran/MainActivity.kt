package app.hamishalmushaf.quran

import android.Manifest
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import app.hamishalmushaf.quran.adhkar.AdhkarTtsChannelHandler
import app.hamishalmushaf.quran.appicon.AppIconChannelHandler
import app.hamishalmushaf.quran.audio.AudioChannelHandler
import app.hamishalmushaf.quran.backup.BackupChannelHandler
import app.hamishalmushaf.quran.focus.FocusChannelHandler
import app.hamishalmushaf.quran.lectures.LectureFeedSync
import app.hamishalmushaf.quran.lectures.YouTubeEmbedViewFactory
import app.hamishalmushaf.quran.notifications.NotificationsPlugin
import app.hamishalmushaf.quran.prayer.PreciseLocationChannelHandler
import app.hamishalmushaf.quran.push.PushChannelHandler
import app.hamishalmushaf.quran.share.ShareAyahChannelHandler
import app.hamishalmushaf.quran.update.AppUpdateChannelHandler
import app.hamishalmushaf.quran.prayer.AdhanChannelHandler
import app.hamishalmushaf.quran.prayer.CompassChannelHandler
import app.hamishalmushaf.quran.widgets.AyahWidgetProvider
import app.hamishalmushaf.quran.widgets.DhikrWidgetProvider
import app.hamishalmushaf.quran.widgets.HamishWidgetData
import app.hamishalmushaf.quran.widgets.PrayerCardWidgetProvider
import app.hamishalmushaf.quran.widgets.DateWidgetProvider
import app.hamishalmushaf.quran.widgets.PrayerGlassWidgetProvider
import app.hamishalmushaf.quran.widgets.PrayerWidgetProvider
import app.hamishalmushaf.quran.widgets.QiblaWidgetProvider
import app.hamishalmushaf.quran.widgets.RamadanWidgetProvider
import app.hamishalmushaf.quran.widgets.RecitationWidgetProvider
import app.hamishalmushaf.quran.widgets.WirdWidgetProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * نشاط «هامش المصحف» الوحيد، وفيه تسجيل قنوات الشرائح
 * والتنزيل الأصلي؛ محرك الصوت في حزمة audio خدمة أمامية
 * بمشغل واحد وإشعار تحكم يعمل بعد الخروج من التطبيق،
 * وتسجيل معالجات الشرائح المدمجة: التركيز الصارم، والإشعارات
 * المحلية، وكاتب بيانات ودجتات الشاشة الرئيسية وقسم فتحها.
 *
 * التنزيل في هذا الملف كما كان؛ والصوت والشرائح الأخرى في
 * حزمها (audio وfocus وnotifications وwidgets وbackup
 * وshare) يجمعها بناء Gradle تلقائياً. تنبيه: أي بناء يدوي بلا
 * Gradle يجمّع MainActivity.kt وحده يجب أن يضم ملفات تلك الحزم
 * إلى التجميع، وإلا فشل الربط.
 *
 * العقود مع Dart: قناتا أوامر وأحداث للمشغل وقناتا أوامر وأحداث
 * للتنزيل (lib/core/audio)، وقناة التركيز (lib/core/focus)،
 * وقناة الإشعارات (lib/core/notifications)، وقناة الأذونات
 * [PERMISSIONS_CHANNEL] (lib/features/settings/
 * permissions_platform.dart): فحص حالة التخزين العام
 * وحساس الاتجاه فقط، وفتح صفحة التطبيق في
 * إعدادات النظام بضغط المستخدم؛ لا طلب إذن من هذه القناة
 * أبداً، وقناة الودجتات
 * [WIDGETS_CHANNEL] (lib/core/home_widgets): كتابة بيانات
 * الودجتات في SharedPreferences باسم hamish_widgets وبث تحديثها،
 * وقراءة قسم الفتح hamish_section من نقر ودجت وتمريره للهيكل،
 * وقناة النسخ الاحتياطي [BackupChannelHandler.CHANNEL]
 * (lib/core/backup): كتابة وسرد وقراءة واختيار ملف JSON في
 * Download/هامش المصحف، وقناة مشاركة الآية صورة
 * [ShareAyahChannelHandler.CHANNEL] (lib/features/share_ayah):
 * حفظ PNG في Pictures/هامش المصحف ومشاركته بـFileProvider.
 */
class MainActivity : FlutterActivity() {
    // 0.1.5 أبسط إقلاع أصلي: لا معالج يبنى مع النشاط قبل أول
    // إطار؛ كلها كسولة تبنى عند تسجيل قنواتها المؤجل لما بعد
    // ظهور الواجهة، فلا يموت الإقلاع في منشئ معالج أبداً.
    private val playerHandler by lazy { AudioChannelHandler(this) }
    private val downloadHandler by lazy { DownloadHandler(this) }
    private val backupHandler by lazy { BackupChannelHandler(this) }
    private val shareAyahHandler by lazy { ShareAyahChannelHandler(this) }
    private var notificationsPlugin: NotificationsPlugin? = null
    private val preciseLocationHandler by lazy {
        PreciseLocationChannelHandler(this)
    }
    private val compassHandler by lazy { CompassChannelHandler(this) }
    private val permissionsHandler by lazy { PermissionsChannelHandler(this) }
    private val adhkarTtsHandler by lazy { AdhkarTtsChannelHandler(this) }
    private var widgetsChannel: MethodChannel? = null

    /** قسم فتح التطبيق من نقر ودجت، يستهلكه Dart مرة واحدة. */
    private var pendingSection: String? = null

    /**
     * هدف إشعار محاضرة جديدة بعينها، يستهلكه Dart مرة
     * واحدة فيفتح مكان المحاضرة نفسها داخل التطبيق.
     */
    private var pendingLectureTarget: Map<String, String>? = null

    /** هدف المحاضرة من extras ضغط إشعارها، أو null. */
    private fun lectureTargetFrom(intent: Intent?): Map<String, String>? {
        val sourceId = intent?.getStringExtra("hamish_lecture_source_id")
            ?.takeIf { it.isNotEmpty() } ?: return null
        return mapOf(
            "sourceId" to sourceId,
            "sheikhId" to (intent.getStringExtra("hamish_lecture_sheikh_id") ?: ""),
            "kind" to (intent.getStringExtra("hamish_lecture_kind") ?: ""),
            "episodeId" to (intent.getStringExtra("hamish_lecture_episode_id") ?: ""),
            "episodeTitle" to
                (intent.getStringExtra("hamish_lecture_episode_title") ?: ""),
            "audioUrl" to (intent.getStringExtra("hamish_lecture_audio_url") ?: ""),
            "videoId" to (intent.getStringExtra("hamish_lecture_video_id") ?: ""),
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 0.1.5: تسجيل قنواتنا الأصلية مؤجل إلى ما بعد أول إطار
        // واستقرار الواجهة، وكل تسجيل محروس وحده فتعذر أي قناة
        // لا يخرج التطبيق أبداً. الإقلاع الأصلي يبقى أبسط ما
        // يمكن: محرك Flutter وواجهته أولاً، والقنوات بعدها.
        // مصنع عرض يوتيوب المضمن للمحاضرات يسجل فوراً
        // محروساً: تسجيله رخيص ولا يبني WebView، والعرض
        // نفسه ينشأ عند فتح محاضرة مرئية ويدمر بإغلاقها،
        // فلا سباق مع تأجيل القنوات ولا ثقل على الإقلاع.
        try {
            flutterEngine.platformViewsController.registry.registerViewFactory(
                YouTubeEmbedViewFactory.VIEW_TYPE,
                YouTubeEmbedViewFactory(),
            )
        } catch (_: Throwable) {
            // تعذر التسجيل يبقي بديل الفتح عند المصدر في Dart.
        }
        pendingSection = intent?.getStringExtra(HamishWidgetData.EXTRA_SECTION)
        pendingLectureTarget = lectureTargetFrom(intent)
        Handler(Looper.getMainLooper()).postDelayed({
            registerChannels(flutterEngine)
        }, CHANNEL_REGISTRATION_DELAY_MS)
    }

    private fun registerChannels(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        fun guarded(register: () -> Unit) {
            try {
                register()
            } catch (_: Throwable) {
                // قناة تعذرت لا تقتل التطبيق؛ ميزتها وحدها تتأثر.
            }
        }
        guarded {
            MethodChannel(messenger, PLAYER_CHANNEL)
                .setMethodCallHandler(playerHandler)
            EventChannel(messenger, PLAYER_EVENTS_CHANNEL)
                .setStreamHandler(playerHandler)
        }
        guarded {
            MethodChannel(messenger, DOWNLOADS_CHANNEL)
                .setMethodCallHandler(downloadHandler)
            EventChannel(messenger, DOWNLOAD_EVENTS_CHANNEL)
                .setStreamHandler(downloadHandler)
        }
        guarded {
            MethodChannel(messenger, AppIconChannelHandler.CHANNEL)
                .setMethodCallHandler(AppIconChannelHandler(this))
        }
        guarded {
            MethodChannel(messenger, FocusChannelHandler.CHANNEL)
                .setMethodCallHandler(FocusChannelHandler(this))
        }
        guarded {
            notificationsPlugin = NotificationsPlugin.register(messenger, this)
        }
        guarded {
            // مزامنة جديد المحاضرات الخلفية وإشعاراتها.
            LectureFeedSync.registerChannel(messenger, this)
        }
        guarded {
            // تحديث التطبيق داخل التطبيق: تحقق توقيع وحزمة
            // ورقم بناء ثم مثبت النظام بإذن المستخدم.
            MethodChannel(messenger, AppUpdateChannelHandler.CHANNEL)
                .setMethodCallHandler(AppUpdateChannelHandler(this))
        }
        guarded { PushChannelHandler.register(messenger, this) }
        guarded {
            MethodChannel(messenger, PreciseLocationChannelHandler.CHANNEL)
                .setMethodCallHandler(preciseLocationHandler)
            EventChannel(messenger, CompassChannelHandler.CHANNEL)
                .setStreamHandler(compassHandler)
            MethodChannel(messenger, AdhanChannelHandler.CHANNEL)
                .setMethodCallHandler(AdhanChannelHandler(this))
        }
        guarded {
            // روابط عن المطور المباشرة: https وmailto المعلنة فقط.
            MethodChannel(messenger, LINKS_CHANNEL)
                .setMethodCallHandler { call, result ->
                    if (call.method != "openUrl") {
                        result.notImplemented()
                    } else {
                        val url = call.argument<String>("url") ?: ""
                        val uri = Uri.parse(url)
                        val allowed = uri.scheme == "https" ||
                            uri.scheme == "mailto"
                        result.success(
                            allowed && try {
                                startActivity(
                                    Intent(Intent.ACTION_VIEW, uri),
                                )
                                true
                            } catch (_: Throwable) {
                                false
                            },
                        )
                    }
                }
        }
        guarded {
            MethodChannel(messenger, PERMISSIONS_CHANNEL)
                .setMethodCallHandler(permissionsHandler)
        }
        guarded {
            // نطق الأذكار بمحرك هاتف المستخدم العربي الأصلي.
            MethodChannel(messenger, AdhkarTtsChannelHandler.CHANNEL)
                .setMethodCallHandler(adhkarTtsHandler)
        }
        guarded {
            MethodChannel(messenger, BackupChannelHandler.CHANNEL)
                .setMethodCallHandler(backupHandler)
        }
        guarded {
            MethodChannel(messenger, ShareAyahChannelHandler.CHANNEL)
                .setMethodCallHandler(shareAyahHandler)
        }
        guarded {
            // سماعات وحجم صوت الوسائط وإعدادات بلوتوث
            // (lib/core/casting/headphones_platform.dart).
            MethodChannel(messenger, CASTING_CHANNEL)
                .setMethodCallHandler(CastingChannelHandler(this))
        }
        guarded {
            widgetsChannel = MethodChannel(messenger, WIDGETS_CHANNEL).also { channel ->
                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "writeWidgetData" -> writeWidgetData(call, result)
                        "requestPinWidget" -> requestPinWidget(call, result)
                        "getInitialSection" -> {
                            val section = pendingSection
                            pendingSection = null
                            result.success(section)
                        }
                        "getInitialLectureTarget" -> {
                            val target = pendingLectureTarget
                            pendingLectureTarget = null
                            result.success(target)
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        }
    }

    /**
     * نقر ودجت والتطبيق حي: يمرر القسم فوراً إلى Dart ليوجهه
     * الهيكل إلى بابه، ويحفظه احتياطاً إن لم يكن المحرك جاهزاً.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        // إشعار محاضرة جديدة والتطبيق حي: هدفه الدقيق أولاً
        // فيفتح مكان المحاضرة بعينها، وقسمه احتياطاً.
        lectureTargetFrom(intent)?.let { target ->
            pendingLectureTarget = target
            widgetsChannel?.invokeMethod(
                "onLectureTarget",
                target,
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        if (result == true) {
                            pendingLectureTarget = null
                        }
                    }

                    override fun error(
                        errorCode: String,
                        errorMessage: String?,
                        errorDetails: Any?,
                    ) {
                        // يبقى الهدف محفوظاً ليقرأه الهيكل عند جاهزيته.
                    }

                    override fun notImplemented() {
                        // يبقى الهدف محفوظاً ليقرأه الهيكل عند جاهزيته.
                    }
                },
            )
        }
        val section = intent.getStringExtra(HamishWidgetData.EXTRA_SECTION)
            ?: return
        pendingSection = section
        widgetsChannel?.invokeMethod(
            "onSection",
            section,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    if (result == true) {
                        pendingSection = null
                    }
                }

                override fun error(
                    errorCode: String,
                    errorMessage: String?,
                    errorDetails: Any?,
                ) {
                    // يبقى القسم محفوظاً ليقرأه الهيكل عند جاهزيته.
                }

                override fun notImplemented() {
                    // يبقى القسم محفوظاً ليقرأه الهيكل عند جاهزيته.
                }
            },
        )
    }

    /**
     * يكتب بيانات الودجتات التي جمعها Dart في SharedPreferences
     * باسم hamish_widgets بالمفاتيح نفسها في HamishWidgetData،
     * ثم يبث APPWIDGET_UPDATE لمعرفات الودجتات التسعة الموجودة
     * فعلاً على الشاشة. القيمة الفارغة تحذف مفتاحها فلا تعرض
     * بيانات قديمة أو نموذجية مزيفة.
     */
    private fun writeWidgetData(call: MethodCall, result: MethodChannel.Result) {
        val values = call.argument<Map<*, *>>("values")
        if (values == null) {
            result.error("bad_args", "writeWidgetData يحتاج خريطة values", null)
            return
        }
        val prefs = HamishWidgetData.prefs(this)
        val editor = prefs.edit()
        val playerOwnsRecitation =
            prefs.getString("recitation_playback_status", null) in
                setOf("playing", "loading", "paused")
        val sameDhikrDay =
            values["dhikr_day_key"] != null &&
                values["dhikr_day_key"] == prefs.getString("dhikr_day_key", null) &&
                values["dhikr_text"] == prefs.getString("dhikr_text", null)
        for ((rawKey, value) in values) {
            val key = rawKey as? String ?: continue
            // المشغل الخلفي مصدر ودجت التلاوة أثناء وجود جلسة،
            // وعدّ الذكر من الودجت لا يصفّر بفتح التطبيق في فترته.
            if (playerOwnsRecitation && key.startsWith("recitation_")) continue
            if (sameDhikrDay && key in setOf("dhikr_count", "dhikr_count_label")) {
                continue
            }
            when (value) {
                null -> editor.remove(key)
                is String -> if (value.isBlank()) {
                    editor.remove(key)
                } else {
                    editor.putString(key, value)
                }
                is Boolean -> editor.putBoolean(key, value)
                is Int -> editor.putInt(key, value)
                is Long -> editor.putLong(key, value)
                is Number -> editor.putLong(key, value.toLong())
                else -> editor.putString(key, value.toString())
            }
        }
        // تغيير الخط العام من إعدادات التطبيق يصل كل
        // الودجتات فوراً: يمسح تثبيتات الخط الخاصة
        // القديمة التي كانت تحجب العام فيبدو الخط
        // «لا يتغير». اختيار خاص جديد من شاشة إعداد
        // ودجت يبقى حتى تغيير عام لاحق.
        val fontChanged = values.containsKey("widget_font_family") &&
            values["widget_font_family"] !=
            prefs.getString("widget_font_family", null)
        if (fontChanged) {
            for (key in prefs.all.keys) {
                if (key.startsWith("widget_font_family_") ||
                    key.startsWith("widget_font_scale_percent_")
                ) {
                    editor.remove(key)
                }
            }
        }
        editor.putLong("updated_at_epoch_millis", System.currentTimeMillis())
        editor.apply()
        val updated = broadcastWidgetUpdate()
        if (fontChanged) {
            // رسم ثانٍ مؤجل: بعض المشغلات تعيد استعمال
            // قصاصة التخطيط القديمة عند أول بث فيبقى
            // الخط القديم ظاهراً؛ الثاني يجبرها على
            // تخطيط العائلة الجديدة.
            val appContext = applicationContext
            Handler(Looper.getMainLooper()).postDelayed(
                {
                    try {
                        app.hamishalmushaf.quran.widgets
                            .WidgetUpdateScheduler.refreshAll(appContext)
                    } catch (_: Throwable) {
                        // التحديث الدوري شبكة أمان أخيرة.
                    }
                },
                900L,
            )
        }
        result.success(updated)
    }

    /**
     * طلب إضافة ودجت مباشرة إلى الشاشة الرئيسية
     * (AppWidgetManager.requestPinAppWidget من Android 8):
     * يعيد true إن قبل النظام إظهار طلبه للمستخدم، وfalse
     * إن لم يدعم المشغّل الطلب فتظهر خطوات يدوية في Dart.
     */
    private fun requestPinWidget(call: MethodCall, result: MethodChannel.Result) {
        val provider = when (call.argument<String>("key")) {
            "prayer" -> PrayerWidgetProvider::class.java
            "prayer_card" -> PrayerCardWidgetProvider::class.java
            "prayer_glass" -> PrayerGlassWidgetProvider::class.java
            "date" -> DateWidgetProvider::class.java
            "wird" -> WirdWidgetProvider::class.java
            "dhikr" -> DhikrWidgetProvider::class.java
            "recitation" -> RecitationWidgetProvider::class.java
            "ayah" -> AyahWidgetProvider::class.java
            "qibla" -> QiblaWidgetProvider::class.java
            "ramadan" -> RamadanWidgetProvider::class.java
            else -> null
        }
        if (provider == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(false)
            return
        }
        val manager = AppWidgetManager.getInstance(this)
        val accepted = manager.isRequestPinAppWidgetSupported &&
            manager.requestPinAppWidget(ComponentName(this, provider), null, null)
        result.success(accepted)
    }

    /** بث تحديث فوري لكل ودجت موجود؛ يعيد عدد الودجتات المحدثة. */
    private fun broadcastWidgetUpdate(): Int {
        val manager = AppWidgetManager.getInstance(this)
        var updated = 0
        for (provider in WIDGET_PROVIDERS) {
            val ids = manager.getAppWidgetIds(ComponentName(this, provider))
            if (ids.isEmpty()) {
                continue
            }
            sendBroadcast(
                Intent(this, provider).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                },
            )
            updated += ids.size
        }
        return updated
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (notificationsPlugin?.onRequestPermissionsResult(
                requestCode,
                grantResults,
            ) == true
        ) {
            return
        }
        if (preciseLocationHandler.onPermissionResult(requestCode, grantResults)) {
            return
        }
        if (permissionsHandler.onPermissionResult(requestCode)) {
            return
        }
        if (downloadHandler.onPermissionResult(requestCode, grantResults)) {
            return
        }
        if (backupHandler.onPermissionResult(requestCode, grantResults)) {
            return
        }
        if (!shareAyahHandler.onPermissionResult(requestCode, grantResults)) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (downloadHandler.onActivityResult(requestCode, resultCode)) {
            return
        }
        if (!backupHandler.onActivityResult(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        // المشغل لا يحرر هنا: تلاوة جارية تستمر في الخلفية
        // بخدمتها الأمامية وإشعار تحكمها بعد الخروج من
        // التطبيق، وتتوقف من الإشعار أو من داخل التطبيق.
        preciseLocationHandler.dispose()
        downloadHandler.shutdown()
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_REGISTRATION_DELAY_MS = 1500L
        const val PLAYER_CHANNEL = "app.hamishalmushaf.quran/audio"
        const val PLAYER_EVENTS_CHANNEL = "app.hamishalmushaf.quran/audio_events"
        const val DOWNLOADS_CHANNEL = "app.hamishalmushaf.quran/downloads"
        const val DOWNLOAD_EVENTS_CHANNEL =
            "app.hamishalmushaf.quran/download_events"
        const val WIDGETS_CHANNEL = "app.hamishalmushaf.quran/widgets"
        const val PERMISSIONS_CHANNEL =
            "app.hamishalmushaf.quran/permissions"
        const val LINKS_CHANNEL = "app.hamishalmushaf.quran/links"
        const val CASTING_CHANNEL = "app.hamishalmushaf.quran/casting"

        /** مقدمو الودجتات العشرة لبث تحديثهم بعد كتابة بياناتهم. */
        private val WIDGET_PROVIDERS = listOf(
            PrayerWidgetProvider::class.java,
            PrayerCardWidgetProvider::class.java,
            PrayerGlassWidgetProvider::class.java,
            DateWidgetProvider::class.java,
            WirdWidgetProvider::class.java,
            DhikrWidgetProvider::class.java,
            RecitationWidgetProvider::class.java,
            AyahWidgetProvider::class.java,
            QiblaWidgetProvider::class.java,
            RamadanWidgetProvider::class.java,
        )
    }
}

/**
 * تنزيل التلاوات إلى ذاكرة الهاتف العامة الظاهرة في
 * Music/هامش المصحف، بحيث تبقى بعد حذف التطبيق.
 *
 * Android 10 فأحدث: MediaStore Audio بمسار نسبي، بلا إذن تخزين
 * للكتابة، والملف مخفي بـIS_PENDING حتى يكتمل فيحذف أثره عند
 * الإلغاء أو الخطأ. Android 8 و9 (minSdk 26): المجلد العام نفسه
 * بإذن كتابة يطلب وقت التنزيل، وكتابة لملف مؤقت ثم إعادة تسمية
 * ومسح وسائط. قراءة ملفات تثبيت سابق وحذفها قد تحتاج إذن قراءة
 * الصوتيات أو تأكيد نظام، وكلاهما يطلب عند الحاجة فقط.
 */
private class DownloadHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newFixedThreadPool(MAX_PARALLEL_DOWNLOADS)
    private val tasks = ConcurrentHashMap<String, DownloadTask>()
    private val permissionCallbacks =
        ConcurrentHashMap<Int, (Boolean) -> Unit>()
    private var eventSink: EventChannel.EventSink? = null
    private var pendingDeleteResult: MethodChannel.Result? = null
    private var nextPermissionCode = PERMISSION_CODE_BASE

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startDownload" -> startDownload(call, result)
            "saveLocalFile" -> startSaveLocalFile(call, result)
            "cancelDownload" -> {
                val downloadId = call.argument<String>("downloadId") ?: ""
                val task = tasks[downloadId]
                if (task == null) {
                    result.success(false)
                } else {
                    task.cancelled.set(true)
                    task.connection?.disconnect()
                    result.success(true)
                }
            }
            "findDownload" -> {
                val fileName = call.argument<String>("fileName") ?: ""
                executor.execute {
                    val found = findFile(fileName)
                    mainHandler.post { result.success(found) }
                }
            }
            "deleteDownload" -> {
                val fileName = call.argument<String>("fileName") ?: ""
                executor.execute { deleteFile(fileName, result) }
            }
            "requestMediaAccess" -> requestMediaAccess(result)
            else -> result.notImplemented()
        }
    }

    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        val callback = permissionCallbacks.remove(requestCode) ?: return false
        val granted = grantResults.isNotEmpty() &&
            grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        callback(granted)
        return true
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != DELETE_CONSENT_CODE) return false
        val result = pendingDeleteResult
        pendingDeleteResult = null
        result?.success(resultCode == Activity.RESULT_OK)
        return true
    }

    fun shutdown() {
        for (task in tasks.values) {
            task.cancelled.set(true)
            task.connection?.disconnect()
        }
        executor.shutdownNow()
        eventSink = null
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

    private fun requestMediaAccess(result: MethodChannel.Result) {
        val permissions = when {
            Build.VERSION.SDK_INT >= 33 ->
                arrayOf(Manifest.permission.READ_MEDIA_AUDIO)
            Build.VERSION.SDK_INT >= 29 ->
                arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
            else -> arrayOf(
                Manifest.permission.READ_EXTERNAL_STORAGE,
                Manifest.permission.WRITE_EXTERNAL_STORAGE,
            )
        }
        requestPermissions(permissions) { granted -> result.success(granted) }
    }

    private fun startDownload(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url") ?: ""
        // ترويسات المصدر عند حاجته (Referer عند IslamWeb
        // لتلاوات وضاح): بدونها يرد المصدر صفحة لا صوتاً.
        @Suppress("UNCHECKED_CAST")
        val headers = (call.argument<Map<String, String>>("headers")
            ?: emptyMap()).filterKeys { it.isNotBlank() }
        beginTask(call, result, url.isNotBlank()) { task, title, artist ->
            runDownload(task, url, title, artist, headers)
        }
    }

    // حفظ ملف محلي جاهز على الهاتف (ملف آية مفرد جلب بنطاقه
    // من حزمة مصدره وتحقق من بصمته في دارت) إلى المجلد
    // العام نفسه بايتاً ببايت بلا تعديل، فلا رابط مباشر له
    // ولا يعاد جلبه. التقدم والإلغاء والحذف والفحص كما
    // التنزيل تماماً لأن الهدف والمجلد والاسم نفسها.
    private fun startSaveLocalFile(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val sourcePath = call.argument<String>("sourcePath") ?: ""
        beginTask(call, result, sourcePath.isNotBlank()) { task, title, artist ->
            runSaveLocalFile(task, sourcePath, title, artist)
        }
    }

    private fun beginTask(
        call: MethodCall,
        result: MethodChannel.Result,
        sourceReady: Boolean,
        run: (DownloadTask, String?, String?) -> Unit,
    ) {
        val downloadId = call.argument<String>("downloadId") ?: ""
        val fileName = call.argument<String>("fileName") ?: ""
        val title = call.argument<String>("title")
        val artist = call.argument<String>("artist")
        if (downloadId.isBlank() || !sourceReady || fileName.isBlank()) {
            result.error("download_failed", null, null)
            return
        }
        if (tasks.containsKey(downloadId)) {
            result.error("already_downloading", null, null)
            return
        }
        val task = DownloadTask(downloadId, fileName, result)
        tasks[downloadId] = task
        val begin = {
            executor.execute { run(task, title, artist) }
        }
        if (Build.VERSION.SDK_INT < 29 &&
            !hasPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
        ) {
            requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
            ) { granted ->
                if (granted) {
                    begin()
                } else {
                    tasks.remove(downloadId)
                    result.error("permission_denied", null, null)
                }
            }
        } else {
            begin()
        }
    }

    private fun runSaveLocalFile(
        task: DownloadTask,
        sourcePath: String,
        title: String?,
        artist: String?,
    ) {
        try {
            val source = File(sourcePath)
            if (!source.isFile || source.length() <= 0L) {
                throw IOException("missing local source")
            }
            val fileMap = FileInputStream(source).use { input ->
                storeStream(task, title, artist, input, source.length())
            }
            sendProgress(
                task,
                task.receivedBytes,
                task.totalBytes,
                "completed",
                fileMap,
            )
            replySuccess(task, fileMap)
        } catch (cancelled: DownloadCancelled) {
            sendProgress(task, task.receivedBytes, task.totalBytes, "cancelled", null)
            replyError(task, "cancelled")
        } catch (error: Exception) {
            if (task.cancelled.get()) {
                sendProgress(
                    task,
                    task.receivedBytes,
                    task.totalBytes,
                    "cancelled",
                    null,
                )
                replyError(task, "cancelled")
            } else {
                sendProgress(
                    task,
                    task.receivedBytes,
                    task.totalBytes,
                    "error",
                    null,
                )
                replyError(task, "download_failed")
            }
        } finally {
            tasks.remove(task.downloadId)
        }
    }

    private fun runDownload(
        task: DownloadTask,
        url: String,
        title: String?,
        artist: String?,
        headers: Map<String, String> = emptyMap(),
    ) {
        try {
            val connection = openConnection(task, url, headers)
            val totalBytes = connection.contentLengthLong
            val input = connection.inputStream
            val fileMap = try {
                storeStream(task, title, artist, input, totalBytes)
            } finally {
                try {
                    input.close()
                } catch (ignored: Exception) {
                    // إغلاق مصدر منتهٍ لا يغير نتيجة الحفظ.
                }
            }
            sendProgress(task, task.receivedBytes, totalBytes, "completed", fileMap)
            replySuccess(task, fileMap)
        } catch (cancelled: DownloadCancelled) {
            sendProgress(task, task.receivedBytes, task.totalBytes, "cancelled", null)
            replyError(task, "cancelled")
        } catch (error: Exception) {
            if (task.cancelled.get()) {
                sendProgress(
                    task,
                    task.receivedBytes,
                    task.totalBytes,
                    "cancelled",
                    null,
                )
                replyError(task, "cancelled")
            } else {
                sendProgress(
                    task,
                    task.receivedBytes,
                    task.totalBytes,
                    "error",
                    null,
                )
                replyError(task, "download_failed")
            }
        } finally {
            task.connection?.disconnect()
            tasks.remove(task.downloadId)
        }
    }

    // يحفظ تيار صوت في Music/هامش المصحف: MediaStore على
    // أندرويد 10 فأحدث والمجلد العام نفسه على الأقدم، وينشر
    // الملف عند اكتماله وحده وينظف أثره الناقص عند أي تعذر
    // أو إلغاء. مصدر التيار تنزيل شبكي أو ملف محلي جاهز.
    private fun storeStream(
        task: DownloadTask,
        title: String?,
        artist: String?,
        input: InputStream,
        totalBytes: Long,
    ): Map<String, Any> {
        var mediaStoreUri: Uri? = null
        var legacyPartFile: File? = null
        try {
            val output: OutputStream
            if (Build.VERSION.SDK_INT >= 29) {
                // إعادة التنزيل تستبدل الملف السابق بالاسم نفسه إن
                // كان حذف التطبيق له ممكناً دون تأكيد نظام.
                findMediaStoreUri(task.fileName)?.let { existing ->
                    try {
                        activity.contentResolver.delete(existing, null, null)
                    } catch (ignored: Exception) {
                        // يبقى السابق ويأخذ الجديد اسماً مميزاً من النظام.
                    }
                }
                val values = ContentValues().apply {
                    put(MediaStore.Audio.Media.DISPLAY_NAME, task.fileName)
                    put(MediaStore.Audio.Media.MIME_TYPE, MIME_MP3)
                    put(
                        MediaStore.Audio.Media.RELATIVE_PATH,
                        "Music/$FOLDER_NAME",
                    )
                    put(MediaStore.Audio.Media.IS_PENDING, 1)
                    if (!title.isNullOrBlank()) {
                        put(MediaStore.Audio.Media.TITLE, title)
                    }
                    if (!artist.isNullOrBlank()) {
                        put(MediaStore.Audio.Media.ARTIST, artist)
                    }
                    put(MediaStore.Audio.Media.ALBUM, FOLDER_NAME)
                }
                mediaStoreUri = activity.contentResolver.insert(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    values,
                ) ?: throw IOException("insert failed")
                output = activity.contentResolver.openOutputStream(mediaStoreUri)
                    ?: throw IOException("open output failed")
            } else {
                val directory = legacyDirectory()
                if (!directory.exists() && !directory.mkdirs()) {
                    throw IOException("mkdir failed")
                }
                legacyPartFile = File(directory, "${task.fileName}.part")
                output = FileOutputStream(legacyPartFile)
            }
            val received = copyWithProgress(task, input, output, totalBytes)
            output.close()
            if (task.cancelled.get()) {
                throw DownloadCancelled()
            }
            val fileMap: Map<String, Any>
            if (Build.VERSION.SDK_INT >= 29) {
                val uri = mediaStoreUri ?: throw IOException("missing uri")
                val publish = ContentValues().apply {
                    put(MediaStore.Audio.Media.IS_PENDING, 0)
                }
                activity.contentResolver.update(uri, publish, null, null)
                val actualName = queryDisplayName(uri) ?: task.fileName
                fileMap = mapOf(
                    "fileName" to actualName,
                    "uri" to uri.toString(),
                    "sizeBytes" to received,
                    "kind" to "mediaStore",
                )
            } else {
                val part = legacyPartFile ?: throw IOException("missing part")
                val target = File(legacyDirectory(), task.fileName)
                if (target.exists()) {
                    target.delete()
                }
                if (!part.renameTo(target)) {
                    throw IOException("rename failed")
                }
                MediaScannerConnection.scanFile(
                    activity,
                    arrayOf(target.absolutePath),
                    arrayOf(MIME_MP3),
                    null,
                )
                fileMap = mapOf(
                    "fileName" to target.name,
                    "uri" to target.absolutePath,
                    "sizeBytes" to target.length(),
                    "kind" to "localFile",
                )
            }
            return fileMap
        } catch (error: Exception) {
            cleanupPartial(mediaStoreUri, legacyPartFile)
            throw error
        }
    }

    private fun openConnection(
        task: DownloadTask,
        url: String,
        headers: Map<String, String> = emptyMap(),
    ): HttpURLConnection {
        var current = url
        repeat(MAX_REDIRECTS + 1) {
            val connection = URL(current).openConnection() as HttpURLConnection
            task.connection = connection
            connection.connectTimeout = CONNECT_TIMEOUT_MS
            connection.readTimeout = READ_TIMEOUT_MS
            connection.instanceFollowRedirects = false
            connection.setRequestProperty("User-Agent", USER_AGENT)
            for ((name, value) in headers) {
                if (!name.equals("User-Agent", ignoreCase = true)) {
                    connection.setRequestProperty(name, value)
                }
            }
            connection.connect()
            val code = connection.responseCode
            if (code in 301..308 && code != 304) {
                val location = connection.getHeaderField("Location")
                connection.disconnect()
                if (location.isNullOrBlank()) {
                    throw IOException("redirect without location")
                }
                current = URL(URL(current), location).toString()
            } else if (code in 200..299) {
                // صفحة خطأ أو حماية ربط ساخن ليست تلاوة:
                // لا تحفظ أبداً على أنها ملف صوت منزّل.
                val type = connection.contentType?.lowercase().orEmpty()
                if (type.startsWith("text/") ||
                    type.startsWith("application/json")
                ) {
                    connection.disconnect()
                    throw IOException("not audio: $type")
                }
                return connection
            } else {
                connection.disconnect()
                throw IOException("http $code")
            }
        }
        throw IOException("too many redirects")
    }

    private fun copyWithProgress(
        task: DownloadTask,
        input: InputStream,
        output: OutputStream,
        totalBytes: Long,
    ): Long {
        val buffer = ByteArray(BUFFER_BYTES)
        var received = 0L
        var lastSentAt = 0L
        task.totalBytes = totalBytes
        sendProgress(task, 0, totalBytes, "downloading", null)
        while (true) {
            if (task.cancelled.get()) {
                throw DownloadCancelled()
            }
            val read = input.read(buffer)
            if (read < 0) break
            output.write(buffer, 0, read)
            received += read
            task.receivedBytes = received
            val now = System.currentTimeMillis()
            if (now - lastSentAt >= PROGRESS_INTERVAL_MS) {
                lastSentAt = now
                sendProgress(task, received, totalBytes, "downloading", null)
            }
        }
        output.flush()
        return received
    }

    private fun cleanupPartial(mediaStoreUri: Uri?, legacyPartFile: File?) {
        if (mediaStoreUri != null) {
            try {
                activity.contentResolver.delete(mediaStoreUri, null, null)
            } catch (ignored: Exception) {
                // صف معلّق غير منشور يزيله النظام لاحقاً.
            }
        }
        if (legacyPartFile != null && legacyPartFile.exists()) {
            legacyPartFile.delete()
        }
    }

    private fun sendProgress(
        task: DownloadTask,
        receivedBytes: Long,
        totalBytes: Long,
        status: String,
        fileMap: Map<String, Any>?,
    ) {
        val event = mutableMapOf<String, Any>(
            "type" to "progress",
            "downloadId" to task.downloadId,
            "fileName" to task.fileName,
            "receivedBytes" to receivedBytes,
            "totalBytes" to totalBytes,
            "status" to status,
        )
        if (fileMap != null) {
            event["file"] = fileMap
        }
        mainHandler.post { eventSink?.success(event) }
    }

    private fun replySuccess(task: DownloadTask, value: Any) {
        if (task.replied.compareAndSet(false, true)) {
            mainHandler.post { task.result.success(value) }
        }
    }

    private fun replyError(task: DownloadTask, code: String) {
        if (task.replied.compareAndSet(false, true)) {
            mainHandler.post { task.result.error(code, null, null) }
        }
    }

    @Suppress("DEPRECATION")
    private fun legacyDirectory(): File {
        val music = Environment.getExternalStoragePublicDirectory(
            Environment.DIRECTORY_MUSIC,
        )
        return File(music, FOLDER_NAME)
    }

    private fun findFile(fileName: String): Map<String, Any>? {
        if (Build.VERSION.SDK_INT >= 29) {
            val uri = findMediaStoreUri(fileName) ?: return null
            return mapOf(
                "fileName" to (queryDisplayName(uri) ?: fileName),
                "uri" to uri.toString(),
                "sizeBytes" to querySize(uri),
                "kind" to "mediaStore",
            )
        }
        val file = File(legacyDirectory(), fileName)
        if (!file.isFile) return null
        return mapOf(
            "fileName" to file.name,
            "uri" to file.absolutePath,
            "sizeBytes" to file.length(),
            "kind" to "localFile",
        )
    }

    private fun findMediaStoreUri(fileName: String): Uri? {
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.RELATIVE_PATH,
        )
        activity.contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            "${MediaStore.Audio.Media.DISPLAY_NAME} = ?",
            arrayOf(fileName),
            null,
        )?.use { cursor ->
            val idIndex = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val pathIndex =
                cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.RELATIVE_PATH)
            while (cursor.moveToNext()) {
                val relativePath = cursor.getString(pathIndex) ?: ""
                if (relativePath.contains(FOLDER_NAME)) {
                    return ContentUris.withAppendedId(
                        MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                        cursor.getLong(idIndex),
                    )
                }
            }
        }
        return null
    }

    private fun queryDisplayName(uri: Uri): String? {
        activity.contentResolver.query(
            uri,
            arrayOf(MediaStore.Audio.Media.DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                return cursor.getString(0)
            }
        }
        return null
    }

    private fun querySize(uri: Uri): Long {
        activity.contentResolver.query(
            uri,
            arrayOf(MediaStore.Audio.Media.SIZE),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst() && !cursor.isNull(0)) {
                return cursor.getLong(0)
            }
        }
        return 0L
    }

    private fun deleteFile(fileName: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 29) {
            val file = File(legacyDirectory(), fileName)
            val deleted = file.isFile && file.delete()
            if (deleted) {
                MediaScannerConnection.scanFile(
                    activity,
                    arrayOf(file.absolutePath),
                    arrayOf(MIME_MP3),
                    null,
                )
            }
            mainHandler.post { result.success(deleted) }
            return
        }
        val uri = findMediaStoreUri(fileName)
        if (uri == null) {
            mainHandler.post { result.success(false) }
            return
        }
        try {
            val deleted = activity.contentResolver.delete(uri, null, null) > 0
            if (deleted) {
                mainHandler.post { result.success(true) }
            } else {
                requestDeleteConsent(uri, result)
            }
        } catch (error: Exception) {
            // ملف من تثبيت سابق: الحذف يحتاج تأكيد المستخدم من النظام.
            if (Build.VERSION.SDK_INT >= 30) {
                requestDeleteConsent(uri, result)
            } else if (error is android.app.RecoverableSecurityException) {
                mainHandler.post {
                    pendingDeleteResult = result
                    try {
                        activity.startIntentSenderForResult(
                            error.userAction.actionIntent.intentSender,
                            DELETE_CONSENT_CODE,
                            null,
                            0,
                            0,
                            0,
                        )
                    } catch (ignored: Exception) {
                        pendingDeleteResult = null
                        result.error("delete_failed", null, null)
                    }
                }
            } else {
                mainHandler.post { result.error("delete_failed", null, null) }
            }
        }
    }

    private fun requestDeleteConsent(uri: Uri, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 30) {
            mainHandler.post { result.success(false) }
            return
        }
        mainHandler.post {
            if (pendingDeleteResult != null) {
                result.error("delete_busy", null, null)
                return@post
            }
            pendingDeleteResult = result
            try {
                val pendingIntent = MediaStore.createDeleteRequest(
                    activity.contentResolver,
                    listOf(uri),
                )
                activity.startIntentSenderForResult(
                    pendingIntent.intentSender,
                    DELETE_CONSENT_CODE,
                    null,
                    0,
                    0,
                    0,
                )
            } catch (ignored: Exception) {
                pendingDeleteResult = null
                result.error("delete_failed", null, null)
            }
        }
    }

    private class DownloadTask(
        val downloadId: String,
        val fileName: String,
        val result: MethodChannel.Result,
    ) {
        val cancelled = AtomicBoolean(false)
        val replied = AtomicBoolean(false)

        @Volatile
        var connection: HttpURLConnection? = null

        @Volatile
        var receivedBytes = 0L

        @Volatile
        var totalBytes = -1L
    }

    private class DownloadCancelled : Exception()

    companion object {
        private const val FOLDER_NAME = "هامش المصحف"
        private const val MIME_MP3 = "audio/mpeg"
        private const val USER_AGENT = "HamishAlMushaf/0.1 (Android)"
        private const val MAX_PARALLEL_DOWNLOADS = 3
        private const val MAX_REDIRECTS = 5
        private const val CONNECT_TIMEOUT_MS = 15_000
        private const val READ_TIMEOUT_MS = 30_000
        private const val BUFFER_BYTES = 64 * 1024
        private const val PROGRESS_INTERVAL_MS = 200L
        private const val PERMISSION_CODE_BASE = 7300
        private const val DELETE_CONSENT_CODE = 7310
    }
}

/**
 * قناة أذونات الإعدادات بعقد permissions_platform.dart كاملاً:
 * فحص حالة فقط، ولا طلب إذن منها أبداً ولا عند فتح التطبيق أو
 * الإعدادات؛ الزر في الواجهة يفتح صفحة التطبيق في إعدادات
 * النظام ليقرر المستخدم هناك وحده.
 *
 * - لا إذن موقع في التطبيق أبداً، فلا حالة موقع هنا؛
 *   المدينة تختار يدوياً لمواقيت الصلاة والقبلة.
 * - التخزين العام: من Android 10 كتابة Music/هامش المصحف عبر
 *   MediaStore بلا إذن كتابة فالحالة notRequired للكتابة، مع
 *   شرح حالة قراءة ملفات تثبيت سابق في detail (READ_MEDIA_AUDIO
 *   من Android 13، وREAD_EXTERNAL_STORAGE حتى Android 12).
 *   قبل Android 10 الكتابة والقراءة بإذني التخزين المعلنين
 *   بسقف SDK في المانيفست، فالحالة granted بهما معاً وdenied
 *   بغير ذلك.
 * - حساس الاتجاه: لا إذن تشغيل له في أندرويد؛ granted إن وجد
 *   TYPE_ROTATION_VECTOR أو حساس مغناطيسي مع تسارع، وunavailable
 *   إن غاب الحساس من الجهاز.
 * لا كاميرا ولا ميكروفون ولا جهات اتصال ولا موقع دقيق في
 * المانيفست، وهذه القناة لا تعرفها ولا تطلبها.
 */
private class PermissionsChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    /** نتيجة طلب إذن أول فتح الجاري، تكمل عند رد المستخدم. */
    private var pendingRequest: MethodChannel.Result? = null
    private var pendingPermission: String? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionStatus" -> result.success(permissionStatuses())
            "requestPermission" -> {
                // أذونات أول فتح واحداً واحداً: الموقع والملفات
                // بنافذة النظام هنا، وبقية الأذونات بقنواتها.
                val permission = call.argument<String>("permission")
                if (permission == "preciseLocation" ||
                    permission == "publicStorage"
                ) {
                    requestRuntimePermission(permission, result)
                } else {
                    result.error(
                        "bad_args",
                        "requestPermission يحتاج preciseLocation " +
                            "أو publicStorage",
                        null,
                    )
                }
            }
            "openPermissionSettings" -> {
                val permission = call.argument<String>("permission")
                if (permission in KNOWN_PERMISSIONS) {
                    result.success(openAppSettings())
                } else {
                    result.error(
                        "bad_args",
                        "openPermissionSettings يحتاج permission معروفاً",
                        null,
                    )
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun permissionStatuses(): Map<String, Any> {
        return mapOf(
            "publicStorage" to publicStorageStatus(),
            "orientationSensor" to orientationSensorStatus(),
            "preciseLocation" to preciseLocationStatus(),
            // منح صريح لتدفق أول فتح: حالة publicStorage
            // notRequired للكتابة من Android 10 لكن قراءة
            // الصوتيات إذنها قائم ويطلب في أول فتح.
            "publicStorageGranted" to runtimeGranted("publicStorage"),
            "preciseLocationGranted" to runtimeGranted("preciseLocation"),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }

    /** أذونات النظام لخطوة أول فتح بحسب نسخة الهاتف. */
    private fun runtimePermissions(permission: String): Array<String> {
        return when (permission) {
            "preciseLocation" -> arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
            )
            else -> when {
                Build.VERSION.SDK_INT >= 33 ->
                    arrayOf(Manifest.permission.READ_MEDIA_AUDIO)
                Build.VERSION.SDK_INT >= 29 ->
                    arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
                else -> arrayOf(
                    Manifest.permission.READ_EXTERNAL_STORAGE,
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                )
            }
        }
    }

    private fun runtimeGranted(permission: String): Boolean {
        val permissions = runtimePermissions(permission)
        // الموقع: التقريبي وحده منح كافٍ ليتخطى الطلب،
        // والمستخدم يرقّيه للدقيق من زر موقعه متى شاء.
        return if (permission == "preciseLocation") {
            permissions.any { hasPermission(it) }
        } else {
            permissions.all { hasPermission(it) }
        }
    }

    private fun requestRuntimePermission(
        permission: String,
        result: MethodChannel.Result,
    ) {
        if (runtimeGranted(permission)) {
            result.success(true)
            return
        }
        if (pendingRequest != null) {
            result.success(false)
            return
        }
        pendingRequest = result
        pendingPermission = permission
        activity.requestPermissions(
            runtimePermissions(permission),
            REQUEST_FIRST_OPEN,
        )
    }

    /** يكمل طلب أول فتح؛ يعيد true إن كان الطلب لنا. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST_FIRST_OPEN) {
            return false
        }
        val pending = pendingRequest
        val permission = pendingPermission
        pendingRequest = null
        pendingPermission = null
        if (pending != null && permission != null) {
            pending.success(runtimeGranted(permission))
        }
        return true
    }

    private fun status(state: String, detail: String): Map<String, String> {
        return mapOf("state" to state, "detail" to detail)
    }

    private fun hasPermission(permission: String): Boolean {
        return activity.checkSelfPermission(permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun publicStorageStatus(): Map<String, String> {
        val sdk = Build.VERSION.SDK_INT
        return when {
            sdk >= 33 -> {
                val readGranted =
                    hasPermission(Manifest.permission.READ_MEDIA_AUDIO)
                status(
                    "notRequired",
                    "الكتابة إلى Music/هامش المصحف عبر MediaStore " +
                        "بلا إذن كتابة على هاتفك؛ قراءة ما نُزّل من " +
                        "تثبيت سابق تحتاج إذن قراءة الصوتيات وهو " +
                        (if (readGranted) "ممنوح الآن." else
                            "غير ممنوح الآن، ويُطلب في أول فتح أو عند الحاجة."),
                )
            }
            sdk >= 29 -> {
                val readGranted =
                    hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
                status(
                    "notRequired",
                    "الكتابة إلى Music/هامش المصحف عبر MediaStore " +
                        "بلا إذن كتابة على هاتفك؛ قراءة ما نُزّل من " +
                        "تثبيت سابق تحتاج إذن قراءة التخزين وهو " +
                        (if (readGranted) "ممنوح الآن." else
                            "غير ممنوح الآن، ويُطلب في أول فتح أو عند الحاجة."),
                )
            }
            else -> {
                val writeGranted =
                    hasPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE)
                val readGranted =
                    hasPermission(Manifest.permission.READ_EXTERNAL_STORAGE)
                if (writeGranted && readGranted) {
                    status(
                        "granted",
                        "إذنا كتابة التخزين العام وقراءته ممنوحان " +
                            "الآن لتنزيلات Music/هامش المصحف على " +
                            "نسخة هاتفك.",
                    )
                } else {
                    status(
                        "denied",
                        "على نسخة هاتفك تحتاج الكتابة إلى " +
                            "Music/هامش المصحف إذن كتابة التخزين " +
                            "العام وقراءته، وهو غير مكتمل الآن؛ " +
                            "يُطلب في أول فتح أو عند التنزيل.",
                    )
                }
            }
        }
    }

    private fun orientationSensorStatus(): Map<String, String> {
        val sensors = activity.getSystemService(Context.SENSOR_SERVICE)
            as? SensorManager
        val hasRotationVector =
            sensors?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) != null
        val hasMagneticAndAccelerometer =
            sensors?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD) != null &&
                sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null
        return if (hasRotationVector || hasMagneticAndAccelerometer) {
            status(
                "granted",
                "حساس الاتجاه موجود على هاتفك لبوصلة القبلة، " +
                    "ولا إذن تشغيل له في النظام.",
            )
        } else {
            status(
                "unavailable",
                "لا حساس اتجاه على هذا الهاتف؛ يبقى اتجاه القبلة " +
                    "مكتوباً بالدرجات من مدينتك.",
            )
        }
    }

    private fun preciseLocationStatus(): Map<String, String> {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        return when {
            fine -> status(
                "granted",
                "الموقع الدقيق ممنوح الآن؛ يستعمل على هاتفك وحده " +
                    "للقبلة والمواقيت عند ضغطك زر الموقع فقط.",
            )
            coarse -> status(
                "granted",
                "الموقع التقريبي وحده ممنوح الآن؛ للدقة الكاملة " +
                    "اختر «دقيق» من صفحة التطبيق في الإعدادات.",
            )
            else -> status(
                "denied",
                "الموقع غير ممنوح الآن؛ يطلب في أول فتح أو بضغطك " +
                    "زر «استخدم موقعي الدقيق»، ومدينتك اليدوية بديل كامل.",
            )
        }
    }

    /** صفحة التطبيق في إعدادات النظام، حيث تدار أذوناته. */
    private fun openAppSettings(): Boolean {
        return try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", activity.packageName, null),
                ),
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    private companion object {
        const val REQUEST_FIRST_OPEN = 18442
        val KNOWN_PERMISSIONS = setOf(
            "publicStorage",
            "orientationSensor",
            "preciseLocation",
        )
    }
}

/**
 * جسر السماعات وحجم صوت الوسائط لقسم الأجهزة والمزامنة،
 * بعقد lib/core/casting/headphones_platform.dart حرفياً:
 * getHeadphoneStatus وsetMediaVolume وadjustMediaVolume
 * وopenBluetoothSettings وقفل البث المتعدد وقراءة
 * MediaStore بقطع على قناة casting.
 *
 * حدود صادقة: الاقتران والتبديل وبطارية السماعة بيد إعدادات
 * بلوتوث النظام، فلا بطارية مدعاة هنا أبداً (batteryPercent
 * غائب). اسم سماعة بلوتوث يحتاج إذن BLUETOOTH_CONNECT من
 * أندرويد 12، وهو غير مطلوب من التطبيق، فبلا منحه يبقى
 * الاسم فارغاً ويعرف نوع المخرج وحده. ضبط الحجم على
 * STREAM_MUSIC وحده بلا واجهة نظام منبثقة.
 */
private class CastingChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    private var multicastLock: WifiManager.MulticastLock? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getHeadphoneStatus" -> result.success(headphoneStatus())
                "setMediaVolume" -> {
                    val fraction = (call.argument<Number>("fraction"))
                        ?.toDouble()
                    result.success(
                        fraction != null && setMediaVolume(fraction),
                    )
                }
                "adjustMediaVolume" -> {
                    val steps = call.argument<Number>("steps")?.toInt()
                    result.success(steps != null && adjustMediaVolume(steps))
                }
                "openBluetoothSettings" ->
                    result.success(openBluetoothSettings())
                "acquireMulticastLock" ->
                    result.success(acquireMulticastLock())
                "releaseMulticastLock" ->
                    result.success(releaseMulticastLock())
                "mediaStoreInfo" -> mediaStoreInfo(call, result)
                "readMediaStoreChunk" -> readMediaStoreChunk(call, result)
                else -> result.notImplemented()
            }
        } catch (_: Throwable) {
            // تعذر الجسر لا يقتل التطبيق؛ Dart يعرض غيابه بصدق.
            when (call.method) {
                "getHeadphoneStatus" -> result.success(
                    mapOf<String, Any?>(
                        "connected" to false,
                        "name" to "",
                        "kindLabel" to "",
                        "volumeFraction" to null,
                        "muted" to false,
                        "note" to "تعذر قراءة مخرج الصوت الآن؛ " +
                            "أزرار سماعتك تعمل مع التلاوة، وحجم " +
                            "الصوت من أزرار الهاتف والسماعة.",
                    ),
                )
                "mediaStoreInfo", "readMediaStoreChunk" ->
                    result.success(null)
                else -> result.success(false)
            }
        }
    }

    /**
     * قفل بث Wi-Fi المتعدد أثناء اكتشاف SSDP/mDNS والبث
     * وحدهما؛ بدونه ترشح هواتف كثيرة حزم البث المتعدد
     * فلا ترد الأجهزة. إذنه عادي يمنح بالتثبيت.
     */
    private fun acquireMulticastLock(): Boolean {
        return try {
            val wifi = activity.applicationContext
                .getSystemService(Context.WIFI_SERVICE) as? WifiManager
                ?: return false
            val lock = multicastLock ?: wifi.createMulticastLock(
                "hamish-casting",
            ).apply { setReferenceCounted(false) }
            multicastLock = lock
            if (!lock.isHeld) lock.acquire()
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun releaseMulticastLock(): Boolean {
        return try {
            val lock = multicastLock
            if (lock != null && lock.isHeld) lock.release()
            true
        } catch (_: Throwable) {
            false
        }
    }

    /**
     * معلومات ملف MediaStore لبثه إلى الشاشة الأخرى:
     * الحجم ونوع MIME من موفر المحتوى نفسه.
     */
    private fun mediaStoreInfo(call: MethodCall, result: MethodChannel.Result) {
        val uriText = call.argument<String>("uri")
        if (uriText.isNullOrEmpty()) {
            result.success(null)
            return
        }
        ioExecutor.execute {
            val reply: Map<String, Any?>? = try {
                val uri = Uri.parse(uriText)
                var size = -1L
                activity.contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.SIZE),
                    null,
                    null,
                    null,
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val index = cursor.getColumnIndex(OpenableColumns.SIZE)
                        if (index >= 0 && !cursor.isNull(index)) {
                            size = cursor.getLong(index)
                        }
                    }
                }
                if (size < 0) {
                    activity.contentResolver.openAssetFileDescriptor(
                        uri,
                        "r",
                    )?.use { descriptor -> size = descriptor.length }
                }
                if (size < 0) {
                    null
                } else {
                    mapOf(
                        "sizeBytes" to size,
                        "mimeType" to (
                            activity.contentResolver.getType(uri)
                                ?: "audio/mpeg"
                            ),
                    )
                }
            } catch (_: Throwable) {
                null
            }
            mainHandler.post { result.success(reply) }
        }
    }

    /**
     * قطعة بايتات من ملف MediaStore عند إزاحة، عبر واصف
     * ملف قابل للقفز إن أتاحه الموفر، وإلا تخطي في مجرى
     * الإدخال. به يبث المنزّل نطاقياً بلا نسخ ولا إذن جديد.
     */
    private fun readMediaStoreChunk(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val uriText = call.argument<String>("uri")
        val offset = (call.argument<Number>("offset"))?.toLong() ?: -1L
        val length = (call.argument<Number>("length"))?.toInt() ?: -1
        if (uriText.isNullOrEmpty() || offset < 0 || length <= 0 ||
            length > 1024 * 1024
        ) {
            result.success(null)
            return
        }
        ioExecutor.execute {
            val reply: ByteArray? = try {
                val uri = Uri.parse(uriText)
                val buffer = ByteArray(length)
                var read = 0
                val descriptor = activity.contentResolver
                    .openFileDescriptor(uri, "r")
                if (descriptor != null) {
                    descriptor.use { pfd ->
                        FileInputStream(pfd.fileDescriptor).use { stream ->
                            stream.channel.position(offset)
                            while (read < length) {
                                val count = stream.read(
                                    buffer,
                                    read,
                                    length - read,
                                )
                                if (count < 0) break
                                read += count
                            }
                        }
                    }
                } else {
                    activity.contentResolver.openInputStream(uri)?.use { stream ->
                        var skipped = 0L
                        while (skipped < offset) {
                            val count = stream.skip(offset - skipped)
                            if (count <= 0) break
                            skipped += count
                        }
                        while (read < length) {
                            val count = stream.read(buffer, read, length - read)
                            if (count < 0) break
                            read += count
                        }
                    }
                }
                when {
                    read <= 0 -> null
                    read == length -> buffer
                    else -> buffer.copyOf(read)
                }
            } catch (_: Throwable) {
                null
            }
            mainHandler.post { result.success(reply) }
        }
    }

    private fun audioManager(): AudioManager? =
        activity.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    private fun headphoneStatus(): Map<String, Any?> {
        val manager = audioManager()
            ?: return mapOf(
                "connected" to false,
                "name" to "",
                "kindLabel" to "",
                "volumeFraction" to null,
                "muted" to false,
                "note" to "تعذر قراءة مخرج الصوت الآن.",
            )
        val outputs = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        // أولوية المخرج الخارجي: بلوتوث ثم BLE ثم USB ثم سلكية.
        val priority = listOf(
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
            AudioDeviceInfo.TYPE_BLE_HEADSET,
            AudioDeviceInfo.TYPE_USB_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
        )
        val device = priority.firstNotNullOfOrNull { type ->
            outputs.firstOrNull { it.type == type }
        }
        val maxVolume = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        val volume = manager.getStreamVolume(AudioManager.STREAM_MUSIC)
        val kindLabel = when (device?.type) {
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP -> "سماعة بلوتوث"
            AudioDeviceInfo.TYPE_BLE_HEADSET -> "سماعة بلوتوث حديثة"
            AudioDeviceInfo.TYPE_USB_HEADSET -> "سماعة USB"
            AudioDeviceInfo.TYPE_WIRED_HEADSET -> "سماعة سلكية"
            else -> ""
        }
        return mapOf(
            "connected" to (device != null),
            "name" to deviceName(device),
            "kindLabel" to kindLabel,
            "volumeFraction" to if (maxVolume > 0) {
                volume.toDouble() / maxVolume.toDouble()
            } else {
                null
            },
            "muted" to (manager.isStreamMute(AudioManager.STREAM_MUSIC) ||
                volume == 0),
            // batteryPercent غائب عمداً: لا تعلنه سماعات بلوتوث
            // لتطبيق عادي، وبطاريتها في إعدادات النظام.
            "note" to if (device != null) {
                "الاقتران والتبديل وبطارية السماعة من إعدادات " +
                    "بلوتوث النظام، وأزرار سماعتك تتحكم بالتلاوة."
            } else {
                "الصوت على سماعة الهاتف الآن؛ صل سماعتك " +
                    "وتظهر هنا، والاقتران من إعدادات بلوتوث."
            },
        )
    }

    private fun deviceName(device: AudioDeviceInfo?): String {
        if (device == null) return ""
        val isBluetooth = device.type ==
            AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
            device.type == AudioDeviceInfo.TYPE_BLE_HEADSET
        // اسم بلوتوث من أندرويد 12 يحتاج BLUETOOTH_CONNECT،
        // وهو غير مطلوب هنا، فبلا منحه الاسم فارغ بصدق.
        if (isBluetooth && Build.VERSION.SDK_INT >=
            Build.VERSION_CODES.S &&
            activity.checkSelfPermission(
                Manifest.permission.BLUETOOTH_CONNECT,
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return ""
        }
        return try {
            device.productName?.toString()?.trim().orEmpty()
        } catch (_: Throwable) {
            ""
        }
    }

    private fun setMediaVolume(fraction: Double): Boolean {
        val manager = audioManager() ?: return false
        val maxVolume = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (maxVolume <= 0) return false
        val target = (fraction.coerceIn(0.0, 1.0) * maxVolume)
            .let { kotlin.math.round(it).toInt() }
            .coerceIn(0, maxVolume)
        manager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
        return true
    }

    private fun adjustMediaVolume(steps: Int): Boolean {
        val manager = audioManager() ?: return false
        val maxVolume = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (maxVolume <= 0) return false
        val current = manager.getStreamVolume(AudioManager.STREAM_MUSIC)
        val target = (current + steps).coerceIn(0, maxVolume)
        manager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
        return true
    }

    private fun openBluetoothSettings(): Boolean {
        return try {
            activity.startActivity(
                Intent(Settings.ACTION_BLUETOOTH_SETTINGS),
            )
            true
        } catch (_: Throwable) {
            false
        }
    }
}
