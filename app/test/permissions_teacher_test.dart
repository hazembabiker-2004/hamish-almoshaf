/// قسم الأذونات بحالة حقيقية من المنصة وزر صفحة كل إذن،
/// ولوح المعلّم بنص المصحف كاملاً من مستودع البذرة:
/// 114 سورة و6236 آية واختيار سورة وآية بداية وبحث.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';

import 'helpers/hamish_harness.dart';
import 'helpers/teacher_fake_repository.dart';

final class _FakePermissionsGateway implements PermissionsGateway {
  _FakePermissionsGateway(this._statuses);

  final Map<AppPermission, PermissionStatus> _statuses;
  final List<AppPermission> opened = <AppPermission>[];
  int statusReads = 0;

  @override
  Future<Map<AppPermission, PermissionStatus>> statuses() async {
    statusReads++;
    return _statuses;
  }

  @override
  Future<bool> openSettings(AppPermission permission) async {
    opened.add(permission);
    return true;
  }
}

final class _FakeAudioGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );
  final List<AudioTrackRequest> played = <AudioTrackRequest>[];

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      _downloads;

  @override
  Future<void> play(AudioTrackRequest request) async => played.add(request);

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}

  final List<double> speeds = <double>[];

  @override
  Future<void> setSpeed(double speed) async {
    speeds.add(speed);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async => null;

  @override
  Future<void> download(AudioTrackRequest request) async {}
}

