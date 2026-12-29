/// الإنترو و«اليوم» وهيدر Slide — عقود BUILD_STATUS.md.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/shell/hamish_shell.dart';

import 'helpers/hamish_harness.dart';

void main() {
  // جذر التطبيق ينشئ المشغل الواحد بمؤقتات قناته؛ يصفّر
  // بعد كل اختبار فلا مؤقت معلقاً بعد تفكيك الشجرة.
  setUp(() {
    mockHamishAudioChannels();
    addTearDown(AudioPlayerService.resetForTesting);
    addTearDown(DownloadService.resetForTesting);
  });
  group('الإنترو', () {
    testWidgets('بلا أي زر أو كلمة تخطي إطلاقاً', (tester) async {
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () {}),
      );
      await tester.pump(const Duration(milliseconds: 600));

      for (final forbidden in <String>['تخطي', 'تخطى', 'Skip', 'skip']) {
        expect(
          hasText(tester, forbidden),
          isFalse,
          reason: 'ظهرت كلمة «$forbidden» في الإنترو وهي ممنوعة نهائياً',
        );
      }
      expectNoLayoutException(tester, 'الإنترو');
    });

    testWidgets('ينتهي تلقائياً ويستدعي onFinished', (tester) async {
      var finished = false;
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () => finished = true),
      );

      final done = await pumpUntil(tester, () => finished);
      expect(done, isTrue, reason: 'الإنترو لم ينتهِ خلال 12 ثانية');
    });

    testWidgets('داخل الهيكل: ينتهي إلى «اليوم» بأبوابها الخمسة',
        (tester) async {
      await pumpScreen(tester, const HamishShell());

      final reachedToday = await pumpUntil(
        tester,
        () => kDoors.every((door) => hasText(tester, door)),
      );
      expect(
        reachedToday,
        isTrue,
        reason: 'لم نصل إلى «اليوم» بعد الإنترو؛ النصوص: '
            '${visibleTexts(tester)}',
      );
      expectNoLayoutException(tester, 'اليوم بعد الإنترو');
    });
  });

  group('هيدر Slide في اليوم', () {
    testWidgets('يعرض اسم شيخ بارزاً في النصف العلوي', (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      );
      await settleLoading(tester);

      const generic = <String>{
        'اليوم',
        'هامش المصحف',
        'الإعدادات',
        'آية اليوم',
        'نموذج',
      };
      // الهيدر تحت الشريط العلوي ووسم النموذج، واسمه قرب قاعه:
      // نبحث في النصف العلوي من الشاشة.
      final headerHeight = tester.view.physicalSize.height * 0.6;
      final headerNames = <String>[];
      for (final element in find.byType(Text).evaluate()) {
        final text = element.widget as Text;
        final value = (text.data ?? '').trim();
        if (value.isEmpty || generic.contains(value)) continue;
        final center = tester.getCenter(find.byWidget(text));
        if (center.dy > headerHeight) continue;
        final fontSize = text.style?.fontSize ?? 14;
        if (fontSize >= 24) headerNames.add(value);
      }

      expect(
        headerNames,
        isNotEmpty,
        reason: 'لا اسم شيخ بارز في هيدر Slide؛ نصوص الشاشة: '
            '${visibleTexts(tester)}',
      );

      // وقارئ الشاشة يسمع الاسم ومعنى الضغط، لا صورة صامتة.
      final semanticsLabel = find.bySemanticsLabel(
        RegExp('الشيخ .+ اضغط لفتح القراء'),
      );
      expect(semanticsLabel, findsWidgets,
          reason: 'هيدر Slide بلا تسمية دلالية باسم الشيخ');
      semanticsHandle.dispose();
    });

    testWidgets('الضغط على الهيدر يفتح القراء', (tester) async {
      var openedReciters = false;
      await pumpScreen(
        tester,
        TodayScreen(
          onOpenReciters: () => openedReciters = true,
          onOpenSettings: () {},
        ),
      );
      await settleLoading(tester);

      // مركز منطقة الهيدر أفقياً، بعيداً عن زر الإعدادات في الطرف.
      final size = tester.view.physicalSize;
      await tester.tapAt(Offset(size.width / 2, size.height * 0.34));
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        openedReciters,
        isTrue,
        reason: 'الضغط على هيدر Slide لم يفتح القراء',
      );
    });

    testWidgets('زر الإعدادات من فوق يستدعي onOpenSettings', (tester) async {
      var openedSettings = false;
      await pumpScreen(
        tester,
        TodayScreen(
          onOpenReciters: () {},
          onOpenSettings: () => openedSettings = true,
        ),
      );
      await settleLoading(tester);

      final settingsIcon = find.byWidgetPredicate(
        (w) => w is HamishIconView && w.icon == HamishIcon.settings,
      );
      expect(settingsIcon, findsWidgets,
          reason: 'لا أيقونة إعدادات في أعلى «اليوم»');

      // الأيقونة في الربع العلوي فعلاً.
      final center = tester.getCenter(settingsIcon.first);
      expect(center.dy, lessThan(tester.view.physicalSize.height / 4));

      await tester.tap(settingsIcon.first);
      await tester.pump(const Duration(milliseconds: 200));
      expect(openedSettings, isTrue);
    });

    testWidgets('لا أيقونة أو كلمة حالة اتصال أبداً', (tester) async {
      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      );
      await settleLoading(tester);

      for (final forbidden in <String>[
        'متصل',
        'غير متصل',
        'أوفلاين',
        'أونلاين',
        'offline',
        'online',
      ]) {
        expect(hasText(tester, forbidden), isFalse,
            reason: 'ظهرت كلمة حالة اتصال «$forbidden» وهي ممنوعة');
      }
    });
  });
}
