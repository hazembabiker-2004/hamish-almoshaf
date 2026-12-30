package app.hamishalmushaf.quran.audio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaDataSource
import android.media.MediaPlayer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import app.hamishalmushaf.quran.widgets.WidgetPlayerBridge
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.io.FileInputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * مشغل «هامش المصحف» الواحد، يعيش في عملية التطبيق لا في
 * نشاطه: تشغيل أي قارئ أو شيخ تعلّم تلاوة يبدأه، وخدمته
 * الأمامية [AudioPlaybackService] بإشعار التحكم تبقيه يعمل
 * داخل التطبيق وفي الخلفية وبعد الخروج منه وإغلاق واجهته.
 * حالة واحدة فقط: ما في الإشعار هو ما في الشاشات، وانتقال
 * التالي والسابق من الإشعار أو السماعة يصل Dart في حدث حالة
 * يحمل المقطع الجديد فتتبناه الخدمة ولا تنفصل الحالتان.
 *
 * القائمة عند الأصلي: قائمة كاملة إن أعطتها Dart، أو جارا
 * الحالي (السابق والتالي) محلولين مسبقاً ومرسلين قبل الحاجة،
 * فينتقل الأصلي وحده عند انتهاء المقطع ومن أزرار الإشعار
 * ولو ماتت واجهة التطبيق. بلا مقطع معروف لزر أرسل طلب تحكم
 * إلى Dart لتحله من رد ندائها أو سجلها.
 *
 * مقطع الآية الحي (clipStartMs/clipEndMs) لشيوخ تعلّم التلاوة
 * الثلاثة: يقفز لبداية الآية داخل ملف السورة الكامل قبل أي
 * صوت ويقف عند نهايتها. القفز في ملف سورة ضخم على archive.org
 * كان يعلق أحياناً بلا اكتمال فيبقى التحميل أبداً؛ هنا قفز
 * لأقرب موضع دقيق ومهلة تعيد القفز مرة ثم تبدأ إن بلغ
 * الموضع بداية الآية أو تخطئ بصدق، وإعادة تحميل واحدة عند
 * خطأ أو مهلة تجهيز، فلا تعليق صامت أبداً. آية بعد آية من
 * الملف نفسه لا تعيد تجهيزه؛ المشغل الجاهز يقفز وحده
 * لبداية المقطع الجديد فتتصل المتابعة. الإيقاف الكامل
 * يغلق المشغل وإشعاره وجلسته معاً في كل مكان.
 */
internal object AudioEngine {

    const val STATUS_IDLE = "idle"
    const val STATUS_LOADING = "loading"
    const val STATUS_PLAYING = "playing"
    const val STATUS_PAUSED = "paused"
    const val STATUS_COMPLETED = "completed"
    const val STATUS_ERROR = "error"

