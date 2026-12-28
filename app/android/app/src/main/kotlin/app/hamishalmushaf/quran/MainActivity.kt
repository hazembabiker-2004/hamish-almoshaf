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
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.hardware.Sensor
import android.hardware.SensorManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import app.hamishalmushaf.quran.focus.FocusChannelHandler
import app.hamishalmushaf.quran.notifications.NotificationsPlugin
import app.hamishalmushaf.quran.widgets.AyahWidgetProvider
import app.hamishalmushaf.quran.widgets.DhikrWidgetProvider
import app.hamishalmushaf.quran.widgets.HamishWidgetData
import app.hamishalmushaf.quran.widgets.PrayerWidgetProvider
import app.hamishalmushaf.quran.widgets.QiblaWidgetProvider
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
 * نشاط «هامش المصحف» الوحيد، وفيه محرك الصوت والتنزيل الأصلي،
 * وتسجيل معالجات الشرائح المدمجة: التركيز الصارم، والإشعارات
 * المحلية، وكاتب بيانات ودجتات الشاشة الرئيسية وقسم فتحها.
 *
 * محركا الصوت والتنزيل في هذا الملف وحده كما كانا؛ والشرائح
 * الأخرى في حزمها (focus وnotifications وwidgets) يجمعها بناء
 * Gradle تلقائياً. تنبيه: أي بناء يدوي بلا Gradle يجمّع
 * MainActivity.kt وحده يجب أن يضم ملفات تلك الحزم الثلاث إلى
 * التجميع، وإلا فشل الربط.
 *
 * العقود مع Dart: قناتا أوامر وأحداث للمشغل وقناتا أوامر وأحداث
 * للتنزيل (lib/core/audio)، وقناة التركيز (lib/core/focus)،
 * وقناة الإشعارات (lib/core/notifications)، وقناة الأذونات
 * [PERMISSIONS_CHANNEL] (lib/features/settings/
 * permissions_platform.dart): فحص حالة الموقع التقريبي وحده
 * والتخزين العام وحساس الاتجاه فقط، وفتح صفحة التطبيق في
 * إعدادات النظام بضغط المستخدم؛ لا طلب إذن من هذه القناة
 * أبداً، وقناة الودجتات
 * [WIDGETS_CHANNEL] (lib/core/home_widgets): كتابة بيانات
 * الودجتات في SharedPreferences باسم hamish_widgets وبث تحديثها،
 * وقراءة قسم الفتح hamish_section من نقر ودجت وتمريره للهيكل.
 */
class MainActivity : FlutterActivity() {
    private val playerHandler = AudioPlayerHandler(this)
    private val downloadHandler = DownloadHandler(this)
    private var notificationsPlugin: NotificationsPlugin? = null
    private var widgetsChannel: MethodChannel? = null

