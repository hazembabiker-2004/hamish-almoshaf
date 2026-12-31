/// اختبارات تحديث «هامش المصحف» عبر Google Play وحده:
/// اختيار التدفق المرن والفوري بحسب تصنيف الإصدار
/// وأولويته، ومهلة الفحص والتأجيل، وعقد منصة Play،
/// ولوح الواجهة من الفحص إلى الإكمال، وصدق ما قبل
/// رفع Play، وغياب أي محدّث ذاتي أو إذن تثبيت أو
/// فحص GitHub للتنزيل من المصدر والمانيفست. بلا شبكة.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/home_widgets/app_section.dart';
import 'package:hamish_almushaf/core/update/app_update.dart';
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

    // لا مكان ولا زر تحديث داخل التطبيق بقرار حازم.
    final String about = File(
      'lib/features/settings/widgets/about_card.dart',
    ).readAsStringSync();
    final String shell = File(
      'lib/features/shell/hamish_shell.dart',
    ).readAsStringSync();
    expect(about, isNot(contains('AppUpdateSection')));
    expect(shell, isNot(contains('maybeShowAppUpdatePrompt')));
    expect(shell, isNot(contains('showAppUpdateSheet')));
    expect(
      File('lib/features/update/update_section.dart').existsSync(),
      isFalse,
    );

    final String gradle =
        File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('com.google.android.play:app-update:2.1.0'));
  });
}
