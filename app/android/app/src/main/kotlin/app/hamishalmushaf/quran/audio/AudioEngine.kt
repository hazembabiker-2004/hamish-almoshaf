package app.hamishalmushaf.quran.audio

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import app.hamishalmushaf.quran.widgets.WidgetPlayerBridge
import io.flutter.plugin.common.EventChannel
import java.io.File
import java.io.FileInputStream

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
 * لأقرب إطار متزامن ومهلة تعيد القفز مرة ثم تبدأ إن بلغ
 * الموضع بداية الآية أو تخطئ بصدق، وإعادة تحميل واحدة عند
 * خطأ أو مهلة تجهيز، فلا تعليق صامت أبداً.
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
    private var prepared = false
    private var pendingPlay = false
    private var status = STATUS_IDLE
    private var durationMs = 0
    private var speed = 1f
    private var resumeOnFocusGain = false
    private var tickerRunning = false
    private var seekingToClipStart = false
    private var seekRetried = false
    private var loadAttempt = 0
    private var generation = 0
    private var bufferedPercent = 0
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
        loadCurrent(autoplay = false)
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
            seekAbsolute(currentTrack?.clipStartMs ?: 0)
        }
        if (prepared && !seekingToClipStart) {
            startInternal()
        } else {
            pendingPlay = true
            status = STATUS_LOADING
            sendState(STATUS_LOADING)
            notifyState()
        }
        return true
    }

    fun pause() {
        resumeOnFocusGain = false
        pauseInternal()
    }

    /** إيقاف وعودة لأول المقطع، يبقى معروفاً للشاشة والإشعار. */
    fun stop() {
        resumeOnFocusGain = false
        pendingPlay = false
        stopTicker()
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) mediaPlayer.pause()
                mediaPlayer.seekTo(currentTrack?.clipStartMs ?: 0)
            } catch (_: IllegalStateException) {
                // يعاد تحميله عند التشغيل التالي.
            }
        }
        status = STATUS_IDLE
        sendState(STATUS_IDLE)
        notifyState()
    }

    /** إغلاق من الإشعار: إيقاف وإخلاء القائمة وإنهاء الخدمة. */
    fun close() {
        stop()
        appContext?.let {
            AudioSessionStore.clear(it)
            WidgetPlayerBridge.clear(it)
        }
        queue = emptyList()
        queueIndex = -1
        releasePlayer()
        status = STATUS_IDLE
        sendState(STATUS_IDLE)
        appContext?.let { AudioPlaybackService.stop(it) }
    }

    fun seekAbsolute(positionMs: Int) {
        val track = currentTrack
        var target = positionMs.coerceAtLeast(0)
        if (track != null && track.hasClip) {
            target = target.coerceIn(track.clipStartMs ?: 0, track.clipEndMs ?: target)
        }
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                mediaPlayer.seekTo(target.toLong(), MediaPlayer.SEEK_CLOSEST_SYNC)
            } catch (_: IllegalStateException) {
                // يرسل الموضع الحالي بدلاً منه.
            }
        }
        sendState(if (status == STATUS_IDLE) STATUS_PAUSED else status)
        notifyState()
        persistSession(force = true)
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

    private fun loadCurrent(autoplay: Boolean) {
        val track = currentTrack ?: return
        ensureService()
        generation += 1
        loadAttempt = 0
        pendingPlay = autoplay
        startLoad(track, generation)
    }

    private fun startLoad(track: Track, loadGeneration: Int) {
        val context = appContext ?: return
        releasePlayer()
        prepared = false
        seekingToClipStart = false
        seekRetried = false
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
                    mediaPlayer.setDataSource(context, Uri.parse(track.uri), headers)
                }
            }
            mediaPlayer.setOnSeekCompleteListener { seeked ->
                if (player !== seeked || !seekingToClipStart) {
                    return@setOnSeekCompleteListener
                }
                seekingToClipStart = false
                mainHandler.removeCallbacks(seekWatchdog)
                if (pendingPlay) {
                    pendingPlay = false
                    startInternal()
                } else if (status != STATUS_PLAYING) {
                    status = STATUS_PAUSED
                    sendState(STATUS_PAUSED)
                    notifyState()
                }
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
                val restoreMs = pendingRestorePositionMs
                pendingRestorePositionMs = null
                val startMs = when {
                    restoreMs != null && restoreMs > 0 ->
                        (track.clipStartMs ?: 0) + restoreMs
                    track.hasClip -> track.clipStartMs
                    else -> null
                }
                if (startMs != null && startMs > 0) {
                    // القفز لبداية الآية قبل أي صوت، والبدء
                    // ينتظر اكتماله فلا يسمع ما قبل الآية لحظة.
                    seekingToClipStart = true
                    try {
                        ready.seekTo(startMs.toLong(), MediaPlayer.SEEK_CLOSEST_SYNC)
                        mainHandler.postDelayed(seekWatchdog, SEEK_TIMEOUT_MS)
                    } catch (_: IllegalStateException) {
                        seekingToClipStart = false
                        beginAfterSeek()
                    }
                } else {
                    beginAfterSeek()
                }
            }
            mediaPlayer.setOnCompletionListener { done ->
                if (player !== done) return@setOnCompletionListener
                onTrackCompleted()
            }
            mediaPlayer.setOnErrorListener { failed, _, _ ->
                if (player === failed) {
                    onLoadError(track, loadGeneration)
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
            mainHandler.removeCallbacks(prepareWatchdog)
            mainHandler.postDelayed(prepareWatchdog, PREPARE_TIMEOUT_MS)
            sendState(STATUS_LOADING)
            notifyState()
        } catch (_: Exception) {
            onLoadError(track, loadGeneration)
        }
    }

    private fun beginAfterSeek() {
        if (pendingPlay) {
            pendingPlay = false
            startInternal()
        } else {
            status = STATUS_PAUSED
            sendState(STATUS_PAUSED)
            notifyState()
        }
    }

    /**
     * مهلة قفز بداية الآية: قفز معلق في ملف سورة ضخم لا يترك
     * التحميل أبداً؛ يعاد القفز مرة، ثم يبدأ إن بلغ الموضع
     * بداية الآية فعلاً، وإلا خطأ صادق يعيد المستخدم المحاولة.
     */
    private val seekWatchdog: Runnable = Runnable {
        if (!seekingToClipStart) return@Runnable
        val track = currentTrack ?: return@Runnable
        val startMs = track.clipStartMs ?: 0
        if (!seekRetried) {
            seekRetried = true
            try {
                player?.seekTo(startMs.toLong(), MediaPlayer.SEEK_CLOSEST_SYNC)
                mainHandler.postDelayed(seekWatchdog, SEEK_TIMEOUT_MS)
                return@Runnable
            } catch (_: IllegalStateException) {
                // يسقط إلى فحص الموضع تحت.
            }
        }
        seekingToClipStart = false
        if (currentPositionMs() >= startMs - SEEK_TOLERANCE_MS) {
            beginAfterSeek()
        } else {
            status = STATUS_ERROR
            pendingPlay = false
            eventSink?.success(
                mapOf("type" to "error", "code" to "playback_failed"),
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
        eventSink?.success(
            mapOf("type" to "error", "code" to "playback_failed"),
        )
        notifyState()
    }

    private fun onTrackCompleted() {
        stopTicker()
        val track = currentTrack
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
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) mediaPlayer.pause()
                mediaPlayer.seekTo(track.clipStartMs ?: 0)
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
            if (track != null && track.hasClip && endMs != null &&
                currentPositionMs() >= endMs
            ) {
                completeClip()
                return
            }
            // إشعار التحكم لا يبنى كل نبضة؛ النظام يستكمل
            // موضعه من حالة الجلسة وسرعتها، ويحدث عند تغير
            // الحالة أو المقطع أو النقل وحده.
            sendState(STATUS_PLAYING)
            persistSession()
            mainHandler.postDelayed(this, nextTickMs())
        }
    }

    private fun nextTickMs(): Long {
        val track = currentTrack
        val endMs = track?.clipEndMs
        if (track == null || !track.hasClip || endMs == null) return TICK_MS
        val remainingMs = endMs - currentPositionMs()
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
            eventSink?.success(
                mapOf("type" to "error", "code" to "playback_failed"),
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
        stopTicker()
        val mediaPlayer = player
        if (mediaPlayer != null && prepared) {
            try {
                if (mediaPlayer.isPlaying) mediaPlayer.pause()
            } catch (_: IllegalStateException) {
                // حالة انتقالية؛ الحالة المرسلة تكفي.
            }
            if (status == STATUS_PLAYING || status == STATUS_LOADING) {
                status = STATUS_PAUSED
            }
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

    private fun currentPositionMs(): Int {
        val mediaPlayer = player ?: return 0
        if (!prepared) return 0
        return try {
            mediaPlayer.currentPosition.coerceAtLeast(0)
        } catch (_: IllegalStateException) {
            0
        }
    }

    private fun sendState(stateStatus: String) {
        val track = currentTrack
        eventSink?.success(
            mapOf(
                "type" to "state",
                "status" to stateStatus,
                "positionMs" to currentPositionMs(),
                "durationMs" to durationMs,
                "relativePositionMs" to relativePositionMs,
                "relativeDurationMs" to relativeDurationMs,
                "bufferedPositionMs" to
                    ((track?.clipStartMs ?: 0) + relativeBufferedPositionMs),
                "speed" to speed.toDouble(),
                "hasNext" to hasNext,
                "hasPrevious" to hasPrevious,
                "queueIndex" to queueIndex,
                "queueLength" to queue.size,
                "trackId" to track?.id,
                "track" to track?.toMap(),
            ),
        )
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
        seekingToClipStart = false
        prepared = false
        val mediaPlayer = player
        player = null
        if (mediaPlayer != null) {
            try {
                mediaPlayer.reset()
            } catch (_: Exception) {
                // التحرير بعده يكفي.
            }
            mediaPlayer.release()
        }
    }

    private const val TICK_MS = 250L
    private const val MIN_TICK_MS = 20L
    private const val MIN_SPEED = 0.5f
    private const val MAX_SPEED = 2f
    private const val RESTART_THRESHOLD_MS = 3_000
    private const val SEEK_TIMEOUT_MS = 10_000L
    private const val SEEK_TOLERANCE_MS = 1_500
    private const val PREPARE_TIMEOUT_MS = 45_000L
    private const val RETRY_DELAY_MS = 800L
    private const val PERSIST_INTERVAL_MS = 5_000L
    private const val SEEK_STEP_MS = 10_000
}
