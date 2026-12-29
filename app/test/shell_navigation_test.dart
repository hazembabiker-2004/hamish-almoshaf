/// التنقل بين الأبواب الخمسة، كبر أيقونة المفتوح، Loading، والإعدادات.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';
import 'package:hamish_almushaf/features/shell/hamish_shell.dart';

import 'helpers/hamish_harness.dart';

/// يدخل الهيكل ويتجاوز الإنترو حتى تستقر «اليوم».
Future<void> enterShell(WidgetTester tester) async {
  await pumpScreen(tester, const HamishShell());
  // «اليوم» وأبوابها موجودة من أول إطار تحت الإنترو (0.1.4)،
  // فالجاهزية للضغط هي انتهاء الإنترو نفسه لا ظهور الأبواب.
  final ready = await pumpUntil(
    tester,
    () =>
        find.byType(IntroScreen).evaluate().isEmpty &&
        kDoors.every((door) => hasText(tester, door)),
  );
  expect(ready, isTrue, reason: 'الهيكل لم يصل إلى «اليوم» بعد الإنترو');
  await settleLoading(tester);
}

/// أحجام أيقونات الأبواب السفلية مرتبة من اليمين (RTL: الأول يميناً).
List<double> bottomDoorIconSizes(WidgetTester tester) {
  final height = tester.view.physicalSize.height;
  final icons = <({double dx, double size})>[];
  final doorIcons = find.descendant(
    of: find.byType(BottomDoors),
    matching: find.byType(HamishIconView),
  );
  for (final element in doorIcons.evaluate()) {
    // أيقونات const متطابقة قد تتشارك النسخة؛ نطابق العنصر نفسه.
    final finder = find.byElementPredicate((e) => identical(e, element));
    final center = tester.getCenter(finder);
    if (center.dy < height - 140) continue;
    // الحجم المرئي بعد AnimatedScale، لا حجم التخطيط الثابت.
    icons.add((dx: center.dx, size: tester.getRect(finder).width));
  }
  icons.sort((a, b) => b.dx.compareTo(a.dx)); // اليمين أولاً في RTL
  return icons.map((e) => e.size).toList();
}