    /** قسم فتح التطبيق من نقر ودجت، يستهلكه Dart مرة واحدة. */
    private var pendingSection: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, PLAYER_CHANNEL).setMethodCallHandler(playerHandler)
        EventChannel(messenger, PLAYER_EVENTS_CHANNEL)
            .setStreamHandler(playerHandler)
        MethodChannel(messenger, DOWNLOADS_CHANNEL)
            .setMethodCallHandler(downloadHandler)
        EventChannel(messenger, DOWNLOAD_EVENTS_CHANNEL)
            .setStreamHandler(downloadHandler)
        MethodChannel(messenger, FocusChannelHandler.CHANNEL)
            .setMethodCallHandler(FocusChannelHandler(this))
        notificationsPlugin = NotificationsPlugin.register(messenger, this)
        MethodChannel(messenger, PERMISSIONS_CHANNEL)
            .setMethodCallHandler(PermissionsChannelHandler(this))
        pendingSection = intent?.getStringExtra(HamishWidgetData.EXTRA_SECTION)
        widgetsChannel = MethodChannel(messenger, WIDGETS_CHANNEL).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "writeWidgetData" -> writeWidgetData(call, result)
                    "getInitialSection" -> {
                        val section = pendingSection
                        pendingSection = null
                        result.success(section)
                    }
                    else -> result.notImplemented()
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
     * ثم يبث APPWIDGET_UPDATE لمعرفات الودجتات الستة الموجودة
     * فعلاً على الشاشة. القيمة الفارغة تحذف مفتاحها فلا تعرض
     * بيانات قديمة أو نموذجية مزيفة.
     */
    private fun writeWidgetData(call: MethodCall, result: MethodChannel.Result) {
        val values = call.argument<Map<*, *>>("values")
        if (values == null) {
            result.error("bad_args", "writeWidgetData يحتاج خريطة values", null)
            return
        }
        val editor = HamishWidgetData.prefs(this).edit()
        for ((rawKey, value) in values) {
            val key = rawKey as? String ?: continue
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
        editor.putLong("updated_at_epoch_millis", System.currentTimeMillis())
        editor.apply()
        result.success(broadcastWidgetUpdate())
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
        if (!downloadHandler.onPermissionResult(requestCode, grantResults)) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!downloadHandler.onActivityResult(requestCode, resultCode)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        playerHandler.release()
        downloadHandler.shutdown()
        super.onDestroy()
    }

    companion object {
        const val PLAYER_CHANNEL = "app.hamishalmushaf.quran/audio"
        const val PLAYER_EVENTS_CHANNEL = "app.hamishalmushaf.quran/audio_events"
        const val DOWNLOADS_CHANNEL = "app.hamishalmushaf.quran/downloads"
        const val DOWNLOAD_EVENTS_CHANNEL =
            "app.hamishalmushaf.quran/download_events"
        const val WIDGETS_CHANNEL = "app.hamishalmushaf.quran/widgets"
        const val PERMISSIONS_CHANNEL =
            "app.hamishalmushaf.quran/permissions"

        /** مقدمو الودجتات الستة لبث تحديثهم بعد كتابة بياناتهم. */
        private val WIDGET_PROVIDERS = listOf(
            PrayerWidgetProvider::class.java,
            WirdWidgetProvider::class.java,
            DhikrWidgetProvider::class.java,
            RecitationWidgetProvider::class.java,
            AyahWidgetProvider::class.java,
            QiblaWidgetProvider::class.java,
        )
    }
}

/**
 * مشغل MediaPlayer واحد: رابط مباشر أو ملف محلي أو عنصر مكتبة
 * وسائط، مع موضع ومدة دوريين وسرعة وتركيز صوتي وقفل يقظة حتى
 * يستمر الصوت والشاشة مطفأة ما دام التطبيق حياً.
 *
 * مقطع الآية الحي (clipStartMs/clipEndMs في load) يقفز لبداية
 * الآية داخل ملف السورة الكامل عند الجاهزية قبل أي صوت، ويقف
 * عند نهايتها مرسلاً انتهاء المقطع ومهيئاً موضعه عند البداية
 * للتكرار، فلا يتسرب الصوت للآية التالية. archive.org يخدم
 * القفز بطلبات Range فيبث المقطع بلا تنزيل السورة.
 *
 * لا خدمة مقدمة ولا إشعار وسائط في هذه الشريحة؛ إن قتل النظام
 * العملية في الخلفية توقف الصوت، وإضافة خدمة الوسائط خطوة لاحقة
 * موثقة لا تغيّر عقد Dart.
 */
