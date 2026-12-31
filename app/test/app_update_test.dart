/// اختبارات تحديث التطبيق داخل التطبيق: تحليل الإصدار
/// الرسمي واختيار ملفه، والفحص، والتنزيل بتقدم وتحقق
/// بصمة وحجم وإلغاء، وعقد منصة التثبيت، ولوح الواجهة
/// من الفحص إلى زر التثبيت. بلا شبكة وبلا فتح خارجي.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/update/app_update.dart';
import 'package:hamish_almushaf/features/update/update_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _releaseJson({
  String tag = 'v0.3.3',
  bool prerelease = false,
  List<Map<String, Object?>>? assets,
}) {
  return <String, Object?>{
    'tag_name': tag,
    'draft': false,
    'prerelease': prerelease,
    'body': 'جديد هذا الإصدار',
    'published_at': '2027-01-01T00:00:00Z',
    'assets': assets ??
        <Map<String, Object?>>[
          <String, Object?>{
            'name': 'app-arm64-v8a-release.apk',
            'browser_download_url':
                'https://github.com/hazembabiker-2004/hamish-almoshaf/'
                    'releases/download/v0.3.3/app-arm64-v8a-release.apk',
            'size': 13557192,
            'digest': 'sha256:${'a' * 64}',
          },
          <String, Object?>{
            'name': 'app-release.aab',
            'browser_download_url':
                'https://github.com/hazembabiker-2004/hamish-almoshaf/'
                    'releases/download/v0.3.3/app-release.aab',
            'size': 64000000,
          },
        ],
  };
}

