/// نماذج الورد والختمة والحفظ وحساباتها — محلية خالصة بلا حساب.
///
/// كل شيء على الهاتف: لا خادم ولا تسجيل دخول. الحضور يُحسب بآخر
/// ٢٨ يوماً وفوات يوم لا يصفّر شيئاً ولا يعاقب؛ ما حضرته يبقى
/// محفوظاً في الشبكة حتى يخرج من نافذة الثمانية والعشرين بمرور
/// الزمن وحده. معرف الآية الشامل 1..6236 هو مفتاح المواضع كما في
/// بقية طبقة البيانات، وصفحة مصحف المدينة 1..604.
library;

/// عدد آيات المصحف كله.
const int kTotalAyahs = 6236;

/// عدد صفحات مصحف المدينة.
const int kTotalPages = 604;

/// نافذة شبكة الحضور بالأيام.
const int kPresenceWindowDays = 28;

/// وحدة هدف الورد اليومي.
enum WirdUnit {
  ayahs('ayahs'),
  pages('pages');

  const WirdUnit(this.storageValue);

  /// القيمة المخزنة في JSON المحلي.
  final String storageValue;

  static WirdUnit fromStorageValue(Object? value) {
    return value == pages.storageValue ? pages : ayahs;
  }
}

/// مفتاح يوم بصيغة YYYY-MM-DD بتوقيت الجهاز المحلي.
String wirdDayKey(DateTime day) {
  final String month = day.month.toString().padLeft(2, '0');
  final String dayOfMonth = day.day.toString().padLeft(2, '0');
  return '${day.year}-$month-$dayOfMonth';
}

/// قراءة مفتاح يوم، وفارغ إن كان مشوّهاً.
DateTime? parseWirdDayKey(String key) {
  final RegExpMatch? match =
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(key);
  if (match == null) {
    return null;
  }
  final int year = int.parse(match.group(1)!);
  final int month = int.parse(match.group(2)!);
  final int dayOfMonth = int.parse(match.group(3)!);
  final DateTime parsed = DateTime(year, month, dayOfMonth);
  if (parsed.year != year ||
      parsed.month != month ||
      parsed.day != dayOfMonth) {
    return null;
  }
  return parsed;
}

/// اليوم المحلي وحده بلا ساعة، لحساب الفروق بالأيام.
DateTime wirdDayOnly(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);

/// نشاط يوم واحد: ورد وختمة وحفظ، والحضور أيٌّ منها.
final class WirdDayRecord {
  const WirdDayRecord({
    this.wirdAyahs = 0,
    this.wirdPages = 0,
    this.khatmaAyahs = 0,
    this.hifzReviews = 0,
  });

  factory WirdDayRecord.fromJson(Map<String, Object?> json) {
    return WirdDayRecord(
      wirdAyahs: _clampedInt(json['wirdAyahs'], 0, kTotalAyahs),
      wirdPages: _clampedInt(json['wirdPages'], 0, kTotalPages),
      khatmaAyahs: _clampedInt(json['khatmaAyahs'], 0, kTotalAyahs),
      hifzReviews: _clampedInt(json['hifzReviews'], 0, 100000),
    );
  }

  /// آيات ورد قرئت ذلك اليوم.
  final int wirdAyahs;

  /// صفحات ورد قرئت ذلك اليوم.
  final int wirdPages;

  /// آيات ختمة قرئت ذلك اليوم.
  final int khatmaAyahs;

  /// مراجعات حفظ أُنجزت ذلك اليوم.
  final int hifzReviews;

  /// هل حضر صاحب اليوم بشيء من القرآن.
  bool get present =>
      wirdAyahs > 0 || wirdPages > 0 || khatmaAyahs > 0 || hifzReviews > 0;

