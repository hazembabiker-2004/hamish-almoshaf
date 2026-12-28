/// اختبارات التقويم الهجري الحسابي والمناسبات وشاشة التقويم.
///
/// التواريخ المعروفة هنا بمرجعين: ما وافق الحساب الجدولي فيه
/// الإعلان الرسمي المشهور (رمضان ١٤٤٥ و١٤٤٦ مثلاً)، وما اختلف
/// فيه عنه بيوم واحد (عيد الأضحى ١٤٤٥ ورأس سنة ١٤٤٦)، حتى
/// يكون حد الدقة مثبتاً باختبار لا مدعى بلا دليل.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/calendar/islamic_occasions.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/calendar/calendar_screen.dart';

void main() {
  group('التحويل الهجري الحسابي بتواريخ معروفة', () {
    test('البداية: ١ محرم ١ هـ يقابل ١٩ يوليو ٦٢٢م استباقياً', () {
      final HijriDate epoch = HijriDate(1, 1, 1);
      expect(epoch.julianDayNumber, HijriDate.epochJdn);
      expect(epoch.toGregorian(), DateTime.utc(622, 7, 19));
      expect(HijriDate.fromGregorian(DateTime(622, 7, 19)), epoch);
    });

    test('رمضان والعيد الموافقان للإعلان المشهور', () {
      // ١ رمضان ١٤٤٥ أعلن الاثنين ١١ مارس ٢٠٢٤.
      expect(HijriDate(1445, 9, 1).toGregorian(), DateTime.utc(2024, 3, 11));
      expect(
        HijriDate.fromGregorian(DateTime(2024, 3, 11)),
        HijriDate(1445, 9, 1),
      );
      // ١ شوال ١٤٤٥ أعلن الأربعاء ١٠ أبريل ٢٠٢٤.
      expect(HijriDate(1445, 10, 1).toGregorian(), DateTime.utc(2024, 4, 10));
      // ١ رمضان ١٤٤٦ أعلن السبت ١ مارس ٢٠٢٥.
      expect(HijriDate(1446, 9, 1).toGregorian(), DateTime.utc(2025, 3, 1));
      // ١ رمضان ١٤٤٧ حسابياً الأربعاء ١٨ فبراير ٢٠٢٦.
      expect(HijriDate(1447, 9, 1).toGregorian(), DateTime.utc(2026, 2, 18));
    });

    test('عاشوراء والمولد بتواريخهما الحسابية المعروفة', () {
      // ١٠ محرم ١٤٤٦ حسابياً الأربعاء ١٧ يوليو ٢٠٢٤.
      expect(HijriDate(1446, 1, 10).toGregorian(), DateTime.utc(2024, 7, 17));
      // ١٢ ربيع الأول ١٤٤٥ حسابياً الأربعاء ٢٧ سبتمبر ٢٠٢٣.
      expect(HijriDate(1445, 3, 12).toGregorian(), DateTime.utc(2023, 9, 27));
    });

    test('حد الدقة مثبت: اختلاف بيوم عن إعلان رسمي في مواضع', () {
      // عيد الأضحى ١٤٤٥ أعلن الأحد ١٦ يونيو ٢٠٢٤،
      // والحساب الجدولي يعطي الاثنين ١٧ يونيو: فرق يوم واحد.
      expect(HijriDate(1445, 12, 10).toGregorian(), DateTime.utc(2024, 6, 17));
      expect(
        daysBetweenDates(
            DateTime(2024, 6, 16), HijriDate(1445, 12, 10).toGregorian()),
        1,
      );
      // رأس سنة ١٤٤٦ أعلن في السعودية ٧ يوليو ٢٠٢٤،
      // والحساب يعطي ٨ يوليو: فرق يوم واحد كذلك.
      expect(HijriDate(1446, 1, 1).toGregorian(), DateTime.utc(2024, 7, 8));
      // وعرفة ١٤٤٦ حسابياً ٦ يونيو ٢٠٢٥ والعيد ٧ يونيو،
      // بينما أعلن العيد ٦ يونيو؛ فرق يوم واحد أيضاً.
      expect(HijriDate(1446, 12, 9).toGregorian(), DateTime.utc(2025, 6, 6));
      expect(HijriDate(1446, 12, 10).toGregorian(), DateTime.utc(2025, 6, 7));
    });

    test('يوم الشاشة المرجعي: ٢٨ ديسمبر ٢٠٢٦ هو ١٨ رجب ١٤٤٨', () {
      final HijriDate date = HijriDate.fromGregorian(DateTime(2026, 12, 28));
      expect(date, HijriDate(1448, 7, 18));
      expect(date.weekday, DateTime.monday);
      expect(date.formatAr(), 'الاثنين ١٨ رجب ١٤٤٨ هـ');
      expect(
        formatGregorianAr(DateTime(2026, 12, 28)),
        'الاثنين ٢٨ ديسمبر ٢٠٢٦م',
      );
    });

    test('الذهاب والعودة ثابتان عبر قرون وشهور وأيام', () {
      for (int year = 1; year <= 1600; year += 37) {
        for (int month = 1; month <= 12; month++) {
          for (final int day in <int>[
            1,
            15,
            HijriDate.daysInMonth(year, month),
          ]) {
            final HijriDate hijri = HijriDate(year, month, day);
            expect(
              HijriDate.fromGregorian(hijri.toGregorian()),
              hijri,
              reason: 'عودة $hijri',
            );
            expect(
              HijriDate.fromJulianDayNumber(hijri.julianDayNumber),
              hijri,
            );
          }
        }
      }
    });

    test('الكبيسة وأطوال الشهور في دورة الثلاثين', () {
      final List<int> leap = <int>[
        for (int year = 1; year <= 30; year++)
          if (HijriDate.isLeapYear(year)) year,
      ];
      expect(leap, <int>[2, 5, 7, 10, 13, 16, 18, 21, 24, 26, 29]);
      expect(HijriDate.daysInYear(1447), 355, reason: '١٤٤٧ كبيسة');
      expect(HijriDate.daysInYear(1448), 354);
      expect(HijriDate.daysInMonth(1447, 12), 30);
      expect(HijriDate.daysInMonth(1448, 12), 29);
      expect(HijriDate.daysInMonth(1448, 9), 30, reason: 'رمضان فردي');
      expect(HijriDate.daysInMonth(1448, 10), 29, reason: 'شوال زوجي');
      int cycle = 0;
      for (int year = 1; year <= 30; year++) {
        cycle += HijriDate.daysInYear(year);
      }
      expect(cycle, HijriDate.cycleDays);
    });

    test('يرفض التواريخ المستحيلة', () {
      expect(() => HijriDate(1448, 12, 30), throwsArgumentError);
      expect(() => HijriDate(1448, 2, 30), throwsArgumentError);
      expect(() => HijriDate(1448, 13, 1), throwsArgumentError);
      expect(() => HijriDate(0, 1, 1), throwsArgumentError);
      expect(
        () => HijriDate.fromGregorian(DateTime(622, 7, 18)),
        throwsArgumentError,
      );
    });

    test('إضافة الأيام والفرق عبر الشهور والسنوات', () {
      expect(HijriDate(1448, 12, 29).addDays(1), HijriDate(1449, 1, 1));
      expect(HijriDate(1449, 1, 1).addDays(-1), HijriDate(1448, 12, 29));
      expect(
        HijriDate(1448, 9, 1).differenceInDays(HijriDate(1448, 7, 18)),
        42,
      );
    });
  });

  group('المناسبات الثابتة والعد التنازلي', () {
    test('سبع مناسبات في السنة مرتبة بتواريخها الثابتة', () {
      final List<IslamicOccasion> occasions = occasionsInHijriYear(1448);
      expect(occasions.length, 7);
      expect(
        occasions.map((IslamicOccasion o) => o.nameAr).toList(),
        <String>[
          'رأس السنة الهجرية',
          'عاشوراء',
          'المولد النبوي الشريف',
          'بداية رمضان',
          'عيد الفطر',
          'يوم عرفة',
          'عيد الأضحى',
        ],
      );
      expect(occasions[3].hijriDate, HijriDate(1448, 9, 1));
      expect(occasions[3].gregorianDate, DateTime.utc(2027, 2, 8));
      expect(occasions[5].hijriDate, HijriDate(1448, 12, 9));
      expect(occasions[6].hijriDate, HijriDate(1448, 12, 10));
      for (int i = 1; i < occasions.length; i++) {
        expect(
          occasions[i].hijriDate.isAfter(occasions[i - 1].hijriDate),
          isTrue,
        );
      }
    });

    test('المولد وحده بتنبيه اختلاف، وكل مناسبة بتنبيه الرؤية', () {
      final List<IslamicOccasion> occasions = occasionsInHijriYear(1448);
      final IslamicOccasion mawlid = occasions[2];
      expect(mawlid.extraNoteAr, isNotNull);
      expect(mawlid.extraNoteAr, contains('اختلاف'));
      for (final IslamicOccasion occasion in occasions) {
        if (occasion.kind != IslamicOccasionKind.mawlid) {
          expect(occasion.extraNoteAr, isNull, reason: occasion.nameAr);
        }
      }
      expect(IslamicOccasion.sightingNoteAr, contains('بيوم واحد'));
      expect(IslamicOccasion.sightingNoteAr, contains('إعلان بلدك'));
    });

    test('القادمة من ٢٨ ديسمبر ٢٠٢٦ أولها رمضان بعد ٤٢ يوماً', () {
      final DateTime today = DateTime(2026, 12, 28);
      final List<IslamicOccasion> upcoming = upcomingOccasions(today);
      expect(upcoming.length, 7);
      expect(upcoming.first.kind, IslamicOccasionKind.ramadanStart);
      expect(upcoming.first.daysUntil(today), 42);
      expect(upcoming.first.countdownAr(today), 'بعد ٤٢ يوماً');
      expect(upcoming[1].kind, IslamicOccasionKind.eidAlFitr);
      for (final IslamicOccasion occasion in upcoming) {
        expect(occasion.daysUntil(today), greaterThanOrEqualTo(0));
      }
      for (int i = 1; i < upcoming.length; i++) {
        expect(
          upcoming[i].gregorianDate.isAfter(upcoming[i - 1].gregorianDate),
          isTrue,
        );
      }
    });

    test('مناسبة اليوم تظهر أولاً وعدها «اليوم»', () {
      final DateTime ramadanDay = DateTime(2026, 2, 18);
      final IslamicOccasion next = nextOccasion(ramadanDay);
      expect(next.kind, IslamicOccasionKind.ramadanStart);
      expect(next.daysUntil(ramadanDay), 0);
      expect(next.countdownAr(ramadanDay), 'اليوم');
      expect(
        occasionOnHijriDate(HijriDate(1447, 9, 1))?.kind,
        IslamicOccasionKind.ramadanStart,
      );
      expect(occasionOnHijriDate(HijriDate(1447, 9, 2)), isNull);
    });

    test('صياغة العد التنازلي العربية سليمة الجمع', () {
      expect(countdownLabelAr(0), 'اليوم');
      expect(countdownLabelAr(1), 'غداً');
      expect(countdownLabelAr(2), 'بعد يومين');
      expect(countdownLabelAr(3), 'بعد ٣ أيام');
      expect(countdownLabelAr(10), 'بعد ١٠ أيام');
      expect(countdownLabelAr(11), 'بعد ١١ يوماً');
      expect(countdownLabelAr(100), 'بعد ١٠٠ يوماً');
    });
  });

  group('صيام الأيام البيض والاثنين والخميس', () {
    test('الأيام البيض القادمة بعد ١٨ رجب هي ١٣-١٥ شعبان', () {
      final WhiteDaysPeriod period = nextWhiteDays(DateTime(2026, 12, 28));
      expect(period.hijriYear, 1448);
      expect(period.hijriMonth, 8);
      expect(period.dates.first, HijriDate(1448, 8, 13));
      expect(period.dates.last, HijriDate(1448, 8, 15));
      expect(period.contains(DateTime(2026, 12, 28)), isFalse);
      expect(period.daysUntilStart(DateTime(2026, 12, 28)), 25);
      expect(period.noteAr, isNull);
    });

    test('داخل الأيام البيض تعود الفترة الحالية نفسها', () {
      // ١٤ رجب ١٤٤٨ حسابياً ٢٤ ديسمبر ٢٠٢٦.
      final WhiteDaysPeriod period = nextWhiteDays(DateTime(2026, 12, 24));
      expect(period.hijriMonth, 7);
      expect(period.contains(DateTime(2026, 12, 24)), isTrue);
    });

    test('ثالث عشر ذي الحجة تشريق لا يصام فيبقى ١٤ و١٥', () {
      final WhiteDaysPeriod period = WhiteDaysPeriod(
        hijriYear: 1447,
        hijriMonth: 12,
      );
      expect(
        period.fastableDates,
        <HijriDate>[HijriDate(1447, 12, 14), HijriDate(1447, 12, 15)],
      );
      expect(period.noteAr, contains('التشريق'));
      expect(isFastingProhibited(HijriDate(1447, 12, 13)), isTrue);
      expect(isFastingProhibited(HijriDate(1447, 12, 10)), isTrue);
      expect(isFastingProhibited(HijriDate(1447, 10, 1)), isTrue);
      expect(isFastingProhibited(HijriDate(1447, 12, 9)), isFalse);
    });

    test('الاثنين والخميس من اثنين قائم يشملانه ثم الخميس', () {
      final List<WeekdayFast> fasts = upcomingMondayThursdayFasts(
        DateTime(2026, 12, 28),
      );
      expect(fasts.length, 2);
      expect(fasts[0].gregorianDate, DateTime.utc(2026, 12, 28));
      expect(fasts[0].weekdayNameAr, 'الاثنين');
      expect(fasts[0].countdownAr(DateTime(2026, 12, 28)), 'اليوم');
      expect(fasts[1].gregorianDate, DateTime.utc(2026, 12, 31));
      expect(fasts[1].weekdayNameAr, 'الخميس');
    });

    test('يتخطى عيد الفطر إن وقع اثنيناً فلا يقترح صيامه', () {
      // ١ شوال ١٤٤٦ حسابياً الاثنين ٣١ مارس ٢٠٢٥.
      final List<WeekdayFast> fasts = upcomingMondayThursdayFasts(
        DateTime(2025, 3, 31),
      );
      expect(fasts.first.gregorianDate, DateTime.utc(2025, 4, 3));
      expect(fasts.first.weekdayNameAr, 'الخميس');
    });

    test('يتخطى الأضحى والتشريق إن وقعا اثنيناً وخميساً', () {
      // الأضحى ١٤٤٥ حسابياً الاثنين ١٧ يونيو ٢٠٢٤،
      // والتشريق يبلغ الخميس ٢٠ يونيو؛ فأول مقترح الاثنين التالي.
      final List<WeekdayFast> fasts = upcomingMondayThursdayFasts(
        DateTime(2024, 6, 17),
      );
      expect(fasts.first.gregorianDate, DateTime.utc(2024, 6, 24));
      for (final WeekdayFast fast in fasts) {
        expect(isFastingProhibited(fast.hijriDate), isFalse);
      }
    });
  });

  group('شاشة التقويم', () {
    Future<void> pumpCalendar(
      WidgetTester tester, {
      Size size = const Size(390, 844),
      double textScale = 1,
      DateTime? today,
      VoidCallback? onBack,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (BuildContext context, Widget? child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            );
          },
          home: Scaffold(
            body: CalendarScreen(
              today: today ?? DateTime(2026, 12, 28),
              onBack: onBack,
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('تعرض اليوم والمناسبات والعد وتنبيه الرؤية', (
      WidgetTester tester,
    ) async {
      await pumpCalendar(tester);
      expect(find.text('الاثنين ١٨ رجب ١٤٤٨ هـ'), findsOneWidget);
      expect(
        find.text('الموافق الاثنين ٢٨ ديسمبر ٢٠٢٦م'),
        findsOneWidget,
      );
      expect(find.text(IslamicOccasion.sightingNoteAr), findsOneWidget);
      expect(find.text('بداية رمضان'), findsOneWidget);
      expect(find.text('بعد ٤٢ يوماً'), findsOneWidget);
      expect(find.text('عيد الفطر'), findsOneWidget);
      expect(find.text('يوم عرفة'), findsOneWidget);
      expect(find.text('عيد الأضحى'), findsOneWidget);
      expect(find.text('الأيام البيض'), findsOneWidget);
      expect(find.text('صيام الاثنين'), findsOneWidget);
      expect(find.text('صيام الخميس'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('المولد القادم يحمل تنبيه اختلافه في بطاقته', (
      WidgetTester tester,
    ) async {
      // من رمضان ١٤٤٨ تظهر سبع مناسبات آخرها مولد ١٤٤٩.
      await pumpCalendar(tester, today: DateTime(2027, 2, 8));
      expect(
          find.text('اليوم بداية رمضان، تقبل الله منا ومنكم'), findsOneWidget);
      expect(find.text('المولد النبوي الشريف'), findsOneWidget);
      expect(find.textContaining('محل اختلاف'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('التنقل بين الشهور واختيار يوم والعودة لليوم', (
      WidgetTester tester,
    ) async {
      await pumpCalendar(tester);
      expect(find.text('رجب ١٤٤٨ هـ'), findsOneWidget);

      await tester.ensureVisible(find.bySemanticsLabel('الشهر التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('الشهر التالي'));
      await tester.pump();
      expect(find.text('شعبان ١٤٤٨ هـ'), findsOneWidget);

      final Finder whiteDay = find.bySemanticsLabel(
        RegExp('١٣ شعبان ١٤٤٨'),
      );
      await tester.ensureVisible(whiteDay);
      await tester.pumpAndSettle();
      await tester.tap(whiteDay);
      await tester.pump();
      expect(find.textContaining('من الأيام البيض'), findsOneWidget);

      await tester.ensureVisible(find.bySemanticsLabel('الشهر السابق'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('الشهر السابق'));
      await tester.pump();
      expect(find.text('رجب ١٤٤٨ هـ'), findsOneWidget);

      await tester.ensureVisible(find.text('العودة إلى اليوم'));
      await tester.tap(find.text('العودة إلى اليوم'));
      await tester.pump();
      expect(find.textContaining('١٨ رجب ١٤٤٨ هـ، الموافق'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('أزرار التنقل والعودة بارتفاع ٥٦', (
      WidgetTester tester,
    ) async {
      await pumpCalendar(tester, onBack: () {});
      expect(
        tester.getSize(find.bySemanticsLabel('الشهر التالي')),
        const Size(56, 56),
      );
      expect(
        tester.getSize(find.bySemanticsLabel('الشهر السابق')),
        const Size(56, 56),
      );
      final Finder backButton = find.ancestor(
        of: find.text('رجوع'),
        matching: find.byType(OutlinedButton),
      );
      expect(tester.getSize(backButton).height, 56);
      await tester.ensureVisible(find.text('العودة إلى اليوم'));
      final Finder todayButton = find.ancestor(
        of: find.text('العودة إلى اليوم'),
        matching: find.byType(FilledButton),
      );
      expect(tester.getSize(todayButton).height, 56);
    });

    testWidgets('وصول: بطاقات المناسبات موصوفة بعدها التنازلي', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpCalendar(tester);
      expect(
        find.bySemanticsLabel(RegExp('^بداية رمضان.*بعد ٤٢ يوماً')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('تنبيه:.*بيوم واحد')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('١٨ رجب ١٤٤٨.*وهو اليوم')),
        findsWidgets,
      );
      handle.dispose();
    });

    testWidgets('تجاوب ٢٨٠ بلا فيض', (WidgetTester tester) async {
      await pumpCalendar(tester, size: const Size(280, 800));
      expect(find.text('الاثنين ١٨ رجب ١٤٤٨ هـ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('تجاوب ١٤٤٠ بعمودين بلا فيض', (
      WidgetTester tester,
    ) async {
      await pumpCalendar(tester, size: const Size(1440, 1000));
      expect(find.text('بداية رمضان'), findsOneWidget);
      expect(find.text('رجب ١٤٤٨ هـ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('خط مكبر ٢٠٠٪ بلا فيض', (WidgetTester tester) async {
      await pumpCalendar(
        tester,
        size: const Size(360, 800),
        textScale: 2,
      );
      expect(find.text('التقويم الهجري'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
