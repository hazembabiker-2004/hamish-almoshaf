/// نماذج «وضع رمضان» وحساباته — محلية خالصة بلا حساب وبلا عقاب.
///
/// كل شيء هنا يعيد استعمال الموجود ولا يكرره: التاريخ الهجري من
/// [HijriDate] الحسابي الجدولي في `core/calendar`، ومواقيت الإفطار
/// والإمساك من [PrayerTimes] المحسوبة على الهاتف في
/// `core/data/prayer`، ومفاتيح الأيام من `wird_models` نفسها.
/// الحساب الجدولي قد يختلف عن رؤية الهلال أو إعلان البلد بيوم؛
/// الواجهة تعرض تنبيه الرؤية دائماً ولا تقدم هذا بديلاً عنه.
library;

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_calculator.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart'
    show kTotalPages, wirdDayKey;

/// شهر رمضان في التقويم الهجري.
const int kRamadanMonth = 9;

/// أيام رمضان حسابياً: شهر فردي فطوله ثلاثون في الجدولي دائماً.
/// الرؤية قد تجعله تسعة وعشرين، وإعلان البلد هو المعتمد.
const int kRamadanDays = 30;

/// حالة رمضان في لحظة ما: هل نحن فيه، وكم بقي له أو منه.
final class RamadanStatus {
  RamadanStatus._({
    required this.hijriToday,
    required this.isRamadan,
    required this.dayOfRamadan,
    required this.daysUntilRamadan,
    required this.ramadanYear,
  });

  /// الحالة من لحظة الجهاز المحلية، بتاريخها الهجري الحسابي.
  factory RamadanStatus.of(DateTime now) {
    final HijriDate today = HijriDate.fromGregorian(now);
    if (today.month == kRamadanMonth) {
      return RamadanStatus._(
        hijriToday: today,
        isRamadan: true,
        dayOfRamadan: today.day,
        daysUntilRamadan: 0,
        ramadanYear: today.year,
      );
    }
    final int year = today.month < kRamadanMonth ? today.year : today.year + 1;
    final HijriDate start = HijriDate(year, kRamadanMonth, 1);
    return RamadanStatus._(
      hijriToday: today,
      isRamadan: false,
      dayOfRamadan: null,
      daysUntilRamadan: start.differenceInDays(today),
      ramadanYear: year,
    );
  }

  /// تاريخ اليوم الهجري الحسابي.
  final HijriDate hijriToday;

  /// هل اليوم داخل رمضان حسابياً؟ عندها يظهر الوضع تلقائياً.
  final bool isRamadan;

  /// يوم رمضان الحالي ١..٣٠، وفارغ خارج الشهر.
  final int? dayOfRamadan;

  /// أيام بقيت حتى غرّة رمضان القادم، صفر داخل الشهر.
  final int daysUntilRamadan;

  /// سنة رمضان الحالي أو القادم هجرياً، مفتاح تتبع الصيام.
  final int ramadanYear;

  /// غرّة رمضان الحالي أو القادم هجرياً.
  HijriDate get ramadanStart => HijriDate(ramadanYear, kRamadanMonth, 1);

  /// أيام بقيت من الشهر شاملة اليوم، صفر خارج رمضان.
  int get daysLeftInRamadan => isRamadan ? kRamadanDays - dayOfRamadan! + 1 : 0;

  /// هل نحن في العشر الأواخر؟
  bool get isLastTenNights => isRamadan && dayOfRamadan! >= 21;

  /// هل الليلة القادمة وترية من العشر الأواخر (٢١، ٢٣، ٢٥، ٢٧، ٢٩)؟
  bool get isOddNightOfLastTen => isLastTenNights && dayOfRamadan!.isOdd;

  /// هل وضع رمضان ظاهر الآن: تلقائياً في الشهر، أو بتجربة يدوية؟
  bool isActive({required bool manualTrial}) => isRamadan || manualTrial;

