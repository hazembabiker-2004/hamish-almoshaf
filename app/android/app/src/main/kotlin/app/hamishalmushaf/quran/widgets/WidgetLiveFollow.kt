package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.graphics.Color
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.BackgroundColorSpan
import android.text.style.ForegroundColorSpan
import android.text.style.StyleSpan
import app.hamishalmushaf.quran.audio.AudioEngine
import java.io.File
import java.util.concurrent.Executors
import java.util.zip.GZIPInputStream
import org.json.JSONObject

/**
 * تتبع التلاوة الحي في ودجت التلاوة، بنفس منطق المصحف
 * حرفياً (lib/features/reciters/live_follow.dart): آية
 * جارية وكلمة جارية ومسح تظليل داخل الكلمة حرفاً حرفاً.
 *
 * مصادر الصدق نفسها في المصحف، بلا ادعاء توقيت لا يوجد:
 * - مقطع آية واحدة (ayahNumber معروف): الآية بعينها،
 *   وكسرها من موضع المقطع ومدته.
 * - سورة كاملة لشيخ آية بآية من الثلاثة وتوقيتاته
 *   الموثقة مخزنة محلياً (جلبها Dart مرة واحدة في
 *   FlutterSharedPreferences): الآية من توقيتات المصدر
 *   نفسه، وكسرها داخل مقطعها الموثق.
 * - سورة كاملة لغيرهم: تقدير متناسب بوزن حروف الآيات
 *   كما في المصحف، ويعرض «تقريباً» بصدق.
 * داخل الآية لا توقيت كلمة موثق لأحد، فتوزع مدتها على
 * كلماتها بوزن حروف كل كلمة، وداخل الكلمة على عناقيد
 * حروفها بالتساوي، تماماً كمسح المصحف.
 *
 * نص الآيات من بذرة المصحف نفسها في الحزمة
 * (flutter_assets/assets/quran_seed.db.gz): تفك مرة
 * واحدة في الخلفية إلى ملف خاص بالتطبيق وتقرأ قراءة
 * فقط، فلا يحتاج الودجت فتح التطبيق ولا كتابة Dart.
 * تعذر أي مصدر يعيد null فيعرض الودجت سورة وقارئاً
 * وتقدماً بلا تتبع مدّعى.
 *
 * حدود أندرويد بصدق: الودجت قصاصة RemoteViews ساكنة،
 * لا رسم إطار بإطار ولا تدرج مسح داخل الحرف كما في
 * المصحف. أقصى ما يسمح به بصدق إعادة رسم القصاصة عند
 * تبدل الحرف الجاري (نبض WidgetPlayerBridge كل ٥٠٠ms
 * أثناء التشغيل وحده وبوجود ودجت تلاوة)، فيتحرك
 * التظليل حرفاً حرفاً بخطوات مرئية لا انسياب ستين
 * إطاراً، ويقف بوقوف القارئ فوراً.
 */
internal object WidgetLiveFollow {

    /** حالة تتبع واحدة جاهزة للعرض في أي مقاس ودجت. */
    data class State(
        val surah: Int,
        /** رقم الآية، و0 للبسملة حيث توجد. */
        val ayah: Int,
        val ayahText: String,
        val wordIndex: Int,
        val wordCount: Int,
        /** كسر تقدم الكلمة الجارية وحدها 0..1. */
        val wordFraction: Double,
        /** كسر تقدم الآية الجارية كلها 0..1. */
        val segmentFraction: Double,
        /** تقدير متناسب لا توقيت مصدر؛ يعرض «تقريباً». */
        val estimated: Boolean,
    ) {
        /** بصمة تبدل مرئي: آية أو كلمة أو حرف جارٍ. */
        fun visibleKey(): String {
            val words = ayahWords(ayahText)
            val clusters = words.getOrNull(wordIndex)
                ?.let { letterClusters(it).size } ?: 0
            val letter = (wordFraction * clusters).toInt()
            return "$surah:$ayah:$wordIndex:$letter:$estimated"
        }
    }

