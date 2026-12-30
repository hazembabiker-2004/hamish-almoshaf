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
 * تتبع التلاوة الحي في ودجت التلاوة وحده (الهاتف كما هو):
 * الآية التي يقرأها القارئ الآن فقط، كاملة، مظللة كلها
 * دفعة واحدة — لا مسح حرفاً حرفاً ولا كلمة كلمة في
 * الودجت، ولا نافذة كلمات تقص الآية الطويلة.
 *
 * مصادر الصدق نفسها في المصحف، بلا ادعاء توقيت لا يوجد:
 * - مقطع آية واحدة (ayahNumber معروف): الآية بعينها.
 * - سورة كاملة لشيخ آية بآية من الثلاثة وتوقيتاته
 *   الموثقة مخزنة محلياً (جلبها Dart مرة واحدة في
 *   FlutterSharedPreferences): الآية من توقيتات المصدر
 *   نفسه.
 * - سورة كاملة لغيرهم: تقدير متناسب بوزن حروف الآيات
 *   كما في المصحف، ويعرض «تقريباً» بصدق.
 *
 * نص الآيات من بذرة المصحف نفسها في الحزمة
 * (flutter_assets/assets/quran_seed.db.gz): تفك مرة
 * واحدة في الخلفية إلى ملف خاص بالتطبيق وتقرأ قراءة
 * فقط، فلا يحتاج الودجت فتح التطبيق ولا كتابة Dart.
 * تعذر أي مصدر يعيد null فيعرض الودجت قارئاً وسورة
 * ورقم آية باختصار بلا تتبع مدّعى.
 *
 * الآية كاملة في أي حجم: لا maxLines ولا ellipsize ولا
 * نافذة في التخطيط، ونص الآية يأخذ كل المساحة الباقية
 * (layout_weight)، وحجم خطه يحسب بقياس عرضه الفعلي
 * على مساحة الودجت الحقيقية ([fitTextSizeSp]) فيصغر
 * للآية الطويلة أو الودجت الصغير ويكبر كلما كبّر
 * المستخدم الودجت من أي جهة (يعاد الحساب عند كل نبض
 * وعند كل تحجيم)، فلا تقص آية ولا تفيض عن مساحتها.
 *
 * حدود أندرويد بصدق: الودجت قصاصة RemoteViews ساكنة
 * يعاد رسمها عند تبدل الآية (نبض WidgetPlayerBridge
 * كل ٥٠٠ms أثناء التشغيل وحده وبوجود ودجت تلاوة)،
 * فيتبدل التظليل آية آية متزامناً مع القارئ، ويقف
 * النبض بوقوف القارئ. وفي أصغر خلية ممكنة مع أطول
 * آية (البقرة ٢٨٢) يصغر الخط إلى حدّه الأدنى لتبقى
 * الآية كاملة؛ قراءتها المريحة عندئذ بتكبير الودجت،
 * فيكبر الخط وحده فوراً.
 */
internal object WidgetLiveFollow {

