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
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * إعداد الودجت عند إضافته أو إعادة إعداده من الشاشة الرئيسية:
 * الأسلوب واللون لكل ودجت وحده، بلا فتح واجهة التطبيق وبلا
 * تثبيت مقاس. المعاينة تتحرك بهدوء عند تبديل الاختيار.
 */
internal class HamishWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var style = "liquid"
    private var accent = "mosque"
    private lateinit var preview: LinearLayout
    private lateinit var previewTitle: TextView
    private lateinit var previewBody: TextView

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
        val current = HamishWidgetAppearance.choice(
            HamishWidgetData.prefs(this),
            appWidgetId,
        )
        style = current.style
        accent = current.accent
        window.decorView.layoutDirection = View.LAYOUT_DIRECTION_RTL
        setContentView(buildContent())
        refreshPreview(animate = true)
    }

    private fun buildContent(): View {
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(22), dp(26), dp(22), dp(26))
            setBackgroundColor(Color.rgb(0xFF, 0xF8, 0xE6))
        }
        column.addView(text("مظهر الودجت", 28f, MOSQUE_DARK, bold = true))
        column.addView(
            text(
                "اختر الأسلوب واللون لهذا الودجت وحده. يبقى قابلاً " +
                    "للتحجيم بكل المقاسات التي يسمح بها مشغّل هاتفك.",
                16f,
                INK,
            ),
        )
        preview = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(22), dp(24), dp(22), dp(24))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(190),
            ).apply { topMargin = dp(18); bottomMargin = dp(18) }
        }
        previewTitle = text("هامش المصحف", 24f, MOSQUE, bold = true).apply {
            gravity = Gravity.CENTER
        }
        previewBody = text(
            "سورة الكهف · الآية ١٠\nالشيخ والتقدم والتحكم هنا",
            17f,
            INK,
        ).apply { gravity = Gravity.CENTER }
        preview.addView(previewTitle)
        preview.addView(previewBody)
        column.addView(preview)

        column.addView(text("الأسلوب", 19f, MOSQUE_DARK, bold = true))
        HamishWidgetAppearance.STYLES.chunked(2).forEach { row ->
            column.addView(choiceRow(row) { selected ->
                style = selected
                refreshPreview(animate = true)
            })
        }
        column.addView(text("لون التمييز", 19f, MOSQUE_DARK, bold = true))
        HamishWidgetAppearance.ACCENTS.chunked(2).forEach { row ->
            column.addView(choiceRow(row) { selected ->
                accent = selected
                refreshPreview(animate = true)
            })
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
        return ScrollView(this).apply { addView(column) }
    }

    private fun choiceRow(
        choices: List<Pair<String, String>>,
        onSelected: (String) -> Unit,
    ): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.HORIZONTAL
        layoutDirection = View.LAYOUT_DIRECTION_RTL
        choices.forEach { (value, label) ->
            addView(
                Button(this@HamishWidgetConfigureActivity).apply {
                    text = label
                    textSize = 16f
                    minHeight = dp(56)
                    setTextColor(MOSQUE_DARK)
                    background = rounded(Color.WHITE, dp(16), GOLD)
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
                },
            )
        }
    }

    private fun refreshPreview(animate: Boolean) {
        val dark = style == "night" || style == "mosque"
        val background = when (style) {
            "liquid" -> Color.argb(92, 255, 255, 255)
            "night" -> Color.rgb(0x0B, 0x1F, 0x2A)
            "mosque" -> MOSQUE
            "sand" -> Color.rgb(0xFF, 0xF3, 0xD6)
            "transparent" -> Color.argb(28, 255, 255, 255)
            else -> Color.rgb(0xFF, 0xFD, 0xF4)
        }
        preview.background = rounded(background, dp(26), GOLD, strokeWidth = dp(2))
        previewTitle.setTextColor(
            HamishWidgetAppearance.accentColor(accent, dark),
        )
        previewBody.setTextColor(if (dark) Color.WHITE else INK)
        if (animate) {
            preview.animate().cancel()
            preview.alpha = 0.72f
            preview.scaleX = 0.985f
            preview.scaleY = 0.985f
            preview.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(260L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        }
    }

    private fun saveAndFinish() {
        HamishWidgetAppearance.save(
            this,
            appWidgetId,
            HamishWidgetAppearance.Choice(style, accent),
        )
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
