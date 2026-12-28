/// المناسبات الإسلامية بتواريخها الهجرية الثابتة، واقتراحات
/// صيام الأيام البيض والاثنين والخميس، كلها بحساب محلي خالص
/// على [HijriDate] الحسابي الجدولي.
///
/// كل تاريخ هنا ثابت في شهره ويومه الهجريين، والميلادي المقابل
/// محسوب لا مخزن. ولأن الحساب جدولي لا رؤية هلال، قد يتقدم
/// الموعد المعروض عن الإعلان الرسمي في بلد ما أو يتأخر عنه
/// بيوم؛ تحمل كل مناسبة [IslamicOccasion.sightingNoteAr] حتى
/// تعرضه الواجهة ولا ينسى في موضع.
library;

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';

/// أنواع المناسبات الثابتة في السنة الهجرية.
enum IslamicOccasionKind {
  /// ١ محرم: رأس السنة الهجرية.
  hijriNewYear,

  /// ١٠ محرم: عاشوراء.
  ashura,

  /// ١٢ ربيع الأول: المولد النبوي الشريف.
  mawlid,

  /// ١ رمضان: بداية شهر رمضان.
  ramadanStart,

  /// ١ شوال: عيد الفطر.
  eidAlFitr,

  /// ٩ ذو الحجة: يوم عرفة.
  arafah,

  /// ١٠ ذو الحجة: عيد الأضحى.
  eidAlAdha,
}

/// مناسبة واحدة في سنة هجرية بعينها، بتاريخيها الهجري والميلادي.
class IslamicOccasion {
  /// ينشئ مناسبة من تعريفها الثابت وسنتها الهجرية.
  IslamicOccasion({
    required this.kind,
    required this.nameAr,
    required this.hijriDate,
    required this.descriptionAr,
    this.extraNoteAr,
  });

  /// نوع المناسبة، لاختيار أيقونتها وترتيبها في الواجهة.
  final IslamicOccasionKind kind;

  /// اسم المناسبة بالعربية.
  final String nameAr;

  /// تاريخها الهجري الحسابي في سنتها.
  final HijriDate hijriDate;

  /// وصف قصير وقور لما هي المناسبة.
  final String descriptionAr;

  /// تنبيه إضافي خاص بمناسبة بعينها، كاختلاف المولد، إن وجد.
  final String? extraNoteAr;

  /// اليوم الميلادي المقابل، بتوقيت UTC عند منتصف الليل.
  DateTime get gregorianDate => hijriDate.toGregorian();

  /// تنبيه اختلاف الرؤية الذي يرافق كل مناسبة معروضة.
  static const String sightingNoteAr =
      'التاريخ محسوب حساباً هجرياً، وقد يتقدم عن رؤية الهلال '
      'أو الإعلان الرسمي في بلدك أو يتأخر عنه بيوم واحد؛ '
      'فاعتمد إعلان بلدك في الصيام والعيد.';

  /// الأيام المتبقية من يوم [from] حتى المناسبة:
  /// صفر إن كانت اليوم، وموجب إن كانت قادمة.
  int daysUntil(DateTime from) => daysBetweenDates(from, gregorianDate);

  /// العد التنازلي بالعربية من يوم [from]، مثل «بعد ٣٢ يوماً».
  String countdownAr(DateTime from) => countdownLabelAr(daysUntil(from));

  @override
  String toString() => 'IslamicOccasion($nameAr, $hijriDate)';
}

/// تعريف مناسبة ثابتة: شهرها ويومها واسمها ووصفها.
class _OccasionDefinition {
  const _OccasionDefinition(
    this.kind,
    this.month,
    this.day,
    this.nameAr,
    this.descriptionAr, [
    this.extraNoteAr,
  ]);

  final IslamicOccasionKind kind;
  final int month;
  final int day;
  final String nameAr;
  final String descriptionAr;
  final String? extraNoteAr;
}

