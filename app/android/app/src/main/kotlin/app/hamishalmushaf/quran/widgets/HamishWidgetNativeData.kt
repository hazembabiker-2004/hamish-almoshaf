package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences
import java.util.Calendar
import java.util.TimeZone
import kotlin.math.abs
import kotlin.math.roundToInt
import org.json.JSONObject

/**
 * إعادة حساب بيانات الودجتات أصلياً بلا فتح التطبيق وبلا
 * واجهته: ينادى عند كل تحديث ودجت (دوري النظام، منبه
 * الجدولة، إقلاع الجهاز، تغيير الساعة) فيكتب القيم الجاهزة
 * للعرض في عقد [HamishWidgetData] نفسه قبل رسم القصاصات.
 *
 * مصادر الحساب، بلا اختراع بيانات:
 * - المواقيت والقبلة ورمضان (إفطار/إمساك): من إحداثيات
 *   المدينة المحفوظة وطريقة الحساب وعامل العصر. تقرأ أولاً
 *   من اختيار المواقيت المحفوظ نفسه الذي تقرؤه شاشة
 *   المواقيت (`FlutterSharedPreferences` بمفاتيح
 *   `hamish_prayer_*` في prayer_choice.dart) مع أصل المدن
 *   `assets/data/cities.json` داخل الحزمة، فتعمل الودجتات
 *   حتى قبل أول فتح بعد التحديث؛ ثم بذرة يكتبها Dart في عقد
 *   الودجتات (`widget_latitude_e6` وأخواتها)؛ وعند غياب أي
 *   اختيار محفوظ الخرطوم والمصرية ومثل العصر، وهو افتراض
 *   شاشة المواقيت نفسه في Dart لا افتراض جديد هنا.
 * - ذكر الفترة: من أصل `assets/data/adhkar.json` داخل
 *   الحزمة بدورة الأيام نفسها في Dart، وعدّ السبحة يصفّر
 *   عند تبدل الفترة أو اليوم وحده.
 * - آية اليوم: من دورة الآيات الاثنتي عشرة التي يكتبها
 *   Dart بذرة (`ayah_rotation_*`) لأن نص المصحف في قاعدة
 *   بذرته المضغوطة لا يقرأ هنا؛ بلا بذرة تبقى آخر آية
 *   مكتوبة كما هي بصدق حتى يفتح التطبيق مرة.
 * - الورد والحضور: من بذرة الهدف وأيام الحضور التي يكتبها
 *   Dart؛ عند تبدل اليوم يعود إنجاز اليوم صفراً (إنجاز
 *   الورد لا يسجل إلا داخل التطبيق) ويخرج من نافذة
 *   الحضور ما مرّ عليه أكثر من ٢٨ يوماً.
 * - التلاوة: المشغل الخلفي مصدرها؛ إن كانت تعمل تقدّم
 *   موضعها المعروض بمقدار ما مرّ منذ آخر نشر للمشغل،
 *   مقيداً بمدتها، فلا يجمد شريط التقدم بين نشراته.
 *
 * يعيد لحظة الحدّ القادم (الصلاة القادمة أو منتصف ليل
 * الجهاز أو ظهره لتبدل الذكر أو منتصف ليل المدينة) لتسلّح
 * [WidgetUpdateScheduler] منبهها. الحساب كله محلي رخيص:
 * لا شبكة ولا خدمة ولا إيقاظ إلا منبه الحدّ نفسه.
 */
object HamishWidgetNativeData {

    /** نتيجة إعادة الحساب: لحظة الحدّ القادم أو null. */
    data class Result(val nextBoundaryEpochMillis: Long?)

    private data class Choice(
        val cityName: String,
        val latitude: Double,
        val longitude: Double,
        val utcOffsetMinutes: Int,
        val method: WidgetPrayerCalculator.Method,
        val asrFactor: Int,
    )

    private data class AssetCity(
        val nameAr: String,
        val countryAr: String,
        val latitude: Double,
        val longitude: Double,
        val utcOffsetMinutes: Int,
    )

    private data class DhikrEntry(val text: String, val repeat: Int)

    private var cachedCities: List<AssetCity>? = null
    private var cachedMorning: List<DhikrEntry>? = null
    private var cachedEvening: List<DhikrEntry>? = null

