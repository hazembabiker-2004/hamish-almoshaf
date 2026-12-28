/// بيانات نموذج لهيكل المواقيت: أوقات ثابتة موسومة «نموذج» حتى يدخل
/// الحساب المحلي لمدينة المستخدم في موجة المواقيت الحقيقية.
/// العد التنازلي حيّ من ساعة الجهاز إلى أقرب وقت نموذج قادم.
class PrayerTimeSample {
  const PrayerTimeSample({
    required this.name,
    required this.hour,
    required this.minute,
    required this.isPrayer,
  });

  final String name;
  final int hour;
  final int minute;

  /// الشروق علامة وقت لا صلاة، فيعامل بلا جرس تنبيه صلاة.
  final bool isPrayer;

  String get clockLabel {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  DateTime onDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);
}

const List<PrayerTimeSample> kPrayerTimesSample = [
  PrayerTimeSample(name: 'الفجر', hour: 4, minute: 35, isPrayer: true),
  PrayerTimeSample(name: 'الشروق', hour: 5, minute: 55, isPrayer: false),
  PrayerTimeSample(name: 'الظهر', hour: 12, minute: 10, isPrayer: true),
  PrayerTimeSample(name: 'العصر', hour: 15, minute: 30, isPrayer: true),
  PrayerTimeSample(name: 'المغرب', hour: 18, minute: 5, isPrayer: true),
  PrayerTimeSample(name: 'العشاء', hour: 19, minute: 25, isPrayer: true),
];

/// الصلاة القادمة ووقتها، وإن مضت صلوات اليوم ففجر الغد.
({PrayerTimeSample prayer, DateTime at}) nextPrayer(DateTime now) {
  for (final prayer in kPrayerTimesSample.where((p) => p.isPrayer)) {
    final at = prayer.onDay(now);
    if (at.isAfter(now)) {
      return (prayer: prayer, at: at);
    }
  }
  final fajr = kPrayerTimesSample.first;
  return (prayer: fajr, at: fajr.onDay(now.add(const Duration(days: 1))));
}

/// درجة قبلة نموذج لعرض البوصلة، والحساب الحقيقي من موقع المستخدم لاحقاً.
const double kQiblaDegreesSample = 58;