  /// سطر حالة قصير للبطاقة والشاشة.
  String get headlineAr {
    if (isRamadan) {
      return 'اليوم ${arabicIndicDigits(dayOfRamadan!)} من رمضان '
          '${arabicIndicDigits(ramadanYear)}هـ';
    }
    return 'رمضان ${arabicIndicDigits(ramadanYear)}هـ '
        '${countdownLabelAr(daysUntilRamadan)}';
  }
}

/// جزء اليوم المقترح لورد رمضان: جزء لكل يوم من أيام الشهر.
int juzForRamadanDay(int dayOfRamadan) => dayOfRamadan.clamp(1, kRamadanDays);

/// صفحات جزء تقريباً في مصحف المدينة (٦٠٤ صفحات على ثلاثين جزءاً).
/// حدود الأجزاء الحقيقية تتفاوت صفحة أو صفحتين، فالعرض يقول «نحو».
(int, int) pagesForJuz(int juz) {
  final int clamped = juz.clamp(1, kRamadanDays);
  final int start = ((clamped - 1) * kTotalPages) ~/ kRamadanDays + 1;
  final int end = (clamped * kTotalPages) ~/ kRamadanDays;
  return (start, end);
}

/// ما يعدّ له العدّاد الآن: إفطار عند المغرب أو إمساك عند الفجر.
enum RamadanCountdownKind {
  /// الإفطار عند مغرب اليوم.
  iftar('الإفطار'),

  /// الإمساك عند فجر اليوم أو الغد.
  imsak('الإمساك');

  const RamadanCountdownKind(this.nameAr);

  /// الاسم كما يعرض للمستخدم.
  final String nameAr;
}

/// موعد الإفطار أو الإمساك القادم من مواقيت محلية محسوبة.
final class RamadanCountdown {
  const RamadanCountdown({required this.kind, required this.at});

  /// نوع الموعد القادم.
  final RamadanCountdownKind kind;

  /// لحظته على ساعة المدينة المختارة.
  final DateTime at;

  /// المتبقي من [now] حتى الموعد، ولا يقل عن صفر.
  Duration remaining(DateTime now) {
    final Duration left = at.difference(now);
    return left.isNegative ? Duration.zero : left;
  }
}

/// الموعد القادم من مواقيت اليوم والغد المحسوبتين محلياً:
/// قبل فجر اليوم فالإمساك، وبين الفجر والمغرب فالإفطار،
/// وبعد المغرب فإمساك الغد. الإمساك هنا عند الفجر المحسوب نفسه،
/// بلا دقائق احتياط مخترعة؛ إعلان البلد وجدوله معتمدان.
RamadanCountdown nextRamadanCountdown({
  required DateTime now,
  required PrayerTimes today,
  required PrayerTimes tomorrow,
}) {
  if (now.isBefore(today.fajr)) {
    return RamadanCountdown(kind: RamadanCountdownKind.imsak, at: today.fajr);
  }
  if (now.isBefore(today.maghrib)) {
    return RamadanCountdown(
      kind: RamadanCountdownKind.iftar,
      at: today.maghrib,
    );
  }
  return RamadanCountdown(
    kind: RamadanCountdownKind.imsak,
    at: tomorrow.fajr,
  );
}

/// صياغة مدة متبقية بالعربية: «٥ ساعات و٢٣ دقيقة»، «٤٥ دقيقة».
String formatRemainingAr(Duration remaining) {
  final int totalMinutes = remaining.inMinutes;
  if (totalMinutes < 1) {
    return 'أقل من دقيقة';
  }
  final int hours = totalMinutes ~/ 60;
  final int minutes = totalMinutes % 60;
  String hourPart() {
    if (hours == 1) {
      return 'ساعة';
    }
    if (hours == 2) {
      return 'ساعتان';
    }
    if (hours <= 10) {
      return '${arabicIndicDigits(hours)} ساعات';
    }
    return '${arabicIndicDigits(hours)} ساعة';
  }

  String minutePart() {
    if (minutes == 1) {
      return 'دقيقة';
    }
    if (minutes == 2) {
      return 'دقيقتان';
    }
    if (minutes <= 10) {
      return '${arabicIndicDigits(minutes)} دقائق';
    }
    return '${arabicIndicDigits(minutes)} دقيقة';
  }

  if (hours == 0) {
    return minutePart();
  }
  if (minutes == 0) {
    return hourPart();
  }
  return '${hourPart()} و${minutePart()}';
}

