package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.join
import app.hamishalmushaf.quran.widgets.HamishWidgetData.labelled
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text

/**
 * ستة من الودجتات السبعة المعتمدة بمقاسات داوم ٢×٢ و٤×٢
 * و٤×٤: مواقيت، ورد/حضور، ذكر/سبحة، تلاوة سريعة، آية
 * اليوم، قبلة/تاريخ، والسابع رمضان في RamadanWidget.kt.
 * المحتوى لكل مقاس يطابق قسم الودجتات في الإعدادات، والبيانات من
 * SharedPreferences باسم `hamish_widgets` (العقد في
 * [HamishWidgetData])، والنقر يفتح باب كل ودجت في التطبيق.
 */

/** مواقيت الصلاة — يفتح باب المواقيت والقبلة (`prayer`). */
class PrayerWidgetProvider : HamishWidgetProvider() {
    override val section = "prayer"
    override val requestCode = 4101

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val next = join(
            text(prefs, "prayer_next_name"),
            text(prefs, "prayer_next_time"),
        )
        if (next.isBlank()) return fallback(context, "مواقيت الصلاة")
        val remaining = text(prefs, "prayer_next_remaining_label")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = next,
                secondary = remaining.ifBlank { openAppLine(context) },
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = next,
                secondary = join(text(prefs, "prayer_city"), remaining),
                tertiary = join(
                    labelled("بعدها", text(prefs, "prayer_after_name")),
                    text(prefs, "prayer_after_time"),
                ),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = join(next, remaining),
                secondary = join(
                    labelled("الفجر", text(prefs, "prayer_fajr")),
                    labelled("الشروق", text(prefs, "prayer_sunrise")),
                    labelled("الظهر", text(prefs, "prayer_dhuhr")),
                ),
                tertiary = join(
                    labelled("العصر", text(prefs, "prayer_asr")),
                    labelled("المغرب", text(prefs, "prayer_maghrib")),
                    labelled("العشاء", text(prefs, "prayer_isha")),
                ),
                footer = join(
                    text(prefs, "prayer_city"),
                    text(prefs, "prayer_date_label"),
                ),
            )
        }
    }
}

/** ورد وحضور — يفتح باب المصحف عند آخر موضع (`mushaf`). */
class WirdWidgetProvider : HamishWidgetProvider() {
    override val section = "mushaf"
    override val requestCode = 4102

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_wird_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_wird_medium
        HamishWidgetSize.LARGE -> R.layout.widget_wird_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val presence = text(prefs, "wird_presence_label")
        if (presence.isBlank()) return fallback(context, "ورد وحضور")
        val done = text(prefs, "wird_done_label").ifBlank {
            if (prefs.getBoolean("wird_done_today", false)) {
                "أتممت ورد اليوم"
            } else {
                "أتممت ورد اليوم؟"
            }
        }
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = presence,
                secondary = done,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = presence,
                secondary = text(prefs, "wird_today_label"),
                tertiary = text(prefs, "wird_last_position_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = presence,
                secondary = text(prefs, "wird_today_label"),
                tertiary = text(prefs, "wird_last_position_label"),
                footer = done,
            )
        }
    }
}

/** ذكر اليوم والسبحة — يفتح باب الأذكار وسبحته (`adhkar`). */
class DhikrWidgetProvider : HamishWidgetProvider() {
    override val section = "adhkar"
    override val requestCode = 4103

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_dhikr_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_dhikr_medium
        HamishWidgetSize.LARGE -> R.layout.widget_dhikr_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val dhikr = text(prefs, "dhikr_text")
        if (dhikr.isBlank()) return fallback(context, "ذكر اليوم")
        val count = text(prefs, "dhikr_count_label").ifBlank {
            if (prefs.contains("dhikr_count")) {
                prefs.getInt("dhikr_count", 0).toString()
            } else {
                ""
            }
        }
        val goal = text(prefs, "dhikr_goal_label").ifBlank {
            if (prefs.contains("dhikr_goal")) {
                "من ${prefs.getInt("dhikr_goal", 0)}"
            } else {
                ""
            }
        }
        val progress = join(count, goal)
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress.ifBlank { openAppLine(context) },
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress,
                tertiary = text(prefs, "dhikr_period_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress,
                tertiary = text(prefs, "dhikr_period_text"),
                footer = text(prefs, "dhikr_period_label"),
            )
        }
    }
}

/** تلاوة سريعة — يفتح باب القراء والتلاوة (`reciters`). */
class RecitationWidgetProvider : HamishWidgetProvider() {
    override val section = "reciters"
    override val requestCode = 4104

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_recitation_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_recitation_medium
        HamishWidgetSize.LARGE -> R.layout.widget_recitation_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val surah = text(prefs, "recitation_surah_label")
        if (surah.isBlank()) return fallback(context, "تلاوة سريعة")
        val reciter = text(prefs, "recitation_reciter_label")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = surah,
                secondary = reciter,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = surah,
                secondary = reciter,
                tertiary = text(prefs, "recitation_status_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = text(prefs, "recitation_favorites_label")
                    .ifBlank { surah },
                secondary = reciter,
                tertiary = text(prefs, "recitation_last_label"),
                footer = text(prefs, "recitation_status_label"),
            )
        }
    }
}

/** آية اليوم — يفتح موضع الآية في المصحف (`ayah`). */
class AyahWidgetProvider : HamishWidgetProvider() {
    override val section = "ayah"
    override val requestCode = 4105

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_ayah_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_ayah_medium
        HamishWidgetSize.LARGE -> R.layout.widget_ayah_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val ayah = text(prefs, "ayah_text")
        if (ayah.isBlank()) return fallback(context, "آية اليوم")
        val ref = text(prefs, "ayah_ref_label")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
                tertiary = text(prefs, "ayah_explanation_label"),
            )
        }
    }
}

/** قبلة وموعد — يفتح باب المواقيت والقبلة (`qibla`). */
class QiblaWidgetProvider : HamishWidgetProvider() {
    override val section = "qibla"
    override val requestCode = 4106

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_qibla_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_qibla_medium
        HamishWidgetSize.LARGE -> R.layout.widget_qibla_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val degrees = text(prefs, "qibla_degrees_label")
        if (degrees.isBlank()) return fallback(context, "قبلة وموعد")
        val city = text(prefs, "qibla_city")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = degrees,
                secondary = city,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = degrees,
                secondary = city,
                tertiary = text(prefs, "qibla_friday_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = degrees,
                secondary = join(city, text(prefs, "qibla_distance_label")),
                tertiary = text(prefs, "qibla_friday_label"),
                footer = join(
                    text(prefs, "qibla_hijri_label"),
                    text(prefs, "qibla_gregorian_label"),
                ),
            )
        }
    }
}
