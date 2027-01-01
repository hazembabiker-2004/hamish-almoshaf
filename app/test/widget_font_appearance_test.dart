import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

/// رقائق التصميم والخط والحجم داخل لوح يفتح بضغط معاينة
/// ودجت في الإعدادات، لا في متن القسم.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 40,
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _openWidgetEditor(WidgetTester tester) async {
  final Finder preview =
      find.bySemanticsLabel(RegExp('^عدّل مظهر ودجت ')).first;
  await _reveal(tester, preview);
  await tester.tap(preview);
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  group('عقد خط الودجتات', () {
    test('الافتراضي زجاجي داكن بخط الواجهة بحجم عادي', () {
      const HomeWidgetAppearance appearance = HomeWidgetAppearance();
      expect(appearance.toWidgetValues(), <String, Object?>{
        'widget_design_variant': 'glass_dark',
        'widget_font_family': 'plex',
        'widget_font_scale_percent': 100,
      });
    });

    test('كل عائلة مرخصة وحجم يصلان العقد بقيمهما الثابتة', () {
      for (final HomeWidgetFontFamily family in HomeWidgetFontFamily.values) {
        for (final HomeWidgetFontSize size in HomeWidgetFontSize.values) {
          final Map<String, Object?> values = HomeWidgetAppearance(
            fontFamily: family,
            fontSize: size,
          ).toWidgetValues();
          expect(values['widget_font_family'], family.id);
          expect(values['widget_font_scale_percent'], size.percent);
        }
      }
      expect(
        HomeWidgetFontFamily.values.map(
          (HomeWidgetFontFamily family) => family.flutterFamily,
        ),
        <String>[
          AppFonts.plexArabic,
          AppFonts.cairo,
          AppFonts.tajawal,
          AppFonts.amiri,
          AppFonts.ruqaa,
          AppFonts.katibeh,
          AppFonts.almarai,
          AppFonts.poppins,
          AppFonts.oswald,
        ],
      );
    });

    test('كل متغير تصميم يصل العقد بقيمته الثابتة', () {
      for (final HomeWidgetDesignVariant variant
          in HomeWidgetDesignVariant.values) {
        final Map<String, Object?> values =
            HomeWidgetAppearance(designVariant: variant).toWidgetValues();
        expect(values['widget_design_variant'], variant.id);
        // لا أسلوب ولا وضعية ولا لون تمييز في العقد بعد الدمج.
        expect(values.containsKey('widget_style'), isFalse);
        expect(values.containsKey('widget_mode'), isFalse);
        expect(values.containsKey('widget_accent'), isFalse);
      }
      expect(
        HomeWidgetDesignVariant.values
            .map((HomeWidgetDesignVariant v) => v.id)
            .toList(),
        <String>[
          'glass_dark',
          'bright_photo',
          'thuluth_gold',
          'nabawi',
          'kaaba',
        ],
      );
      expect(
        HomeWidgetDesignVariant.values
            .map((HomeWidgetDesignVariant v) => v.labelAr)
            .toList(),
        <String>[
          'زجاجي داكن',
          'أبيض مشرق بصورة',
          'ثلث ذهبي',
          'المسجد النبوي',
          'الكعبة كاملة',
        ],
      );
      expect(
        HomeWidgetDesignVariant.fromStorage('تصميم-غريب'),
        HomeWidgetDesignVariant.glassDark,
      );
      expect(
        HomeWidgetDesignVariant.fromStorage(null),
        HomeWidgetDesignVariant.glassDark,
      );
      expect(HomeWidgetDesignVariant.glassDark.isDark, isTrue);
      expect(HomeWidgetDesignVariant.thuluthGold.isDark, isTrue);
      expect(HomeWidgetDesignVariant.kaaba.isDark, isTrue);
      expect(HomeWidgetDesignVariant.brightPhoto.isDark, isFalse);
      expect(HomeWidgetDesignVariant.nabawi.isDark, isFalse);
    });

    test('قيم محفوظة غريبة تعود للافتراضي ولا تكسر شيئاً', () {
      expect(
        HomeWidgetFontFamily.fromStorage('خط-غريب'),
        HomeWidgetFontFamily.plex,
      );
      expect(HomeWidgetFontFamily.fromStorage(null), HomeWidgetFontFamily.plex);
      expect(HomeWidgetFontSize.fromStorage(999), HomeWidgetFontSize.normal);
      expect(HomeWidgetFontSize.fromStorage(null), HomeWidgetFontSize.normal);
    });

    test('تغيير الخط وحده يحفظ متغير التصميم والحجم', () {
      const HomeWidgetAppearance appearance = HomeWidgetAppearance(
        designVariant: HomeWidgetDesignVariant.nabawi,
        fontSize: HomeWidgetFontSize.large,
      );
      final HomeWidgetAppearance next =
          appearance.copyWith(fontFamily: HomeWidgetFontFamily.ruqaa);
      expect(next.designVariant, HomeWidgetDesignVariant.nabawi);
      expect(next.fontSize, HomeWidgetFontSize.large);
      expect(next.fontFamily, HomeWidgetFontFamily.ruqaa);
    });
  });

  testWidgets('اختيار خط وحجم في الإعدادات يحفظ ويكتب عقد الودجت',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final List<Map<Object?, Object?>> writes = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('app.hamishalmushaf.quran/widgets'),
      (MethodCall call) async {
        if (call.method == 'writeWidgetData') {
          final Map<Object?, Object?> args =
              call.arguments as Map<Object?, Object?>;
          writes.add(args['values']! as Map<Object?, Object?>);
          return 1;
        }
        return null;
      },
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

    // القسم نفسه للمعاينات فقط: الرقائق لا تظهر إلا في اللوح.
    expect(find.text('عناصر الشاشة الرئيسية'), findsOneWidget);
    expect(
      find.text('اضغط المعاينة لتعديل التصميم والخط وحجمه'),
      findsWidgets,
    );
    expect(find.text('خط الودجتات'), findsNothing);
    expect(find.text('حجم خط الودجتات'), findsNothing);
    await _openWidgetEditor(tester);

    expect(find.text('التصميم'), findsOneWidget);
    expect(find.text('زجاجي داكن'), findsOneWidget);
    expect(find.text('أبيض مشرق بصورة'), findsOneWidget);
    expect(find.text('ثلث ذهبي'), findsOneWidget);
    expect(find.text('المسجد النبوي'), findsOneWidget);
    expect(find.text('الكعبة كاملة'), findsOneWidget);
    expect(
      find.bySemanticsLabel('تصميم زجاجي داكن، مختار'),
      findsOneWidget,
    );
    expect(find.text('خط الودجتات'), findsOneWidget);
    expect(find.text('حجم خط الودجتات'), findsOneWidget);
    expect(find.text('خط الواجهة'), findsOneWidget);
    expect(find.text('أميري'), findsOneWidget);
    expect(find.text('رقعة'), findsOneWidget);
    await _reveal(tester, find.text('أميري'));
    await tester.tap(find.text('أميري'));
    await tester.pump(const Duration(milliseconds: 300));
    await _reveal(tester, find.text('أكبر ١٣٠٪'));
    await tester.tap(find.text('أكبر ١٣٠٪'));
    await tester.pump(const Duration(milliseconds: 300));
    final Finder kaaba = find.bySemanticsLabel('تصميم الكعبة كاملة');
    await _reveal(tester, kaaba);
    await tester.tap(kaaba);
    await tester.pump(const Duration(milliseconds: 300));

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(HomeWidgetAppearance.fontFamilyStorageKey),
      'amiri',
    );
    expect(prefs.getInt(HomeWidgetAppearance.fontSizeStorageKey), 130);
    expect(
      prefs.getString(HomeWidgetAppearance.designVariantStorageKey),
      'kaaba',
    );
    expect(writes, isNotEmpty);
    expect(writes.last['widget_font_family'], 'amiri');
    expect(writes.last['widget_font_scale_percent'], 130);
    expect(writes.last['widget_design_variant'], 'kaaba');
    expect(writes.last.containsKey('widget_style'), isFalse);
    expect(writes.last.containsKey('widget_mode'), isFalse);
    expect(writes.last.containsKey('widget_accent'), isFalse);
    expect(
      find.bySemanticsLabel('تصميم الكعبة كاملة، مختار'),
      findsOneWidget,
    );
    expect(find.textContaining('تصميم الكعبة كاملة'), findsWidgets);
    expect(find.textContaining('بخط أميري بحجم أكبر'), findsWidgets);

    // إغلاق اللوح يبقي ملاحظة التطبيق ظاهرة في القسم.
    await tester.ensureVisible(find.text('تم، هذا تصميمي'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('تم، هذا تصميمي'));
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('خط الودجتات'), findsNothing);
    expect(find.textContaining('طبقنا تصميم الكعبة كاملة'), findsOneWidget);
    expect(find.textContaining('بخط أميري بحجم أكبر'), findsOneWidget);
  });

  testWidgets('خط محفوظ يظهر مختاراً عند فتح لوح تعديل ودجت',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{
      HomeWidgetAppearance.designVariantStorageKey: 'thuluth_gold',
      HomeWidgetAppearance.fontFamilyStorageKey: 'ruqaa',
      HomeWidgetAppearance.fontSizeStorageKey: 85,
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
    await _openWidgetEditor(tester);

    expect(find.bySemanticsLabel('تصميم ثلث ذهبي، مختار'), findsOneWidget);
    expect(find.bySemanticsLabel('رقعة، مختار'), findsOneWidget);
    expect(find.bySemanticsLabel('صغير ٨٥٪، مختار'), findsOneWidget);
  });
}
