/// سجل الانهيار المحلي والإقلاع المتدرج — 0.1.4.
///
/// يثبت أن خروجاً قبل الاستقرار يظهر سببه ومرحلته في الفتح
/// التالي، وأن استقراراً كاملاً لا يظهر شيئاً، وأن «اليوم»
/// موجودة من أول إطار في الهيكل قبل انتهاء الإنترو.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/diagnostics/crash_log.dart';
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
  group('سجل الانهيار المحلي', () {
    late Directory dir;
    late CrashLog log;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('hamish_crash_test');
      log = CrashLog(directory: dir);
    });

    tearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    test('لا سجل سابق يعني لا رسالة', () {
      expect(log.readPreviousCrash(), isNull);
    });

    test('خروج عند الإنترو بلا رسالة خطأ يظهر مرحلته', () {
      log.markStage(StartupStage.mainStarted);
      log.markStage(StartupStage.introShown);
      final PreviousCrash? crash = CrashLog(directory: dir).readPreviousCrash();
      expect(crash, isNotNull);
      expect(crash!.stageLabel, StartupStage.introShown.labelAr);
      expect(crash.errorText, isNull);
      expect(crash.messageAr, contains('خرج التطبيق فجأة'));
    });

    test('خطأ Dart محفوظ يظهر سببه مع مرحلته', () {
      log.markStage(StartupStage.backgroundRefresh);
      log.recordError('إقلاع', StateError('سبب تجريبي'));
      final PreviousCrash? crash = CrashLog(directory: dir).readPreviousCrash();
      expect(crash, isNotNull);
      expect(crash!.stageLabel, StartupStage.backgroundRefresh.labelAr);
      expect(crash.messageAr, contains('سبب تجريبي'));
    });

    test('استقرار كامل لا يظهر رسالة في الفتح التالي', () {
      log.markStage(StartupStage.todayShown);
      log.markStage(StartupStage.stable);
      expect(CrashLog(directory: dir).readPreviousCrash(), isNull);
    });

    test('المسح بعد الإغلاق يزيل الرسالة', () {
      log.markStage(StartupStage.firstFrame);
      log.clear();
      expect(log.readPreviousCrash(), isNull);
    });
  });

  testWidgets('اليوم موجودة من أول إطار قبل انتهاء الإنترو', (
    WidgetTester tester,
  ) async {
    await pumpScreen(tester, const HamishShell());
    // الإنترو فوقها، و«اليوم» مبنية تحتها من أول إطار فلا
    // شاشة فارغة ولا انتظار تهيئة خلفية.
    expect(find.text('آية اليوم'), findsWidgets);
    expectNoLayoutException(tester, 'اليوم أول إطار');
  });
}