    // تحديث الودجتات السبعة يمر هنا سبع مرات متتالية؛ إعادة
    // الحساب مرة واحدة في الربع ثانية تكفيها كلها.
    private var lastRefreshAtMillis: Long = 0L
    private var lastResult: Result = Result(null)

    @Synchronized
    fun refresh(
        context: Context,
        nowMillis: Long = System.currentTimeMillis(),
    ): Result {
        if (nowMillis - lastRefreshAtMillis in 0 until DEDUPE_MILLIS) {
            return lastResult
        }
        val prefs = HamishWidgetData.prefs(context)
        val editor = PrefsWriter(prefs)
        // كل قسم معزول: تعذر مصدر أو قيمة غريبة في قسم
        // لا يقتل بقية الودجتات ولا منبه الحدّ التالي،
        // فتبقى السلسلة حية وتعيد المحاولة في التحديث
        // القادم بدل تجميد كل شيء حتى فتح التطبيق.
        val choice = try {
            resolveChoice(context, prefs)
        } catch (_: Throwable) {
            null
        }
        var nextPrayerAt: Long? = null
        if (choice != null) {
            try {
                seedChoice(editor, choice)
                nextPrayerAt = writePrayerQiblaRamadan(
                    editor,
                    choice,
                    nowMillis,
                )
            } catch (_: Throwable) {
                nextPrayerAt = HamishWidgetData.long(
                    prefs, "prayer_next_at_epoch_millis", 0L,
                ).takeIf { it > nowMillis }
            }
        }
        for (section in listOf<() -> Unit>(
            { writeDhikr(context, editor, nowMillis) },
            { writeAyah(editor, prefs, nowMillis) },
            { writeWird(editor, prefs, nowMillis) },
            { writeRecitationProgress(editor, prefs, nowMillis) },
        )) {
            try {
                section()
            } catch (_: Throwable) {
                // قسم واحد تعذر؛ البقية والجدولة تكمل.
            }
        }
        try {
            editor.applyIfChanged()
        } catch (_: Throwable) {
            // كتابة تعذرت لا تقتل الرسم ولا الجدولة.
        }
        val boundary = listOfNotNull(
            nextPrayerAt,
            nextDeviceMidnight(nowMillis),
            nextDeviceNoon(nowMillis),
            choice?.let { nextCityMidnight(it, nowMillis) },
        ).filter { it > nowMillis }.minOrNull()
        lastRefreshAtMillis = nowMillis
        lastResult = Result(boundary)
        return lastResult
    }

    // ---- اختيار المدينة المحفوظ ----

    private fun resolveChoice(
        context: Context,
        prefs: SharedPreferences,
    ): Choice? {
        val seed = seedChoice(prefs)
        val flutter = flutterChoice(context)
        if (flutter != null) {
            val city = assetCities(context).firstOrNull {
                "${it.nameAr}|${it.countryAr}" == flutter.first
            }
            if (city != null) {
                return Choice(
                    cityName = city.nameAr,
                    latitude = city.latitude,
                    longitude = city.longitude,
                    utcOffsetMinutes = city.utcOffsetMinutes,
                    method = flutter.second
                        ?: seed?.method
                        ?: WidgetPrayerCalculator.Method.egyptian,
                    asrFactor = flutter.third ?: seed?.asrFactor ?: 1,
                )
            }
            // مدينة محفوظة لا نعرف إحداثياتها في الأصل: بذرة
            // Dart إن وجدت، ولا نخترع إحداثيات.
            return seed
        }
        if (seed != null) return seed
        // لا اختيار محفوظ أصلاً: افتراض شاشة المواقيت نفسه.
        val khartoum = assetCities(context)
            .firstOrNull { it.nameAr.contains("الخرطوم") }
            ?: return null
        return Choice(
            cityName = khartoum.nameAr,
            latitude = khartoum.latitude,
            longitude = khartoum.longitude,
            utcOffsetMinutes = khartoum.utcOffsetMinutes,
            method = WidgetPrayerCalculator.Method.egyptian,
            asrFactor = 1,
        )
    }

