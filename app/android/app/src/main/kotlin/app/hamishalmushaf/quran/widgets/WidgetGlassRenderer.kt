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
import android.text.TextPaint
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text
import kotlin.math.max
import kotlin.math.min

/**
 * رسم الودجتات العشرة صورةً واحدة بأمر حازم 2026-12-31:
 * الصورتان الأوليان لكل الودجت من كل شيء حتى الخط،
 * والخط زجاجي مع الخلفيات، والصورة الثالثة لودجت
 * الأيام مع آية واليوم بنفس الخط، والخطوط نفسها.
 *
 * الصورة الأولى: بطاقة بيضاء مستديرة، صورة حقيقية في
 * أعلاها ووقت زجاجي رفيع فوقها، وتحت الصورة نص عربي
 * عريض أزرق واضح من أول نظرة.
 * الصورة الثانية: أسود، حبة حمراء، وقت ضخم مكثف
 * أبيض ودقائقه حمراء، واليوم بخط الثلث أبيض فوق
 * الوقت، وصف مواقيت تحت.
 * الصورة الثالثة: أسود يذوب في أزرق، اليوم ضخماً بخط
 * الثلث الأبيض، وآية تحته بنفس الخط، وصف مواقيت.
 *
 * الرسم Bitmap داخل ImageView وحده: عنصر مدعوم رسمياً
 * في RemoteViews فلا «Can't load widget» أبداً، والحجم
 * مرن لأن الرسم على أبعاد الخلية الفعلية عند كل تحجيم،
 * والخط الزجاجي تدرج شفاف فوق الصورة لا يستطيع
 * TextView وحده رسمه. كل ودجت بهدف مختلف تماماً:
 * صلاة قادمة، مواقيت كاملة، ساعة الآن، أيام وآية،
 * ورد، ذكر، تلاوة، آية اليوم، قبلة، رمضان.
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

    /** خط الوقت الرفيع الزجاجي في الصورة الأولى. */
    private fun thin(context: Context) =
        font(context, "poppins_light", R.font.poppins_light)

    /** خط الوقت الضخم المكثف في الصورة الثانية. */
    private fun condensed(context: Context) =
        font(context, "oswald_bold", R.font.oswald_bold)

    /** خط الثلث لليوم والآية في الصورتين الثانية والثالثة. */
    private fun thuluth(context: Context) =
        font(context, "katibeh_regular", R.font.katibeh_regular)

    /** خط عائلة المستخدم المختارة من الإعدادات، يعمل فعلاً. */
    private fun family(context: Context, family: String): Typeface =
        when (family) {
            "cairo" -> font(context, "cairo_extrabold", R.font.cairo_extrabold)
            "tajawal" -> font(context, "tajawal_bold", R.font.tajawal_bold)
            "amiri" -> font(context, "amiri_bold", R.font.amiri_bold)
            "ruqaa" -> font(context, "aref_ruqaa", R.font.aref_ruqaa)
            "thuluth" -> thuluth(context)
            // خطوط الصور بالتحديد عائلات قابلة للاختيار
            // تعمل بالكامل في الودجتات كلها.
            "almarai" -> cairo(context)
            "poppins" -> thin(context)
            "oswald" -> condensed(context)
            else -> font(
                context,
                "ibm_plex_sans_arabic_bold",
                R.font.ibm_plex_sans_arabic_bold,
            )
        }

    private fun amiri(context: Context) =
        font(context, "amiri_bold", R.font.amiri_bold)

    private fun cairo(context: Context) =
        font(context, "almarai_extrabold", R.font.almarai_extrabold)

    /**
     * حد آمن لمجموع بكسلات صورة الودجت الواحدة
     * (إصلاح 0.3.8): نحو 350 ألف بكسل ARGB_8888
     * أي نحو 1.4MB خاماً، تحت حد Binder/Parcel
     * بمسافة آمنة، والمشغّل يكبّرها fitXY لملء
     * الخلية فتبقى حادة عملياً في مقاسات الودجت.
     */
    private const val MAX_PIXELS = 350_000

    /** أبعاد رسم محدودة البكسلات تناسبياً أبداً فوق الحد. */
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
     * صورة زجاجية أبسط عند أي فشل جزئي في الرسم
     * الكامل: تدرج وهلال وإطار ذهبي وأسطر الودجت
     * نفسها بخط النظام، بلا صور وبلا خطوط خاصة
     * وبلا قصاصة نصية احتياطية.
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
        val wf = w.toFloat()
        val hf = h.toFloat()
        val radius = min(wf, hf) * 0.11f
        val path = Path().apply {
            addRoundRect(RectF(0f, 0f, wf, hf), radius, radius, Path.Direction.CW)
        }
        canvas.clipPath(path)
        canvas.drawRect(
            RectF(0f, 0f, wf, hf),
            Paint().apply {
                shader = LinearGradient(
                    0f, 0f, wf, hf,
                    Color.rgb(0x07, 0x1E, 0x2A),
                    Color.rgb(0x0B, 0x3D, 0xC9),
                    Shader.TileMode.CLAMP,
                )
            },
        )
        val gold = Color.rgb(0xE3, 0xC5, 0x78)
        val inset = min(wf, hf) * 0.045f
        canvas.drawRoundRect(
            RectF(inset, inset, wf - inset, hf - inset),
            radius * 0.8f, radius * 0.8f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = max(1.5f, min(wf, hf) * 0.008f)
                color = Color.argb(170, Color.red(gold), Color.green(gold), Color.blue(gold))
            },
        )
        // هلال زجاجي في الزاوية.
        val cr = min(wf, hf) * 0.13f
        val cx = wf - cr * 1.5f
        val cy = cr * 1.5f
        canvas.drawCircle(cx, cy, cr, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(210, 255, 255, 255)
        })
        canvas.drawCircle(
            cx + cr * 0.45f, cy - cr * 0.25f, cr * 0.85f,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.rgb(0x0A, 0x2A, 0x44)
            },
        )
        fun simpleText(value: String, size: Float, y: Float, color: Int, bold: Boolean) {
            if (value.isBlank()) return
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
                textSize = size
                this.color = color
                textAlign = Paint.Align.CENTER
            }
            var fitted = size
            val measured = paint.measureText(value)
            if (measured > wf * 0.86f && measured > 0f) {
                fitted = size * wf * 0.86f / measured
                paint.textSize = fitted
            }
            canvas.drawText(value, wf / 2, y, paint)
        }
        simpleText(lines.title, min(wf, hf) * 0.11f, hf * 0.30f, gold, true)
        simpleText(lines.primary, min(wf, hf) * 0.20f, hf * 0.58f, Color.WHITE, true)
        simpleText(
            lines.secondary, min(wf, hf) * 0.10f, hf * 0.78f,
            Color.argb(225, 255, 255, 255), false,
        )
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
        val (w, h) = boundedSize(context, widthDp, heightDp)
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val scale = HamishWidgetAppearance
            .fontChoice(prefs, appWidgetId).scalePercent / 100f
        val fam = family(
            context,
            HamishWidgetAppearance.fontChoice(prefs, appWidgetId).family,
        )
        val draw = Draw(context, canvas, w.toFloat(), h.toFloat(), scale, fam)
        when (kind) {
            "prayer_card" -> draw.prayerCard(prefs, lines)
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

    private class Draw(
        private val context: Context,
        private val canvas: Canvas,
        private val w: Float,
        private val h: Float,
        private val scale: Float,
        private val fam: Typeface,
    ) {
        private val pad = min(w, h) * 0.07f
        private val radius = min(w, h) * 0.11f
        private val blue = Color.rgb(0x1D, 0x6F, 0xC9)
        private val red = Color.rgb(0xE8, 0x3B, 0x30)
        private val ink = Color.rgb(0x14, 0x1A, 0x22)

        /**
         * تناغم خطوط الصور: بوبينز وأوزوالد لاتينيان
         * للأرقام والوقت، فالنص العربي بهما يرسم
         * بالمراعي العريض تلقائياً لا بخط نظام غريب،
         * وكل خط يعمل في دوره كما في الصور تماماً.
         */
        private fun effective(typeface: Typeface, text: String): Typeface =
            if (
                (typeface === thin(context) || typeface === condensed(context)) &&
                text.any { it in '\u0600'..'\u06FF' }
            ) {
                cairo(context)
            } else {
                typeface
            }

        private fun paint(
            typeface: Typeface,
            size: Float,
            color: Int,
            align: Paint.Align = Paint.Align.CENTER,
        ) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            this.typeface = typeface
            textSize = size * scale
            this.color = color
            textAlign = align
        }

        /** أكبر خط يلائم العرض، فلا قص في أي حجم. */
        private fun fit(
            text: String,
            typeface: Typeface,
            maxSize: Float,
            maxWidth: Float,
        ): Float {
            if (text.isBlank()) return maxSize
            val p = paint(effective(typeface, text), maxSize, Color.WHITE)
            val measured = p.measureText(text)
            return if (measured <= maxWidth) {
                maxSize
            } else {
                maxSize * maxWidth / measured
            }
        }

        private fun clipCard() {
            val path = Path().apply {
                addRoundRect(RectF(0f, 0f, w, h), radius, radius, Path.Direction.CW)
            }
            canvas.clipPath(path)
        }

        private fun photo(resId: Int, rect: RectF, darken: Float = 0f) {
            // فك ترميز مقصوص العينة على قدر المستطيل
            // مضاعفاً، فلا صورة كاملة الحجم في الذاكرة
            // عند كل تحديث ودجت.
            val bounds = BitmapFactory.Options().apply {
                inJustDecodeBounds = true
            }
            BitmapFactory.decodeResource(context.resources, resId, bounds)
            var sample = 1
            while (
                bounds.outWidth / (sample * 2) >= rect.width() * 2 &&
                bounds.outHeight / (sample * 2) >= rect.height() * 2
            ) {
                sample *= 2
            }
            val source = BitmapFactory.decodeResource(
                context.resources, resId,
                BitmapFactory.Options().apply { inSampleSize = sample },
            ) ?: return
            val scaleFactor = max(rect.width() / source.width, rect.height() / source.height)
            val sw = rect.width() / scaleFactor
            val sh = rect.height() / scaleFactor
            val left = (source.width - sw) / 2f
            val top = (source.height - sh) / 2f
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
                canvas.drawRect(
                    rect,
                    Paint().apply {
                        color = Color.argb((darken * 255).toInt(), 4, 10, 18)
                    },
                )
            }
            source.recycle()
        }

        private fun fill(color: Int, rect: RectF = RectF(0f, 0f, w, h)) {
            canvas.drawRect(rect, Paint().apply { this.color = color })
        }

        private fun gradient(top: Int, bottom: Int, rect: RectF = RectF(0f, 0f, w, h)) {
            canvas.drawRect(
                rect,
                Paint().apply {
                    shader = LinearGradient(
                        0f, rect.top, 0f, rect.bottom,
                        top, bottom, Shader.TileMode.CLAMP,
                    )
                },
            )
        }

        /**
         * الخط الزجاجي: حروف شفافة بتدرج أبيض يذوب في
         * الخلفية، بحد رفيع وظل خفيف، كما في الصور.
         */
        private fun glassText(
            text: String,
            typeface: Typeface,
            size: Float,
            cx: Float,
            baseline: Float,
            tint: Int = Color.WHITE,
        ) {
            if (text.isBlank()) return
            val p = paint(effective(typeface, text), size, Color.WHITE)
            val top = baseline - size * scale
            p.shader = LinearGradient(
                0f, top, 0f, baseline + size * 0.18f,
                intArrayOf(
                    Color.argb(235, Color.red(tint), Color.green(tint), Color.blue(tint)),
                    Color.argb(150, Color.red(tint), Color.green(tint), Color.blue(tint)),
                    Color.argb(90, Color.red(tint), Color.green(tint), Color.blue(tint)),
                ),
                floatArrayOf(0f, 0.55f, 1f),
                Shader.TileMode.CLAMP,
            )
            p.setShadowLayer(size * 0.06f, 0f, size * 0.03f, Color.argb(90, 0, 0, 0))
            canvas.drawText(text, cx, baseline, p)
            val stroke = paint(effective(typeface, text), size, Color.argb(70, 255, 255, 255))
            stroke.style = Paint.Style.STROKE
            stroke.strokeWidth = max(1f, size * 0.012f)
            canvas.drawText(text, cx, baseline, stroke)
        }

        private fun text(
            value: String,
            typeface: Typeface,
            size: Float,
            color: Int,
            cx: Float,
            baseline: Float,
        ) {
            if (value.isBlank()) return
            val p = paint(effective(typeface, value), size, color)
            canvas.drawText(value, cx, baseline, p)
        }

        /** نص ملتف بمحاذاة وسط، يعيد الارتفاع المستعمل. */
        private fun wrapped(
            value: String,
            typeface: Typeface,
            size: Float,
            color: Int,
            rect: RectF,
            maxLines: Int,
        ): Float {
            if (value.isBlank()) return 0f
            val p = paint(effective(typeface, value), size, color)
            val layout = StaticLayout.Builder
                .obtain(value, 0, value.length, p, rect.width().toInt())
                .setAlignment(Layout.Alignment.ALIGN_CENTER)
                .setMaxLines(maxLines)
                .setEllipsize(android.text.TextUtils.TruncateAt.END)
                .setLineSpacing(0f, 1.25f)
                .build()
            canvas.save()
            canvas.translate(rect.left, rect.top)
            layout.draw(canvas)
            canvas.restore()
            return layout.height.toFloat()
        }

        private fun pill(label: String, cx: Float, top: Float, bg: Int, fg: Int) {
            if (label.isBlank()) return
            val size = min(w, h) * 0.085f
            val p = paint(cairo(context), size, fg)
            val textWidth = p.measureText(label)
            val pw = textWidth + size * 1.6f
            val ph = size * 1.9f
            val rect = RectF(cx - pw / 2, top, cx + pw / 2, top + ph)
            canvas.drawRoundRect(rect, ph / 2, ph / 2, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = bg
            })
            canvas.drawText(label, cx, top + ph * 0.72f, p)
        }

        /** صف المواقيت الستة كما في الصورتين الثانية والثالثة. */
        private fun prayerRow(prefs: SharedPreferences, bottom: Float, dark: Boolean) {
            val names = listOf("الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء")
            val keys = listOf(
                "prayer_fajr", "prayer_sunrise", "prayer_dhuhr",
                "prayer_asr", "prayer_maghrib", "prayer_isha",
            )
            val next = text(prefs, "prayer_next_name")
            val colW = (w - pad * 2) / 6f
            val nameSize = min(w, h) * 0.062f
            val timeSize = min(w, h) * 0.075f
            // RTL: الفجر يميناً والعشاء يساراً.
            for (i in names.indices) {
                val cx = w - pad - colW * (i + 0.5f)
                val isNext = names[i] == next
                text(
                    names[i], fam, nameSize,
                    if (isNext) red else if (dark) Color.rgb(0xB0, 0xBE, 0xC5) else ink,
                    cx, bottom - timeSize * 1.7f,
                )
                text(
                    text(prefs, keys[i]).substringBefore(' '),
                    condensed(context), timeSize,
                    if (isNext) red else if (dark) Color.WHITE else ink,
                    cx, bottom,
                )
            }
            val linePaint = Paint().apply {
                color = if (dark) Color.argb(70, 255, 255, 255) else Color.argb(50, 0, 0, 0)
                strokeWidth = max(1f, h * 0.004f)
            }
            canvas.drawLine(
                pad, bottom - timeSize * 2.3f, w - pad, bottom - timeSize * 2.3f, linePaint,
            )
        }

        private fun weekday(prefs: SharedPreferences): String =
            text(prefs, "prayer_date_label").substringBefore(' ')

        private fun progressBar(percent: Int, rect: RectF, color: Int, track: Int) {
            val r = rect.height() / 2
            canvas.drawRoundRect(rect, r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = track
            })
            val filled = RectF(
                rect.right - rect.width() * percent.coerceIn(0, 100) / 100f,
                rect.top, rect.right, rect.bottom,
            )
            if (filled.width() > r) {
                canvas.drawRoundRect(filled, r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    this.color = color
                })
            }
        }

        // ---- تصاميم جديدة 0.3.8 لكل الودجتات العشرة ----
        // زخارف زجاجية خفيفة مرسومة: إطار ذهبي داخلي،
        // هلال، نجوم، حلقة نقاط، علامات بوصلة، معينات
        // زوايا وأقواس توهج، لكل ودجت لمسته الخاصة.

        private val gold = Color.rgb(0xE3, 0xC5, 0x78)

        private fun innerBorder(color: Int, alpha: Int = 150) {
            val inset = min(w, h) * 0.035f
            canvas.drawRoundRect(
                RectF(inset, inset, w - inset, h - inset),
                radius * 0.85f, radius * 0.85f,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = max(1.5f, min(w, h) * 0.007f)
                    this.color = Color.argb(
                        alpha, Color.red(color), Color.green(color), Color.blue(color),
                    )
                },
            )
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

        private fun stars(color: Int) {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
            val points = listOf(
                0.08f to 0.14f, 0.20f to 0.07f, 0.86f to 0.10f,
                0.93f to 0.24f, 0.12f to 0.86f, 0.90f to 0.84f,
                0.70f to 0.06f, 0.32f to 0.92f,
            )
            for ((fx, fy) in points) {
                canvas.drawCircle(
                    w * fx, h * fy, max(1.5f, min(w, h) * 0.008f), paint,
                )
            }
        }

        private fun dotsRing(cx: Float, cy: Float, r: Float, color: Int) {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
            val dot = max(2f, min(w, h) * 0.012f)
            for (i in 0 until 36) {
                val angle = Math.toRadians(i * 10.0)
                canvas.drawCircle(
                    cx + (r * kotlin.math.cos(angle)).toFloat(),
                    cy + (r * kotlin.math.sin(angle)).toFloat(),
                    dot, paint,
                )
            }
        }

        private fun compassTicks(cx: Float, cy: Float, r: Float, color: Int) {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = color
                strokeWidth = max(1.5f, min(w, h) * 0.008f)
                strokeCap = Paint.Cap.ROUND
            }
            for (i in 0 until 24) {
                val angle = Math.toRadians(i * 15.0)
                val inner = if (i % 6 == 0) r * 1.12f else r * 1.20f
                canvas.drawLine(
                    cx + (inner * kotlin.math.cos(angle)).toFloat(),
                    cy + (inner * kotlin.math.sin(angle)).toFloat(),
                    cx + (r * 1.32f * kotlin.math.cos(angle)).toFloat(),
                    cy + (r * 1.32f * kotlin.math.sin(angle)).toFloat(),
                    paint,
                )
            }
        }

        private fun cornerDiamonds(color: Int) {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }
            val s = min(w, h) * 0.028f
            val m = min(w, h) * 0.075f
            for ((cx, cy) in listOf(m to m, w - m to m, m to h - m, w - m to h - m)) {
                val path = Path().apply {
                    moveTo(cx, cy - s)
                    lineTo(cx + s, cy)
                    lineTo(cx, cy + s)
                    lineTo(cx - s, cy)
                    close()
                }
                canvas.drawPath(path, paint)
            }
        }

        private fun glowArc(color: Int) {
            canvas.drawArc(
                RectF(-w * 0.25f, -h * 0.55f, w * 1.25f, h * 0.45f),
                15f, 150f, false,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = max(2f, min(w, h) * 0.02f)
                    this.color = Color.argb(
                        90, Color.red(color), Color.green(color), Color.blue(color),
                    )
                },
            )
        }

        private fun accentBar(y: Float, color: Int) {
            val bw = w * 0.22f
            val bh = max(3f, h * 0.014f)
            canvas.drawRoundRect(
                RectF(w / 2 - bw / 2, y, w / 2 + bw / 2, y + bh),
                bh / 2, bh / 2,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color },
            )
        }

        // ---- الصورة الأولى: بطاقة بيضاء وصورة ووقت زجاجي ----

        /** هدفها: الصلاة القادمة وعدّها، لا غير. */
        fun prayerCard(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            fill(Color.WHITE)
            val photoH = h * 0.58f
            photo(R.drawable.widget_photo_mosque, RectF(0f, 0f, w, photoH))
            val time = lines.primary.substringBefore(' ')
            val size = fit(time, thin(context), photoH * 0.52f, w * 0.86f)
            glassText(time, thin(context), size, w / 2, photoH * 0.62f)
            text(
                lines.tertiary, fam, min(w, h) * 0.075f,
                Color.argb(230, 255, 255, 255), w / 2, photoH * 0.86f,
            )
            text(
                "الصلاة القادمة", fam, min(w, h) * 0.085f,
                Color.rgb(0x5A, 0x6B, 0x7A), w / 2, photoH + h * 0.14f,
            )
            val countdown = lines.secondary
            val cSize = fit(countdown, cairo(context), h * 0.13f, w - pad * 2)
            text(countdown, cairo(context), cSize, blue, w / 2, photoH + h * 0.30f)
            text(
                lines.footer, fam, min(w, h) * 0.07f,
                Color.rgb(0x5A, 0x6B, 0x7A), w / 2, h - pad * 0.7f,
            )
            // تصميم جديد: شريط تمييز أزرق وإطار ذهبي.
            accentBar(photoH + h * 0.035f, blue)
            innerBorder(gold, 120)
        }

        /** هدفها: ساعة الآن كبيرة، والقادمة وعدّها تحتها. */
        fun clockGlass(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            val photoH = h * 0.66f
            photo(R.drawable.widget_photo_kiswah, RectF(0f, 0f, w, photoH), 0.25f)
            fill(Color.WHITE, RectF(0f, photoH, w, h))
            val size = fit(lines.primary, thin(context), photoH * 0.55f, w * 0.88f)
            glassText(lines.primary, thin(context), size, w / 2, photoH * 0.60f)
            text(
                weekday(prefs), thuluth(context), photoH * 0.20f,
                Color.argb(235, 255, 255, 255), w / 2, photoH * 0.88f,
            )
            val next = lines.secondary
            val nSize = fit(next, cairo(context), h * 0.11f, w - pad * 2)
            text(next, cairo(context), nSize, ink, w / 2, photoH + h * 0.16f)
            text(
                lines.dense1, cairo(context), h * 0.10f, blue,
                w / 2, photoH + h * 0.29f,
            )
            // تصميم جديد: حلقة نقاط حول الساعة وإطار.
            dotsRing(w / 2, photoH * 0.46f, min(w, photoH) * 0.44f, Color.argb(120, 255, 255, 255))
            innerBorder(gold, 110)
        }

        /** هدفها: ذكر اليوم وعدّاده وزر التسبيح. */
        fun dhikr(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            fill(Color.WHITE)
            val photoH = h * 0.44f
            photo(R.drawable.widget_photo_kiswah, RectF(0f, 0f, w, photoH), 0.35f)
            val dhikrSize = fit(lines.title, thuluth(context), photoH * 0.42f, w * 0.88f)
            glassText(lines.title, thuluth(context), dhikrSize, w / 2, photoH * 0.66f)
            val count = lines.primary.map { ch ->
                if (ch in '٠'..'٩') ('0' + (ch - '٠')) else ch
            }.joinToString("")
            val countSize = fit(count, condensed(context), h * 0.30f, w * 0.7f)
            text(
                count, condensed(context), countSize, blue,
                w / 2, photoH + h * 0.34f,
            )
            text(
                lines.secondary, fam, min(w, h) * 0.085f,
                Color.rgb(0x5A, 0x6B, 0x7A), w / 2, photoH + h * 0.45f,
            )
            pill("سبّح", w / 2, h - h * 0.16f, blue, Color.WHITE)
            // تصميم جديد: حلقة نقاط برتقالية حول العدد.
            dotsRing(
                w / 2, photoH + h * 0.22f, min(w, h) * 0.30f,
                Color.argb(170, 0xF2, 0x8C, 0x28),
            )
            innerBorder(blue, 90)
        }

        /** هدفها: آية اليوم وحدها بمصدرها. */
        fun ayah(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            fill(Color.WHITE)
            val photoH = h * 0.34f
            photo(R.drawable.widget_photo_mosque, RectF(0f, 0f, w, photoH), 0.2f)
            glassText(
                "آية اليوم", thuluth(context), photoH * 0.42f, w / 2, photoH * 0.68f,
            )
            val ayahSize = if (lines.primary.length > 140) h * 0.075f else h * 0.095f
            val used = wrapped(
                lines.primary, amiri(context), ayahSize, ink,
                RectF(pad, photoH + h * 0.05f, w - pad, h * 0.86f), 5,
            )
            text(
                lines.secondary, fam, min(w, h) * 0.075f, blue,
                w / 2, min(h - pad * 0.7f, photoH + h * 0.05f + used + h * 0.09f),
            )
            // تصميم جديد: إطار مزدوج ومعينات زوايا ذهبية.
            innerBorder(gold, 170)
            cornerDiamonds(gold)
        }

        // ---- الصورة الثانية: أسود ووقت ضخم وحبة حمراء ----

        /** هدفها: مواقيت اليوم الستة كلها. */
        fun prayerDark(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            gradient(Color.rgb(0x0A, 0x0A, 0x0C), Color.rgb(0x1A, 0x0E, 0x0E))
            val dateLabel = text(prefs, "prayer_date_label")
            pill(
                dateLabel.ifBlank { lines.title }, w / 2, pad * 0.7f,
                red, Color.WHITE,
            )
            val time = lines.primary
            val size = fit(time, condensed(context), h * 0.40f, w * 0.92f)
            val baseline = h * 0.62f
            // الساعات بيضاء زجاجية والدقائق حمراء كما في الصورة.
            val colon = time.indexOf(':')
            if (colon > 0) {
                val hours = time.substring(0, colon + 1)
                val minutes = time.substring(colon + 1)
                val p = paint(condensed(context), size, Color.WHITE)
                val total = p.measureText(time)
                val hoursWidth = p.measureText(hours)
                glassText(
                    hours, condensed(context), size,
                    w / 2 - total / 2 + hoursWidth / 2, baseline,
                )
                text(
                    minutes, condensed(context), size, red,
                    w / 2 + hoursWidth / 2, baseline,
                )
            } else {
                glassText(time, condensed(context), size, w / 2, baseline)
            }
            // اليوم بخط الثلث أبيض فوق الوقت كما في الصورة.
            text(
                weekday(prefs), thuluth(context), size * 0.34f,
                Color.argb(240, 255, 255, 255), w * 0.72f, baseline - size * 0.08f,
            )
            text(
                lines.secondary, cairo(context), min(w, h) * 0.09f,
                Color.rgb(0xFF, 0xC9, 0xC4), w / 2, baseline + h * 0.11f,
            )
            prayerRow(prefs, h - pad * 0.8f, dark = true)
            // تصميم جديد: قوس توهج أحمر وإطار ذهبي رفيع.
            glowArc(red)
            innerBorder(gold, 100)
        }

        /** هدفها: ورد اليوم وسلسلة الحضور وأسبوعه. */
        fun wird(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            gradient(Color.rgb(0x07, 0x14, 0x10), Color.rgb(0x0E, 0x2A, 0x1E))
            pill("ورد اليوم", w / 2, pad * 0.7f, red, Color.WHITE)
            val percent = HamishWidgetData.int(prefs, "wird_progress_percent", -1)
            val hero = if (percent >= 0) "${percent.coerceIn(0, 100)}%" else lines.primary
            val size = fit(hero, condensed(context), h * 0.34f, w * 0.9f)
            glassText(hero, condensed(context), size, w / 2, h * 0.58f)
            text(
                lines.secondary, cairo(context), min(w, h) * 0.10f,
                Color.WHITE, w / 2, h * 0.70f,
            )
            if (percent >= 0) {
                progressBar(
                    percent,
                    RectF(pad, h * 0.76f, w - pad, h * 0.76f + h * 0.035f),
                    Color.rgb(0x2E, 0xCC, 0x8F), Color.argb(60, 255, 255, 255),
                )
            }
            val streak = text(prefs, "wird_streak_label")
            text(
                streak.ifBlank { lines.tertiary }, fam, min(w, h) * 0.08f,
                Color.rgb(0xC8, 0xE6, 0xD5), w / 2, h - pad * 0.8f,
            )
            // تصميم جديد: قوس تقدم دائري حول النسبة.
            if (percent >= 0) {
                val r = min(w, h) * 0.30f
                canvas.drawArc(
                    RectF(w / 2 - r, h * 0.44f - r, w / 2 + r, h * 0.44f + r),
                    -90f, percent.coerceIn(0, 100) * 3.6f, false,
                    Paint(Paint.ANTI_ALIAS_FLAG).apply {
                        style = Paint.Style.STROKE
                        strokeWidth = max(3f, min(w, h) * 0.018f)
                        strokeCap = Paint.Cap.ROUND
                        color = Color.rgb(0x2E, 0xCC, 0x8F)
                    },
                )
            }
            innerBorder(gold, 90)
        }

        /** هدفها: التلاوة الجارية وآيتها وتحكمها. */
        fun recitation(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            photo(R.drawable.widget_photo_kiswah, RectF(0f, 0f, w, h), 0.62f)
            val header = lines.primary
            val hSize = fit(header, cairo(context), min(w, h) * 0.11f, w - pad * 2)
            text(header, cairo(context), hSize, Color.WHITE, w / 2, pad + hSize)
            val follow = text(prefs, "recitation_follow_ayah_text")
            if (follow.isNotBlank()) {
                val aSize = if (follow.length > 160) h * 0.085f else h * 0.11f
                wrapped(
                    follow, amiri(context), aSize, Color.rgb(0xFF, 0xFD, 0xF4),
                    RectF(pad, h * 0.24f, w - pad, h * 0.78f), 6,
                )
            } else {
                text(
                    lines.secondary, fam, min(w, h) * 0.10f,
                    Color.WHITE, w / 2, h * 0.52f,
                )
            }
            val playing = text(prefs, "recitation_playback_status") == "playing"
            val cy = h - h * 0.11f
            val glyph = min(w, h) * 0.11f
            val white = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
            fun triangle(cx: Float, flip: Boolean) {
                val path = Path()
                if (flip) {
                    path.moveTo(cx + glyph * 0.5f, cy - glyph * 0.85f)
                    path.lineTo(cx + glyph * 0.5f, cy + glyph * 0.15f)
                    path.lineTo(cx - glyph * 0.6f, cy - glyph * 0.35f)
                } else {
                    path.moveTo(cx - glyph * 0.5f, cy - glyph * 0.85f)
                    path.lineTo(cx - glyph * 0.5f, cy + glyph * 0.15f)
                    path.lineTo(cx + glyph * 0.6f, cy - glyph * 0.35f)
                }
                path.close()
                canvas.drawPath(path, white)
            }
            fun bar(cx: Float) {
                canvas.drawRect(
                    cx - glyph * 0.14f, cy - glyph * 0.85f,
                    cx + glyph * 0.14f, cy + glyph * 0.15f, white,
                )
            }
            bar(w * 0.18f - glyph * 0.55f)
            triangle(w * 0.18f + glyph * 0.25f, flip = true)
            val r = glyph * 1.05f
            canvas.drawCircle(
                w / 2, cy - glyph * 0.35f, r,
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.argb(70, 255, 255, 255)
                },
            )
            if (playing) {
                bar(w / 2 - glyph * 0.32f)
                bar(w / 2 + glyph * 0.32f)
            } else {
                triangle(w / 2 + glyph * 0.08f, flip = false)
            }
            triangle(w * 0.82f - glyph * 0.25f, flip = false)
            bar(w * 0.82f + glyph * 0.55f)
            // تصميم جديد: أعمدة موجة صوت زجاجية أعلى التحكم.
            val eqPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(150, 255, 255, 255)
            }
            val heights = listOf(0.35f, 0.65f, 1f, 0.55f, 0.85f, 0.45f, 0.75f, 0.3f)
            val eqBase = h * 0.80f
            val eqMax = h * 0.07f
            val eqStep = w * 0.055f
            var eqX = w / 2 - eqStep * (heights.size - 1) / 2
            for (fraction in heights) {
                val bh = eqMax * fraction
                canvas.drawRoundRect(
                    RectF(eqX - eqStep * 0.18f, eqBase - bh, eqX + eqStep * 0.18f, eqBase),
                    eqStep * 0.18f, eqStep * 0.18f, eqPaint,
                )
                eqX += eqStep
            }
            innerBorder(gold, 90)
        }

        /** هدفها: اتجاه القبلة ودرجته ومسافته. */
        fun qibla(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            gradient(Color.rgb(0x08, 0x10, 0x1C), Color.rgb(0x10, 0x24, 0x3A))
            pill("اتجاه القبلة", w / 2, pad * 0.7f, red, Color.WHITE)
            val degrees = HamishWidgetData.int(prefs, "qibla_degrees_value", -1)
            val size = fit(lines.primary, condensed(context), h * 0.32f, w * 0.62f)
            glassText(lines.primary, condensed(context), size, w * 0.38f, h * 0.60f)
            if (degrees >= 0) {
                val cx = w * 0.78f
                val cy = h * 0.48f
                val r = min(w, h) * 0.20f
                val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = max(2f, r * 0.07f)
                    color = Color.argb(160, 255, 255, 255)
                }
                canvas.drawCircle(cx, cy, r, ring)
                val angle = Math.toRadians((degrees - 90).toDouble())
                val needle = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    strokeWidth = max(3f, r * 0.10f)
                    strokeCap = Paint.Cap.ROUND
                    color = red
                }
                canvas.drawLine(
                    cx, cy,
                    cx + (r * 0.82f * kotlin.math.cos(angle)).toFloat(),
                    cy + (r * 0.82f * kotlin.math.sin(angle)).toFloat(),
                    needle,
                )
                text("ش", fam, r * 0.42f, Color.WHITE, cx, cy - r - r * 0.12f)
            }
            text(
                lines.secondary, cairo(context), min(w, h) * 0.10f,
                Color.WHITE, w / 2, h * 0.76f,
            )
            text(
                lines.tertiary, fam, min(w, h) * 0.08f,
                Color.rgb(0xB0, 0xBE, 0xC5), w / 2, h - pad * 0.8f,
            )
            // تصميم جديد: علامات بوصلة ونجوم وإطار.
            if (degrees >= 0) {
                compassTicks(w * 0.78f, h * 0.48f, min(w, h) * 0.20f, Color.argb(160, 255, 255, 255))
            }
            stars(Color.argb(140, 255, 255, 255))
            innerBorder(gold, 90)
        }

        /** هدفها: رمضان وإفطاره وإمساكه وعدّهما. */
        fun ramadan(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            photo(R.drawable.widget_photo_mosque, RectF(0f, 0f, w, h), 0.55f)
            val headSize = fit(lines.primary, thuluth(context), h * 0.20f, w * 0.9f)
            glassText(lines.primary, thuluth(context), headSize, w / 2, h * 0.34f)
            val nextSize = fit(lines.secondary, cairo(context), h * 0.11f, w - pad * 2)
            text(lines.secondary, cairo(context), nextSize, Color.WHITE, w / 2, h * 0.55f)
            text(
                lines.tertiary, fam, min(w, h) * 0.085f,
                Color.rgb(0xFF, 0xE9, 0xB8), w / 2, h * 0.70f,
            )
            text(
                lines.footer, fam, min(w, h) * 0.075f,
                Color.argb(220, 255, 255, 255), w / 2, h - pad * 0.8f,
            )
            // تصميم جديد: هلال ذهبي ونجوم وإطار.
            crescent(
                w - min(w, h) * 0.16f, min(w, h) * 0.16f,
                min(w, h) * 0.075f, gold, Color.rgb(0x1A, 0x2A, 0x3A),
            )
            stars(Color.argb(180, 255, 233, 184))
            innerBorder(gold, 130)
        }

        // ---- الصورة الثالثة: أيام وآية بخط الثلث ----

        /** هدفها: اليوم والتاريخان وآية، وصف مواقيت. */
        fun days(prefs: SharedPreferences, lines: HamishWidgetLines) {
            clipCard()
            gradient(Color.rgb(0x02, 0x02, 0x08), Color.rgb(0x0B, 0x3D, 0xC9))
            val hijri = text(prefs, "qibla_hijri_label")
            val gregorian = text(prefs, "prayer_date_label")
                .substringAfter(' ', "")
            text(
                listOf(hijri, gregorian).filter { it.isNotBlank() }
                    .joinToString(" · "),
                fam, min(w, h) * 0.075f,
                Color.argb(235, 255, 255, 255), w / 2, pad + min(w, h) * 0.075f,
            )
            val day = lines.title.ifBlank { weekday(prefs) }
            val daySize = fit(day, thuluth(context), h * 0.34f, w * 0.94f)
            glassText(day, thuluth(context), daySize, w / 2, h * 0.44f)
            val ayah = text(prefs, "ayah_text")
            if (ayah.isNotBlank()) {
                val aSize = if (ayah.length > 90) h * 0.085f else h * 0.11f
                wrapped(
                    ayah, thuluth(context), aSize, Color.WHITE,
                    RectF(pad, h * 0.50f, w - pad, h * 0.78f), 3,
                )
            }
            prayerRow(prefs, h - pad * 0.8f, dark = true)
            // تصميم جديد: هلال ونجوم وإطار ذهبي ومعينات.
            crescent(
                min(w, h) * 0.16f, min(w, h) * 0.16f,
                min(w, h) * 0.07f, gold, Color.rgb(0x06, 0x1E, 0x5E),
            )
            stars(Color.argb(160, 255, 255, 255))
            innerBorder(gold, 140)
            cornerDiamonds(gold)
        }
    }
}