/// المناسبات السبع الثابتة مرتبة بترتيب وقوعها في السنة الهجرية.
const List<_OccasionDefinition> _definitions = <_OccasionDefinition>[
  _OccasionDefinition(
    IslamicOccasionKind.hijriNewYear,
    1,
    1,
    'رأس السنة الهجرية',
    'غرّة محرم وبداية سنة هجرية جديدة.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.ashura,
    1,
    10,
    'عاشوراء',
    'اليوم العاشر من محرم، وصيامه مستحب.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.mawlid,
    3,
    12,
    'المولد النبوي الشريف',
    'ذكرى مولد النبي محمد ﷺ في ربيع الأول.',
    'تاريخ المولد وطريقة إحيائه محل اختلاف بين أهل العلم والبلدان؛ '
        'يعرض هنا بالتاريخ المشهور ١٢ ربيع الأول دون جزم، '
        'فخذ بما تعتمده جهتك الموثوقة في بلدك.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.ramadanStart,
    9,
    1,
    'بداية رمضان',
    'غرّة شهر رمضان المبارك، شهر الصيام والقيام.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.eidAlFitr,
    10,
    1,
    'عيد الفطر',
    'غرّة شوال، عيد المسلمين بعد صيام رمضان.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.arafah,
    12,
    9,
    'يوم عرفة',
    'التاسع من ذي الحجة، وصيامه لغير الحاج مستحب.',
  ),
  _OccasionDefinition(
    IslamicOccasionKind.eidAlAdha,
    12,
    10,
    'عيد الأضحى',
    'العاشر من ذي الحجة، عيد النحر والأضاحي.',
  ),
];

/// مناسبات سنة هجرية كاملة، مرتبة من أول السنة إلى آخرها.
List<IslamicOccasion> occasionsInHijriYear(int hijriYear) {
  return <IslamicOccasion>[
    for (final _OccasionDefinition definition in _definitions)
      IslamicOccasion(
        kind: definition.kind,
        nameAr: definition.nameAr,
        hijriDate: HijriDate(hijriYear, definition.month, definition.day),
        descriptionAr: definition.descriptionAr,
        extraNoteAr: definition.extraNoteAr,
      ),
  ];
}

/// المناسبة الثابتة الواقعة في يوم هجري بعينه، إن وجدت.
IslamicOccasion? occasionOnHijriDate(HijriDate date) {
  for (final IslamicOccasion occasion in occasionsInHijriYear(date.year)) {
    if (occasion.hijriDate == date) {
      return occasion;
    }
  }
  return null;
}

/// المناسبات القادمة من يوم [from] فصاعداً، شاملة مناسبة اليوم
/// إن وجدت، مرتبة بالأقرب، بعدد [limit] افتراضياً سبعاً
/// فيغطي العرض سنة هجرية كاملة تقريباً.
List<IslamicOccasion> upcomingOccasions(
  DateTime from, {
  int limit = 7,
}) {
  if (limit < 1) {
    throw ArgumentError.value(limit, 'limit', 'العدد لا يقل عن ١');
  }
  final DateTime start = dateOnlyUtc(from);
  final int startYear = HijriDate.fromGregorian(start).year;
  final List<IslamicOccasion> all = <IslamicOccasion>[
    for (int year = startYear; year <= startYear + 2; year++)
      ...occasionsInHijriYear(year),
  ]..sort(
      (IslamicOccasion a, IslamicOccasion b) =>
          a.hijriDate.compareTo(b.hijriDate),
    );
  return all
      .where(
        (IslamicOccasion occasion) => !occasion.gregorianDate.isBefore(start),
      )
      .take(limit)
      .toList();
}

/// أقرب مناسبة قادمة من يوم [from]، شاملة مناسبة اليوم.
IslamicOccasion nextOccasion(DateTime from) =>
    upcomingOccasions(from, limit: 1).first;

/// هل يحرم صيام هذا اليوم الهجري؟ عيد الفطر، وعيد الأضحى،
/// وأيام التشريق الثلاثة بعده (١١ و١٢ و١٣ ذو الحجة).
/// اقتراحات الصيام تتخطى هذه الأيام دائماً فلا تعرض صيامها أبداً.
bool isFastingProhibited(HijriDate date) {
  if (date.month == 10 && date.day == 1) {
    return true;
  }
  return date.month == 12 && date.day >= 10 && date.day <= 13;
}

/// فترة الأيام البيض: ١٣ و١٤ و١٥ من شهر هجري واحد.
class WhiteDaysPeriod {
  /// ينشئ فترة أيام بيض من سنتها وشهرها الهجريين.
  WhiteDaysPeriod({required this.hijriYear, required this.hijriMonth})
      : dates = <HijriDate>[
          HijriDate(hijriYear, hijriMonth, 13),
          HijriDate(hijriYear, hijriMonth, 14),
          HijriDate(hijriYear, hijriMonth, 15),
        ];

  /// السنة الهجرية للفترة.
  final int hijriYear;

  /// الشهر الهجري للفترة، من ١ إلى ١٢.
  final int hijriMonth;

  /// أيام الفترة الثلاثة هجرياً: ١٣ ثم ١٤ ثم ١٥.
  final List<HijriDate> dates;

  /// اسم شهر الفترة بالعربية.
  String get monthNameAr => hijriMonthNamesAr[hijriMonth - 1];

