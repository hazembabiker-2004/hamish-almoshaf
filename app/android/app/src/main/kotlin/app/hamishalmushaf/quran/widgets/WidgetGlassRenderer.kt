package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text
import kotlin.math.max
import kotlin.math.min

/**
 * عارض الودجتات الأحد عشر صورةً واحدة بأبعاد الخلية الفعلية.
 *
 * إصلاح الانعكاس جذرياً: لا يرسم أي رقم أو وقت أو تاريخ
 * باعتماد ترتيب bidi في drawText. كل سطر يقطّع إلى مقاطع
 * (عربي / رقمي / محايد)، والمقاطع توضع من اليمين لليسار
 * بترتيبها المنطقي، والمقطع الرقمي وحده يرسم خانةً خانة
 * من اليسار إلى اليمين بعزل LTR صريح (١١:٥٢ تبقى ١١:٥٢
 * دائماً)، والمقطع العربي يرسم كتلةً مشكّلة واحدة بمحاذاة
 * وسط مقطعه. النص الملتف اتجاهه RTL صريح ويصغّر خطه حتى
 * يتسع كاملاً بلا ellipsize وبلا قص عند أي حافة.
 *
 * لكل ودجت معلومة بطل واحدة وهدف مختلف ومساحة فارغة:
 * صلاة قادمة، مواقيت كاملة، ساعة الآن، أيام وآية، ورد،
 * ذكر دائري، تلاوة، آية اليوم، قبلة، رمضان. ومتغير تصميم
 * واحد بنظام واحد لكل الودجتات يختار من شاشة الإعداد:
 * زجاجي داكن، أبيض مشرق بصورة، ثلث ذهبي، المسجد النبوي
 * بصورته الكاملة، الكعبة بصورتها الكاملة (احتواء fit لا
 * قص). خطوط الصور بروحها وبأرقام مشرقية حقيقية:
 * IBM Plex Sans Arabic Regular للوقت الزجاجي الرفيع
 * (Poppins/Oswald لا يحملان ٠١٢٣٤٥٦٧٨٩ أصلاً فكان
 * الرقم يسقط لخط نظام غريب أو مربع)، وIBM Plex Bold
 * مضغوطاً أفقياً للوقت الضخم المكثف، Almarai
 * ExtraBold للعربي العريض، Katibeh لليوم والآية، وخط
 * المستخدم المختار يعمل بتناغم: عائلة عربية مختارة تصير
 * خط العربي كله، وبوبينز/أوزوالد يتبادلان دور الرقم.
 *
 * صورة Bitmap واحدة بحد البكسل الآمن كما في 0.3.8،
 * وعنصر ImageView وحده في RemoteViews فلا «Can't load».
 */
internal object WidgetGlassRenderer {

    private val fontCache = HashMap<String, Typeface>()

    private fun font(context: Context, name: String, fallback: Int): Typeface {
        fontCache[name]?.let { return it }
        val typeface = try {
            context.resources.getFont(fallback)
        } catch (_: Throwable) {
            Typeface.DEFAULT_BOLD
        }
        fontCache[name] = typeface
        return typeface
    }

    /**
     * الوقت الزجاجي الرفيع: IBM Plex Sans Arabic
     * Regular، رفيع كصورة حازم ويحمل الأرقام المشرقية
     * ٠١٢٣٤٥٦٧٨٩ بنفسه. خط لاتيني رفيع هنا كان يرسم
     * الرقم المشرقي بخط نظام بديل مختلف الشكل.
     */
    private fun thin(context: Context) = font(
        context,
        "ibm_plex_sans_arabic_regular",
        R.font.ibm_plex_sans_arabic_regular,
    )

    /**
     * الوقت الضخم المكثف: IBM Plex Sans Arabic Bold
     * مضغوطاً أفقياً في [Draw.paint]، عريض مكثف كصورة
     * حازم وبأرقام مشرقية من الخط نفسه لا بديل نظام.
     */
    private fun condensed(context: Context) = font(
        context,
        "ibm_plex_sans_arabic_bold",
        R.font.ibm_plex_sans_arabic_bold,
    )

    /**
     * تطبيع كل نص يصل الودجت قبل رسمه: أرقام غربية
     * وفارسية إلى مشرقية ٠١٢٣٤٥٦٧٨٩، وحذف أي لاتيني
     * (AM/PM أو اسم إنجليزي من مصدر) فلا إنجليزي في
     * الودجت أبداً، وتنظيف فواصل يتيمة خلّفها الحذف.
     * يطبق مركزياً في الرسم والقياس والالتفاف فلا
     * يتسرب رقم غربي من أي مفتاح بيانات قديم.
     */
    internal fun arabicOnly(value: String): String {
        if (value.isEmpty()) return value
        val mapped = value.map { ch ->
            when (ch) {
                in '0'..'9' -> '٠' + (ch - '0')
                in '۰'..'۹' -> '٠' + (ch - '۰')
                '%' -> '٪'
                else -> ch
            }
        }.joinToString("")
        val noLatin = mapped.replace(Regex("[A-Za-z]+"), " ")
        return noLatin
            .replace(Regex("[ \t]+"), " ")
            .replace(Regex("^[ \t·\-–—:،/]+"), "")
            .replace(Regex("[ \t·\-–—،/]+$"), "")
            .replace(Regex("·[ \t]*·"), "·")
            .trim()
    }

    /** Katibeh: خط الثلث لليوم والآية. */
    private fun thuluth(context: Context) =
        font(context, "katibeh_regular", R.font.katibeh_regular)

    /** Almarai ExtraBold: العربي العريض الأزرق في الصورة الأولى. */
    private fun almarai(context: Context) =
        font(context, "almarai_extrabold", R.font.almarai_extrabold)

    private fun amiri(context: Context) =
        font(context, "amiri_bold", R.font.amiri_bold)

    /** خط عائلة المستخدم المختارة من الإعدادات، يعمل فعلاً. */
    private fun family(context: Context, family: String): Typeface =
        when (family) {
            "cairo" -> font(context, "cairo_extrabold", R.font.cairo_extrabold)
            "tajawal" -> font(context, "tajawal_bold", R.font.tajawal_bold)
            "amiri" -> amiri(context)
            "ruqaa" -> font(context, "aref_ruqaa", R.font.aref_ruqaa)
            "thuluth" -> thuluth(context)
            "almarai" -> almarai(context)
            "poppins" -> thin(context)
            "oswald" -> condensed(context)
            else -> font(
                context,
                "ibm_plex_sans_arabic_bold",
                R.font.ibm_plex_sans_arabic_bold,
            )
        }

    /**
     * حد آمن لمجموع بكسلات صورة الودجت الواحدة (0.3.8):
     * نحو 350 ألف بكسل ARGB_8888 أي نحو 1.4MB خاماً، تحت
     * حد Binder/Parcel بمسافة آمنة، والمشغّل يكبّرها
     * fitXY لملء الخلية فتبقى حادة عملياً.
     */
    private const val MAX_PIXELS = 350_000

    private fun boundedSize(
        context: Context,
        widthDp: Int,
        heightDp: Int,
    ): Pair<Int, Int> {
        val density = context.resources.displayMetrics.density
        var w = (widthDp * density).toInt().coerceIn(120, 960)
        var h = (heightDp * density).toInt().coerceIn(120, 960)
        val pixels = w.toLong() * h.toLong()
        if (pixels > MAX_PIXELS) {
            val factor = kotlin.math.sqrt(
                MAX_PIXELS.toDouble() / pixels.toDouble(),
            )
            w = (w * factor).toInt().coerceAtLeast(80)
            h = (h * factor).toInt().coerceAtLeast(80)
        }
        return w to h
    }

    /**
     * صورة أبسط عند فشل جزئي في الرسم الكامل: تدرج داكن
     * هادئ وأسطر الودجت نفسها بعزل LTR للأرقام، بلا إطار
     * مزدحم وبلا قصاصة نصية احتياطية.
     */
    fun renderSimple(
        context: Context,
        lines: HamishWidgetLines,
        widthDp: Int,
        heightDp: Int,
    ): Bitmap {
        val (w, h) = boundedSize(context, widthDp, heightDp)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val draw = Draw(
            context, canvas, w.toFloat(), h.toFloat(),
            scale = 1f, familyName = "plex", fam = almarai(context),
            variant = "glass_dark", preview = false, kind = "",
        )
        draw.simple(lines)
        return bitmap
    }

