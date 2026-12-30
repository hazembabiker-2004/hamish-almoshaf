package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.util.TypedValue
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R

/**
 * مظهر كل ودجت على حدة، ويختار عند إضافته أو إعادة إعداده من
 * الشاشة الرئيسية بلا فتح التطبيق: Liquid زجاجي، ورقي، ليلي،
 * مسجدي، رملي، شفاف، مع لون تمييز قابل للتبديل. غياب اختيار
 * خاص يرجع لاختيار عام كتبه التطبيق، ثم للورقي المعتمد.
 */
internal object HamishWidgetAppearance {
    data class Choice(val style: String, val accent: String)

    val STYLES = listOf(
        "liquid" to "Liquid زجاجي",
        "paper" to "ورقي دافئ",
        "night" to "ليلي",
        "mosque" to "مسجدي",
        "sand" to "رملي",
        "transparent" to "شفاف",
    )

    val ACCENTS = listOf(
        "mosque" to "أخضر المسجد",
        "gold" to "ذهبي",
        "clay" to "طيني",
        "night" to "كحلي",
        "rose" to "وردي هادئ",
        "teal" to "فيروزي",
    )

    fun choice(prefs: SharedPreferences, appWidgetId: Int): Choice {
        val style = HamishWidgetData.text(prefs, "widget_style_$appWidgetId")
            .ifBlank { HamishWidgetData.text(prefs, "widget_style") }
            .ifBlank { "paper" }
        val accent = HamishWidgetData.text(prefs, "widget_accent_$appWidgetId")
            .ifBlank { HamishWidgetData.text(prefs, "widget_accent") }
            .ifBlank { "mosque" }
        return Choice(
            style = style.takeIf { candidate -> STYLES.any { it.first == candidate } }
                ?: "paper",
            accent = accent.takeIf { candidate -> ACCENTS.any { it.first == candidate } }
                ?: "mosque",
        )
    }

    fun save(context: Context, appWidgetId: Int, choice: Choice) {
        HamishWidgetData.prefs(context).edit()
            .putString("widget_style_$appWidgetId", choice.style)
            .putString("widget_accent_$appWidgetId", choice.accent)
            .apply()
    }

    fun clear(context: Context, appWidgetIds: IntArray) {
        val editor = HamishWidgetData.prefs(context).edit()
        appWidgetIds.forEach { id ->
            editor.remove("widget_style_$id")
                .remove("widget_accent_$id")
                .remove("widget_font_family_$id")
                .remove("widget_font_scale_percent_$id")
        }
        editor.apply()
    }

    /** اختيار خط ودجت: عائلة ومقياس مئوي مقصوص ٨٥..١٣٠. */
    data class FontChoice(val family: String, val scalePercent: Int)

    /**
     * عقد خط الودجت من الإعدادات: خاص بالودجت
     * (`widget_font_family_<id>` و
     * `widget_font_scale_percent_<id>`) ثم العام ثم
     * الافتراضي. عائلة غريبة أو غائبة تعني plex، ومقياس
     * غائب ١٠٠ ويقص خارج ٨٥..١٣٠ لأقرب حد.
     */
    fun fontChoice(prefs: SharedPreferences, appWidgetId: Int): FontChoice {
        val family = HamishWidgetData.text(
            prefs, "widget_font_family_$appWidgetId",
        ).ifBlank { HamishWidgetData.text(prefs, "widget_font_family") }
        val scale = numberPref(prefs, "widget_font_scale_percent_$appWidgetId")
            ?: numberPref(prefs, "widget_font_scale_percent")
            ?: 100
        return FontChoice(
            family = family.takeIf { it == "amiri" || it == "ruqaa" }
                ?: "plex",
            scalePercent = scale.coerceIn(85, 130),
        )
    }

    private fun numberPref(prefs: SharedPreferences, key: String): Int? =
        (prefs.all[key] as? Number)?.toInt()

    /**
     * تطبيق العائلة والمقياس على نصوص الودجت: العنوان
     * والأساسي والثانوي والثالثي والتذييل وزر الإجراء،
     * واسم التطبيق بالرقعة دائماً (يقاس حجمه وحده).
     * العائلة بأساليب widget_font_styles عبر
     * setTextAppearance انعكاساً، وهو ما يدعمه
     * RemoteViews؛ تعذرها على مشغّل قديم يبقي خط
     * التخطيط/النظام بهدوء بلا كسر القصاصة. الأحجام
     * الأساسية قيم التخطيطات نفسها مضروبة في المقياس،
     * وكل نص مقصوص بسطره وellipsize في التخطيط فلا
     * فيض عند ١٣٠٪. نص الآية الجارية في ودجت التلاوة
     * خارج العقد: أميري دائماً وخطه محسوب ليعرض كاملاً.
     */
    fun applyFont(
        views: RemoteViews,
        prefs: SharedPreferences,
        appWidgetId: Int,
        size: HamishWidgetSize,
        section: String,
    ) {
        val choice = fontChoice(prefs, appWidgetId)
        val style = when (choice.family) {
            "amiri" -> R.style.WidgetFontAmiri
            "ruqaa" -> R.style.WidgetFontRuqaa
            else -> R.style.WidgetFontPlex
        }
        val scale = choice.scalePercent / 100f
        val recitation = section == "reciters"
        // لا فعل RemoteViews على معرّف غائب من التخطيط
        // الحالي أبداً: بعض المشغّلات يفشل القصاصة كلها
        // («Can't load widget») بدل تجاهل الفعل. الحضور
        // بحسب المقاس والودجت: التلاوة بلا عنوان/ثالثي/
        // تذييل/زر إجراء، والصغير بلا ثالثي/تذييل،
        // والمتوسط بلا تذييل.
        val present = presentIds(size, section)
        val bases = listOf(
            R.id.widget_title to 16f,
            R.id.widget_primary to when {
                recitation && size == HamishWidgetSize.SMALL -> 13f
                recitation && size == HamishWidgetSize.MEDIUM -> 14f
                recitation -> 15f
                size == HamishWidgetSize.SMALL -> 20f
                size == HamishWidgetSize.MEDIUM -> 19f
                else -> 21f
            },
            R.id.widget_secondary to when {
                recitation && size == HamishWidgetSize.SMALL -> 13f
                recitation && size == HamishWidgetSize.MEDIUM -> 14f
                recitation -> 15f
                size == HamishWidgetSize.SMALL -> 14f
                size == HamishWidgetSize.MEDIUM -> 15f
                else -> 16f
            },
            R.id.widget_tertiary to
                if (size == HamishWidgetSize.LARGE) 15f else 14f,
            R.id.widget_footer to 14f,
            R.id.widget_action to if (section == "adhkar") 15f else 14f,
        ).filter { (viewId, _) -> viewId in present }
        for ((viewId, baseSp) in bases) {
            views.setInt(viewId, "setTextAppearance", style)
            views.setTextViewTextSize(
                viewId,
                TypedValue.COMPLEX_UNIT_SP,
                baseSp * scale,
            )
        }
        // اسم التطبيق رقعة دائماً، يقاس حجمه بالمقياس وحده.
        views.setInt(
            R.id.widget_app_name,
            "setTextAppearance",
            R.style.WidgetFontRuqaa,
        )
        views.setTextViewTextSize(
            R.id.widget_app_name,
            TypedValue.COMPLEX_UNIT_SP,
            15f * scale,
        )
    }