private class AudioPlayerHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var player: MediaPlayer? = null
    private var prepared = false
    private var pendingPlay = false
    private var status = STATUS_IDLE
    private var durationMs = 0
    private var speed = 1f
    private var resumeOnFocusGain = false
    private var tickerRunning = false

    // قص الآية الحية بمواضع مطلقة داخل ملف السورة، أو null
    // لتشغيل الملف كله. يضبطان معاً في load ويمسحان معه.
    private var clipStartMs: Int? = null
    private var clipEndMs: Int? = null
    private var seekingToClipStart = false

    private val audioManager: AudioManager
        get() = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                resumeOnFocusGain = false
                pauseInternal()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                if (status == STATUS_PLAYING) {
                    resumeOnFocusGain = true
                    pauseInternal()
                }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (resumeOnFocusGain) {
                    resumeOnFocusGain = false
                    startInternal()
                }
            }
        }
    }

    private val focusRequest: AudioFocusRequest by lazy {
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
            .setAudioAttributes(audioAttributes())
            .setOnAudioFocusChangeListener(focusListener, mainHandler)
            .build()
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (status != STATUS_PLAYING) {
                tickerRunning = false
                return
            }
            // نهاية القص تفرض هنا قبل إرسال الحالة: يوقف الصوت
            // عند آخر الآية ويرجع موضعه لبدايتها جاهزاً للتكرار،
            // ويرسل انتهاء المقطع كما ينتهي ملف كامل.
            val endMs = clipEndMs
            if (endMs != null && currentPositionMs() >= endMs) {
                completeClip()
                return
            }
            sendState(STATUS_PLAYING)
            mainHandler.postDelayed(this, nextTickMs())
        }
    }

    // نبضة أقرب كلما اقتربت نهاية القص، مقسومة على السرعة،
    // فلا يتجاوز الصوت نهاية الآية إلا بعشرات الميلي ثانية.
    private fun nextTickMs(): Long {
        val endMs = clipEndMs ?: return TICK_MS
        val remainingMs = endMs - currentPositionMs()
        if (remainingMs <= 0) return MIN_TICK_MS
        return (remainingMs / speed).toLong().coerceIn(MIN_TICK_MS, TICK_MS)
    }

    private fun completeClip() {
        val endMs = clipEndMs ?: return
        stopTicker()
        pendingPlay = false
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) {
                    mediaPlayer.pause()
                }
                // الرجوع لبداية الآية وهي متوقفة: الاستئناف أو
                // التكرار يبدأ منها فوراً بلا قفز ظاهر.
                mediaPlayer.seekTo(clipStartMs ?: 0)
            } catch (ignored: IllegalStateException) {
                // حالة انتقالية؛ خدمة Dart تقفز للبداية عند
                // الاستئناف على أي حال.
            }
        }
        status = STATUS_COMPLETED
        eventSink?.success(
            mapOf(
                "type" to "completed",
                "positionMs" to endMs,
                "durationMs" to durationMs,
            ),
        )
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        sendState(status)
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> load(call, result)
            "play" -> play(result)
            "pause" -> {
                resumeOnFocusGain = false
                pauseInternal()
                result.success(null)
            }
            "stop" -> {
                stopInternal()
                result.success(null)
            }
            "seek" -> seek(call, result)
            "setSpeed" -> setSpeed(call, result)
            "dispose" -> {
                releasePlayer()
                status = STATUS_IDLE
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun audioAttributes(): AudioAttributes {
        return AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }

    private fun load(call: MethodCall, result: MethodChannel.Result) {
        val kind = call.argument<String>("kind") ?: "remote"
        val uri = call.argument<String>("uri")
        if (uri.isNullOrBlank()) {
            result.error("playback_failed", null, null)
            return
        }
        releasePlayer()
        prepared = false
        pendingPlay = false
        durationMs = 0
        // قص غير صالح (نصف قص أو نهاية قبل بداية) يعامل كلا قص
        // هنا، وخدمة Dart ترفضه أصلاً قبل التحميل.
        val requestedStart = call.argument<Number>("clipStartMs")?.toInt()
        val requestedEnd = call.argument<Number>("clipEndMs")?.toInt()
        if (requestedStart != null && requestedEnd != null &&
            requestedStart >= 0 && requestedEnd > requestedStart
        ) {
            clipStartMs = requestedStart
            clipEndMs = requestedEnd
        } else {
            clipStartMs = null
            clipEndMs = null
        }
        seekingToClipStart = false
        status = STATUS_LOADING
        val mediaPlayer = MediaPlayer()
        player = mediaPlayer
        try {
            mediaPlayer.setAudioAttributes(audioAttributes())
            mediaPlayer.setWakeMode(activity, PowerManager.PARTIAL_WAKE_LOCK)
            when (kind) {
                "localFile" -> FileInputStream(File(uri)).use { input ->
                    mediaPlayer.setDataSource(input.fd)
                }
                else -> {
                    // ترويسات المصدر عند حاجته إليها، مثل Referer
                    // الذي يشترطه IslamWeb وإلا ردّ صفحة لا صوتاً.
                    val headers = call.argument<Map<String, String>>("headers")
                    if (headers.isNullOrEmpty()) {
                        mediaPlayer.setDataSource(activity, Uri.parse(uri))
                    } else {
                        mediaPlayer.setDataSource(activity, Uri.parse(uri), headers)
                    }
                }
            }
            mediaPlayer.setOnSeekCompleteListener { seeked ->
                if (player !== seeked || !seekingToClipStart) {
                    return@setOnSeekCompleteListener
                }
                seekingToClipStart = false
                if (pendingPlay) {
                    pendingPlay = false
                    startInternal()
                } else if (status != STATUS_PLAYING) {
                    status = STATUS_PAUSED
                    sendState(STATUS_PAUSED)
                }
            }
            mediaPlayer.setOnPreparedListener { ready ->
                if (player !== ready) return@setOnPreparedListener
                prepared = true
                durationMs = ready.duration.coerceAtLeast(0)
                applySpeed(ready)
                val startMs = clipStartMs
                if (startMs != null && startMs > 0) {
                    // القفز لبداية الآية قبل أي صوت، والبدء ينتظر
                    // اكتمال القفز فلا يسمع أول السورة لحظة.
                    seekingToClipStart = true
                    try {
                        ready.seekTo(startMs)
                    } catch (ignored: IllegalStateException) {
                        seekingToClipStart = false
                        if (pendingPlay) {
                            pendingPlay = false
                            startInternal()
                        } else {
                            status = STATUS_PAUSED
                            sendState(STATUS_PAUSED)
                        }
                    }
                } else if (pendingPlay) {
                    pendingPlay = false
                    startInternal()
                } else {
                    status = STATUS_PAUSED
                    sendState(STATUS_PAUSED)
                }
            }
            mediaPlayer.setOnCompletionListener { done ->
                if (player !== done) return@setOnCompletionListener
                stopTicker()
                status = STATUS_COMPLETED
                eventSink?.success(
                    mapOf(
                        "type" to "completed",
                        "positionMs" to (clipEndMs ?: durationMs),
                        "durationMs" to durationMs,
                    ),
                )
            }
            mediaPlayer.setOnErrorListener { failed, _, _ ->
                if (player === failed) {
                    stopTicker()
                    status = STATUS_ERROR
                    eventSink?.success(
                        mapOf("type" to "error", "code" to "playback_failed"),
                    )
                }
                true
            }
            mediaPlayer.setOnInfoListener { infoPlayer, what, _ ->
                if (player === infoPlayer) {
                    when (what) {
                        MediaPlayer.MEDIA_INFO_BUFFERING_START -> {
                            if (status == STATUS_PLAYING) {
                                sendState(STATUS_LOADING)
                            }
                        }
                        MediaPlayer.MEDIA_INFO_BUFFERING_END -> {
                            if (status == STATUS_PLAYING) {
                                sendState(STATUS_PLAYING)
                            }
                        }
                    }
                }
                false
            }
            mediaPlayer.prepareAsync()
            sendState(STATUS_LOADING)
            result.success(null)
        } catch (error: Exception) {
            releasePlayer()
            status = STATUS_ERROR
            result.error("playback_failed", null, null)
        }
    }

    private fun play(result: MethodChannel.Result) {
        val mediaPlayer = player
        if (mediaPlayer == null) {
            result.error("no_track", null, null)
            return
        }
        if (prepared && !seekingToClipStart) {
            startInternal()
        } else {
            // التحميل جارٍ أو القفز لبداية الآية لم يكتمل: يبدأ
            // الصوت فور الجاهزية من بداية المقطع لا قبلها.
            pendingPlay = true
            status = STATUS_LOADING
            sendState(STATUS_LOADING)
        }
        result.success(null)
    }

    private fun startInternal() {
        val mediaPlayer = player ?: return
        if (!prepared) {
            pendingPlay = true
            return
        }
        // طلب التركيز الصوتي؛ إن رفضه النظام يبدأ الصوت على أي حال
        // لأن المستخدم ضغط التشغيل صراحة.
        audioManager.requestAudioFocus(focusRequest)
        try {
            mediaPlayer.start()
        } catch (error: IllegalStateException) {
            status = STATUS_ERROR
            eventSink?.success(mapOf("type" to "error", "code" to "playback_failed"))
            return
        }
        status = STATUS_PLAYING
        sendState(STATUS_PLAYING)
        startTicker()
    }

    private fun pauseInternal() {
        pendingPlay = false
        stopTicker()
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) {
                    mediaPlayer.pause()
                }
            } catch (ignored: IllegalStateException) {
                // حالة انتقالية في المشغل؛ الحالة المرسلة تكفي.
            }
            status = STATUS_PAUSED
            sendState(STATUS_PAUSED)
        }
    }

    private fun stopInternal() {
        resumeOnFocusGain = false
        pendingPlay = false
        stopTicker()
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) {
                    mediaPlayer.pause()
                }
                mediaPlayer.seekTo(clipStartMs ?: 0)
            } catch (ignored: IllegalStateException) {
                // يبقى المقطع محمّلاً ويعاد تحميله عند التشغيل التالي.
            }
        }
        status = STATUS_IDLE
        eventSink?.success(
            mapOf(
                "type" to "state",
                "status" to STATUS_IDLE,
                "positionMs" to (clipStartMs ?: 0),
                "durationMs" to durationMs,
            ),
        )
    }

    private fun seek(call: MethodCall, result: MethodChannel.Result) {
        // النقل داخل حدود القص إن وجد، فلا يقفز خارج الآية.
        var targetMs = (call.argument<Number>("positionMs")?.toInt() ?: 0)
            .coerceAtLeast(0)
        val startMs = clipStartMs
        val endMs = clipEndMs
        if (startMs != null && endMs != null) {
            targetMs = targetMs.coerceIn(startMs, endMs)
        }
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                mediaPlayer.seekTo(targetMs)
            } catch (ignored: IllegalStateException) {
                // موضع خارج حالة صالحة؛ يرسل الموضع الحالي بدلاً منه.
            }
        }
        sendState(if (status == STATUS_IDLE) STATUS_PAUSED else status)
        result.success(null)
    }

    private fun setSpeed(call: MethodCall, result: MethodChannel.Result) {
        val requested = call.argument<Number>("speed")?.toFloat() ?: 1f
        speed = requested.coerceIn(MIN_SPEED, MAX_SPEED)
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            applySpeed(mediaPlayer)
        }
        result.success(null)
    }

    private fun applySpeed(mediaPlayer: MediaPlayer) {
        try {
            val wasPlaying = mediaPlayer.isPlaying
            mediaPlayer.playbackParams = mediaPlayer.playbackParams.setSpeed(speed)
            // بعض إصدارات Android تستأنف الصوت عند ضبط السرعة وهو
            // متوقف مؤقتاً؛ يعاد الإيقاف فوراً إن حدث ذلك.
            if (!wasPlaying && mediaPlayer.isPlaying) {
                mediaPlayer.pause()
            }
        } catch (ignored: IllegalStateException) {
            // تطبق السرعة عند التحميل التالي للمقطع.
        }
    }

    private fun currentPositionMs(): Int {
        val mediaPlayer = player ?: return 0
        if (!prepared) return 0
        return try {
            mediaPlayer.currentPosition.coerceAtLeast(0)
        } catch (ignored: IllegalStateException) {
            0
        }
    }

    private fun sendState(stateStatus: String) {
        eventSink?.success(
            mapOf(
                "type" to "state",
                "status" to stateStatus,
                "positionMs" to currentPositionMs(),
                "durationMs" to durationMs,
            ),
        )
    }

    private fun startTicker() {
        if (!tickerRunning) {
            tickerRunning = true
            mainHandler.postDelayed(ticker, TICK_MS)
        }
    }

    private fun stopTicker() {
        tickerRunning = false
        mainHandler.removeCallbacks(ticker)
    }

    private fun releasePlayer() {
        stopTicker()
        pendingPlay = false
        prepared = false
        seekingToClipStart = false
        val mediaPlayer = player
        player = null
        if (mediaPlayer != null) {
            try {
                mediaPlayer.reset()
            } catch (ignored: Exception) {
                // التحرير بعده يكفي.
            }
            mediaPlayer.release()
        }
    }

    fun release() {
        releasePlayer()
        audioManager.abandonAudioFocusRequest(focusRequest)
        eventSink = null
    }

    companion object {
        private const val STATUS_IDLE = "idle"
        private const val STATUS_LOADING = "loading"
        private const val STATUS_PLAYING = "playing"
        private const val STATUS_PAUSED = "paused"
        private const val STATUS_COMPLETED = "completed"
        private const val STATUS_ERROR = "error"
        private const val TICK_MS = 250L
        private const val MIN_TICK_MS = 20L
        private const val MIN_SPEED = 0.5f
        private const val MAX_SPEED = 2f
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
        val downloadId = call.argument<String>("downloadId") ?: ""
        val url = call.argument<String>("url") ?: ""
        val fileName = call.argument<String>("fileName") ?: ""
        val title = call.argument<String>("title")
        val artist = call.argument<String>("artist")
        if (downloadId.isBlank() || url.isBlank() || fileName.isBlank()) {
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
            executor.execute { runDownload(task, url, title, artist) }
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

    private fun runDownload(
        task: DownloadTask,
        url: String,
        title: String?,
        artist: String?,
    ) {
        var mediaStoreUri: Uri? = null
        var legacyPartFile: File? = null
        try {
            val connection = openConnection(task, url)
            val totalBytes = connection.contentLengthLong
            val input = connection.inputStream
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
            input.close()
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
            sendProgress(task, received, totalBytes, "completed", fileMap)
            replySuccess(task, fileMap)
        } catch (cancelled: DownloadCancelled) {
            cleanupPartial(mediaStoreUri, legacyPartFile)
            sendProgress(task, task.receivedBytes, task.totalBytes, "cancelled", null)
            replyError(task, "cancelled")
        } catch (error: Exception) {
            cleanupPartial(mediaStoreUri, legacyPartFile)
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

    private fun openConnection(task: DownloadTask, url: String): HttpURLConnection {
        var current = url
        repeat(MAX_REDIRECTS + 1) {
            val connection = URL(current).openConnection() as HttpURLConnection
            task.connection = connection
            connection.connectTimeout = CONNECT_TIMEOUT_MS
            connection.readTimeout = READ_TIMEOUT_MS
            connection.instanceFollowRedirects = false
            connection.setRequestProperty("User-Agent", USER_AGENT)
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
 * - الموقع التقريبي الاختياري: ACCESS_COARSE_LOCATION وحده
 *   المعلن في المانيفست، ولا موقع دقيق في التطبيق أبداً.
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
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getPermissionStatus" -> result.success(permissionStatuses())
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
            "coarseLocation" to coarseLocationStatus(),
            "publicStorage" to publicStorageStatus(),
            "orientationSensor" to orientationSensorStatus(),
            "sdkInt" to Build.VERSION.SDK_INT,
        )
    }

    private fun status(state: String, detail: String): Map<String, String> {
        return mapOf("state" to state, "detail" to detail)
    }

    private fun hasPermission(permission: String): Boolean {
        return activity.checkSelfPermission(permission) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun coarseLocationStatus(): Map<String, String> {
        val granted = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        return if (granted) {
            status(
                "granted",
                "الموقع التقريبي وحده ممنوح الآن لمدينة المواقيت " +
                    "والقبلة على هاتفك، ولا موقع دقيق في التطبيق أبداً.",
            )
        } else {
            status(
                "denied",
                "الموقع التقريبي الاختياري وحده غير ممنوح الآن، " +
                    "ولا موقع دقيق في التطبيق أبداً؛ اختر مدينتك " +
                    "بنفسك ويعمل كل شيء.",
            )
        }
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
                            "غير ممنوح الآن، ويُطلب عند الحاجة فقط."),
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
                            "غير ممنوح الآن، ويُطلب عند الحاجة فقط."),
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
                            "يُطلب عند التنزيل فقط.",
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
        val KNOWN_PERMISSIONS = setOf(
            "coarseLocation",
            "publicStorage",
            "orientationSensor",
        )
    }
}
