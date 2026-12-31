package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.util.TypedValue
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.join
import app.hamishalmushaf.quran.widgets.HamishWidgetData.labelled
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text

/**
 * ودجتا الصلاة القادمة بتصميم ثابت لكل واحدة، فوق ودجت
 * المواقيت العام: بطاقة بصورة مسجد ووقت كبير فوقها وعدّ
 * تنازلي تحتها، وزجاجية شفافة بيوم وتاريخ ووقت كبير.
 * البيانات نفسها من عقد المواقيت الأصلي
 * (HamishWidgetNativeData يعيد حسابها عند كل تحديث)،
 * فالتحديث التلقائي بمنبه حدّ الصلاة والتحديث الدوري
 * وفترة النظام كما في بقية الودجتات، وبلا فتح التطبيق.
 *
 * التصميم ثابت لا يبدله أسلوب الودجتات العام ولا
 * وضعيته ولا لونه (dedicatedDesign في الأساس)، ويصلهما
 * خط الودجتات العام وحجمه وحدهما. كل الأحجام التي
 * يسمح بها المشغّل مقبولة أفقياً وعمودياً بلا حد أقصى:
 * كثافة المحتوى تتبع المساحة الفعلية عند كل تحجيم،
 * والصورة centerCrop فلا تتشوه ولا تتوقف الودجت إن
 * تغير حجمها في الهاتف. النقر يفتح باب المواقيت
 * والقبلة (`prayer`) كودجت المواقيت.
 */
abstract class NextPrayerWidgetProvider : HamishWidgetProvider() {
    override val section = "prayer"
    override val dedicatedDesign = true

    /** الزجاجية عنوانها يوم الأسبوع، والبطاقة «الصلاة القادمة». */
    protected abstract val weekdayTitle: Boolean

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val name = text(prefs, "prayer_next_name")
        val time = text(prefs, "prayer_next_time")
        if (name.isBlank() || time.isBlank()) {
            return fallback(context, "مواقيت الصلاة")
        }
        // العدّ التنازلي يعاد حسابه من لحظة الصلاة عند كل
        // تحديث، فإن فاتت بلا إعادة حساب (لا مدينة معروفة
        // بعد) دعونا لفتح التطبيق بدل متبقٍّ قديم كاذب،
        // كما في ودجت المواقيت تماماً.
        val nextAt = HamishWidgetData.long(
            prefs, "prayer_next_at_epoch_millis", 0L,
        )
        val remaining = dynamicPrayerRemaining(prefs).ifBlank {
            if (nextAt > 0L && nextAt <= System.currentTimeMillis()) {
                openAppLine(context)
            } else {
                text(prefs, "prayer_next_remaining_label")
            }
        }
        val countdown = remaining.removePrefix("متبقٍّ ").let { rest ->
            when {
                remaining.isBlank() -> name
                rest == remaining -> join(name, remaining)
                else -> "$name بعد $rest"
            }
        }
        return HamishWidgetLines(
            primary = time.substringBefore(' '),
            secondary = join(
                countdown,
                time.substringAfter(' ', ""),
            ),
            tertiary = if (weekdayTitle) {
                join(
                    text(prefs, "qibla_hijri_label"),
                    text(prefs, "prayer_date_label"),
                )
            } else {
                text(prefs, "prayer_date_label")
            },
            footer = join(
                labelled(
                    "بعدها",
                    join(
                        text(prefs, "prayer_after_name"),
                        text(prefs, "prayer_after_time"),
                    ),
                ),
                text(prefs, "prayer_city"),
            ),
            dense1 = prayerTimesDense(prefs),
            dense2 = prayerProgressLabel(prefs),
        )
    }

    override fun bindExtra(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
    ) {
        // عنوان الزجاجية يوم الأسبوع من تاريخ المواقيت
        // نفسه («الخميس ٣١ ديسمبر ٢٠٢٦» أوله اليوم)،
        // وغيابه يبقي «الصلاة القادمة» من التخطيط.
        if (weekdayTitle) {
            val weekday = text(prefs, "prayer_date_label")
                .substringBefore(' ')
            if (weekday.isNotBlank()) {
                views.setTextViewText(R.id.widget_title, weekday)
            }
        } else {
            // حبة البطاقة الحمراء باسم الصلاة القادمة.
            val name = text(prefs, "prayer_next_name")
            if (name.isNotBlank()) {
                views.setTextViewText(
                    R.id.widget_title,
                    "الصلاة القادمة · $name",
                )
            }
        }
        bindPrayerProgress(prefs, views)
        // بلا بيانات بعد: الأساسي «مواقيت الصلاة» لا وقت،
        // فيصغر عن حجم الوقت الكبير حتى يقرأ كاملاً في
        // أصغر حجم بدل أن يقصّ. فعل رسمي وحده، وبعد
        // applyFont في الأساس فيبقى هو الأخير.
        val hasData = text(prefs, "prayer_next_name").isNotBlank() &&
            text(prefs, "prayer_next_time").isNotBlank()
        if (!hasData) {
            val scale = HamishWidgetAppearance
                .fontChoice(prefs, appWidgetId).scalePercent / 100f
            views.setTextViewTextSize(
                R.id.widget_primary,
                TypedValue.COMPLEX_UNIT_SP,
                20f * scale,
            )
        }
    }
}

/** بطاقة الصلاة القادمة بصورة مسجد ووقت كبير وعدّ تنازلي. */
class PrayerCardWidgetProvider : NextPrayerWidgetProvider() {
    override val requestCode = 4108
    override val layoutKind = "prayer_card"
    override val weekdayTitle = false

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_card_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_card_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_card_large
    }
}

/** الصلاة القادمة على زجاج شفاف، تنفع مصغرة ومكبرة. */
class PrayerGlassWidgetProvider : NextPrayerWidgetProvider() {
    override val requestCode = 4109
    override val layoutKind = "prayer_glass"
    override val weekdayTitle = true

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_glass_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_glass_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_glass_large
    }
}