  WirdDayRecord copyWith({
    int? wirdAyahs,
    int? wirdPages,
    int? khatmaAyahs,
    int? hifzReviews,
  }) {
    return WirdDayRecord(
      wirdAyahs: wirdAyahs ?? this.wirdAyahs,
      wirdPages: wirdPages ?? this.wirdPages,
      khatmaAyahs: khatmaAyahs ?? this.khatmaAyahs,
      hifzReviews: hifzReviews ?? this.hifzReviews,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'wirdAyahs': wirdAyahs,
        'wirdPages': wirdPages,
        'khatmaAyahs': khatmaAyahs,
        'hifzReviews': hifzReviews,
      };
}

/// الورد اليومي: هدف بالآيات أو الصفحات وموضع يتقدم بهدوء.
final class DailyWird {
  const DailyWird({
    this.unit = WirdUnit.ayahs,
    this.goalAyahs = 20,
    this.goalPages = 2,
    this.positionAyahId = 1,
    this.positionPage = 1,
    this.completions = 0,
  });

  factory DailyWird.fromJson(Map<String, Object?> json) {
    return DailyWird(
      unit: WirdUnit.fromStorageValue(json['unit']),
      goalAyahs: _clampedInt(json['goalAyahs'], 1, kTotalAyahs, fallback: 20),
      goalPages: _clampedInt(json['goalPages'], 1, kTotalPages, fallback: 2),
      positionAyahId:
          _clampedInt(json['positionAyahId'], 1, kTotalAyahs, fallback: 1),
      positionPage:
          _clampedInt(json['positionPage'], 1, kTotalPages, fallback: 1),
      completions: _clampedInt(json['completions'], 0, 100000),
    );
  }

  /// وحدة الهدف الحالية.
  final WirdUnit unit;

  /// هدف الآيات اليومي المحفوظ ولو كانت الوحدة صفحات.
  final int goalAyahs;

  /// هدف الصفحات اليومي المحفوظ ولو كانت الوحدة آيات.
  final int goalPages;

  /// الآية التالية في الورد، 1..6236، وتلفّ لأول المصحف بعد آخره.
  final int positionAyahId;

  /// الصفحة التالية في الورد، 1..604، وتلفّ لأول المصحف بعد آخره.
  final int positionPage;

  /// كم مرة أتمّ الورد المصحف كله وبدأ من جديد.
  final int completions;

  /// الهدف بوحدة اليوم الحالية.
  int get goal => unit == WirdUnit.ayahs ? goalAyahs : goalPages;

  DailyWird copyWith({
    WirdUnit? unit,
    int? goalAyahs,
    int? goalPages,
    int? positionAyahId,
    int? positionPage,
    int? completions,
  }) {
    return DailyWird(
      unit: unit ?? this.unit,
      goalAyahs: goalAyahs ?? this.goalAyahs,
      goalPages: goalPages ?? this.goalPages,
      positionAyahId: positionAyahId ?? this.positionAyahId,
      positionPage: positionPage ?? this.positionPage,
      completions: completions ?? this.completions,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'unit': unit.storageValue,
        'goalAyahs': goalAyahs,
        'goalPages': goalPages,
        'positionAyahId': positionAyahId,
        'positionPage': positionPage,
        'completions': completions,
      };
}

/// خطة ختمة بأيام: مقدار اليوم يحسب من الباقي على الأيام الباقية،
/// فإن فات يوم أعيد الحساب بهدوء على ما تبقى بلا لوم ولا تصفير.
final class KhatmaPlan {
  const KhatmaPlan({
    this.totalDays = 30,
    this.startDayKey,
    this.positionAyahId = 1,
    this.completedKhatmas = 0,
  });

  factory KhatmaPlan.fromJson(Map<String, Object?> json) {
    final Object? start = json['startDayKey'];
    return KhatmaPlan(
      totalDays: _clampedInt(json['totalDays'], 1, 3650, fallback: 30),
      startDayKey:
          start is String && parseWirdDayKey(start) != null ? start : null,
      positionAyahId:
          _clampedInt(json['positionAyahId'], 1, kTotalAyahs, fallback: 1),
      completedKhatmas: _clampedInt(json['completedKhatmas'], 0, 100000),
    );
  }

  /// أيام الخطة من بدايتها إلى تمامها.
  final int totalDays;

  /// يوم بدء الخطة بصيغة YYYY-MM-DD، وفارغ إن لم تبدأ بعد.
  final String? startDayKey;

  /// الآية التالية في الختمة، 1..6236.
  final int positionAyahId;