    /** معرّفات النصوص الحاضرة فعلاً في تخطيط هذا المقاس. */
    fun presentIds(size: HamishWidgetSize, section: String): Set<Int> {
        val ids = mutableSetOf(
            R.id.widget_root,
            R.id.widget_app_name,
            R.id.widget_primary,
            R.id.widget_secondary,
        )
        if (section != "reciters") {
            ids += R.id.widget_title
            ids += R.id.widget_action
            if (size != HamishWidgetSize.SMALL) ids += R.id.widget_tertiary
            if (size == HamishWidgetSize.LARGE) ids += R.id.widget_footer
        }
        return ids
    }

    fun apply(
        views: RemoteViews,
        choice: Choice,
        size: HamishWidgetSize,
        section: String,
    ) {
        val present = presentIds(size, section)
        views.setInt(
            R.id.widget_root,
            "setBackgroundResource",
            backgroundFor(choice.style),
        )
        val dark = choice.style == "night" || choice.style == "mosque"
        val primary = if (dark) Color.rgb(0xFF, 0xFD, 0xF4) else Color.rgb(0x0E, 0x3D, 0x28)
        // قيم HamishPalette نفسها: حبر عاجي ليلي / حبر الورق.
        val secondary = if (dark) Color.rgb(0xF5, 0xEC, 0xD7) else Color.rgb(0x2B, 0x21, 0x18)
        val accent = accentColor(choice.accent, dark)
        if (R.id.widget_title in present) {
            views.setTextColor(R.id.widget_title, accent)
        }
        views.setTextColor(R.id.widget_app_name, accent)
        views.setTextColor(R.id.widget_primary, primary)
        views.setTextColor(R.id.widget_secondary, secondary)
        // لا فعل على معرّف غائب: انظر presentIds.
        if (R.id.widget_tertiary in present) {
            views.setTextColor(R.id.widget_tertiary, secondary)
        }
        if (R.id.widget_footer in present) {
            views.setTextColor(R.id.widget_footer, accent)
        }
        if (R.id.widget_action in present) {
            views.setInt(
                R.id.widget_action,
                "setBackgroundResource",
                buttonFor(choice.accent),
            )
            views.setTextColor(R.id.widget_action, Color.WHITE)
        }
    }

    fun accentColor(accent: String, darkBackground: Boolean = false): Int =
        when (accent) {
            "gold" -> if (darkBackground) Color.rgb(0xE3, 0xC5, 0x78) else Color.rgb(0x7A, 0x5A, 0x1E)
            "clay" -> if (darkBackground) Color.rgb(0xF0, 0xB4, 0x8E) else Color.rgb(0xA3, 0x4A, 0x2A)
            "night" -> if (darkBackground) Color.rgb(0xA9, 0xC6, 0xE8) else Color.rgb(0x1D, 0x3A, 0x5F)
            "rose" -> if (darkBackground) Color.rgb(0xF2, 0xC4, 0xCE) else Color.rgb(0x8E, 0x3B, 0x52)
            "teal" -> if (darkBackground) Color.rgb(0x9F, 0xDD, 0xD8) else Color.rgb(0x0F, 0x5E, 0x63)
            else -> if (darkBackground) Color.rgb(0xA8, 0xD8, 0xBC) else Color.rgb(0x17, 0x57, 0x3A)
        }

    private fun backgroundFor(style: String): Int = when (style) {
        "liquid" -> R.drawable.widget_background_liquid
        "night" -> R.drawable.widget_background_night
        "mosque" -> R.drawable.widget_background_mosque
        "sand" -> R.drawable.widget_background_sand
        "transparent" -> R.drawable.widget_background_transparent
        else -> R.drawable.widget_background
    }

    private fun buttonFor(accent: String): Int = when (accent) {
        "gold" -> R.drawable.widget_button_gold
        "clay" -> R.drawable.widget_button_clay
        "night" -> R.drawable.widget_button_night
        "rose" -> R.drawable.widget_button_rose
        "teal" -> R.drawable.widget_button_teal
        else -> R.drawable.widget_button
    }
}
