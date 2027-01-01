/// روابط المطور المباشرة، وكسل أقسام الإعدادات الثقيلة حتى
/// أول فتح، وحركة الهامش الهادئة الواحدة، وألوانه غير المشعة.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/settings/developer_links.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';
import 'package:hamish_almushaf/features/settings/widgets/appearance_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';

import 'helpers/hamish_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('روابط المطور المباشرة', () {
    test('واتساب بصيغته الرسمية ووجهة wa.me المباشرة', () {
      final DeveloperLink whatsapp = kDeveloperLinks.singleWhere(
        (DeveloperLink link) => link.id == 'whatsapp',
      );
      expect(whatsapp.display,
          '+249 925 385 818'); // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
      expect(whatsapp.url,
          'https://wa.me/249925385818'); // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
    });

    test('فيسبوك وإنستغرام والموقع وGitHub بوجهاتها المباشرة', () {
      final Map<String, DeveloperLink> byId = <String, DeveloperLink>{
        for (final DeveloperLink link in kDeveloperLinks) link.id: link,
      };
      expect(byId['facebook']!.display, 'حازم بابكر الجيلي');
      expect(
        byId['facebook']!.url,
        'https://www.facebook.com/profile.php?id=100079613217318',
      );
      expect(byId['instagram']!.display, '@hazem_babiker_algiely');
      expect(
        byId['instagram']!.url,
        'https://www.instagram.com/hazem_babiker_algiely/',
      );
      expect(byId['website']!.url, 'https://hazem-babiker.vercel.app');
      expect(byId['github']!.url, 'https://github.com/hazembabiker-2004');
      for (final DeveloperLink link in kDeveloperLinks) {
        expect(
          link.url.startsWith('https://') || link.url.startsWith('mailto:'),
          isTrue,
          reason: 'رابط ${link.id} بلا وجهة مباشرة آمنة',
        );
      }
    });

    test('الفتح يعبر القناة الأصلية بالرابط نفسه ويعيد نجاحه', () async {
      const MethodChannel channel = MethodChannel(DeveloperLinksChannel.name);
      final List<MethodCall> calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      final DeveloperLink whatsapp = kDeveloperLinks.singleWhere(
        (DeveloperLink link) => link.id == 'whatsapp',
      );
      expect(await openDeveloperLink(whatsapp), isTrue);
      expect(calls.single.method, 'openUrl');
      expect(
        (calls.single.arguments as Map<Object?, Object?>)['url'],
        'https://wa.me/249925385818', // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
      );
    });

    testWidgets('عن المطور يعرض الأيقونات والرقم الرسمي مكتوباً',
        (tester) async {
      await pumpScreen(
        tester,
        const SingleChildScrollView(child: AboutCard()),
        size: const Size(390, 2400),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
          find.text(
              '+249 925 385 818'), // secret_scan:allow رقم واتساب عام بأمر حازم
          findsOneWidget); // secret_scan:allow رقم واتساب عام بأمر حازم في عن المطور
      expect(find.text('حازم بابكر الجيلي'), findsOneWidget);
      expect(find.text('@hazem_babiker_algiely'), findsOneWidget);
      expect(
        find.byType(DeveloperLinkIconView),
        findsNWidgets(kDeveloperLinks.length),
      );
      expectNoLayoutException(tester, 'روابط المطور');
    });
  });

  group('أقسام الإعدادات كسولة حتى أول فتح', () {
    testWidgets('لا قسم ثقيل يبنى عند فتح الإعدادات، والتركيز عند فتحه فقط',
        (tester) async {
      FocusSection.debugClearAppsCache();
      const MethodChannel focusChannel =
          MethodChannel('app.hamishalmushaf.quran/focus');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(focusChannel, (MethodCall call) async {
        return switch (call.method) {
          'getSessionStatus' => <String, Object?>{
              'active': false,
              'startedAtMillis': 0,
              'endsAtMillis': 0,
              'remainingMillis': 0,
              'blockedPackages': <String>[],
              'doNotDisturbApplied': false,
              'sdkInt': 36,
            },
          'listLaunchableApps' => <Map<String, Object?>>[
              <String, Object?>{
                'packageName': 'com.example.social',
                'label': 'تطبيق التواصل',
                'category': 'social',
                'isSystem': false,
                'neverBlocked': false,
                'neverBlockReason': null,
              },
            ],
          _ => null,
        };
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(focusChannel, null);
        FocusSection.debugClearAppsCache();
      });
      await pumpScreen(tester, SettingsScreen(onBack: () {}));
      await tester.pump(const Duration(milliseconds: 300));

      // عناوين الأقسام حاضرة، ومحتواها الثقيل غير موجود أصلاً:
      // لا قناة تركيز ولا أذونات ولا إشعارات ولا ودجتات قبل الفتح.
      expect(find.text('التركيز وحجب التطبيقات'), findsOneWidget);
      expect(find.byType(FocusSection), findsNothing);
      expect(find.byType(PermissionsSection), findsNothing);
      expect(find.byType(NotificationsSection), findsNothing);
      expect(find.byType(WidgetsSection), findsNothing);

      await tester.ensureVisible(find.text('التركيز وحجب التطبيقات'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('التركيز وحجب التطبيقات'));
      await tester.pump();
      expect(find.byType(FocusSection), findsOneWidget);
      // حركة الفتح تستقر ثم القراءة المؤجلة تنتهي بصدق في
      // بيئة بلا قناة أصلية: زر إعادة القراءة لا تعليق.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('تطبيق التواصل'), findsOneWidget);
      expectNoLayoutException(tester, 'فتح قسم التركيز');
    });
  });

  group('حركة الهامش الهادئة وألوانه', () {
    test('منحنى واحد هادئ بلا تجاوز في كل الفتح والإغلاق', () {
      expect(HamishMotion.curve.transform(0), 0);
      expect(HamishMotion.curve.transform(1), 1);
      for (double t = 0; t <= 1; t += 0.05) {
        final double value = HamishMotion.curve.transform(t);
        expect(value, inInclusiveRange(0, 1));
      }
      final ThemeData theme = AppTheme.light;
      expect(
        theme.pageTransitionsTheme.builders[TargetPlatform.android],
        isA<HamishPageTransitionsBuilder>(),
      );
      expect(
        theme.expansionTileTheme.expansionAnimationStyle?.curve,
        HamishMotion.enterCurve,
      );
      expect(
        theme.expansionTileTheme.expansionAnimationStyle?.reverseCurve,
        HamishMotion.exitCurve,
      );
      // منحنى الدخول الهادئ المقصود Cubic(0.32, 0.72, 0.24, 1):
      // يبدأ بلا قفزة سرعة، يتجاوز النصف قبل منتصف الزمن،
      // ويستقر بذيل طويل ناعم بلا تجاوز ولا ارتداد، ومنحنى
      // الخروج صورته الهادئة، وأسلوبا الأقسام والألواح عليهما.
      expect(HamishMotion.enterCurve, const Cubic(0.32, 0.72, 0.24, 1));
      expect(HamishMotion.exitCurve, const Cubic(0.55, 0.06, 0.68, 0.55));
      expect(HamishMotion.enterCurve.transform(0), 0);
      expect(HamishMotion.enterCurve.transform(1), 1);
      expect(HamishMotion.enterCurve.transform(0.5), greaterThan(0.5));
      double previous = 0;
      for (double t = 0; t <= 1; t += 0.02) {
        final double value = HamishMotion.enterCurve.transform(t);
        expect(value, inInclusiveRange(0, 1));
        expect(value, greaterThanOrEqualTo(previous));
        previous = value;
      }
      expect(HamishMotion.expansionStyle.curve, HamishMotion.enterCurve);
      expect(HamishMotion.expansionStyle.reverseCurve, HamishMotion.exitCurve);
      expect(HamishMotion.sheetStyle.curve, HamishMotion.enterCurve);
      expect(HamishMotion.sheetStyle.reverseCurve, HamishMotion.exitCurve);
    });

    test('مدد الفتح والإغلاق والتنزيل واحدة في الطرق والألواح', () {
      final HamishPageRoute<void> route =
          HamishPageRoute<void>(builder: (_) => const SizedBox());
      expect(route.transitionDuration, HamishMotion.page);
      expect(route.reverseTransitionDuration, HamishMotion.pageReverse);
      final HamishPageRoute<void> reduced = HamishPageRoute<void>(
        builder: (_) => const SizedBox(),
        reduceMotion: true,
      );
      expect(reduced.transitionDuration, Duration.zero);
      expect(reduced.reverseTransitionDuration, Duration.zero);
      expect(HamishMotion.sheetStyle.duration, HamishMotion.sheet);
      expect(
          HamishMotion.sheetStyle.reverseDuration, HamishMotion.sheetReverse);
      expect(HamishMotion.expansionStyle.duration, HamishMotion.section);
      expect(HamishMotion.expansionStyle.reverseDuration,
          HamishMotion.sectionReverse);
      // سرعة المنحنى صفر عند الطرفين فلا تسارع مفاجئ ولا ارتداد.
      expect(HamishMotion.curve.transform(0.01), lessThan(0.01));
      expect(HamishMotion.curve.transform(0.99), greaterThan(0.99));
      double previous = 0;
      for (double t = 0; t <= 1; t += 0.02) {
        final double value = HamishMotion.curve.transform(t);
        expect(value, greaterThanOrEqualTo(previous));
        previous = value;
      }
    });

    testWidgets('تقليل الحركة يصفر المدد وأساليب الألواح والأقسام',
        (tester) async {
      late Duration duration;
      late AnimationStyle sheet;
      late AnimationStyle expansion;
      await pumpScreen(
        tester,
        Builder(
          builder: (BuildContext context) {
            duration = HamishMotion.durationFor(context, HamishMotion.section);
            sheet = HamishMotion.sheetStyleFor(context);
            expansion = HamishMotion.expansionStyleFor(context);
            return const SizedBox();
          },
        ),
        disableAnimations: true,
      );
      expect(duration, Duration.zero);
      expect(sheet, AnimationStyle.noAnimation);
      expect(expansion, AnimationStyle.noAnimation);
    });

    testWidgets('كل أقسام الإعدادات مطوية كسولة بنفس الطريقة', (tester) async {
      await pumpScreen(tester, SettingsScreen(onBack: () {}));
      await tester.pump(const Duration(milliseconds: 300));
      // لا قسم يبنى قبل فتحه، بما فيه المظهر وعن التطبيق
      // اللذان كانا مفتوحين دائماً يثقلان فتح الإعدادات.
      expect(find.byType(AppearanceSection), findsNothing);
      expect(find.byType(AboutCard), findsNothing);
      expect(find.text('المظهر ولون التطبيق'), findsWidgets);
      expect(find.text('عن التطبيق والمطور'), findsWidgets);
      // فهرس القسم يفتحه بحركته نفسها ثم يظهر محتواه.
      await tester.tap(find.text('المظهر ولون التطبيق').first);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(AppearanceSection), findsOneWidget);
      expectNoLayoutException(tester, 'توحيد أقسام الإعدادات');
    });

    test('الألوان المشعة خفضت تشبعها بهدوء مع بقاء التباين', () {
      for (final Color color in <Color>[
        AppColors.nightGold,
        AppColors.nightMosque,
        AppColors.nightClay,
        HamishPalette.light.gold,
        HamishPalette.light.clay,
        HamishPalette.light.mist,
      ]) {
        expect(
          HSLColor.fromColor(color).saturation,
          lessThan(0.52),
          reason: 'لون ما زال مشعاً: $color',
        );
      }
    });
  });
}
