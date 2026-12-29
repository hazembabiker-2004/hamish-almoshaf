package app.hamishalmushaf.quran.widgets

import kotlin.math.abs
import kotlin.math.acos
import kotlin.math.asin
import kotlin.math.atan
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.pow
import kotlin.math.roundToLong
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

/**
 * حاسبة مواقيت وقبلة أصلية للودجتات، منقولة حرفياً بصيغها من
 * `lib/core/data/prayer/prayer_calculator.dart` حتى لا يختلف
 * وقت الودجت عن وقت التطبيق أبداً: خوارزمية فلكية قياسية
 * (ميل الشمس ومعادلة الزمن وزوايا الساعة) بلا إنترنت وبلا
 * تبعية. بهذا تحسب الودجتات مواقيت أي يوم قادم وحدها من
 * إحداثيات المدينة المحفوظة، فلا تنفد بياناتها ولا ترتبط
 * بفتح التطبيق. الدقة العملية كما في Dart: في حدود دقيقة أو
 * دقيقتين من الجداول الرسمية لخطوط العرض المعتدلة.
 *
 * نقية بلا أي اعتماد على Android، فتختبر على JVM وحدها
 * وتقارن بمخرجات Dart.
 */
object WidgetPrayerCalculator {

    /** طرق الحساب بزواياها نفسها في Dart وبأسماء enum نفسها. */
    enum class Method(
        val fajrAngle: Double,
        val ishaAngle: Double?,
        val ishaMinutesAfterMaghrib: Int?,
    ) {
        muslimWorldLeague(18.0, 17.0, null),
        egyptian(19.5, 17.5, null),
        ummAlQura(18.5, null, 90),
        karachi(18.0, 18.0, null),
        isna(15.0, 15.0, null),
        dubai(18.2, 18.2, null),
        ;

        companion object {
            /** اسم enum المحفوظ من Dart، والمصرية عند غيابه كما في Dart. */
            fun fromStoredName(name: String?): Method =
                entries.firstOrNull { it.name == name } ?: egyptian
        }
    }

    /**
     * مواقيت يوم واحد على ساعة المدينة: ثوانٍ منذ منتصف ليل
     * المدينة (قد يعبر العشاء 86400 في خطوط العرض العالية،
     * كما يعبر منتصف الليل في Dart).
     */
    data class DayTimes(
        val fajrSeconds: Long,
        val sunriseSeconds: Long,
        val dhuhrSeconds: Long,
        val asrSeconds: Long,
        val maghribSeconds: Long,
        val ishaSeconds: Long,
    ) {
        /** الستة بترتيب اليوم، والشروق ثانيها. */
        val inOrderSeconds: List<Long>
            get() = listOf(
                fajrSeconds,
                sunriseSeconds,
                dhuhrSeconds,
                asrSeconds,
                maghribSeconds,
                ishaSeconds,
            )
    }

    private const val KAABA_LATITUDE = 21.4225
    private const val KAABA_LONGITUDE = 39.8262

    /** زاوية الشروق والغروب كما في Dart. */
    private const val SUNRISE_ANGLE = 0.833

    /**
     * مواقيت تاريخ مدينة (سنة/شهر/يوم على ساعة المدينة) عند
     * خطي العرض والطول وفارق التوقيت عن UTC بالساعات.
     * [asrFactor] ظل المثل: 1 للجمهور و2 للحنفية.
     */
    fun compute(
        year: Int,
        month: Int,
        day: Int,
        latitude: Double,
        longitude: Double,
        utcOffsetHours: Double,
        method: Method = Method.egyptian,
        asrFactor: Int = 1,
    ): DayTimes {
        require(latitude in -90.0..90.0) { "latitude خارج -90..90" }
        require(longitude in -180.0..180.0) { "longitude خارج -180..180" }
        require(asrFactor == 1 || asrFactor == 2) { "asrFactor إما 1 أو 2" }

        val sun = sunPosition(year, month, day)
        val dhuhrHours =
            12 + utcOffsetHours - longitude / 15 - sun.equationOfTimeHours

        fun morning(angle: Double): Double =
            dhuhrHours - hourAngleHours(angle, latitude, sun.declinationDeg)

        fun evening(angle: Double): Double =
            dhuhrHours + hourAngleHours(angle, latitude, sun.declinationDeg)

        val asrAltitudeDeg = deg(
            atan(
                1 / (asrFactor +
                    tan(rad(abs(latitude - sun.declinationDeg)))),
            ),
        )
        val asrHours = dhuhrHours +
            hourAngleHours(-asrAltitudeDeg, latitude, sun.declinationDeg)

        val maghribHours = evening(SUNRISE_ANGLE)
        val ishaHours = if (method.ishaAngle != null) {
            evening(method.ishaAngle)
        } else {
            maghribHours + (method.ishaMinutesAfterMaghrib ?: 90) / 60.0
        }

        fun at(hours: Double): Long = (hours * 3600).roundToLong()
        return DayTimes(
            fajrSeconds = at(morning(method.fajrAngle)),
            sunriseSeconds = at(morning(SUNRISE_ANGLE)),
            dhuhrSeconds = at(dhuhrHours),
            asrSeconds = at(asrHours),
            maghribSeconds = at(maghribHours),
            ishaSeconds = at(ishaHours),
        )
    }