    fun render(
        context: Context,
        prefs: SharedPreferences,
        kind: String,
        lines: HamishWidgetLines,
        widthDp: Int,
        heightDp: Int,
        appWidgetId: Int,
    ): Bitmap {
        val variant = HamishWidgetAppearance
            .designVariant(prefs, appWidgetId, kind)
        return renderInternal(
            context, prefs, kind, lines, widthDp, heightDp,
            variant = variant,
            familyName = HamishWidgetAppearance.fontChoice(prefs, appWidgetId).family,
            scale = HamishWidgetAppearance
                .fontChoice(prefs, appWidgetId).scalePercent / 100f,
            preview = false,
        )
    }

    /**
     * معاينة شاشة الإعداد: الرسم نفسه تماماً باختيارات لم
     * تحفظ بعد، فما يراه المستخدم هو ما يصل شاشته.
     */
    fun renderPreview(
        context: Context,
        prefs: SharedPreferences,
        kind: String,
        lines: HamishWidgetLines,
        widthDp: Int,
        heightDp: Int,
        variant: String,
        familyName: String,
        scalePercent: Int,
    ): Bitmap = renderInternal(
        context, prefs, kind, lines, widthDp, heightDp,
        variant = variant,
        familyName = familyName,
        scale = scalePercent.coerceIn(85, 130) / 100f,
        preview = true,
    )

    private fun renderInternal(
        context: Context,
        prefs: SharedPreferences,
        kind: String,
        lines: HamishWidgetLines,
        widthDp: Int,
        heightDp: Int,
        variant: String,
        familyName: String,
        scale: Float,
        preview: Boolean,
    ): Bitmap {
        val (w, h) = boundedSize(context, widthDp, heightDp)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val draw = Draw(
            context, canvas, w.toFloat(), h.toFloat(), scale,
            familyName, family(context, familyName), variant, preview,
            kind = kind,
        )
        when (kind) {
            "prayer_card", "nabawi" -> draw.prayerCard(prefs, lines)
            "prayer" -> draw.prayerDark(prefs, lines)
            "prayer_glass" -> draw.clockGlass(prefs, lines)
            "date" -> draw.days(prefs, lines)
            "mushaf" -> draw.wird(prefs, lines)
            "adhkar" -> draw.dhikr(prefs, lines)
            "reciters" -> draw.recitation(prefs, lines)
            "ayah" -> draw.ayah(prefs, lines)
            "qibla" -> draw.qibla(prefs, lines)
            "ramadan" -> draw.ramadan(prefs, lines)
            else -> draw.prayerCard(prefs, lines)
        }
        return bitmap
    }

    /** سطح متغير التصميم: ألوانه وصورته وطبيعته فاتحاً/داكناً. */
    private data class Theme(
        val dark: Boolean,
        val bgTop: Int,
        val bgBottom: Int,
        val ink: Int,
        val muted: Int,
        val accent: Int,
        val heroAccent: Int,
        val hairline: Int,
        val photoScrim: Float,
    )

    private class Draw(
        private val context: Context,
        private val canvas: Canvas,
        private val w: Float,
        private val h: Float,
        private val scale: Float,
        private val familyName: String,
        private val fam: Typeface,
        private val variant: String,
        private val preview: Boolean,
        private val kind: String,
    ) {
        private val u = min(w, h)

        /** خلية قصيرة عريضة: تخفف الأسطر الثانوية فلا ازدحام. */
        private val short = h < w * 0.58f

        private val pad = max(u * 0.075f, w * 0.05f)
        private val radius = u * 0.11f
        private val blue = Color.rgb(0x1D, 0x6F, 0xC9)
        private val red = Color.rgb(0xE8, 0x3B, 0x30)
        private val gold = Color.rgb(0xE3, 0xC5, 0x78)
        private val inkDark = Color.rgb(0x14, 0x1A, 0x22)

        private val theme: Theme = when (variant) {
            "bright_photo" -> Theme(
                dark = false,
                bgTop = Color.WHITE, bgBottom = Color.rgb(0xF4, 0xF7, 0xFB),
                ink = inkDark, muted = Color.rgb(0x5A, 0x6B, 0x7A),
                accent = blue, heroAccent = blue,
                hairline = Color.argb(46, 20, 26, 34), photoScrim = 0.18f,
            )
            "thuluth_gold" -> Theme(
                dark = true,
                bgTop = Color.rgb(0x05, 0x08, 0x14),
                bgBottom = Color.rgb(0x0A, 0x1E, 0x3D),
                ink = Color.rgb(0xFF, 0xFD, 0xF4),
                muted = Color.rgb(0xB9, 0xC4, 0xD4),
                accent = gold, heroAccent = gold,
                hairline = Color.argb(90, 227, 197, 120), photoScrim = 0.45f,
            )
            "nabawi" -> Theme(
                dark = false,
                bgTop = Color.WHITE, bgBottom = Color.rgb(0xF2, 0xF6, 0xFA),
                ink = inkDark, muted = Color.rgb(0x5A, 0x6B, 0x7A),
                accent = blue, heroAccent = blue,
                hairline = Color.argb(46, 20, 26, 34), photoScrim = 0.10f,
            )
            "kaaba" -> Theme(
                dark = true,
                bgTop = Color.rgb(0x06, 0x09, 0x10),
                bgBottom = Color.rgb(0x0D, 0x16, 0x22),
                ink = Color.WHITE, muted = Color.rgb(0xA9, 0xBC, 0xCB),
                accent = gold, heroAccent = gold,
                hairline = Color.argb(80, 227, 197, 120), photoScrim = 0.30f,
            )
            else -> Theme( // glass_dark: هدوء داكن زجاجي
                dark = true,
                bgTop = Color.rgb(0x07, 0x13, 0x1F),
                bgBottom = Color.rgb(0x0C, 0x22, 0x33),
                ink = Color.WHITE, muted = Color.rgb(0xA9, 0xBC, 0xCB),
                accent = Color.rgb(0x7F, 0xC4, 0xF2), heroAccent = red,
                hairline = Color.argb(64, 255, 255, 255), photoScrim = 0.42f,
            )
        }

        // تناغم الخط: الافتراضي خطوط الصور بالتحديد، وعائلة
        // عربية مختارة تصير خط العربي كله، وبوبينز/أوزوالد
        // يتبادلان دور الرقم ولا يرسمان عربياً أبداً.
        private val arabicChosen = familyName in
            setOf("cairo", "tajawal", "amiri", "ruqaa", "thuluth", "almarai")
        private fun arabic(): Typeface =
            if (arabicChosen) fam else almarai(context)
        private fun display(): Typeface =
            if (arabicChosen) fam else thuluth(context)
        private fun ayahFont(): Typeface =
            if (arabicChosen) fam else amiri(context)
        private fun heroThin(): Typeface =
            if (familyName == "oswald") condensed(context) else thin(context)
        private fun heroCondensed(): Typeface =
            if (familyName == "poppins") thin(context) else condensed(context)

        private fun paint(
            typeface: Typeface,
            size: Float,
            color: Int,
        ) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            this.typeface = typeface
            textSize = size * scale
            this.color = color
            textAlign = Paint.Align.LEFT
            // تكثيف أفقي لخط البطل الضخم وتخفيف رفيع
            // للزجاجي، والقياس والرسم معاً بنفس العامل
            // فلا ينزاح رقم ولا ينعكس ترتيبه.
            textScaleX = when (typeface) {
                condensed(context) -> 0.78f
                thin(context) -> 0.94f
                else -> 1f
            }
        }

        // ---- محرك النص: عزل LTR صريح لكل رقم/وقت/تاريخ ----

        private enum class RunKind { ARABIC, NUMERIC, NEUTRAL }
        private data class Run(val text: String, val kind: RunKind)

        private fun isDigit(ch: Char): Boolean =
            ch in '0'..'9' || ch in '٠'..'٩' || ch in '۰'..'۹'