    /**
     * اختيار المواقيت كما حفظته شاشة المواقيت في Dart:
     * `shared_preferences` يخزن في ملف FlutterSharedPreferences
     * بمقدمة `flutter.`، والعدد الصحيح عنده Long فيقرأ Number.
     * غياب الملف أو تغيّر صيغته يعيد null فتعمل البذرة.
     */
    private fun flutterChoice(
        context: Context,
    ): Triple<String, WidgetPrayerCalculator.Method?, Int?>? {
        return try {
            val flutterPrefs = context.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            val all = flutterPrefs.all
            val city = all["flutter.hamish_prayer_city"] as? String
                ?: return null
            if (city.isBlank()) return null
            val methodName =
                all["flutter.hamish_prayer_method"] as? String
            val method = WidgetPrayerCalculator.Method.entries
                .firstOrNull { it.name == methodName }
            val asr = (all["flutter.hamish_prayer_asr_factor"] as? Number)
                ?.toInt()?.takeIf { it == 1 || it == 2 }
            Triple(city, method, asr)
        } catch (_: Throwable) {
            null
        }
    }

    private fun seedChoice(prefs: SharedPreferences): Choice? {
        if (!prefs.contains("widget_latitude_e6") ||
            !prefs.contains("widget_longitude_e6") ||
            !prefs.contains("widget_utc_offset_minutes")
        ) {
            return null
        }
        val latitude = HamishWidgetData.int(prefs, "widget_latitude_e6", 0) / 1_000_000.0
        val longitude =
            HamishWidgetData.int(prefs, "widget_longitude_e6", 0) / 1_000_000.0
        val offset = HamishWidgetData.int(prefs, "widget_utc_offset_minutes", 0)
        if (latitude !in -90.0..90.0 ||
            longitude !in -180.0..180.0 ||
            offset !in -12 * 60..14 * 60
        ) {
            return null
        }
        val cityName = HamishWidgetData.text(prefs, "widget_city_name")
            .ifBlank { HamishWidgetData.text(prefs, "prayer_city") }
        if (cityName.isBlank()) return null
        return Choice(
            cityName = cityName,
            latitude = latitude,
            longitude = longitude,
            utcOffsetMinutes = offset,
            method = WidgetPrayerCalculator.Method.fromStoredName(
                HamishWidgetData.text(prefs, "widget_method")
                    .ifBlank { null },
            ),
            asrFactor =
                if (HamishWidgetData.int(prefs, "widget_asr_factor", 1) == 2) 2 else 1,
        )
    }

    /** تثبيت البذرة من الاختيار المحسوب لتعمل ولو تعذر الأصل لاحقاً. */
    private fun seedChoice(editor: PrefsWriter, choice: Choice) {
        editor.putString("widget_city_name", choice.cityName)
        editor.putInt(
            "widget_latitude_e6",
            (choice.latitude * 1_000_000).roundToInt(),
        )
        editor.putInt(
            "widget_longitude_e6",
            (choice.longitude * 1_000_000).roundToInt(),
        )
        editor.putInt("widget_utc_offset_minutes", choice.utcOffsetMinutes)
        editor.putString("widget_method", choice.method.name)
        editor.putInt("widget_asr_factor", choice.asrFactor)
    }

    private fun assetCities(context: Context): List<AssetCity> {
        cachedCities?.let { return it }
        val parsed = try {
            val text = readFlutterAsset(context, "assets/data/cities.json")
            val array = JSONObject(text).getJSONArray("cities")
            List(array.length()) { index ->
                val city = array.getJSONObject(index)
                AssetCity(
                    nameAr = city.getString("nameAr"),
                    countryAr = city.getString("countryAr"),
                    latitude = city.getDouble("lat"),
                    longitude = city.getDouble("lng"),
                    utcOffsetMinutes =
                        (city.getDouble("utcOffset") * 60).roundToInt(),
                )
            }
        } catch (_: Throwable) {
            emptyList()
        }
        // لا نخزن الفشل: أصل تعذر مرة قد يقرأ في التحديث التالي.
        if (parsed.isNotEmpty()) cachedCities = parsed
        return parsed
    }

