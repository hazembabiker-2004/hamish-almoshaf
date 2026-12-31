package app.hamishalmushaf.quran.lectures

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import app.hamishalmushaf.quran.notifications.NotificationChannels
import app.hamishalmushaf.quran.notifications.NotificationPoster
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.util.zip.GZIPInputStream
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener

/**
 * فحص خلفي دوري لجديد المحاضرات والبودكاست والقنوات
 * والقوائم، وإشعار محلي غني عند جديد فعلي فقط.
 *
 * Dart يسجل المصادر عند فتح التطبيق (lectures_sync.dart)
 * فتحفظ هنا ويجدول JobScheduler دورياً كل نصف ساعة
 * بشبكة متاحة، باقياً بعد الإقلاع. كل فحص: بودكاست
 * وقنوات كلها، وقوائم التشغيل بالتناوب دفعة دفعة حتى
 * لا يثقل على باقة المستخدم (جديد القائمة يظهر غالباً
 * في قناته أيضاً). أول فحص لمصدر يبذر ما شوهد صامتاً
 * فلا إشعار عن قديم، وبعده لا يعلن إلا معرف لم يشاهد
 * ولم يعلن من مصدر آخر، فلا تكرار أبداً. ما رآه
 * المستخدم داخل التطبيق يبلغنا Dart به (markSeen)
 * فلا يصله إشعار عنه لاحقاً.
 *
 * مصادر يوتيوب من صفحاتها الرسمية (قائمة كل المحمّلات
 * UU وصفحة القائمة وبحث القناة) لأن RSS يوتيوب يرد
 * 503 لكل القنوات مقاساً في 2026-12-31، وبلا مفتاح API.
 */
object LectureFeedSync {

    const val CHANNEL = "app.hamishalmushaf.quran/lectures_sync"

    private const val PREFS = "hamish_lectures_sync"
    private const val KEY_SOURCES = "sources"
    private const val KEY_LAST_CHECK = "last_check"
    private const val KEY_RUN_COUNT = "run_count"
    private const val KEY_NOTIFIED = "notified_ids"
    private const val JOB_PERIODIC = 7101
    private const val JOB_ONCE = 7102
    // نصف ساعة أقرب ما يسمح به JobScheduler عملياً
    // للدوري (حده الأدنى ١٥ دقيقة ويؤجل غالباً)، فلا
    // ينتظر الجديد فتح التطبيق ولا ست ساعات.
    private const val PERIOD_MS = 30L * 60 * 1000
    private const val FLEX_MS = 10L * 60 * 1000
    private const val PLAYLISTS_PER_RUN = 12
    private const val MAX_NOTIFY_PER_SOURCE = 3

