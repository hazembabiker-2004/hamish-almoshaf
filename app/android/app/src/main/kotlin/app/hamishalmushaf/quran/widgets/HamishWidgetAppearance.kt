package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R

/**
 * مظهر كل ودجت على حدة، ويختار عند إضافته أو إعادة إعداده من
 * الشاشة الرئيسية بلا فتح التطبيق أو من إعدادات التطبيق
 * اختياراً عاماً: تسعة تصاميم (Liquid زجاجي، ورقي، ليلي،
 * مسجدي، محراب، زليج، فجر، رملي، شفاف)، وأربع وضعيات عرض
 * (هامش مؤطر بشريط نجومه، زجاجي بسيط بلا إطار ولا شريط،
 * بطل كبير يخفي الثانوي ويكبر الأساسي، مدمج يخفي اسم
 * التطبيق والشريط ويصغر قليلاً)، ولون تمييز، وخط وحجمه.
 * غياب اختيار خاص يرجع لاختيار عام كتبه التطبيق، ثم
 * للافتراضي: Liquid زجاجي بوضعية هامش، كما في إعدادات
 * التطبيق تماماً فلا يختلف أول ودجت عن معاينته.
 *
 * التصميم أصلي بهوية هامش المصحف، مستلهم أنماطاً عامة من
 * ودجتات الشاشة الرئيسية الواقعية (بطاقة تملأ خليتها بزاوية
 * كبيرة نحو ٢٤dp، حشوة مريحة، بطل واحد يقرأ بلمحة، سطح
 * مادي بلمعة علوية، أيقونة ميدالية مقوسة ترى على الفاتح
 * والداكن) ومن واجهات إسلامية معاصرة (قوس محراب، ذهب على
 * أخضر عميق، زخرفة هندسية عند الحافة لا رسوم كرتونية)،
 * بلا نسخ أي تصميم أو أصل بصري.
 */
internal object HamishWidgetAppearance {
    data class Choice(
        val style: String,
        val accent: String,
        val mode: String = "hamish",
    )

    val STYLES = listOf(
        "liquid" to "زجاجي سائل",
        "paper" to "ورقي دافئ",
        "night" to "ليلي",
        "mosque" to "مسجدي",
        "mihrab" to "محراب",
        "zellij" to "زليج",
        "dawn" to "فجر",
        "sand" to "رملي",
        "transparent" to "شفاف",
    )

    /**
     * متغيرات تصميم العارض الأصلي بنظام واحد لكل
     * الودجتات الأحد عشر، يختار لكل ودجت من شاشة إعداده
     * بمعاينة حقيقية، أو عاماً من التطبيق بمفتاح
     * `widget_design_variant`. كل متغير يبدل السطح
     * والصورة والتمييز ويبقي معلومة بطل الودجت وهدفه:
     * زجاجي داكن هادئ، أبيض مشرق بصورة، ثلث ذهبي،
     * المسجد النبوي بصورته الكاملة، الكعبة بصورتها
     * الكاملة (احتواء fit لا قص).
     */
    val DESIGN_VARIANTS = listOf(
        "glass_dark" to "زجاجي داكن",
        "bright_photo" to "أبيض مشرق بصورة",
        "thuluth_gold" to "ثلث ذهبي",
        "nabawi" to "المسجد النبوي",
        "kaaba" to "الكعبة كاملة",
    )

    private val DESIGN_VARIANT_IDS = DESIGN_VARIANTS.map { it.first }.toSet()

    /**
     * متغير كل ودجت الافتراضي من صور حازم الثلاث:
     * بطاقة القادمة وآية اليوم ورمضان بيضاء مشرقة
     * بصورة، واليوم والصلاة والمواقيت والذكر بنقاطه
     * البرتقالية والتاريخ بحبته الحمراء والورد
     * والقبلة داكنة زجاجية، والتلاوة الكعبة كاملة،
     * والنبوي صورته الكاملة. التصاميم الخمسة متاحة
     * لكل ودجت بلا استثناء.
     */
    fun defaultDesignVariant(kind: String): String = when (kind) {
        "prayer_card", "ayah", "ramadan" -> "bright_photo"
        "reciters" -> "kaaba"
        "nabawi" -> "nabawi"
        else -> "glass_dark"
    }

