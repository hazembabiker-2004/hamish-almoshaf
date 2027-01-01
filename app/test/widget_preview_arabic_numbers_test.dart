import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_data_service.dart'
    show arabicDigits;
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/number_text.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

/// كل نصوص الشجرة، بلا استثناء: لا رقم غربي ولا إنجليزي
/// في معاينات الودجتات ولا قسمها.
List<String> _allTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((Text t) => t.data ?? t.textSpan?.toPlainText() ?? '')
    .toList();

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  group('أرقام مشرقية بلا انعكاس ولا إنجليزي', () {
    test('كل وقت وتاريخ وعدد ونسبة يتحول للمشرقية', () {
      expect(easternDigits('0123' '456789'),
          '٠١٢٣٤٥٦٧٨٩'); // secret_scan:allow أرقام اختبار
      expect(easternDigits('12:30'), '١٢:٣٠');
      expect(easternDigits('31/12/2026'), '٣١/١٢/٢٠٢٦');
      expect(easternDigits('75%'), '٧٥٪');
      expect(easternDigits('145°'), '١٤٥°');
      expect(easternDigits('۰۱۲۳۴۵۶۷۸۹'), '٠١٢٣٤٥٦٧٨٩');
      expect(easternDigits('المغرب 5:48'), 'المغرب ٥:٤٨');
      expect(easternDigits(33), '٣٣');
      // كاتب بيانات الودجتات يمر بالدالة نفسها.
      expect(arabicDigits('5:48'), '٥:٤٨');
      expect(arabicDigits('100%'), '١٠٠٪');
      expect(hasNonEasternDigits('٥:٤٨'), isFalse);
      expect(hasNonEasternDigits('5:48'), isTrue);
    });

    test('العزل يحفظ ترتيب الخانات داخل الجملة العربية', () {
      expect(NumberText.isolate('12:30'), '\u2066١٢:٣٠\u2069');
      expect(
        NumberText.isolate('٨/١'),
        '\u2066٨/١\u2069',
      );
    });

    testWidgets('NumberText يعرض مشرقياً معزولاً LTR ولو كتب غربياً',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          locale: Locale('ar'),
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                children: <Widget>[
                  NumberText('12:30'),
                  NumberText('75%'),
                  NumberText(
                    '5:48',
                    style: TextStyle(fontFamily: AppFonts.oswald),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final List<String> texts = _allTexts(tester);
      expect(texts, contains('\u2066١٢:٣٠\u2069'));
      expect(texts, contains('\u2066٧٥٪\u2069'));
      expect(texts, contains('\u2066٥:٤٨\u2069'));
      for (final String text in texts) {
        expect(hasNonEasternDigits(text), isFalse, reason: text);
      }
      // أوزوالد لا يحمل المشرقية، فاحتياطي عربي متناغم.
      final Text oswaldText = tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere((Text t) => t.style?.fontFamily == AppFonts.oswald);
      expect(
        oswaldText.style?.fontFamilyFallback,
        contains(AppFonts.plexArabic),
      );
      expect(oswaldText.textDirection, TextDirection.ltr);
    });
  });

  group('أدوار خطوط الصور بتناغم', () {
    test('الافتراضي خطوط الصور بالتحديد', () {
      const HomeWidgetFontRoles roles =
          HomeWidgetFontRoles(HomeWidgetFontFamily.plex);
      expect(roles.arabic, AppFonts.almarai);
      expect(roles.display, AppFonts.katibeh);
      expect(roles.ayah, AppFonts.amiri);
      expect(roles.heroThin, AppFonts.poppins);
      expect(roles.heroCondensed, AppFonts.oswald);
    });

    test('عائلة عربية مختارة تصير خط العربي كله ويبقى الرقم', () {
      for (final HomeWidgetFontFamily family in <HomeWidgetFontFamily>[
        HomeWidgetFontFamily.cairo,
        HomeWidgetFontFamily.tajawal,
        HomeWidgetFontFamily.amiri,
        HomeWidgetFontFamily.ruqaa,
        HomeWidgetFontFamily.thuluth,
        HomeWidgetFontFamily.almarai,
      ]) {
        final HomeWidgetFontRoles roles = HomeWidgetFontRoles(family);
        expect(roles.arabic, family.flutterFamily, reason: family.id);
        expect(roles.display, family.flutterFamily, reason: family.id);
        expect(roles.ayah, family.flutterFamily, reason: family.id);
        expect(roles.heroThin, AppFonts.poppins, reason: family.id);
        expect(roles.heroCondensed, AppFonts.oswald, reason: family.id);
      }
    });

    test('بوبينز وأوزوالد يتبادلان دور الرقم ولا يرسمان عربياً', () {
      const HomeWidgetFontRoles poppins =
          HomeWidgetFontRoles(HomeWidgetFontFamily.poppins);
      expect(poppins.heroThin, AppFonts.poppins);
      expect(poppins.heroCondensed, AppFonts.poppins);
      expect(poppins.arabic, AppFonts.almarai);
      const HomeWidgetFontRoles oswald =
          HomeWidgetFontRoles(HomeWidgetFontFamily.oswald);
      expect(oswald.heroThin, AppFonts.oswald);
      expect(oswald.heroCondensed, AppFonts.oswald);
      expect(oswald.arabic, AppFonts.almarai);
      expect(oswald.display, AppFonts.katibeh);
    });
  });

  testWidgets('معاينات الأحد عشر بتصميمها النهائي وأرقام مشرقية بلا إنجليزي',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        home: Scaffold(
          body: SingleChildScrollView(child: WidgetsSection()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // معلومة بطل كل ودجت حقيقية في معاينته، لا وصف لها.
    final String joined = _allTexts(tester).join('\n');
    for (final String hero in <String>[
      'مواقيت الصلاة',
      'أوقات الصلاة',
      'المتبقي على المغرب',
      'الصلاة القادمة',
      'المغرب',
      'بعد ساعة و',
      'الجمعة',
      'يناير',
      'بقي',
      'آيات على ورد اليوم',
      'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      'سبّح',
      'وَقُل رَّبِّ زِدْنِي عِلْمًا',
      'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
      'اتجاه القبلة',
      'أم درمان',
      'رمضان',
      'الإفطار',
      'الإمساك',
    ]) {
      expect(joined, contains(hero), reason: 'بطل معاينة غائب: $hero');
    }
    // لا وصف بدل التصميم بعد اليوم.
    expect(joined, isNot(contains('وقتها بخط كبير')));
    expect(joined, isNot(contains('رقم اليوم كبيراً')));
    // لا رقم غربي ولا حرف إنجليزي في القسم كله.
    for (final String text in _allTexts(tester)) {
      expect(hasNonEasternDigits(text), isFalse, reason: text);
      expect(
        RegExp('[A-Za-z]').hasMatch(text),
        isFalse,
        reason: 'إنجليزي في المعاينة: $text',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('الخمسة تصاميم تختار بسهولة من لوح كل ودجت بلا حذف',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.hamishalmushaf.quran/widgets'),
      (MethodCall call) async => 1,
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('app.hamishalmushaf.quran/widgets'),
        null,
      );
    });
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        home: Scaffold(
          body: SingleChildScrollView(child: WidgetsSection()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final Finder preview =
        find.bySemanticsLabel(RegExp('^عدّل مظهر ودجت ')).first;
    await tester.ensureVisible(preview);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(preview);
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      find.textContaining('خمسة تصاميم لكل ودجت'),
      findsOneWidget,
    );
    for (final HomeWidgetDesignVariant variant
        in HomeWidgetDesignVariant.values) {
      expect(
        find.bySemanticsLabel(RegExp('^تصميم ${variant.labelAr}')),
        findsOneWidget,
        reason: 'تصميم ${variant.labelAr} غائب أو مكرر',
      );
    }
    // اختيار كل تصميم يغير المعاينة ويحفظ، والخمسة باقية.
    for (final HomeWidgetDesignVariant variant
        in HomeWidgetDesignVariant.values) {
      final Finder tile =
          find.bySemanticsLabel(RegExp('^تصميم ${variant.labelAr}'));
      await tester.scrollUntilVisible(
        tile,
        120,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 40,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(tile);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.bySemanticsLabel('تصميم ${variant.labelAr}، مختار'),
        findsOneWidget,
        reason: 'تصميم ${variant.labelAr} لم يختر',
      );
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(HomeWidgetAppearance.designVariantStorageKey),
        variant.id,
      );
      // سطر الحالة فوق المعاينة الحية يسمي التصميم المختار.
      expect(
        find.textContaining('الآن: تصميم ${variant.labelAr}'),
        findsOneWidget,
        reason: 'معاينة تصميم ${variant.labelAr} لم تظهر',
      );
    }
    for (final String text in _allTexts(tester)) {
      expect(hasNonEasternDigits(text), isFalse, reason: text);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('المقاسان الصغير والكبير بلا فيض وبأكبر خط',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{
      HomeWidgetAppearance.designVariantStorageKey: 'kaaba',
      HomeWidgetAppearance.fontFamilyStorageKey: 'oswald',
      HomeWidgetAppearance.fontSizeStorageKey: 130,
    });
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        home: Scaffold(
          body: SingleChildScrollView(child: WidgetsSection()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    for (final String size in <String>['٢×٢', '٤×٤', '٤×٢']) {
      final Finder chip = find
          .bySemanticsLabel(RegExp('^مقاس $size لودجت مواقيت الصلاة'))
          .first;
      await tester.ensureVisible(chip);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(chip);
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull, reason: 'فيض عند مقاس $size');
    }
    for (final String text in _allTexts(tester)) {
      expect(hasNonEasternDigits(text), isFalse, reason: text);
    }
  });
}