    /** تسجيل قناة Dart: مصادر ومشاهد. */
    fun registerChannel(messenger: io.flutter.plugin.common.BinaryMessenger, context: Context) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "registerSources" -> {
                    val sources = call.argument<List<Map<String, Any?>>>("sources")
                        ?: emptyList()
                    saveSources(context, sources)
                    schedule(context)
                    result.success(true)
                }
                "markSeen" -> {
                    val sourceId = call.argument<String>("sourceId") ?: ""
                    val ids = call.argument<List<String>>("ids") ?: emptyList()
                    if (sourceId.isNotEmpty() && ids.isNotEmpty()) {
                        markSeen(context, sourceId, ids)
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun saveSources(context: Context, sources: List<Map<String, Any?>>) {
        val array = JSONArray()
        for (source in sources) {
            val item = JSONObject()
            for ((key, value) in source) {
                if (value != null) item.put(key, value.toString())
            }
            array.put(item)
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(KEY_SOURCES, array.toString()).apply()
    }

    /**
     * جدولة الدوري، وفوري واحد إن طال منذ آخر فحص.
     *
     * لا يعاد جدولة الدوري الموجود أبداً: إعادة جدولته
     * عند كل فتح للتطبيق كانت تصفّر مؤقته فيتأجل الفحص
     * الخلفي بلا نهاية ولا تظهر الإشعارات إلا عند فتح
     * التطبيق. الموجود بفترة مختلفة (ست ساعات من بناء
     * سابق) يستبدل مرة واحدة فقط.
     */
    fun schedule(context: Context) {
        val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE)
            as? JobScheduler ?: return
        val component = ComponentName(context, LectureSyncJobService::class.java)
        val existing = runCatching { scheduler.getPendingJob(JOB_PERIODIC) }
            .getOrNull()
        if (existing == null || !existing.isPeriodic ||
            existing.intervalMillis != PERIOD_MS
        ) {
            val periodic = JobInfo.Builder(JOB_PERIODIC, component)
                .setPeriodic(PERIOD_MS, FLEX_MS)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .setBackoffCriteria(10 * 60 * 1000L, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .build()
            runCatching { scheduler.schedule(periodic) }
        }
        val last = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getLong(KEY_LAST_CHECK, 0L)
        if (System.currentTimeMillis() - last > PERIOD_MS) {
            val once = JobInfo.Builder(JOB_ONCE, component)
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setOverrideDeadline(10 * 60 * 1000L)
                .setPersisted(true)
            // عمل معجّل على أندرويد ١٢+ يفحص فوراً تقريباً
            // بدل انتظار نافذة النظام، ضمن حصته المسموحة؛
            // رفض الحصة يرجع للجدولة العادية بلا كسر.
            if (android.os.Build.VERSION.SDK_INT >=
                android.os.Build.VERSION_CODES.S
            ) {
                once.setExpedited(true)
            }
            val scheduled = runCatching { scheduler.schedule(once.build()) }
                .getOrDefault(JobScheduler.RESULT_FAILURE)
            if (scheduled != JobScheduler.RESULT_SUCCESS) {
                val fallback = JobInfo.Builder(JOB_ONCE, component)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setMinimumLatency(5_000L)
                    .setOverrideDeadline(10 * 60 * 1000L)
                    .setPersisted(true)
                    .build()
                runCatching { scheduler.schedule(fallback) }
            }
        }
    }

    private fun markSeen(context: Context, sourceId: String, ids: List<String>) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val seen = (prefs.getStringSet(seenKey(sourceId), emptySet()) ?: emptySet())
            .toMutableSet()
        seen.addAll(ids)
        prefs.edit()
            .putStringSet(seenKey(sourceId), seen.take(400).toSet())
            .putBoolean(seededKey(sourceId), true)
            .apply()
    }

    private fun seenKey(sourceId: String) = "seen_$sourceId"
    private fun seededKey(sourceId: String) = "seeded_$sourceId"

    /** قفل كتابة المشاهد/المعلن عند الفحص المتوازي. */
    private val storeLock = Any()

    /**
     * فحص واحد كامل بالتوازي المحدود؛ يعيد عدد
     * الإشعارات المعروضة. التوازي بستة خيوط ينهي
     * المصادر كلها في دقائق بدل تسلسل قد يتجاوز مهلة
     * JobService فيقتل النظام الفحص قبل تمامه.
     */
    fun checkNow(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_SOURCES, null) ?: return 0
        val sources = runCatching { JSONArray(raw) }.getOrNull() ?: return 0
        val runCount = prefs.getInt(KEY_RUN_COUNT, 0)
        val regular = mutableListOf<JSONObject>()
        val playlists = mutableListOf<JSONObject>()
        for (i in 0 until sources.length()) {
            val source = sources.optJSONObject(i) ?: continue
            if (source.optString("kind") == "playlist") {
                playlists.add(source)
            } else {
                regular.add(source)
            }
        }
        val batch = regular.toMutableList()
        if (playlists.isNotEmpty()) {
            val start = (runCount * PLAYLISTS_PER_RUN) % playlists.size
            for (offset in 0 until minOf(PLAYLISTS_PER_RUN, playlists.size)) {
                batch.add(playlists[(start + offset) % playlists.size])
            }
        }
        val pool = java.util.concurrent.Executors.newFixedThreadPool(6)
        val notifiedCount = try {
            batch.map { source ->
                pool.submit<Int> { checkSource(context, source) }
            }.sumOf { future ->
                runCatching {
                    future.get(4, java.util.concurrent.TimeUnit.MINUTES)
                }.getOrDefault(0)
            }
        } finally {
            pool.shutdownNow()
        }
        prefs.edit()
            .putLong(KEY_LAST_CHECK, System.currentTimeMillis())
            .putInt(KEY_RUN_COUNT, runCount + 1)
            .apply()
        return notifiedCount
    }

    private data class Episode(
        val id: String,
        val title: String,
        val imageUrl: String?,
        // رابط صوت حلقة البودكاست لفتحها بمشغل التطبيق،
        // ومعرف فيديو يوتيوب لفتحه مضمناً؛ واحد منهما فقط.
        val audioUrl: String? = null,
        val videoId: String? = null,
    )

    private fun checkSource(context: Context, source: JSONObject): Int {
        val sourceId = source.optString("id")
        if (sourceId.isEmpty()) return 0
        val episodes = runCatching { fetchEpisodes(source) }
            .getOrNull()
            ?.takeIf { it.isNotEmpty() }
            ?: return 0
        // الجلب خارج القفل، وقراءة/كتابة المشاهد والمعلن
        // والعرض داخله حتى لا يعلن خيطان الجديد نفسه.
        return synchronized(storeLock) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val seeded = prefs.getBoolean(seededKey(sourceId), false)
        val seen = (prefs.getStringSet(seenKey(sourceId), emptySet()) ?: emptySet())
            .toMutableSet()
        val notified = (prefs.getStringSet(KEY_NOTIFIED, emptySet()) ?: emptySet())
            .toMutableSet()
        var shown = 0
        if (seeded) {
            val fresh = episodes.filter { it.id !in seen && it.id !in notified }
            for (episode in fresh.take(MAX_NOTIFY_PER_SOURCE)) {
                if (notifyNew(context, source, episode)) {
                    shown++
                }
                notified.add(episode.id)
            }
            // ما زاد عن سقف الإشعار يعد مشاهداً صامتاً حتى
            // لا تنهمر إشعارات قديمة دفعة واحدة لاحقاً.
            for (episode in fresh.drop(MAX_NOTIFY_PER_SOURCE)) {
                notified.add(episode.id)
            }
        }
        seen.addAll(episodes.map { it.id })
        prefs.edit()
            .putStringSet(seenKey(sourceId), seen.take(400).toSet())
            .putStringSet(KEY_NOTIFIED, notified.take(1000).toSet())
            .putBoolean(seededKey(sourceId), true)
            .apply()
        shown
        }
    }

