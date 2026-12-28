/// حساب مواقيت الصلاة والقبلة محلياً خالصاً بـ Dart (SOURCES.md §6):
/// خوارزمية فلكية قياسية (ميل الشمس ومعادلة الزمن وزوايا الساعة)
/// بلا أي تبعية خارجية وبلا إنترنت. الدقة العملية في حدود دقيقة
/// أو دقيقتين من الجداول الرسمية لخطوط العرض المعتدلة.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// طرق حساب الفجر والعشاء المعروفة بزواياها المشهورة.
enum CalculationMethod {
  /// رابطة العالم الإسلامي: فجر 18° وعشاء 17°.
  muslimWorldLeague('رابطة العالم الإسلامي', fajrAngle: 18, ishaAngle: 17),

  /// الهيئة المصرية العامة للمساحة: فجر 19.5° وعشاء 17.5°،
  /// وهي المستعملة في السودان ومصر.
  egyptian('الهيئة المصرية العامة للمساحة', fajrAngle: 19.5, ishaAngle: 17.5),

  /// أم القرى: فجر 18.5° وعشاء بعد المغرب بـ 90 دقيقة.
  ummAlQura('أم القرى', fajrAngle: 18.5, ishaMinutesAfterMaghrib: 90),

  /// جامعة العلوم الإسلامية بكراتشي: فجر 18° وعشاء 18°.
  karachi('جامعة العلوم الإسلامية بكراتشي', fajrAngle: 18, ishaAngle: 18),

  /// الجمعية الإسلامية لأمريكا الشمالية: فجر 15° وعشاء 15°.
  isna('الجمعية الإسلامية لأمريكا الشمالية', fajrAngle: 15, ishaAngle: 15),

  /// دبي: فجر 18.2° وعشاء 18.2°.
  dubai('دبي', fajrAngle: 18.2, ishaAngle: 18.2);

  const CalculationMethod(
    this.nameAr, {
    required this.fajrAngle,
    this.ishaAngle,
    this.ishaMinutesAfterMaghrib,
  });

  /// اسم الطريقة كما يعرض في الإعدادات.
  final String nameAr;

  /// زاوية انخفاض الشمس تحت الأفق للفجر بالدرجات.
  final double fajrAngle;

  /// زاوية العشاء بالدرجات، أو null إن كانت بمدة بعد المغرب.
  final double? ishaAngle;

  /// دقائق العشاء بعد المغرب (أم القرى)، أو null إن كانت بزاوية.
  final int? ishaMinutesAfterMaghrib;
}