/// ساعة مكتوبة بأرقام عربية وصباحاً/مساءً، مثل «٦:٠٥ مساءً».
String formatClockAr(DateTime moment) {
  final int hour12 = moment.hour % 12 == 0 ? 12 : moment.hour % 12;
  final String minute = moment.minute.toString().padLeft(2, '0');
  final String period = moment.hour < 12 ? 'صباحاً' : 'مساءً';
  return '${arabicIndicDigits(hour12)}:${arabicIndicDigits(minute)} $period';
}

/// علامة يوم في تتبع الصيام: صائم، أو معذور، أو بلا تسجيل.
/// لا علامة عقاب ولا تصفير؛ ما لم يسجل يبقى هادئاً كما هو.
enum FastMark {
  /// لم يسجل شيء لهذا اليوم بعد.
  none('بلا تسجيل'),

  /// صام هذا اليوم، تقبل الله.
  fasted('صائم'),

  /// أفطر لعذر، والقضاء على مهل بلا لوم.
  excused('معذور');

  const FastMark(this.nameAr);

  /// الاسم كما يعرض للمستخدم.
  final String nameAr;

  /// العلامة التالية عند النقر على اليوم: تدور بهدوء وتعود للفراغ.
  FastMark get next => switch (this) {
        FastMark.none => FastMark.fasted,
        FastMark.fasted => FastMark.excused,
        FastMark.excused => FastMark.none,
      };
}

/// حالة وضع رمضان المحفوظة على الهاتف وحده: تجربة يدوية،
/// وتتبع صيام كل سنة هجرية بأيامها، وصيام أيام التجربة خارج
/// الشهر بمفاتيح ميلادية منفصلة فلا تختلط بسجل رمضان الحقيقي.
final class RamadanState {
  const RamadanState({
    this.manualTrial = false,
    this.fastedDays = const <int, Set<int>>{},
    this.excusedDays = const <int, Set<int>>{},
    this.trialFastedDates = const <String>{},
  });

  /// قراءة متسامحة: الناقص والمشوّه يعود لافتراضي آمن بلا انهيار.
  factory RamadanState.fromJson(Map<String, Object?> json) {
    return RamadanState(
      manualTrial: json['manualTrial'] == true,
      fastedDays: _parseDayMap(json['fastedDays']),
      excusedDays: _parseDayMap(json['excusedDays']),
      trialFastedDates: _parseDateSet(json['trialFastedDates']),
    );
  }

  /// هل فعّل صاحب الهاتف وضع رمضان يدوياً للتجربة خارج الشهر؟
  final bool manualTrial;

  /// أيام صيام مسجلة بسنواتها الهجرية: سنة -> أيام رمضان ١..٣٠.
  final Map<int, Set<int>> fastedDays;

  /// أيام عذر مسجلة بسنواتها الهجرية، بلا لوم ولا عقاب.
  final Map<int, Set<int>> excusedDays;

  /// أيام صيام تجريبية خارج رمضان بمفتاح YYYY-MM-DD، منفصلة تماماً.
  final Set<String> trialFastedDates;

  /// إصدار صيغة الحفظ المحلي.
  static const int storageVersion = 1;

  /// علامة يوم رمضاني بعينه.
  FastMark markFor(int hijriYear, int day) {
    if (fastedDays[hijriYear]?.contains(day) ?? false) {
      return FastMark.fasted;
    }
    if (excusedDays[hijriYear]?.contains(day) ?? false) {
      return FastMark.excused;
    }
    return FastMark.none;
  }

  /// كم يوماً صام في رمضان سنة بعينها.
  int fastedCount(int hijriYear) => fastedDays[hijriYear]?.length ?? 0;

  /// كم يوم عذر سجل في رمضان سنة بعينها.
  int excusedCount(int hijriYear) => excusedDays[hijriYear]?.length ?? 0;

  /// هل سجل صيام اليوم تجربة خارج الشهر؟
  bool trialFastedOn(DateTime day) =>
      trialFastedDates.contains(wirdDayKey(day));

