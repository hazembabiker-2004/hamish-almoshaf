/// نماذج عرض المواقيت الحقيقية: صلاة أو علامة شروق بوقتها المحسوب
/// محلياً لمدينة المستخدم، وأسماء طرق الحساب وعامل العصر وجهات
/// القبلة مكتوبة بالعربية فلا يعتمد المعنى على رمز وحده.
library;

import 'package:hamish_almushaf/features/prayer/clock_format.dart';

/// موعد واحد في يوم محسوب: صلاة، أو الشروق علامة وقت لا صلاة.
class PrayerEntry {
  const PrayerEntry({
    required this.name,
    required this.at,
    required this.isPrayer,
  });

  final String name;
  final DateTime at;

  /// الشروق علامة وقت لا صلاة، فيعامل بلا جرس تنبيه صلاة.
  final bool isPrayer;

  /// ساعة الموعد بنظام ١٢ دائماً: «٦:٣٠ مساءً» لا «١٨:٣٠»،
  /// وهي الصيغة نفسها في الودجت والإشعار وبطاقة المشاركة.
  String get clockLabel => formatClock12Ar(at);
}

/// الصلاة القادمة من مواقيت اليوم، وإن مضت صلوات اليوم ففجر الغد
/// من مواقيت الغد المحسوبة بنفس المدينة والطريقة.
PrayerEntry nextPrayerEntry(
  DateTime now,
  List<PrayerEntry> today,
  List<PrayerEntry> tomorrow,
) {
  for (final entry in today.where((e) => e.isPrayer)) {
    if (entry.at.isAfter(now)) {
      return entry;
    }
  }
  return tomorrow.firstWhere((e) => e.isPrayer);
}

/// اسم جهة القبلة مكتوباً من درجتها من الشمال، بثماني جهات.
String qiblaDirectionName(double degrees) {
  const names = <String>[
    'الشمال',
    'الشمال الشرقي',
    'الشرق',
    'الجنوب الشرقي',
    'الجنوب',
    'الجنوب الغربي',
    'الغرب',
    'الشمال الغربي',
  ];
  final index = ((degrees % 360) / 45).round() % 8;
  return names[index];
}