    /** اتجاه القبلة بالدرجات من الشمال الحقيقي، كما في Dart. */
    fun qiblaBearing(latitude: Double, longitude: Double): Double {
        val latRad = rad(latitude)
        val deltaLngRad = rad(KAABA_LONGITUDE - longitude)
        val y = sin(deltaLngRad)
        val x = cos(latRad) * tan(rad(KAABA_LATITUDE)) -
            sin(latRad) * cos(deltaLngRad)
        return (deg(atan2(y, x)) + 360) % 360
    }

    /** المسافة التقريبية إلى الكعبة بالكيلومترات، كما في Dart. */
    fun qiblaDistanceKm(latitude: Double, longitude: Double): Double {
        val earthRadiusKm = 6371.0
        val dLat = rad(KAABA_LATITUDE - latitude)
        val dLng = rad(KAABA_LONGITUDE - longitude)
        val a = sin(dLat / 2).pow(2) +
            cos(rad(latitude)) *
            cos(rad(KAABA_LATITUDE)) *
            sin(dLng / 2).pow(2)
        return earthRadiusKm * 2 * asin(sqrt(a))
    }

    private fun hourAngleHours(
        angleDeg: Double,
        latitudeDeg: Double,
        declinationDeg: Double,
    ): Double {
        val cosHourAngle = (-sin(rad(angleDeg)) -
            sin(rad(declinationDeg)) * sin(rad(latitudeDeg))) /
            (cos(rad(declinationDeg)) * cos(rad(latitudeDeg)))
        return deg(acos(cosHourAngle.coerceIn(-1.0, 1.0))) / 15
    }

    private data class SunPosition(
        val declinationDeg: Double,
        val equationOfTimeHours: Double,
    )

    private fun sunPosition(year: Int, month: Int, day: Int): SunPosition {
        val julianDay = julianDay(year, month, day)
        val d = julianDay - 2451545.0
        val meanAnomaly = rad(fix360(357.529 + 0.98560028 * d))
        val meanLongitude = fix360(280.459 + 0.98564736 * d)
        val eclipticLongitude = rad(
            fix360(
                meanLongitude +
                    1.915 * sin(meanAnomaly) +
                    0.020 * sin(2 * meanAnomaly),
            ),
        )
        val obliquity = rad(23.439 - 0.00000036 * d)
        val rightAscensionHours = deg(
            atan2(
                cos(obliquity) * sin(eclipticLongitude),
                cos(eclipticLongitude),
            ),
        ) / 15
        val declinationDeg = deg(
            asin(sin(obliquity) * sin(eclipticLongitude)),
        )
        var equationOfTimeHours = meanLongitude / 15 - rightAscensionHours
        if (equationOfTimeHours > 12) {
            equationOfTimeHours -= 24
        } else if (equationOfTimeHours < -12) {
            equationOfTimeHours += 24
        }
        return SunPosition(declinationDeg, equationOfTimeHours)
    }

    private fun julianDay(year: Int, month: Int, day: Int): Double {
        var y = year
        var m = month
        if (m <= 2) {
            y -= 1
            m += 12
        }
        val a = y / 100
        val b = 2 - a + a / 4
        return floor(365.25 * (y + 4716)) +
            floor(30.6001 * (m + 1)) +
            day +
            b -
            1524.5
    }

    private fun rad(degrees: Double): Double = degrees * Math.PI / 180
    private fun deg(radians: Double): Double = radians * 180 / Math.PI
    private fun fix360(angle: Double): Double =
        angle - 360 * floor(angle / 360)
}