        private fun isArabic(ch: Char): Boolean =
            ch in '\u0600'..'\u06FF' || ch in '\u0750'..'\u077F' ||
                ch in '\uFB50'..'\uFDFF' || ch in '\uFE70'..'\uFEFF'

        /**
         * تقطيع السطر مقاطع منطقية: رقم كامل بفواصله الداخلية
         * (وقت ١١:٥٢، تاريخ ٣١/١٢/٢٠٢٦، نسبة ٤٧٪، درجة ٤٥°)
         * مقطع واحد، والعربي مقطع مشكّل واحد، وما عداه محايد.
         */
        private fun runsOf(value: String): List<Run> {
            val runs = mutableListOf<Run>()
            var i = 0
            while (i < value.length) {
                val ch = value[i]
                when {
                    isDigit(ch) -> {
                        var j = i
                        while (j < value.length) {
                            val c = value[j]
                            if (isDigit(c)) {
                                j++
                            } else if (
                                c in ":/.-" && j + 1 < value.length &&
                                isDigit(value[j + 1])
                            ) {
                                j++
                            } else {
                                break
                            }
                        }
                        if (j < value.length && value[j] in "٪%°") j++
                        runs += Run(value.substring(i, j), RunKind.NUMERIC)
                        i = j
                    }
                    isArabic(ch) -> {
                        var j = i
                        while (j < value.length && isArabic(value[j])) j++
                        runs += Run(value.substring(i, j), RunKind.ARABIC)
                        i = j
                    }
                    else -> {
                        var j = i
                        while (
                            j < value.length && !isDigit(value[j]) &&
                            !isArabic(value[j])
                        ) {
                            j++
                        }
                        runs += Run(value.substring(i, j), RunKind.NEUTRAL)
                        i = j
                    }
                }
            }
            return runs
        }

        private fun runTypeface(base: Typeface, run: Run): Typeface =
            when (run.kind) {
                // الرقم بخط دوره (بوبينز/أوزوالد) أو بخط
                // السطر نفسه إن كان عربياً يحمل أرقامه.
                RunKind.NUMERIC ->
                    if (base === thin(context) || base === condensed(context)) {
                        base
                    } else if (arabicChosen || base === almarai(context) ||
                        base === amiri(context) || base === thuluth(context)
                    ) {
                        // أرقام مشرقية داخل سطر عربي: خط
                        // العربي نفسه، لكن الرسم خانة خانة LTR.
                        base
                    } else {
                        base
                    }
                RunKind.ARABIC ->
                    if (base === thin(context) || base === condensed(context)) {
                        arabic()
                    } else {
                        base
                    }
                RunKind.NEUTRAL -> base
            }

        private fun runWidth(base: Typeface, size: Float, run: Run): Float {
            val p = paint(runTypeface(base, run), size, Color.WHITE)
            return if (run.kind == RunKind.NUMERIC) {
                // عرض الرقم مجموع خاناته كما سترسم LTR تماماً.
                run.text.sumOf { p.measureText(it.toString()).toDouble() }
                    .toFloat()
            } else {
                p.measureText(run.text)
            }
        }

        private fun lineWidth(value: String, typeface: Typeface, size: Float): Float =
            runsOf(arabicOnly(value))
                .sumOf { runWidth(typeface, size, it).toDouble() }
                .toFloat()

        /** أكبر خط يلائم العرض، فلا قص في أي حجم. */
        private fun fit(
            value: String,
            typeface: Typeface,
            maxSize: Float,
            maxWidth: Float,
        ): Float {
            if (arabicOnly(value).isBlank()) return maxSize
            val measured = lineWidth(value, typeface, maxSize)
            val available = maxWidth.coerceAtLeast(u * 0.10f)
            return if (measured <= available || measured <= 0f) {
                maxSize
            } else {
                (maxSize * available / measured).coerceAtLeast(8f)
            }
        }

        /**
         * رسم سطر واحد: المقاطع بترتيبها المنطقي من اليمين
         * لليسار، والرقمي خانةً خانة من اليسار لليمين بعزل
         * صريح فلا ينعكس وقت ولا تاريخ ولا عدد أبداً، والعربي
         * كتلة مشكّلة بمحاذاة وسط مقطعه. [anchorX] مركز
         * السطر أو حافته بحسب [align].
         */
        private fun drawLine(
            value: String,
            typeface: Typeface,
            size: Float,
            color: Int,
            anchorX: Float,
            baseline: Float,
            align: Paint.Align = Paint.Align.CENTER,
            glass: Boolean = false,
            numericColor: Int? = null,
        ) {
            val clean = arabicOnly(value)
            if (clean.isBlank()) return
            val runs = runsOf(clean)
            val widths = runs.map { runWidth(typeface, size, it) }
            val total = widths.sum()
            var right = when (align) {
                Paint.Align.LEFT -> anchorX + total
                Paint.Align.RIGHT -> anchorX
                else -> anchorX + total / 2f
            }
            for (index in runs.indices) {
                val run = runs[index]
                val width = widths[index]
                val left = right - width
                val runColor = if (
                    run.kind == RunKind.NUMERIC && numericColor != null
                ) {
                    numericColor
                } else {
                    color
                }
                val p = paint(runTypeface(typeface, run), size, runColor)
                if (glass) applyGlass(p, size, baseline, runColor)
                when (run.kind) {
                    RunKind.NUMERIC -> {
                        // العزل الجذري: خانة خانة LTR من حافة
                        // المقطع اليسرى، بلا bidi إطلاقاً.
                        var x = left
                        for (ch in run.text) {
                            val glyph = ch.toString()
                            canvas.drawText(glyph, x, baseline, p)
                            if (glass) drawGlassStroke(
                                glyph, runTypeface(typeface, run),
                                size, x, baseline, Paint.Align.LEFT,
                            )
                            x += p.measureText(glyph)
                        }
                    }
                    else -> {
                        p.textAlign = Paint.Align.CENTER
                        canvas.drawText(run.text, left + width / 2f, baseline, p)
                        if (glass) drawGlassStroke(
                            run.text, runTypeface(typeface, run),
                            size, left + width / 2f, baseline,
                            Paint.Align.CENTER,
                        )
                    }
                }
                right = left
            }
        }

        private fun applyGlass(p: TextPaint, size: Float, baseline: Float, tint: Int) {
            val top = baseline - size * scale
            p.shader = LinearGradient(
                0f, top, 0f, baseline + size * 0.18f,
                intArrayOf(
                    Color.argb(240, Color.red(tint), Color.green(tint), Color.blue(tint)),
                    Color.argb(165, Color.red(tint), Color.green(tint), Color.blue(tint)),
                    Color.argb(105, Color.red(tint), Color.green(tint), Color.blue(tint)),
                ),
                floatArrayOf(0f, 0.55f, 1f),
                Shader.TileMode.CLAMP,
            )
            p.setShadowLayer(size * 0.05f, 0f, size * 0.025f, Color.argb(80, 0, 0, 0))
        }

        private fun drawGlassStroke(
            value: String,
            typeface: Typeface,
            size: Float,
            x: Float,
            baseline: Float,
            align: Paint.Align,
        ) {
            val stroke = paint(typeface, size, Color.argb(64, 255, 255, 255))
            stroke.style = Paint.Style.STROKE
            stroke.strokeWidth = max(1f, size * 0.011f)
            stroke.textAlign = align
            canvas.drawText(value, x, baseline, stroke)
        }

        /** خط زجاجي شفاف بتدرج يذوب في الخلفية كما في الصور. */
        private fun glassText(
            value: String,
            typeface: Typeface,
            size: Float,
            cx: Float,
            baseline: Float,
            tint: Int = Color.WHITE,
        ) = drawLine(value, typeface, size, tint, cx, baseline, glass = true)

        private fun text(
            value: String,
            typeface: Typeface,
            size: Float,
            color: Int,
            cx: Float,
            baseline: Float,
        ) = drawLine(value, typeface, size, color, cx, baseline)