    private fun notifyNew(
        context: Context,
        source: JSONObject,
        episode: Episode,
    ): Boolean {
        val sheikh = source.optString("sheikhName")
        val kind = source.optString("kind")
        val headline = when (kind) {
            "podcast" -> "حلقة بودكاست جديدة"
            "playlist" -> "فيديو جديد في قائمة تشغيل"
            else -> "فيديو جديد"
        }
        val bitmap = episode.imageUrl?.let { downloadBitmap(it) }
        return NotificationPoster.show(
            context = context,
            id = 720_000 + (episode.id.hashCode() and 0x3ffff),
            channelId = NotificationChannels.LECTURES,
            title = "$headline: ${episode.title}",
            body = episode.title,
            subText = listOf(sheikh, source.optString("title"))
                .filter { it.isNotEmpty() }
                .joinToString(" · "),
            section = "lectures",
            bigPicture = bitmap,
            // ضغط الإشعار يفتح مكان المحاضرة الجديدة بعينها
            // داخل التطبيق مباشرة، لا قسم المحاضرات وحده:
            // مصدرها وشيخها وحلقتها أو فيديوها بعنوانه.
            openExtras = mapOf(
                "hamish_lecture_source_id" to source.optString("id"),
                "hamish_lecture_sheikh_id" to source.optString("sheikhId"),
                "hamish_lecture_kind" to kind,
                "hamish_lecture_episode_id" to episode.id,
                "hamish_lecture_episode_title" to episode.title,
                "hamish_lecture_audio_url" to (episode.audioUrl ?: ""),
                "hamish_lecture_video_id" to (episode.videoId ?: ""),
            ),
        )
    }

