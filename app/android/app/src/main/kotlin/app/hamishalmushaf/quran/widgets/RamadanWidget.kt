package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.widgets.HamishWidgetData.join
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text
import java.util.Calendar

/**
 * ودجت رمضان السابع بمقاسات داوم ٢×٢ و٤×٢ و٤×٤ وهوية الهامش
 * الحي، يفتح باب اليوم وبطاقة وضع رمضان (`ramadan`).
 *
 * صدق التحديث: يوم رمضان يحسب هنا عند كل تحديث
 * بالتقويم الهجري الحسابي الجدولي نفسه في Dart
 * (core/calendar/hijri_date.dart) فيتجدد عند منتصف الليل
 * ولو لم يفتح التطبيق، وإفطار وإمساك ثلاثة أيام يعيد
 * حسابهما أصلياً HamishWidgetNativeData عند كل تحديث من
 * إحداثيات المدينة المحفوظة فلا تنفد أيامهما أبداً،
 * والمتبقي يعاد حسابه عند كل تحديث من لحظات epoch تلك،
 * بلا عدّ ثوانٍ حيّ. إن لم تعرف مدينة بعد ونفدت أيام
 * مكتوبة قديمة، عرض الودجت يوم رمضان ودعا لفتح التطبيق
 * بدل موعد قديم مخترع. الحساب
 * الجدولي قد يختلف عن رؤية الهلال أو إعلان البلد بيوم،
 * وإعلان البلد هو المعتمد في الصيام.
 */
class RamadanWidgetProvider : HamishWidgetProvider() {
    override val section = "ramadan"
    override val requestCode = 4107

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_ramadan_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_ramadan_medium
        HamishWidgetSize.LARGE -> R.layout.widget_ramadan_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val nowMillis = System.currentTimeMillis()
        val hijri = RamadanWidgetCalendar.today()
        val trial = HamishWidgetData.bool(prefs, "ramadan_trial", false)
        val headline = headline(hijri, trial)
        val events = events(prefs)
        val next = events.firstOrNull { it.atMillis > nowMillis }
        if (next == null) {
            // لا موعد قادم محفوظ: يوم رمضان صادق من الحساب،
            // والموعد يحتاج فتح التطبيق مرة لتجديد أيامه.
            return HamishWidgetLines(
                primary = headline,
                secondary = openAppLine(context),
            )
        }
        val remaining = remainingLabel(next.atMillis - nowMillis)
        val nextLine = "${next.nameAr} ${next.timeLabel} · بعد $remaining"
        val other = events.firstOrNull {
            it.atMillis > nowMillis && it.nameAr != next.nameAr
        }
        val city = text(prefs, "ramadan_city")
        val tomorrow = join(
            text(prefs, "ramadan_imsak_1_time_label")
                .takeIf { it.isNotBlank() }
                ?.let { "إمساك الغد $it" }.orEmpty(),
            text(prefs, "ramadan_iftar_1_time_label")
                .takeIf { it.isNotBlank() }
                ?.let { "إفطار الغد $it" }.orEmpty(),
        )
        return HamishWidgetLines(
            primary = headline,
            secondary = nextLine,
            tertiary = join(
                events.firstOrNull {
                    it.nameAr == "الإفطار" && it.atMillis > nowMillis
                }?.let { "الإفطار ${it.timeLabel}" }.orEmpty(),
                events.firstOrNull {
                    it.nameAr == "الإمساك" && it.atMillis > nowMillis
                }?.let { "الإمساك ${it.timeLabel}" }.orEmpty(),
                other?.let { "ثم ${it.nameAr}" }.orEmpty(),
            ),
            footer = join(
                hijriLabel(hijri),
                city,
                "يتحدث وحده عند الإفطار والإمساك",
            ),
            actionLabel = "باب رمضان",
            dense1 = tomorrow,
            dense2 = if (hijri.month == 9) {
                "جزء اليوم ${arabicDigits(hijri.day)} من ٣٠"
            } else {
                headline
            },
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
        // تقدم الوقت بين آخر موعد مضى والموعد القادم،
        // من لحظات الإفطار والإمساك المحسوبة أصلياً.
        val nowMillis = System.currentTimeMillis()
        val events = events(prefs)
        val next = events.firstOrNull { it.atMillis > nowMillis }
        val previous = events.lastOrNull { it.atMillis <= nowMillis }
        val percent = if (
            next != null && previous != null &&
            next.atMillis > previous.atMillis
        ) {
            ((nowMillis - previous.atMillis) * 100L /
                (next.atMillis - previous.atMillis))
                .toInt().coerceIn(0, 100)
        } else {
            null
        }
        views.setProgressBar(
            R.id.widget_progress,
            100,
            percent ?: 0,
            false,
        )
        views.setViewVisibility(
            R.id.widget_progress,
            if (percent == null) View.GONE else View.VISIBLE,
        )
    }

    private data class RamadanEvent(
        val nameAr: String,
        val atMillis: Long,
        val timeLabel: String,
    )

    /** إفطار وإمساك ثلاثة أيام كتبها التطبيق، مرتبة باللحظة. */
    private fun events(prefs: SharedPreferences): List<RamadanEvent> {
        val result = mutableListOf<RamadanEvent>()
        for (offset in 0..2) {
            val iftarAt = HamishWidgetData.long(prefs, "ramadan_iftar_${offset}_at_epoch_millis", 0L)
            val iftarLabel = text(prefs, "ramadan_iftar_${offset}_time_label")
            if (iftarAt > 0L && iftarLabel.isNotBlank()) {
                result += RamadanEvent("الإفطار", iftarAt, iftarLabel)
            }
            val imsakAt = HamishWidgetData.long(prefs, "ramadan_imsak_${offset}_at_epoch_millis", 0L)
            val imsakLabel = text(prefs, "ramadan_imsak_${offset}_time_label")
            if (imsakAt > 0L && imsakLabel.isNotBlank()) {
                result += RamadanEvent("الإمساك", imsakAt, imsakLabel)
            }
        }
        return result.sortedBy { it.atMillis }
    }

