package app.hamishalmushaf.quran.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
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
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text

/**
 * إعداد الودجت عند إضافته أو إعادة إعداده من الشاشة
 * الرئيسية: متغير التصميم (زجاجي داكن، أبيض مشرق
 * بصورة، ثلث ذهبي، المسجد النبوي، الكعبة كاملة)
 * والخط وحجمه لهذا الودجت وحده، بلا فتح واجهة
 * التطبيق. المعاينة رسم الودجت الحقيقي نفسه من
 * WidgetGlassRenderer باختيارات لم تحفظ بعد وببيانات
 * الودجت الحالية، فما يراه المستخدم هنا هو ما يصل
 * شاشته تماماً. ما ساوى الموروث (عام التطبيق أو
 * افتراضي نوع الودجت) يرثه دائماً، والمختلف وحده
 * يثبّت خاصاً، وزر استعمال اختيار التطبيق العام
 * يمسح الخاص وحده.
 */
internal class HamishWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var kind = "prayer_card"
    private var variant = "bright_photo"
    private var fontFamily = "plex"
    private var fontScale = 100

    /** مقاس المعاينة: صغير ومتوسط وكبير، فالحجم المرن يرى قبل الاعتماد. */
    private var previewSize = "medium"

    /**
     * ودجتات بتصميم افتراضي من صور حازم: شاشة إعدادها
     * تعرض متغيرات التصميم والخط وحجمه، فلا تعرض
     * أسلوباً ووضعية ولوناً لا يصلان العارض أصلاً.
     */
    private var dedicatedDesign = false

    private lateinit var previewImage: ImageView
    private var previewBitmap: Bitmap? = null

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
        // الودجتات الأحد عشر كلها بتصميم نهائي واحد
        // وخمسة تصاميم لكل واحد: شاشة الإعداد تعرض
        // التصميم والخط وحجمه ومقاس المعاينة فقط.
        dedicatedDesign = true
        kind = when {
            // النبوي قبل بطاقة القادمة: اسمه ينتهي بها
            // تقريباً وكان يسقط لمعاينة المواقيت خطأً.
            providerClass.endsWith("NabawiWidgetProvider") -> "nabawi"
            providerClass.endsWith("PrayerCardWidgetProvider") -> "prayer_card"
            providerClass.endsWith("PrayerGlassWidgetProvider") -> "prayer_glass"
            providerClass.endsWith("DateWidgetProvider") -> "date"
            providerClass.endsWith("WirdWidgetProvider") -> "mushaf"
            providerClass.endsWith("DhikrWidgetProvider") -> "adhkar"
            providerClass.endsWith("RecitationWidgetProvider") -> "reciters"
            providerClass.endsWith("AyahWidgetProvider") -> "ayah"
            providerClass.endsWith("QiblaWidgetProvider") -> "qibla"
            providerClass.endsWith("RamadanWidgetProvider") -> "ramadan"
            else -> "prayer"
        }
        variant = HamishWidgetAppearance.designVariant(prefs, appWidgetId, kind)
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
                if (!dedicatedDesign) {
                    "اختر تصميم هذا الودجت وخطه وحجم خطه له " +
                        "وحده. ما ساوى اختيار التطبيق العام " +
                        "يرثه دائماً، والمختلف وحده يثبت لهذا " +
                        "الودجت. المعاينة هي رسمه الحقيقي كما " +
                        "سيظهر على شاشتك تماماً."
                } else {
                    "اختر تصميم هذا الودجت وخطه وحجم خطه له " +
                        "وحده، أو اتركه يرث اختيار التطبيق " +
                        "العام. المعاينة هي رسمه الحقيقي كما " +
                        "سيظهر على شاشتك، ويبقى قابلاً للتحجيم " +
                        "بكل المقاسات التي يسمح بها مشغّل هاتفك."
                },
                16f,
                INK,
            ),
        )
        column.addView(buildPreview())
        column.addView(sectionTitle("مقاس المعاينة"))
        addChoices(
            column,
            "previewSize",
            listOf(
                "small" to "صغير",
                "medium" to "متوسط",
                "large" to "كبير",
            ),
        ) { selected ->
            previewSize = selected
            refreshPreview(animate = true)
        }

        column.addView(sectionTitle("تصميم الودجت"))
        addChoices(
            column, "variant", HamishWidgetAppearance.DESIGN_VARIANTS,
        ) { selected ->
            variant = selected
            refreshPreview(animate = true)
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
     * معاينة حقيقية: رسم العارض نفسه فوق خلفية هاتف
     * داكنة، فيقرأ الزجاجي والمشرق كما على شاشة
     * رئيسية حقيقية.
     */
    private fun buildPreview(): View {
        val wallpaper = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutDirection = View.LAYOUT_DIRECTION_RTL
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(14), dp(14), dp(14))
            background = GradientDrawable(
                GradientDrawable.Orientation.TL_BR,
                intArrayOf(
                    Color.rgb(0x0E, 0x2A, 0x3A),
                    Color.rgb(0x3A, 0x2E, 0x14),
                ),
            ).apply { cornerRadius = dp(28).toFloat() }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dp(18); bottomMargin = dp(6) }
        }
        previewImage = ImageView(this).apply {
            contentDescription = "معاينة الودجت بالتصميم المختار"
            scaleType = ImageView.ScaleType.FIT_XY
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(215),
            )
        }
        wallpaper.addView(previewImage)
        return wallpaper
    }

    /**
     * أسطر المعاينة من بيانات الودجت الحالية نفسها،
     * ونموذج واضح عند غيابها حتى يرى المستخدم التصميم
     * كاملاً قبل أول حساب.
     */
    private fun previewLines(prefs: SharedPreferences): HamishWidgetLines {
        fun value(key: String, sample: String): String =
            text(prefs, key).ifBlank { sample }
        return when (kind) {
            "nabawi" -> HamishWidgetLines(
                primary = value("prayer_next_time", "٥:٤٨"),
                secondary = "المغرب بعد ٤٧ دقيقة",
                tertiary = value("prayer_date_label", "الجمعة ١ يناير ٢٠٢٧"),
                footer = "بعدها العشاء ٧:٠٩",
            )
            "prayer_card" -> HamishWidgetLines(
                primary = value("prayer_next_time", "٥:٤٨"),
                secondary = "المغرب بعد ٤٧ دقيقة",
                tertiary = value("prayer_date_label", "الجمعة ١ يناير ٢٠٢٧"),
                footer = "بعدها العشاء ٧:٠٩",
            )
            "prayer_glass" -> HamishWidgetLines(
                primary = nowLabel(),
                secondary = "المغرب ٥:٤٨",
                dense1 = "بعد ٤٧ دقيقة",
            )
            "date" -> HamishWidgetLines(
                primary = "١",
                title = value("prayer_date_label", "الجمعة")
                    .substringBefore(' '),
            )
            "mushaf" -> HamishWidgetLines(
                primary = value("wird_presence_label", "حضرت ٥ من ٧ أيام"),
                secondary = value("wird_done_label", "أتممت ورد اليوم؟"),
                tertiary = value("wird_streak_label", "داوم: ٥ أيام على التوالي"),
            )
            "adhkar" -> HamishWidgetLines(
                primary = value("dhikr_count_label", "٣٣"),
                title = value("dhikr_text", "سبحان الله"),
                secondary = value("dhikr_goal_label", "من ١٠٠"),
            )
            "reciters" -> HamishWidgetLines(
                primary = "مشاري راشد العفاسي · طه · الآية ١١٤",
                secondary = "افتح القراء",
            )
            "ayah" -> HamishWidgetLines(
                primary = value("ayah_text", "إِنَّ مَعَ الْعُسْرِ يُسْرًا"),
                secondary = value("ayah_ref_label", "الشرح · ٦"),
            )
            "qibla" -> HamishWidgetLines(
                primary = value("qibla_degrees_label", "٤٥°"),
                secondary = value("qibla_city", "أم درمان"),
                tertiary = value("qibla_distance_label", "إلى الكعبة ١٢٣٤ كم"),
            )
            "ramadan" -> HamishWidgetLines(
                primary = "اليوم ١٢ من رمضان",
                secondary = "الإفطار ٥:٤٨ · بعد ٤٧ دقيقة",
                tertiary = "الإفطار ٥:٤٨ · الإمساك ٤:٥٢",
                footer = value("qibla_hijri_label", "١٢ رمضان ١٤٤٨هـ"),
            )
            else -> HamishWidgetLines(
                primary = value("prayer_next_time", "٥:٤٨")
                    .substringBefore(' '),
                title = "الصلاة القادمة · " +
                    value("prayer_next_name", "المغرب"),
                secondary = "بعد ٤٧ دقيقة",
            )
        }
    }

    /** الوقت الآن ١٢ ساعة بأرقام عربية لمعاينة الساعة. */
    private fun nowLabel(): String {
        val calendar = java.util.Calendar.getInstance()
        val hour12 = ((calendar.get(java.util.Calendar.HOUR_OF_DAY) + 11) % 12) + 1
        val minute = calendar.get(java.util.Calendar.MINUTE)
        fun digits(value: Int): String = value.toString().map { ch ->
            if (ch in '0'..'9') '٠' + (ch - '0') else ch
        }.joinToString("")
        val minuteLabel = if (minute < 10) "٠${digits(minute)}" else digits(minute)
        return "${digits(hour12)}:$minuteLabel"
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
            "variant" to variant,
            "font" to fontFamily,
            "scale" to fontScale.toString(),
            "previewSize" to previewSize,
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
        val prefs = HamishWidgetData.prefs(this)
        val bitmap = try {
            WidgetGlassRenderer.renderPreview(
                this, prefs, kind, previewLines(prefs),
                widthDp = when (previewSize) {
                    "small" -> 170
                    "large" -> 360
                    else -> 340
                },
                heightDp = when (previewSize) {
                    "small" -> 110
                    "large" -> 300
                    else -> 215
                },
                variant = variant,
                familyName = fontFamily,
                scalePercent = fontScale,
            )
        } catch (_: Throwable) {
            null
        }
        if (bitmap != null) {
            val previous = previewBitmap
            previewBitmap = bitmap
            previewImage.setImageBitmap(bitmap)
            previous?.recycle()
        }
        refreshChoiceStates()
        if (animate) {
            previewImage.animate().cancel()
            previewImage.alpha = 0.78f
            previewImage.scaleX = 0.99f
            previewImage.scaleY = 0.99f
            previewImage.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(240L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        }
    }

    private fun saveAndFinish() {
        HamishWidgetAppearance.saveDesignVariant(
            this, appWidgetId, variant, kind,
        )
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
        val INK = Color.rgb(0x2B, 0x21, 0x18)
    }
}
