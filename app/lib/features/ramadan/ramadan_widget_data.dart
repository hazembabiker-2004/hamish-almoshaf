/// بيانات ودجت رمضان على الشاشة الرئيسية، تكتب في عقد
/// الودجتات الحالي نفسه (`hamish_widgets` في
/// HamishWidgetData.kt) عند فتح التطبيق مع بقية الودجتات.
///
/// الصدق في التحديث: يكتب هنا إفطار وإمساك ثلاثة أيام
/// (اليوم والغد وبعده) كلحظات epoch ونصوص ساعة جاهزة،
/// فيعيد الودجت الأصلي حساب «المتبقي» عند كل تحديث دوري
/// (٣٠ دقيقة تقريباً بحسب النظام) ويختار الموعد القادم،
/// بلا عدّ ثوانٍ حيّ. يوم رمضان نفسه يحسبه الأصلي بالتقويم
/// الهجري الحسابي الجدولي نفسه فيتجدد عند منتصف الليل ولو
/// لم يفتح التطبيق. إن نفدت الأيام الثلاثة بلا فتح، قال
/// الودجت ذلك ودعا لفتح التطبيق بدل موعد قديم مخترع.
library;

import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart';

/// أيام الإفطار والإمساك التي تكتب للودجت مقدماً.
const int kRamadanWidgetDays = 3;

/// كل مفاتيح رمضان في عقد الودجتات؛ تكتب كلها دائماً وقيمة
/// الفارغ تحذف مفتاحه في الأصلي فلا تبقى بيانات قديمة.
const List<String> ramadanWidgetKeys = <String>[
  'ramadan_city',
  'ramadan_trial',
  'ramadan_iftar_0_at_epoch_millis',
  'ramadan_iftar_0_time_label',
  'ramadan_iftar_1_at_epoch_millis',
  'ramadan_iftar_1_time_label',
  'ramadan_iftar_2_at_epoch_millis',
  'ramadan_iftar_2_time_label',
  'ramadan_imsak_0_at_epoch_millis',
  'ramadan_imsak_0_time_label',
  'ramadan_imsak_1_at_epoch_millis',
  'ramadan_imsak_1_time_label',
  'ramadan_imsak_2_at_epoch_millis',
  'ramadan_imsak_2_time_label',
];

/// خريطة بيانات الودجت من اختيار مواقيت وحالة تجربة، نقية
/// للاختبار. [choice] فارغ يعني حذف كل المفاتيح بصدق.
///
/// الإفطار عند مغرب المدينة المختارة والإمساك عند فجرها
/// المحسوب، كما في شاشة رمضان. لحظة epoch هي ساعة المدينة
/// ناقص فارقها عن UTC، كما في خدمة الإشعارات، فيصح المتبقي
/// ولو اختلفت منطقة ساعة الجهاز عن المدينة المختارة.
Map<String, Object?> ramadanWidgetValues({
  required DateTime now,
  required SavedPrayerChoice? choice,
  required bool manualTrial,
}) {
  final Map<String, Object?> values = <String, Object?>{
    for (final String key in ramadanWidgetKeys) key: null,
  };
  if (choice == null) {
    return values;
  }
  final City city = choice.city;
  values['ramadan_city'] = city.nameAr;
  values['ramadan_trial'] = manualTrial;
  int epochMillis(DateTime cityClock) => DateTime.utc(
        cityClock.year,
        cityClock.month,
        cityClock.day,
        cityClock.hour,
        cityClock.minute,
        cityClock.second,
      )
          .subtract(Duration(minutes: (city.utcOffsetHours * 60).round()))
          .millisecondsSinceEpoch;
  for (int offset = 0; offset < kRamadanWidgetDays; offset++) {
    final PrayerTimes times = PrayerCalculator.compute(
      date: now.add(Duration(days: offset)),
      latitude: city.latitude,
      longitude: city.longitude,
      utcOffsetHours: city.utcOffsetHours,
      method: choice.method,
      asrFactor: choice.asrFactor,
    );
    values['ramadan_iftar_${offset}_at_epoch_millis'] =
        epochMillis(times.maghrib);
    values['ramadan_iftar_${offset}_time_label'] = formatClockAr(times.maghrib);
    values['ramadan_imsak_${offset}_at_epoch_millis'] = epochMillis(times.fajr);
    values['ramadan_imsak_${offset}_time_label'] = formatClockAr(times.fajr);
  }
  return values;
}

/// يجمع بيانات الودجت من اختيار المواقيت المحفوظ وحالة وضع
/// رمضان المحفوظة، ليدمجها كاتب بيانات الودجتات عند فتح
/// التطبيق. تعذر أي مصدر يعيد مفاتيح محذوفة بصدق لا بيانات
/// نموذجية، ولا يطلب إذناً أبداً.
Future<Map<String, Object?>> collectRamadanWidgetValues({
  required CitiesRepository citiesRepository,
  RamadanRepository? ramadanRepository,
  DateTime Function()? clock,
}) async {
  SavedPrayerChoice? choice;
  try {
    choice = await loadSavedPrayerChoice(citiesRepository);
  } on Object {
    choice = null;
  }
  bool manualTrial = false;
  try {
    final RamadanState state =
        await (ramadanRepository ?? const SharedPreferencesRamadanRepository())
            .load();
    manualTrial = state.manualTrial;
  } on Object {
    manualTrial = false;
  }
  return ramadanWidgetValues(
    now: (clock ?? DateTime.now)(),
    choice: choice,
    manualTrial: manualTrial,
  );
}