    /** مقطع واحد كما يعبر القناة وكما تحفظه القائمة. */
    data class Track(
        val id: String,
        val kind: String,
        val uri: String,
        val title: String,
        val reciterName: String?,
        val reciterId: String?,
        val reciterPhotoAsset: String?,
        val surahNumber: Int?,
        val surahName: String?,
        val ayahNumber: Int?,
        val headers: Map<String, String>,
        val clipStartMs: Int?,
        val clipEndMs: Int?,
        val skipId3: Boolean = false,
    ) {
        val hasClip: Boolean
            get() = clipStartMs != null && clipEndMs != null &&
                clipEndMs > clipStartMs

        fun toMap(): Map<String, Any?> = mapOf(
            "id" to id,
            "kind" to kind,
            "uri" to uri,
            "title" to title,
            "reciterName" to reciterName,
            "reciterId" to reciterId,
            "reciterPhotoAsset" to reciterPhotoAsset,
            "surahNumber" to surahNumber,
            "surahName" to surahName,
            "ayahNumber" to ayahNumber,
            "headers" to headers,
            "clipStartMs" to clipStartMs,
            "clipEndMs" to clipEndMs,
            "skipId3" to skipId3,
        )

        companion object {
            fun fromMap(raw: Map<*, *>?): Track? {
                if (raw == null) return null
                val id = raw["id"] as? String ?: return null
                val uri = raw["uri"] as? String ?: return null
                if (id.isBlank() || uri.isBlank()) return null
                val start = (raw["clipStartMs"] as? Number)?.toInt()
                val end = (raw["clipEndMs"] as? Number)?.toInt()
                val validClip = start != null && end != null &&
                    start >= 0 && end > start
                @Suppress("UNCHECKED_CAST")
                val headers = (raw["headers"] as? Map<String, String>)
                    ?: emptyMap()
                return Track(
                    id = id,
                    kind = raw["kind"] as? String ?: "remote",
                    uri = uri,
                    title = raw["title"] as? String ?: "",
                    reciterName = raw["reciterName"] as? String,
                    reciterId = raw["reciterId"] as? String,
                    reciterPhotoAsset = raw["reciterPhotoAsset"] as? String,
                    surahNumber = (raw["surahNumber"] as? Number)?.toInt(),
                    surahName = raw["surahName"] as? String,
                    ayahNumber = (raw["ayahNumber"] as? Number)?.toInt(),
                    headers = headers,
                    clipStartMs = if (validClip) start else null,
                    clipEndMs = if (validClip) end else null,
                    skipId3 = raw["skipId3"] == true,
                )
            }
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var eventSink: EventChannel.EventSink? = null

    /** تسجله الخدمة الأمامية لتحديث إشعارها وجلستها. */
    var stateListener: (() -> Unit)? = null

    private var player: MediaPlayer? = null
    private var skippingSource: Id3SkippingDataSource? = null
    private var prepared = false
    private var pendingPlay = false
    private var status = STATUS_IDLE
    private var durationMs = 0
    private var speed = 1f
    private var resumeOnFocusGain = false
    private var tickerRunning = false
    private var seeking = false
    private var seekTargetMs = 0
    private var seekRetried = false
    private var buffering = false
    private var loadedSourceKey: String? = null
    private var pendingSeekMs: Int? = null
    private var lastServiceRefreshAtMillis = 0L
    private var loadAttempt = 0
    private var generation = 0
    private var bufferedPercent = 0
    private var prematureCompletionResumes = 0
    private var pendingRestorePositionMs: Int? = null
    private var lastPersistedAtMillis = 0L
    private var restoredFromStore = false

    private var queue: List<Track> = emptyList()
    private var queueIndex = -1

    val currentTrack: Track?
        get() = queue.getOrNull(queueIndex)

    val currentStatus: String
        get() = status

    val hasNext: Boolean
        get() = queueIndex >= 0 && queueIndex + 1 < queue.size

    val hasPrevious: Boolean
        get() = queueIndex > 0

    /** موضع داخل المقطع وحده (داخل الآية لمقطع مقصوص). */
    val relativePositionMs: Int
        get() {
            val track = currentTrack
            val absolute = currentPositionMs()
            if (track == null || !track.hasClip) return absolute
            return (absolute - (track.clipStartMs ?: 0))
                .coerceIn(0, relativeDurationMs)
        }

    /** مدة المقطع وحده (طول الآية لمقطع مقصوص). */
    val relativeDurationMs: Int
        get() {
            val track = currentTrack
            if (track != null && track.hasClip) {
                return (track.clipEndMs ?: 0) - (track.clipStartMs ?: 0)
            }
            return durationMs
        }

    val currentSpeed: Float
        get() = speed

    val isBuffering: Boolean
        get() = buffering && status == STATUS_PLAYING

    val queueIndexValue: Int
        get() = queueIndex

    val queueLength: Int
        get() = queue.size

    /** موضع التحميل داخل المقطع وحده، من نسبة MediaPlayer. */
    val relativeBufferedPositionMs: Int
        get() = (relativeDurationMs.toLong() * bufferedPercent / 100L)
            .toInt().coerceIn(0, relativeDurationMs)

    private val audioManager: AudioManager?
        get() = appContext?.getSystemService(Context.AUDIO_SERVICE)
            as? AudioManager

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

    /** نزع السماعة يوقف الصوت مؤقتاً فلا يفاجئ من حوله. */
    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY &&
                status == STATUS_PLAYING
            ) {
                resumeOnFocusGain = false
                pauseInternal()
            }
        }
    }
    private var noisyRegistered = false

    fun init(context: Context) {
        appContext = context.applicationContext
        restoreIfNeeded()
        if (!noisyRegistered) {
            try {
                appContext?.registerReceiver(
                    noisyReceiver,
                    IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY),
                )
                noisyRegistered = true
            } catch (_: RuntimeException) {
                // بلا مستقبل سماعة يبقى التشغيل كما هو.
            }
        }
    }

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null) {
            sendState(status)
        }
    }

    /**
     * استعادة آخر تلاوة بعد موت العملية، موقوفة عند موضعها،
     * ليعمل الودجت وشاشة القفل بلا فتح الواجهة. لا صوت يبدأ
     * وحده أبداً؛ التشغيل بضغط المستخدم وحده.
     */
    fun restoreIfNeeded(): Boolean {
        if (currentTrack != null || restoredFromStore) {
            return currentTrack != null
        }
        val context = appContext ?: return false
        val restored = AudioSessionStore.load(context) ?: return false
        restoredFromStore = true
        queue = restored.queue
        queueIndex = restored.index
        speed = restored.speed
        pendingRestorePositionMs = restored.relativePositionMs
        // الاستعادة وحدها لا تبدأ خدمة أمامية ولا إشعاراً؛
        // يظهران عند ضغط التشغيل وحده، والحالة تصل الشاشات.
        loadCurrent(autoplay = false, startService = false)
        return true
    }

    private fun persistSession(force: Boolean = false) {
        val context = appContext ?: return
        val now = System.currentTimeMillis()
        if (!force && now - lastPersistedAtMillis < PERSIST_INTERVAL_MS) return
        if (currentTrack == null) return
        lastPersistedAtMillis = now
        AudioSessionStore.save(
            context,
            queue,
            queueIndex,
            relativePositionMs,
            speed,
        )
        appContext?.let { WidgetPlayerBridge.publish(it) }
    }

    private fun audioAttributes(): AudioAttributes =
        AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

    private fun ensureService() {
        val context = appContext ?: return
        try {
            AudioPlaybackService.start(context)
        } catch (_: RuntimeException) {
            // قيد إطلاق خلفي نادر؛ الصوت داخل التطبيق يعمل،
            // والخدمة تبدأ عند أول تشغيل من الواجهة.
        }
    }

    /** يحمّل مقطعاً وحده قائمة من واحد، بلا بدء صوت وحده. */
    fun load(track: Track) {
        queue = listOf(track)
        queueIndex = 0
        loadCurrent(autoplay = false)
    }

    /** قائمة كاملة يعرفها الأصلي، يحمّل مقطع [index] منها. */
    fun setQueue(tracks: List<Track>, index: Int, autoplay: Boolean) {
        if (tracks.isEmpty()) return
        queue = tracks
        queueIndex = index.coerceIn(0, tracks.size - 1)
        loadCurrent(autoplay = autoplay)
    }

    /**
     * جارا الحالي وحدهما حول [currentId] بلا مقاطعة ما يعمل:
     * تصير القائمة [السابق؟، الحالي، التالي؟] فيعمل زرا
     * الإشعار وانتقال الانتهاء ولو أغلق التطبيق بعدها.
     */
    fun setQueueContext(currentId: String, previous: Track?, next: Track?) {
        val current = currentTrack ?: return
        if (current.id != currentId) return
        val rebuilt = mutableListOf<Track>()
        if (previous != null && previous.id != current.id) {
            rebuilt.add(previous)
        }
        val newIndex = rebuilt.size
        rebuilt.add(current)
        if (next != null && next.id != current.id) {
            rebuilt.add(next)
        }
        queue = rebuilt
        queueIndex = newIndex
        sendState(status)
        notifyState()
    }

    fun play(): Boolean {
        if (currentTrack == null) return false
        ensureService()
        if (status == STATUS_ERROR) {
            // مشغل أخطأ لا يستأنف؛ يعاد تحميل مقطعه من أوله.
            loadCurrent(autoplay = true)
            return true
        }
        if (status == STATUS_COMPLETED) {
            // إعادة من أول المقطع: ينتظر اكتمال القفز قبل أي
            // صوت، فلا يسمع آخر الآية لحظة ولا تنهيها النبضة
            // فوراً لأن موضعها ما زال عند نهايتها.
            pendingPlay = true
            status = STATUS_LOADING
            beginSeek(currentTrack?.clipStartMs ?: 0)
            sendState(STATUS_LOADING)
            notifyState()
            return true
        }
        if (prepared && !seeking) {
            startInternal()
        } else {
            pendingPlay = true
            status = STATUS_LOADING
            if (!prepared) {
                mainHandler.removeCallbacks(prepareWatchdog)
                mainHandler.postDelayed(prepareWatchdog, PREPARE_TIMEOUT_MS)
            }
            sendState(STATUS_LOADING)
            notifyState()
        }
        return true
    }

    fun pause() {
        resumeOnFocusGain = false
        pauseInternal()
    }

    /**
     * إيقاف كامل يغلق المشغل في كل مكان معاً: الشاشات وإشعار
     * التحكم وشاشة القفل والجلسة المحفوظة والودجت، فلا يبقى
     * مشغل ظاهر في الإشعار ومخفي في التطبيق ولا العكس.
     */
    fun stop() {
        closeInternal()
    }

    /** إغلاق من الإشعار أو جلسة الوسائط: الإيقاف الكامل نفسه. */
    fun close() {
        closeInternal()
    }

    private fun closeInternal() {
        resumeOnFocusGain = false
        pendingPlay = false
        pendingSeekMs = null
        pendingRestorePositionMs = null
        buffering = false
        stopTicker()
        appContext?.let {
            AudioSessionStore.clear(it)
            WidgetPlayerBridge.clear(it)
        }
        queue = emptyList()
        queueIndex = -1
        loadedSourceKey = null
        releasePlayer()
        status = STATUS_IDLE
        sendState(STATUS_IDLE)
        appContext?.let { AudioPlaybackService.stop(it) }
    }

    fun seekAbsolute(positionMs: Int) {
        val track = currentTrack ?: return
        var target = positionMs.coerceAtLeast(0)
        if (track.hasClip) {
            target = target.coerceIn(track.clipStartMs ?: 0, track.clipEndMs ?: target)
        }
        if (status == STATUS_COMPLETED || status == STATUS_IDLE) {
            status = STATUS_PAUSED
        }
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            beginSeek(target)
        } else {
            // نقل أثناء التحميل لا يضيع: يطبق فور جاهزية الملف
            // بدل بداية المقطع، وموضعه هو المبلغ حتى يطبق.
            pendingSeekMs = target
        }
        sendState(status)
        notifyState()
        persistSession(force = true)
    }

    /**
     * قفز داخل الملف الحالي ينتظر اكتماله قبل بدء معلق،
     * بمهلة تعيده مرة ثم تحسم بصدق. مقطع آية يقفز لأقرب
     * موضع دقيق لا إطار متزامن بعيد، فلا تبدأ الآية من
     * آخر سابقتها ولا يفوت أولها ويسبق التظليل أو يتأخر.
     */
    private fun beginSeek(targetMs: Int) {
        val mediaPlayer = player ?: return
        seeking = true
        seekTargetMs = targetMs
        seekRetried = false
        // قفز أثناء التشغيل إلى موضع غير مخزن قد ينتظر بيانات
        // الشبكة ثواني طويلة في ملف ثقيل؛ علم التجهيز يجعل
        // الشاشات والإشعار وشاشة القفل تقول «جارٍ التجهيز»
        // بدل «يُشغَّل الآن» بصمت، ويوقف استكمال التظليل حتى
        // يكتمل القفز. يمسحه finishSeek عند الحسم، وفي حالتي
        // التحميل والإيقاف لا يظهر أصلاً فلا يغير معناهما.
        buffering = true
        try {
            val mode = if (currentTrack?.hasClip == true) {
                MediaPlayer.SEEK_CLOSEST
            } else {
                MediaPlayer.SEEK_CLOSEST_SYNC
            }
            mediaPlayer.seekTo(targetMs.toLong(), mode)
            mainHandler.removeCallbacks(seekWatchdog)
            mainHandler.postDelayed(seekWatchdog, SEEK_TIMEOUT_MS)
        } catch (_: IllegalStateException) {
            seeking = false
            finishSeek()
        }
    }

    /** اكتمل القفز أو حسم: بدء معلق، أو بقاء حالة الصوت كما هي. */
    private fun finishSeek() {
        // حسم القفز ينتهي انتظاره؛ إن بقيت البيانات ناقصة
        // أعاد MediaPlayer علم التجهيز بحدثه الخاص فوراً.
        buffering = false
        if (pendingPlay) {
            pendingPlay = false
            startInternal()
        } else if (status == STATUS_PLAYING) {
            sendState(STATUS_PLAYING)
            notifyState()
        } else {
            status = STATUS_PAUSED
            sendState(STATUS_PAUSED)
            notifyState()
        }
    }

    /** نقل بموضع داخل المقطع وحده، كما في جلسة الوسائط. */
    fun seekRelative(positionMs: Int) {
        seekAbsolute((currentTrack?.clipStartMs ?: 0) + positionMs)
    }

    fun rewind() {
        seekRelative((relativePositionMs - SEEK_STEP_MS).coerceAtLeast(0))
    }

    fun fastForward() {
        val duration = relativeDurationMs
        val target = relativePositionMs + SEEK_STEP_MS
        seekRelative(if (duration > 0) target.coerceAtMost(duration) else target)
    }

    fun setSpeed(requested: Float) {
        speed = requested.coerceIn(MIN_SPEED, MAX_SPEED)
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            applySpeed(mediaPlayer)
        }
        // سرعة من شاشة القفل أو السماعة تصل الشاشات أيضاً،
        // فلا تختلف سرعة معروضة عن سرعة مسموعة.
        sendState(status)
        notifyState()
    }

    /**
     * التالي من القائمة إن عرف، وإلا طلب تحكم إلى Dart.
     * [fromCompletion] انتقال انتهاء طبيعي يبدأ صوته دائماً؛
     * زر المستخدم يبقي حالة الإيقاف المؤقت إن كان موقوفاً.
     */
    fun next(fromCompletion: Boolean = false) {
        if (hasNext) {
            val autoplay = fromCompletion ||
                status == STATUS_PLAYING || status == STATUS_LOADING
            queueIndex += 1
            loadCurrent(autoplay = autoplay)
            return
        }
        if (!fromCompletion) {
            eventSink?.success(
                mapOf("type" to "command", "command" to "next"),
            )
        }
    }

    /**
     * السابق من القائمة إن عرف؛ تجاوز أول المقطع بثوانٍ يعيد
     * أوله كما في كل مشغل، وبلا سابق معروف طلب تحكم إلى Dart.
     */
    fun previous() {
        if (relativePositionMs > RESTART_THRESHOLD_MS) {
            seekRelative(0)
            if (status == STATUS_PAUSED || status == STATUS_COMPLETED) {
                play()
            }
            return
        }
        if (hasPrevious) {
            val autoplay = status == STATUS_PLAYING || status == STATUS_LOADING
            queueIndex -= 1
            loadCurrent(autoplay = autoplay)
            return
        }
        eventSink?.success(
            mapOf("type" to "command", "command" to "previous"),
        )
    }

    fun dispose() {
        close()
        try {
            audioManager?.abandonAudioFocusRequest(focusRequest)
        } catch (_: RuntimeException) {
            // التحرير لا يرمي أبداً.
        }
    }

    private fun sourceKey(track: Track): String =
        track.kind + "|" + track.uri + "|" +
            track.headers.entries.sortedBy { it.key }
                .joinToString("&") { it.key + "=" + it.value }

    private fun loadCurrent(
        autoplay: Boolean,
        startService: Boolean = autoplay,
    ) {
        val track = currentTrack ?: return
        if (startService) ensureService()
        generation += 1
        loadAttempt = 0
        prematureCompletionResumes = 0
        pendingPlay = autoplay
        pendingSeekMs = null
        buffering = false
        // الملف نفسه جاهز أصلاً (آية بعد آية من سورة واحدة،
        // أو تكرار آية، أو سابق وتالٍ داخلها): يقفز المشغل
        // نفسه لبداية المقطع الجديد بلا إعادة تجهيز ملف سورة
        // ضخم من أوله عند كل آية، وهو ما كان يقطع المتابعة
        // ويعلقها في تحميل وقفز جديدين عند كل انتقال.
        val mediaPlayer = player
        if (mediaPlayer != null && prepared &&
            status != STATUS_ERROR &&
            loadedSourceKey == sourceKey(track)
        ) {
            stopTicker()
            if (!autoplay) {
                try {
                    if (mediaPlayer.isPlaying) mediaPlayer.pause()
                } catch (_: IllegalStateException) {
                    // القفز والبدء المعلق يحسمان الحالة بعدها.
                }
            }
            applySpeed(mediaPlayer)
            val restoreMs = pendingRestorePositionMs
            pendingRestorePositionMs = null
            val targetMs = when {
                restoreMs != null && restoreMs > 0 ->
                    (track.clipStartMs ?: 0) + restoreMs
                track.hasClip -> track.clipStartMs ?: 0
                else -> 0
            }
            status = STATUS_LOADING
            beginSeek(targetMs)
            sendState(STATUS_LOADING)
            notifyState()
            return
        }
        startLoad(track, generation)
    }

    private fun startLoad(track: Track, loadGeneration: Int) {
        val context = appContext ?: return
        releasePlayer()
        prepared = false
        seeking = false
        seekRetried = false
        buffering = false
        loadedSourceKey = sourceKey(track)
        durationMs = 0
        bufferedPercent = 0
        status = STATUS_LOADING
        val mediaPlayer = MediaPlayer()
        player = mediaPlayer
        try {
            mediaPlayer.setAudioAttributes(audioAttributes())
            mediaPlayer.setWakeMode(context, PowerManager.PARTIAL_WAKE_LOCK)
            when (track.kind) {
                "localFile" -> FileInputStream(File(track.uri)).use { input ->
                    mediaPlayer.setDataSource(input.fd)
                }
                else -> {
                    // ترويسات المصدر عند حاجته (Referer عند
                    // IslamWeb)، واسم تطبيقنا إن لم يعط اسماً؛
                    // بعض المصادر ترد صفحة لا صوتاً لغير المعروف.
                    val headers = track.headers.toMutableMap()
                    if (headers.keys.none { it.equals("User-Agent", true) }) {
                        headers["User-Agent"] = "HamishAlMushaf/0.1.0"
                    }
                    if (track.skipId3) {
                        // ملف يبدأ بوسم ID3 ضخم بصورة مضمنة
                        // (عبد الحليم حسين نحو 1.56MB قبل أول
                        // صوت): قراءة نطاقية تبدأ من أول إطار
                        // صوتي فلا ينتظر التجهيز الوسم كله على
                        // اتصال بطيء. تعذرها يخطئ التحميل فيجرب
                        // Dart شكل الرابط الآخر ثم بلا تجاوز.
                        val source = Id3SkippingDataSource(track.uri, headers)
                        skippingSource = source
                        mediaPlayer.setDataSource(source)
                    } else {
                        mediaPlayer.setDataSource(
                            context,
                            Uri.parse(track.uri),
                            headers,
                        )
                    }
                }
            }
            mediaPlayer.setOnSeekCompleteListener { seeked ->
                if (player !== seeked || !seeking) {
                    return@setOnSeekCompleteListener
                }
                seeking = false
                mainHandler.removeCallbacks(seekWatchdog)
                finishSeek()
            }
            mediaPlayer.setOnBufferingUpdateListener { _, percent ->
                if (player === mediaPlayer) {
                    bufferedPercent = percent.coerceIn(0, 100)
                }
            }
            mediaPlayer.setOnPreparedListener { ready ->
                if (player !== ready) return@setOnPreparedListener
                mainHandler.removeCallbacks(prepareWatchdog)
                prepared = true
                durationMs = ready.duration.coerceAtLeast(0)
                applySpeed(ready)
                val current = currentTrack ?: track
                val restoreMs = pendingRestorePositionMs
                pendingRestorePositionMs = null
                val pendingSeek = pendingSeekMs
                pendingSeekMs = null
                val startMs = when {
                    pendingSeek != null -> pendingSeek
                    restoreMs != null && restoreMs > 0 ->
                        (current.clipStartMs ?: 0) + restoreMs
                    current.hasClip -> current.clipStartMs
                    else -> null
                }
                if (startMs != null && startMs > 0) {
                    // القفز لبداية الآية قبل أي صوت، والبدء
                    // ينتظر اكتماله فلا يسمع ما قبل الآية لحظة.
                    beginSeek(startMs)
                } else {
                    finishSeek()
                }
            }
            mediaPlayer.setOnCompletionListener { done ->
                if (player !== done) return@setOnCompletionListener
                onTrackCompleted()
            }
            mediaPlayer.setOnErrorListener { failed, _, _ ->
                if (player === failed) {
                    onLoadError(currentTrack ?: track, generation)
                }
                true
            }
            mediaPlayer.setOnInfoListener { infoPlayer, what, _ ->
                if (player === infoPlayer) {
                    when (what) {
                        MediaPlayer.MEDIA_INFO_BUFFERING_START -> {
                            // الحالة تبقى تشغيلاً ونية المستخدم
                            // كما هي؛ علم التجهيز وحده يوقف
                            // استكمال الموضع والمتابعة حتى تعود
                            // البيانات، فلا يسبق التظليل الصوت.
                            buffering = true
                            if (status == STATUS_PLAYING) {
                                sendState(STATUS_PLAYING)
                                notifyState()
                            }
                        }
                        MediaPlayer.MEDIA_INFO_BUFFERING_END -> {
                            buffering = false
                            if (status == STATUS_PLAYING) {
                                sendState(STATUS_PLAYING)
                                notifyState()
                            }
                        }
                    }
                }
                false
            }
            mediaPlayer.prepareAsync()
            mainHandler.removeCallbacks(prepareWatchdog)
            mainHandler.postDelayed(prepareWatchdog, PREPARE_TIMEOUT_MS)
            sendState(STATUS_LOADING)
            notifyState()
        } catch (_: Exception) {
            onLoadError(track, loadGeneration)
        }
    }

    /**
     * مهلة قفز بداية الآية: قفز معلق في ملف سورة ضخم لا يترك
     * التحميل أبداً؛ يعاد القفز مرة، ثم يبدأ إن بلغ الموضع
     * بداية الآية فعلاً، وإلا خطأ صادق يعيد المستخدم المحاولة.
     */
    private val seekWatchdog: Runnable = Runnable {
        if (!seeking) return@Runnable
        val track = currentTrack ?: return@Runnable
        val targetMs = seekTargetMs
        if (!seekRetried) {
            seekRetried = true
            try {
                val mode = if (track.hasClip) {
                    MediaPlayer.SEEK_CLOSEST
                } else {
                    MediaPlayer.SEEK_CLOSEST_SYNC
                }
                player?.seekTo(targetMs.toLong(), mode)
                mainHandler.postDelayed(seekWatchdog, SEEK_TIMEOUT_MS)
                return@Runnable
            } catch (_: IllegalStateException) {
                // يسقط إلى فحص الموضع تحت.
            }
        }
        seeking = false
        val reached = targetMs == 0 ||
            rawPositionMs() >= targetMs - SEEK_TOLERANCE_MS
        if (reached || status != STATUS_LOADING) {
            // قفز مستخدم أثناء تشغيل أو إيقاف لا يخطئ المقطع
            // كله إن تأخر؛ تبقى حالته كما هي بموضعه الفعلي.
            finishSeek()
        } else {
            status = STATUS_ERROR
            pendingPlay = false
            buffering = false
            eventSink?.success(
                mapOf(
                    "type" to "error",
                    "code" to "playback_failed",
                    "trackId" to track.id,
                ),
            )
            notifyState()
        }
    }

    /** مهلة التجهيز: إعادة تحميل واحدة ثم خطأ، لا تعليق أبدي. */
    private val prepareWatchdog = Runnable {
        if (prepared || status != STATUS_LOADING) return@Runnable
        val track = currentTrack ?: return@Runnable
        onLoadError(track, generation)
    }

    private fun onLoadError(track: Track, loadGeneration: Int) {
        if (loadGeneration != generation) return
        stopTicker()
        mainHandler.removeCallbacks(prepareWatchdog)
        mainHandler.removeCallbacks(seekWatchdog)
        // إعادة واحدة تلقائية لمصدر بعيد: تحويل archive.org
        // وشبكة متقطعة ينجحان غالباً في الثانية، ولا حلقة أبداً.
        if (track.kind == "remote" && loadAttempt == 0 &&
            status != STATUS_PLAYING
        ) {
            loadAttempt = 1
            mainHandler.postDelayed(
                {
                    if (loadGeneration == generation &&
                        currentTrack?.id == track.id
                    ) {
                        startLoad(track, loadGeneration)
                    }
                },
                RETRY_DELAY_MS,
            )
            return
        }
        status = STATUS_ERROR
        pendingPlay = false
        buffering = false
        seeking = false
        prepared = false
        eventSink?.success(
            mapOf(
                "type" to "error",
                "code" to "playback_failed",
                "trackId" to track.id,
            ),
        )
        notifyState()
    }

    private fun onTrackCompleted() {
        val track = currentTrack
        // انتهاء مبكر: موضع المشغل قبل نهاية الملف بمهلة
        // واضحة يعني الآية لم تكمل (قطع حاج علي في تعلّم
        // التلاوة) فلا إكمال ولا انتقال لتاليتها؛ يستأنف
        // الصوت من موضعه بسقف محاولات فلا حلقة إن كان
        // الملف ناقصاً فعلاً. قص الآية نهايته حد قصه لا
        // نهاية ملف سورته، فيستثنى ويديره completeClip.
        if (track != null && !track.hasClip && prepared &&
            durationMs > 0 && prematureCompletionResumes < 3 &&
            rawPositionMs() < durationMs - PREMATURE_COMPLETION_MS
        ) {
            prematureCompletionResumes += 1
            try {
                player?.seekTo(
                    rawPositionMs().toLong(),
                    MediaPlayer.SEEK_CLOSEST,
                )
                player?.start()
                status = STATUS_PLAYING
                buffering = false
                sendState(STATUS_PLAYING)
                notifyState()
                startTicker()
                return
            } catch (_: IllegalStateException) {
                // يسقط إلى الإكمال العادي تحت بصدق.
            }
        }
        stopTicker()
        buffering = false
        if (hasNext) {
            // انتقال الأصلي وحده: يعمل في الخلفية ولو أغلق
            // التطبيق، وحدث حالة المقطع الجديد يتبناه Dart.
            next(fromCompletion = true)
            return
        }
        status = STATUS_COMPLETED
        eventSink?.success(
            mapOf(
                "type" to "completed",
                "positionMs" to (track?.clipEndMs ?: durationMs),
                "durationMs" to durationMs,
                "trackId" to track?.id,
            ),
        )
        notifyState()
    }

    /** نهاية قص الآية: وقف عند آخرها وانتقال أو انتهاء. */
    private fun completeClip() {
        val track = currentTrack ?: return
        val endMs = track.clipEndMs ?: return
        stopTicker()
        pendingPlay = false
        buffering = false
        seeking = false
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) mediaPlayer.pause()
                mediaPlayer.seekTo(
                    (track.clipStartMs ?: 0).toLong(),
                    MediaPlayer.SEEK_CLOSEST,
                )
            } catch (_: IllegalStateException) {
                // خدمة Dart تقفز للبداية عند الاستئناف على أي حال.
            }
        }
        if (hasNext) {
            next(fromCompletion = true)
            return
        }
        status = STATUS_COMPLETED
        eventSink?.success(
            mapOf(
                "type" to "completed",
                "positionMs" to endMs,
                "durationMs" to durationMs,
                "trackId" to track.id,
            ),
        )
        notifyState()
    }

    private val ticker = object : Runnable {
        override fun run() {
            if (status != STATUS_PLAYING) {
                tickerRunning = false
                return
            }
            val track = currentTrack
            val endMs = track?.clipEndMs
            if (!seeking && track != null && track.hasClip &&
                endMs != null &&
                rawPositionMs() >= endMs + CLIP_END_GRACE_MS
            ) {
                completeClip()
                return
            }
            sendState(STATUS_PLAYING)
            // إشعار التحكم وشاشة القفل يحدثان كل ثانية بموضع
            // المشغل نفسه فلا يجمد وقتهما عند بدء التشغيل؛
            // الصورة مخزنة فلا كلفة إعادة بنائهما كل نبضة.
            val now = System.currentTimeMillis()
            if (now - lastServiceRefreshAtMillis >= SERVICE_REFRESH_MS) {
                lastServiceRefreshAtMillis = now
                stateListener?.invoke()
            }
            persistSession()
            mainHandler.postDelayed(this, nextTickMs())
        }
    }

    private fun nextTickMs(): Long {
        val track = currentTrack
        val endMs = track?.clipEndMs
        if (track == null || !track.hasClip || endMs == null) return TICK_MS
        val remainingMs = endMs - rawPositionMs()
        if (remainingMs <= 0) return MIN_TICK_MS
        return (remainingMs / speed).toLong().coerceIn(MIN_TICK_MS, TICK_MS)
    }

    private fun startInternal() {
        val mediaPlayer = player ?: return
        if (!prepared) {
            pendingPlay = true
            return
        }
        ensureService()
        // طلب التركيز الصوتي؛ إن رفضه النظام يبدأ الصوت على
        // أي حال لأن المستخدم ضغط التشغيل صراحة.
        try {
            audioManager?.requestAudioFocus(focusRequest)
        } catch (_: RuntimeException) {
            // يبدأ الصوت بلا تركيز ممنوح.
        }
        try {
            mediaPlayer.start()
        } catch (_: IllegalStateException) {
            status = STATUS_ERROR
            buffering = false
            eventSink?.success(
                mapOf(
                    "type" to "error",
                    "code" to "playback_failed",
                    "trackId" to currentTrack?.id,
                ),
            )
            notifyState()
            return
        }
        status = STATUS_PLAYING
        sendState(STATUS_PLAYING)
        notifyState()
        startTicker()
    }

    private fun pauseInternal() {
        pendingPlay = false
        buffering = false
        stopTicker()
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) mediaPlayer.pause()
            } catch (_: IllegalStateException) {
                // حالة انتقالية؛ الحالة المرسلة تكفي.
            }
        }
        // إيقاف أثناء التجهيز أو القفز يظهر موقوفاً فوراً في كل
        // الشاشات والإشعار، والتجهيز يكمل خلفه بلا بدء صوت.
        if (status == STATUS_PLAYING || status == STATUS_LOADING) {
            status = STATUS_PAUSED
            sendState(status)
            notifyState()
        }
    }

    private fun applySpeed(mediaPlayer: MediaPlayer) {
        try {
            val wasPlaying = mediaPlayer.isPlaying
            mediaPlayer.playbackParams =
                mediaPlayer.playbackParams.setSpeed(speed)
            if (!wasPlaying && mediaPlayer.isPlaying) {
                mediaPlayer.pause()
            }
        } catch (_: IllegalStateException) {
            // تطبق السرعة عند التحميل التالي.
        }
    }

    /** موضع المشغل الفعلي داخل الملف، بلا هدف قفز معلق. */
    private fun rawPositionMs(): Int {
        val mediaPlayer = player ?: return 0
        if (!prepared) return 0
        return try {
            mediaPlayer.currentPosition.coerceAtLeast(0)
        } catch (_: IllegalStateException) {
            0
        }
    }

    /**
     * الموضع المبلغ للشاشات والجلسة: هدف نقل معلق أثناء
     * التحميل أو القفز، وإلا موضع المشغل الفعلي؛ فلا ترجع
     * الواجهة لصفر بعد نقل طلبته هي.
     */
    private fun currentPositionMs(): Int =
        pendingSeekMs ?: if (seeking) seekTargetMs else rawPositionMs()

    /**
     * حالة المشغل الجارية خريطة واحدة، ترسل في حدث القناة
     * وترد على استطلاع Dart الاحتياطي (getState) بالبيانات
     * نفسها، فلا تختلف حالة الاحتياط عن حالة الحدث أبداً.
     */
    fun stateMap(stateStatus: String = status): Map<String, Any?> {
        val track = currentTrack
        return mapOf(
            "type" to "state",
            "status" to stateStatus,
            "positionMs" to currentPositionMs(),
            "durationMs" to durationMs,
            "relativePositionMs" to relativePositionMs,
            "relativeDurationMs" to relativeDurationMs,
            "bufferedPositionMs" to
                ((track?.clipStartMs ?: 0) + relativeBufferedPositionMs),
            "speed" to speed.toDouble(),
            "buffering" to (buffering &&
                stateStatus == STATUS_PLAYING),
            "hasNext" to hasNext,
            "hasPrevious" to hasPrevious,
            "queueIndex" to queueIndex,
            "queueLength" to queue.size,
            "trackId" to track?.id,
            "track" to track?.toMap(),
        )
    }

    private fun sendState(stateStatus: String) {
        eventSink?.success(stateMap(stateStatus))
    }

    private fun notifyState() {
        stateListener?.invoke()
        persistSession(force = true)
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
        mainHandler.removeCallbacks(prepareWatchdog)
        mainHandler.removeCallbacks(seekWatchdog)
        seeking = false
        buffering = false
        prepared = false
        val mediaPlayer = player
        player = null
        try {
            skippingSource?.close()
        } catch (_: Exception) {
            // التحرير بعده يكفي.
        }
        skippingSource = null
        if (mediaPlayer != null) {
            try {
                mediaPlayer.reset()
            } catch (_: Exception) {
                // التحرير بعده يكفي.
            }
            mediaPlayer.release()
        }
    }

    // نبض موضع كل 100ms: متابعة الآية والكلمة في الشاشات
    // تستكمل بين النبضات إطاراً بإطار، ونبض أقصر يجعل
    // تصحيحها أقرب لصوت القارئ فلا يسبقه التظليل ولا يتأخر.
    private const val TICK_MS = 100L
    private const val MIN_TICK_MS = 20L
    private const val MIN_SPEED = 0.5f
    private const val MAX_SPEED = 2f
    private const val RESTART_THRESHOLD_MS = 3_000
    // مهلتا الشبكة على مقاس أثقل الملفات لا أخفها: قارئ
    // بملفات ~259kbps ووسم ID3 بصورة 1.56MB قبل أول صوت
    // (البقرة 246MB) يحتاج على اتصال بطيء نحو دقيقة لمجرد
    // عبور الوسم وبدء التخزين، فمهلة تجهيز 30 ثانية كانت
    // تقتله وهو يتقدم فعلاً وإعادتها تبدأ الوسم من أوله.
    // 90 ثانية تعطيه فرصته، والانتظار غير حاجب: حالة تحميل
    // صادقة في الشاشات والإشعار، والإيقاف والانتقال يعملان
    // أثناءه، وبعدها إعادة واحدة ثم خطأ صادق لا تعليق أبدي.
    // والقفز لموضع غير مخزن في ملف كهذا يجلب بياناته من
    // الشبكة، فستّ ثوانٍ قصيرة عليه؛ 20 ثانية لكل محاولة
    // (وإعادة واحدة بعدها) قبل الحسم بالموضع أو الخطأ.
    private const val SEEK_TIMEOUT_MS = 20_000L
    private const val SEEK_TOLERANCE_MS = 1_500
    // هامش ذيل نهاية القص: يخرج آخر الآية من مخزن
    // الإخراج فلا يقطع، ووقف بين الآيتين داخل مدتها.
    private const val CLIP_END_GRACE_MS = 150
    // انتهاء قبل نهاية الملف بأكثر من هذا مبكر لا إكمال.
    private const val PREMATURE_COMPLETION_MS = 600
    private const val PREPARE_TIMEOUT_MS = 90_000L
    private const val RETRY_DELAY_MS = 800L
    private const val PERSIST_INTERVAL_MS = 5_000L
    private const val SEEK_STEP_MS = 10_000
    private const val SERVICE_REFRESH_MS = 1_000L
}