  /// ختمات أتمّها صاحبها قبل هذه.
  final int completedKhatmas;

  /// هل الخطة جارية.
  bool get started => startDayKey != null;

  /// آيات بقيت حتى آخر المصحف شاملة آية الموضع.
  int get remainingAyahs => kTotalAyahs - positionAyahId + 1;

  /// نسبة ما قُرئ من المصحف في هذه الختمة، 0..1.
  double get progress => (positionAyahId - 1) / kTotalAyahs;

  /// أيام انقضت منذ البدء قبل اليوم، ولا تقل عن صفر.
  int elapsedDays(DateTime today) {
    final DateTime? start =
        startDayKey == null ? null : parseWirdDayKey(startDayKey!);
    if (start == null) {
      return 0;
    }
    final int diff = wirdDayOnly(today).difference(start).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// أيام بقيت شاملة اليوم، ولا تقل عن يوم واحد ولو تأخر التمام.
  int daysLeft(DateTime today) {
    final int left = totalDays - elapsedDays(today);
    return left < 1 ? 1 : left;
  }

  /// مقدار اليوم بالآيات: الباقي مقسوماً على الأيام الباقية بسقف.
  int dailyAyahs(DateTime today) => (remainingAyahs / daysLeft(today)).ceil();

  /// مقدار الخطة بالصفحات في اليوم من أولها: 604 على أيامها بسقف.
  int get dailyPages => (kTotalPages / totalDays).ceil();

  /// يوم التمام المتوقع إن سار بمقدار اليوم من اليوم.
  DateTime expectedFinish(DateTime today) {
    final int amount = dailyAyahs(today);
    final int daysNeeded = (remainingAyahs / amount).ceil();
    return wirdDayOnly(today).add(Duration(days: daysNeeded - 1));
  }

  KhatmaPlan copyWith({
    int? totalDays,
    String? startDayKey,
    bool clearStart = false,
    int? positionAyahId,
    int? completedKhatmas,
  }) {
    return KhatmaPlan(
      totalDays: totalDays ?? this.totalDays,
      startDayKey: clearStart ? null : (startDayKey ?? this.startDayKey),
      positionAyahId: positionAyahId ?? this.positionAyahId,
      completedKhatmas: completedKhatmas ?? this.completedKhatmas,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'totalDays': totalDays,
        'startDayKey': startDayKey,
        'positionAyahId': positionAyahId,
        'completedKhatmas': completedKhatmas,
      };
}

/// درجات إتقان الحفظ من الجديد إلى المتقن.
enum HifzMastery {
  fresh('جديد'),
  learning('يُحفظ'),
  reviewing('يُراجَع'),
  mastered('متقن');

  const HifzMastery(this.label);

  /// اسم الدرجة للعرض.
  final String label;

  /// أيام حتى يحين وقت مراجعة لطيفة بعد آخر مراجعة.
  int get reviewAfterDays => switch (this) {
        HifzMastery.fresh => 1,
        HifzMastery.learning => 2,
        HifzMastery.reviewing => 7,
        HifzMastery.mastered => 30,
      };

  static HifzMastery fromIndex(Object? value) {
    final int index = _clampedInt(value, 0, values.length - 1);
    return values[index];
  }
}

/// مقطع حفظ مستهدف: سورة ومن آية وعدد آيات، بتكرار ومراجعة وإتقان.
final class HifzItem {
  const HifzItem({
    required this.id,
    required this.surahId,
    required this.fromAyah,
    required this.ayahCount,
    this.mastery = HifzMastery.fresh,
    this.repetitionsToday = 0,
    this.repetitionsDayKey,
    this.reviewCount = 0,
    this.lastReviewedDayKey,
    required this.createdDayKey,
  });

  factory HifzItem.fromJson(Map<String, Object?> json) {
    final Object? id = json['id'];
    final Object? repetitionsDay = json['repetitionsDayKey'];
    final Object? lastReviewed = json['lastReviewedDayKey'];
    final Object? created = json['createdDayKey'];
    return HifzItem(
      id: id is String && id.isNotEmpty ? id : 'hifz-restored',
      surahId: _clampedInt(json['surahId'], 1, 114, fallback: 1),
      fromAyah: _clampedInt(json['fromAyah'], 1, 286, fallback: 1),
      ayahCount: _clampedInt(json['ayahCount'], 1, 286, fallback: 5),
      mastery: HifzMastery.fromIndex(json['mastery']),
      repetitionsToday: _clampedInt(json['repetitionsToday'], 0, 100000),
      repetitionsDayKey:
          repetitionsDay is String && parseWirdDayKey(repetitionsDay) != null
              ? repetitionsDay
              : null,
      reviewCount: _clampedInt(json['reviewCount'], 0, 100000),
      lastReviewedDayKey:
          lastReviewed is String && parseWirdDayKey(lastReviewed) != null
              ? lastReviewed
              : null,
      createdDayKey: created is String && parseWirdDayKey(created) != null
          ? created
          : '1970-01-01',
    );
  }

  /// معرف محلي ثابت للمقطع.
  final String id;

  /// رقم السورة 1..114.
  final int surahId;

  /// أول آية في المقطع داخل سورتها.
  final int fromAyah;

  /// عدد آيات المقطع المستهدفة.
  final int ayahCount;

  /// درجة الإتقان الحالية.
  final HifzMastery mastery;

  /// تكرارات أُنجزت في يوم [repetitionsDayKey].
  final int repetitionsToday;

  /// يوم عدّاد التكرار، ويصفّر العدّاد وحده إذا تبدّل اليوم.
  final String? repetitionsDayKey;

  /// مراجعات أُنجزت للمقطع منذ إضافته.
  final int reviewCount;

  /// آخر يوم روجع فيه المقطع.
  final String? lastReviewedDayKey;

  /// يوم إضافة المقطع.
  final String createdDayKey;

  /// آخر آية في المقطع داخل سورتها.
  int get toAyah => fromAyah + ayahCount - 1;

  /// تكرارات اليوم فعلاً، صفر إن كان العدّاد من يوم مضى.
  int repetitionsOn(DateTime today) =>
      repetitionsDayKey == wirdDayKey(today) ? repetitionsToday : 0;

  /// هل حان وقت مراجعة لطيفة: لم يُراجَع بعد، أو مضت مدة درجته.
  bool reviewDue(DateTime today) {
    final String? last = lastReviewedDayKey;
    if (last == null) {
      return true;
    }
    final DateTime? parsed = parseWirdDayKey(last);
    if (parsed == null) {
      return true;
    }
    final int since = wirdDayOnly(today).difference(parsed).inDays;
    return since >= mastery.reviewAfterDays;
  }

  HifzItem copyWith({
    HifzMastery? mastery,
    int? repetitionsToday,
    String? repetitionsDayKey,
    int? reviewCount,
    String? lastReviewedDayKey,
  }) {
    return HifzItem(
      id: id,
      surahId: surahId,
      fromAyah: fromAyah,
      ayahCount: ayahCount,
      mastery: mastery ?? this.mastery,
      repetitionsToday: repetitionsToday ?? this.repetitionsToday,
      repetitionsDayKey: repetitionsDayKey ?? this.repetitionsDayKey,
      reviewCount: reviewCount ?? this.reviewCount,
      lastReviewedDayKey: lastReviewedDayKey ?? this.lastReviewedDayKey,
      createdDayKey: createdDayKey,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'surahId': surahId,
        'fromAyah': fromAyah,
        'ayahCount': ayahCount,
        'mastery': mastery.index,
        'repetitionsToday': repetitionsToday,
        'repetitionsDayKey': repetitionsDayKey,
        'reviewCount': reviewCount,
        'lastReviewedDayKey': lastReviewedDayKey,
        'createdDayKey': createdDayKey,
      };
}

/// حالة الورد والختمة والحفظ كاملة كما تحفظ محلياً.
final class WirdState {
  const WirdState({
    this.daily = const DailyWird(),
    this.days = const <String, WirdDayRecord>{},
    this.khatma = const KhatmaPlan(),
    this.hifz = const <HifzItem>[],
  });

  /// قراءة متسامحة: الناقص والمشوّه يعود لافتراضي آمن بلا انهيار.
  factory WirdState.fromJson(Map<String, Object?> json) {
    final Map<String, WirdDayRecord> days = <String, WirdDayRecord>{};
    final Object? rawDays = json['days'];
    if (rawDays is Map) {
      for (final MapEntry<Object?, Object?> entry in rawDays.entries) {
        final Object? key = entry.key;
        final Object? value = entry.value;
        if (key is String && parseWirdDayKey(key) != null && value is Map) {
          days[key] = WirdDayRecord.fromJson(_stringKeyed(value));
        }
      }
    }
    final List<HifzItem> hifz = <HifzItem>[];
    final Object? rawHifz = json['hifz'];
    if (rawHifz is List) {
      for (final Object? item in rawHifz) {
        if (item is Map) {
          hifz.add(HifzItem.fromJson(_stringKeyed(item)));
        }
      }
    }
    return WirdState(
      daily: DailyWird.fromJson(_mapOrEmpty(json['daily'])),
      days: Map<String, WirdDayRecord>.unmodifiable(days),
      khatma: KhatmaPlan.fromJson(_mapOrEmpty(json['khatma'])),
      hifz: List<HifzItem>.unmodifiable(hifz),
    );
  }

  /// إصدار صيغة الحفظ المحلي.
  static const int storageVersion = 1;

  /// الورد اليومي وهدفه وموضعه.
  final DailyWird daily;

  /// نشاط الأيام بمفتاح YYYY-MM-DD.
  final Map<String, WirdDayRecord> days;

  /// خطة الختمة الجارية أو المقبلة.
  final KhatmaPlan khatma;

  /// مقاطع الحفظ المستهدفة بترتيب إضافتها.
  final List<HifzItem> hifz;

  /// سجل يوم، وفارغ الأصفار إن لم يسجل.
  WirdDayRecord recordFor(DateTime day) =>
      days[wirdDayKey(day)] ?? const WirdDayRecord();

  /// إنجاز ورد اليوم بوحدة الهدف الحالية.
  int wirdDoneToday(DateTime today) {
    final WirdDayRecord record = recordFor(today);
    return daily.unit == WirdUnit.ayahs ? record.wirdAyahs : record.wirdPages;
  }

  /// حضور آخر ٢٨ يوماً من الأقدم إلى اليوم، بلا عقاب على الفائت.
  List<bool> presenceLast28(DateTime today) {
    final DateTime end = wirdDayOnly(today);
    return List<bool>.generate(kPresenceWindowDays, (int index) {
      final DateTime day =
          end.subtract(Duration(days: kPresenceWindowDays - 1 - index));
      return recordFor(day).present;
    });
  }

  /// كم يوماً حضر في نافذة الثمانية والعشرين.
  int presenceCount(DateTime today) =>
      presenceLast28(today).where((bool present) => present).length;

  WirdState copyWith({
    DailyWird? daily,
    Map<String, WirdDayRecord>? days,
    KhatmaPlan? khatma,
    List<HifzItem>? hifz,
  }) {
    return WirdState(
      daily: daily ?? this.daily,
      days: days ?? this.days,
      khatma: khatma ?? this.khatma,
      hifz: hifz ?? this.hifz,
    );
  }

  /// حالة بعد تسجيل قراءة ورد اليوم بمقدار موجب أو تراجع سالب.
  ///
  /// الموضع يتقدم بالمقدار ويلفّ لبداية المصحف بعد آخره مع عدّ
  /// الإتمام، والتراجع لا ينقص إنجاز اليوم عن صفر ولا يعيد الموضع
  /// قبل أول المصحف.
  WirdState recordWirdReading(DateTime today, int delta) {
    final WirdDayRecord record = recordFor(today);
    final bool byAyahs = daily.unit == WirdUnit.ayahs;
    final int doneBefore = byAyahs ? record.wirdAyahs : record.wirdPages;
    final int doneAfter = (doneBefore + delta).clamp(0, 1 << 30);
    final int applied = doneAfter - doneBefore;
    if (applied == 0) {
      return this;
    }
    DailyWird nextDaily = daily;
    if (byAyahs) {
      final int raw = daily.positionAyahId + applied;
      final int wraps =
          raw > kTotalAyahs ? (raw - 1) ~/ kTotalAyahs : (raw < 1 ? -1 : 0);
      nextDaily = daily.copyWith(
        positionAyahId: ((raw - 1) % kTotalAyahs) + 1,
        completions: (daily.completions + wraps).clamp(0, 1 << 30),
      );
    } else {
      final int raw = daily.positionPage + applied;
      final int wraps =
          raw > kTotalPages ? (raw - 1) ~/ kTotalPages : (raw < 1 ? -1 : 0);
      nextDaily = daily.copyWith(
        positionPage: ((raw - 1) % kTotalPages) + 1,
        completions: (daily.completions + wraps).clamp(0, 1 << 30),
      );
    }
    return copyWith(
      daily: nextDaily,
      days: _withRecord(
        today,
        byAyahs
            ? record.copyWith(wirdAyahs: doneAfter)
            : record.copyWith(wirdPages: doneAfter),
      ),
    );
  }

  /// حالة بعد تسجيل قراءة ختمة اليوم، وفارغ الإتمام إن بلغ آخر آية.
  ///
  /// يعيد الحالة الجديدة وهل أُتمّت الختمة بهذا التسجيل؛ عند
  /// الإتمام تعود الخطة غير بادئة بموضع أول المصحف ويزيد عدّاد
  /// الختمات، ويبقى إنجاز اليوم محفوظاً في الحضور.
  (WirdState, bool) recordKhatmaReading(DateTime today, int delta) {
    final WirdDayRecord record = recordFor(today);
    final int doneAfter = (record.khatmaAyahs + delta).clamp(0, 1 << 30);
    final int applied = doneAfter - record.khatmaAyahs;
    if (applied == 0 || !khatma.started) {
      return (this, false);
    }
    final int raw = khatma.positionAyahId + applied;
    if (raw > kTotalAyahs) {
      return (
        copyWith(
          khatma: khatma.copyWith(
            clearStart: true,
            positionAyahId: 1,
            completedKhatmas: khatma.completedKhatmas + 1,
          ),
          days: _withRecord(today, record.copyWith(khatmaAyahs: doneAfter)),
        ),
        true,
      );
    }
    return (
      copyWith(
        khatma: khatma.copyWith(
          positionAyahId: raw < 1 ? 1 : raw,
        ),
        days: _withRecord(today, record.copyWith(khatmaAyahs: doneAfter)),
      ),
      false,
    );
  }

  Map<String, WirdDayRecord> _withRecord(
    DateTime day,
    WirdDayRecord record,
  ) {
    final Map<String, WirdDayRecord> next = Map<String, WirdDayRecord>.of(days);
    next[wirdDayKey(day)] = record;
    // سجل سنة وشهر يكفي للحضور وذاكرة لطيفة، والأقدم يخرج بهدوء.
    if (next.length > 400) {
      final List<String> keys = next.keys.toList()..sort();
      for (final String key in keys.take(next.length - 400)) {
        next.remove(key);
      }
    }
    return Map<String, WirdDayRecord>.unmodifiable(next);
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'version': storageVersion,
        'daily': daily.toJson(),
        'days': <String, Object?>{
          for (final MapEntry<String, WirdDayRecord> entry in days.entries)
            entry.key: entry.value.toJson(),
        },
        'khatma': khatma.toJson(),
        'hifz': <Object?>[for (final HifzItem item in hifz) item.toJson()],
      };
}

Map<String, Object?> _stringKeyed(Map<Object?, Object?> raw) {
  return <String, Object?>{
    for (final MapEntry<Object?, Object?> entry in raw.entries)
      if (entry.key is String) entry.key! as String: entry.value,
  };
}

Map<String, Object?> _mapOrEmpty(Object? raw) {
  return raw is Map ? _stringKeyed(raw) : const <String, Object?>{};
}

int _clampedInt(Object? raw, int min, int max, {int fallback = 0}) {
  final int value = raw is int
      ? raw
      : raw is num
          ? raw.round()
          : fallback;
  return value.clamp(min, max);
}
