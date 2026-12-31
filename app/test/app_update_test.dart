/// اختبارات تحديث «هامش المصحف» عبر Google Play وحده:
/// اختيار التدفق المرن والفوري بحسب تصنيف الإصدار
/// وأولويته، ومهلة الفحص والتأجيل، وعقد منصة Play،
/// ولوح الواجهة من الفحص إلى الإكمال، وصدق ما قبل
/// رفع Play، وغياب أي محدّث ذاتي أو إذن تثبيت أو
/// فحص GitHub للتنزيل من المصدر والمانيفست. بلا شبكة.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/app_section.dart';
import 'package:hamish_almushaf/core/update/app_update.dart';
import 'package:hamish_almushaf/features/update/update_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlayUpdateState _available({
  int priority = 0,
  int? stalenessDays,
  bool flexible = true,
  bool immediate = true,
}) {
  return PlayUpdateState(
    availability: PlayUpdateAvailability.available,
    availableVersionCode: 25,
    updatePriority: priority,
    stalenessDays: stalenessDays,
    flexibleAllowed: flexible,
    immediateAllowed: immediate,
  );
}

FeatureAnnouncement _announcement(UpdateKind kind) {
  return FeatureAnnouncement(
    version: const AppVersionNumber(0, 3, 5),
    kind: kind,
    featureAr: 'ميزة معلنة',
    playUploaded: true,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('رقم الإصدار', () {
    test('يحلل الوسم ورقم البناء ويقارن بصرامة', () {
      expect(
          AppVersionNumber.tryParse('v0.3.5'), const AppVersionNumber(0, 3, 5));
      expect(AppVersionNumber.tryParse('0.3.4+24'),
          const AppVersionNumber(0, 3, 4));
      expect(
        const AppVersionNumber(0, 3, 5) > const AppVersionNumber(0, 3, 4),
        isTrue,
      );
      expect(AppVersionNumber.tryParse('0.3'), isNull);
      expect(AppVersionNumber.tryParse('جديد'), isNull);
      expect(AppVersionNumber.tryParse(null), isNull);
    });
  });

  group('اختيار تدفق Google Play بحسب حجم الإصدار', () {
    final AppUpdateService service = AppUpdateService();

    test('البسيط مرن ينزّل في الخلفية بلا إغلاق', () {
      expect(service.chooseFlow(_available()), PlayUpdateFlow.flexible);
      expect(
        service.chooseFlow(
          _available(),
          announcement: _announcement(UpdateKind.minor),
        ),
        PlayUpdateFlow.flexible,
      );
    });

    test('الكبير المعلن فوري، وعالي الأولوية فوري', () {
      expect(
        service.chooseFlow(
          _available(),
          announcement: _announcement(UpdateKind.major),
        ),
        PlayUpdateFlow.immediate,
      );
      expect(
        service.chooseFlow(_available(priority: 4)),
        PlayUpdateFlow.immediate,
      );
      expect(
        service.chooseFlow(_available(priority: 5)),
        PlayUpdateFlow.immediate,
      );
    });

    test('بسيط طال بقاؤه متاحاً يصعّد فورياً', () {
      expect(
        service.chooseFlow(_available(stalenessDays: 6)),
        PlayUpdateFlow.flexible,
      );
      expect(
        service.chooseFlow(_available(stalenessDays: 7)),
        PlayUpdateFlow.immediate,
      );
    });

    test('لا تدفق يرفضه Play، والآخر المسموح وحده بديل', () {
      expect(
        service.chooseFlow(_available(flexible: false)),
        PlayUpdateFlow.immediate,
      );
      expect(
        service.chooseFlow(
          _available(immediate: false),
          announcement: _announcement(UpdateKind.major),
        ),
        PlayUpdateFlow.flexible,
      );
      expect(
        service.chooseFlow(_available(flexible: false, immediate: false)),
        isNull,
      );
      expect(service.chooseFlow(PlayUpdateState.unknown), isNull);
      expect(
        service.chooseFlow(
          const PlayUpdateState(
            availability: PlayUpdateAvailability.notAvailable,
            flexibleAllowed: true,
            immediateAllowed: true,
          ),
        ),
        isNull,
      );
    });
  });

  group('مهلة الفحص التلقائي وتأجيل إصدار بعينه', () {
    test('مهلة اثنتي عشرة ساعة وتأجيل برقم بناء Play', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppUpdateService service = AppUpdateService();
      final DateTime now = DateTime(2027, 1, 1, 12);
      expect(await service.shouldAutoCheck(now: now), isTrue);
      await service.markChecked(now: now);
      expect(await service.shouldAutoCheck(now: now), isFalse);
      expect(
        await service.shouldAutoCheck(
          now: now.add(const Duration(hours: 13)),
        ),
        isTrue,
      );
      await service.dismissVersionCode(25);
      expect(await service.isDismissed(25), isTrue);
      expect(await service.isDismissed(26), isFalse);
      expect(await service.isDismissed(0), isFalse);
    });
  });

  group('منصة Google Play الأصلية', () {
    const MethodChannel channel = MethodChannel(AppUpdatePlatform.channelName);
    final List<MethodCall> calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return switch (call.method) {
          'installedInfo' => <String, Object?>{
              'versionName': '0.3.4',
              'versionCode': 24,
              'packageName': 'app.hamishalmushaf.quran',
              'installerPackage': 'com.android.vending',
            },
          'checkPlayUpdate' => <String, Object?>{
              'availability': 'available',
              'availableVersionCode': 25,
              'updatePriority': 2,
              'stalenessDays': 1,
              'flexibleAllowed': true,
              'immediateAllowed': true,
              'installStatus': 'unknown',
              'bytesDownloaded': 0,
              'totalBytesToDownload': 0,
            },
          'startPlayUpdate' => <String, Object?>{
              'outcome': 'started',
              'flow': (call.arguments as Map<Object?, Object?>)['flow'],
              'message': '',
            },
          'completePlayUpdate' => true,
          'cancelLegacySelfUpdate' => true,
          'featureAnnouncement' => <String, Object?>{
              'version': '0.3.5',
              'kind': 'major',
              'featureAr': 'مصحف صوتي كامل',
              'playUploaded': false,
            },
          _ => null,
        };
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('المثبت ومصدره وفحص Play وبدؤه وإكماله وإعلان الميزة', () async {
      final AppUpdatePlatform platform = AppUpdatePlatform();
      final InstalledAppInfo? info = await platform.installedInfo();
      expect(info?.versionName, '0.3.4');
      expect(info?.installedFromPlay, isTrue);

      final PlayUpdateState state = await platform.checkPlayUpdate();
      expect(state.updateAvailable, isTrue);
      expect(state.availableVersionCode, 25);
      expect(state.flexibleAllowed, isTrue);

      final PlayUpdateStartResult started =
          await platform.startPlayUpdate(PlayUpdateFlow.immediate);
      expect(started.outcome, PlayUpdateOutcome.started);
      expect(started.flow, PlayUpdateFlow.immediate);
      expect(await platform.completePlayUpdate(), isTrue);
      expect(await platform.cancelLegacySelfUpdate(), isTrue);

      final FeatureAnnouncement? announcement =
          await platform.featureAnnouncement();
      expect(announcement?.kind, UpdateKind.major);
      expect(announcement?.featureAr, 'مصحف صوتي كامل');
      expect(announcement?.playUploaded, isFalse);
      expect(
        announcement?.isNewerThan(const AppVersionNumber(0, 3, 4)),
        isTrue,
      );
      expect(
        calls.map((MethodCall c) => c.method),
        containsAll(<String>[
          'checkPlayUpdate',
          'startPlayUpdate',
          'completePlayUpdate',
          'cancelLegacySelfUpdate',
          'featureAnnouncement',
        ]),
      );
    });
  });

  /// لوح تحديث بمحاكاة قناة Play بحالة معطاة.
  Future<List<MethodCall>> pumpPanel(
    WidgetTester tester, {
    required Map<String, Object?> playState,
    String installer = 'com.android.vending',
    Map<String, Object?>? announcement,
    Map<String, Object?>? stateAfterStart,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const MethodChannel channel = MethodChannel(AppUpdatePlatform.channelName);
    final List<MethodCall> calls = <MethodCall>[];
    bool started = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      calls.add(call);
      return switch (call.method) {
        'installedInfo' => <String, Object?>{
            'versionName': '0.3.4',
            'versionCode': 24,
            'packageName': 'app.hamishalmushaf.quran',
            'installerPackage': installer,
          },
        'featureAnnouncement' => announcement,
        'checkPlayUpdate' =>
          started && stateAfterStart != null ? stateAfterStart : playState,
        'startPlayUpdate' => () {
            started = true;
            return <String, Object?>{
              'outcome': 'started',
              'flow': (call.arguments as Map<Object?, Object?>)['flow'],
              'message': '',
            };
          }(),
        'completePlayUpdate' => true,
        'cancelLegacySelfUpdate' => true,
        _ => null,
      };
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(child: AppUpdatePanel()),
          ),
        ),
      ),
    );
    await tester.pump();
    return calls;
  }

  Map<String, Object?> playMap({
    String availability = 'available',
    String installStatus = 'unknown',
    int bytesDownloaded = 0,
    int totalBytes = 0,
  }) {
    return <String, Object?>{
      'availability': availability,
      'availableVersionCode': 25,
      'updatePriority': 0,
      'stalenessDays': 0,
      'flexibleAllowed': true,
      'immediateAllowed': true,
      'installStatus': installStatus,
      'bytesDownloaded': bytesDownloaded,
      'totalBytesToDownload': totalBytes,
    };
  }

  testWidgets('لوح التحديث: بسيط مرن ينزّل في الخلفية بتقدم Play', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = await pumpPanel(
      tester,
      playState: playMap(),
      announcement: <String, Object?>{
        'version': '0.3.5',
        'kind': 'minor',
        'featureAr': 'بحث أسرع في المصحف',
        'playUploaded': true,
      },
      stateAfterStart: playMap(
        availability: 'inProgress',
        installStatus: 'downloading',
        bytesDownloaded: 50,
        totalBytes: 100,
      ),
    );
    expect(find.text('افحص التحديث الآن'), findsOneWidget);

    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الميزة الجديدة: بحث أسرع'), findsOneWidget);
    expect(find.text('نزّل التحديث في الخلفية'), findsOneWidget);

    await tester.tap(find.text('نزّل التحديث في الخلفية'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('50٪'), findsOneWidget);
    expect(find.textContaining('واصل استعمالك'), findsWidgets);
    final MethodCall start =
        calls.firstWhere((MethodCall c) => c.method == 'startPlayUpdate');
    expect(
      (start.arguments as Map<Object?, Object?>)['flow'],
      'flexible',
    );
    // إزالة اللوح توقف متابعة التقدم الدورية.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('كبير معلن: تحديث فوري عبر Google Play وحده', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = await pumpPanel(
      tester,
      playState: playMap(),
      announcement: <String, Object?>{
        'version': '0.3.5',
        'kind': 'major',
        'featureAr': 'ميزة كبيرة جداً',
        'playUploaded': true,
      },
      stateAfterStart: playMap(
        availability: 'inProgress',
        installStatus: 'installing',
      ),
    );
    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(find.text('حدّث الآن عبر Google Play'), findsOneWidget);
    expect(find.text('نزّل التحديث في الخلفية'), findsNothing);

    await tester.tap(find.text('حدّث الآن عبر Google Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final MethodCall start =
        calls.firstWhere((MethodCall c) => c.method == 'startPlayUpdate');
    expect(
      (start.arguments as Map<Object?, Object?>)['flow'],
      'immediate',
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('منزّل جاهز عند Play: إكمال وإعادة تشغيل بضغط المستخدم', (
    WidgetTester tester,
  ) async {
    final List<MethodCall> calls = await pumpPanel(
      tester,
      playState: playMap(
        availability: 'inProgress',
        installStatus: 'downloaded',
      ),
    );
    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(find.text('أكمل التحديث وأعد التشغيل'), findsOneWidget);

    await tester.tap(find.text('أكمل التحديث وأعد التشغيل'));
    await tester.pumpAndSettle();
    expect(
      calls.map((MethodCall c) => c.method),
      contains('completePlayUpdate'),
    );
    expect(find.textContaining('يعيد تشغيل التطبيق'), findsWidgets);
  });

  testWidgets('قبل رفع Play: صدق بلا تحديث ذاتي ولا ادعاء أحدث', (
    WidgetTester tester,
  ) async {
    await pumpPanel(
      tester,
      playState: playMap(availability: 'unknown'),
      announcement: <String, Object?>{
        'version': '0.3.5',
        'kind': 'minor',
        'featureAr': 'بحث أسرع في المصحف',
        'playUploaded': false,
      },
    );
    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الميزة الجديدة: بحث أسرع'), findsOneWidget);
    expect(
      find.textContaining('لم ترفع إلى Google Play بعد'),
      findsOneWidget,
    );
    expect(find.textContaining('فلا تحديث ذاتي حالياً'), findsOneWidget);
    expect(find.textContaining('هي الأحدث'), findsNothing);
    expect(find.text('نزّل التحديث في الخلفية'), findsNothing);
  });

  testWidgets('نسخة ليست من Play: صدق ولا وعد بتحديث تلقائي', (
    WidgetTester tester,
  ) async {
    await pumpPanel(
      tester,
      playState: playMap(availability: 'notAvailable'),
      installer: 'com.android.packageinstaller',
    );
    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('لم تثبّت من Google Play'),
      findsOneWidget,
    );
    expect(
      find.textContaining('ولا تحديث ذاتي خارج Play حالياً'),
      findsOneWidget,
    );
    expect(find.textContaining('هي الأحدث'), findsNothing);
  });

  test('قسم إشعار التحديث يوجه داخل التطبيق لا خارجه', () {
    expect(AppSection.fromId('update'), AppSection.update);
    expect(AppSection.update.doorIndex, 0);
  });

  test('عقد المصدر: Play رسمياً ولا محدّث ذاتي ولا إذن تثبيت', () {
    const String base = 'android/app/src/main/kotlin/app/'
        'hamishalmushaf/quran/';
    final String handler =
        File('${base}update/AppUpdateChannelHandler.kt').readAsStringSync();
    final String sync =
        File('${base}update/AppUpdateSync.kt').readAsStringSync();
    final String dart = <String>[
      File('lib/core/update/update_models.dart').readAsStringSync(),
      File('lib/core/update/update_platform.dart').readAsStringSync(),
      File('lib/core/update/update_service.dart').readAsStringSync(),
      File('lib/features/update/update_section.dart').readAsStringSync(),
    ].join('\n');
    final String all = '$handler\n$sync\n$dart';

    // Google Play In-App Updates الرسمي بتدفقيه وإكماله.
    expect(handler, contains('AppUpdateManagerFactory.create'));
    expect(handler, contains('startUpdateFlow'));
    expect(handler, contains('AppUpdateType.FLEXIBLE'));
    expect(handler, contains('AppUpdateType.IMMEDIATE'));
    expect(handler, contains('completeUpdate()'));
    expect(handler, contains('InstallStateUpdatedListener'));
    expect(dart, contains('com.android.vending'));

    // إشعار Firebase بالميزة يبقى إعلاناً، وإلغاء الذاتي.
    expect(sync, contains('onPushAnnouncement'));
    expect(sync, contains('NotificationChannels.APP_UPDATE'));
    expect(sync, contains('section = "update"'));
    expect(sync, contains('ميزة قادمة لهامش المصحف'));
    expect(sync, contains('cancelLegacySelfUpdate'));
    final String push = File(
      'android/app/src/firebase/kotlin/app/hamishalmushaf/'
      'quran/push/HamishPushService.kt',
    ).readAsStringSync();
    expect(push, contains('"app_update"'));
    expect(push, contains('AppUpdateSync.onPushAnnouncement'));

    // لا تنزيل ذاتي ولا مثبت نظام ولا فحص GitHub للتنزيل.
    for (final String banned in <String>[
      'api.github.com',
      'browser_download_url',
      'installApk',
      'openGooglePlay',
      'canRequestInstalls',
      'ACTION_MANAGE_UNKNOWN_APP_SOURCES',
      'HttpURLConnection',
      'market://details',
      'play.google.com/store/apps/details',
    ]) {
      expect(all, isNot(contains(banned)), reason: banned);
    }

    final String manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
      manifest,
      isNot(contains('android.permission.REQUEST_INSTALL_PACKAGES')),
    );
    expect(manifest, contains('.update.AppUpdateSyncJobService'));

    final String gradle =
        File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('com.google.android.play:app-update:2.1.0'));
  });
}
