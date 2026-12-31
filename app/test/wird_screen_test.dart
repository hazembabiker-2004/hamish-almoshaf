/// اختبارات واجهة الورد والختمة والحفظ وتفاعلها وتجاوبها.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/features/wird/wird_screen.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

import 'helpers/hamish_harness.dart';

void main() {
  final DateTime today = DateTime(2026, 12, 28);

  Future<InMemoryWirdRepository> pumpWird(
    WidgetTester tester, {
    WirdState initial = const WirdState(),
    Size size = const Size(390, 844),
    double textScale = 1.0,
    void Function(int ayahId)? onOpenAyah,
    bool disableAnimations = false,
  }) async {
    final InMemoryWirdRepository repository = InMemoryWirdRepository(initial);
    await pumpScreen(
      tester,
      WirdScreen(
        repository: repository,
        clock: () => today,
        onOpenAyah: onOpenAyah,
      ),
      size: size,
      textScale: textScale,
      disableAnimations: disableAnimations,
    );
    await tester.pump(const Duration(milliseconds: 100));
    return repository;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final Finder finder = find.text(text);
    await tester.scrollUntilVisible(
      finder,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets('الورد اليومي: إتمام الهدف يحفظ ويحضر اليوم',
      (WidgetTester tester) async {
    final InMemoryWirdRepository repository = await pumpWird(tester);
    expect(find.text('الورد والختمة والحفظ'), findsOneWidget);
    expect(find.textContaining('أنجزت اليوم'), findsOneWidget);
    await tapText(tester, 'أتممت ورد اليوم');
    expect(
        find.textContaining('أتممت ورد اليوم، بارك الله لك'), findsOneWidget);
    expect(repository.current.wirdDoneToday(today), 20);
    expect(repository.current.daily.positionAyahId, 21);
    expect(repository.current.presenceCount(today), 1);
    await tester.scrollUntilVisible(
      find.textContaining('حضرت ١ من ٢٨ يوماً'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('حضرت ١ من ٢٨ يوماً'), findsOneWidget);
    expect(
      find.textContaining('فوات يوم لا يصفّر شيئاً'),
      findsWidgets,
    );
    expectNoLayoutException(tester, 'الورد اليومي');
  });

  testWidgets('تبديل الهدف للصفحات وتسجيل صفحة', (WidgetTester tester) async {
    final InMemoryWirdRepository repository = await pumpWird(tester);
    await tapText(tester, 'بالصفحات');
    expect(find.text('هدف الصفحات اليومي'), findsOneWidget);
    await tapText(tester, 'قرأت صفحة');
    expect(repository.current.recordFor(today).wirdPages, 1);
    expect(repository.current.daily.positionPage, 2);
    expectNoLayoutException(tester, 'ورد الصفحات');
  });

  testWidgets('الختمة: مقدار اليوم محسوب والبدء والإتمام يعملان',
      (WidgetTester tester) async {
    final InMemoryWirdRepository repository = await pumpWird(tester);
    await tapText(tester, 'خطة الختمة');
    expect(
      find.textContaining('مقدار اليوم ٢٠٨ آية'),
      findsOneWidget,
      reason: 'سقف 6236 آية على ثلاثين يوماً',
    );
    expect(find.textContaining('نحو ٢١ صفحة'), findsOneWidget);
    await tapText(tester, 'ابدأ الختمة اليوم');
    expect(repository.current.khatma.started, isTrue);
    await tester.scrollUntilVisible(
      find.textContaining('موضع ختمتك الآن'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('موضع ختمتك الآن'), findsOneWidget);
    await tapText(tester, 'أتممت مقدار اليوم');
    expect(repository.current.recordFor(today).khatmaAyahs, 208);
    expect(repository.current.khatma.positionAyahId, 209);
    expectNoLayoutException(tester, 'خطة الختمة');
  });

  testWidgets('الحفظ: إضافة مقطع وتكرار ومراجعة وإتقان',
      (WidgetTester tester) async {
    final InMemoryWirdRepository repository = await pumpWird(tester);
    await tapText(tester, 'الحفظ والمراجعة');
    await tapText(tester, 'أضف إلى الحفظ');
    expect(repository.current.hifz, hasLength(1));
    expect(repository.current.hifz.single.surahId, 112);
    await tester.scrollUntilVisible(
      find.textContaining('الآيات ١ إلى ٤'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('الآيات ١ إلى ٤'), findsOneWidget);
    await tapText(tester, 'كرّرت مرة');
    expect(repository.current.hifz.single.repetitionsOn(today), 1);
    await tapText(tester, 'راجعت اليوم');
    expect(repository.current.hifz.single.reviewCount, 1);
    expect(repository.current.recordFor(today).hifzReviews, 1);
    await tapText(tester, 'متقن');
    expect(
      repository.current.hifz.single.mastery,
      HifzMastery.mastered,
    );
    expectNoLayoutException(tester, 'الحفظ والمراجعة');
  });

  testWidgets('زر قراءة الموضع يفتح المصحف عند آية الورد',
      (WidgetTester tester) async {
    int? openedAyahId;
    await pumpWird(
      tester,
      initial: const WirdState(daily: DailyWird(positionAyahId: 500)),
      onOpenAyah: (int ayahId) => openedAyahId = ayahId,
    );
    await tapText(tester, 'اقرأ من موضعك');
    expect(openedAyahId, 500);
  });

  testWidgets('بلا ربط مصحف لا زر ميت والأوصاف رقمية صادقة',
      (WidgetTester tester) async {
    await pumpWird(tester);
    expect(find.text('اقرأ من موضعك'), findsNothing);
    expect(
      find.textContaining('الآية رقم ١ من المصحف'),
      findsOneWidget,
    );
  });

  testWidgets('تجاوب 280 وخط 200% بلا فيض', (WidgetTester tester) async {
    await pumpWird(
      tester,
      size: const Size(280, 640),
      textScale: 2,
    );
    expect(find.text('الورد والختمة والحفظ'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pump(const Duration(milliseconds: 300));
    expectNoLayoutException(tester, '280 وخط 200%');
  });

  testWidgets('بطل المحراب والنظرة السريعة وأبواب الأقسام',
      (WidgetTester tester) async {
    await pumpWird(
      tester,
      initial: WirdState(
        days: <String, WirdDayRecord>{
          wirdDayKey(today): const WirdDayRecord(wirdAyahs: 5),
        },
        khatma: KhatmaPlan(
          startDayKey: wirdDayKey(today),
          positionAyahId: 1000,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byType(WirdMihrabHero), findsOneWidget);
    expect(find.byType(WirdOverviewTile), findsNWidgets(3));
    expect(find.byType(WirdDoorTab), findsNWidgets(3));
    expect(find.text('داوم على وردك'), findsOneWidget);
    expect(find.byType(WirdWeekStrip), findsOneWidget);
    // الضغط على بلاطة نظرة الختمة ينقل لبابها وبطل رحلتها.
    await tester.tap(find.text('الختمة'));
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('رحلة الختمة'), findsOneWidget);
    await tapText(tester, 'الحفظ والمراجعة');
    expect(find.text('ثبّت حفظك'), findsOneWidget);
    expectNoLayoutException(tester, 'الأبطال والأبواب');
  });

  testWidgets('إتمام ورد اليوم يظهر احتفالاً هادئاً',
      (WidgetTester tester) async {
    await pumpWird(
      tester,
      initial: WirdState(
        days: <String, WirdDayRecord>{
          wirdDayKey(today): const WirdDayRecord(wirdAyahs: 20),
        },
      ),
    );
    await tester.scrollUntilVisible(
      find.text('تقبل الله وردك'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(WirdCelebration), findsOneWidget);
    expect(find.text('تقبل الله وردك'), findsOneWidget);
    expectNoLayoutException(tester, 'احتفال الإتمام');
  });

  testWidgets('تجاوب 1440 والأقسام الثلاثة بلا فيض',
      (WidgetTester tester) async {
    await pumpWird(tester, size: const Size(1440, 900));
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('داوم على وردك'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLayoutException(tester, '1440 ورد');
    await tester.drag(find.byType(ListView), const Offset(0, 1200));
    await tester.pump(const Duration(milliseconds: 400));
    await tapText(tester, 'خطة الختمة');
    expect(find.text('رحلة الختمة'), findsOneWidget);
    await tapText(tester, 'الحفظ والمراجعة');
    expect(find.text('ثبّت حفظك'), findsOneWidget);
    expectNoLayoutException(tester, '1440 ختمة وحفظ');
  });

  testWidgets('خط 200% على 280 في الأقسام الثلاثة بلا فيض',
      (WidgetTester tester) async {
    await pumpWird(tester, size: const Size(280, 640), textScale: 2);
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLayoutException(tester, '280 خط كبير ورد');
    await tester.drag(find.byType(ListView), const Offset(0, 1600));
    await tester.pump(const Duration(milliseconds: 400));
    await tapText(tester, 'خطة الختمة');
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLayoutException(tester, '280 خط كبير ختمة');
    await tester.drag(find.byType(ListView), const Offset(0, 1600));
    await tester.pump(const Duration(milliseconds: 400));
    await tapText(tester, 'الحفظ والمراجعة');
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 400));
    expectNoLayoutException(tester, '280 خط كبير حفظ');
  });

  testWidgets('تقليل الحركة يعرض الصفحة كاملة فوراً',
      (WidgetTester tester) async {
    await pumpWird(tester, disableAnimations: true);
    expect(find.text('داوم على وردك'), findsOneWidget);
    await tapText(tester, 'أتممت ورد اليوم');
    expect(
        find.textContaining('أتممت ورد اليوم، بارك الله لك'), findsOneWidget);
    expectNoLayoutException(tester, 'تقليل الحركة');
  });
}