    private fun readFlutterAsset(context: Context, path: String): String {
        // أصول Flutter داخل الحزمة تحت flutter_assets/ كما في
        // ReciterArtwork، والمسار المجرد احتياط لبناء مختلف.
        for (candidate in listOf("flutter_assets/$path", path)) {
            try {
                return context.assets.open(candidate)
                    .bufferedReader(Charsets.UTF_8)
                    .use { it.readText() }
            } catch (_: Throwable) {
                // جرّب المرشح التالي.
            }
        }
        throw IllegalStateException("أصل غير مقروء: $path")
    }

    // ---- المواقيت والقبلة ورمضان ----

    /** يكتب الثلاثة ويعيد لحظة الصلاة القادمة. */
    private fun writePrayerQiblaRamadan(
        editor: PrefsWriter,
        choice: Choice,
        nowMillis: Long,
    ): Long {
        val today = cityDate(choice, nowMillis)
        // يوم قبل اليوم أيضاً: الصلاة السابقة لعشاء
        // أمس إن كانت القادمة فجر اليوم، لنسبة تقدم
        // صادقة بين الصلاتين في الودجتات الكثيفة.
        val days = (-1..2).map { offset ->
            val date = addDays(today, offset)
            date to WidgetPrayerCalculator.compute(
                year = date.year,
                month = date.month,
                day = date.day,
                latitude = choice.latitude,
                longitude = choice.longitude,
                utcOffsetHours = choice.utcOffsetMinutes / 60.0,
                method = choice.method,
                asrFactor = choice.asrFactor,
            )
        }
        fun epoch(date: Ymd, seconds: Long): Long =
            cityMidnightEpoch(choice, date) + seconds * 1000L

        val prayers = days.flatMap { (date, times) ->
            listOf(
                Triple("الفجر", date, times.fajrSeconds),
                Triple("الظهر", date, times.dhuhrSeconds),
                Triple("العصر", date, times.asrSeconds),
                Triple("المغرب", date, times.maghribSeconds),
                Triple("العشاء", date, times.ishaSeconds),
            )
        }.map { (name, date, seconds) ->
            Triple(name, epoch(date, seconds), seconds)
        }
        val nextIndex = prayers.indexOfFirst { it.second > nowMillis }
            .takeIf { it >= 0 } ?: prayers.lastIndex
        val next = prayers[nextIndex]
        val after = prayers.getOrNull(nextIndex + 1)

        val todayTimes = days[1].second
        editor.putString("prayer_city", choice.cityName)
        editor.putString("prayer_date_label", gregorianLabel(today))
        editor.putString("prayer_next_name", next.first)
        editor.putString("prayer_next_time", clockLabel(next.third))
        editor.putLong("prayer_next_at_epoch_millis", next.second)
        editor.putString(
            "prayer_next_remaining_label",
            remainingLabel(next.second - nowMillis),
        )
        if (after != null) {
            editor.putString("prayer_after_name", after.first)
            editor.putString("prayer_after_time", clockLabel(after.third))
        }
        val previous = prayers.getOrNull(nextIndex - 1)
        if (previous != null) {
            editor.putString("prayer_previous_name", previous.first)
            editor.putLong(
                "prayer_previous_at_epoch_millis",
                previous.second,
            )
        }
        editor.putString("prayer_fajr", clockLabel(todayTimes.fajrSeconds))
        editor.putString(
            "prayer_sunrise",
            clockLabel(todayTimes.sunriseSeconds),
        )
        editor.putString("prayer_dhuhr", clockLabel(todayTimes.dhuhrSeconds))
        editor.putString("prayer_asr", clockLabel(todayTimes.asrSeconds))
        editor.putString(
            "prayer_maghrib",
            clockLabel(todayTimes.maghribSeconds),
        )
        editor.putString("prayer_isha", clockLabel(todayTimes.ishaSeconds))

        val bearing = WidgetPrayerCalculator.qiblaBearing(
            choice.latitude,
            choice.longitude,
        )
        val distanceKm = WidgetPrayerCalculator.qiblaDistanceKm(
            choice.latitude,
            choice.longitude,
        )
        editor.putInt("qibla_degrees_value", bearing.roundToInt())
        editor.putString(
            "qibla_degrees_label",
            "القبلة ${arabicDigits(bearing.roundToInt())}° من الشمال",
        )
        editor.putString("qibla_city", choice.cityName)
        editor.putString(
            "qibla_distance_label",
            "إلى الكعبة ${arabicDigits(distanceKm.roundToInt())} كم",
        )
        val deviceToday = deviceDate(nowMillis)
        editor.putString("qibla_friday_label", fridayLabel(deviceToday))
        editor.putString(
            "qibla_gregorian_label",
            gregorianLabel(deviceToday),
        )
        val hijri = RamadanWidgetCalendar.fromGregorian(
            deviceToday.year,
            deviceToday.month,
            deviceToday.day,
        )
        editor.putString(
            "qibla_hijri_label",
            "${arabicDigits(hijri.day)} " +
                "${HIJRI_MONTHS[hijri.month - 1]} " +
                "${arabicDigits(hijri.year)}هـ",
        )

        // رمضان: الإفطار مغرب المدينة والإمساك فجرها، ثلاثة
        // أيام من اليوم على ساعة المدينة، وتتجدد عند كل
        // تحديث فلا تنفد أبداً ما دامت المدينة معروفة.
        // ramadan_trial حالة مستخدم لا تمس هنا.
        editor.putString("ramadan_city", choice.cityName)
        days.drop(1).forEachIndexed { offset, (date, times) ->
            editor.putLong(
                "ramadan_iftar_${offset}_at_epoch_millis",
                epoch(date, times.maghribSeconds),
            )
            editor.putString(
                "ramadan_iftar_${offset}_time_label",
                clockLabel(times.maghribSeconds),
            )
            editor.putLong(
                "ramadan_imsak_${offset}_at_epoch_millis",
                epoch(date, times.fajrSeconds),
            )
            editor.putString(
                "ramadan_imsak_${offset}_time_label",
                clockLabel(times.fajrSeconds),
            )
        }
        return next.second
    }

