package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.join
import app.hamishalmushaf.quran.widgets.HamishWidgetData.labelled
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text
import java.util.Calendar

/**
 * ودجتات الصلاة واليوم بتصميم ثابت من صور حازم:
 * بطاقة بيضاء بصورة مسجد حقيقية ووقت كبير فوقها وعدّ
 * تنازلي واضح تحتها، ودائرية زجاجية بيوم الأسبوع بخط
 * رقعة ذهبي كبير والوقت الآن والصلاة القادمة وعدّها،
 * وتاريخ داكن بحبة حمراء فيها اليوم ورقمه كبيراً.
 * البيانات من عقد المواقيت الأصلي يعيد حسابها عند كل
 * تحديث، فتعمل بلا فتح التطبيق وبكل الأحجام.
 */
abstract class NextPrayerWidgetProvider : HamishWidgetProvider() {
    override val section = "prayer"
    override val dedicatedDesign = true

    override fun heroPrimary(prefs: SharedPreferences): Boolean =
        text(prefs, "prayer_next_time").isNotBlank()

    protected fun nextRemaining(
        context: Context,
        prefs: SharedPreferences,
    ): String {
        val nextAt = HamishWidgetData.long(
            prefs, "prayer_next_at_epoch_millis", 0L,
        )
        return dynamicPrayerRemaining(prefs).ifBlank {
            if (nextAt > 0L && nextAt <= System.currentTimeMillis()) {
                openAppLine(context)
            } else {
                text(prefs, "prayer_next_remaining_label")
            }
        }
    }

    protected fun weekday(prefs: SharedPreferences): String =
        text(prefs, "prayer_date_label").substringBefore(' ')
}

/** بطاقة الصلاة القادمة البيضاء بصورة مسجد حقيقية. */
open class PrayerCardWidgetProvider : NextPrayerWidgetProvider() {
    override val requestCode = 4108
    override val layoutKind = "prayer_card"

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_card_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_card_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_card_large
    }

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
        val remaining = countdownLine(nextRemaining(context, prefs))
        return HamishWidgetLines(
            primary = time,
            secondary = if (remaining.startsWith("بعد")) {
                "$name $remaining"
            } else {
                join(name, remaining)
            },
            tertiary = text(prefs, "prayer_date_label"),
            // ما بعدها فقط، بلا سطر مدينة زائد يزحم البطاقة.
            footer = labelled(
                "بعدها",
                join(
                    text(prefs, "prayer_after_name"),
                    text(prefs, "prayer_after_time"),
                ),
            ),
        )
    }
}

/** ودجت المسجد النبوي بصورته الكاملة والصلاة القادمة. */
class NabawiWidgetProvider : PrayerCardWidgetProvider() {
    override val requestCode = 4111
    override val layoutKind = "nabawi"
}

/** الدائرية الزجاجية: الوقت الآن واليوم كبيراً والصلاة وعدّها. */
class PrayerGlassWidgetProvider : NextPrayerWidgetProvider() {
    override val requestCode = 4109
    override val layoutKind = "prayer_glass"

    override fun heroPrimary(prefs: SharedPreferences): Boolean = true

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_glass_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_glass_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_glass_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val name = text(prefs, "prayer_next_name")
        val time = text(prefs, "prayer_next_time")
        return HamishWidgetLines(
            primary = nowLabel(),
            secondary = if (name.isBlank() || time.isBlank()) {
                openAppLine(context)
            } else {
                "$name $time"
            },
            tertiary = join(
                text(prefs, "qibla_hijri_label"),
                text(prefs, "prayer_date_label")
                    .substringAfter(' ', ""),
            ),
            // بلا سطر مدينة: الساعة والقادمة وعدّها فقط.
            dense1 = countdownLine(nextRemaining(context, prefs)),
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
        views.setTextViewText(R.id.widget_weekday, weekday(prefs))
    }

    /** الوقت الآن ١٢ ساعة بأرقام عربية، كما في الصورة. */
    private fun nowLabel(): String {
        val calendar = Calendar.getInstance()
        val hour24 = calendar.get(Calendar.HOUR_OF_DAY)
        val hour12 = ((hour24 + 11) % 12) + 1
        val minute = calendar.get(Calendar.MINUTE)
        val minuteLabel = if (minute < 10) {
            "٠${arabicDigits(minute)}"
        } else {
            arabicDigits(minute)
        }
        return "${arabicDigits(hour12)}:$minuteLabel"
    }
}

/** التاريخ الداكن: حبة حمراء باليوم ورقمه كبيراً والهجري. */
class DateWidgetProvider : NextPrayerWidgetProvider() {
    override val requestCode = 4110
    override val layoutKind = "date"

    override fun heroPrimary(prefs: SharedPreferences): Boolean =
        text(prefs, "prayer_date_label").isNotBlank()

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_date_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_date_medium
        HamishWidgetSize.LARGE -> R.layout.widget_date_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        // «الخميس ٣١ ديسمبر ٢٠٢٦»: اليوم والرقم والشهر والسنة.
        val parts = text(prefs, "prayer_date_label").split(' ')
        if (parts.size < 4) return fallback(context, "التاريخ")
        val name = text(prefs, "prayer_next_name")
        val time = text(prefs, "prayer_next_time")
        return HamishWidgetLines(
            primary = parts[1],
            title = parts[0],
            secondary = "${parts[2]} ${parts[3]}",
            tertiary = text(prefs, "qibla_hijri_label"),
            footer = if (name.isBlank() || time.isBlank()) {
                ""
            } else {
                "الصلاة القادمة: $name $time"
            },
        )
    }
}