        /**
         * نص ملتف كامل بلا قص: اتجاه RTL صريح، والخط يصغّر
         * تدريجياً حتى تتسع الأسطر كلها في المستطيل، بلا
         * ellipsize أبداً. يعيد الارتفاع المستعمل.
         */
        private fun wrapped(
            value: String,
            typeface: Typeface,
            maxSize: Float,
            color: Int,
            rect: RectF,
            maxLines: Int = 12,
        ): Float {
            val clean = arabicOnly(value)
            if (clean.isBlank() || rect.width() < 24f || rect.height() < 12f) {
                return 0f
            }
            var size = maxSize
            // الاكتمال قبل الحجم: يصغّر حتى يتسع النص كله.
            val floor = 6f
            var layout: StaticLayout
            while (true) {
                val p = paint(typeface, size, color)
                layout = StaticLayout.Builder
                    .obtain(clean, 0, clean.length, p, rect.width().toInt())
                    .setAlignment(Layout.Alignment.ALIGN_CENTER)
                    .setTextDirection(TextDirectionHeuristics.RTL)
                    .setLineSpacing(0f, 1.3f)
                    .setIncludePad(false)
                    .build()
                val fits = layout.lineCount <= maxLines &&
                    layout.height <= rect.height()
                if (fits || size <= floor) break
                size = max(floor, size * 0.92f)
            }
            canvas.save()
            canvas.translate(rect.left, rect.top)
            layout.draw(canvas)
            canvas.restore()
            return layout.height.toFloat()
        }

        // ---- الأسطح والصور الحقيقية الموجودة في الأصول ----

