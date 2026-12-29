/// تسميات عرض الأذكار الحقيقية: أسماء الفئات الست مكتوبة بالعربية،
/// وذكر الوقت بحسب ساعة الجهاز، وعبارة التكرار والمصدر والدرجة
/// مكتوبة بجانب كل ذكر فلا يعتمد المعنى على رمز وحده.
library;

import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';

/// الفئات الست بترتيب عرضها دوائر في الشاشة.
const List<AdhkarCategory> kAdhkarCategoryOrder = <AdhkarCategory>[
  AdhkarCategory.morning,
  AdhkarCategory.evening,
  AdhkarCategory.afterPrayer,
  AdhkarCategory.sleep,
  AdhkarCategory.istighfar,
  AdhkarCategory.ruqyah,
];

/// اسم الفئة مكتوباً كما يظهر تحت دائرتها، من طبقة البيانات نفسها.
String adhkarCategoryLabel(AdhkarCategory category) => category.nameAr;

/// فئة ذكر الوقت وعنوانه بحسب ساعة الجهاز: صباحاً أو مساءً،
/// وفي بقية اليوم الاستغفار.
({String title, AdhkarCategory category}) adhkarOfTheTime(DateTime now) {
  if (now.hour >= 4 && now.hour < 12) {
    return (title: 'ذكر الصباح', category: AdhkarCategory.morning);
  }
  if (now.hour >= 16 && now.hour < 22) {
    return (title: 'ذكر المساء', category: AdhkarCategory.evening);
  }
  return (title: 'ذكر الوقت', category: AdhkarCategory.istighfar);
}

/// عبارة عدد التكرار مكتوبة: مرة واحدة، مرتين، ثلاث مرات، مئة مرة.
String repeatLabel(int repeat) {
  if (repeat <= 1) {
    return 'مرة واحدة';
  }
  if (repeat == 2) {
    return 'مرتين';
  }
  if (repeat <= 10) {
    return '$repeat مرات';
  }
  return '$repeat مرة';
}

/// سطر المصدر والدرجة مكتوباً. الدرجة «—» في البيانات تعني غير
/// مثبتة عندنا فلا تعرض درجة مدّعاة، ويبقى المصدر مكتوباً وحده.
String dhikrSourceLine(Dhikr dhikr) {
  final grade = dhikr.grade.trim();
  final parts = <String>[
    if (dhikr.source.trim().isNotEmpty) 'المصدر: ${dhikr.source.trim()}',
    if (grade.isNotEmpty && grade != '—') 'الدرجة: $grade',
  ];
  return parts.join(' · ');
}
