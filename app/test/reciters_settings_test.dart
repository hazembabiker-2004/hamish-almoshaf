/// القراء و«تعلّم التلاوة» بالمشايخ الثلاثة، والإعدادات وحدها.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/app_version.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';

import 'helpers/hamish_harness.dart';

void main() {
  group('شاشة القراء', () {
    testWidgets('خيار «تعلّم التلاوة» ظاهر', (tester) async {
      await pumpScreen(tester, const RecitersScreen());
      await settleLoading(tester);

      final found = await scrollToText(tester, 'تعلّم التلاوة') ||
          await scrollToText(tester, 'تعلم التلاوة');
      expect(found, isTrue,
          reason: 'خيار تعلّم التلاوة غير موجود؛ النصوص: '
              '${visibleTexts(tester)}');
      expectNoLayoutException(tester, 'القراء');
    });

    testWidgets('اختيار «تعلّم التلاوة» يظهر المشايخ الثلاثة بأسمائهم',
        (tester) async {
      await pumpScreen(tester, const RecitersScreen());
      await settleLoading(tester);

      final option = find.textContaining('تعلّم التلاوة').evaluate().isNotEmpty
          ? find.textContaining('تعلّم التلاوة')
          : find.textContaining('تعلم التلاوة');
      if (option.evaluate().isEmpty) {
        await scrollToText(tester, 'التلاوة');
      }
      final target = find.textContaining('التلاوة');
      expect(target, findsWidgets, reason: 'لا خيار تعلّم تلاوة للضغط');
      await tester.ensureVisible(target.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(target.first);
      await settleLoading(tester);

      for (final sheikh in kTeacherSheikhs) {
        final found = await scrollToText(tester, sheikh);
        expect(found, isTrue,
            reason: 'الشيخ «$sheikh» لم يظهر بعد تعلّم التلاوة؛ '
                'النصوص: ${visibleTexts(tester)}');
      }
      expectNoLayoutException(tester, 'مشايخ تعلّم التلاوة');
    });
  });

  group('شاشة الإعدادات', () {
    testWidgets('تعرض عنوانها وزر الرجوع يستدعي onBack', (tester) async {
      var wentBack = false;
      await pumpScreen(
        tester,
        SettingsScreen(onBack: () => wentBack = true),
      );
      await settleLoading(tester);

      expect(hasText(tester, 'الإعدادات'), isTrue,
          reason: 'عنوان الإعدادات مفقود؛ النصوص: ${visibleTexts(tester)}');

      if (hasText(tester, 'رجوع')) {
        await tester.tap(find.text('رجوع').first);
      } else if (find.byType(BackButton).evaluate().isNotEmpty) {
        await tester.tap(find.byType(BackButton).first);
      } else {
        final chevron = find.byWidgetPredicate(
          (w) => w is HamishIconView && w.icon == HamishIcon.chevron,
        );
        expect(chevron, findsWidgets, reason: 'لا زر رجوع في الإعدادات');
        await tester.tap(chevron.first);
      }
      await tester.pump(const Duration(milliseconds: 200));
      expect(wentBack, isTrue, reason: 'زر الرجوع لم يستدعِ onBack');
    });

    test('إصدار عن التطبيق موحد مع pubspec حرفياً', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      final RegExpMatch? match =
          RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)', multiLine: true)
              .firstMatch(pubspec);
      expect(match, isNotNull, reason: 'سطر version غائب من pubspec');
      expect(match!.group(1), kAppVersion,
          reason: 'المعروض في عن التطبيق يفترق عن إصدار الحزمة');
      expect(kAppVersion, '0.3.9');
      expect(match.group(2), '29');
    });

    testWidgets('عن التطبيق يعرض الإصدار والمصادر وعن المطور', (tester) async {
      await pumpScreen(
        tester,
        const SingleChildScrollView(child: AboutCard()),
      );
      await settleLoading(tester);
      // الرقم معزول باتجاهه داخل النص العربي (\u2066…\u2069)
      // حتى لا تنعكس أجزاؤه، والتوقع حرفي كما يعرض.
      expect(
        find.text('الإصدار \u2066$kAppVersion\u2069'),
        findsOneWidget,
      );
      expect(find.text('المصادر والحقوق'), findsWidgets);
      expect(find.text('عن المطور'), findsOneWidget);
      expect(find.text('حازم بابكر'), findsOneWidget);
      expectNoLayoutException(tester, 'عن التطبيق');
    });

    testWidgets('لا وضع مبسط ولا إعادة إنترو ولا حالة اتصال', (tester) async {
      await pumpScreen(tester, SettingsScreen(onBack: () {}));
      await settleLoading(tester);

      for (final forbidden in <String>[
        'وضع مبسط',
        'المبسط',
        'إعادة المقدمة',
        'إعادة الإنترو',
        'متصل',
        'غير متصل',
        'offline',
        'online',
      ]) {
        expect(hasText(tester, forbidden), isFalse,
            reason: 'خيار/كلمة ممنوعة في الإعدادات: «$forbidden»');
      }
    });
  });
}