        private fun clipCard() {
            val path = Path().apply {
                addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW)
            }
            canvas.clipPath(path)
        }

        private fun background() {
            clipCard()
            canvas.drawRect(
                RectF(0f, 0f, w, h),
                Paint().apply {
                    shader = LinearGradient(
                        0f, 0f, 0f, h,
                        theme.bgTop, theme.bgBottom, Shader.TileMode.CLAMP,
                    )
                },
            )
        }

        private fun fill(color: Int, rect: RectF) {
            canvas.drawRect(rect, Paint().apply { this.color = color })
        }

        /**
         * فك صورة أصلية مقصوصة العينة على قدر مستطيلها، مع
         * استبعاد حد 9-patch الأسود (بكسل التمدد) فلا يظهر
         * في الرسم أبداً.
         */
        private fun decodePhoto(resId: Int, targetW: Float, targetH: Float): Bitmap? {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeResource(context.resources, resId, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while (
                bounds.outWidth / (sample * 2) >= targetW * 1.5f &&
                bounds.outHeight / (sample * 2) >= targetH * 1.5f
            ) {
                sample *= 2
            }
            return BitmapFactory.decodeResource(
                context.resources, resId,
                BitmapFactory.Options().apply { inSampleSize = sample },
            )
        }

        private fun sourceRect(source: Bitmap): Rect {
            val inset = max(1, source.width / 280)
            return Rect(
                inset, inset,
                source.width - inset, source.height - inset,
            )
        }

        /** صورة تملأ مستطيلها قصاً وسطياً (لأشرطة الصور فقط). */
        private fun photoCover(resId: Int, rect: RectF, darken: Float = 0f) {
            val source = decodePhoto(resId, rect.width(), rect.height()) ?: return
            val src = sourceRect(source)
            val factor = max(
                rect.width() / src.width(), rect.height() / src.height(),
            )
            val sw = rect.width() / factor
            val sh = rect.height() / factor
            val left = src.left + (src.width() - sw) / 2f
            val top = src.top + (src.height() - sh) / 2f
            canvas.drawBitmap(
                source,
                Rect(
                    left.toInt(), top.toInt(),
                    (left + sw).toInt(), (top + sh).toInt(),
                ),
                rect,
                Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG),
            )
            if (darken > 0f) {
                fill(Color.argb((darken * 255).toInt(), 4, 10, 18), rect)
            }
            source.recycle()
        }

        /**
         * صورة كاملة غير مقصوصة أبداً (احتواء fit): الكعبة
         * والمسجد النبوي يظهران بكاملهما داخل مستطيلهما،
         * وما حولهما سطح هادئ بلون التصميم.
         */
        private fun photoFit(resId: Int, rect: RectF, backdrop: Int) {
            fill(backdrop, rect)
            val source = decodePhoto(resId, rect.width(), rect.height()) ?: return
            val src = sourceRect(source)
            val factor = min(
                rect.width() / src.width(), rect.height() / src.height(),
            )
            val dw = src.width() * factor
            val dh = src.height() * factor
            val dest = RectF(
                rect.centerX() - dw / 2f, rect.centerY() - dh / 2f,
                rect.centerX() + dw / 2f, rect.centerY() + dh / 2f,
            )
            canvas.drawBitmap(
                source, src, dest,
                Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG),
            )
            source.recycle()
        }

        /**
         * شريط صورة بحافة سفلية مائلة هادئة: الصورة تميل
         * حافتها مع الشريط بلا ازدحام وبلا تشويه. عند
         * الاحتواء الكامل تبقى الصورة كلها فوق الميل.
         */
        private fun photoBand(
            resId: Int,
            bandH: Float,
            fitWhole: Boolean,
            darken: Float = theme.photoScrim,
        ) {
            val slant = min(h * 0.045f, bandH * 0.16f)
            val path = Path().apply {
                moveTo(0f, 0f)
                lineTo(w, 0f)
                lineTo(w, bandH - slant)
                lineTo(0f, bandH)
                close()
            }
            canvas.save()
            canvas.clipPath(path)
            if (fitWhole) {
                photoFit(
                    resId, RectF(0f, 0f, w, bandH - slant),
                    if (theme.dark) theme.bgTop else Color.rgb(0xE8, 0xEE, 0xF4),
                )
                fill(
                    if (theme.dark) theme.bgTop else Color.rgb(0xE8, 0xEE, 0xF4),
                    RectF(0f, bandH - slant, w, bandH),
                )
            } else {
                photoCover(resId, RectF(0f, 0f, w, bandH), darken)
            }
            canvas.restore()
        }

        /**
         * صورة المتغير لهذا الودجت، أو صورته الأصلية.
         * صورتا الهوية مثبتتان لا يبدلهما متغير: ودجت
         * المسجد النبوي صورته النبوي كاملة دائماً،
         * والتلاوة صورتها الكعبة كاملة دائماً، والمتغير
         * فيهما يبدل السطح والحبر والتمييز وحده فيبقى
         * لكل ودجت هدفه المختلف. بقية الودجتات متغيرا
         * النبوي والكعبة يبدلان صورتها كاملة بلا قص.
         */
        private fun variantPhoto(kindPhoto: Int): Int = when {
            kind == "nabawi" -> R.drawable.widget_photo_nabawi_full
            kind == "reciters" -> R.drawable.widget_photo_kaaba_full
            variant == "nabawi" -> R.drawable.widget_photo_nabawi_full
            variant == "kaaba" -> R.drawable.widget_photo_kaaba_full
            else -> kindPhoto
        }

        private fun variantFitWhole(kindFit: Boolean): Boolean =
            kindFit || kind == "nabawi" || kind == "reciters" ||
                variant == "nabawi" || variant == "kaaba"

        /**
         * ارتفاع شريط الصورة بحسب التصميم: المشرق
         * صورته أطول، والثلث الذهبي والزجاجي الداكن
         * سطحهما أوسع وصورتهما أقصر، فالتصاميم الخمسة
         * متميزة فعلاً في كل ودجت لا لوناً وحده.
         */
        private fun bandH(base: Float): Float {
            val delta = when (variant) {
                "bright_photo" -> 0.04f
                "thuluth_gold" -> -0.05f
                "glass_dark" -> -0.02f
                else -> 0f
            }
            return h * (base + delta).coerceIn(0.16f, 0.68f)
        }

        private fun hairline(y: Float, from: Float = pad, to: Float = w - pad) {
            canvas.drawLine(
                from, y, to, y,
                Paint().apply {
                    color = theme.hairline
                    strokeWidth = max(1f, u * 0.004f)
                },
            )
        }

        private fun pill(label: String, cx: Float, top: Float, bg: Int, fg: Int) {
            if (label.isBlank()) return
            val size = fit(label, arabic(), u * 0.085f, w - pad * 3)
            val textWidth = lineWidth(label, arabic(), size)
            val pw = textWidth + size * 1.7f
            val ph = size * 1.95f
            val rect = RectF(cx - pw / 2, top, cx + pw / 2, top + ph)
            canvas.drawRoundRect(rect, ph / 2, ph / 2, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = bg
            })
            drawLine(label, arabic(), size, fg, cx, top + ph * 0.71f)
        }


        private fun crescent(cx: Float, cy: Float, r: Float, color: Int, cut: Int) {
            canvas.drawCircle(cx, cy, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
            })
            canvas.drawCircle(
                cx + r * 0.45f, cy - r * 0.28f, r * 0.85f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = cut },
            )
        }

        private fun weekday(prefs: SharedPreferences): String =
            text(prefs, "prayer_date_label").substringBefore(' ')
                .ifBlank { if (preview) "الجمعة" else "" }

        private fun gregorian(prefs: SharedPreferences): String =
            text(prefs, "prayer_date_label").substringAfter(' ', "")
                .ifBlank { if (preview) "١ يناير ٢٠٢٧" else "" }

        private fun hijri(prefs: SharedPreferences): String =
            text(prefs, "qibla_hijri_label")
                .ifBlank { if (preview) "٢٣ رجب ١٤٤٨هـ" else "" }

        /**
         * صف المواقيت الستة مرتباً: الفجر يميناً والعشاء
         * يساراً، والقادمة وحدها ملونة، وأوقاته بعزل LTR.
         */
        private fun prayerRow(prefs: SharedPreferences, bottom: Float) {
            val names = listOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
            val keys = listOf(
                "prayer_fajr", "prayer_sunrise", "prayer_dhuhr",
                "prayer_asr", "prayer_maghrib", "prayer_isha",
            )
            val sample = listOf("٥:١٢", "٦:٣١", "١٢:٠٥", "٣:٢٤", "٥:٤٨", "٧:٠٩")
            val next = text(prefs, "prayer_next_name")
                .ifBlank { if (preview) "المغرب" else "" }
            val colW = (w - pad * 1.2f) / 6f
            // كل اسم ووقت يلائم عموده وحده: الشروق لا
            // يزاحم جاره والقادمة ملونة وحدها.
            val nameSize = min(
                u * 0.062f,
                names.minOf { fit(it, arabic(), u * 0.062f, colW * 0.92f) },
            )
            val timeSize = min(u * 0.078f, colW * 0.42f)
            hairline(bottom - timeSize * 2.45f, pad * 0.6f, w - pad * 0.6f)
            for (i in names.indices) {
                val cx = w - pad * 0.6f - colW * (i + 0.5f)
                val isNext = names[i] == next
                val color = if (isNext) theme.heroAccent else theme.muted
                text(names[i], arabic(), nameSize, color, cx, bottom - timeSize * 1.55f)
                val time = text(prefs, keys[i]).substringBefore(' ')
                    .ifBlank { if (preview) sample[i] else "" }
                drawLine(
                    time, heroCondensed(), timeSize,
                    if (isNext) theme.heroAccent else theme.ink, cx, bottom,
                )
            }
        }

        /**
         * تاريخان هادئان أسفل البطل: هجري يميناً وميلادي
         * يساراً، وكل واحد يصغر خطه حتى يتسع في نصفه
         * وحده فلا يتراكبان في خلية ضيقة أبداً.
         */
        private fun datePair(prefs: SharedPreferences, baseline: Float, size: Float) {
            val half = w / 2f - pad * 1.15f
            val hijriSize = fit(hijri(prefs), arabic(), size, half)
            val gregorianSize = fit(gregorian(prefs), arabic(), size, half)
            drawLine(
                hijri(prefs), arabic(), hijriSize, theme.muted,
                w - pad, baseline, Paint.Align.RIGHT,
            )
            drawLine(
                gregorian(prefs), arabic(), gregorianSize, theme.muted,
                pad, baseline, Paint.Align.LEFT,
            )
        }

        /** الرسم البسيط الاحتياطي: بطل واحد ومساحة فارغة. */
        fun simple(lines: HamishWidgetLines) {
            background()
            val titleSize = fit(lines.title, arabic(), u * 0.10f, w - pad * 2)
            text(lines.title, arabic(), titleSize, gold, w / 2, h * 0.30f)
            val primarySize = fit(lines.primary, arabic(), u * 0.20f, w - pad * 2)
            text(lines.primary, arabic(), primarySize, Color.WHITE, w / 2, h * 0.58f)
            val secondarySize = fit(lines.secondary, arabic(), u * 0.09f, w - pad * 2)
            text(
                lines.secondary, arabic(), secondarySize,
                Color.argb(220, 255, 255, 255), w / 2, h * 0.78f,
            )
        }

        /**
         * الصلاة القادمة وحدها: مسجد مشرق، وقت زجاجي رفيع
         * غير معكوس فوق الصورة، تاريخ هادئ، وأسفل نظيف
         * بعربي عريض أزرق وأسود ومساحة فارغة، بلا مدينة.
         */
        fun prayerCard(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            // النبوي صورته كاملة مثبتة، وبطاقة القادمة
            // مسجد مشرق؛ القصيرة ترفع الصورة قليلاً
            // وتختصر الأسفل في سطرين بلا ازدحام.
            val photoH = bandH(if (short) 0.50f else 0.54f)
            photoBand(
                variantPhoto(R.drawable.widget_photo_mosque_bright), photoH,
                fitWhole = variantFitWhole(false),
            )
            val time = lines.primary.substringBefore(' ')
            val size = fit(time, heroThin(), photoH * 0.50f, w * 0.84f)
            glassText(time, heroThin(), size, w / 2, photoH * 0.60f)
            val dateSize = fit(lines.tertiary, arabic(), u * 0.072f, w * 0.86f)
            drawLine(
                lines.tertiary, arabic(), dateSize,
                Color.argb(235, 255, 255, 255), w / 2, photoH * 0.84f,
            )
            val labelY = photoH + (h - photoH) * 0.30f
            // أسفل أبيض في المشرق: عنوان أسود عريض
            // والعدّ أزرق عريض كما في صورة حازم تماماً.
            text(
                "الصلاة القادمة", arabic(), u * 0.078f,
                if (theme.dark) theme.muted else inkDark,
                w / 2, labelY,
            )
            val countSize = fit(
                lines.secondary, arabic(), (h - photoH) * 0.30f, w - pad * 2,
            )
            drawLine(
                lines.secondary, arabic(), countSize,
                if (theme.dark) theme.ink else blue,
                w / 2, photoH + (h - photoH) * 0.62f,
            )
            // ما بعدها فقط، بلا سطر مدينة زائد.
            val city = text(prefs, "prayer_city")
            val after = if (city.isBlank()) {
                lines.footer
            } else {
                lines.footer.substringBefore(" · $city")
            }.trim().trimEnd('·').trim()
            if (!short && h - photoH > u * 0.42f) {
                val afterSize = fit(after, arabic(), u * 0.068f, w - pad * 2)
                text(after, arabic(), afterSize, theme.muted, w / 2, h - pad * 0.75f)
            }
        }

        /**
         * ساعة الآن وحدها: وقت زجاجي رفيع فوق صورة الكسوة،
         * واليوم ثلثاً صغيراً بجانبه لا فوقه فلا تراكب
         * الجمعة، وتحت الصورة القادمة وعدّها بهدوء.
         */
        fun clockGlass(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            val photoH = bandH(0.62f)
            photoBand(
                variantPhoto(R.drawable.widget_photo_kiswah), photoH,
                fitWhole = variantFitWhole(true),
                darken = max(theme.photoScrim, 0.30f),
            )
            val day = weekday(prefs)
            val daySize = u * 0.105f
            val dayWidth = if (day.isBlank()) 0f else {
                lineWidth(day, display(), daySize) + u * 0.06f
            }
            val size = fit(
                lines.primary, heroThin(), photoH * 0.48f, w * 0.86f - dayWidth,
            )
            val timeWidth = lineWidth(lines.primary, heroThin(), size)
            val groupLeft = (w - timeWidth - dayWidth) / 2f
            val baseline = photoH * 0.58f
            // الوقت يسار المجموعة واليوم بجانبه يميناً.
            drawLine(
                lines.primary, heroThin(), size, Color.WHITE,
                groupLeft, baseline, Paint.Align.LEFT, glass = true,
            )
            if (day.isNotBlank()) {
                drawLine(
                    day, display(), daySize, gold,
                    groupLeft + timeWidth + u * 0.06f, baseline,
                    Paint.Align.LEFT,
                )
            }
            if (!short) {
                val dates = listOf(hijri(prefs), gregorian(prefs))
                    .filter { it.isNotBlank() }.joinToString(" · ")
                val dateSize = fit(dates, arabic(), u * 0.066f, w * 0.88f)
                drawLine(
                    dates, arabic(), dateSize,
                    Color.argb(230, 255, 255, 255), w / 2, photoH * 0.86f,
                )
            }
            val nextSize = fit(lines.secondary, arabic(), h * 0.105f, w - pad * 2)
            drawLine(
                lines.secondary, arabic(), nextSize,
                if (theme.dark) theme.ink else inkDark,
                w / 2, photoH + (h - photoH) * 0.44f,
            )
            val countSize = fit(lines.dense1, arabic(), h * 0.095f, w - pad * 2)
            drawLine(
                lines.dense1, arabic(), countSize,
                if (theme.dark) theme.accent else blue,
                w / 2, photoH + (h - photoH) * 0.78f,
            )
        }

        /**
         * مواقيت اليوم الستة: وقت بطل ضخم غير معكوس، يوم
         * ثلث صغير بجانبه لا فوقه، تاريخان أسفله يميناً
         * ويساراً، صف مواقيت مرتب والقادمة ملونة وحدها،
         * بلا حبة كبيرة ولا عدّ زائد ولا خط مائل.
         */
        fun prayerDark(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            if (variant == "nabawi" || variant == "kaaba" ||
                variant == "bright_photo"
            ) {
                // صورة المتغير شريطاً علوياً هادئاً، والبطل تحتها.
                photoBand(
                    variantPhoto(R.drawable.widget_photo_mosque_bright), h * 0.30f,
                    fitWhole = variantFitWhole(false),
                )
            }
            val topZone = if (variant == "glass_dark" || variant == "thuluth_gold") {
                pad * 0.9f
            } else {
                h * 0.34f
            }
            val titleSize = if (short) {
                0f
            } else {
                fit(lines.title, arabic(), u * 0.072f, w - pad * 2)
            }
            if (!short) {
                drawLine(
                    lines.title, arabic(), titleSize, theme.muted,
                    w - pad, topZone + titleSize, Paint.Align.RIGHT,
                )
            }
            val time = lines.primary.substringBefore(' ')
            val day = weekday(prefs)
            val daySize = u * 0.11f
            val dayWidth = if (day.isBlank()) 0f else {
                lineWidth(day, display(), daySize) + u * 0.07f
            }
            val heroMax = min(h * 0.34f, max(u * 0.16f, (h - topZone - u * 0.44f) / 1.35f))
            val size = fit(time, heroCondensed(), heroMax, w - pad * 2 - dayWidth)
            val timeWidth = lineWidth(time, heroCondensed(), size)
            val groupLeft = (w - timeWidth - dayWidth) / 2f
            val baseline = topZone + titleSize + size * 1.18f
            // الساعات بلون الحبر والدقائق بلون التمييز،
            // والرسم خانة خانة LTR فلا انعكاس أبداً.
            drawHeroTime(time, size, groupLeft, baseline)
            if (day.isNotBlank()) {
                drawLine(
                    day, display(), daySize, theme.accent,
                    groupLeft + timeWidth + u * 0.07f, baseline,
                    Paint.Align.LEFT,
                )
            }
            datePair(prefs, baseline + u * 0.13f, u * 0.068f)
            prayerRow(prefs, h - pad * 0.72f)
        }

        /** وقت البطل: ساعات ودقائق بلونين، خانة خانة LTR. */
        private fun drawHeroTime(
            rawTime: String,
            size: Float,
            left: Float,
            baseline: Float,
        ) {
            val time = arabicOnly(rawTime)
            val colon = time.indexOf(':')
            val p = paint(heroCondensed(), size, theme.ink)
            var x = left
            for (index in time.indices) {
                val glyph = time[index].toString()
                p.color = if (colon > 0 && index >= colon) {
                    theme.heroAccent
                } else {
                    theme.ink
                }
                if (theme.dark) applyGlass(p, size, baseline, p.color)
                canvas.drawText(glyph, x, baseline, p)
                x += p.measureText(glyph)
            }
        }

        /**
         * الأيام والآية: يوم ثلث ضخم داخل دائرة زجاجية
         * ذهبية، آية تحته كاملة، تاريخان هادئان، وصف
         * مواقيت صغير أسفل. لا إطار مزدوج ولا زخرفة مزدحمة.
         */
        fun days(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            if (variant == "nabawi" || variant == "kaaba" ||
                variant == "bright_photo"
            ) {
                photoBand(
                    variantPhoto(R.drawable.widget_photo_mosque_bright), h * 0.26f,
                    fitWhole = variantFitWhole(false),
                )
            }
            val topZone = if (variant == "glass_dark" || variant == "thuluth_gold") {
                h * 0.06f
            } else {
                h * 0.30f
            }
            val day = lines.title.ifBlank { weekday(prefs) }
            val circleR = min(w * 0.27f, (h - topZone) * 0.215f)
            val circleCy = topZone + circleR + u * 0.02f
            // دائرة زجاجية ذهبية واحدة رفيعة حول اليوم.
            canvas.drawCircle(
                w / 2, circleCy, circleR,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = max(1.5f, u * 0.006f)
                    color = Color.argb(
                        150, Color.red(gold), Color.green(gold), Color.blue(gold),
                    )
                },
            )
            canvas.drawCircle(
                w / 2, circleCy, circleR,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = if (theme.dark) {
                        Color.argb(36, 255, 255, 255)
                    } else {
                        Color.argb(28, 29, 111, 201)
                    }
                },
            )
            val daySize = fit(day, display(), circleR * 0.78f, circleR * 1.72f)
            if (theme.dark) {
                glassText(day, display(), daySize, w / 2, circleCy + daySize * 0.36f)
            } else {
                text(
                    day, display(), daySize, blue,
                    w / 2, circleCy + daySize * 0.36f,
                )
            }
            datePair(prefs, circleCy + circleR + u * 0.115f, u * 0.066f)
            val ayah = text(prefs, "ayah_text")
                .ifBlank { if (preview) "إِنَّ مَعَ الْعُسْرِ يُسْرًا" else "" }
            val ayahTop = circleCy + circleR + u * 0.17f
            val rowBottom = h - pad * 0.72f
            val ayahBottom = rowBottom - u * 0.205f
            if (ayah.isNotBlank() && ayahBottom > ayahTop + u * 0.08f) {
                // الآية صف صغير مقروء بأميري، واليوم وحده
                // الثلث الضخم في دائرته الذهبية.
                wrapped(
                    ayah, ayahFont(), u * 0.10f, theme.ink,
                    RectF(pad, ayahTop, w - pad, ayahBottom),
                    maxLines = if (short) 2 else 3,
                )
            }
            prayerRow(prefs, rowBottom)
        }

        /**
         * ذكر دائري: الاسم ثلثاً كاملاً غير مقصوص أعلى،
         * وعدد كبير داخل حلقة تقدم، والهدف تحته، وزر
         * التسبيح أسفل. لا صورة تزاحم العدد.
         */
        fun dhikr(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            if (variant == "nabawi" || variant == "kaaba" ||
                variant == "bright_photo"
            ) {
                photoBand(
                    variantPhoto(R.drawable.widget_photo_kiswah), h * 0.24f,
                    fitWhole = variantFitWhole(true),
                )
            }
            val topZone = if (variant == "glass_dark" || variant == "thuluth_gold") {
                pad * 0.85f
            } else {
                h * 0.28f
            }
            val nameSize = fit(lines.title, display(), u * 0.13f, w - pad * 2)
            if (theme.dark) {
                glassText(
                    lines.title, display(), nameSize,
                    w / 2, topZone + nameSize * 0.95f,
                )
            } else {
                text(
                    lines.title, display(), nameSize, blue,
                    w / 2, topZone + nameSize * 0.95f,
                )
            }
            val goal = HamishWidgetData.int(prefs, "dhikr_goal", 0)
            val countValue = HamishWidgetData.int(prefs, "dhikr_count", 0)
            val fraction = if (goal > 0) {
                (countValue.toFloat() / goal).coerceIn(0f, 1f)
            } else {
                0f
            }
            val ringTop = topZone + nameSize * 1.35f
            val ringBottom = h - u * 0.20f
            val ringR = min(w * 0.30f, max(u * 0.14f, (ringBottom - ringTop) / 2f))
            val ringCy = ringTop + (ringBottom - ringTop) / 2f
            val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(3f, u * 0.016f)
                strokeCap = Paint.Cap.ROUND
            }
            ringPaint.color = theme.hairline
            canvas.drawCircle(w / 2, ringCy, ringR, ringPaint)
            if (fraction > 0f) {
                ringPaint.color = if (theme.dark) gold else blue
                canvas.drawArc(
                    RectF(w / 2 - ringR, ringCy - ringR, w / 2 + ringR, ringCy + ringR),
                    -90f, fraction * 360f, false, ringPaint,
                )
            }
            val countSize = fit(
                lines.primary, heroCondensed(), ringR * 0.85f, ringR * 1.55f,
            )
            drawLine(
                lines.primary, heroCondensed(), countSize,
                if (theme.dark) theme.ink else blue,
                w / 2, ringCy + countSize * 0.36f,
            )
            val goalSize = fit(lines.secondary, arabic(), u * 0.07f, ringR * 1.7f)
            text(
                lines.secondary, arabic(), goalSize, theme.muted,
                w / 2, ringCy + ringR * 0.62f,
            )
            pill(
                "سبّح", w / 2, h - u * 0.195f,
                if (theme.dark) gold else blue,
                if (theme.dark) inkDark else Color.WHITE,
            )
        }

        /**
         * ورد اليوم وتقدمه: نسبة بطل داخل قوس تقدم، وسطر
         * الإتمام، والسلسلة أسفل. معلومة واحدة بهدوء.
         */
        fun wird(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            if (variant == "nabawi" || variant == "kaaba" ||
                variant == "bright_photo"
            ) {
                photoBand(
                    variantPhoto(R.drawable.widget_photo_mosque_bright), h * 0.24f,
                    fitWhole = variantFitWhole(false),
                )
            }
            val topZone = if (variant == "glass_dark" || variant == "thuluth_gold") {
                pad * 0.85f
            } else {
                h * 0.28f
            }
            text(
                "ورد اليوم", arabic(), u * 0.075f, theme.muted,
                w / 2, topZone + u * 0.075f,
            )
            val percent = HamishWidgetData.int(prefs, "wird_progress_percent", -1)
            val hero = if (percent >= 0) {
                "${arabicNumber(percent.coerceIn(0, 100))}٪"
            } else {
                lines.primary
            }
            val ringR = min(w * 0.28f, max(u * 0.13f, (h - topZone - u * 0.36f) / 2f))
            val ringCy = topZone + u * 0.13f + ringR
            if (percent >= 0) {
                val arcPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = max(3f, u * 0.016f)
                    strokeCap = Paint.Cap.ROUND
                    color = theme.hairline
                }
                canvas.drawCircle(w / 2, ringCy, ringR, arcPaint)
                arcPaint.color = Color.rgb(0x2E, 0xCC, 0x8F)
                canvas.drawArc(
                    RectF(w / 2 - ringR, ringCy - ringR, w / 2 + ringR, ringCy + ringR),
                    -90f, percent.coerceIn(0, 100) * 3.6f, false, arcPaint,
                )
            }
            val heroSize = fit(hero, heroCondensed(), ringR * 0.80f, ringR * 1.6f)
            drawLine(
                hero, heroCondensed(), heroSize, theme.ink,
                w / 2, ringCy + heroSize * 0.36f,
            )
            val doneSize = fit(lines.secondary, arabic(), u * 0.095f, w - pad * 2)
            drawLine(
                lines.secondary, arabic(), doneSize,
                if (theme.dark) theme.ink else blue,
                w / 2, ringCy + ringR + u * 0.115f,
            )
            val streak = text(prefs, "wird_streak_label")
                .ifBlank { lines.tertiary }
            if (!short) {
                val streakSize = fit(streak, arabic(), u * 0.068f, w - pad * 2)
                text(streak, arabic(), streakSize, theme.muted, w / 2, h - pad * 0.72f)
            }
        }

        private fun arabicNumber(value: Int): String =
            value.toString().map { ch ->
                if (ch in '0'..'9') '٠' + (ch - '0') else ch
            }.joinToString("")

        /**
         * التلاوة الجارية: صورة الكعبة كاملة غير مقصوصة
         * أعلى، وآية كاملة غير مقصوصة في مساحتها وحدها،
         * وموجة صوت صغيرة في شريطها، وأزرار تحكم في
         * شريطها أسفل فلا تراكب بين شيء وشيء.
         */
        fun recitation(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            val photoH = bandH(0.30f)
            photoBand(
                variantPhoto(R.drawable.widget_photo_kaaba_full), photoH,
                fitWhole = true,
                darken = 0.12f,
            )
            val headerSize = fit(lines.primary, arabic(), u * 0.082f, w - pad * 2)
            drawLine(
                lines.primary, arabic(), headerSize,
                if (theme.dark) theme.ink else blue,
                w / 2, photoH + headerSize * 1.45f,
            )
            val controlsH = max(u * 0.16f, h * 0.13f)
            val waveH = if (short) 0f else h * 0.055f
            val ayahTop = photoH + headerSize * 1.9f
            val ayahBottom = h - controlsH - waveH - u * 0.03f
            val follow = text(prefs, "recitation_follow_ayah_text")
                .ifBlank {
                    if (preview) {
                        "وَقُل رَّبِّ زِدْنِي عِلْمًا"
                    } else {
                        ""
                    }
                }
            if (follow.isNotBlank() && ayahBottom > ayahTop + u * 0.08f) {
                // الآية كاملة: الخط يصغر حتى تتسع كلها.
                wrapped(
                    follow, ayahFont(), u * 0.115f, theme.ink,
                    RectF(pad, ayahTop, w - pad, ayahBottom), maxLines = 14,
                )
            } else if (follow.isBlank()) {
                val hintSize = fit(lines.secondary, arabic(), u * 0.09f, w - pad * 2)
                text(
                    lines.secondary, arabic(), hintSize, theme.muted,
                    w / 2, (ayahTop + ayahBottom) / 2f,
                )
            }
            // موجة الصوت في شريطها وحده فوق الأزرار.
            val playing = text(prefs, "recitation_playback_status") == "playing"
            val waveBase = h - controlsH - u * 0.015f
            val heights = if (short) {
                emptyList()
            } else {
                listOf(0.35f, 0.65f, 1f, 0.55f, 0.85f, 0.45f, 0.75f, 0.3f)
            }
            val eqPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (playing) theme.accent else theme.hairline
            }
            val eqStep = w * 0.045f
            var eqX = w / 2 - eqStep * (heights.size - 1) / 2
            for (fraction in heights) {
                val bh = waveH * fraction
                canvas.drawRoundRect(
                    RectF(eqX - eqStep * 0.18f, waveBase - bh, eqX + eqStep * 0.18f, waveBase),
                    eqStep * 0.18f, eqStep * 0.18f, eqPaint,
                )
                eqX += eqStep
            }
            // أزرار التحكم في شريطها وحده أسفل.
            val cy = h - controlsH / 2f
            val glyph = min(u * 0.085f, controlsH * 0.34f)
            val glyphPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = theme.ink
            }
            fun triangle(cx: Float, flip: Boolean) {
                val path = Path()
                if (flip) {
                    path.moveTo(cx + glyph * 0.55f, cy - glyph * 0.8f)
                    path.lineTo(cx + glyph * 0.55f, cy + glyph * 0.8f)
                    path.lineTo(cx - glyph * 0.65f, cy)
                } else {
                    path.moveTo(cx - glyph * 0.55f, cy - glyph * 0.8f)
                    path.lineTo(cx - glyph * 0.55f, cy + glyph * 0.8f)
                    path.lineTo(cx + glyph * 0.65f, cy)
                }
                path.close()
                canvas.drawPath(path, glyphPaint)
            }
            fun bar(cx: Float) {
                canvas.drawRect(
                    cx - glyph * 0.15f, cy - glyph * 0.8f,
                    cx + glyph * 0.15f, cy + glyph * 0.8f, glyphPaint,
                )
            }
            bar(w * 0.20f - glyph * 0.75f)
            triangle(w * 0.20f + glyph * 0.35f, flip = true)
            canvas.drawCircle(
                w / 2, cy, glyph * 1.45f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = if (theme.dark) {
                        Color.argb(52, 255, 255, 255)
                    } else {
                        Color.argb(36, 29, 111, 201)
                    }
                },
            )
            if (playing) {
                bar(w / 2 - glyph * 0.38f)
                bar(w / 2 + glyph * 0.38f)
            } else {
                triangle(w / 2 + glyph * 0.12f, flip = false)
            }
            triangle(w * 0.80f - glyph * 0.35f, flip = false)
            bar(w * 0.80f + glyph * 0.75f)
        }

        /**
         * آية اليوم وحدها: صورة هادئة أعلى، والآية كاملة
         * غير مقصوصة في مساحتها، ومصدرها أسفلها.
         */
        fun ayah(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            val photoH = bandH(0.28f)
            photoBand(
                variantPhoto(R.drawable.widget_photo_mosque_bright), photoH,
                fitWhole = variantFitWhole(false),
            )
            val titleSize = fit("آية اليوم", display(), photoH * 0.42f, w * 0.8f)
            glassText("آية اليوم", display(), titleSize, w / 2, photoH * 0.66f)
            val refH = u * 0.13f
            val ayahTop = photoH + u * 0.07f
            val ayahBottom = h - refH
            val used = wrapped(
                lines.primary, ayahFont(), u * 0.105f, theme.ink,
                RectF(pad, ayahTop, w - pad, ayahBottom), maxLines = 12,
            )
            val refY = min(h - pad * 0.72f, ayahTop + used + u * 0.11f)
            val refSize = fit(lines.secondary, arabic(), u * 0.072f, w - pad * 2)
            drawLine(
                lines.secondary, arabic(), refSize,
                if (theme.dark) theme.accent else blue, w / 2, refY,
            )
        }

        /**
         * اتجاه القبلة وحده: بوصلة دائرية هادئة وإبرتها،
         * والدرجة بطلاً بعزل LTR، والمدينة والمسافة أسفل.
         */
        fun qibla(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            if (variant == "nabawi" || variant == "kaaba" ||
                variant == "bright_photo"
            ) {
                photoBand(
                    variantPhoto(R.drawable.widget_photo_kaaba_full), h * 0.24f,
                    fitWhole = true,
                )
            }
            val topZone = if (variant == "glass_dark" || variant == "thuluth_gold") {
                pad * 0.85f
            } else {
                h * 0.28f
            }
            text(
                "اتجاه القبلة", arabic(), u * 0.075f, theme.muted,
                w / 2, topZone + u * 0.075f,
            )
            val degrees = HamishWidgetData.int(prefs, "qibla_degrees_value", -1)
            val compassR = min(w * 0.19f, max(u * 0.11f, (h - topZone - u * 0.42f) / 2f))
            val compassCy = topZone + u * 0.13f + compassR
            if (degrees >= 0) {
                val cx = w / 2
                canvas.drawCircle(
                    cx, compassCy, compassR,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        style = Paint.Style.STROKE
                        strokeWidth = max(2f, compassR * 0.05f)
                        color = theme.hairline
                    },
                )
                // علامات الاتجاهات الأربع فقط، بلا ازدحام.
                val tickPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = theme.muted
                    strokeWidth = max(1.5f, u * 0.006f)
                    strokeCap = Paint.Cap.ROUND
                }
                for (i in 0 until 4) {
                    val angle = Math.toRadians(i * 90.0 - 90.0)
                    canvas.drawLine(
                        cx + (compassR * 1.08f * kotlin.math.cos(angle)).toFloat(),
                        compassCy + (compassR * 1.08f * kotlin.math.sin(angle)).toFloat(),
                        cx + (compassR * 1.22f * kotlin.math.cos(angle)).toFloat(),
                        compassCy + (compassR * 1.22f * kotlin.math.sin(angle)).toFloat(),
                        tickPaint,
                    )
                }
                val angle = Math.toRadians((degrees - 90).toDouble())
                canvas.drawLine(
                    cx, compassCy,
                    cx + (compassR * 0.82f * kotlin.math.cos(angle)).toFloat(),
                    compassCy + (compassR * 0.82f * kotlin.math.sin(angle)).toFloat(),
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        strokeWidth = max(3f, compassR * 0.09f)
                        strokeCap = Paint.Cap.ROUND
                        color = theme.heroAccent
                    },
                )
                canvas.drawCircle(
                    cx, compassCy, max(3f, compassR * 0.09f),
                    Paint(Paint.ANTI_ALIAS_FLAG).apply { color = theme.ink },
                )
                text(
                    "ش", arabic(), compassR * 0.40f, theme.muted,
                    cx, compassCy - compassR * 1.30f,
                )
            }
            val heroSize = fit(lines.primary, heroCondensed(), u * 0.17f, w - pad * 2)
            drawLine(
                lines.primary, heroCondensed(), heroSize, theme.ink,
                w / 2, compassCy + compassR + u * 0.185f,
            )
            val citySize = fit(lines.secondary, arabic(), u * 0.085f, w - pad * 2)
            drawLine(
                lines.secondary, arabic(), citySize,
                if (theme.dark) theme.accent else blue,
                w / 2, compassCy + compassR + u * 0.295f,
            )
            if (!short) {
                val detailSize = fit(lines.tertiary, arabic(), u * 0.068f, w - pad * 2)
                text(
                    lines.tertiary, arabic(), detailSize, theme.muted,
                    w / 2, h - pad * 0.72f,
                )
            }
        }

        /**
         * رمضان وحده: عنوان ثلث، والموعد القادم بطلاً
         * واضحاً، وإفطار وإمساك بسطر واحد هادئ. لا نصوص
         * صغيرة مزدحمة ولا أسطر زائدة.
         */
        fun ramadan(prefs: SharedPreferences, lines: HamishWidgetLines) {
            background()
            val photoH = bandH(0.34f)
            photoBand(
                variantPhoto(R.drawable.widget_photo_mosque_bright), photoH,
                fitWhole = variantFitWhole(false),
                darken = max(theme.photoScrim, 0.35f),
            )
            crescent(
                w - pad * 0.95f, pad * 0.95f, u * 0.052f, gold,
                Color.rgb(0x1A, 0x2A, 0x3A),
            )
            val headSize = fit(lines.primary, display(), photoH * 0.44f, w * 0.88f)
            glassText(lines.primary, display(), headSize, w / 2, photoH * 0.62f)
            val nextSize = fit(lines.secondary, arabic(), u * 0.115f, w - pad * 2)
            drawLine(
                lines.secondary, arabic(), nextSize,
                if (theme.dark) theme.ink else blue,
                w / 2, photoH + (h - photoH) * 0.36f,
            )
            val detailSize = fit(lines.tertiary, arabic(), u * 0.078f, w - pad * 2)
            text(
                lines.tertiary, arabic(), detailSize, theme.muted,
                w / 2, photoH + (h - photoH) * 0.62f,
            )
            // التاريخ الهجري وحده أسفل، بلا مدينة ولا غد مزدحم.
            if (!short) {
                val footer = lines.footer.substringBefore(" · ").trim()
                val footerSize = fit(footer, arabic(), u * 0.064f, w - pad * 2)
                text(
                    footer, arabic(), footerSize, theme.muted,
                    w / 2, h - pad * 0.72f,
                )
            }
        }
    }
}
