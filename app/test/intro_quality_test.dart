/// اختبارات جودة إنترو «هامش المصحف» — يوسف التفاعل.
///
/// العقود المثبتة: بلا زر وبلا كلمة تخطي، نجمة تبنى بمراحل، اسم
/// رقعة يكتب بموضع ثابت ويستقر كاملاً بلا قناع، محتويات ست تتتابع
/// وتبقى كلها مقروءة، شعار، تلاشٍ أخير، مدد معلومة للكامل
/// والمختصر، تقليل حركة ثابت مكتمل، وتجاوب بلا استثناء تخطيط.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_star.dart';

import 'helpers/hamish_harness.dart';

const List<String> _contents = <String>[
  'آياتٌ تُتلى',
  'تلاوة وقراء السودان',
  'تفسير',
  'أذكار',
  'مواقيت وقبلة',
  'ورد وحفظ',
];

double _opacityOf(WidgetTester tester, String key) {
  final Opacity widget = tester.widget<Opacity>(
    find.byKey(ValueKey<String>(key)),
  );
  return widget.opacity;
}

void main() {
  group('عقود الإنترو', () {
    testWidgets('بلا أي زر أو كلمة تخطي أو إعادة في أي لحظة', (tester) async {
      await pumpScreen(tester, IntroScreen(full: true, onFinished: () {}));
      for (final int ms in <int>[400, 1600, 3200, 5200]) {
        await tester.pump(Duration(milliseconds: ms == 400 ? 400 : 1200));
        for (final String forbidden in <String>[
          'تخطي',
          'تخطى',
          'Skip',
          'إعادة الإنترو',
          'متصل',
          'أوفلاين',
        ]) {
          expect(hasText(tester, forbidden), isFalse,
              reason: 'ظهرت «$forbidden» في الإنترو عند $ms');
        }
        expect(find.byType(TextButton), findsNothing);
        expect(find.byType(ElevatedButton), findsNothing);
        expect(find.byType(IconButton), findsNothing);
        expect(find.byType(InkWell), findsNothing);
      }
      expectNoLayoutException(tester, 'عقود الإنترو');
    });

    testWidgets('المحتويات تتتابع بترتيبها وتبقى كلها ظاهرة', (tester) async {
      await pumpScreen(tester, IntroScreen(full: true, onFinished: () {}));
      await tester.pump(const Duration(milliseconds: 1000));
      // قبل زمن المحتويات كلها مخفية لكن محجوزة المواضع.
      for (int i = 0; i < 6; i++) {
        expect(_opacityOf(tester, 'intro-content-$i'), 0,
            reason: 'العبارة $i ظهرت قبل وقتها');
        expect(hasText(tester, _contents[i]), isTrue,
            reason: 'العبارة «${_contents[i]}» غائبة من الشجرة');
      }
      // عند 4.9 ثانية: الأوليان استقرتا والثالثة في طريقها
      // والأخيرة لم تبدأ بعد — تتابع حقيقي لا ظهور دفعة واحدة.
      await tester.pump(const Duration(milliseconds: 3900));
      expect(_opacityOf(tester, 'intro-content-0'), 1);
      expect(_opacityOf(tester, 'intro-content-1'), 1);
      expect(
          _opacityOf(tester, 'intro-content-2'), inInclusiveRange(0.05, 0.95));
      expect(_opacityOf(tester, 'intro-content-5'), 0);
      // عند 7 ثوانٍ كل الست باقية بكامل وضوحها مع الشعار:
      // لا كلمة اختفت قبل أن تُقرأ ولا اختفى المشهد بسرعة.
      await tester.pump(const Duration(milliseconds: 2100));
      for (int i = 0; i < 6; i++) {
        expect(_opacityOf(tester, 'intro-content-$i'), 1,
            reason: 'العبارة «${_contents[i]}» لم تبقَ ظاهرة');
      }
      expect(_opacityOf(tester, 'intro-slogan'), 1);
      expect(_opacityOf(tester, 'intro-scene-fade'), 1);
      expectNoLayoutException(tester, 'تتابع المحتويات');
    });

    testWidgets('الاسم يكتب بموضع ثابت ويستقر كاملاً بلا قناع', (tester) async {
      await pumpScreen(tester, IntroScreen(full: true, onFinished: () {}));
      // منتصف الكتابة المطولة نحو 2.5 ثانية.
      await tester.pump(const Duration(milliseconds: 2500));
      final Finder name = find.byKey(const ValueKey<String>('intro-name'));
      expect(name, findsOneWidget);
      expect(find.byType(ShaderMask), findsOneWidget,
          reason: 'حافة كتابة الاسم الناعمة غائبة أثناء الكتابة');
      final Rect during = tester.getRect(name);
      // بعد اكتمال الكتابة: نفس الموضع والحجم تماماً، وبلا قناع.
      await tester.pump(const Duration(milliseconds: 1300));
      final Rect after = tester.getRect(name);
      expect(after.center.dx, closeTo(during.center.dx, 0.5),
          reason: 'الاسم قفز أفقياً أثناء الكتابة: $during ثم $after');
      expect(after.width, closeTo(during.width, 0.5));
      expect(find.byType(ShaderMask), findsNothing,
          reason: 'بقي قناع على الاسم بعد اكتماله فيعرّضه للقص');
      final Text text = tester.widget<Text>(name);
      expect(text.data, 'هامش المصحف');
      expect(text.style?.fontFamily, 'ArefRuqaa');
      expect(after.left, greaterThanOrEqualTo(0));
      expect(after.right, lessThanOrEqualTo(390));
      expectNoLayoutException(tester, 'كتابة الاسم');
    });

    testWidgets('الكامل 7.6 ثانية ويتلاشى قبل أن ينتهي مرة واحدة',
        (tester) async {
      var finishes = 0;
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () => finishes++),
      );
      await tester.pump(const Duration(milliseconds: 6900));
      expect(finishes, 0, reason: 'انتهى الكامل قبل وقته');
      expect(_opacityOf(tester, 'intro-scene-fade'), 1);
      // داخل التلاشي الأخير المشهد يخفّ بهدوء لا يختفي فجأة.
      await tester.pump(const Duration(milliseconds: 500));
      final double fading = _opacityOf(tester, 'intro-scene-fade');
      expect(fading, inInclusiveRange(0.05, 0.95),
          reason: 'لا تلاشٍ تدريجي قبل النهاية: $fading');
      await tester.pump(const Duration(milliseconds: 400));
      expect(finishes, 1);
      await tester.pump(const Duration(seconds: 2));
      expect(finishes, 1, reason: 'onFinished استدعي أكثر من مرة');
    });

    testWidgets('المختصر بلا محتويات وينتهي في نحو 2.6 ثانية', (tester) async {
      var finishes = 0;
      await pumpScreen(
        tester,
        IntroScreen(full: false, onFinished: () => finishes++),
      );
      await tester.pump(const Duration(milliseconds: 2300));
      for (final String phrase in _contents) {
        expect(hasText(tester, phrase), isFalse,
            reason: 'ظهرت «$phrase» في الإنترو المختصر');
      }
      expect(hasText(tester, 'هامش المصحف'), isTrue);
      expect(_opacityOf(tester, 'intro-slogan'), greaterThan(0.9));
      expect(finishes, 0);
      await tester.pump(const Duration(milliseconds: 400));
      expect(finishes, 1);
      expectNoLayoutException(tester, 'الإنترو المختصر');
    });

    testWidgets('تقليل الحركة: مشهد مكتمل ثابت من أول لحظة', (tester) async {
      var finishes = 0;
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () => finishes++),
        disableAnimations: true,
      );
      await tester.pump(const Duration(milliseconds: 120));
      for (int i = 0; i < 6; i++) {
        expect(_opacityOf(tester, 'intro-content-$i'), 1,
            reason: 'المحتوى $i غير مكتمل مع تقليل الحركة');
      }
      expect(_opacityOf(tester, 'intro-slogan'), 1);
      expect(find.byType(ShaderMask), findsNothing,
          reason: 'قناع كتابة متحرك مع تقليل الحركة');
      final IntroStar star = tester.widget<IntroStar>(
        find.byKey(const ValueKey<String>('intro-star')),
      );
      expect(star.progress, greaterThan(0.9),
          reason: 'النجمة غير مكتملة مع تقليل الحركة');
      // ثابت فعلاً: لا شيء يتغير قبل التلاشي الأخير.
      await tester.pump(const Duration(milliseconds: 600));
      expect(_opacityOf(tester, 'intro-scene-fade'), 1);
      await tester.pump(const Duration(milliseconds: 1000));
      expect(finishes, 1, reason: 'إنترو تقليل الحركة لم ينتهِ قصيراً');
      expectNoLayoutException(tester, 'تقليل الحركة');
    });
  });

  group('تجاوب الإنترو', () {
    for (final Size size in <Size>[
      const Size(280, 640),
      const Size(360, 740),
      const Size(412, 915),
      const Size(768, 1024),
      const Size(844, 390),
    ]) {
      testWidgets('بلا استثناء عند $size', (tester) async {
        await pumpScreen(
          tester,
          IntroScreen(full: true, onFinished: () {}),
          size: size,
        );
        await tester.pump(const Duration(milliseconds: 2000));
        expectNoLayoutException(tester, 'إنترو $size أثناء الكتابة');
        await tester.pump(const Duration(milliseconds: 3400));
        expectNoLayoutException(tester, 'إنترو $size مكتملاً');
        final Rect name = tester.getRect(
          find.byKey(const ValueKey<String>('intro-name')),
        );
        expect(name.left, greaterThanOrEqualTo(0),
            reason: 'الاسم مقصوص يساراً عند $size: $name');
        expect(name.right, lessThanOrEqualTo(size.width),
            reason: 'الاسم خارج الشاشة عند $size: $name');
      });
    }

    testWidgets('خط نظام 200% عند 280 بلا قص ولا استثناء', (tester) async {
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () {}),
        size: const Size(280, 640),
        textScale: 2,
        disableAnimations: true,
      );
      await tester.pump(const Duration(milliseconds: 150));
      expectNoLayoutException(tester, 'إنترو 280 خط 200%');
      final Rect name = tester.getRect(
        find.byKey(const ValueKey<String>('intro-name')),
      );
      expect(name.left, greaterThanOrEqualTo(0));
      expect(name.right, lessThanOrEqualTo(280));
    });
  });

  group('رسّام النجمة', () {
    test('مراحل البناء ترسم صوراً مختلفة متعاقبة', () async {
      final List<int> hashes = <int>[];
      for (final double progress in <double>[0.05, 0.22, 0.48, 0.74, 1]) {
        final ui.PictureRecorder recorder = ui.PictureRecorder();
        final Canvas canvas = Canvas(recorder);
        IntroStarPainter(progress: progress)
            .paint(canvas, const Size(200, 200));
        final ui.Image image = await recorder.endRecording().toImage(200, 200);
        final ByteData? bytes =
            await image.toByteData(format: ui.ImageByteFormat.png);
        expect(bytes, isNotNull);
        expect(bytes!.lengthInBytes, greaterThan(500),
            reason: 'مرحلة $progress فارغة تقريباً');
        hashes.add(Object.hashAll(bytes.buffer.asUint8List()));
        image.dispose();
      }
      expect(hashes.toSet(), hasLength(hashes.length),
          reason: 'مراحل النجمة لا تتغير بصرياً: $hashes');
    });

    test('إعادة الرسم عند تغير التقدّم فقط', () {
      expect(
        const IntroStarPainter(progress: 0.5)
            .shouldRepaint(const IntroStarPainter(progress: 0.5)),
        isFalse,
      );
      expect(
        const IntroStarPainter(progress: 0.6)
            .shouldRepaint(const IntroStarPainter(progress: 0.5)),
        isTrue,
      );
    });
  });
}
