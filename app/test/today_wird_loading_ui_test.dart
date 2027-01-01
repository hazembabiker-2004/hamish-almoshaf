/// اختبارات شريحة الواجهة: «اليوم» مرتبة بأقسام واضحة،
/// الورد والختمة بحلقة تقدم وبلاطات، التحميل باسم من
/// أسماء الله الحسنى يكتب بالرقعة بلون التطبيق المختار،
/// معاينة شاشة الحجب في إعدادات التركيز، وعربية أسماء
/// المصادر والروابط الظاهرة للمستخدم.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/settings/developer_links.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

import 'helpers/hamish_harness.dart';

void main() {
  tearDown(() {
    AppColors.choice = AppColorChoice.paper;
    AppColors.night = false;
  });

  testWidgets(
      'التحميل يكتب اسماً من أسماء الله الحسنى بالرقعة '
      'بلون التطبيق المختار', (WidgetTester tester) async {
    AppColors.choice = AppColorChoice.ink;
    await pumpScreen(
      tester,
      const PageLoading(pageName: 'المصحف'),
    );
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byType(DivineNameRuqaaWriting), findsOneWidget);
    expect(find.text('من أسماء الله الحسنى'), findsOneWidget);
    expect(find.text('هامش المصحف'), findsOneWidget);
    expect(find.text('المصحف'), findsOneWidget);

    final DivineNameRuqaaWriting writing =
        tester.widget(find.byType(DivineNameRuqaaWriting));
    expect(hamishDivineNames, contains(writing.name));
    expect(hamishDivineNames, hasLength(99));

    // حبر الاسم من لوحة «حبر ليلي» الفاتحة نفسها، لا لون ثابت.
    final Iterable<Text> nameTexts = tester
        .widgetList<Text>(find.text(writing.name))
        .where((Text text) => text.style?.fontFamily == 'ArefRuqaa');
    expect(
      nameTexts.map((Text text) => text.style?.color),
      contains(HamishPalette.inkLight.heading),
    );
    expectNoLayoutException(tester, 'تحميل الاسم بالرقعة');
  });

  testWidgets('اليوم مرتبة: يومك في لمحة قبل القراء والأبواب الأخرى',
      (WidgetTester tester) async {
    await pumpScreen(
      tester,
      TodayScreen(
        onOpenReciters: () {},
        onOpenSettings: () {},
        onOpenWird: () {},
        onOpenNamesDuas: () {},
        onOpenCalendar: () {},
        onOpenLectures: () {},
      ),
    );
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('آية اليوم'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('يومك في لمحة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('يومك في لمحة'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('أنصت واختر قارئك'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أنصت واختر قارئك'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('أبواب أخرى'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أبواب أخرى'), findsOneWidget);
    expectNoLayoutException(tester, 'أقسام اليوم');
  });

  testWidgets('حلقة تقدم الورد تعرض النسبة مكتوبة وبلاطة الرقم واضحة',
      (WidgetTester tester) async {
    await pumpScreen(
      tester,
      const Column(
        children: <Widget>[
          WirdProgressRing(
            fraction: 0.5,
            centerLabel: '٥٠٪',
            semanticLabel: 'أنجزت من ورد اليوم ٥٠ بالمئة',
          ),
          WirdStatTile(label: 'بقي عليك', value: '١٠ آيات'),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('٥٠٪'), findsOneWidget);
    expect(find.text('بقي عليك'), findsOneWidget);
    expect(find.text('١٠ آيات'), findsOneWidget);
    expectNoLayoutException(tester, 'حلقة الورد');
  });

  testWidgets('معاينة شاشة الحجب وخطوات التركيز المرقمة ظاهرة',
      (WidgetTester tester) async {
    FocusSection.debugClearAppsCache();
    await pumpScreen(
      tester,
      const SingleChildScrollView(child: FocusSection()),
    );
    await tester.pump(const Duration(milliseconds: 1700));
    expect(
      find.text('هكذا تغلق شاشة الحجب فوق التطبيق المشتت'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.text('١ · مدة التركيز'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('١ · مدة التركيز'), findsOneWidget);
    expectNoLayoutException(tester, 'معاينة الحجب');
    // مهلة قراءة تطبيقات الجهاز تنقضي فلا مؤقت معلقاً.
    await tester.pump(const Duration(seconds: 16));
  });

  test('أسماء المصادر والروابط وتصاميم الودجتات عربية بلا إنجليزي', () {
    final RegExp latin = RegExp('[A-Za-z]');
    for (final ReciterAudioSource source in ReciterAudioSource.values) {
      expect(source.label, isNot(matches(latin)), reason: source.label);
    }
    for (final DeveloperLink link in kDeveloperLinks) {
      expect(link.label, isNot(matches(latin)), reason: link.label);
    }
    expect(
      kDeveloperLinks.first.display,
      'حازم بابكر الجيلي',
    );
    for (final HomeWidgetDesignVariant variant
        in HomeWidgetDesignVariant.values) {
      expect(variant.labelAr, isNot(matches(latin)), reason: variant.labelAr);
    }
  });
}