    private fun headline(hijri: HijriDay, trial: Boolean): String {
        if (hijri.month == 9) {
            val base = "اليوم ${arabicDigits(hijri.day)} من رمضان"
            return if (hijri.day >= 21) "$base · العشر الأواخر" else base
        }
        if (trial) {
            return "وضع رمضان · تجربة"
        }
        val days = RamadanWidgetCalendar.daysUntilRamadan(hijri)
        return "رمضان ${countdownLabel(days)}"
    }

    private fun hijriLabel(hijri: HijriDay): String =
        "${arabicDigits(hijri.day)} ${MONTH_NAMES[hijri.month - 1]} " +
            "${arabicDigits(hijri.year)}هـ"

    private fun countdownLabel(days: Int): String = when {
        days <= 0 -> "اليوم"
        days == 1 -> "غداً"
        days == 2 -> "بعد يومين"
        days <= 10 -> "بعد ${arabicDigits(days)} أيام"
        else -> "بعد ${arabicDigits(days)} يوماً"
    }

    /** صياغة المتبقي كما في formatRemainingAr في Dart. */
    private fun remainingLabel(millis: Long): String {
        val totalMinutes = (millis / 60_000L).toInt()
        if (totalMinutes < 1) return "أقل من دقيقة"
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        fun hourPart(): String = when {
            hours == 1 -> "ساعة"
            hours == 2 -> "ساعتان"
            hours <= 10 -> "${arabicDigits(hours)} ساعات"
            else -> "${arabicDigits(hours)} ساعة"
        }
        fun minutePart(): String = when {
            minutes == 1 -> "دقيقة"
            minutes == 2 -> "دقيقتان"
            minutes <= 10 -> "${arabicDigits(minutes)} دقائق"
            else -> "${arabicDigits(minutes)} دقيقة"
        }
        return when {
            hours == 0 -> minutePart()
            minutes == 0 -> hourPart()
            else -> "${hourPart()} و${minutePart()}"
        }
    }

    private companion object {
        val MONTH_NAMES = listOf(
            "محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى",
            "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال",
            "ذو القعدة", "ذو الحجة",
        )
    }
}

/** تاريخ هجري حسابي واحد كما في HijriDate في Dart. */
data class HijriDay(val year: Int, val month: Int, val day: Int)

/**
 * التقويم الهجري الحسابي الجدولي المدني نفسه في Dart:
 * بداية ١ محرم ١ هـ عند رقم اليوم اليولياني 1948440،
 * شهور تتناوب ٣٠ و٢٩، ودورة ٣٠ سنة طولها 10631 يوماً.
 * منقول حرفياً بصيغه حتى لا يختلف يوم الودجت عن يوم
 * التطبيق، وكلاهما حساب لا رؤية هلال.
 */
object RamadanWidgetCalendar {
    private const val EPOCH_JDN = 1948440
    private const val CYCLE_DAYS = 10631

    fun today(): HijriDay {
        val calendar = Calendar.getInstance()
        return fromGregorian(
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
        )
    }

    fun fromGregorian(year: Int, month: Int, day: Int): HijriDay =
        fromJulianDayNumber(gregorianToJulianDayNumber(year, month, day))

    /** أيام حتى غرّة رمضان القادم؛ صفر داخل الشهر. */
    fun daysUntilRamadan(hijri: HijriDay): Int {
        if (hijri.month == 9) return 0
        val year = if (hijri.month < 9) hijri.year else hijri.year + 1
        return julianDayNumber(year, 9, 1) -
            julianDayNumber(hijri.year, hijri.month, hijri.day)
    }

    private fun julianDayNumber(year: Int, month: Int, day: Int): Int {
        val leapDays = (3 + 11 * year) / 30
        val monthDays = (59 * (month - 1) + 1) / 2
        return EPOCH_JDN - 1 + (year - 1) * 354 + leapDays + monthDays + day
    }

    private fun fromJulianDayNumber(jdn: Int): HijriDay {
        var year = (30 * (jdn - EPOCH_JDN)) / CYCLE_DAYS + 1
        while (julianDayNumber(year + 1, 1, 1) <= jdn) year++
        while (julianDayNumber(year, 1, 1) > jdn) year--
        var month = 1
        while (month < 12 && julianDayNumber(year, month + 1, 1) <= jdn) {
            month++
        }
        val day = jdn - julianDayNumber(year, month, 1) + 1
        return HijriDay(year, month, day)
    }

    private fun gregorianToJulianDayNumber(
        year: Int,
        month: Int,
        day: Int,
    ): Int {
        val a = (14 - month) / 12
        val y = year + 4800 - a
        val m = month + 12 * a - 3
        return day +
            (153 * m + 2) / 5 +
            365 * y +
            y / 4 -
            y / 100 +
            y / 400 -
            32045
    }
}

/** أرقام عربية مشرقية كما في بقية التطبيق. */
internal fun arabicDigits(value: Int): String {
    val digits = listOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')
    return value.toString().map { ch ->
        if (ch.isDigit()) digits[ch - '0'] else ch
    }.joinToString("")
}
