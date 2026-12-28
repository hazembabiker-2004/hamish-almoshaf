/// ربط شاشة المواقيت بطبقة البيانات — نقطة التكييف الوحيدة.
///
/// الطبقة كما وجدت فعلاً عند اكتمالها بالتوازي، وفيها اختلافات عن
/// العقد المعلن وثّقت هنا وتكيّف معها الربط دون مس الشاشة:
/// `lib/core/data/prayer/prayer.dart` برميل يصدّر `City` بحقول
/// nameAr وcountryAr وlatitude وlongitude وutcOffsetHours (العقد قال
/// lat وlng وutcOffset)، و`CitiesRepository()` وطريقته `loadAll()`
/// (العقد قال مستودع/محمل بلا اسم)، و`PrayerCalculator.compute`
/// الساكنة تعيد `PrayerTimes` بحقول fajr وsunrise وdhuhr وasr
/// وmaghrib وisha من نوع DateTime، و`CalculationMethod` بقيم
/// muslimWorldLeague وegyptian وummAlQura وkarachi وisna وdubai
/// ولكل قيمة `nameAr`، و`qiblaBearing` ساكنة داخل
/// `PrayerCalculator` لا دالة عليا كما في العقد.
library;

import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';

export 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CalculationMethod, CitiesRepository, City;
export 'package:hamish_almushaf/core/data/prayer/prayer_choice.dart';

/// إنشاء مستودع المدن الحقيقي مرة واحدة لعمر الهيكل.
CitiesRepository createCitiesRepository() => CitiesRepository();

/// كل المدن من الأصل المحلي، السودان أولاً.
Future<List<City>> loadCities(CitiesRepository repository) {
  return repository.loadAll();
}

/// مواقيت يوم واحد لمدينة مختارة، محسوبة محلياً على الهاتف،
/// مرتبة من الفجر إلى العشاء والشروق علامة وقت بينهما.
List<PrayerEntry> computePrayerDay({
  required City city,
  required DateTime date,
  required CalculationMethod method,
  required int asrFactor,
}) {
  final times = PrayerCalculator.compute(
    date: date,
    latitude: city.latitude,
    longitude: city.longitude,
    utcOffsetHours: city.utcOffsetHours,
    method: method,
    asrFactor: asrFactor,
  );
  return <PrayerEntry>[
    PrayerEntry(name: 'الفجر', at: times.fajr, isPrayer: true),
    PrayerEntry(name: 'الشروق', at: times.sunrise, isPrayer: false),
    PrayerEntry(name: 'الظهر', at: times.dhuhr, isPrayer: true),
    PrayerEntry(name: 'العصر', at: times.asr, isPrayer: true),
    PrayerEntry(name: 'المغرب', at: times.maghrib, isPrayer: true),
    PrayerEntry(name: 'العشاء', at: times.isha, isPrayer: true),
  ];
}

/// درجة اتجاه القبلة من الشمال لمدينة مختارة، بين 0 و360.
double qiblaDegreesFor(City city) {
  return PrayerCalculator.qiblaBearing(city.latitude, city.longitude);
}

/// مسافة القبلة بالكيلومترات من مدينة مختارة إلى الكعبة.
double qiblaDistanceKmFor(City city) {
  return PrayerCalculator.qiblaDistanceKm(city.latitude, city.longitude);
}
