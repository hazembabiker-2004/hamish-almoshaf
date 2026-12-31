import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  group('عقد خط الودجتات', () {
    test('الافتراضي خط الواجهة بحجم عادي مع الأسلوب واللون', () {
      const HomeWidgetAppearance appearance = HomeWidgetAppearance();
      expect(appearance.toWidgetValues(), <String, Object?>{
        'widget_style': 'liquid',
        'widget_accent': 'mosque',
        'widget_mode': 'hamish',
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

    test('كل تصميم ووضعية يصلان العقد بقيمهما الثابتة', () {
      for (final HomeWidgetStyle style in HomeWidgetStyle.values) {
        for (final HomeWidgetMode mode in HomeWidgetMode.values) {
          final Map<String, Object?> values = HomeWidgetAppearance(
            style: style,
            mode: mode,
          ).toWidgetValues();
          expect(values['widget_style'], style.id);
          expect(values['widget_mode'], mode.id);
        }
      }
      expect(
        HomeWidgetStyle.values.map((HomeWidgetStyle s) => s.id),
        containsAll(<String>['mihrab', 'zellij', 'dawn']),
      );
      expect(HomeWidgetMode.fromStorage('وضعية-غريبة'), HomeWidgetMode.hamish);
      expect(HomeWidgetMode.fromStorage(null), HomeWidgetMode.hamish);
      expect(HomeWidgetStyle.mihrab.isDark, isTrue);
      expect(HomeWidgetStyle.dawn.isDark, isFalse);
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

    test('تغيير الخط وحده يحفظ الأسلوب واللون والحجم', () {
      const HomeWidgetAppearance appearance = HomeWidgetAppearance(
        style: HomeWidgetStyle.night,
        accent: HomeWidgetAccent.gold,
        fontSize: HomeWidgetFontSize.large,
      );
      final HomeWidgetAppearance next =
          appearance.copyWith(fontFamily: HomeWidgetFontFamily.ruqaa);
      expect(next.style, HomeWidgetStyle.night);
      expect(next.accent, HomeWidgetAccent.gold);
      expect(next.fontSize, HomeWidgetFontSize.large);
      expect(next.fontFamily, HomeWidgetFontFamily.ruqaa);
    });
  });

  testWidgets('اختيار خط وحجم في الإعدادات يحفظ ويكتب عقد الودجت',
      (WidgetTester tester) async {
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

    expect(find.text('وضعية العرض'), findsOneWidget);
    expect(find.text('هامش'), findsOneWidget);
    expect(find.text('زجاجي بسيط'), findsOneWidget);
    expect(find.text('محراب'), findsOneWidget);
    expect(find.text('زليج'), findsOneWidget);
    expect(find.text('فجر'), findsOneWidget);
    expect(find.text('خط الودجتات'), findsOneWidget);
    expect(find.text('حجم خط الودجتات'), findsOneWidget);
    expect(find.text('خط الواجهة'), findsOneWidget);
    expect(find.text('أميري'), findsOneWidget);
    expect(find.text('رقعة'), findsOneWidget);

    await tester.ensureVisible(find.text('أميري'));
    await tester.tap(find.text('أميري'));
    await tester.pump();
    await tester.ensureVisible(find.text('أكبر ١٣٠٪'));
    await tester.tap(find.text('أكبر ١٣٠٪'));
    await tester.pump();
    await tester.ensureVisible(find.text('بطل كبير'));
    await tester.tap(find.text('بطل كبير'));
    await tester.pump();
    await tester.ensureVisible(find.text('محراب'));
    await tester.tap(find.text('محراب'));
    await tester.pump();

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(HomeWidgetAppearance.fontFamilyStorageKey),
      'amiri',
    );
    expect(prefs.getInt(HomeWidgetAppearance.fontSizeStorageKey), 130);
    expect(writes, isNotEmpty);
    expect(writes.last['widget_font_family'], 'amiri');
    expect(writes.last['widget_font_scale_percent'], 130);
    expect(writes.last['widget_style'], 'mihrab');
    expect(writes.last['widget_mode'], 'hero');
    expect(writes.last['widget_accent'], 'mosque');
    expect(
      prefs.getString(HomeWidgetAppearance.modeStorageKey),
      'hero',
    );
    expect(
      prefs.getString(HomeWidgetAppearance.styleStorageKey),
      'mihrab',
    );
    expect(find.textContaining('بوضعية بطل كبير'), findsOneWidget);
    expect(find.textContaining('بخط أميري بحجم أكبر'), findsOneWidget);
  });

  testWidgets('خط محفوظ يظهر مختاراً عند فتح قسم الودجتات',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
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

    expect(find.bySemanticsLabel('رقعة، مختار'), findsOneWidget);
    expect(find.bySemanticsLabel('صغير ٨٥٪، مختار'), findsOneWidget);
  });
}
