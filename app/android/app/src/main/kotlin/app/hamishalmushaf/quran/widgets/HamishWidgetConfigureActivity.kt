package app.hamishalmushaf.quran.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.animation.DecelerateInterpolator
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import app.hamishalmushaf.quran.R

/**
 * إعداد الودجت عند إضافته أو إعادة إعداده من الشاشة
 * الرئيسية: التصميم والوضعية ولون التمييز والخط وحجمه
 * لهذا الودجت وحده، بلا فتح واجهة التطبيق وبلا تثبيت
 * مقاس. المعاينة بطاقة الودجت نفسها بخلفيتها الأصلية
 * وشريط هامشها وميداليتها فوق خلفية هاتف، فما يراه
 * المستخدم هنا هو ما يصل شاشته، وكل اختيار مختار
 * ظاهر بحالته، ويحفظ عند الاعتماد فيرسم فوراً.
 * وزر استعمال اختيار التطبيق العام يمسح الخاص وحده،
 * فلا يبدو تغيير الإعدادات العامة معطّلاً على ودجت
 * له اختيار قديم.
 */
internal class HamishWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var style = "liquid"
    private var accent = "mosque"
    private var mode = "hamish"
    private var fontFamily = "plex"
    private var fontScale = 100

    /**
     * بطاقتا الصلاة القادمة بتصميم ثابت: شاشة
     * إعدادهما للخط وحجمه وحدهما، فلا تعرض
     * تصميماً ووضعية ولوناً لا يصلانها أصلاً.
     */
    private var dedicatedDesign = false

    private lateinit var card: LinearLayout
    private lateinit var ornament: LinearLayout
    private lateinit var ornamentDivider: View
    private lateinit var previewTitle: TextView
    private lateinit var previewAppName: TextView
    private lateinit var previewPrimary: TextView
    private lateinit var previewSecondary: TextView
    private lateinit var previewTertiary: TextView
    private lateinit var previewAction: TextView

    /** أزرار كل مجموعة اختيار بقيمتها، لحالة مختار ظاهرة. */
    private val choiceButtons =
        mutableMapOf<String, MutableMap<String, Button>>()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        val prefs = HamishWidgetData.prefs(this)
        HamishWidgetAppearance.migrateForcedFontPins(prefs)
        val providerClass = AppWidgetManager.getInstance(this)
            .getAppWidgetInfo(appWidgetId)?.provider?.className.orEmpty()
        dedicatedDesign =
            providerClass.endsWith("PrayerWidgetProvider") ||
                providerClass.endsWith("PrayerCardWidgetProvider") ||
                providerClass.endsWith("PrayerGlassWidgetProvider") ||
                providerClass.endsWith("DateWidgetProvider") ||
                providerClass.endsWith("DhikrWidgetProvider")
        val current = HamishWidgetAppearance.choice(prefs, appWidgetId)
        style = current.style
        accent = current.accent
        mode = current.mode
        val font = HamishWidgetAppearance.fontChoice(prefs, appWidgetId)
        fontFamily = font.family
        fontScale = font.scalePercent
        window.decorView.layoutDirection = View.LAYOUT_DIRECTION_RTL
        setContentView(buildContent())
        refreshPreview(animate = true)
    }

    private fun buildContent(): View {
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding(dp(22), dp(26), dp(22), dp(26))
            setBackgroundColor(Color.rgb(0xFF, 0xF8, 0xE6))
        }
        column.addView(text("مظهر الودجت", 28f, MOSQUE_DARK, bold = true))
        column.addView(
            text(
                if (dedicatedDesign) {
                    "تصميم هذا الودجت ثابت، وخطه وحجم خطه " +
                        "يختاران هنا له وحده أو يرثان اختيار " +
                        "التطبيق العام. يبقى قابلاً للتحجيم " +
                        "بكل المقاسات التي يسمح بها مشغّل هاتفك."
                } else {
                    "اختر التصميم والوضعية واللون والخط لهذا الودجت " +
                        "وحده. ما ساوى اختيار التطبيق العام يرثه " +
                        "دائماً، والمختلف وحده يثبت لهذا الودجت. " +
                        "يبقى قابلاً للتحجيم بكل المقاسات التي " +
                        "يسمح بها مشغّل هاتفك، والمعاينة كما سيظهر " +
                        "على شاشتك تماماً."
                },
                16f,
                INK,
            ),
        )
        column.addView(buildPreview())

        if (!dedicatedDesign) {
            column.addView(sectionTitle("التصميم"))
            addChoices(
                column, "style", HamishWidgetAppearance.STYLES,
            ) { selected ->
                style = selected
                refreshPreview(animate = true)
            }
            column.addView(sectionTitle("وضعية العرض"))
            addChoices(
                column, "mode", HamishWidgetAppearance.MODES,
            ) { selected ->
                mode = selected
                refreshPreview(animate = true)
            }
            column.addView(sectionTitle("لون التمييز"))
            addChoices(
                column, "accent", HamishWidgetAppearance.ACCENTS,
            ) { selected ->
                accent = selected
                refreshPreview(animate = true)
            }
        }
        column.addView(sectionTitle("خط الودجت"))
        addChoices(
            column, "font", HamishWidgetAppearance.FONT_FAMILIES,
        ) { selected ->
            fontFamily = selected
            refreshPreview(animate = true)
        }
        column.addView(sectionTitle("حجم الخط"))
        addChoices(
            column,
            "scale",
            HamishWidgetAppearance.FONT_SCALES.map {
                it.first.toString() to it.second
            },
        ) { selected ->
            fontScale = selected.toIntOrNull() ?: 100
            refreshPreview(animate = true)
        }

        column.addView(
            Button(this).apply {
                text = "اعتماد هذا المظهر"
                textSize = 18f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(Color.WHITE)
                minHeight = dp(60)
                background = rounded(MOSQUE, dp(18))
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dp(22) }
                setOnClickListener { saveAndFinish() }
            },
        )
        column.addView(
            Button(this).apply {
                text = "استعمال اختيار التطبيق العام"
                textSize = 16f
                typeface = Typeface.DEFAULT_BOLD
                setTextColor(MOSQUE_DARK)
                minHeight = dp(56)
                background = rounded(Color.WHITE, dp(18), GOLD)
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dp(10) }
                setOnClickListener { clearAndFinish() }
            },
        )
        return ScrollView(this).apply { addView(column) }
    }

    /**
     * معاينة واقعية: بطاقة الودجت بخلفيتها الأصلية
     * نفسها (backgroundFor) وشريط نجوم الهامش
     * وميدالية الأيقونة واسم التطبيق بالرقعة وحبة
     * الإجراء، فوق خلفية هاتف داكنة فيقرأ الزجاجي
     * والشفاف كما على شاشة رئيسية حقيقية.
     */
    private fun buildPreview(): View {
        val wallpaper = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding(dp(16), dp(16), dp(16), dp(16))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.rgb(0x0E, 0x3D, 0x28),
                    Color.rgb(0x7A, 0x5A, 0x1E),
                ),
            ).apply { cornerRadius = dp(28).toFloat() }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(18); bottomMargin = dp(6) }
        }
        card = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            setPadding(dp(6), dp(6), dp(6), dp(6))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(196),
            )
        }
        ornament = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(0, dp(12), 0, 0)
            layoutParams = LinearLayout.LayoutParams(
                dp(18),
                LinearLayout.LayoutParams.MATCH_PARENT,
            )
            repeat(3) {
                addView(
                    ImageView(this@HamishWidgetConfigureActivity).apply {
                        setImageResource(R.drawable.widget_ic_star_gold)
                        layoutParams = LinearLayout.LayoutParams(
                            dp(12), dp(12),
                        ).apply { bottomMargin = dp(8) }
                    },
                )
            }
        }
        ornamentDivider = View(this).apply {
            setBackgroundColor(Color.rgb(0xA1, 0x86, 0x50))
            layoutParams = LinearLayout.LayoutParams(
                dp(1),
                LinearLayout.LayoutParams.MATCH_PARENT,
            )
        }
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(14), dp(10), dp(14), dp(10))
            layoutParams = LinearLayout.LayoutParams(
                0,
                LinearLayout.LayoutParams.MATCH_PARENT,
                1f,
            )
        }
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER_VERTICAL
        }
        header.addView(
            ImageView(this).apply {
                setImageResource(R.drawable.widget_ic_minaret)
                contentDescription = "مواقيت الصلاة"
                layoutParams = LinearLayout.LayoutParams(dp(40), dp(40))
            },
        )
        previewTitle = text("مواقيت الصلاة", 16f, MOSQUE, bold = true)
            .apply {
                layoutParams = LinearLayout.LayoutParams(
                    0,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    1f,
                ).apply { marginStart = dp(8) }
            }
        header.addView(previewTitle)
        previewAppName = text("هامش المصحف", 17f, GOLD_DARK, bold = true)
            .apply {
                typeface = fontOf(R.font.aref_ruqaa)
                gravity = Gravity.END
            }
        header.addView(previewAppName)
        content.addView(header)
        previewPrimary = text("المغرب · ٦:١٢", 21f, MOSQUE_DARK, bold = true)
        content.addView(previewPrimary)
        previewSecondary = text("متبقٍّ ٤٧ دقيقة · أم درمان", 15f, INK)
        content.addView(previewSecondary)
        previewTertiary = text("بعدها العشاء · ٧:٣٠", 14f, INK)
        content.addView(previewTertiary)
        previewAction = text("افتح المواقيت", 14f, Color.WHITE, bold = true)
            .apply {
                gravity = Gravity.CENTER
                minHeight = dp(44)
                setPadding(dp(18), dp(9), dp(18), dp(9))
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dp(8) }
            }
        content.addView(previewAction)
        card.addView(ornament)
        card.addView(ornamentDivider)
        card.addView(content)
        wallpaper.addView(card)
        return wallpaper
    }

    private fun addChoices(
        column: LinearLayout,
        group: String,
        choices: List<Pair<String, String>>,
        onSelected: (String) -> Unit,
    ) {
        val buttons = mutableMapOf<String, Button>()
        choiceButtons[group] = buttons
        choices.chunked(2).forEach { row ->
            val rowLayout = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                layoutDirection = View.LAYOUT_DIRECTION_RTL
            }
            row.forEach { (value, label) ->
                val button = Button(this).apply {
                    text = label
                    textSize = 16f
                    minHeight = dp(56)
                    layoutParams = LinearLayout.LayoutParams(
                        0,
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        1f,
                    ).apply {
                        marginStart = dp(5)
                        marginEnd = dp(5)
                        topMargin = dp(8)
                    }
                    setOnClickListener { onSelected(value) }
                }
                buttons[value] = button
                rowLayout.addView(button)
            }
            // صف أخير مفرد يأخذ نصف العرض كإخوته.
            if (row.size == 1) {
                rowLayout.addView(
                    View(this).apply {
                        layoutParams = LinearLayout.LayoutParams(
                            0,
                            LinearLayout.LayoutParams.WRAP_CONTENT,
                            1f,
                        )
                    },
                )
            }
            column.addView(rowLayout)
        }
    }

    /** حالة المختار ظاهرة في كل مجموعة: مسجدي وعاجي وعلامة. */
    private fun refreshChoiceStates() {
        val selected = mapOf(
            "style" to style,
            "mode" to mode,
            "accent" to accent,
            "font" to fontFamily,
            "scale" to fontScale.toString(),
        )
        for ((group, buttons) in choiceButtons) {
            for ((value, button) in buttons) {
                val isSelected = selected[group] == value
                val label = button.text.toString().removePrefix("✓ ")
                button.text = if (isSelected) "✓ $label" else label
                button.setTextColor(
                    if (isSelected) Color.WHITE else MOSQUE_DARK,
                )
                button.typeface = if (isSelected) {
                    Typeface.DEFAULT_BOLD
                } else {
                    Typeface.DEFAULT
                }
                button.background = rounded(
                    if (isSelected) MOSQUE else Color.WHITE,
                    dp(16),
                    if (isSelected) MOSQUE_DARK else GOLD,
                    strokeWidth = if (isSelected) dp(2) else dp(1),
                )
                button.contentDescription =
                    if (isSelected) "$label، مختار" else label
            }
        }
    }

    private fun refreshPreview(animate: Boolean) {
        val dark = HamishWidgetAppearance.isDark(style)
        card.setBackgroundResource(
            HamishWidgetAppearance.backgroundFor(style, mode),
        )
        val ornamentVisible = mode == "hamish"
        ornament.visibility = if (ornamentVisible) View.VISIBLE else View.GONE
        ornamentDivider.visibility =
            if (ornamentVisible) View.VISIBLE else View.GONE
        previewTitle.visibility =
            if (mode == "hero") View.GONE else View.VISIBLE
        previewTertiary.visibility =
            if (mode == "hero") View.GONE else View.VISIBLE
        previewAppName.visibility =
            if (mode == "compact") View.GONE else View.VISIBLE

        val accentColor = HamishWidgetAppearance.accentColor(accent, dark)
        val primaryColor =
            if (dark) Color.rgb(0xFF, 0xFD, 0xF4) else MOSQUE_DARK
        val secondaryColor =
            if (dark) Color.rgb(0xF5, 0xEC, 0xD7) else INK
        val typeface = fontOf(
            when (fontFamily) {
                "cairo" -> R.font.cairo_extrabold
                "tajawal" -> R.font.tajawal_bold
                "amiri" -> R.font.amiri_bold
                "ruqaa" -> R.font.aref_ruqaa
                else -> R.font.ibm_plex_sans_arabic_bold
            },
        )
        val scale = fontScale / 100f
        val heroScale = if (mode == "hero") 1.24f else 1f
        previewTitle.apply {
            setTextColor(accentColor)
            this.typeface = typeface
            textSize = 16f * scale
        }
        previewAppName.setTextColor(accentColor)
        previewPrimary.apply {
            setTextColor(primaryColor)
            this.typeface = typeface
            textSize = 21f * scale * heroScale
        }
        previewSecondary.apply {
            setTextColor(secondaryColor)
            this.typeface = typeface
            textSize = 15f * scale
        }
        previewTertiary.apply {
            setTextColor(secondaryColor)
            this.typeface = typeface
            textSize = 14f * scale
        }
        previewAction.apply {
            this.typeface = typeface
            textSize = 14f * scale
            background = rounded(
                HamishWidgetAppearance.accentColor(accent),
                dp(999),
            )
        }
        refreshChoiceStates()
        if (animate) {
            card.animate().cancel()
            card.alpha = 0.78f
            card.scaleX = 0.99f
            card.scaleY = 0.99f
            card.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(240L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        }
    }

    private fun saveAndFinish() {
        if (!dedicatedDesign) {
            HamishWidgetAppearance.save(
                this,
                appWidgetId,
                HamishWidgetAppearance.Choice(style, accent, mode),
            )
        }
        HamishWidgetAppearance.saveFont(
            this,
            appWidgetId,
            HamishWidgetAppearance.FontChoice(fontFamily, fontScale),
        )
        refreshAndFinish()
    }

    private fun clearAndFinish() {
        HamishWidgetAppearance.clearChoice(this, appWidgetId)
        refreshAndFinish()
    }

    private fun refreshAndFinish() {
        // رسم فوري، ثم رسم مؤجل بعد اكتمال ربط الودجت
        // بالمشغّل: بث يصل قبل الربط قد يسقط فيبقى
        // الودجت على تخطيطه الأولي الساكن حتى التحديث
        // الدوري، وهو ما يبدو للمستخدم «لا يعمل».
        val appContext = applicationContext
        try {
            WidgetUpdateScheduler.refreshAll(appContext)
        } catch (_: Throwable) {
            // المؤجل تحت يعيد المحاولة.
        }
        Handler(Looper.getMainLooper()).postDelayed(
            {
                try {
                    WidgetUpdateScheduler.refreshAll(appContext)
                } catch (_: Throwable) {
                    // تحديث النظام الدوري شبكة أمان أخيرة.
                }
            },
            1_500L,
        )
        setResult(
            RESULT_OK,
            Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId),
        )
        finish()
    }

    private fun fontOf(resource: Int): Typeface = try {
        resources.getFont(resource)
    } catch (_: Throwable) {
        Typeface.DEFAULT_BOLD
    }

    private fun sectionTitle(value: String): TextView =
        text(value, 19f, MOSQUE_DARK, bold = true).apply {
            setPadding(0, dp(16), 0, dp(2))
        }

    private fun text(
        value: String,
        size: Float,
        color: Int,
        bold: Boolean = false,
    ): TextView = TextView(this).apply {
        text = value
        textSize = size
        setTextColor(color)
        typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        setPadding(0, dp(5), 0, dp(5))
        layoutParams = LinearLayout.LayoutParams(
            LinearLayout.LayoutParams.MATCH_PARENT,
            LinearLayout.LayoutParams.WRAP_CONTENT,
        )
    }

    private fun rounded(
        color: Int,
        radius: Int,
        stroke: Int? = null,
        strokeWidth: Int = dp(1),
    ): GradientDrawable = GradientDrawable().apply {
        shape = GradientDrawable.RECTANGLE
        setColor(color)
        cornerRadius = radius.toFloat()
        if (stroke != null) setStroke(strokeWidth, stroke)
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    private companion object {
        val MOSQUE = Color.rgb(0x17, 0x57, 0x3A)
        val MOSQUE_DARK = Color.rgb(0x0E, 0x3D, 0x28)
        val GOLD = Color.rgb(0xB0, 0x8A, 0x3C)
        val GOLD_DARK = Color.rgb(0x7A, 0x5A, 0x1E)
        val INK = Color.rgb(0x2B, 0x21, 0x18)
    }
}