/// مواقيت يوم واحد كأوقات محلية على ساعة المدينة المختارة.
@immutable
final class PrayerTimes {
  const PrayerTimes({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  final DateTime fajr;
  final DateTime sunrise;
  final DateTime dhuhr;
  final DateTime asr;
  final DateTime maghrib;
  final DateTime isha;

  /// المواقيت الستة بترتيب اليوم.
  List<DateTime> get inOrder =>
      <DateTime>[fajr, sunrise, dhuhr, asr, maghrib, isha];
}

/// الحاسبة الفلكية: مواقيت وقبلة من الإحداثيات فقط.
abstract final class PrayerCalculator {
  /// إحداثيات الكعبة المشرفة.
  static const double kaabaLatitude = 21.4225;
  static const double kaabaLongitude = 39.8262;

  /// زاوية الشروق والغروب: نصف قطر قرص الشمس والانكسار الجوي.
  static const double _sunriseAngle = 0.833;

  /// مواقيت [date] (يؤخذ يومه فقط) عند خطي العرض والطول،
  /// وفارق التوقيت المحلي عن UTC بالساعات (يقبل الكسور مثل 5.5).
  /// [asrFactor] ظل المثل: 1 للجمهور و2 للحنفية.
  ///
  /// الأوقات المعادة محلية على ساعة الجهاز حاملة ساعة المدينة
  /// المطلوبة، فقد يعبر العشاء منتصف الليل في خطوط العرض العالية.
  static PrayerTimes compute({
    required DateTime date,
    required double latitude,
    required double longitude,
    required double utcOffsetHours,
    CalculationMethod method = CalculationMethod.egyptian,
    int asrFactor = 1,
  }) {
    if (latitude < -90 || latitude > 90) {
      throw ArgumentError.value(latitude, 'latitude', 'خارج -90..90');
    }
    if (longitude < -180 || longitude > 180) {
      throw ArgumentError.value(longitude, 'longitude', 'خارج -180..180');
    }
    if (asrFactor != 1 && asrFactor != 2) {
      throw ArgumentError.value(asrFactor, 'asrFactor', 'إما 1 أو 2');
    }

    final _SunPosition sun = _sunPosition(date);
    final double dhuhrHours =
        12 + utcOffsetHours - longitude / 15 - sun.equationOfTimeHours;

    double morning(double angle) =>
        dhuhrHours - _hourAngleHours(angle, latitude, sun.declinationDeg);
    double evening(double angle) =>
        dhuhrHours + _hourAngleHours(angle, latitude, sun.declinationDeg);

    final double asrAltitudeDeg = _deg(math.atan(
      1 / (asrFactor + math.tan(_rad((latitude - sun.declinationDeg).abs()))),
    ));
    final double asrHours = dhuhrHours +
        _hourAngleHours(-asrAltitudeDeg, latitude, sun.declinationDeg);

    final double maghribHours = evening(_sunriseAngle);
    final double ishaHours = method.ishaAngle != null
        ? evening(method.ishaAngle!)
        : maghribHours + method.ishaMinutesAfterMaghrib! / 60;

    DateTime at(double hours) => DateTime(date.year, date.month, date.day)
        .add(Duration(seconds: (hours * 3600).round()));

    return PrayerTimes(
      fajr: at(morning(method.fajrAngle)),
      sunrise: at(morning(_sunriseAngle)),
      dhuhr: at(dhuhrHours),
      asr: at(asrHours),
      maghrib: at(maghribHours),
      isha: at(ishaHours),
    );
  }

  /// اتجاه القبلة بالدرجات من الشمال الحقيقي باتجاه عقارب الساعة
  /// (0 شمال، 90 شرق) على الدائرة العظمى نحو الكعبة.
  /// الخرطوم مثلاً نحو 48.2° (شمال شرقي).
  static double qiblaBearing(double latitude, double longitude) {
    final double latRad = _rad(latitude);
    final double deltaLngRad = _rad(kaabaLongitude - longitude);
    final double y = math.sin(deltaLngRad);
    final double x = math.cos(latRad) * math.tan(_rad(kaabaLatitude)) -
        math.sin(latRad) * math.cos(deltaLngRad);
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// المسافة التقريبية إلى الكعبة بالكيلومترات (هافرساين).
  static double qiblaDistanceKm(double latitude, double longitude) {
    const double earthRadiusKm = 6371;
    final double dLat = _rad(kaabaLatitude - latitude);
    final double dLng = _rad(kaabaLongitude - longitude);
    final double a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(latitude)) *
            math.cos(_rad(kaabaLatitude)) *
            math.pow(math.sin(dLng / 2), 2);
    return earthRadiusKm * 2 * math.asin(math.sqrt(a));
  }

  /// نصف قوس النهار بالساعات لزاوية انخفاض [angleDeg] تحت الأفق؛
  /// القيمة السالبة تعني ارتفاعاً فوق الأفق (للعصر).
  /// عند خطوط العرض القطبية حيث لا تبلغ الشمس الزاوية يثبّت
  /// جيب التمام عند حده فتعود أقرب قيمة ممكنة بدل NaN.
  static double _hourAngleHours(
    double angleDeg,
    double latitudeDeg,
    double declinationDeg,
  ) {
    final double cosHourAngle = (-math.sin(_rad(angleDeg)) -
            math.sin(_rad(declinationDeg)) * math.sin(_rad(latitudeDeg))) /
        (math.cos(_rad(declinationDeg)) * math.cos(_rad(latitudeDeg)));
    return _deg(math.acos(cosHourAngle.clamp(-1.0, 1.0))) / 15;
  }

  /// ميل الشمس ومعادلة الزمن ليوم [date] بالتقريب الفلكي القياسي
  /// (خط طول الشمس الظاهري وطلوعها المستقيم).
  static _SunPosition _sunPosition(DateTime date) {
    final double julianDay = _julianDay(date.year, date.month, date.day);
    final double d = julianDay - 2451545.0;
    final double meanAnomaly = _rad(_fix360(357.529 + 0.98560028 * d));
    final double meanLongitude = _fix360(280.459 + 0.98564736 * d);
    final double eclipticLongitude = _rad(_fix360(
      meanLongitude +
          1.915 * math.sin(meanAnomaly) +
          0.020 * math.sin(2 * meanAnomaly),
    ));
    final double obliquity = _rad(23.439 - 0.00000036 * d);
    final double rightAscensionHours = _deg(math.atan2(
          math.cos(obliquity) * math.sin(eclipticLongitude),
          math.cos(eclipticLongitude),
        )) /
        15;
    final double declinationDeg = _deg(math.asin(
      math.sin(obliquity) * math.sin(eclipticLongitude),
    ));
    double equationOfTimeHours = meanLongitude / 15 - rightAscensionHours;
    if (equationOfTimeHours > 12) {
      equationOfTimeHours -= 24;
    } else if (equationOfTimeHours < -12) {
      equationOfTimeHours += 24;
    }
    return _SunPosition(declinationDeg, equationOfTimeHours);
  }

  static double _julianDay(int year, int month, int day) {
    int y = year;
    int m = month;
    if (m <= 2) {
      y -= 1;
      m += 12;
    }
    final int a = y ~/ 100;
    final int b = 2 - a + a ~/ 4;
    return (365.25 * (y + 4716)).floor() +
        (30.6001 * (m + 1)).floor() +
        day +
        b -
        1524.5;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;
  static double _deg(double radians) => radians * 180 / math.pi;
  static double _fix360(double angle) => angle - 360 * (angle / 360).floor();
}

final class _SunPosition {
  const _SunPosition(this.declinationDeg, this.equationOfTimeHours);

  final double declinationDeg;
  final double equationOfTimeHours;
}