    /** حالة تتبع واحدة: الآية الجارية كاملة وحدها. */
    data class State(
        val surah: Int,
        /** رقم الآية، و0 للبسملة حيث توجد. */
        val ayah: Int,
        val ayahText: String,
        /** تقدير متناسب لا توقيت مصدر؛ يعرض «تقريباً». */
        val estimated: Boolean,
    ) {
        /** بصمة تبدل مرئي: الآية الجارية وحدها. */
        fun visibleKey(): String = "$surah:$ayah:$estimated"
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
    @Volatile private var prepareFailedKey: String = ""
    @Volatile private var prepareFailedAtMillis: Long = 0L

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
            // مقطع آية واحدة: الآية بعينها كاملة.
            val text = when {
                ayahNumber == 0 -> cachedBasmala
                ayahNumber in 1..ayahs.size -> ayahs[ayahNumber - 1]
                else -> return null
            }
            return stateOf(surah, ayahNumber, text, estimated = false)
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
            return stateOf(surah, current.first, text, estimated = false)
        }
        // لا توقيتات موثقة: تقدير المصحف المتناسب بوزن
        // حروف الآيات على مدة السورة كلها.
        val weights = ayahs.map { ayahWeight(it) }
        val fraction = fractionOf(relativePositionMs, relativeDurationMs)
        val index = estimateAyahIndex(weights, fraction)
        if (index !in ayahs.indices) return null
        return stateOf(surah, index + 1, ayahs[index], estimated = true)
    }

    private fun stateOf(
        surah: Int,
        ayah: Int,
        text: String,
        estimated: Boolean,
    ): State? {
        if (text.isBlank()) return null
        return State(
            surah = surah,
            ayah = ayah,
            ayahText = text,
            estimated = estimated,
        )
    }

    /** وصف التتبع لقارئ الشاشة: الآية وحدها، و«تقريباً» عند التقدير. */
    fun label(state: State, playing: Boolean): String {
        val place = if (state.ayah == 0) {
            "البسملة"
        } else {
            "الآية ${arabicDigits(state.ayah)}"
        }
        val head = if (playing) "تُتلى الآن · " else ""
        val tail = if (state.estimated) " · تقريباً" else ""
        return "$head$place$tail"
    }

    /**
     * نص الآية الجارية كاملاً مظللاً كلُّه دفعة واحدة:
     * خلفية ضبابية ولون مسجد وعريض على الآية بأكملها من
     * أول حرف لآخر حرف، ورقمها مزخرفاً مذهباً في آخرها.
     * لا نافذة كلمات ولا حذف ولا مسح داخل الآية مهما
     * طالت؛ ملاءمة المساحة بحجم الخط وحده
     * ([fitTextSizeSp]) لا بقص النص أبداً.
     */
    fun spanned(state: State, dark: Boolean): CharSequence {
        // هوية بطاقة الصلاة القادمة في صفحة المواقيت
        // نفسها: ضباب هادئ خلف الآية وحبر مسجدي عميق
        // وذهب مقروء لرقمها، وبقيم اللوحة الليلية ليلاً.
        val gold = if (dark) Color.rgb(0xDC, 0xC9, 0xA6)
        else Color.rgb(0x7A, 0x5A, 0x1E)
        val ink = if (dark) Color.rgb(0xA7, 0xCA, 0xB7)
        else Color.rgb(0x0E, 0x3D, 0x28)
        val mist = if (dark) Color.argb(0xCC, 0x2A, 0x4A, 0x36)
        else Color.argb(0x99, 0xE5, 0xDB, 0xBF)
        val builder = SpannableStringBuilder(state.ayahText)
        val ayahEnd = builder.length
        builder.setSpan(
            BackgroundColorSpan(mist),
            0, ayahEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
        )
        builder.setSpan(
            ForegroundColorSpan(ink),
            0, ayahEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
        )
        builder.setSpan(
            StyleSpan(Typeface.BOLD),
            0, ayahEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
        )
        if (state.ayah > 0) {
            val ornamentStart = builder.length
            builder.append("  ﴿${arabicDigits(state.ayah)}﴾")
            builder.setSpan(
                ForegroundColorSpan(gold),
                ornamentStart, builder.length,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE,
            )
        }
        return builder
    }

    /**
     * أكبر حجم خط (sp) تعرض به الآية كاملة داخل مساحة
     * [areaWidthDp]×[areaHeightDp] بلا قص ولا فيض، من
     * قياس عرضها الفعلي عند خط ١٠٠ ([widthAt100Sp] للنص
     * كله مع زخرفة الرقم، و[longestWordAt100Sp] لأطول
     * كلمة فيه فلا تفيض كلمة واحدة عن العرض).
     *
     * النموذج محافظ عمداً: أسطر = عرض النص مقسوماً على
     * عرض المساحة بمعامل التفاف كلمات، وارتفاع السطر
     * ١٫٧٥×الخط (تباعد التخطيط ١٫٤٥ فوق مقاييس الخط
     * العربي)، فيبقى هامش أمان بدل فيض. [fontScale]
     * مقياس خط النظام: يقسم عليه الحجم فلا يكسر تكبير
     * خط الهاتف ملاءمة الودجت. الحد الأدنى ٣sp فعلياً:
     * في أصغر خلية مع أطول آية تبقى الآية كاملة بخط
     * صغير، ويكبر وحده كلما كبر الودجت من أي جهة لأن
     * الحساب يعاد بمساحته الحقيقية عند كل تحديث وتحجيم.
     */
    fun fitTextSizeSp(
        widthAt100Sp: Float,
        longestWordAt100Sp: Float,
        areaWidthDp: Float,
        areaHeightDp: Float,
        fontScale: Float,
    ): Float {
        val scale = fontScale.takeIf { it > 0f } ?: 1f
        val width = areaWidthDp.coerceAtLeast(24f)
        val height = areaHeightDp.coerceAtLeast(16f)
        var size = MAX_TEXT_SIZE_SP
        while (size > MIN_TEXT_SIZE_SP) {
            val textWidth = widthAt100Sp * size / 100f
            val wordWidth = longestWordAt100Sp * size / 100f
            val lines = kotlin.math.ceil(textWidth * WRAP_FACTOR / width)
                .coerceAtLeast(1.0)
            if (wordWidth <= width &&
                lines * size * LINE_HEIGHT_FACTOR <= height
            ) {
                break
            }
            size -= TEXT_SIZE_STEP_SP
        }
        return size.coerceAtLeast(MIN_TEXT_SIZE_SP) / scale
    }

    private const val PREPARE_RETRY_MILLIS = 30_000L
    private const val MAX_TEXT_SIZE_SP = 42f
    private const val MIN_TEXT_SIZE_SP = 3f
    private const val TEXT_SIZE_STEP_SP = 0.5f
    private const val WRAP_FACTOR = 1.10
    private const val LINE_HEIGHT_FACTOR = 1.75

    // ---- عقد التفضيلات: لقطة آخر تتبع لعرض ما بعد موت العملية ----

    fun writeTo(editor: SharedPreferences.Editor, state: State?) {
        // مفاتيح مسح الكلمة/الحرف القديمة تمحى دائماً:
        // الودجت آية كاملة فقط، ولا لقطة قديمة تحيي مسحاً.
        editor.remove("recitation_follow_word_index")
            .remove("recitation_follow_word_fraction_milli")
            .remove("recitation_follow_segment_fraction_milli")
        if (state == null) {
            editor.remove("recitation_follow_surah")
                .remove("recitation_follow_ayah")
                .remove("recitation_follow_ayah_text")
                .remove("recitation_follow_estimated")
            return
        }
        editor.putInt("recitation_follow_surah", state.surah)
            .putInt("recitation_follow_ayah", state.ayah)
            .putString("recitation_follow_ayah_text", state.ayahText)
            .putBoolean("recitation_follow_estimated", state.estimated)
    }

    /** لقطة التتبع المحفوظة؛ تعرض متوقفة بصدق إن ماتت العملية. */
    fun fromPrefs(prefs: SharedPreferences): State? {
        val text = HamishWidgetData.text(prefs, "recitation_follow_ayah_text")
            .takeIf { it.isNotBlank() } ?: return null
        return State(
            surah = HamishWidgetData.int(prefs, "recitation_follow_surah", 0),
            ayah = HamishWidgetData.int(prefs, "recitation_follow_ayah", 0),
            ayahText = text,
            estimated = HamishWidgetData.bool(prefs, "recitation_follow_estimated", false),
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
            // مصدر تعذر تحضيره لا يعاد طحنه مع كل نبضة
            // تزامن (٥٠٠ms): مهلة قصيرة ثم محاولة جديدة،
            // فلا استنزاف ولا تجميد دائم.
            if (prepareFailedKey == key &&
                System.currentTimeMillis() - prepareFailedAtMillis <
                PREPARE_RETRY_MILLIS
            ) {
                return
            }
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
                    if (loaded) {
                        if (prepareFailedKey == key) {
                            prepareFailedKey = ""
                        }
                    } else {
                        prepareFailedKey = key
                        prepareFailedAtMillis =
                            System.currentTimeMillis()
                    }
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

    // ---- وزن الآيات لتقدير الآية الجارية، كما في المصحف ----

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

    /** مؤشر الآية الجارية بتقدير وزن الحروف، كما في المصحف. */
    internal fun estimateAyahIndex(
        ayahWeights: List<Int>,
        fraction: Double,
    ): Int {
        if (ayahWeights.isEmpty()) return -1
        val total = ayahWeights.sum()
        if (total <= 0) return 0
        val clamped = fraction.coerceIn(0.0, 1.0)
        var done = 0
        for (i in ayahWeights.indices) {
            done += ayahWeights[i]
            if (clamped < done.toDouble() / total ||
                i == ayahWeights.lastIndex
            ) {
                return i
            }
        }
        return ayahWeights.lastIndex
    }

    private fun fractionOf(positionMs: Int, durationMs: Int): Double {
        if (durationMs <= 0) return 0.0
        return (positionMs.toDouble() / durationMs).coerceIn(0.0, 1.0)
    }
}