/**
 * مصدر بيانات نطاقي يتجاوز وسم ID3v2 في أول ملف بعيد:
 * يقرأ ترويسة الوسم وحدها (10 بايتات) فيعرف حجمه وحجم
 * الملف من Content-Range، ثم يخدم MediaPlayer بايتات ما
 * بعد الوسم بطلبات Range على قطع مخزنة مؤقتاً، فلا ينزّل
 * نحو 1.56MB صورة مضمنة قبل أول صوت عند عبد الحليم حسين
 * ولا ينتظرها التجهيز والقفز على اتصال بطيء. التلاوة
 * نفسها بايتاً ببايت من مصدرها بلا تعديل. أي رد بلا نطاق
 * جزئي يرمي فيرجع Dart لشكل الرابط الآخر ثم للتشغيل
 * العادي بلا تجاوز، فلا نقطة فشل وحيدة.
 */
private class Id3SkippingDataSource(
    private val url: String,
    private val headers: Map<String, String>,
) : MediaDataSource() {

    private var audioOffset = -1L
    private var audioSize = -1L
    @Volatile
    private var closed = false
    private val chunks = object : LinkedHashMap<Long, ByteArray>(
        16,
        0.75f,
        true,
    ) {
        override fun removeEldestEntry(
            eldest: MutableMap.MutableEntry<Long, ByteArray>,
        ): Boolean = size > MAX_CHUNKS
    }

    @Synchronized
    private fun ensureInit() {
        if (audioOffset >= 0) return
        val (head, total) = fetchRange(0, 9)
        if (head.size < 10 || total <= 0) {
            throw IOException("id3 head unavailable")
        }
        audioOffset = if (
            head[0] == 'I'.code.toByte() &&
            head[1] == 'D'.code.toByte() &&
            head[2] == '3'.code.toByte()
        ) {
            val tagSize = ((head[6].toInt() and 0x7f) shl 21) or
                ((head[7].toInt() and 0x7f) shl 14) or
                ((head[8].toInt() and 0x7f) shl 7) or
                (head[9].toInt() and 0x7f)
            10L + tagSize
        } else {
            0L
        }
        if (audioOffset >= total) throw IOException("id3 covers file")
        audioSize = total - audioOffset
    }

    override fun getSize(): Long {
        ensureInit()
        return audioSize
    }

    override fun readAt(
        position: Long,
        buffer: ByteArray,
        offset: Int,
        size: Int,
    ): Int {
        if (closed) throw IOException("closed")
        ensureInit()
        if (position >= audioSize) return -1
        val wanted = minOf(size.toLong(), audioSize - position).toInt()
        var copied = 0
        while (copied < wanted) {
            val at = position + copied
            val chunkIndex = at / CHUNK_BYTES
            val chunk = chunk(chunkIndex)
            val inChunk = (at % CHUNK_BYTES).toInt()
            val count = minOf(wanted - copied, chunk.size - inChunk)
            if (count <= 0) break
            System.arraycopy(chunk, inChunk, buffer, offset + copied, count)
            copied += count
        }
        return if (copied == 0) -1 else copied
    }

    @Synchronized
    private fun chunk(index: Long): ByteArray {
        chunks[index]?.let { return it }
        val start = audioOffset + index * CHUNK_BYTES
        val end = minOf(
            start + CHUNK_BYTES - 1,
            audioOffset + audioSize - 1,
        )
        val (bytes, _) = fetchRange(start, end)
        if (bytes.isEmpty()) throw IOException("empty range")
        chunks[index] = bytes
        return bytes
    }

    /** نطاق مغلق واحد؛ يعيد بايتاته وحجم الملف الكلي. */
    private fun fetchRange(start: Long, end: Long): Pair<ByteArray, Long> {
        val connection = URL(url).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = CONNECT_TIMEOUT_MS
            connection.readTimeout = READ_TIMEOUT_MS
            connection.instanceFollowRedirects = true
            headers.forEach { (key, value) ->
                connection.setRequestProperty(key, value)
            }
            connection.setRequestProperty("Range", "bytes=$start-$end")
            val code = connection.responseCode
            if (code != HttpURLConnection.HTTP_PARTIAL) {
                throw IOException("range refused: $code")
            }
            val total = connection.getHeaderField("Content-Range")
                ?.substringAfter('/', "")
                ?.toLongOrNull() ?: -1L
            val bytes = connection.inputStream.use { it.readBytes() }
            return bytes to total
        } finally {
            connection.disconnect()
        }
    }

    override fun close() {
        closed = true
        synchronized(this) { chunks.clear() }
    }

    private companion object {
        const val CHUNK_BYTES = 256L * 1024L
        const val MAX_CHUNKS = 32
        const val CONNECT_TIMEOUT_MS = 10_000
        const val READ_TIMEOUT_MS = 20_000
    }
}