void main() {
  // جذر التطبيق ينشئ المشغل الواحد بمؤقتات قناته؛ يصفّر
  // بعد كل اختبار فلا مؤقت معلقاً بعد تفكيك الشجرة.
  setUp(() {
    mockHamishAudioChannels();
    addTearDown(AudioPlayerService.resetForTesting);
    addTearDown(DownloadService.resetForTesting);
  });
  group('الأبواب الخمسة', () {
    testWidgets('موجودة كلها أسفل الشاشة', (tester) async {
      await enterShell(tester);
      final height = tester.view.physicalSize.height;

      for (final door in kDoors) {
        final finder = find.text(door);
        expect(finder, findsWidgets, reason: 'الباب «$door» مفقود');
        final lowestDy = finder
            .evaluate()
            .map((e) => tester.getCenter(find.byWidget(e.widget)).dy)
            .reduce((a, b) => a > b ? a : b);
        expect(lowestDy, greaterThan(height - 140),
            reason: '«$door» ليس في الشريط السفلي');
      }
    });

    testWidgets('التنقل بينها يعمل باباً باباً', (tester) async {
      await enterShell(tester);

      // علامة محتوى متوقعة لكل باب (عنوانه على الأقل).
      const markers = <String, List<String>>{
        'المصحف': <String>['المصحف', 'سورة'],
        'القراء': <String>['القراء', 'تعلّم التلاوة', 'تعلم التلاوة'],
        'الأذكار': <String>['الأذكار', 'ذكر'],
        'المواقيت': <String>['المواقيت', 'الصلاة', 'الفجر'],
        'اليوم': <String>['آية اليوم', 'اليوم'],
      };

      for (final door in markers.keys) {
        await tapBottomLabel(tester, door);
        await settleLoading(tester);
        final seen = markers[door]!.any((m) => hasText(tester, m));
        expect(seen, isTrue,
            reason: 'بعد ضغط «$door» لم يظهر محتواه؛ النصوص: '
                '${visibleTexts(tester)}');
        expectNoLayoutException(tester, 'باب $door');
      }
    });

    testWidgets('أيقونة الباب المفتوح أكبر من بقية الأبواب', (tester) async {
      await enterShell(tester);

      void expectOpenIconBigger(int openIndex, String when) {
        final sizes = bottomDoorIconSizes(tester);
        expect(sizes.length, greaterThanOrEqualTo(5),
            reason: 'أيقونات الأبواب ناقصة $when: $sizes');
        final open = sizes[openIndex];
        final others = <double>[
          for (var i = 0; i < sizes.length; i++)
            if (i != openIndex) sizes[i],
        ];
        final biggestOther = others.reduce((a, b) => a > b ? a : b);
        // العقد: 1.35 مرة؛ نقبل 1.2 حداً أدنى لامتصاص فروق الرسم.
        expect(open, greaterThanOrEqualTo(biggestOther * 1.2),
            reason: 'أيقونة المفتوح ليست أكبر $when: $sizes');
      }

      expectOpenIconBigger(0, 'عند فتح «اليوم»');

      await tapBottomLabel(tester, 'القراء');
      await settleLoading(tester);
      expectOpenIconBigger(2, 'بعد فتح «القراء»');
    });

    testWidgets('أهداف لمس الأبواب مريحة لكل الأعمار (44 على الأقل)',
        (tester) async {
      await enterShell(tester);
      final height = tester.view.physicalSize.height;

      for (final door in kDoors) {
        final label = find.text(door).evaluate().reduce((a, b) {
          final da = tester.getCenter(find.byWidget(a.widget)).dy;
          final db = tester.getCenter(find.byWidget(b.widget)).dy;
          return da > db ? a : b;
        });
        // أقرب جدّ قابل للضغط فوق النص.
        final tappable = find.ancestor(
          of: find.byWidget(label.widget),
          matching: find.byWidgetPredicate(
            (w) =>
                w is InkWell ||
                w is GestureDetector ||
                w is IconButton ||
                w is TextButton,
          ),
        );
        expect(tappable, findsWidgets,
            reason: 'باب «$door» بلا منطقة ضغط واضحة');
        final size = tester.getSize(tappable.first);
        expect(size.height, greaterThanOrEqualTo(44),
            reason: 'هدف لمس «$door» قصير: $size (الشاشة $height)');
        expect(size.width, greaterThanOrEqualTo(44),
            reason: 'هدف لمس «$door» ضيق: $size');
      }
    });
  });

  group('Loading عند فتح الصفحات', () {
    testWidgets('ضغط هيدر Slide يمر بـLoading ثم يفتح القراء', (tester) async {
      await enterShell(tester);

      final size = tester.view.physicalSize;
      await tester.tapAt(Offset(size.width / 2, size.height * 0.34));

      var sawLoading = false;
      final opened = await pumpUntil(
        tester,
        () {
          if (isLoadingVisible(tester)) sawLoading = true;
          return hasText(tester, 'تعلّم التلاوة') ||
              hasText(tester, 'تعلم التلاوة');
        },
        timeout: const Duration(seconds: 6),
        step: const Duration(milliseconds: 50),
      );

      expect(opened, isTrue,
          reason: 'لم تفتح شاشة القراء بعد ضغط الهيدر؛ النصوص: '
              '${visibleTexts(tester)}');
      expect(sawLoading, isTrue,
          reason: 'فتحت القراء بلا Loading أساسي ظاهر — '
              'Loading مطلوب عند فتح كل صفحة');
    });
  });

  group('الإعدادات من فوق', () {
    testWidgets('تفتح من أيقونة الأعلى والرجوع يعيد إلى اليوم', (tester) async {
      await enterShell(tester);

      final settingsIcon = find.byWidgetPredicate(
        (w) => w is HamishIconView && w.icon == HamishIcon.settings,
      );
      expect(settingsIcon, findsWidgets);
      await tester.tap(settingsIcon.first);
      await settleLoading(tester);

      expect(hasText(tester, 'الإعدادات'), isTrue,
          reason: 'لم تفتح الإعدادات؛ النصوص: ${visibleTexts(tester)}');

      // لا وضع مبسط ولا إعادة إنترو في الإعدادات أبداً.
      for (final forbidden in <String>[
        'وضع مبسط',
        'المبسط',
        'إعادة المقدمة',
        'إعادة الإنترو',
        'إعادة الانترو',
      ]) {
        expect(hasText(tester, forbidden), isFalse,
            reason: 'ظهر خيار ممنوع في الإعدادات: «$forbidden»');
      }

      // الرجوع: نص «رجوع» أو أيقونة chevron أو زر رجوع قياسي.
      if (hasText(tester, 'رجوع')) {
        await tester.tap(find.text('رجوع').first);
      } else if (find.byType(BackButton).evaluate().isNotEmpty) {
        await tester.tap(find.byType(BackButton).first);
      } else {
        final chevron = find.byWidgetPredicate(
          (w) => w is HamishIconView && w.icon == HamishIcon.chevron,
        );
        expect(chevron, findsWidgets,
            reason: 'لا وسيلة رجوع ظاهرة في الإعدادات');
        await tester.tap(chevron.first);
      }
      await settleLoading(tester);

      expect(hasText(tester, 'آية اليوم') || hasText(tester, 'اليوم'), isTrue,
          reason: 'الرجوع من الإعدادات لم يعد إلى «اليوم»');
      expectNoLayoutException(tester, 'بعد الرجوع من الإعدادات');
    });
  });
}