    /** متغير التطبيق العام وحده، أو فارغاً إن لم يختر. */
    fun globalDesignVariant(prefs: SharedPreferences): String =
        HamishWidgetData.text(prefs, "widget_design_variant")
            .takeIf { it in DESIGN_VARIANT_IDS }.orEmpty()

    /**
     * متغير تصميم هذا الودجت: الخاص
     * (`widget_design_variant_<id>`) ثم العام ثم
     * افتراضي نوع الودجت. قيمة غريبة ترجع للافتراضي.
     */
    fun designVariant(
        prefs: SharedPreferences,
        appWidgetId: Int,
        kind: String,
    ): String {
        val own = HamishWidgetData.text(
            prefs, "widget_design_variant_$appWidgetId",
        ).takeIf { it in DESIGN_VARIANT_IDS }
        return own ?: globalDesignVariant(prefs)
            .ifBlank { defaultDesignVariant(kind) }
    }

    /**
     * حفظ متغير هذا الودجت بقاعدة الوراثة نفسها: ما
     * ساوى الموروث (العام أو افتراضي النوع) يمسح
     * مفتاحه فيرث دائماً، والمختلف وحده يثبّت خاصاً.
     */
    fun saveDesignVariant(
        context: Context,
        appWidgetId: Int,
        variant: String,
        kind: String,
    ) {
        val prefs = HamishWidgetData.prefs(context)
        val inherited = globalDesignVariant(prefs)
            .ifBlank { defaultDesignVariant(kind) }
        val editor = prefs.edit()
        if (variant == inherited || variant !in DESIGN_VARIANT_IDS) {
            editor.remove("widget_design_variant_$appWidgetId")
        } else {
            editor.putString("widget_design_variant_$appWidgetId", variant)
        }
        editor.apply()
    }

    /** وضعيات العرض: ترتيبها كما في إعدادات التطبيق. */
    val MODES = listOf(
        "hamish" to "هامش",
        "glass" to "زجاجي بسيط",
        "hero" to "بطل كبير",
        "compact" to "مدمج",
    )

    /** خطوط الودجت كما في إعدادات التطبيق. */
    val FONT_FAMILIES = listOf(
        "plex" to "خط الواجهة",
        "cairo" to "القاهرة العريض",
        "tajawal" to "تجوال",
        "amiri" to "أميري",
        "ruqaa" to "رقعة",
        "thuluth" to "ثلث",
        "almarai" to "المراعي العريض",
        // المعرفان قديمان لعقد البيانات، والرسم رفيع
        // زجاجي ومكثف ضخم بخط عربي يحمل المشرقية.
        "poppins" to "رفيع زجاجي",
        "oswald" to "مكثف ضخم",
    )

    private val FONT_FAMILY_IDS = FONT_FAMILIES.map { it.first }.toSet()

    val FONT_SCALES = listOf(
        85 to "صغير ٨٥٪",
        100 to "عادي ١٠٠٪",
        115 to "كبير ١١٥٪",
        130 to "أكبر ١٣٠٪",
    )

    /** تصاميم خلفيتها داكنة فيكتب عليها بالعاجي. */
    fun isDark(style: String): Boolean =
        style == "night" || style == "mosque" ||
            style == "mihrab" || style == "zellij"

    val ACCENTS = listOf(
        "mosque" to "أخضر المسجد",
        "gold" to "ذهبي",
        "clay" to "طيني",
        "night" to "كحلي",
        "rose" to "وردي هادئ",
        "teal" to "فيروزي",
    )