  /// أول أيام الفترة ميلادياً.
  DateTime get startGregorian => dates.first.toGregorian();

  /// آخر أيام الفترة ميلادياً.
  DateTime get endGregorian => dates.last.toGregorian();

  /// الأيام التي يصام فيها فعلاً من الفترة: كلها إلا ١٣ ذي الحجة،
  /// فهو من أيام التشريق التي لا تصام، فيبقى ١٤ و١٥.
  List<HijriDate> get fastableDates =>
      dates.where((HijriDate date) => !isFastingProhibited(date)).toList();

  /// هل يوم [from] داخل هذه الفترة الآن؟
  bool contains(DateTime from) {
    final DateTime day = dateOnlyUtc(from);
    return !day.isBefore(startGregorian) && !day.isAfter(endGregorian);
  }

  /// الأيام المتبقية حتى أول يوم يصام من الفترة من يوم [from]:
  /// صفر إن كان اليوم، وسالب إن بدأت الفترة ومضى أولها.
  int daysUntilStart(DateTime from) =>
      daysBetweenDates(from, fastableDates.first.toGregorian());

  /// تنبيه خاص بالفترة إن وجد: تشريق ذي الحجة أو رمضان.
  String? get noteAr {
    if (hijriMonth == 12) {
      return 'الثالث عشر من ذي الحجة من أيام التشريق فلا يصام؛ '
          'يصام الرابع عشر والخامس عشر.';
    }
    if (hijriMonth == 9) {
      return 'أيام بيض رمضان داخلة في صيام الشهر نفسه.';
    }
    return null;
  }
}

/// فترة الأيام البيض الحالية إن كان يوم [from] فيها،
/// وإلا أقرب فترة قادمة بعدها.
WhiteDaysPeriod nextWhiteDays(DateTime from) {
  final HijriDate today = HijriDate.fromGregorian(dateOnlyUtc(from));
  if (today.day <= 15) {
    return WhiteDaysPeriod(hijriYear: today.year, hijriMonth: today.month);
  }
  if (today.month == 12) {
    return WhiteDaysPeriod(hijriYear: today.year + 1, hijriMonth: 1);
  }
  return WhiteDaysPeriod(hijriYear: today.year, hijriMonth: today.month + 1);
}

/// يوم صيام مقترح واحد، اثنيناً كان أو خميساً، بتاريخيه.
class WeekdayFast {
  /// ينشئ اقتراح صيام من يومه الميلادي.
  WeekdayFast(this.gregorianDate)
      : hijriDate = HijriDate.fromGregorian(gregorianDate);

  /// اليوم الميلادي، بتوقيت UTC عند منتصف الليل.
  final DateTime gregorianDate;

  /// اليوم الهجري المقابل.
  final HijriDate hijriDate;

  /// اسم اليوم بالعربية: الاثنين أو الخميس.
  String get weekdayNameAr => weekdayNamesAr[gregorianDate.weekday - 1];

  /// الأيام المتبقية من يوم [from] حتى هذا اليوم.
  int daysUntil(DateTime from) => daysBetweenDates(from, gregorianDate);

  /// العد التنازلي بالعربية من يوم [from].
  String countdownAr(DateTime from) => countdownLabelAr(daysUntil(from));
}

/// أقرب أيام اثنين وخميس يصام فيها من يوم [from] فصاعداً،
/// شاملة اليوم إن كان اثنيناً أو خميساً يصام، بعدد [count].
///
/// تتخطى الأيام المحرمة الصيام (العيدان والتشريق) فلا تقترحها
/// أبداً، وإن وقع الاثنين أو الخميس في رمضان بقي معروضاً
/// لأنه يوم من صيام الشهر، وتنبه الواجهة إلى ذلك.
List<WeekdayFast> upcomingMondayThursdayFasts(
  DateTime from, {
  int count = 2,
}) {
  if (count < 1) {
    throw ArgumentError.value(count, 'count', 'العدد لا يقل عن ١');
  }
  final List<WeekdayFast> result = <WeekdayFast>[];
  DateTime day = dateOnlyUtc(from);
  // سقف بحث واسع يكفي لتجاوز أي عيد وتشريق متتابعين بلا حلقة لا تنتهي.
  for (int scanned = 0; scanned < 400 && result.length < count; scanned++) {
    final bool isMondayOrThursday =
        day.weekday == DateTime.monday || day.weekday == DateTime.thursday;
    if (isMondayOrThursday &&
        !isFastingProhibited(HijriDate.fromGregorian(day))) {
      result.add(WeekdayFast(day));
    }
    day = day.add(const Duration(days: 1));
  }
  return result;
}
