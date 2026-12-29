/// اختيار المواقيت المحفوظ على الهاتف: المدينة وطريقة الحساب
/// وعامل العصر كما حفظتها شاشة المواقيت، تقرؤها الإشعارات
/// وبيانات الودجتات عند فتح التطبيق فيعملان باختيار المستخدم
/// نفسه لا بافتراض آخر. بلا أي طلب إذن وبلا شبكة.
library;

import 'package:hamish_almushaf/core/data/prayer/city.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_calculator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيار المواقيت كما حفظته شاشة المواقيت: المدينة وطريقة
/// الحساب وعامل العصر. تقرؤه الإشعارات وبيانات الودجتات عند فتح
/// التطبيق فيعملان باختيار المستخدم نفسه لا بافتراض آخر.
typedef SavedPrayerChoice = ({
  City city,
  CalculationMethod method,
  int asrFactor,
});

/// مفاتيح حفظ اختيار المواقيت، هي نفسها في شاشة المواقيت حرفياً.
abstract final class PrayerChoiceKeys {
  static const String city = 'hamish_prayer_city';
  static const String method = 'hamish_prayer_method';
  static const String asrFactor = 'hamish_prayer_asr_factor';

  /// إحداثيات الموقع الدقيق الذي منحه المستخدم بضغطه، محفوظة
  /// على هاتفه وحده حتى تكون المواقيت والإشعارات والودجتات
  /// والقبلة كلها من موضعه. اختيار مدينة يدوياً يمسحها.
  static const String preciseLatitude = 'hamish_prayer_precise_lat';
  static const String preciseLongitude = 'hamish_prayer_precise_lng';
  static const String preciseAccuracy = 'hamish_prayer_precise_accuracy';
}

/// الاختيار المحفوظ، أو الخرطوم والطريقة المصرية ومثل العصر عند
/// غيابه، كما تبدأ شاشة المواقيت نفسها. فارغ إن لا مدن أصلاً.
Future<SavedPrayerChoice?> loadSavedPrayerChoice(
  CitiesRepository repository,
) async {
  final List<City> cities = await repository.loadAll();
  if (cities.isEmpty) {
    return null;
  }
  String? savedCity;
  String? savedMethod;
  int? savedAsr;
  double? preciseLatitude;
  double? preciseLongitude;
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance()
        .timeout(const Duration(milliseconds: 300));
    savedCity = prefs.getString(PrayerChoiceKeys.city);
    savedMethod = prefs.getString(PrayerChoiceKeys.method);
    savedAsr = prefs.getInt(PrayerChoiceKeys.asrFactor);
    preciseLatitude = prefs.getDouble(PrayerChoiceKeys.preciseLatitude);
    preciseLongitude = prefs.getDouble(PrayerChoiceKeys.preciseLongitude);
  } on Object {
    // بلا تفضيلات محفوظة نبدأ بالخرطوم والطريقة المصرية.
  }
  // الموقع الدقيق الذي منحه المستخدم يقدم على المدينة
  // اليدوية، وفارق توقيته من هاتفه نفسه وقت القراءة.
  if (preciseLatitude != null &&
      preciseLongitude != null &&
      preciseLatitude >= -90 &&
      preciseLatitude <= 90 &&
      preciseLongitude >= -180 &&
      preciseLongitude <= 180) {
    return (
      city: City(
        nameAr: 'موقعي الحالي',
        countryAr: 'بإذن الموقع الدقيق',
        latitude: preciseLatitude,
        longitude: preciseLongitude,
        utcOffsetHours: DateTime.now().timeZoneOffset.inMinutes / 60,
      ),
      method: CalculationMethod.values.firstWhere(
        (CalculationMethod m) => m.name == savedMethod,
        orElse: () => CalculationMethod.egyptian,
      ),
      asrFactor: savedAsr == 2 ? 2 : 1,
    );
  }
  City city = cities.first;
  for (final City candidate in cities) {
    if ('${candidate.nameAr}|${candidate.countryAr}' == savedCity) {
      city = candidate;
      break;
    }
    if (candidate.nameAr.contains('الخرطوم')) {
      city = candidate;
    }
  }
  return (
    city: city,
    method: CalculationMethod.values.firstWhere(
      (CalculationMethod m) => m.name == savedMethod,
      orElse: () => CalculationMethod.egyptian,
    ),
    asrFactor: savedAsr == 2 ? 2 : 1,
  );
}