    // مشايخ آية بآية الثلاثة: معرّف الكتالوج إلى معرّف
    // ملف التوقيتات، كما في AyahTeacher في Dart حرفياً.
    private val TEACHER_MIRROR_IDS = mapOf(
        "teacher-mohamed-othman-haj-ali" to "hajali",
        "teacher-ahmed-mohamed-taher" to "taher",
        "teacher-abdul-halim-hussein" to "halim",
    )

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler by lazy { Handler(Looper.getMainLooper()) }

    // مخزنات ذاكرة عمر العملية: نصوص سورة واحدة أخيرة
    // ومقاطع توقيتات سورة واحدة أخيرة، فلا ذاكرة تتضخم.
    @Volatile private var cachedSurah: Int = -1
    @Volatile private var cachedAyahs: List<String> = emptyList()
    @Volatile private var cachedBasmala: String = ""
    @Volatile private var cachedTimingsKey: String = ""
    @Volatile private var cachedSegments: List<Triple<Int, Long, Long>> =
        emptyList()
    @Volatile private var preparingKey: String = ""

    /**
     * يحسب التتبع الآن من المخزن إن حضر، وإلا يبدأ تحضيره
     * في الخلفية وينادي [onReady] على الخيط الرئيسي عند
     * حضوره ليعاد النشر، ويعيد null الآن بلا انتظار.
     */
    fun compute(
        context: Context,
        track: AudioEngine.Track,
        relativePositionMs: Int,
        relativeDurationMs: Int,
        onReady: () -> Unit = {},
    ): State? {
        val surah = track.surahNumber ?: return null
        if (surah !in 1..114) return null
        val ayahs = ayahsFor(context, surah, track, onReady) ?: return null
        val ayahNumber = track.ayahNumber
        if (ayahNumber != null) {
            // مقطع آية واحدة: الآية بعينها وكسرها من المقطع.
            val text = when {
                ayahNumber == 0 -> cachedBasmala
                ayahNumber in 1..ayahs.size -> ayahs[ayahNumber - 1]
                else -> return null
            }
            if (text.isBlank()) return null
            val fraction = fractionOf(relativePositionMs, relativeDurationMs)
            return stateOf(surah, ayahNumber, text, fraction, estimated = false)
        }
        if (relativeDurationMs <= 0) return null
        // موضع مطلق داخل ملف السورة: المقطع المقصوص يبدأ
        // من clipStart، والسورة الكاملة من صفرها.
        val absoluteMs = (track.clipStartMs ?: 0) + relativePositionMs
        val segments = segmentsFor(context, surah, track, onReady)
        if (segments != null && segments.isNotEmpty()) {
            // توقيتات المصدر الموثقة: آخر مقطع بدأ قبل
            // الموضع أو عنده، كما ayahAt في Dart.
            var current = segments.first()
            for (segment in segments) {
                if (absoluteMs < segment.second) break
                current = segment
            }
            val text = when {
                current.first == 0 -> cachedBasmala
                current.first in 1..ayahs.size -> ayahs[current.first - 1]
                else -> return null
            }
            if (text.isBlank()) return null
            val span = (current.third - current.second).coerceAtLeast(1L)
            val fraction = ((absoluteMs - current.second).toDouble() / span)
                .coerceIn(0.0, 1.0)
            return stateOf(surah, current.first, text, fraction, estimated = false)
        }
        // لا توقيتات موثقة: تقدير المصحف المتناسب بوزن
        // حروف الآيات على مدة السورة كلها.
        val weights = ayahs.map { ayahWeight(it) }
        val fraction = fractionOf(relativePositionMs, relativeDurationMs)
        val (index, ayahFraction) = estimateAyahAt(weights, fraction)
        if (index !in ayahs.indices) return null
        return stateOf(
            surah,
            index + 1,
            ayahs[index],
            ayahFraction,
            estimated = true,
        )
    }

    private fun stateOf(
        surah: Int,
        ayah: Int,
        text: String,
        segmentFraction: Double,
        estimated: Boolean,
    ): State? {
        val words = ayahWords(text)
        if (words.isEmpty()) return null
        val (wordIndex, wordFraction) = wordSweepAt(words, segmentFraction)
        return State(
            surah = surah,
            ayah = ayah,
            ayahText = text,
            wordIndex = wordIndex,
            wordCount = words.size,
            wordFraction = wordFraction,
            segmentFraction = segmentFraction.coerceIn(0.0, 1.0),
            estimated = estimated,
        )
    }

