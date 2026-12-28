/// ربط وضع رمضان بمواقيت الصلاة المحلية الموجودة، بلا تكرار حساب.
///
/// المدينة وطريقة الحساب وعامل العصر من اختيار المستخدم المحفوظ
/// نفسه الذي تقرؤه شاشة المواقيت والإشعارات ([loadSavedPrayerChoice])،
/// والمواقيت من [PrayerCalculator] على الهاتف وحده. الإفطار عند
/// مغرب المدينة المختارة والإمساك عند فجرها المحسوب.
library;

import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';

/// مواقيت اليوم والغد لمدينة المستخدم المختارة، لعدّاد رمضان.
final class RamadanPrayerDay {
  const RamadanPrayerDay({
    required this.choice,
    required this.today,
    required this.tomorrow,
  });

  /// اختيار المواقيت المحفوظ: مدينة وطريقة وعامل عصر.
  final SavedPrayerChoice choice;

  /// مواقيت اليوم المحسوبة محلياً.
  final PrayerTimes today;

  /// مواقيت الغد، لإمساك ما بعد مغرب اليوم.
  final PrayerTimes tomorrow;

  /// موعد الإفطار أو الإمساك القادم من لحظة [now].
  RamadanCountdown countdown(DateTime now) => nextRamadanCountdown(
        now: now,
        today: today,
        tomorrow: tomorrow,
      );
}

/// يحمل اختيار المواقيت المحفوظ ويحسب مواقيت اليوم والغد.
///
/// [fixedChoice] للاختبارات والمعاينة فقط؛ بدونه يقرأ المحفوظ
/// (الخرطوم والطريقة المصرية افتراضياً كما تبدأ شاشة المواقيت).
/// فارغ إن تعذر الحمل أصلاً، فتعرض الواجهة غياب المواقيت بصدق
/// بدل عدّاد مخترع.
Future<RamadanPrayerDay?> loadRamadanPrayerDay({
  required DateTime now,
  CitiesRepository? citiesRepository,
  SavedPrayerChoice? fixedChoice,
}) async {
  try {
    final SavedPrayerChoice? choice = fixedChoice ??
        await loadSavedPrayerChoice(citiesRepository ?? CitiesRepository());
    if (choice == null) {
      return null;
    }
    PrayerTimes compute(DateTime date) => PrayerCalculator.compute(
          date: date,
          latitude: choice.city.latitude,
          longitude: choice.city.longitude,
          utcOffsetHours: choice.city.utcOffsetHours,
          method: choice.method,
          asrFactor: choice.asrFactor,
        );
    return RamadanPrayerDay(
      choice: choice,
      today: compute(now),
      tomorrow: compute(now.add(const Duration(days: 1))),
    );
  } on Object {
    return null;
  }
}