    // ---- ذكر الفترة من الأصل ----

    private fun writeDhikr(
        context: Context,
        editor: PrefsWriter,
        nowMillis: Long,
    ) {
        val calendar = Calendar.getInstance()
            .apply { timeInMillis = nowMillis }
        val morning = calendar.get(Calendar.HOUR_OF_DAY) < 12
        val list = dhikrList(context, morning)
        if (list.isEmpty()) return
        val today = deviceDate(nowMillis)
        val days = daysSince2026(today)
        // دورة Dart نفسها: list[days.abs() % length].
        val dhikr = list[abs(days) % list.size]
        val dayKey = "${today.year}-${today.month}-${today.day}-" +
            if (morning) "morning" else "evening"
        val previousKey = editor.currentString("dhikr_day_key")
        editor.putString("dhikr_text", dhikr.text)
        editor.putString("dhikr_day_key", dayKey)
        editor.putInt("dhikr_goal", dhikr.repeat)
        editor.putString(
            "dhikr_goal_label",
            "من ${arabicDigits(dhikr.repeat)}",
        )
        editor.putString(
            "dhikr_period_label",
            if (morning) "صباحاً" else "مساءً",
        )
        editor.putString(
            "dhikr_period_text",
            if (morning) "من أذكار الصباح" else "من أذكار المساء",
        )
        if (previousKey != dayKey) {
            // فترة أو يوم جديد: ذكر جديد وعدّ يبدأ من صفر.
            editor.putInt("dhikr_count", 0)
            editor.putString("dhikr_count_label", "٠")
            editor.putString("dhikr_count_day_key", dayKey)
        }
    }

    private fun dhikrList(
        context: Context,
        morning: Boolean,
    ): List<DhikrEntry> {
        val cached = if (morning) cachedMorning else cachedEvening
        if (cached != null) return cached
        val parsed = try {
            val text = readFlutterAsset(context, "assets/data/adhkar.json")
            val array = JSONObject(text).getJSONArray("adhkar")
            val wanted = if (morning) "morning" else "evening"
            buildList {
                for (index in 0 until array.length()) {
                    val item = array.getJSONObject(index)
                    if (item.optString("category") == wanted) {
                        add(
                            DhikrEntry(
                                text = item.getString("text"),
                                repeat = item.getInt("repeat"),
                            ),
                        )
                    }
                }
            }
        } catch (_: Throwable) {
            emptyList()
        }
        if (parsed.isNotEmpty()) {
            if (morning) cachedMorning = parsed else cachedEvening = parsed
        }
        return parsed
    }

