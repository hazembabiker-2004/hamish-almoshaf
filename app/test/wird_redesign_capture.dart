/// التقاط لقطات قبل/بعد لإعادة تصميم صفحة الورد والختمة والحفظ.
///
/// لا يدخل مجموعة الاختبارات المعتادة (ليس ‎*_test.dart‎)؛ يشغَّل صراحة:
///   flutter test --dart-define=WIRD_PHASE=before \
///     test/wird_redesign_capture.dart
///   flutter test --dart-define=WIRD_PHASE=after \
///     test/wird_redesign_capture.dart
/// وتكتب اللقطات في ‎test/goldens/wird_redesign_<phase>_*.png‎
/// بخطوط حقيقية وحالة مزروعة غنية (سلسلة وختمة جارية وحفظ).
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/wird/wird_screen.dart';

import 'helpers/hamish_harness.dart';

const String _phase = String.fromEnvironment('WIRD_PHASE');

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
    final Directory dir = Directory('test/goldens');
    await dir.create(recursive: true);
    await File('${dir.path}/$fileName')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

WirdState _seeded(DateTime today) {
  final Map<String, WirdDayRecord> days = <String, WirdDayRecord>{};
  for (int back = 1; back <= 20; back++) {
    if (back == 4 || back == 9 || back == 15) {
      continue;
    }
    days[wirdDayKey(today.subtract(Duration(days: back)))] =
        const WirdDayRecord(wirdAyahs: 40, khatmaAyahs: 120);
  }
  days[wirdDayKey(today)] =
      const WirdDayRecord(wirdAyahs: 14, khatmaAyahs: 60, hifzReviews: 1);
  return WirdState(
    daily: const DailyWird(goalAyahs: 40, positionAyahId: 1240),
    days: Map<String, WirdDayRecord>.unmodifiable(days),
    khatma: KhatmaPlan(
      totalDays: 30,
      startDayKey: wirdDayKey(today.subtract(const Duration(days: 10))),
      positionAyahId: 2100,
      completedKhatmas: 1,
    ),
    hifz: <HifzItem>[
      HifzItem(
        id: 'a',
        surahId: 112,
        fromAyah: 1,
        ayahCount: 4,
        mastery: HifzMastery.mastered,
        repetitionsToday: 7,
        repetitionsDayKey: wirdDayKey(today),
        reviewCount: 9,
        lastReviewedDayKey: wirdDayKey(today),
        createdDayKey: wirdDayKey(today.subtract(const Duration(days: 20))),
      ),
      HifzItem(
        id: 'b',
        surahId: 67,
        fromAyah: 1,
        ayahCount: 10,
        mastery: HifzMastery.reviewing,
        repetitionsToday: 3,
        repetitionsDayKey: wirdDayKey(today),
        reviewCount: 4,
        lastReviewedDayKey: wirdDayKey(today.subtract(const Duration(days: 8))),
        createdDayKey: wirdDayKey(today.subtract(const Duration(days: 12))),
      ),
      HifzItem(
        id: 'c',
        surahId: 36,
        fromAyah: 1,
        ayahCount: 5,
        mastery: HifzMastery.learning,
        reviewCount: 1,
        createdDayKey: wirdDayKey(today.subtract(const Duration(days: 2))),
      ),
    ],
  );
}

void main() {
  final DateTime today = DateTime(2026, 12, 31);

  setUpAll(() async {
    final int loaded = await loadRealFontsFromAssets();
    expect(loaded, greaterThan(0), reason: 'الخطوط الحقيقية غير محملة');
    expect(
      _phase == 'before' || _phase == 'after',
      isTrue,
      reason: 'عرّف WIRD_PHASE=before أو after',
    );
  });

  testWidgets('لقطات الورد والختمة والحفظ', (WidgetTester tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: ColoredBox(
          color: AppColors.paperWarm,
          child: WirdScreen(
            repository: InMemoryWirdRepository(_seeded(today)),
            clock: () => today,
            onOpenAyah: (int ayahId) {},
          ),
        ),
      ),
      size: const Size(390, 844),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(tester, boundaryKey, 'wird_redesign_${_phase}_daily.png');
    await tester.drag(find.byType(ListView), const Offset(0, -760));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(
      tester,
      boundaryKey,
      'wird_redesign_${_phase}_daily_cards.png',
    );
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    await tester.tap(find.text('خطة الختمة'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(tester, boundaryKey, 'wird_redesign_${_phase}_khatma.png');
    await tester.drag(find.byType(ListView), const Offset(0, -760));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(
      tester,
      boundaryKey,
      'wird_redesign_${_phase}_khatma_cards.png',
    );
    await tester.drag(find.byType(ListView), const Offset(0, 1400));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    await tester.tap(find.text('الحفظ والمراجعة'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(tester, boundaryKey, 'wird_redesign_${_phase}_hifz.png');
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(
      tester,
      boundaryKey,
      'wird_redesign_${_phase}_hifz_cards.png',
    );
  });

  testWidgets('لقطة ضيقة بخط كبير ولقطة واسعة', (WidgetTester tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: ColoredBox(
          color: AppColors.paperWarm,
          child: WirdScreen(
            repository: InMemoryWirdRepository(_seeded(today)),
            clock: () => today,
            onOpenAyah: (int ayahId) {},
          ),
        ),
      ),
      size: const Size(280, 640),
      textScale: 2,
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(
      tester,
      boundaryKey,
      'wird_redesign_${_phase}_narrow_big.png',
    );
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(
      tester,
      boundaryKey,
      'wird_redesign_${_phase}_narrow_big_cards.png',
    );
  });

  testWidgets('لقطة واسعة', (WidgetTester tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    await pumpScreen(
      tester,
      RepaintBoundary(
        key: boundaryKey,
        child: ColoredBox(
          color: AppColors.paperWarm,
          child: WirdScreen(
            repository: InMemoryWirdRepository(_seeded(today)),
            clock: () => today,
            onOpenAyah: (int ayahId) {},
          ),
        ),
      ),
      size: const Size(1200, 900),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await _capture(tester, boundaryKey, 'wird_redesign_${_phase}_wide.png');
  });

  testWidgets('لقطة ليلية', (WidgetTester tester) async {
    final GlobalKey boundaryKey = GlobalKey();
    AppColors.night = true;
    try {
      await pumpScreen(
        tester,
        RepaintBoundary(
          key: boundaryKey,
          child: ColoredBox(
            color: AppColors.paperWarm,
            child: WirdScreen(
              repository: InMemoryWirdRepository(_seeded(today)),
              clock: () => today,
              onOpenAyah: (int ayahId) {},
            ),
          ),
        ),
        size: const Size(390, 844),
      );
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await _capture(
        tester,
        boundaryKey,
        'wird_redesign_${_phase}_night.png',
      );
    } finally {
      AppColors.night = false;
    }
  });
}