AppUpdateRelease _releaseFor(List<int> bytes, {String? sha}) {
  return AppUpdateRelease(
    version: const AppVersionNumber(0, 3, 3),
    tagName: 'v0.3.3',
    asset: UpdateAsset(
      name: 'app-arm64-v8a-release.apk',
      downloadUri: Uri.parse(
        'https://github.com/hazembabiker-2004/hamish-almoshaf/'
        'releases/download/v0.3.3/app-arm64-v8a-release.apk',
      ),
      sizeBytes: bytes.length,
      sha256: sha ?? sha256.convert(bytes).toString(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('رقم الإصدار', () {
    test('يحلل الوسم ورقم البناء ويقارن بصرامة', () {
      expect(
          AppVersionNumber.tryParse('v0.3.3'), const AppVersionNumber(0, 3, 3));
      expect(AppVersionNumber.tryParse('0.3.2+22'),
          const AppVersionNumber(0, 3, 2));
      expect(
        const AppVersionNumber(0, 3, 3) > const AppVersionNumber(0, 3, 2),
        isTrue,
      );
      expect(
        const AppVersionNumber(1, 0, 0) > const AppVersionNumber(0, 9, 9),
        isTrue,
      );
      expect(AppVersionNumber.tryParse('0.3'), isNull);
      expect(AppVersionNumber.tryParse('جديد'), isNull);
      expect(AppVersionNumber.tryParse(null), isNull);
    });
  });

  group('تحليل أحدث إصدار رسمي', () {
    test('يختار APK arm64 وبصمته ويتجاهل AAB', () {
      final AppUpdateRelease? release = parseLatestReleaseJson(_releaseJson());
      expect(release, isNotNull);
      expect(release!.version, const AppVersionNumber(0, 3, 3));
      expect(release.asset.name, 'app-arm64-v8a-release.apk');
      expect(release.asset.sha256, 'a' * 64);
      expect(release.notes, 'جديد هذا الإصدار');
      expect(release.isNewerThan(const AppVersionNumber(0, 3, 2)), isTrue);
      expect(release.isNewerThan(const AppVersionNumber(0, 3, 3)), isFalse);
    });

    test('يرفض التجريبي والمسودة وروابط غير رسمية', () {
      expect(parseLatestReleaseJson(_releaseJson(prerelease: true)), isNull);
      expect(
        parseLatestReleaseJson(
          _releaseJson(
            assets: <Map<String, Object?>>[
              <String, Object?>{
                'name': 'app-arm64-v8a-release.apk',
                'browser_download_url': 'https://example.com/app.apk',
                'size': 100,
              },
            ],
          ),
        ),
        isNull,
      );
      expect(
        parseLatestReleaseJson(
          _releaseJson(
            assets: <Map<String, Object?>>[
              <String, Object?>{
                'name': 'app-x86_64-release.apk',
                'browser_download_url': 'https://github.com/x/y/app.apk',
                'size': 100,
              },
              <String, Object?>{
                'name': 'app-armeabi-release.apk',
                'browser_download_url': 'https://github.com/x/y/app2.apk',
                'size': 100,
              },
            ],
          ),
        ),
        isNull,
        reason: 'تعدد APK بلا arm64 لا يخمّن ملفاً',
      );
    });
  });

  group('فحص التحديث', () {
    test('أحدث متاح، والمثبت الأحدث، والفشل صادق', () async {
      final AppUpdateService newer = AppUpdateService(
        jsonFetcher: (Uri uri) async => _releaseJson(),
      );
      final UpdateCheckResult available =
          await newer.check(const AppVersionNumber(0, 3, 2));
      expect(available, isA<UpdateAvailable>());

      final UpdateCheckResult current =
          await newer.check(const AppVersionNumber(0, 3, 3));
      expect(current, isA<UpdateUpToDate>());

      final AppUpdateService failing = AppUpdateService(
        jsonFetcher: (Uri uri) async => throw const SocketException('x'),
      );
      final UpdateCheckResult failed =
          await failing.check(const AppVersionNumber(0, 3, 2));
      expect(failed, isA<UpdateCheckFailed>());
    });

    test('مهلة الفحص التلقائي وتأجيل إصدار بعينه', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final AppUpdateService service = AppUpdateService(
        jsonFetcher: (Uri uri) async => _releaseJson(),
      );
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
      await service.dismissVersion(const AppVersionNumber(0, 3, 3));
      expect(
        await service.isDismissed(const AppVersionNumber(0, 3, 3)),
        isTrue,
      );
      expect(
        await service.isDismissed(const AppVersionNumber(0, 3, 4)),
        isFalse,
      );
    });
  });

  group('تنزيل التحديث داخل التطبيق', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('hamish_update_test');
    });

    tearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });

    AppUpdateService serviceFor(Stream<List<int>> stream) {
      return AppUpdateService(
        downloadOpener: (Uri uri) async => UpdateDownloadStream(bytes: stream),
        updatesDirectory: () async => dir,
      );
    }

    test('ينزّل بتقدم ويتحقق من البصمة والحجم', () async {
      final List<int> bytes = utf8.encode('apk-bytes-for-test' * 40);
      final AppUpdateService service = serviceFor(
        Stream<List<int>>.fromIterable(<List<int>>[
          bytes.sublist(0, 100),
          bytes.sublist(100),
        ]),
      );
      final List<UpdateDownloadProgress> seen = <UpdateDownloadProgress>[];
      final File file = await service.download(
        _releaseFor(bytes),
        onProgress: seen.add,
      );
      expect(file.readAsBytesSync(), bytes);
      expect(seen.last.receivedBytes, bytes.length);
      expect(seen.last.fraction, 1);
    });

    test('بصمة مخالفة تحذف الملف وترفض', () async {
      final List<int> bytes = utf8.encode('tampered');
      final AppUpdateService service = serviceFor(
        Stream<List<int>>.value(bytes),
      );
      await expectLater(
        service.download(_releaseFor(bytes, sha: 'b' * 64)),
        throwsA(isA<UpdateDownloadException>()),
      );
      expect(dir.listSync(), isEmpty);
    });

    test('إلغاء المستخدم يحذف الجزئي', () async {
      final List<int> bytes = List<int>.filled(1000, 7);
      final UpdateCancelToken token = UpdateCancelToken()..cancel();
      final AppUpdateService service = serviceFor(
        Stream<List<int>>.value(bytes),
      );
      await expectLater(
        service.download(_releaseFor(bytes), cancelToken: token),
        throwsA(isA<UpdateDownloadException>()),
      );
      expect(dir.listSync(), isEmpty);
    });

    test('حجم أكبر من المعلن يرفض فوراً', () async {
      final List<int> bytes = List<int>.filled(100, 1);
      final AppUpdateRelease release = AppUpdateRelease(
        version: const AppVersionNumber(0, 3, 3),
        tagName: 'v0.3.3',
        asset: UpdateAsset(
          name: 'app-arm64-v8a-release.apk',
          downloadUri: Uri.parse('https://github.com/x/y/app.apk'),
          sizeBytes: 10,
        ),
      );
      final AppUpdateService service = serviceFor(
        Stream<List<int>>.value(bytes),
      );
      await expectLater(
        service.download(release),
        throwsA(isA<UpdateDownloadException>()),
      );
    });
  });

  group('منصة التثبيت الأصلية', () {
    const MethodChannel channel = MethodChannel(AppUpdatePlatform.channelName);
    final List<MethodCall> calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return switch (call.method) {
          'installedInfo' => <String, Object?>{
              'versionName': '0.3.2',
              'versionCode': 2022,
              'packageName': 'app.hamishalmushaf.quran',
              'signingSha256': 'c' * 64,
            },
          'canRequestInstalls' => true,
          'updatesDirectory' => '/data/files/updates',
          'installApk' => <String, Object?>{
              'outcome': 'installerOpened',
              'message': '',
            },
          _ => null,
        };
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('معلومات المثبت وفتح المثبت عبر القناة', () async {
      final AppUpdatePlatform platform = AppUpdatePlatform();
      final InstalledAppInfo? info = await platform.installedInfo();
      expect(info?.versionName, '0.3.2');
      expect(info?.versionCode, 2022);
      expect(await platform.canRequestInstalls(), isTrue);
      final UpdateInstallResult result =
          await platform.installApk('/data/files/updates/app.apk');
      expect(result.outcome, UpdateInstallOutcome.installerOpened);
      expect(calls.map((MethodCall c) => c.method), contains('installApk'));
    });
  });

  testWidgets('لوح التحديث: فحص ثم تنزيل ثم زر تثبيت', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Directory dir =
        Directory.systemTemp.createTempSync('hamish_update_widget');
    addTearDown(() {
      if (dir.existsSync()) {
        dir.deleteSync(recursive: true);
      }
    });
    final List<int> bytes = utf8.encode('widget-apk' * 20);
    final Map<String, Object?> json = _releaseJson(
      assets: <Map<String, Object?>>[
        <String, Object?>{
          'name': 'app-arm64-v8a-release.apk',
          'browser_download_url':
              'https://github.com/hazembabiker-2004/hamish-almoshaf/'
                  'releases/download/v0.3.3/app-arm64-v8a-release.apk',
          'size': bytes.length,
          'digest': 'sha256:${sha256.convert(bytes)}',
        },
      ],
    );
    final AppUpdateService service = AppUpdateService(
      jsonFetcher: (Uri uri) async => json,
      downloadOpener: (Uri uri) async => UpdateDownloadStream(
        bytes: Stream<List<int>>.value(bytes),
      ),
      updatesDirectory: () async => dir,
    );
    const MethodChannel channel = MethodChannel(AppUpdatePlatform.channelName);
    bool installCalled = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      if (call.method == 'installApk') {
        installCalled = true;
        return <String, Object?>{
          'outcome': 'installerOpened',
          'message': '',
        };
      }
      return <String, Object?>{
        'versionName': '0.3.2',
        'versionCode': 2022,
        'packageName': 'app.hamishalmushaf.quran',
      };
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(
              child: AppUpdatePanel(service: service),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('افحص التحديث الآن'), findsOneWidget);

    await tester.tap(find.text('افحص التحديث الآن'));
    await tester.pumpAndSettle();
    expect(find.text('نزّل التحديث الآن'), findsOneWidget);
    expect(find.textContaining('الإصدار الجديد 0.3.3'), findsOneWidget);

    // التنزيل يكتب ملفاً حقيقياً؛ زمن حقيقي قصير حتى
    // يكتمل ويتحقق، ثم تعود الواجهة لزمن الاختبار.
    await tester.runAsync(() async {
      await tester.tap(find.text('نزّل التحديث الآن'));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(find.text('ثبّت التحديث الآن'), findsOneWidget);

    await tester.tap(find.text('ثبّت التحديث الآن'));
    await tester.pumpAndSettle();
    expect(installCalled, isTrue);
    expect(find.textContaining('مثبت النظام'), findsWidgets);
  });
}
