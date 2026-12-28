/// اختبارات حسابات الورد والختمة والحفظ الخالصة.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';

void main() {
  final DateTime today = DateTime(2026, 12, 28);

  group('الورد اليومي والحضور', () {
    test('تسجيل القراءة يقدّم الموضع ويحضر اليوم', () {
      final WirdState state = const WirdState().recordWirdReading(today, 20);
      expect(state.daily.positionAyahId, 21);
      expect(state.wirdDoneToday(today), 20);
      expect(state.presenceLast28(today).last, isTrue);
      expect(state.presenceCount(today), 1);
    });

    test('فوات يوم لا يصفّر الحضور الماضي', () {
      WirdState state = const WirdState();
      state = state.recordWirdReading(
        today.subtract(const Duration(days: 3)),
        20,
      );
      state = state.recordWirdReading(
        today.subtract(const Duration(days: 1)),
        20,
      );
      final List<bool> presence = state.presenceLast28(today);
      expect(presence.length, 28);
      expect(presence[24], isTrue, reason: 'قبل ثلاثة أيام حاضر');
      expect(presence[25], isFalse, reason: 'الفائت هادئ بلا عقاب');
      expect(presence[26], isTrue, reason: 'أمس حاضر');
      expect(presence[27], isFalse, reason: 'اليوم لم يحضر بعد');
      expect(state.presenceCount(today), 2);
    });

    test('التراجع لا ينقص إنجاز اليوم عن صفر', () {
      WirdState state = const WirdState().recordWirdReading(today, 5);
      state = state.recordWirdReading(today, -10);
      expect(state.wirdDoneToday(today), 0);
      expect(state.daily.positionAyahId, 1);
    });

    test('الموضع يلفّ لأول المصحف ويعدّ الإتمام', () {
      const WirdState state = WirdState(
        daily: DailyWird(positionAyahId: kTotalAyahs - 2),
      );
      final WirdState next = state.recordWirdReading(today, 5);
      expect(next.daily.positionAyahId, 3);
      expect(next.daily.completions, 1);
    });

    test('هدف الصفحات مستقل وموضعه يلفّ عند آخر صفحة', () {
      const WirdState state = WirdState(
        daily: DailyWird(
          unit: WirdUnit.pages,
          goalPages: 2,
          positionPage: kTotalPages,
        ),
      );
      final WirdState next = state.recordWirdReading(today, 2);
      expect(next.wirdDoneToday(today), 2);
      expect(next.daily.positionPage, 2);
      expect(next.daily.completions, 1);
      expect(next.daily.positionAyahId, 1, reason: 'موضع الآيات لا يمس');
    });

    test('حضور الختمة والحفظ يحسب حضوراً أيضاً', () {
      const WirdState state = WirdState(
        days: <String, WirdDayRecord>{
          '2026-12-28': WirdDayRecord(hifzReviews: 1),
          '2026-12-27': WirdDayRecord(khatmaAyahs: 50),
        },
      );
      expect(state.presenceCount(today), 2);
    });
  });

  group('خطة الختمة', () {
    test('ختمة ثلاثين يوماً مقدارها بسقف القسمة آيات وصفحات', () {
      const KhatmaPlan plan = KhatmaPlan(totalDays: 30);
      expect(plan.dailyAyahs(today), 208, reason: 'سقف 6236 على 30');
      expect(plan.dailyPages, 21, reason: 'سقف 604 على 30');
      expect(plan.remainingAyahs, kTotalAyahs);
      expect(plan.progress, 0);
    });

    test('فات يوم فأعيد حساب المقدار على الأيام الباقية بهدوء', () {
      final KhatmaPlan plan = KhatmaPlan(
        totalDays: 30,
        startDayKey: wirdDayKey(today.subtract(const Duration(days: 10))),
        positionAyahId: 1001,
      );
      expect(plan.elapsedDays(today), 10);
      expect(plan.daysLeft(today), 20);
      expect(
        plan.dailyAyahs(today),
        (5236 / 20).ceil(),
        reason: 'الباقي 5236 آية على عشرين يوماً',
      );
      expect(plan.expectedFinish(today), today.add(const Duration(days: 19)));
    });

    test('تجاوز أيام الخطة لا يجعل الأيام الباقية صفراً أو سالبة', () {
      final KhatmaPlan plan = KhatmaPlan(
        totalDays: 7,
        startDayKey: wirdDayKey(today.subtract(const Duration(days: 30))),
        positionAyahId: 6000,
      );
      expect(plan.daysLeft(today), 1);
      expect(plan.dailyAyahs(today), 237);
      expect(plan.expectedFinish(today), today);
    });

    test('إتمام الختمة يعدّها ويعيد الخطة لبداية جديدة', () {
      const WirdState state = WirdState(
        khatma: KhatmaPlan(
          totalDays: 30,
          startDayKey: '2026-12-01',
          positionAyahId: kTotalAyahs - 4,
          completedKhatmas: 2,
        ),
      );
      final (WirdState next, bool completed) =
          state.recordKhatmaReading(today, 10);
      expect(completed, isTrue);
      expect(next.khatma.completedKhatmas, 3);
      expect(next.khatma.started, isFalse);
      expect(next.khatma.positionAyahId, 1);
      expect(next.recordFor(today).khatmaAyahs, 10);
      expect(next.presenceLast28(today).last, isTrue);
    });

    test('لا تسجيل ختمة قبل بدئها', () {
      final (WirdState next, bool completed) =
          const WirdState().recordKhatmaReading(today, 50);
      expect(completed, isFalse);
      expect(next.recordFor(today).khatmaAyahs, 0);
    });
  });

  group('الحفظ', () {
    HifzItem item({
      HifzMastery mastery = HifzMastery.fresh,
      String? lastReviewed,
    }) {
      return HifzItem(
        id: 'h1',
        surahId: 112,
        fromAyah: 1,
        ayahCount: 4,
        mastery: mastery,
        lastReviewedDayKey: lastReviewed,
        createdDayKey: '2026-12-20',
      );
    }

    test('المقطع الجديد مستحق مراجعة لطيفة', () {
      expect(item().reviewDue(today), isTrue);
      expect(item().toAyah, 4);
    });

    test('استحقاق المراجعة بحسب درجة الإتقان', () {
      final String yesterday =
          wirdDayKey(today.subtract(const Duration(days: 1)));
      expect(
        item(mastery: HifzMastery.fresh, lastReviewed: yesterday)
            .reviewDue(today),
        isTrue,
      );
      expect(
        item(mastery: HifzMastery.mastered, lastReviewed: yesterday)
            .reviewDue(today),
        isFalse,
      );
      final String monthAgo =
          wirdDayKey(today.subtract(const Duration(days: 30)));
      expect(
        item(mastery: HifzMastery.mastered, lastReviewed: monthAgo)
            .reviewDue(today),
        isTrue,
      );
    });

    test('عدّاد تكرار اليوم يصفّر وحده بتبدل اليوم', () {
      final HifzItem repeated = item().copyWith(
        repetitionsToday: 7,
        repetitionsDayKey: wirdDayKey(today),
      );
      expect(repeated.repetitionsOn(today), 7);
      expect(
        repeated.repetitionsOn(today.add(const Duration(days: 1))),
        0,
      );
    });
  });

  group('صيغة JSON', () {
    test('ذهاب وعودة بلا فقد', () {
      const WirdState state = WirdState(
        daily: DailyWird(
          unit: WirdUnit.pages,
          goalAyahs: 40,
          goalPages: 4,
          positionAyahId: 500,
          positionPage: 83,
          completions: 1,
        ),
        days: <String, WirdDayRecord>{
          '2026-12-28': WirdDayRecord(wirdPages: 2, hifzReviews: 1),
        },
        khatma: KhatmaPlan(
          totalDays: 60,
          startDayKey: '2026-12-01',
          positionAyahId: 2000,
          completedKhatmas: 1,
        ),
        hifz: <HifzItem>[
          HifzItem(
            id: 'h1',
            surahId: 36,
            fromAyah: 1,
            ayahCount: 10,
            mastery: HifzMastery.reviewing,
            repetitionsToday: 3,
            repetitionsDayKey: '2026-12-28',
            reviewCount: 5,
            lastReviewedDayKey: '2026-12-27',
            createdDayKey: '2026-12-20',
          ),
        ],
      );
      final WirdState restored = WirdState.fromJson(state.toJson());
      expect(restored.daily.unit, WirdUnit.pages);
      expect(restored.daily.goalPages, 4);
      expect(restored.daily.positionPage, 83);
      expect(restored.recordFor(today).wirdPages, 2);
      expect(restored.khatma.positionAyahId, 2000);
      expect(restored.khatma.completedKhatmas, 1);
      expect(restored.hifz.single.mastery, HifzMastery.reviewing);
      expect(restored.hifz.single.reviewCount, 5);
    });

    test('الناقص والمشوّه يعود لافتراضي آمن مقصوص النطاقات', () {
      final WirdState state = WirdState.fromJson(<String, Object?>{
        'daily': <String, Object?>{
          'unit': 'شيء آخر',
          'goalAyahs': -5,
          'positionAyahId': 999999,
        },
        'days': <String, Object?>{
          'ليس تاريخاً': <String, Object?>{'wirdAyahs': 5},
          '2026-12-28': 'ليس خريطة',
        },
        'hifz': <Object?>['ليس مقطعاً', 42],
      });
      expect(state.daily.unit, WirdUnit.ayahs);
      expect(state.daily.goalAyahs, 1);
      expect(state.daily.positionAyahId, kTotalAyahs);
      expect(state.days, isEmpty);
      expect(state.hifz, isEmpty);
      expect(state.khatma.totalDays, 30);
    });
  });
}
