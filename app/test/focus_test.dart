import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/focus/focus.dart';

/// اختبارات وضع التركيز الصارم: مسار الأذونات واحداً واحداً،
/// تصفية ما لا يحظر أبداً، التحقق قبل البدء، وعقد القناة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  FocusPermissionStatus statusOf(Set<FocusPermission> granted) {
    return FocusPermissionStatus(<FocusPermission, bool>{
      for (final permission in FocusPermission.values)
        permission: granted.contains(permission),
    });
  }

  group('مسار الأذونات عند أول ضغط واحداً واحداً', () {
    test('أول خطوة هي الوصول إلى الاستعمال وهي إلزامية لا تتخطى', () {
      final step = FocusFlow.nextStep(statusOf(<FocusPermission>{}));
      expect(step?.permission, FocusPermission.usageAccess);
      expect(step?.canSkip, isFalse);
      expect(step?.totalMissing, FocusPermission.values.length);
    });

    test('الترتيب ثابت: استعمال، ظهور، عدم إزعاج، إشعارات، منبهات، إقلاع', () {
      final granted = <FocusPermission>{};
      final order = <FocusPermission>[];
      while (true) {
        final step = FocusFlow.nextStep(statusOf(granted));
        if (step == null) {
          break;
        }
        order.add(step.permission);
        granted.add(step.permission);
      }
      expect(order, FocusPermission.values);
    });

    test('تخطي الاختياري يقدم الخطوة، والإلزامي الناقص يمنع البدء', () {
      final status = statusOf(<FocusPermission>{
        FocusPermission.usageAccess,
        FocusPermission.windowGuard,
        FocusPermission.doNotDisturb,
        FocusPermission.notifications,
        FocusPermission.exactAlarms,
        FocusPermission.boot,
      });
      final step = FocusFlow.nextStep(status);
      expect(step?.permission, FocusPermission.overlay);
      expect(step?.canSkip, isFalse);
      expect(FocusFlow.canStart(status), isFalse);
    });

    test('منح الإلزامي وتخطي كل الاختياري يجيز البدء', () {
      final status = statusOf(<FocusPermission>{
        FocusPermission.usageAccess,
        FocusPermission.overlay,
      });
      const skipped = <FocusPermission>{
        FocusPermission.windowGuard,
        FocusPermission.doNotDisturb,
        FocusPermission.notifications,
        FocusPermission.exactAlarms,
        FocusPermission.boot,
      };
      expect(FocusFlow.nextStep(status, skipped: skipped), isNull);
      expect(FocusFlow.canStart(status, skipped: skipped), isTrue);
      expect(FocusFlow.canStart(status), isFalse);
    });

    test('لكل إذن شرح عربي وزر إعدادات ومعرّف عقد ثابت', () {
      for (final permission in FocusPermission.values) {
        expect(permission.explanationAr, isNotEmpty);
        expect(permission.titleAr, isNotEmpty);
        expect(permission.settingsButtonAr, isNotEmpty);
        expect(FocusPermissionInfo.fromId(permission.id), permission);
      }
      expect(FocusPermission.usageAccess.id, 'usageAccess');
      expect(FocusPermission.overlay.id, 'overlay');
      expect(FocusPermission.doNotDisturb.id, 'doNotDisturb');
      expect(FocusPermission.notifications.id, 'notifications');
      expect(FocusPermission.exactAlarms.id, 'exactAlarms');
      expect(FocusPermission.boot.id, 'boot');
    });

    test('لا نص يعد بقفل مطلق', () {
      for (final permission in FocusPermission.values) {
        expect(permission.explanationAr, isNot(contains('مطلق')));
        expect(permission.explanationAr, isNot(contains('مستحيل')));
      }
    });
  });

  group('ما لا يحظر أبداً', () {
    test('تصفية المعروف: تطبيقنا والطوارئ والنظام والمنبه والهاتف', () {
      final filtered = FocusNeverBlock.filterBlockable(<String>[
        'app.hamishalmushaf.quran',
        'com.android.emergency',
        'com.android.settings',
        'com.android.deskclock',
        'com.android.phone',
        'com.example.social',
        'com.example.social',
        '  ',
        ' com.example.game ',
      ]);
      expect(filtered, <String>['com.example.social', 'com.example.game']);
    });

    test('طلب بلا تطبيق يجوز حظره يرفض محلياً', () {
      const request = FocusStartRequest(
        minutes: 30,
        blockedPackages: <String>['com.android.deskclock'],
      );
      expect(FocusFlow.validateRequest(request), isNotNull);
    });

    test('أسباب عدم الحظر تترجم لعربي يشرح للمستخدم', () {
      FocusAppInfo app(String? reason) => FocusAppInfo(
            packageName: 'com.example.app',
            label: 'مثال',
            category: 'social',
            isSystem: false,
            neverBlocked: reason != null,
            neverBlockReason: reason,
          );
      expect(app('calls').neverBlockReasonAr, contains('المكالمات'));
      expect(app('emergency').neverBlockReasonAr, contains('الطوارئ'));
      expect(app('alarm').neverBlockReasonAr, contains('المنبهات'));
      expect(app('prayerTimes').neverBlockReasonAr, contains('مواقيت'));
      expect(app(null).neverBlockReasonAr, isNull);
    });
  });

  group('التحقق والعدّاد', () {
    test('المدة خارج 5–480 ترفض', () {
      for (final minutes in <int>[0, 4, 481, 10000]) {
        final request = FocusStartRequest(
          minutes: minutes,
          blockedPackages: const <String>['com.example.social'],
        );
        expect(FocusFlow.validateRequest(request), isNotNull);
      }
      for (final minutes in <int>[5, 30, 480]) {
        final request = FocusStartRequest(
          minutes: minutes,
          blockedPackages: const <String>['com.example.social'],
        );
        expect(FocusFlow.validateRequest(request), isNull);
      }
    });

    test('عدّاد المتبقي بصيغة ثابتة', () {
      expect(FocusFlow.remainingLabel(Duration.zero), '00:00');
      expect(
        FocusFlow.remainingLabel(const Duration(minutes: 29, seconds: 5)),
        '29:05',
      );
      expect(
        FocusFlow.remainingLabel(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '01:02:03',
      );
      expect(
        FocusFlow.remainingLabel(const Duration(seconds: -9)),
        '00:00',
      );
    });
  });

  group('عقد MethodChannel', () {
    const channel = MethodChannel(MethodChannelFocusPlatform.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'getPermissionStatus' => <String, bool>{
              'usageAccess': true,
              'overlay': true,
              'windowGuard': true,
              'doNotDisturb': false,
              'notifications': true,
              'exactAlarms': false,
              'boot': true,
            },
          'openPermissionSettings' => true,
          'listLaunchableApps' => <Map<String, Object?>>[
              <String, Object?>{
                'packageName': 'com.example.social',
                'label': 'تواصل',
                'category': 'social',
                'isSystem': false,
                'neverBlocked': false,
                'neverBlockReason': null,
              },
              <String, Object?>{
                'packageName': 'com.example.dialer',
                'label': 'الهاتف',
                'category': 'undefined',
                'isSystem': true,
                'neverBlocked': true,
                'neverBlockReason': 'calls',
              },
            ],
          'startSession' ||
          'stopSession' ||
          'getSessionStatus' =>
            <String, Object?>{
              'active': call.method != 'stopSession',
              'startedAtMillis': 1000,
              'endsAtMillis': 1801000,
              'remainingMillis': 1800000,
              'blockedPackages': <String>['com.example.social'],
              'doNotDisturbApplied': true,
              'sdkInt': 36,
            },
          _ => null,
        };
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
    });

    test('اسم القناة ثابت كما في العقد', () {
      expect(
        MethodChannelFocusPlatform.channelName,
        'app.hamishalmushaf.quran/focus',
      );
    });

    test('حالة الأذونات تقرأ بمفاتيح العقد الستة', () async {
      final platform = MethodChannelFocusPlatform();
      final status = await platform.permissionStatus();
      expect(status.isGranted(FocusPermission.usageAccess), isTrue);
      expect(status.isGranted(FocusPermission.doNotDisturb), isFalse);
      expect(status.requiredGranted, isTrue);
    });

    test('فتح إعدادات إذن يرسل معرّفه الثابت', () async {
      final platform = MethodChannelFocusPlatform();
      final opened = await platform.openPermissionSettings(
        FocusPermission.exactAlarms,
      );
      expect(opened, isTrue);
      expect(calls.single.method, 'openPermissionSettings');
      expect(
        (calls.single.arguments as Map<Object?, Object?>)['permission'],
        'exactAlarms',
      );
    });

    test('قائمة التطبيقات موسومة بما لا يحظر أبداً', () async {
      final platform = MethodChannelFocusPlatform();
      final apps = await platform.launchableApps();
      expect(apps, hasLength(2));
      expect(apps.first.neverBlocked, isFalse);
      expect(apps.last.neverBlocked, isTrue);
      expect(apps.last.neverBlockReason, 'calls');
    });

    test('بدء الجلسة يصفّي المعروف عدم حظره قبل العبور', () async {
      final platform = MethodChannelFocusPlatform();
      final session = await platform.startSession(
        const FocusStartRequest(
          minutes: 30,
          blockedPackages: <String>[
            'com.example.social',
            'com.android.deskclock',
            'app.hamishalmushaf.quran',
          ],
        ),
      );
      expect(session.active, isTrue);
      expect(session.blockedPackages, <String>['com.example.social']);
      final arguments = calls.single.arguments as Map<Object?, Object?>;
      expect(arguments['minutes'], 30);
      expect(arguments['blockedPackages'], <String>['com.example.social']);
      expect(arguments['enableDoNotDisturb'], isTrue);
    });

    test('المتحكم يمشي الخطوات ثم يبدأ، ويرفض بلا إلزامي', () async {
      final controller = FocusController(MethodChannelFocusPlatform());
      // الحالة التجريبية: إلزامي ممنوح، عدم إزعاج ومنبهات ناقصة.
      var step = await controller.prepareStart();
      expect(step?.permission, FocusPermission.doNotDisturb);
      expect(step?.canSkip, isTrue);
      controller.skipStep(step!);
      step = await controller.prepareStart();
      expect(step?.permission, FocusPermission.exactAlarms);
      await expectLater(
        controller.start(
          const FocusStartRequest(
            minutes: 30,
            blockedPackages: <String>['com.example.social'],
          ),
        ),
        throwsA(
          isA<FocusException>()
              .having((e) => e.code, 'code', 'PERMISSION_MISSING'),
        ),
      );
      controller.skipStep(step!);
      expect(await controller.prepareStart(), isNull);
      final session = await controller.start(
        const FocusStartRequest(
          minutes: 30,
          blockedPackages: <String>['com.example.social'],
        ),
      );
      expect(session.active, isTrue);
    });

    test('غياب المعالج يعيد PLATFORM_UNAVAILABLE بصدق', () async {
      messenger.setMockMethodCallHandler(channel, null);
      final platform = MethodChannelFocusPlatform();
      await expectLater(
        platform.sessionStatus(),
        throwsA(
          isA<FocusException>()
              .having((e) => e.code, 'code', 'PLATFORM_UNAVAILABLE'),
        ),
      );
    });
  });
}