    private fun fetchEpisodes(source: JSONObject): List<Episode> {
        val filter = source.optString("episodeFilter").takeIf { it.isNotEmpty() }
        val episodes = when (source.optString("kind")) {
            "podcast" -> parsePodcast(fetchText(source.optString("url"), false))
            "playlist" -> parseYoutubePage(
                fetchText(
                    "https://www.youtube.com/playlist?list=" +
                        source.optString("playlistId"),
                    true,
                ),
            )
            else -> {
                val channelId = source.optString("channelId")
                val uploads = parseYoutubePage(
                    fetchText(
                        "https://www.youtube.com/playlist?list=UU" +
                            channelId.removePrefix("UC"),
                        true,
                    ),
                )
                val matched = filterEpisodes(uploads, filter)
                if (matched.isNotEmpty() || filter == null) {
                    matched
                } else {
                    val base = source.optString("url")
                        .takeIf { it.contains("/@") }
                        ?: "https://www.youtube.com/channel/$channelId"
                    val searched = parseYoutubePage(
                        fetchText(
                            "$base/search?query=" +
                                URLEncoder.encode(filter, "UTF-8"),
                            true,
                        ),
                    )
                    filterEpisodes(searched, filter).ifEmpty { searched }
                }
            }
        }
        if (filter == null) return episodes
        val matched = filterEpisodes(episodes, filter)
        // بحث القناة الداخلي وحده يعاد كما هو إن خلت
        // العناوين من الاسم؛ بودكاست الضيف لا يعرض غير
        // حلقات الشيخ أبداً.
        return matched.ifEmpty {
            if (source.optString("kind") == "youtube") episodes else emptyList()
        }
    }

    private fun filterEpisodes(
        episodes: List<Episode>,
        filter: String?,
    ): List<Episode> {
        if (filter == null) return episodes
        val needle = normalizeArabic(filter)
        return episodes.filter { normalizeArabic(it.title).contains(needle) }
    }

    private fun normalizeArabic(text: String): String = text
        .replace(Regex("[\\u064B-\\u065F\\u0670\\u0640]"), "")
        .replace(Regex("[أإآ]"), "ا")
        .replace('ى', 'ي')
        .replace('ة', 'ه')
        .replace('ؤ', 'و')
        .replace('ئ', 'ي')
        .replace(Regex("\\s+"), " ")
        .trim()
        .lowercase()

