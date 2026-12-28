/// تحويل هجري حسابي خالص يعمل على الهاتف وحده، بلا أي مصدر خارجي.
///
/// الخوارزمية هي التقويم الهجري الحسابي الجدولي المدني
/// (Tabular / Arithmetical Islamic Calendar) المعروف في المراجع:
///
/// * البداية (Epoch): ١ محرم ١ هـ = رقم اليوم اليولياني 1948440،
///   وهو ١٩ يوليو ٦٢٢م بالتقويم الغريغوري الاستباقي
///   (١٦ يوليو ٦٢٢م باليولياني).
/// * الشهور تتناوب ٣٠ و٢٩ يوماً: الفردية ٣٠ والزوجية ٢٩،
///   وذو الحجة ٣٠ في السنة الكبيسة فقط.
/// * السنة ٣٥٤ يوماً، و٣٥٥ في الكبيسة. في كل دورة ٣٠ سنة
///   ١١ سنة كبيسة هي السنوات ذات الباقي
///   ٢، ٥، ٧، ١٠، ١٣، ١٦، ١٨، ٢١، ٢٤، ٢٦، ٢٩
///   عند القسمة على ٣٠، فيكون طول الدورة 10631 يوماً.
/// * التحويل يمر برقم اليوم اليولياني (JDN) في الاتجاهين،
///   بصيغ فليغل–فان فلاندرن للغريغوري.
///
/// تنبيه الدقة بصدق: هذا حساب جدولي ثابت، لا رؤية هلال.
/// قد يتقدم عن الرؤية أو الإعلان الرسمي في بلد ما أو يتأخر عنه
/// بيوم واحد؛ فمثلاً وافق الحساب بداية رمضان ١٤٤٥ و١٤٤٦
/// المعلنة، وتأخر بيوم عن عيد الأضحى المعلن فيهما.
/// لذلك تعرض الواجهة تنبيهاً دائماً باعتماد إعلان البلد
/// في الصيام والعيد، ولا يقدم هذا الحساب بديلاً عنه.
library;

import 'package:flutter/foundation.dart' show immutable;