    // ---- آية اليوم من بذرة الدورة ----

    private fun writeAyah(
        editor: PrefsWriter,
        prefs: SharedPreferences,
        nowMillis: Long,
    ) {
        val count = HamishWidgetData.int(prefs, "ayah_rotation_count", 0)
        if (count <= 0) return
        val days = daysSince2026(deviceDate(nowMillis))
        val index = ((days % count) + count) % count
        val text = HamishWidgetData.text(
            prefs,
            "ayah_rotation_${index}_text",
        )
        val ref = HamishWidgetData.text(
            prefs,
            "ayah_rotation_${index}_ref",
        )
        if (text.isBlank()) return
        editor.putString("ayah_text", text)
        if (ref.isNotBlank()) editor.putString("ayah_ref_label", ref)
    }

    // ---- الورد والحضور من البذرة ----

    private fun writeWird(
        editor: PrefsWriter,
        prefs: SharedPreferences,
        nowMillis: Long,
    ) {
        if (!prefs.contains("wird_goal_count")) return
        val goal = HamishWidgetData.int(prefs, "wird_goal_count", 0)
        if (goal <= 0) return
        val unit = HamishWidgetData.text(prefs, "wird_unit_label")
            .ifBlank { "آية" }
        val today = deviceDate(nowMillis)
        val todayKey = dayKey(today)
        val stateDay = HamishWidgetData.text(prefs, "wird_state_day_key")
        // إنجاز يوم آخر لا يحمل إلى اليوم: الورد يسجل داخل
        // التطبيق وحده، فبلا فتح اليوم إنجازه صفر بصدق.
        val done = if (stateDay == todayKey) {
            HamishWidgetData.int(prefs, "wird_done_count", 0).coerceAtLeast(0)
        } else {
            0
        }
        val windowStart = dayKey(addDays(today, -27))
        val presence = HamishWidgetData
            .text(prefs, "wird_presence_day_keys")
            .split(",")
            .map { it.trim() }
            .count { it in windowStart..todayKey }
        editor.putString(
            "wird_presence_label",
            "حضرت ${arabicDigits(presence)} من ٢٨ يوماً",
        )
        editor.putString(
            "wird_today_label",
            "ورد اليوم: ${arabicDigits(done)} من " +
                "${arabicDigits(goal)} $unit",
        )
        editor.putBoolean("wird_done_today", done >= goal)
        editor.putString(
            "wird_done_label",
            if (done >= goal) {
                "أتممت ورد اليوم، تقبل الله"
            } else {
                "بقي ${arabicDigits(goal - done)} $unit على ورد اليوم"
            },
        )
        // داوم الودجت: شريط آخر سبعة أيام وسلسلة متتالية
        // وتقدم اليوم، كلها من مفاتيح الحضور نفسها فتصح
        // عند تبدل اليوم بلا فتح التطبيق. السلسلة تنتهي
        // اليوم أو أمس إن لم يحضر اليوم بعد فلا تنكسر
        // قبل أن يبدأ يومه.
        val presenceKeys = HamishWidgetData
            .text(prefs, "wird_presence_day_keys")
            .split(",")
            .map { it.trim() }
            .toSet()
        val week = (6 downTo 0).map { offset ->
            if (dayKey(addDays(today, -offset)) in presenceKeys) "1" else "0"
        }.joinToString("")
        editor.putString("wird_week_presence", week)
        var streak = 0
        var offset = if (todayKey in presenceKeys) 0 else 1
        while (dayKey(addDays(today, -offset)) in presenceKeys) {
            streak++
            offset++
        }
        editor.putInt("wird_streak_count", streak)
        editor.putString(
            "wird_streak_label",
            when (streak) {
                0 -> "داوم: ابدأ سلسلتك اليوم"
                1 -> "داوم: يومك الأول في السلسلة"
                2 -> "داوم: يومان على التوالي"
                else -> "داوم: ${arabicDigits(streak)} أيام على التوالي"
            },
        )
        editor.putInt(
            "wird_progress_percent",
            (done * 100 / goal).coerceIn(0, 100),
        )
    }