  RamadanState copyWith({
    bool? manualTrial,
    Map<int, Set<int>>? fastedDays,
    Map<int, Set<int>>? excusedDays,
    Set<String>? trialFastedDates,
  }) {
    return RamadanState(
      manualTrial: manualTrial ?? this.manualTrial,
      fastedDays: fastedDays ?? this.fastedDays,
      excusedDays: excusedDays ?? this.excusedDays,
      trialFastedDates: trialFastedDates ?? this.trialFastedDates,
    );
  }

  /// حالة بعد وضع علامة يوم رمضاني، و[FastMark.none] يمسحها بهدوء.
  RamadanState withMark(int hijriYear, int day, FastMark mark) {
    final Map<int, Set<int>> fasted = _copyDayMap(fastedDays);
    final Map<int, Set<int>> excused = _copyDayMap(excusedDays);
    fasted[hijriYear]?.remove(day);
    excused[hijriYear]?.remove(day);
    if (mark == FastMark.fasted) {
      (fasted[hijriYear] ??= <int>{}).add(day);
    }
    if (mark == FastMark.excused) {
      (excused[hijriYear] ??= <int>{}).add(day);
    }
    fasted.removeWhere((int year, Set<int> days) => days.isEmpty);
    excused.removeWhere((int year, Set<int> days) => days.isEmpty);
    return copyWith(
      fastedDays: Map<int, Set<int>>.unmodifiable(fasted),
      excusedDays: Map<int, Set<int>>.unmodifiable(excused),
    );
  }

  /// حالة بعد تبديل صيام يوم تجريبي خارج الشهر.
  RamadanState withTrialFasted(DateTime day, bool fasted) {
    final Set<String> next = Set<String>.of(trialFastedDates);
    if (fasted) {
      next.add(wirdDayKey(day));
    } else {
      next.remove(wirdDayKey(day));
    }
    // سجل تجربة قصير يكفي؛ الأقدم يخرج بهدوء بعد سنة وشهر.
    if (next.length > 400) {
      final List<String> keys = next.toList()..sort();
      next.removeAll(keys.take(next.length - 400));
    }
    return copyWith(trialFastedDates: Set<String>.unmodifiable(next));
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'version': storageVersion,
        'manualTrial': manualTrial,
        'fastedDays': <String, Object?>{
          for (final MapEntry<int, Set<int>> entry in fastedDays.entries)
            '${entry.key}': (entry.value.toList()..sort()),
        },
        'excusedDays': <String, Object?>{
          for (final MapEntry<int, Set<int>> entry in excusedDays.entries)
            '${entry.key}': (entry.value.toList()..sort()),
        },
        'trialFastedDates': (trialFastedDates.toList()..sort()),
      };
}

Map<int, Set<int>> _copyDayMap(Map<int, Set<int>> source) {
  return <int, Set<int>>{
    for (final MapEntry<int, Set<int>> entry in source.entries)
      entry.key: Set<int>.of(entry.value),
  };
}

Map<int, Set<int>> _parseDayMap(Object? raw) {
  if (raw is! Map) {
    return const <int, Set<int>>{};
  }
  final Map<int, Set<int>> result = <int, Set<int>>{};
  for (final MapEntry<Object?, Object?> entry in raw.entries) {
    final int? year =
        entry.key is String ? int.tryParse(entry.key! as String) : null;
    final Object? days = entry.value;
    if (year == null || year < 1 || days is! List) {
      continue;
    }
    final Set<int> parsed = <int>{
      for (final Object? day in days)
        if (day is num && day.round() >= 1 && day.round() <= kRamadanDays)
          day.round(),
    };
    if (parsed.isNotEmpty) {
      result[year] = Set<int>.unmodifiable(parsed);
    }
  }
  return Map<int, Set<int>>.unmodifiable(result);
}

Set<String> _parseDateSet(Object? raw) {
  if (raw is! List) {
    return const <String>{};
  }
  return Set<String>.unmodifiable(<String>{
    for (final Object? item in raw)
      if (item is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(item)) item,
  });
}