void main() {
  group('قسم الأذونات بحالة المنصة الحقيقية', () {
    testWidgets('يعرض كل إذن مشروحاً بحالته وبلا مفاتيح هيكل', (tester) async {
      final _FakePermissionsGateway gateway = _FakePermissionsGateway(
        const <AppPermission, PermissionStatus>{
          AppPermission.notifications: PermissionStatus.granted(),
          AppPermission.exactAlarms: PermissionStatus.denied(),
          AppPermission.publicStorage: PermissionStatus(
            PermissionState.notRequired,
            detailAr: 'الكتابة عبر مكتبة الوسائط',
          ),
          AppPermission.orientationSensor: PermissionStatus.granted(),
          AppPermission.focusUsageAccess: PermissionStatus.granted(),
          AppPermission.focusOverlay: PermissionStatus.denied(),
          AppPermission.focusDoNotDisturb: PermissionStatus.denied(),
          AppPermission.focusNotifications: PermissionStatus.granted(),
          AppPermission.focusExactAlarms: PermissionStatus.denied(),
          AppPermission.focusBoot: PermissionStatus.granted(),
        },
      );
      await pumpScreen(
        tester,
        SingleChildScrollView(child: PermissionsSection(gateway: gateway)),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // فتح القسم فحص حالة فقط، ولا طلب إذن ولا مفتاح تبديل.
      expect(gateway.statusReads, 1);
      expect(gateway.opened, isEmpty);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('هيكل نموذج'), findsNothing);

      for (final String title in <String>[
        'الإشعارات',
        'المنبهات الدقيقة',
        'التخزين العام',
        'اتجاه القبلة',
        'التركيز الصارم',
        'معرفة التطبيق المفتوح · لازم',
        'الظهور فوق التطبيقات · لازم',
        'عدم الإزعاج',
        'الاستئناف بعد إعادة التشغيل',
      ]) {
        await tester.ensureVisible(find.text(title).first);
        expect(find.text(title), findsWidgets, reason: title);
      }
      expect(find.text('الحالة: ممنوح الآن'), findsWidgets);
      expect(find.text('الحالة: غير ممنوح الآن'), findsWidgets);
      await tester.ensureVisible(
        find.textContaining('لا يحتاج إذناً على هاتفك').first,
      );
      // تفاصيل المنصة التقنية لا تصل إلى عين المستخدم.
      expect(
        find.textContaining('الكتابة عبر مكتبة الوسائط'),
        findsNothing,
      );

      // زر كل إذن يفتح صفحته هو، لا غيره.
      await tester.ensureVisible(
        find.text('فتح صفحة التخزين في الإعدادات'),
      );
      await tester.tap(find.text('فتح صفحة التخزين في الإعدادات'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.opened, <AppPermission>[AppPermission.publicStorage]);

      await tester.ensureVisible(
        find.text('فتح صفحة «الظهور فوق التطبيقات» في الإعدادات'),
      );
      await tester.tap(
        find.text('فتح صفحة «الظهور فوق التطبيقات» في الإعدادات'),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.opened, <AppPermission>[
        AppPermission.publicStorage,
        AppPermission.focusOverlay,
      ]);
      expect(tester.takeException(), isNull);
    });

    test('بوابة المنصة تقرأ القنوات الحقيقية وتفتح الصفحات الصحيحة', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final List<(String, String, Object?)> calls =
          <(String, String, Object?)>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

      void mock(String channel, Object? Function(MethodCall) handler) {
        messenger.setMockMethodCallHandler(
          MethodChannel(channel),
          (MethodCall call) async {
            calls.add((channel, call.method, call.arguments));
            return handler(call);
          },
        );
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            MethodChannel(channel),
            null,
          ),
        );
      }

      mock('app.hamishalmushaf.quran/notifications', (MethodCall call) {
        return switch (call.method) {
          'getPermissionStatus' => <String, Object?>{
              'notificationsGranted': true,
              'exactAlarmsAllowed': false,
              'sdkInt': 35,
            },
          _ => true,
        };
      });
      mock('app.hamishalmushaf.quran/focus', (MethodCall call) {
        return switch (call.method) {
          'getPermissionStatus' => <String, Object?>{
              'usageAccess': true,
              'overlay': false,
              'doNotDisturb': false,
              'notifications': true,
              'exactAlarms': false,
              'boot': true,
            },
          _ => true,
        };
      });
      mock(PermissionsChannel.name, (MethodCall call) {
        return switch (call.method) {
          'getPermissionStatus' => <String, Object?>{
              'publicStorage': <String, Object?>{
                'state': 'notRequired',
                'detail': 'الكتابة عبر مكتبة الوسائط',
              },
              'orientationSensor': <String, Object?>{'state': 'granted'},
              'sdkInt': 35,
            },
          _ => true,
        };
      });

      final PlatformPermissionsGateway gateway = PlatformPermissionsGateway();
      final Map<AppPermission, PermissionStatus> statuses =
          await gateway.statuses();
      expect(statuses[AppPermission.notifications]?.state,
          PermissionState.granted);
      expect(
          statuses[AppPermission.exactAlarms]?.state, PermissionState.denied);
      expect(statuses[AppPermission.publicStorage]?.state,
          PermissionState.notRequired);
      expect(statuses[AppPermission.orientationSensor]?.state,
          PermissionState.granted);
      expect(statuses[AppPermission.focusUsageAccess]?.state,
          PermissionState.granted);
      expect(
          statuses[AppPermission.focusOverlay]?.state, PermissionState.denied);
      // قراءة الحالة لا تطلب إذناً من أي قناة.
      expect(
        calls.where((call) => call.$2.contains('request')),
        isEmpty,
      );

      expect(await gateway.openSettings(AppPermission.notifications), isTrue);
      expect(await gateway.openSettings(AppPermission.exactAlarms), isTrue);
      expect(await gateway.openSettings(AppPermission.publicStorage), isTrue);
      expect(await gateway.openSettings(AppPermission.focusOverlay), isTrue);
      expect(
        calls.map((call) => '${call.$1}:${call.$2}'),
        containsAll(<String>[
          'app.hamishalmushaf.quran/notifications:openNotificationSettings',
          'app.hamishalmushaf.quran/notifications:openExactAlarmSettings',
          '${PermissionsChannel.name}:openPermissionSettings',
          'app.hamishalmushaf.quran/focus:openPermissionSettings',
        ]),
      );
    });

    test('غياب قناة التخزين والحساس لا يحجب بقية الحالات', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('app.hamishalmushaf.quran/notifications'),
        (MethodCall call) async => <String, Object?>{
          'notificationsGranted': false,
          'exactAlarmsAllowed': true,
          'sdkInt': 35,
        },
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          const MethodChannel('app.hamishalmushaf.quran/notifications'),
          null,
        ),
      );

      final Map<AppPermission, PermissionStatus> statuses =
          await PlatformPermissionsGateway().statuses();
      expect(
          statuses[AppPermission.notifications]?.state, PermissionState.denied);
      expect(statuses[AppPermission.publicStorage]?.state,
          PermissionState.unknown);
      expect(statuses[AppPermission.orientationSensor]?.state,
          PermissionState.unknown);
    });
  });

  group('لوح المعلّم بنص المصحف كاملاً', () {
    testWidgets('114 سورة و6236 آية واختيار سورة وآية بداية وبحث',
        (tester) async {
      final TeacherFakeRepository repository = TeacherFakeRepository();
      final _FakeAudioGateway gateway = _FakeAudioGateway();
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: gateway,
          repository: repository,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('114 سورة'), findsWidgets);
      expect(find.textContaining('6236 آية'), findsWidgets);
      expect(find.text('1 الفاتحة'), findsOneWidget);

      // بحث سورة بالاسم واختيارها، ثم آية بداية منها.
      await tester.enterText(
          find.widgetWithText(TextField, 'بحث في المصحف'), 'الإخلاص');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('112 الإخلاص'));
      await tester.tap(find.text('112 الإخلاص'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(repository.ayahsInSurahCalls, contains(112));
      expect(
          find.textContaining('آية البداية من سورة الإخلاص'), findsOneWidget);
      await tester.ensureVisible(find.text('آية 3'));
      await tester.tap(find.text('آية 3'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('الآية 3 من 4'), findsWidgets);

      // بحث نص آية في المصحف كله والبدء منها.
      await tester
          .ensureVisible(find.widgetWithText(TextField, 'بحث في المصحف'));
      await tester.enterText(
          find.widgetWithText(TextField, 'بحث في المصحف'), 'اياك نعبد');
      await tester.pump(const Duration(milliseconds: 600));
      expect(repository.searchCalls, greaterThan(0));
      await tester.ensureVisible(find.text('سورة الفاتحة · آية 5'));
      await tester.tap(find.text('سورة الفاتحة · آية 5'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('الآية 5 من 7'), findsWidgets);

      // سورة طويلة: آياتها كلها للاختيار والبدء من آية بعيدة.
      await tester
          .ensureVisible(find.widgetWithText(TextField, 'بحث في المصحف'));
      await tester.enterText(
          find.widgetWithText(TextField, 'بحث في المصحف'), 'البقرة');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('2 البقرة'));
      await tester.tap(find.text('2 البقرة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('286 آية'), findsWidgets);
      await tester.ensureVisible(find.text('آية 255'));
      await tester.tap(find.text('آية 255'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('الآية 255 من 286'), findsWidgets);

      // التشغيل يطلب ملف الآية المختارة نفسها آية بآية.
      await tester.ensureVisible(find.text('شغّل وردد مع الشيخ'));
      await tester.tap(find.text('شغّل وردد مع الشيخ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.surahNumber, 2);
      expect(gateway.played.single.ayahNumber, 255);
      expect(tester.takeException(), isNull);
    });
  });
}