    /** اختيار التطبيق العام وحده، بلا أي اختيار خاص. */
    fun globalChoice(prefs: SharedPreferences): Choice {
        val style = HamishWidgetData.text(prefs, "widget_style")
            .ifBlank { "liquid" }
        val accent = HamishWidgetData.text(prefs, "widget_accent")
            .ifBlank { "mosque" }
        val mode = HamishWidgetData.text(prefs, "widget_mode")
            .ifBlank { "hamish" }
        return Choice(
            style = style.takeIf { candidate -> STYLES.any { it.first == candidate } }
                ?: "liquid",
            accent = accent.takeIf { candidate -> ACCENTS.any { it.first == candidate } }
                ?: "mosque",
            mode = mode.takeIf { candidate -> MODES.any { it.first == candidate } }
                ?: "hamish",
        )
    }

    fun choice(prefs: SharedPreferences, appWidgetId: Int): Choice {
        val global = globalChoice(prefs)
        val style = HamishWidgetData.text(prefs, "widget_style_$appWidgetId")
            .ifBlank { global.style }
        val accent = HamishWidgetData.text(prefs, "widget_accent_$appWidgetId")
            .ifBlank { global.accent }
        val mode = HamishWidgetData.text(prefs, "widget_mode_$appWidgetId")
            .ifBlank { global.mode }
        return Choice(
            style = style.takeIf { candidate -> STYLES.any { it.first == candidate } }
                ?: "liquid",
            accent = accent.takeIf { candidate -> ACCENTS.any { it.first == candidate } }
                ?: "mosque",
            mode = mode.takeIf { candidate -> MODES.any { it.first == candidate } }
                ?: "hamish",
        )
    }

    /**
     * حفظ اختيار هذا الودجت من شاشة إعداده: يثبّت
     * الخاص ما اختلف عن العام وحده، وما ساوى العام
     * يمسح مفتاحه فيرث العام دائماً. كان الحفظ
     * يثبّت كل شيء عند «اعتماد» ولو لم يلمس
     * المستخدم شيئاً، فصار لكل ودجت مضاف اختيار
     * خاص صامت بقيم يوم إضافته، وتغيير الخط
     * والمظهر في إعدادات التطبيق لا يصله أبداً
     * فيبدو «لا يعمل» رغم سلامة العقد كله.
     */
    fun save(context: Context, appWidgetId: Int, choice: Choice) {
        val prefs = HamishWidgetData.prefs(context)
        val global = globalChoice(prefs)
        val editor = prefs.edit()
        if (choice.style == global.style) {
            editor.remove("widget_style_$appWidgetId")
        } else {
            editor.putString("widget_style_$appWidgetId", choice.style)
        }
        if (choice.accent == global.accent) {
            editor.remove("widget_accent_$appWidgetId")
        } else {
            editor.putString("widget_accent_$appWidgetId", choice.accent)
        }
        if (choice.mode == global.mode) {
            editor.remove("widget_mode_$appWidgetId")
        } else {
            editor.putString("widget_mode_$appWidgetId", choice.mode)
        }
        editor.apply()
    }

    /**
     * حفظ خط هذا الودجت وحده من شاشة إعداده، بقاعدة
     * [save] نفسها: عائلة أو حجم يساوي العام يرثه
     * ولا يثبّت، والمختلف وحده يثبّت خاصاً.
     */
    fun saveFont(context: Context, appWidgetId: Int, font: FontChoice) {
        val prefs = HamishWidgetData.prefs(context)
        val global = globalFontChoice(prefs)
        val scale = font.scalePercent.coerceIn(85, 130)
        val editor = prefs.edit()
        if (font.family == global.family) {
            editor.remove("widget_font_family_$appWidgetId")
        } else {
            editor.putString("widget_font_family_$appWidgetId", font.family)
        }
        if (scale == global.scalePercent) {
            editor.remove("widget_font_scale_percent_$appWidgetId")
        } else {
            editor.putInt("widget_font_scale_percent_$appWidgetId", scale)
        }
        editor.apply()
    }