    // ---- تقدم التلاوة العاملة ----

    private fun writeRecitationProgress(
        editor: PrefsWriter,
        prefs: SharedPreferences,
        nowMillis: Long,
    ) {
        if (HamishWidgetData.text(prefs, "recitation_playback_status") !=
            "playing"
        ) {
            return
        }
        val publishedAt =
            HamishWidgetData.long(prefs, "recitation_updated_at_epoch_millis", 0L)
        val duration = HamishWidgetData.int(prefs, "recitation_duration_ms", 0)
        if (publishedAt <= 0L || duration <= 0) return
        val elapsed = (nowMillis - publishedAt).coerceAtLeast(0L)
        if (elapsed == 0L) return
        val position = (HamishWidgetData.int(prefs, "recitation_position_ms", 0) + elapsed)
            .coerceIn(0L, duration.toLong())
        editor.putInt("recitation_position_ms", position.toInt())
        editor.putLong("recitation_updated_at_epoch_millis", nowMillis)
        editor.putString(
            "recitation_progress_label",
            "${timeLabel(position.toInt())} / ${timeLabel(duration)}",
        )
    }

    private fun timeLabel(millis: Int): String {
        val totalSeconds = (millis / 1_000).coerceAtLeast(0)
        val hours = totalSeconds / 3_600
        val minutes = (totalSeconds % 3_600) / 60
        val seconds = totalSeconds % 60
        return if (hours > 0) {
            "%d:%02d:%02d".format(hours, minutes, seconds)
        } else {
            "%02d:%02d".format(minutes, seconds)
        }
    }

    // ---- تواريخ وصياغات كما في Dart ----

    private data class Ymd(val year: Int, val month: Int, val day: Int)

    private fun deviceDate(nowMillis: Long): Ymd {
        val calendar = Calendar.getInstance()
            .apply { timeInMillis = nowMillis }
        return Ymd(
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
        )
    }

    /** تاريخ اليوم على ساعة المدينة المختارة لا ساعة الجهاز. */
    private fun cityDate(choice: Choice, nowMillis: Long): Ymd {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
            .apply {
                timeInMillis =
                    nowMillis + choice.utcOffsetMinutes * 60_000L
            }
        return Ymd(
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
        )
    }

    private fun cityMidnightEpoch(choice: Choice, date: Ymd): Long {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
            .apply {
                clear()
                set(date.year, date.month - 1, date.day, 0, 0, 0)
            }
        return calendar.timeInMillis - choice.utcOffsetMinutes * 60_000L
    }

    private fun nextCityMidnight(choice: Choice, nowMillis: Long): Long =
        cityMidnightEpoch(choice, addDays(cityDate(choice, nowMillis), 1))

    private fun addDays(date: Ymd, days: Int): Ymd {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
            .apply {
                clear()
                set(date.year, date.month - 1, date.day, 12, 0, 0)
                add(Calendar.DAY_OF_MONTH, days)
            }
        return Ymd(
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
        )
    }

    private fun dayKey(date: Ymd): String =
        "%04d-%02d-%02d".format(date.year, date.month, date.day)