    /** سطر التتبع: آية وكلمة جارية، و«تقريباً» عند التقدير. */
    fun label(state: State, playing: Boolean): String {
        val place = if (state.ayah == 0) {
            "البسملة"
        } else {
            "الآية ${arabicDigits(state.ayah)}"
        }
        val word = "الكلمة ${arabicDigits(state.wordIndex + 1)}" +
            " من ${arabicDigits(state.wordCount)}"
        val head = if (playing) "تُتلى الآن · " else ""
        val tail = if (state.estimated) " · تقريباً" else ""
        return "$head$place · $word$tail"
    }

    /**
     * نص الآية مظللاً كالمصحف: ما نطق مذهب، والكلمة
     * الجارية يمسحها التظليل حرفاً حرفاً (حروف اكتملت
     * بلون المسجد، والحرف الجاري بخلفية ضبابية وعريض،
     * وما لم يبلغ بحبره)، وما بعدها بحبره، ورقم الآية
     * مزخرفاً في آخرها. الآيات الطويلة تعرض نافذة كلمات
     * حول الجارية بعلامة حذف صادقة فلا يقطع القصّ
     * الكلمة الجارية أبداً مهما طالت الآية أو صغر الودجت.
     */
    fun spanned(state: State, windowWords: Int, dark: Boolean): CharSequence {
        val words = ayahWords(state.ayahText)
        if (words.isEmpty()) return state.ayahText
        val window = windowWords.coerceAtLeast(3)
        val start = (state.wordIndex - 2)
            .coerceIn(0, (words.size - window).coerceAtLeast(0))
        val end = (start + window).coerceAtMost(words.size)
        val ink = if (dark) Color.rgb(0xE8, 0xE2, 0xD2)
        else Color.rgb(0x2B, 0x21, 0x18)
        val done = if (dark) Color.rgb(0xE3, 0xC5, 0x78)
        else Color.rgb(0x7A, 0x5A, 0x1E)
        val swept = if (dark) Color.rgb(0xA8, 0xD8, 0xBC)
        else Color.rgb(0x0E, 0x3D, 0x28)
        val mist = if (dark) Color.argb(0x55, 0xA8, 0xD8, 0xBC)
        else Color.argb(0x66, 0xB9, 0xD8, 0xC4)
        val builder = SpannableStringBuilder()
        if (start > 0) builder.append("… ")
        for (i in start until end) {
            if (i > start) builder.append(' ')
            val wordStart = builder.length
            builder.append(words[i])
            val wordEnd = builder.length
            when {
                i < state.wordIndex -> builder.setSpan(
                    ForegroundColorSpan(done),
                    wordStart, wordEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
                i > state.wordIndex -> builder.setSpan(
                    ForegroundColorSpan(ink),
                    wordStart, wordEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                )
                else -> {
                    // مسح حرفاً حرفاً داخل الكلمة الجارية:
                    // عناقيد حروفها بعلاماتها، كل عنقود
                    // بحسب كسره كما letterSweep في Dart.
                    val clusters = letterClusters(words[i])
                    val sweep = letterSweep(words[i], state.wordFraction)
                    var offset = wordStart
                    for (c in clusters.indices) {
                        val clusterEnd = offset + clusters[c].length
                        val value = sweep.getOrElse(c) { 0.0 }
                        when {
                            value >= 1.0 -> builder.setSpan(
                                ForegroundColorSpan(swept),
                                offset, clusterEnd,
                                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                            )
                            value > 0.0 -> {
                                builder.setSpan(
                                    ForegroundColorSpan(swept),
                                    offset, clusterEnd,
                                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                                )
                                builder.setSpan(
                                    BackgroundColorSpan(mist),
                                    offset, clusterEnd,
                                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                                )
                                builder.setSpan(
                                    StyleSpan(Typeface.BOLD),
                                    offset, clusterEnd,
                                    Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                                )
                            }
                            else -> builder.setSpan(
                                ForegroundColorSpan(ink),
                                offset, clusterEnd,
                                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
                            )
                        }
                        offset = clusterEnd
                    }
                }
            }
        }
        if (end < words.size) builder.append(" …")
        if (state.ayah > 0) {
            val ornamentStart = builder.length
            builder.append("  ﴿${arabicDigits(state.ayah)}﴾")
            builder.setSpan(
                ForegroundColorSpan(done),
                ornamentStart, builder.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
        return builder
    }

    // ---- عقد التفضيلات: لقطة آخر تتبع لعرض ما بعد موت العملية ----

    fun writeTo(editor: SharedPreferences.Editor, state: State?) {
        if (state == null) {
            editor.remove("recitation_follow_surah")
                .remove("recitation_follow_ayah")
                .remove("recitation_follow_ayah_text")
                .remove("recitation_follow_word_index")
                .remove("recitation_follow_word_fraction_milli")
                .remove("recitation_follow_segment_fraction_milli")
                .remove("recitation_follow_estimated")
            return
        }
        editor.putInt("recitation_follow_surah", state.surah)
            .putInt("recitation_follow_ayah", state.ayah)
            .putString("recitation_follow_ayah_text", state.ayahText)
            .putInt("recitation_follow_word_index", state.wordIndex)
            .putInt(
                "recitation_follow_word_fraction_milli",
                (state.wordFraction * 1000).toInt(),
            )
            .putInt(
                "recitation_follow_segment_fraction_milli",
                (state.segmentFraction * 1000).toInt(),
            )
            .putBoolean("recitation_follow_estimated", state.estimated)
    }

    /** لقطة التتبع المحفوظة؛ تعرض متوقفة بصدق إن ماتت العملية. */
    fun fromPrefs(prefs: SharedPreferences): State? {
        val text = prefs.getString("recitation_follow_ayah_text", null)
            ?.takeIf { it.isNotBlank() } ?: return null
        val words = ayahWords(text)
        if (words.isEmpty()) return null
        return State(
            surah = prefs.getInt("recitation_follow_surah", 0),
            ayah = prefs.getInt("recitation_follow_ayah", 0),
            ayahText = text,
            wordIndex = prefs.getInt("recitation_follow_word_index", 0)
                .coerceIn(0, words.size - 1),
            wordCount = words.size,
            wordFraction = prefs.getInt(
                "recitation_follow_word_fraction_milli", 0,
            ) / 1000.0,
            segmentFraction = prefs.getInt(
                "recitation_follow_segment_fraction_milli", 0,
            ) / 1000.0,
            estimated = prefs.getBoolean("recitation_follow_estimated", false),
        )
    }

    // ---- تحضير المصادر في الخلفية ----

    private fun ayahsFor(
        context: Context,
        surah: Int,
        track: AudioEngine.Track,
        onReady: () -> Unit,
    ): List<String>? {
        if (cachedSurah == surah && cachedAyahs.isNotEmpty()) {
            return cachedAyahs
        }
        prepare(context, surah, track, onReady)
        return null
    }

    private fun segmentsFor(
        context: Context,
        surah: Int,
        track: AudioEngine.Track,
        onReady: () -> Unit,
    ): List<Triple<Int, Long, Long>>? {
        val mirrorId = TEACHER_MIRROR_IDS[track.reciterId] ?: return null
        val key = "$mirrorId:$surah"
        if (cachedTimingsKey == key) return cachedSegments
        prepare(context, surah, track, onReady)
        return null
    }

    private fun prepare(
        context: Context,
        surah: Int,
        track: AudioEngine.Track,
        onReady: () -> Unit,
    ) {
        val mirrorId = TEACHER_MIRROR_IDS[track.reciterId]
        val key = "$surah:${mirrorId.orEmpty()}"
        synchronized(this) {
            if (preparingKey == key) return
            preparingKey = key
        }
        val appContext = context.applicationContext
        executor.execute {
            var loaded = false
            try {
                if (cachedSurah != surah || cachedAyahs.isEmpty()) {
                    val ayahs = loadSurahAyahs(appContext, surah)
                    if (ayahs.isNotEmpty()) {
                        cachedAyahs = ayahs
                        cachedSurah = surah
                        loaded = true
                    }
                    if (cachedBasmala.isBlank()) {
                        cachedBasmala =
                            loadSurahAyahs(appContext, 1).firstOrNull().orEmpty()
                    }
                }
                if (mirrorId != null) {
                    val timingsKey = "$mirrorId:$surah"
                    if (cachedTimingsKey != timingsKey) {
                        cachedSegments =
                            loadSegments(appContext, mirrorId, surah)
                        cachedTimingsKey = timingsKey
                        loaded = true
                    }
                }
            } catch (_: Throwable) {
                // تعذر مصدر لا يعرض تتبعاً مدّعى؛ يعاد عند
                // النشر التالي لأن preparingKey يفرغ تحت.
            } finally {
                synchronized(this) {
                    if (preparingKey == key) preparingKey = ""
                }
            }
            if (loaded) mainHandler.post(onReady)
        }
    }

    /**
     * آيات سورة من بذرة المصحف في الحزمة: تفك مرة واحدة
     * إلى ملف خاص (كتابة ذرية بملف مؤقت ثم نقل) وتفتح
     * قراءة فقط. أي تعذر يعيد فارغاً بلا نص مخترع.
     */
    private fun loadSurahAyahs(context: Context, surah: Int): List<String> {
        val dbFile = seedFile(context) ?: return emptyList()
        val db = try {
            SQLiteDatabase.openDatabase(
                dbFile.absolutePath,
                null,
                SQLiteDatabase.OPEN_READONLY,
            )
        } catch (_: Throwable) {
            return emptyList()
        }
        try {
            db.rawQuery(
                "SELECT text_uthmani FROM ayahs WHERE surah_id = ?" +
                    " ORDER BY ayah_no",
                arrayOf(surah.toString()),
            ).use { cursor ->
                val ayahs = ArrayList<String>()
                while (cursor.moveToNext()) {
                    ayahs.add(cursor.getString(0).orEmpty())
                }
                return ayahs
            }
        } catch (_: Throwable) {
            return emptyList()
        } finally {
            db.close()
        }
    }

    private fun seedFile(context: Context): File? {
        val target = File(context.filesDir, "widget_follow_seed.db")
        if (target.isFile && target.length() > 100_000L) return target
        val temp = File(context.filesDir, "widget_follow_seed.db.tmp")
        return try {
            val input = listOf(
                "flutter_assets/assets/quran_seed.db.gz",
                "assets/quran_seed.db.gz",
            ).firstNotNullOfOrNull { path ->
                try {
                    context.assets.open(path)
                } catch (_: Throwable) {
                    null
                }
            } ?: return null
            input.use { raw ->
                GZIPInputStream(raw).use { gzip ->
                    temp.outputStream().use { out -> gzip.copyTo(out) }
                }
            }
            if (temp.length() <= 100_000L) {
                temp.delete()
                return null
            }
            if (target.exists()) target.delete()
            if (!temp.renameTo(target)) {
                temp.copyTo(target, overwrite = true)
                temp.delete()
            }
            target
        } catch (_: Throwable) {
            temp.delete()
            null
        }
    }

    /**
     * مقاطع توقيتات شيخ لسورة واحدة من النص المخزن محلياً
     * (مفتاح Dart نفسه في FlutterSharedPreferences):
     * بسملة 0 ثم الآيات، بداية ونهاية بالملي ثانية.
     * غياب التخزين أو فساده يعيد فارغاً فيعمل التقدير
     * المتناسب بصدق كما في المصحف قبل حضور التوقيتات.
     */
    private fun loadSegments(
        context: Context,
        mirrorId: String,
        surah: Int,
    ): List<Triple<Int, Long, Long>> {
        return try {
            val flutterPrefs = context.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            val text = flutterPrefs.getString(
                "flutter.ayah_timings_v1_$mirrorId",
                null,
            ) ?: return emptyList()
            val root = JSONObject(text)
            if (root.optString("id") != mirrorId) return emptyList()
            if (root.optString("unit") != "seconds") return emptyList()
            val sura = root.optJSONObject("suras")
                ?.optJSONObject(surah.toString().padStart(3, '0'))
                ?: return emptyList()
            val segments = ArrayList<Triple<Int, Long, Long>>()
            fun add(ayah: Int, raw: Any?) {
                val pair = raw as? org.json.JSONArray ?: return
                if (pair.length() != 2) return
                val start = (pair.optDouble(0) * 1000).toLong()
                val end = (pair.optDouble(1) * 1000).toLong()
                if (start >= 0 && end > start) {
                    segments.add(Triple(ayah, start, end))
                }
            }
            add(0, sura.opt("basmala"))
            val ayat = sura.optJSONObject("ayat") ?: return emptyList()
            val keys = ayat.keys().asSequence()
                .mapNotNull { it.toIntOrNull() }.sorted().toList()
            for (ayah in keys) add(ayah, ayat.opt(ayah.toString()))
            segments.sortedBy { it.second }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    // ---- حساب live_follow.dart نفسه، منقولاً بلا تغيير منطق ----

    internal fun ayahWords(text: String): List<String> =
        text.split(' ').filter { it.isNotEmpty() }

    internal fun wordWeight(word: String): Int {
        var letters = 0
        for (rune in word.codePoints().toArray()) {
            if ((rune in 0x0621..0x064A) || (rune in 0x066E..0x06D3)) {
                letters++
            }
        }
        return if (letters < 2) 2 else letters
    }

    internal fun ayahWeight(text: String): Int {
        val total = ayahWords(text).sumOf { wordWeight(it) }
        return if (total < 2) 2 else total
    }

    internal fun wordSweepAt(
        words: List<String>,
        fraction: Double,
    ): Pair<Int, Double> {
        if (words.isEmpty()) return -1 to 0.0
        val clamped = fraction.coerceIn(0.0, 1.0)
        val weights = words.map { wordWeight(it) }
        val total = weights.sum().coerceAtLeast(1)
        var done = 0
        for (i in weights.indices) {
            val start = done.toDouble() / total
            done += weights[i]
            val end = done.toDouble() / total
            if (clamped < end || i == weights.lastIndex) {
                val within = if (end <= start) 1.0
                else (clamped - start) / (end - start)
                return i to within.coerceIn(0.0, 1.0)
            }
        }
        return words.lastIndex to 1.0
    }

    internal fun letterClusters(word: String): List<String> {
        val clusters = ArrayList<String>()
        for (rune in word.codePoints().toArray()) {
            val mark = (rune in 0x064B..0x065F) || rune == 0x0670 ||
                (rune in 0x06D6..0x06ED) || rune == 0x0640
            val ch = String(Character.toChars(rune))
            if (mark && clusters.isNotEmpty()) {
                clusters[clusters.lastIndex] = clusters.last() + ch
            } else {
                clusters.add(ch)
            }
        }
        return clusters
    }

    internal fun letterSweep(word: String, wordFraction: Double): List<Double> {
        val clusters = letterClusters(word)
        if (clusters.isEmpty()) return emptyList()
        val swept = wordFraction.coerceIn(0.0, 1.0) * clusters.size
        return clusters.indices.map { (swept - it).coerceIn(0.0, 1.0) }
    }

    internal fun estimateAyahAt(
        ayahWeights: List<Int>,
        fraction: Double,
    ): Pair<Int, Double> {
        if (ayahWeights.isEmpty()) return -1 to 0.0
        val total = ayahWeights.sum()
        if (total <= 0) return 0 to 0.0
        val clamped = fraction.coerceIn(0.0, 1.0)
        var done = 0
        for (i in ayahWeights.indices) {
            val start = done.toDouble() / total
            done += ayahWeights[i]
            val end = done.toDouble() / total
            if (clamped < end || i == ayahWeights.lastIndex) {
                val within = if (end <= start) 1.0
                else (clamped - start) / (end - start)
                return i to within.coerceIn(0.0, 1.0)
            }
        }
        return ayahWeights.lastIndex to 1.0
    }

    private fun fractionOf(positionMs: Int, durationMs: Int): Double {
        if (durationMs <= 0) return 0.0
        return (positionMs.toDouble() / durationMs).coerceIn(0.0, 1.0)
    }
}