    /**
     * ترحيل مرة واحدة لتثبيتات الخط القسرية القديمة:
     * قبل قاعدة الوراثة في [saveFont] كان «اعتماد»
     * شاشة الإعداد يثبّت خط كل ودجت مضاف بقيم
     * العام يوم إضافته، فلا يصله تغيير خط
     * الإعدادات أبداً، ولا سبيل لتمييز تثبيت قسري
     * قديم صار مختلفاً عن العام الحالي من اختيار
     * خاص مقصود. لذلك تمسح هنا مفاتيح خط كل
     * ودجت الخاصة مرة واحدة فيرث الجميع العام
     * فوراً، ومن أراد خطاً خاصاً يعيد اختياره من
     * شاشة إعداد ودجته فيثبّت المختلف وحده، وعلم
     * يمنع تكرار المسح فلا يمس اختيار لاحق أبداً.
     */
    fun migrateForcedFontPins(prefs: SharedPreferences) {
        if (prefs.contains(FONT_PIN_MIGRATION_KEY)) return
        val editor = prefs.edit()
        for (key in prefs.all.keys) {
            val familyId = key.removePrefix("widget_font_family_")
            val scaleId = key.removePrefix("widget_font_scale_percent_")
            if ((familyId != key && familyId.toIntOrNull() != null) ||
                (scaleId != key && scaleId.toIntOrNull() != null)
            ) {
                editor.remove(key)
            }
        }
        editor.putBoolean(FONT_PIN_MIGRATION_KEY, true).apply()
    }

    private const val FONT_PIN_MIGRATION_KEY =
        "widget_font_pin_migrated_v1"

    /**
     * مسح اختيار هذا الودجت الخاص وحده فيرجع لاختيار
     * التطبيق العام، من زر شاشة إعداده. بلا هذا يبدو
     * تغيير الإعدادات العامة وكأنه لا يعمل على ودجت
     * له اختيار خاص قديم.
     */
    fun clearChoice(context: Context, appWidgetId: Int) {
        HamishWidgetData.prefs(context).edit()
            .remove("widget_style_$appWidgetId")
            .remove("widget_accent_$appWidgetId")
            .remove("widget_mode_$appWidgetId")
            .remove("widget_font_family_$appWidgetId")
            .remove("widget_font_scale_percent_$appWidgetId")
            .remove("widget_design_variant_$appWidgetId")
            .apply()
    }