    /** أيام التاريخ منذ 2026-01-01 كما في دورتي Dart. */
    private fun daysSince2026(date: Ymd): Int {
        fun epochDay(value: Ymd): Long {
            val calendar =
                Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
                    clear()
                    set(value.year, value.month - 1, value.day, 0, 0, 0)
                }
            return calendar.timeInMillis / 86_400_000L
        }
        return (epochDay(date) - epochDay(Ymd(2026, 1, 1))).toInt()
    }

    private fun nextDeviceMidnight(nowMillis: Long): Long {
        val calendar = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_MONTH, 1)
        }
        return calendar.timeInMillis
    }

    private fun nextDeviceNoon(nowMillis: Long): Long {
        val calendar = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= nowMillis) {
                add(Calendar.DAY_OF_MONTH, 1)
            }
        }
        return calendar.timeInMillis
    }

    /** ساعة الودجت بنظام ١٢ دائماً مع صباحاً/مساءً، كالتطبيق. */
    private fun clockLabel(seconds: Long): String {
        val daySeconds = ((seconds % 86_400L) + 86_400L) % 86_400L
        val hour24 = (daySeconds / 3_600L).toInt()
        val hour12 = if (hour24 % 12 == 0) 12 else hour24 % 12
        val minute = ((daySeconds % 3_600L) / 60L).toInt()
        val period = if (hour24 < 12) "صباحاً" else "مساءً"
        return "${arabicDigits(hour12)}:" +
            "${arabicDigits("%02d".format(minute))} $period"
    }

    /** صياغة المتبقي على الصلاة كما في Dart. */
    private fun remainingLabel(millis: Long): String {
        val minutes = (millis / 60_000L).toInt()
        if (minutes < 1) return "متبقٍّ أقل من دقيقة"
        val hours = minutes / 60
        val rest = minutes % 60
        return when {
            hours == 0 -> "متبقٍّ ${arabicDigits(rest)} دقيقة"
            rest == 0 -> "متبقٍّ ${arabicDigits(hours)} ساعة"
            else -> "متبقٍّ ${arabicDigits(hours)} ساعة و" +
                "${arabicDigits(rest)} دقيقة"
        }
    }

    private fun gregorianLabel(date: Ymd): String {
        // يوم الأسبوع من تقويم UTC لتاريخ مجرد بلا منطقة.
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
            .apply {
                clear()
                set(date.year, date.month - 1, date.day, 12, 0, 0)
            }
        val weekday = WEEKDAYS[
            (calendar.get(Calendar.DAY_OF_WEEK) + 5) % 7
        ]
        return "$weekday ${arabicDigits(date.day)} " +
            "${MONTHS[date.month - 1]} ${arabicDigits(date.year)}"
    }

    private fun fridayLabel(today: Ymd): String {
        val calendar = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
            .apply {
                clear()
                set(today.year, today.month - 1, today.day, 12, 0, 0)
            }
        val dayOfWeek = calendar.get(Calendar.DAY_OF_WEEK)
        if (dayOfWeek == Calendar.FRIDAY) return "اليوم الجمعة"
        val untilFriday = (Calendar.FRIDAY - dayOfWeek + 7) % 7
        val friday = addDays(today, untilFriday)
        return "الجمعة ${arabicDigits(friday.day)}/" +
            arabicDigits(friday.month)
    }

    private fun arabicDigits(value: Int): String = arabicDigits("$value")

    private fun arabicDigits(value: String): String {
        val digits = listOf('٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩')
        return value.map { ch ->
            if (ch.isDigit()) digits[ch - '0'] else ch
        }.joinToString("")
    }

    /** كاتب لا يمس القرص إلا عند تغيّر قيمة فعلاً. */
    private class PrefsWriter(private val prefs: SharedPreferences) {
        private val editor = prefs.edit()
        private var changed = false

        fun currentString(key: String): String? =
            prefs.all[key] as? String

        fun putString(key: String, value: String) {
            if (prefs.all[key] as? String != value) {
                editor.putString(key, value)
                changed = true
            }
        }

        fun putInt(key: String, value: Int) {
            if ((prefs.all[key] as? Number)?.toInt() != value ||
                prefs.all[key] !is Int
            ) {
                editor.putInt(key, value)
                changed = true
            }
        }

        fun putLong(key: String, value: Long) {
            if ((prefs.all[key] as? Number)?.toLong() != value ||
                prefs.all[key] !is Long
            ) {
                editor.putLong(key, value)
                changed = true
            }
        }

        fun putBoolean(key: String, value: Boolean) {
            if (prefs.all[key] as? Boolean != value) {
                editor.putBoolean(key, value)
                changed = true
            }
        }

        fun applyIfChanged() {
            if (changed) editor.apply()
        }
    }

    private const val DEDUPE_MILLIS = 250L

    private val WEEKDAYS = listOf(
        "الاثنين", "الثلاثاء", "الأربعاء", "الخميس",
        "الجمعة", "السبت", "الأحد",
    )
    private val MONTHS = listOf(
        "يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو",
        "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر",
    )
    private val HIJRI_MONTHS = listOf(
        "محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى",
        "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال",
        "ذو القعدة", "ذو الحجة",
    )
}
