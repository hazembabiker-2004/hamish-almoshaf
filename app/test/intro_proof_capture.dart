/// التقاط لقطات إثبات مراحل الإنترو (قبل/بعد) — يوسف التفاعل.
///
/// لا يدخل مجموعة الاختبارات المعتادة (ليس ‎*_test.dart‎)؛ يشغَّل صراحة:
///   flutter test --dart-define=INTRO_PHASE=before \
///     test/intro_proof_capture.dart
///   flutter test --dart-define=INTRO_PHASE=after \
///     test/intro_proof_capture.dart
/// وتكتب اللقطات في ‎../intro-proof/<phase>/‎ بخطوط حقيقية.
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';

import 'helpers/hamish_harness.dart';

const String _phase = String.fromEnvironment('INTRO_PHASE');

/// لحظات الالتقاط بالملي ثانية من بدء الإنترو الكامل لكل مرحلة،
/// موزعة على بناء النجمة وكتابة الاسم والمحتويات والشعار والتلاشي.
const Map<String, List<int>> _stageTimesMs = <String, List<int>>{
  'before': <int>[350, 1100, 1900, 2600, 3400, 4200, 4650],
  'after': <int>[350, 1100, 1900, 2700, 3600, 4500, 5400, 5850],
};

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    final Directory dir = Directory('../intro-proof/$_phase');
    await dir.create(recursive: true);
    await File('${dir.path}/$fileName')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final int loaded = await loadRealFontsFromAssets();
    expect(loaded, greaterThan(0), reason: 'الخطوط الحقيقية غير محملة');
    expect(_stageTimesMs.containsKey(_phase), isTrue,
        reason: 'عرّف INTRO_PHASE=before أو after');
  });

  testWidgets('لقطات مراحل الإنترو الكامل', (tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: IntroScreen(full: true, onFinished: () {}),
      ),
    );
    var elapsedMs = 0;
    final List<int> times = _stageTimesMs[_phase]!;
    for (int i = 0; i < times.length; i++) {
      await tester.pump(Duration(milliseconds: times[i] - elapsedMs));
      elapsedMs = times[i];
      await _capture(
        tester,
        boundaryKey,
        'stage-${i + 1}-${times[i]}ms.png',
      );
    }
    expectNoLayoutException(tester, 'لقطات الإنترو');
  });

  testWidgets('لقطة الإنترو الكامل عند 280 وتقليل الحركة', (tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: IntroScreen(full: true, onFinished: () {}),
      ),
      size: const Size(280, 640),
      disableAnimations: true,
    );
    await tester.pump(const Duration(milliseconds: 150));
    await _capture(tester, boundaryKey, 'reduced-motion-280.png');
    expectNoLayoutException(tester, 'إنترو تقليل الحركة 280');
  });

  testWidgets('لقطة الإنترو المختصر قبل التلاشي', (tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: IntroScreen(full: false, onFinished: () {}),
      ),
    );
    await tester
        .pump(const Duration(milliseconds: _phase == 'before' ? 950 : 1400));
    await _capture(tester, boundaryKey, 'short-intro.png');
    expectNoLayoutException(tester, 'الإنترو المختصر');
  });
}