    fun clear(context: Context, appWidgetIds: IntArray) {
        val editor = HamishWidgetData.prefs(context).edit()
        appWidgetIds.forEach { id ->
            editor.remove("widget_style_$id")
                .remove("widget_accent_$id")
                .remove("widget_mode_$id")
                .remove("widget_font_family_$id")
                .remove("widget_font_scale_percent_$id")
                .remove("widget_design_variant_$id")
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
    /** خط التطبيق العام وحده، بلا أي اختيار خاص. */
    fun globalFontChoice(prefs: SharedPreferences): FontChoice {
        val family = HamishWidgetData.text(prefs, "widget_font_family")
        val scale = numberPref(prefs, "widget_font_scale_percent") ?: 100
        return FontChoice(
            family = family.takeIf { it in FONT_FAMILY_IDS }
                ?: "plex",
            scalePercent = scale.coerceIn(85, 130),
        )
    }

    fun fontChoice(prefs: SharedPreferences, appWidgetId: Int): FontChoice {
        val global = globalFontChoice(prefs)
        val family = HamishWidgetData.text(
            prefs, "widget_font_family_$appWidgetId",
        ).ifBlank { global.family }
        val scale = numberPref(prefs, "widget_font_scale_percent_$appWidgetId")
            ?: global.scalePercent
        return FontChoice(
            family = family.takeIf { it in FONT_FAMILY_IDS }
                ?: "plex",
            scalePercent = scale.coerceIn(85, 130),
        )
    }

    private fun numberPref(prefs: SharedPreferences, key: String): Int? =
        (prefs.all[key] as? Number)?.toInt()

    /**
     * تخطيط عائلة الخط المختارة: العائلة في التخطيط
     * نفسه لا بفعل RemoteViews. الأساس
     * (`widget_<قسم>_<مقاس>`) بعائلة plex الافتراضية،
     * ولكل أساس نسختان مولدتان `_amiri` و`_ruqaa`
     * لا تختلفان عنه إلا في `fontFamily` النصوص
     * الخاضعة للاختيار (اسم التطبيق رقعة دائماً وآية
     * التلاوة الجارية أميري دائماً في النسخ كلها).
     * سبب حاسم: `TextView.setTextAppearance` بلا
     * `@RemotableViewMethod`، فاستدعاؤه انعكاساً عبر
     * `RemoteViews.setInt` يرمي ActionException في
     * عملية المشغّل وينهار تطبيق القصاصة كلها
     * («Can't load widget»)، بينما معاينة التطبيق
     * وpreviewLayout لا تشغلان أفعال المزود فلا
     * يظهر العطل فيهما. لا انعكاس هنا أبداً؛
     * الانعكاس الوحيد الباقي في الودجتات هو
     * `setBackgroundResource` الموسوم
     * `@RemotableViewMethod` في View (انظر [apply]).
     */
    private val layoutVariantCache = HashMap<String, Int>()

    /**
     * نسخة التخطيط بعائلة الخط المختارة: لكل تخطيط أساسي
     * نسخ مولدة بلاحقة العائلة (‎_amiri/_ruqaa/_cairo/
     * _tajawal) من tool/generate_widget_layouts.py، وتبحث
     * هنا بالاسم مرة واحدة وتحفظ. غياب النسخة يرجع
     * الأساسي، فلا «Can't load widget» أبداً.
     */
    fun layoutForFamily(
        context: Context,
        baseLayout: Int,
        family: String,
    ): Int {
        if (family == "plex" || family !in FONT_FAMILY_IDS) {
            return baseLayout
        }
        val baseName = try {
            context.resources.getResourceEntryName(baseLayout)
        } catch (_: Throwable) {
            return baseLayout
        }
        val variantName = "${baseName}_$family"
        layoutVariantCache[variantName]?.let { return it }
        val variant = context.resources.getIdentifier(
            variantName, "layout", context.packageName,
        )
        val resolved = if (variant != 0) variant else baseLayout
        layoutVariantCache[variantName] = resolved
        return resolved
    }

    /**
     * تطبيق مقياس الخط وحده على نصوص الودجت:
     * العنوان والأساسي والثانوي والثالثي والتذييل
     * وزر الإجراء واسم التطبيق. العائلة من التخطيط
     * المختار في [layoutForFamily]، والمقياس بفعل
     * RemoteViews الرسمي `setTextViewTextSize` وحده.
     * الأحجام الأساسية قيم التخطيطات نفسها مضروبة
     * في المقياس، وكل نص مقصوص بسطره وellipsize في
     * التخطيط فلا فيض عند ١٣٠٪. نص الآية الجارية
     * في ودجت التلاوة خارج العقد: أميري دائماً وخطه
     * محسوب ليعرض كاملاً.
     */
    fun applyFont(
        views: RemoteViews,
        prefs: SharedPreferences,
        appWidgetId: Int,
        size: HamishWidgetSize,
        section: String,
    ) {
        val choice = fontChoice(prefs, appWidgetId)
        val mode = choice(prefs, appWidgetId).mode
        val scale = choice.scalePercent / 100f
        val recitation = section == "reciters"
        // لا فعل RemoteViews على معرّف غائب من التخطيط
        // الحالي أبداً: بعض المشغّلات يفشل القصاصة كلها
        // («Can't load widget») بدل تجاهل الفعل. الحضور
        // بحسب المقاس والودجت: التلاوة بلا عنوان/ثالثي/
        // تذييل/زر إجراء، والصغير بلا ثالثي/تذييل،
        // والمتوسط بلا تذييل.
        val present = presentIds(size, section)
        // أحجام ودجتي الصلاة القادمة قيم تخطيطاتهما نفسها:
        // وقت كبير يقرأ بلمحة ويكبر مع الودجت.
        val card = section == "prayer_card"
        val glass = section == "prayer_glass"
        // بطل كل ودجت بحجمه في تخطيطه: وقت المواقيت
        // ضخم كصور حازم، ودرجة القبلة كبيرة، ونص الآية
        // أصغر ليقرأ كاملاً فوق صورة الكسوة.
        val dedicated = card || glass || section == "prayer" ||
            section == "date" || section == "adhkar"
        fun bySize(small: Float, medium: Float, large: Float): Float =
            when (size) {
                HamishWidgetSize.SMALL -> small
                HamishWidgetSize.MEDIUM -> medium
                HamishWidgetSize.LARGE -> large
            }
        val bases = listOf(
            R.id.widget_title to when {
                section == "prayer" -> bySize(12f, 13f, 14f)
                card -> bySize(13f, 14f, 15f)
                section == "date" -> bySize(14f, 16f, 18f)
                section == "adhkar" -> bySize(15f, 18f, 22f)
                else -> bySize(14f, 15f, 16f)
            },
            R.id.widget_primary to when {
                section == "prayer" -> bySize(42f, 58f, 74f)
                card -> bySize(40f, 52f, 66f)
                glass -> bySize(30f, 40f, 52f)
                section == "date" -> bySize(56f, 76f, 96f)
                section == "adhkar" -> bySize(38f, 50f, 64f)
                recitation -> 15f
                section == "ayah" -> bySize(19f, 22f, 27f)
                else -> bySize(24f, 30f, 38f)
            },
            R.id.widget_secondary to when {
                card -> bySize(18f, 22f, 27f)
                section == "prayer" -> bySize(14f, 16f, 18f)
                glass -> bySize(14f, 16f, 19f)
                section == "date" -> bySize(17f, 20f, 24f)
                else -> bySize(13f, 14f, 16f)
            },
            R.id.widget_tertiary to bySize(12f, 13f, 15f),
            R.id.widget_dense_1 to bySize(12f, 13f, 15f),
            R.id.widget_footer to bySize(11f, 12f, 13f),
            R.id.widget_action to bySize(13f, 14f, 15f),
            R.id.widget_wird_streak to bySize(12f, 13f, 14f),
            R.id.widget_prayer_name_1 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_name_2 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_name_3 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_name_4 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_name_5 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_name_6 to bySize(10f, 11f, 12f),
            R.id.widget_prayer_time_1 to bySize(11f, 12f, 14f),
            R.id.widget_prayer_time_2 to bySize(11f, 12f, 14f),
            R.id.widget_prayer_time_3 to bySize(11f, 12f, 14f),
            R.id.widget_prayer_time_4 to bySize(11f, 12f, 14f),
            R.id.widget_prayer_time_5 to bySize(11f, 12f, 14f),
            R.id.widget_prayer_time_6 to bySize(11f, 12f, 14f),
        ).filter { (viewId, _) -> viewId in present }
        for ((viewId, baseSp) in bases) {
            // وضعية البطل تكبر الأساسي وحده فيقرأ بلمحة،
            // والمدمج يصغر الكل قليلاً ليترك متنفساً،
            // والزجاجي البسيط يكبر الأساسي درجة واحدة
            // بعد زوال الشريط والإطار. التلاوة خارج
            // التكبير: خط آيتها محسوب على مساحتها.
            val modeScale = when {
                // تصميم ثابت: وضعية العرض العامة لا تمسه.
                dedicated -> 1f
                recitation -> 1f
                mode == "hero" && viewId == R.id.widget_primary -> 1.24f
                mode == "hero" && viewId == R.id.widget_secondary -> 1.06f
                mode == "glass" && viewId == R.id.widget_primary -> 1.07f
                mode == "compact" -> 0.92f
                else -> 1f
            }
            views.setTextViewTextSize(
                viewId,
                TypedValue.COMPLEX_UNIT_SP,
                baseSp * scale * modeScale,
            )
        }
        // اسم التطبيق رقعة في التخطيط دائماً، يقاس
        // حجمه بالمقياس وحده، وإن حضر في التخطيط أصلاً:
        // ودجتا الصلاة القادمة بلا اسم تطبيق.
        if (R.id.widget_app_name in present) {
            views.setTextViewTextSize(
                R.id.widget_app_name,
                TypedValue.COMPLEX_UNIT_SP,
                (if (size == HamishWidgetSize.SMALL) 14f else 15f) * scale,
            )
        }
    }

    /** معرّفات النصوص الحاضرة فعلاً في تخطيط هذا المقاس. */
    fun presentIds(size: HamishWidgetSize, section: String): Set<Int> {
        // حضور المعرّفات بحسب تخطيط كل ودجت فعلاً:
        // لا فعل RemoteViews على معرّف غائب أبداً.
        val common = setOf(R.id.widget_root, R.id.widget_primary)
        return when (section) {
            "prayer" -> common + setOf(
                R.id.widget_title, R.id.widget_footer,
                R.id.widget_weekday, R.id.widget_secondary,
                R.id.widget_tertiary, R.id.widget_prayer_row,
                R.id.widget_progress,
                R.id.widget_prayer_name_1, R.id.widget_prayer_name_2,
                R.id.widget_prayer_name_3, R.id.widget_prayer_name_4,
                R.id.widget_prayer_name_5, R.id.widget_prayer_name_6,
                R.id.widget_prayer_time_1, R.id.widget_prayer_time_2,
                R.id.widget_prayer_time_3, R.id.widget_prayer_time_4,
                R.id.widget_prayer_time_5, R.id.widget_prayer_time_6,
            )
            "prayer_card" -> common + setOf(
                R.id.widget_hero_photo, R.id.widget_tertiary,
                R.id.widget_title, R.id.widget_secondary,
                R.id.widget_footer,
            )
            "prayer_glass" -> common + setOf(
                R.id.widget_hero_photo, R.id.widget_weekday,
                R.id.widget_tertiary, R.id.widget_secondary,
                R.id.widget_dense_1, R.id.widget_footer,
            )
            "date" -> common + setOf(
                R.id.widget_title, R.id.widget_secondary,
                R.id.widget_tertiary, R.id.widget_footer,
            )
            "adhkar" -> common + setOf(
                R.id.widget_hero_photo, R.id.widget_title,
                R.id.widget_secondary, R.id.widget_tertiary,
                R.id.widget_action,
            )
            "reciters" -> common + setOf(
                R.id.widget_app_name, R.id.widget_hero_photo,
                R.id.widget_secondary, R.id.widget_progress,
            )
            "mushaf" -> common + setOf(
                R.id.widget_app_name, R.id.widget_title,
                R.id.widget_secondary, R.id.widget_tertiary,
                R.id.widget_footer, R.id.widget_action,
                R.id.widget_progress, R.id.widget_wird_streak,
                R.id.widget_wird_week,
            )
            "ayah" -> common + setOf(
                R.id.widget_app_name, R.id.widget_title,
                R.id.widget_secondary, R.id.widget_tertiary,
                R.id.widget_footer, R.id.widget_action,
            )
            else -> common + setOf(
                R.id.widget_app_name, R.id.widget_title,
                R.id.widget_secondary, R.id.widget_tertiary,
                R.id.widget_footer, R.id.widget_action,
                R.id.widget_progress,
            )
        }
    }

    /**
     * الأسلوب واللون: الانعكاس الوحيد في الودجتات
     * كلها هو `setBackgroundResource` عبر setInt،
     * وهو موسوم `@RemotableViewMethod` في
     * `android.view.View` (يستعمله إطار أندرويد
     * نفسه في RemoteViews الإشعارات)، فتقبله عملية
     * المشغّل. أي اسم طريقة آخر في setInt ممنوع،
     * ويحرسه اختبار القائمة البيضاء
     * widget_remoteviews_layouts_test.
     */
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
            backgroundFor(choice.style, choice.mode),
        )
        val dark = isDark(choice.style)
        // الأساسي والثانوي فوق الصورة الحقيقية المائلة
        // وحبتها الحمراء دائماً: أبيض يقرأ على الصورة
        // مهما كان أسلوب الخلفية تحتها. التلاوة وحدها
        // أساسيها سطر قارئ على خلفية الأسلوب نفسها.
        val primary = if (dark) {
            Color.rgb(0xFF, 0xFD, 0xF4)
        } else {
            Color.rgb(0x0E, 0x3D, 0x28)
        }
        // قيم HamishPalette نفسها: حبر عاجي ليلي / حبر الورق.
        val secondary = if (dark) Color.rgb(0xF5, 0xEC, 0xD7) else Color.rgb(0x2B, 0x21, 0x18)
        val accent = accentColor(choice.accent, dark)
        if (R.id.widget_title in present) {
            views.setTextColor(R.id.widget_title, accent)
        }
        if (R.id.widget_app_name in present) {
            views.setTextColor(R.id.widget_app_name, accent)
        }
        views.setTextColor(R.id.widget_primary, primary)
        // الثانوي حبة حمراء في الودجتات النظيفة،
        // وسطر قارئ على الخلفية في التلاوة.
        views.setTextColor(
            R.id.widget_secondary,
            if (section == "reciters") secondary else Color.WHITE,
        )
        // لا فعل على معرّف غائب: انظر presentIds.
        if (R.id.widget_tertiary in present) {
            views.setTextColor(R.id.widget_tertiary, secondary)
        }
        if (R.id.widget_dense_1 in present) {
            views.setTextColor(R.id.widget_dense_1, accent)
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
        applyModeVisibility(views, choice.mode, present, section)
    }

    /**
     * وضعية العرض بالإظهار والإخفاء وحدهما
     * (`setViewVisibility` الرسمي) على معرّفات حاضرة
     * فعلاً: زجاجي بسيط يخفي شريط الهامش وفاصله،
     * بطل كبير يخفي الشريط والعنوان والثالثي والتذييل
     * فيبقى الأساسي والثانوي والفعل، ومدمج يخفي
     * الشريط واسم التطبيق. هامش يظهر الكل كما في
     * التخطيط. التلاوة لا تخفي عنواناً ولا فعلاً
     * (غائبان أصلاً) ولا اسم تطبيق في البطل حتى لا
     * تزاحم آيتها، وشريطها يخفي في غير هامش.
     * الإخفاء بعد ربط النصوص في المزود، فلا يمس
     * محتوى ولا نقراً: زر الفعل باقٍ في الوضعيات كلها.
     */
    private fun applyModeVisibility(
        views: RemoteViews,
        mode: String,
        present: Set<Int>,
        section: String,
    ) {
        val hide = mutableSetOf<Int>()
        when (mode) {
            "hero" -> {
                if (section != "reciters") {
                    hide += R.id.widget_title
                    hide += R.id.widget_tertiary
                    hide += R.id.widget_footer
                }
            }
            "compact" -> hide += R.id.widget_app_name
        }
        for (viewId in hide) {
            if (viewId in present) {
                views.setViewVisibility(viewId, View.GONE)
            }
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

    /**
     * خلفية التصميم، وبنسختها البسيطة بلا إطار داخلي
     * في وضعية زجاجي بسيط وحدها. كلها shape/layer-list
     * من القائمة البيضاء، وتصل بانعكاس
     * setBackgroundResource المضمون وحده.
     */
    internal fun backgroundFor(style: String, mode: String): Int =
        if (mode == "glass") {
            when (style) {
                "liquid" -> R.drawable.widget_background_liquid_plain
                "night" -> R.drawable.widget_background_night_plain
                "mosque" -> R.drawable.widget_background_mosque_plain
                "mihrab" -> R.drawable.widget_background_mihrab_plain
                "zellij" -> R.drawable.widget_background_zellij_plain
                "dawn" -> R.drawable.widget_background_dawn_plain
                "sand" -> R.drawable.widget_background_sand_plain
                "transparent" -> R.drawable.widget_background_transparent_plain
                else -> R.drawable.widget_background_plain
            }
        } else {
            when (style) {
                "liquid" -> R.drawable.widget_background_liquid
                "night" -> R.drawable.widget_background_night
                "mosque" -> R.drawable.widget_background_mosque
                "mihrab" -> R.drawable.widget_background_mihrab
                "zellij" -> R.drawable.widget_background_zellij
                "dawn" -> R.drawable.widget_background_dawn
                "sand" -> R.drawable.widget_background_sand
                "transparent" -> R.drawable.widget_background_transparent
                else -> R.drawable.widget_background
            }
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