/// أسماء الشهور الهجرية بالترتيب من محرم إلى ذي الحجة.
const List<String> hijriMonthNamesAr = <String>[
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

/// أسماء الشهور الميلادية بالعربية من يناير إلى ديسمبر.
const List<String> gregorianMonthNamesAr = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// أسماء أيام الأسبوع بدءاً من الاثنين، بترتيب [DateTime.weekday].
const List<String> weekdayNamesAr = <String>[
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// يحول أرقام النص إلى أرقام عربية مشرقية (٠١٢٣٤٥٦٧٨٩).
String arabicIndicDigits(Object value) {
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
  return value.toString().split('').map((String ch) {
    final int? digit = int.tryParse(ch);
    return digit == null ? ch : digits[digit];
  }).join();
}

/// تاريخ هجري حسابي واحد، بقيمة ثابتة لا تتغير بعد إنشائه.
@immutable
class HijriDate implements Comparable<HijriDate> {
  /// ينشئ تاريخاً هجرياً ويرفض أي مكوّن خارج حدوده الحقيقية،
  /// كيوم ٣٠ في شهر طوله ٢٩ في تلك السنة.
  factory HijriDate(int year, int month, int day) {
    if (year < 1) {
      throw ArgumentError.value(year, 'year', 'السنة الهجرية تبدأ من ١');
    }
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'الشهر بين ١ و١٢');
    }
    final int maxDay = daysInMonth(year, month);
    if (day < 1 || day > maxDay) {
      throw ArgumentError.value(
        day,
        'day',
        'اليوم في هذا الشهر بين ١ و$maxDay',
      );
    }
    return HijriDate._(year, month, day);
  }

  const HijriDate._(this.year, this.month, this.day);

  /// رقم اليوم اليولياني لغرّة محرم سنة ١ هـ (البداية المدنية).
  static const int epochJdn = 1948440;

  /// طول دورة الثلاثين سنة بالأيام: ٣٠×٣٥٤ + ١١ يوماً كبيساً.
  static const int cycleDays = 10631;

  /// السنة الهجرية، من ١ فأعلى.
  final int year;

  /// الشهر الهجري، من ١ (محرم) إلى ١٢ (ذو الحجة).
  final int month;

  /// اليوم في الشهر، من ١ إلى ٢٩ أو ٣٠ بحسب الشهر والسنة.
  final int day;

  /// هل السنة الهجرية كبيسة (٣٥٥ يوماً وذو الحجة ٣٠)؟
  static bool isLeapYear(int year) => (11 * year + 14) % 30 < 11;

  /// عدد أيام السنة الهجرية: ٣٥٤ أو ٣٥٥ في الكبيسة.
  static int daysInYear(int year) => isLeapYear(year) ? 355 : 354;

  /// عدد أيام شهر هجري في سنة بعينها.
  static int daysInMonth(int year, int month) {
    if (month == 12) {
      return isLeapYear(year) ? 30 : 29;
    }
    return month.isOdd ? 30 : 29;
  }

  /// اسم الشهر بالعربية، مثل «رمضان».
  String get monthNameAr => hijriMonthNamesAr[month - 1];

  /// رقم اليوم اليولياني (JDN) لهذا التاريخ.
  ///
  /// الصيغة الجدولية المعروفة:
  /// `JDN = epoch - 1 + (y-1)×354 + ⌊(3+11y)/30⌋ + ⌈29.5×(m-1)⌉ + d`
  /// والحد الثالث يعدّ الأيام الكبيسة في السنوات المكتملة،
  /// والرابع أطوال الشهور المتناوبة قبل هذا الشهر.
  int get julianDayNumber {
    final int leapDays = (3 + 11 * year) ~/ 30;
    final int monthDays = (59 * (month - 1) + 1) ~/ 2;
    return epochJdn - 1 + (year - 1) * 354 + leapDays + monthDays + day;
  }

  /// التاريخ الهجري المقابل لرقم يوم يولياني.
  ///
  /// تقدير السنة من طول الدورة ثم ضبطها بخطوة أو خطوتين،
  /// ثم المشي في الشهور؛ فالنتيجة مضبوطة لا تقريبية.
  factory HijriDate.fromJulianDayNumber(int jdn) {
    if (jdn < epochJdn) {
      throw ArgumentError.value(
        jdn,
        'jdn',
        'قبل بداية التقويم الهجري الحسابي',
      );
    }
    int year = (30 * (jdn - epochJdn)) ~/ cycleDays + 1;
    while (HijriDate._(year + 1, 1, 1).julianDayNumber <= jdn) {
      year++;
    }
    while (HijriDate._(year, 1, 1).julianDayNumber > jdn) {
      year--;
    }
    int month = 1;
    while (
        month < 12 && HijriDate._(year, month + 1, 1).julianDayNumber <= jdn) {
      month++;
    }
    final int day = jdn - HijriDate._(year, month, 1).julianDayNumber + 1;
    return HijriDate._(year, month, day);
  }

  /// التاريخ الهجري المقابل ليوم ميلادي، بأخذ تاريخه المحلي
  /// كما هو وإهمال الساعة، لأن التقويم يتعامل بالأيام لا بالساعات.
  factory HijriDate.fromGregorian(DateTime date) {
    return HijriDate.fromJulianDayNumber(
      gregorianToJulianDayNumber(date.year, date.month, date.day),
    );
  }

  /// اليوم الميلادي المقابل، بتوقيت UTC عند منتصف الليل،
  /// حتى لا تزحزح المناطق الزمنية التاريخ يوماً.
  DateTime toGregorian() {
    final (int year, int month, int day) =
        julianDayNumberToGregorian(julianDayNumber);
    return DateTime.utc(year, month, day);
  }

  /// يوم الأسبوع بترتيب [DateTime.weekday]: الاثنين ١ والأحد ٧.
  int get weekday => toGregorian().weekday;

  /// اسم يوم الأسبوع بالعربية.
  String get weekdayNameAr => weekdayNamesAr[weekday - 1];

  /// التاريخ بعد إضافة أيام (أو طرحها بسالب) مع عبور الشهور والسنوات.
  HijriDate addDays(int days) =>
      HijriDate.fromJulianDayNumber(julianDayNumber + days);

  /// الفرق بالأيام بين هذا التاريخ و[other]: موجب إن كان هذا بعده.
  int differenceInDays(HijriDate other) =>
      julianDayNumber - other.julianDayNumber;

  /// هل هذا التاريخ قبل [other]؟
  bool isBefore(HijriDate other) => julianDayNumber < other.julianDayNumber;

  /// هل هذا التاريخ بعد [other]؟
  bool isAfter(HijriDate other) => julianDayNumber > other.julianDayNumber;

  /// صياغة عربية كاملة، مثل «الاثنين ١ رمضان ١٤٤٥ هـ»،
  /// أو بلا يوم الأسبوع إن طلب ذلك.
  String formatAr({bool withWeekday = true}) {
    final String date =
        '${arabicIndicDigits(day)} $monthNameAr ${arabicIndicDigits(year)} هـ';
    return withWeekday ? '$weekdayNameAr $date' : date;
  }

  @override
  int compareTo(HijriDate other) =>
      julianDayNumber.compareTo(other.julianDayNumber);

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => 'HijriDate($year-$month-$day)';
}

