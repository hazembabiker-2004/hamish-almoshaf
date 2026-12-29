import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/app.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_icon_platform.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';
import 'package:hamish_almushaf/features/settings/widgets/appearance_section.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'helpers/hamish_harness.dart';

/// نسبة تباين WCAG بين لونين، لحساب مقروئية الليل والنهار
/// بأرقام لا بانطباع.
double contrast(Color a, Color b) {
  double luminance(Color color) {
    double channel(double value) => value <= 0.04045
        ? value / 12.92
        : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  final double la = luminance(a);
  final double lb = luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  // جذر التطبيق ينشئ المشغل الواحد بمؤقتات قناته؛ يصفّر
  // بعد كل اختبار فلا مؤقت معلقاً بعد تفكيك الشجرة.
  setUp(() {
    mockHamishAudioChannels();
    addTearDown(AudioPlayerService.resetForTesting);
    addTearDown(DownloadService.resetForTesting);
  });
  group('لوحة الليل: تباين عالٍ موثق', () {
    const HamishPalette dark = HamishPalette.dark;

    test('النص الأساسي العاجي فوق 12:1 على الورق الليلي والبطاقة', () {
      expect(contrast(dark.ink, AppColors.nightPaper), greaterThan(12));
      expect(contrast(dark.ink, dark.card), greaterThan(12));
      expect(contrast(dark.ink, dark.scaffold), greaterThan(14));
    });

    test('الذهب الليلي والأخضر المضيء مقروءان فوق 9:1', () {
      expect(contrast(dark.goldText, AppColors.nightPaper), greaterThan(9));
      expect(contrast(dark.primary, AppColors.nightPaper), greaterThan(9));
      expect(contrast(dark.heading, dark.card), greaterThan(9));
    });

    test('النص الثانوي والطيني وحدود الذهب فوق حدود القراءة', () {
      expect(contrast(dark.inkMuted, dark.card), greaterThan(9));
      expect(contrast(dark.clay, AppColors.nightPaper), greaterThan(7));
      expect(contrast(dark.gold, AppColors.nightPaper), greaterThan(6));
    });

    test('نص الزر الممتلئ الليلي فوق 6.5:1 والمختار مقروء', () {
      expect(
        contrast(dark.onPrimaryButton, dark.primaryButton),
        greaterThan(6.5),
      );
      expect(contrast(dark.ink, dark.mist), greaterThan(7));
      expect(contrast(dark.onSnackBar, dark.snackBar), greaterThan(8));
    });

    test('اللوحة الفاتحة لم تتغير عن النموذج المعتمد', () {
      const HamishPalette light = HamishPalette.light;
      expect(light.scaffold, AppColors.paperWarm);
      expect(light.card, AppColors.paper);
      expect(light.ink, AppColors.ink);
      expect(light.primary, AppColors.mosque);
      expect(contrast(light.ink, light.card), greaterThan(14));
    });
  });

  group('ثيما التطبيق', () {
    test('الليلي داكن فعلاً بسطح أخضر عميق وحبر عاجي', () {
      final ThemeData dark = AppTheme.dark;
      expect(dark.brightness, Brightness.dark);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(dark.scaffoldBackgroundColor, AppColors.nightScaffold);
      expect(dark.colorScheme.surface, AppColors.nightPaper);
      expect(dark.colorScheme.onSurface, AppColors.nightInk);
      expect(dark.textTheme.bodyLarge?.color, AppColors.nightInk);
      expect(dark.extension<HamishPalette>(), HamishPalette.dark);
    });

    test('الفاتح كما كان بورقه العاجي', () {
      final ThemeData light = AppTheme.light;
      expect(light.brightness, Brightness.light);
      expect(light.scaffoldBackgroundColor, AppColors.paperWarm);
      expect(light.colorScheme.surface, AppColors.paper);
      expect(light.extension<HamishPalette>(), HamishPalette.light);
    });

    test('أهداف اللمس لا تقل عن 56 في الوضعين', () {
      for (final ThemeData theme in <ThemeData>[
        AppTheme.light,
        AppTheme.dark
      ]) {
        final Size? filled = theme.filledButtonTheme.style?.minimumSize
            ?.resolve(<WidgetState>{});
        expect(filled?.height, greaterThanOrEqualTo(56));
        expect(theme.listTileTheme.minTileHeight, greaterThanOrEqualTo(56));
      }
    });
  });

  group('متحكم المظهر والحفظ المحلي', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('بلا اختيار محفوظ يكون حسب النظام', () async {
      final AppearanceController controller = AppearanceController();
      await controller.load();
      expect(controller.mode, AppearanceMode.system);
      expect(controller.mode.themeMode, ThemeMode.system);
    });

    test('الاختيار يحفظ محلياً ويقرأ في تشغيل تالٍ', () async {
      final AppearanceController controller = AppearanceController();
      await controller.setMode(AppearanceMode.dark);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppearanceController.storageKey), 'dark');

      final AppearanceController nextLaunch = AppearanceController();
      await nextLaunch.load();
      expect(nextLaunch.mode, AppearanceMode.dark);
    });

    test('قيمة محفوظة غريبة تعود لحسب النظام ولا تكسر شيئاً', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        AppearanceController.storageKey: 'قيمة-غريبة',
      });
      final AppearanceController controller = AppearanceController();
      await controller.load();
      expect(controller.mode, AppearanceMode.system);
    });

    test('التغيير يعلم المستمعين فوراً', () async {
      final AppearanceController controller = AppearanceController();
      int notices = 0;
      controller.addListener(() => notices++);
      await controller.setMode(AppearanceMode.light);
      expect(controller.mode, AppearanceMode.light);
      expect(notices, 1);
    });
  });

  group('قسم المظهر في الإعدادات', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    Widget harness(AppearanceController controller) {
      return ListenableBuilder(
        listenable: controller,
        builder: (BuildContext context, Widget? child) {
          return MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: controller.mode.themeMode,
            locale: const Locale('ar'),
            home: Scaffold(
              body: SingleChildScrollView(
                child: AppearanceSection(controller: controller),
              ),
            ),
          );
        },
      );
    }

    testWidgets('الخيارات الثلاثة ظاهرة بأسمائها وشرحها',
        (WidgetTester tester) async {
      final AppearanceController controller = AppearanceController();
      await tester.pumpWidget(harness(controller));
      expect(find.text('المظهر'), findsWidgets);
      expect(find.text('فاتح'), findsOneWidget);
      expect(find.text('ليلي'), findsOneWidget);
      expect(find.text('حسب النظام'), findsOneWidget);
      expect(find.textContaining('ورق ليلي أخضر عميق'), findsOneWidget);
    });

    testWidgets('ضغط «ليلي» يقلب الثيم فوراً ويحفظ الاختيار',
        (WidgetTester tester) async {
      final AppearanceController controller = AppearanceController();
      await tester.pumpWidget(harness(controller));
      await tester.tap(find.text('ليلي'));
      await tester.pumpAndSettle();

      expect(controller.mode, AppearanceMode.dark);
      final BuildContext context = tester.element(find.text('ليلي'));
      expect(Theme.of(context).brightness, Brightness.dark);
      expect(context.hamish, HamishPalette.dark);
      expect(find.textContaining('المظهر الآن: ليلي'), findsOneWidget);

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppearanceController.storageKey), 'dark');
    });

    testWidgets('ضغط «فاتح» بعد الليلي يعيد الورق العاجي',
        (WidgetTester tester) async {
      final AppearanceController controller = AppearanceController();
      await controller.setMode(AppearanceMode.dark);
      await tester.pumpWidget(harness(controller));
      await tester.tap(find.text('فاتح'));
      await tester.pumpAndSettle();

      expect(controller.mode, AppearanceMode.light);
      final BuildContext context = tester.element(find.text('فاتح'));
      expect(Theme.of(context).brightness, Brightness.light);
      expect(context.hamish, HamishPalette.light);
    });
  });

  testWidgets('جذر التطبيق مربوط بالمتحكم: ليلي محفوظ يفتح ليلياً',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AppearanceController.storageKey: 'dark',
    });
    final AppearanceController controller = AppearanceController();
    await controller.load();
    await tester.pumpWidget(HamishApp(appearanceController: controller));
    await tester.pump();

    final MaterialApp app =
        tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(app.darkTheme?.brightness, Brightness.dark);
    expect(app.theme?.brightness, Brightness.light);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('تبديل المود ولون التطبيق يقلب شاشة قارئة للألوان الخام فوراً',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    addTearDown(() {
      AppColors.night = false;
      AppColors.choice = AppColorChoice.paper;
    });
    final AppearanceController controller =
        AppearanceController(iconGateway: const _FakeIconGateway());
    await controller.setMode(AppearanceMode.light);
    await tester.pumpWidget(HamishApp(appearanceController: controller));
    await tester.pump();

    Color shellBackground() =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;
    expect(shellBackground(), HamishPalette.light.card);
    expect(AppColors.night, isFalse);

    // الهيكل يقرأ AppColors.paper ولا يعتمد على الثيم، وكان
    // يبقى على الفاتح بعد تبديل المود حتى إعادة بناء عابرة.
    await controller.setMode(AppearanceMode.dark);
    await tester.pump();
    await tester.pump();
    expect(AppColors.night, isTrue);
    expect(shellBackground(), HamishPalette.dark.card);

    await controller.setColorChoice(AppColorChoice.mosque);
    await tester.pump();
    await tester.pump();
    expect(shellBackground(), HamishPalette.mosqueDark.card);

    await controller.setMode(AppearanceMode.light);
    await tester.pump();
    await tester.pump();
    expect(AppColors.night, isFalse);
    expect(shellBackground(), HamishPalette.mosqueLight.card);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

/// بوابة أيقونة وهمية: تبديل اللون في الاختبار لا ينتظر
/// قناة منصة حقيقية داخل زمن وهمي.
final class _FakeIconGateway implements AppIconGateway {
  const _FakeIconGateway();

  @override
  Future<bool> apply(AppColorChoice choice) async => true;
}