    private fun fetchText(url: String, youtubePage: Boolean): String {
        var lastError: Exception? = null
        for (attempt in 0..1) {
            var connection: HttpURLConnection? = null
            try {
                connection = (URL(url).openConnection() as HttpURLConnection).apply {
                    connectTimeout = 20_000
                    readTimeout = 45_000
                    instanceFollowRedirects = true
                    setRequestProperty(
                        "User-Agent",
                        if (youtubePage) {
                            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) " +
                                "AppleWebKit/537.36 (KHTML, like Gecko) " +
                                "Chrome/126.0 Safari/537.36"
                        } else {
                            "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 " +
                                "(KHTML, like Gecko) Chrome/126.0 Mobile " +
                                "Safari/537.36 HamishAlmushaf"
                        },
                    )
                    setRequestProperty("Accept-Language", "ar,en")
                    setRequestProperty("Accept-Encoding", "gzip")
                }
                val code = connection.responseCode
                if (code !in 200..299) {
                    throw IllegalStateException("HTTP $code")
                }
                val stream = if (connection.contentEncoding?.contains("gzip") == true) {
                    GZIPInputStream(connection.inputStream)
                } else {
                    connection.inputStream
                }
                val text = BufferedReader(InputStreamReader(stream, "UTF-8"))
                    .use { it.readText() }
                if (text.length > 10 * 1024 * 1024) {
                    throw IllegalStateException("feed too large")
                }
                return text
            } catch (error: Exception) {
                lastError = error
                if (attempt == 0) Thread.sleep(900)
            } finally {
                connection?.disconnect()
            }
        }
        throw lastError ?: IllegalStateException("fetch failed")
    }

    private fun downloadBitmap(url: String): Bitmap? = runCatching {
        var connection: HttpURLConnection? = null
        try {
            connection = (URL(url).openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 15_000
                instanceFollowRedirects = true
            }
            if (connection.responseCode !in 200..299) return null
            connection.inputStream.use { BitmapFactory.decodeStream(it) }
        } finally {
            connection?.disconnect()
        }
    }.getOrNull()

    /** حلقات بودكاست من RSS: عنوان ومعرف وصورة. */
    private fun parsePodcast(xml: String): List<Episode> {
        val feedImage = imageUrl(xml.substringBefore("<item"))
        val itemPattern = Regex("<(item|entry)[\\s>](.*?)</\\1>", RegexOption.DOT_MATCHES_ALL)
        val episodes = mutableListOf<Episode>()
        val seen = mutableSetOf<String>()
        for (match in itemPattern.findAll(xml)) {
            val body = match.groupValues[2]
            val title = tagText(body, "title") ?: continue
            val audio = Regex(
                "<enclosure[^>]*\\burl\\s*=\\s*(?:\"([^\"]+)\"|'([^']+)')",
                RegexOption.IGNORE_CASE,
            ).find(body)?.let { it.groupValues[1].ifEmpty { it.groupValues[2] } }
                ?: continue
            val id = tagText(body, "guid") ?: audio
            if (seen.add(id)) {
                episodes.add(
                    Episode(
                        id,
                        title,
                        imageUrl(body) ?: feedImage,
                        audioUrl = audio,
                    ),
                )
            }
        }
        return episodes
    }

    private fun imageUrl(body: String): String? {
        for (pattern in listOf(
            Regex(
                "<itunes:image[^>]*\\bhref\\s*=\\s*(?:\"([^\"]+)\"|'([^']+)')",
                RegexOption.IGNORE_CASE,
            ),
            Regex(
                "<media:thumbnail[^>]*\\burl\\s*=\\s*(?:\"([^\"]+)\"|'([^']+)')",
                RegexOption.IGNORE_CASE,
            ),
        )) {
            val match = pattern.find(body) ?: continue
            val url = match.groupValues[1].ifEmpty { match.groupValues[2] }
            if (url.startsWith("http")) return decodeXml(url)
        }
        return null
    }

    private fun tagText(body: String, tag: String): String? {
        val match = Regex(
            "<${Regex.escape(tag)}(?:\\s[^>]*)?>(.*?)</${Regex.escape(tag)}>",
            RegexOption.DOT_MATCHES_ALL,
        ).find(body) ?: return null
        val text = decodeXml(
            match.groupValues[1]
                .replace(Regex("<!\\[CDATA\\[(.*?)\\]\\]>", RegexOption.DOT_MATCHES_ALL), "$1"),
        ).trim()
        return text.ifEmpty { null }
    }

    private fun decodeXml(text: String): String = text
        .replace("&amp;", "&")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&quot;", "\"")
        .replace("&apos;", "'")
        .replace("&nbsp;", " ")

    /** فيديوهات صفحة يوتيوب الرسمية من ytInitialData. */
    private fun parseYoutubePage(html: String): List<Episode> {
        val marker = html.indexOf("var ytInitialData = ")
        if (marker < 0) return emptyList()
        val start = html.indexOf('{', marker)
        if (start < 0) return emptyList()
        val data = runCatching {
            JSONTokener(html.substring(start)).nextValue()
        }.getOrNull() ?: return emptyList()
        val episodes = mutableListOf<Episode>()
        val seen = mutableSetOf<String>()
        fun add(id: String?, title: String?) {
            if (id != null && title != null && title.isNotBlank() &&
                Regex("^[A-Za-z0-9_-]{11}$").matches(id) && seen.add(id)
            ) {
                episodes.add(
                    Episode(
                        id,
                        title.replace(Regex("\\s+"), " ").trim(),
                        "https://i.ytimg.com/vi/$id/hqdefault.jpg",
                        videoId = id,
                    ),
                )
            }
        }
        fun walk(node: Any?) {
            when (node) {
                is JSONObject -> {
                    node.optJSONObject("lockupViewModel")?.let { lockup ->
                        val type = lockup.optString("contentType")
                        if (type == "LOCKUP_CONTENT_TYPE_VIDEO" ||
                            type == "LOCKUP_CONTENT_TYPE_SHORT"
                        ) {
                            add(
                                lockup.optString("contentId").ifEmpty { null },
                                lockup.optJSONObject("metadata")
                                    ?.optJSONObject("lockupMetadataViewModel")
                                    ?.optJSONObject("title")
                                    ?.optString("content"),
                            )
                        }
                    }
                    node.optJSONObject("shortsLockupViewModel")?.let { shorts ->
                        var videoId: String? = null
                        fun findEndpoint(inner: Any?) {
                            if (videoId != null) return
                            when (inner) {
                                is JSONObject -> {
                                    inner.optJSONObject("reelWatchEndpoint")?.let {
                                        videoId = it.optString("videoId")
                                            .ifEmpty { null }
                                    }
                                    val keys = inner.keys()
                                    while (keys.hasNext()) findEndpoint(inner.opt(keys.next()))
                                }
                                is JSONArray -> {
                                    for (i in 0 until inner.length()) {
                                        findEndpoint(inner.opt(i))
                                    }
                                }
                            }
                        }
                        findEndpoint(shorts.optJSONObject("onTap"))
                        val title = shorts.optJSONObject("overlayMetadata")
                            ?.optJSONObject("primaryText")
                            ?.optString("content")
                            ?: shorts.optString("accessibilityText")
                                .split(Regex(",\\s*\\d")).firstOrNull()
                        add(videoId, title)
                    }
                    for (key in listOf(
                        "videoRenderer",
                        "playlistVideoRenderer",
                        "gridVideoRenderer",
                    )) {
                        node.optJSONObject(key)?.let { renderer ->
                            add(
                                renderer.optString("videoId").ifEmpty { null },
                                rendererText(renderer.optJSONObject("title")),
                            )
                        }
                    }
                    val keys = node.keys()
                    while (keys.hasNext()) walk(node.opt(keys.next()))
                }
                is JSONArray -> {
                    for (i in 0 until node.length()) walk(node.opt(i))
                }
            }
        }
        walk(data)
        return episodes
    }

    private fun rendererText(node: JSONObject?): String? {
        if (node == null) return null
        node.optString("simpleText").takeIf { it.isNotEmpty() }?.let { return it }
        val runs = node.optJSONArray("runs") ?: return null
        val builder = StringBuilder()
        for (i in 0 until runs.length()) {
            builder.append(runs.optJSONObject(i)?.optString("text") ?: "")
        }
        return builder.toString().ifEmpty { null }
    }
}

/** خدمة الفحص الدوري؛ العمل على خيط خلفي وحده. */
class LectureSyncJobService : JobService() {

    @Volatile
    private var stopped = false

    override fun onStartJob(params: JobParameters?): Boolean {
        stopped = false
        Thread {
            runCatching { LectureFeedSync.checkNow(applicationContext) }
            if (!stopped) {
                jobFinished(params, false)
            }
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean {
        stopped = true
        return true
    }
}
