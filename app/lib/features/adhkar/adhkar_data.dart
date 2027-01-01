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
    return '${adhkarDigits(repeat)} مرات';
  }
  return '${adhkarDigits(repeat)} مرة';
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

/// أرقام عربية مشرقية (٠١٢٣…) كما في بقية التطبيق، فلا
/// تنعكس الأعداد ولا تختلط بعلاماتها في واجهة عربية.
String adhkarDigits(Object value) {
  const List<String> digits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  return value.toString().split('').map((String c) {
    final int? n = int.tryParse(c);
    return n == null ? c : digits[n];
  }).join();
}

/// تطبيع نص للبحث في الأذكار: بلا تشكيل ولا تطويل، وتوحيد
/// صور الألف والتاء المربوطة والألف المقصورة، فيجد المستخدم
/// الذكر بما يكتبه على لوحته لا بصيغته المشكولة وحدها.
String adhkarSearchKey(String text) {
  final StringBuffer out = StringBuffer();
  for (final int rune in text.runes) {
    if (rune >= 0x064B && rune <= 0x065F ||
        rune == 0x0670 ||
        rune >= 0x06D6 && rune <= 0x06ED ||
        rune == 0x0640) {
      continue;
    }
    out.writeCharCode(switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627, // آ أ إ ٱ ← ا
      0x0629 => 0x0647, // ة ← ه
      0x0649 => 0x064A, // ى ← ي
      0x0624 => 0x0648, // ؤ ← و
      0x0626 => 0x064A, // ئ ← ي
      _ => rune,
    });
  }
  return out.toString().toLowerCase();
}