/// رقم اليوم اليولياني ليوم غريغوري (فليغل–فان فلاندرن).
int gregorianToJulianDayNumber(int year, int month, int day) {
  final int a = (14 - month) ~/ 12;
  final int y = year + 4800 - a;
  final int m = month + 12 * a - 3;
  return day +
      (153 * m + 2) ~/ 5 +
      365 * y +
      y ~/ 4 -
      y ~/ 100 +
      y ~/ 400 -
      32045;
}

/// اليوم الغريغوري (سنة، شهر، يوم) لرقم يوم يولياني.
(int, int, int) julianDayNumberToGregorian(int jdn) {
  final int l = jdn + 68569;
  final int n = (4 * l) ~/ 146097;
  final int l2 = l - (146097 * n + 3) ~/ 4;
  final int i = (4000 * (l2 + 1)) ~/ 1461001;
  final int l3 = l2 - (1461 * i) ~/ 4 + 31;
  final int k = (80 * l3) ~/ 2447;
  final int day = l3 - (2447 * k) ~/ 80;
  final int l4 = k ~/ 11;
  final int month = k + 2 - 12 * l4;
  final int year = 100 * (n - 49) + i + l4;
  return (year, month, day);
}

/// صياغة يوم ميلادي بالعربية، مثل «الاثنين ١١ مارس ٢٠٢٤م»،
/// أو بلا يوم الأسبوع إن طلب ذلك.
String formatGregorianAr(DateTime date, {bool withWeekday = true}) {
  final String text = '${arabicIndicDigits(date.day)} '
      '${gregorianMonthNamesAr[date.month - 1]} '
      '${arabicIndicDigits(date.year)}م';
  if (!withWeekday) {
    return text;
  }
  return '${weekdayNamesAr[date.weekday - 1]} $text';
}

/// التاريخ وحده من لحظة ما، بمنتصف ليل UTC، حتى تكون فروق
/// الأيام والعد التنازلي أعداداً صحيحة لا تتأثر بالساعة.
DateTime dateOnlyUtc(DateTime moment) =>
    DateTime.utc(moment.year, moment.month, moment.day);

/// عدد الأيام من يوم [from] إلى يوم [to]، بأخذ التاريخين فقط:
/// صفر إن كانا اليوم نفسه، وموجب إن كان [to] بعد [from].
int daysBetweenDates(DateTime from, DateTime to) =>
    dateOnlyUtc(to).difference(dateOnlyUtc(from)).inDays;

/// عدّ تنازلي عربي سليم الصياغة لعدد أيام متبقية:
/// «اليوم»، «غداً»، «بعد يومين»، «بعد ٣ أيام»، «بعد ١١ يوماً».
String countdownLabelAr(int daysRemaining) {
  if (daysRemaining < 0) {
    return 'مضى منذ ${arabicIndicDigits(-daysRemaining)} '
        '${-daysRemaining == 1 ? 'يوم' : 'أيام'}';
  }
  if (daysRemaining == 0) {
    return 'اليوم';
  }
  if (daysRemaining == 1) {
    return 'غداً';
  }
  if (daysRemaining == 2) {
    return 'بعد يومين';
  }
  if (daysRemaining <= 10) {
    return 'بعد ${arabicIndicDigits(daysRemaining)} أيام';
  }
  return 'بعد ${arabicIndicDigits(daysRemaining)} يوماً';
}
