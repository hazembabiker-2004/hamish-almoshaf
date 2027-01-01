/// اختبارات شريحة الأذكار: مشاركة الذكر صورة وتنزيلها،
/// والاستماع إليه صوتياً، وإشعار ذكر كل ٣ دقائق بذكر جديد
/// وهدوء ليلي وقابلية إيقاف فورية.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_tts.dart';
import 'package:hamish_almushaf/features/adhkar/dhikr_share_sheet.dart';
import 'package:hamish_almushaf/features/adhkar/frequent_dhikr_card.dart';
import 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Dhikr _dhikr = Dhikr(
  id: 7,
  category: AdhkarCategory.morning,
  text: 'سُبْحَانَ اللهِ وَبِحَمْدِهِ',
  repeat: 100,
  source: 'رواه مسلم',
  grade: 'صحيح',
);

final class _FakeSharePlatform implements ShareAyahPlatform {
  String? savedFileName;
  int savedBytes = 0;
  String? sharedFileName;
  String? sharedText;
  int sharedBytes = 0;

  @override
  Future<ShareAyahSaveResult> saveImage({
    required String fileName,
    required List<int> pngBytes,
  }) async {
    savedFileName = fileName;
    savedBytes = pngBytes.length;
    return ShareAyahSaveResult(
      displayPath: 'Pictures/هامش المصحف',
      uri: 'content://media/1',
      sizeBytes: pngBytes.length,
    );
  }

  @override
  Future<bool> shareImage({
    required String fileName,
    required List<int> pngBytes,
    required String chooserTitle,
    required String text,
  }) async {
    sharedFileName = fileName;
    sharedText = text;
    sharedBytes = pngBytes.length;
    return true;
  }
}

final class _FakeTts implements AdhkarTtsPlatform {
  final List<String> spoken = <String>[];
  AdhkarTtsResult outcome = AdhkarTtsResult.spoken;
  int stops = 0;
  bool settingsOpened = false;

  @override
  Future<AdhkarTtsResult> speak(
    String text, {
    AdhkarVoice voice = AdhkarVoice.calm,
  }) async {
    spoken.add(text);
    return outcome;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<bool> openTtsSettings() async {
    settingsOpened = true;
    return true;
  }
}

final class _FakeNotificationsPlatform implements NotificationsPlatform {
  bool granted = false;
  int permissionRequests = 0;
  final List<ScheduledNotificationItem> scheduledItems =
      <ScheduledNotificationItem>[];
  final List<int> cancelledIds = <int>[];

  @override
  Future<NotificationPermissionStatus> permissionStatus() async =>
      NotificationPermissionStatus(
        notificationsGranted: granted,
        exactAlarmsAllowed: true,
        sdkInt: 35,
      );

  @override
  Future<bool> requestNotificationPermission() async {
    permissionRequests++;
    granted = true;
    return true;
  }

  @override
  Future<bool> openExactAlarmSettings() async => true;

  @override
  Future<bool> openNotificationSettings() async => true;

  @override
  Future<ScheduleResult> schedule(
    List<ScheduledNotificationItem> items,
  ) async {
    scheduledItems
      ..removeWhere(
        (ScheduledNotificationItem old) =>
            items.any((ScheduledNotificationItem item) => item.id == old.id),
      )
      ..addAll(items);
    return ScheduleResult(
      scheduled: items.length,
      exact: items.length,
      inexact: 0,
      skippedPast: 0,
    );
  }

  @override
  Future<int> cancel(List<int> ids) async {
    cancelledIds.addAll(ids);
    scheduledItems.removeWhere(
      (ScheduledNotificationItem item) => ids.contains(item.id),
    );
    return ids.length;
  }

  @override
  Future<int> cancelCategory(NotificationCategory category) async {
    scheduledItems.removeWhere(
      (ScheduledNotificationItem item) => item.category == category,
    );
    return 0;
  }

  @override
  Future<int> cancelAll() async {
    scheduledItems.clear();
    return 0;
  }

  @override
  Future<List<ScheduledNotificationItem>> scheduled() async =>
      List<ScheduledNotificationItem>.unmodifiable(scheduledItems);

  @override
  Future<bool> showNow(ScheduledNotificationItem item) async => granted;
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ذكر كل ٣ دقائق — المخطط', () {
    const List<({String text, String source, int repeat})> pool =
        <({String text, String source, int repeat})>[
      (text: 'ذكر أول', source: 'رواه مسلم', repeat: 3),
      (text: 'ذكر ثانٍ', source: 'رواه البخاري', repeat: 1),
    ];

    test('يعمل افتراضياً: منبه واحد بعد ٣ دقائق يدور بمجموعته', () {
      final DateTime now = DateTime(2026, 12, 30, 10, 0);
      final ScheduledNotificationItem? item =
          NotificationPlanner.frequentDhikrItem(
        settings: const NotificationSettings(),
        now: now,
        pool: pool,
      );
      expect(item, isNotNull);
      expect(item!.id, NotificationPlanner.frequentDhikrId);
      expect(item.triggerAt, DateTime(2026, 12, 30, 10, 3));
      expect(item.repeatEveryMinutes, 3);
      expect(item.quietNight, isTrue);
      expect(item.dhikrPool, hasLength(2));
      expect(item.snoozeMinutes, 0);
      final Map<String, Object?> map = item.toChannelMap();
      expect(map['repeatEveryMinutes'], 3);
      expect(map['quietNight'], isTrue);
      expect(map['dhikrPool'], isA<List<Object?>>());
    });

    test('الهدوء الليلي يؤجل إلى ٥ فجراً، وإيقافه يبقي الليل', () {
      final DateTime night = DateTime(2026, 12, 30, 23, 30);
      final ScheduledNotificationItem? quiet =
          NotificationPlanner.frequentDhikrItem(
        settings: const NotificationSettings(),
        now: night,
        pool: pool,
      );
      expect(quiet!.triggerAt, DateTime(2026, 12, 31, 5, 0));
      final ScheduledNotificationItem? loud =
          NotificationPlanner.frequentDhikrItem(
        settings: const NotificationSettings(
          frequentDhikrQuietNightEnabled: false,
        ),
        now: night,
        pool: pool,
      );
      expect(loud!.triggerAt, DateTime(2026, 12, 30, 23, 33));
      expect(
        NotificationPlanner.nextFrequentTrigger(
          DateTime(2026, 12, 30, 2, 0),
          quietNight: true,
        ),
        DateTime(2026, 12, 30, 5, 0),
      );
    });

    test('الإيقاف أو مجموعة خالية يعني لا عنصر', () {
      expect(
        NotificationPlanner.frequentDhikrItem(
          settings: const NotificationSettings(frequentDhikrEnabled: false),
          now: DateTime(2026, 12, 30, 10),
          pool: pool,
        ),
        isNull,
      );
      expect(
        NotificationPlanner.frequentDhikrItem(
          settings: const NotificationSettings(),
          now: DateTime(2026, 12, 30, 10),
          pool: const <({String text, String source, int repeat})>[],
        ),
        isNull,
      );
    });
  });

  group('ذكر كل ٣ دقائق — الخدمة', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('التشغيل يطلب الإذن ويسلّح، والإيقاف يلغي فوراً', () async {
      final _FakeNotificationsPlatform platform = _FakeNotificationsPlatform();
      final NotificationsService service = NotificationsService(
        platform: platform,
        clock: () => DateTime(2026, 12, 30, 10, 0),
        adhkarRepository: AdhkarRepository(
          loader: (String path) async => jsonEncode(<String, Object?>{
            'adhkar': <Map<String, Object?>>[
              for (final (int id, String category) in <(int, String)>[
                (1, 'morning'),
                (2, 'evening'),
                (3, 'afterPrayer'),
                (4, 'sleep'),
                (5, 'istighfar'),
                (6, 'ruqyah'),
              ])
                <String, Object?>{
                  'id': id,
                  'category': category,
                  'text': 'ذكر قصير $id',
                  'repeat': 3,
                  'source': 'رواه مسلم',
                  'grade': 'صحيح',
                },
            ],
          }),
        ),
      );
      final ({NotificationSettings settings, bool notificationsGranted}) on =
          await service.applyFrequentDhikr(
              enabled: true, quietNightEnabled: true);
      expect(on.notificationsGranted, isTrue);
      expect(platform.permissionRequests, 1);
      expect(platform.scheduledItems, hasLength(1));
      expect(
        platform.scheduledItems.single.id,
        NotificationPlanner.frequentDhikrId,
      );
      expect(platform.scheduledItems.single.dhikrPool, hasLength(6));

      final ({NotificationSettings settings, bool notificationsGranted}) off =
          await service.applyFrequentDhikr(
        enabled: false,
        quietNightEnabled: true,
      );
      expect(off.settings.frequentDhikrEnabled, isFalse);
      expect(platform.scheduledItems, isEmpty);
      expect(
        platform.cancelledIds,
        contains(NotificationPlanner.frequentDhikrId),
      );
      expect((await service.loadSettings()).frequentDhikrEnabled, isFalse);
    });
  });

  group('الاستماع صوتياً', () {
    test('ذكر واحد ومجموعة بالترتيب وإيقاف', () async {
      final _FakeTts tts = _FakeTts();
      final AdhkarTtsController controller = AdhkarTtsController(
        platform: tts,
      );
      await controller.toggleDhikr(_dhikr);
      expect(tts.spoken, <String>[_dhikr.text]);
      expect(controller.isSpeaking, isFalse);
      await controller.speakCategory(const <Dhikr>[_dhikr, _dhikr]);
      expect(tts.spoken, hasLength(3));
      await controller.stop();
      expect(tts.stops, greaterThan(0));
      controller.dispose();
    });

    test('غياب الصوت العربي يقال بصدق ولا يدّعى سماع', () async {
      final _FakeTts tts = _FakeTts()
        ..outcome = AdhkarTtsResult.arabicVoiceMissing;
      final AdhkarTtsController controller = AdhkarTtsController(
        platform: tts,
      );
      await controller.toggleDhikr(_dhikr);
      expect(controller.arabicVoiceMissing, isTrue);
      expect(controller.message, contains('لا صوت عربي'));
      expect(await controller.openTtsSettings(), isTrue);
      expect(tts.settingsOpened, isTrue);
      controller.dispose();
    });
  });

  group('مشاركة الذكر صورة وتنزيلها', () {
    testWidgets('البطاقة تحمل النص والمصدر والتكرار والفئة', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const FittedBox(
            child: DhikrImageCard(
              dhikr: _dhikr,
              format: AyahImageFormat.square,
              palette: AyahCardPalette.paper,
            ),
          ),
        ),
      );
      expect(find.text(_dhikr.text), findsOneWidget);
      expect(find.text('أذكار الصباح'), findsOneWidget);
      expect(find.textContaining('رواه مسلم'), findsOneWidget);
      expect(find.text('يكرر ١٠٠ مرة'), findsOneWidget);
      expect(find.text('هامش المصحف'), findsOneWidget);
    });

    testWidgets('تنزيل ومشاركة يسلمان PNG حقيقياً للقناة', (
      WidgetTester tester,
    ) async {
      final _FakeSharePlatform platform = _FakeSharePlatform();
      await tester.pumpWidget(
        _host(DhikrShareSheet(dhikr: _dhikr, platform: platform)),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('تنزيل الصورة'));
      await tester.tap(find.text('تنزيل الصورة'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1500)),
      );
      await tester.pump();
      expect(platform.savedFileName, startsWith('hamish-dhikr-7-'));
      expect(platform.savedBytes, greaterThan(1000));
      expect(find.textContaining('معرض الصور'), findsWidgets);

      await tester.ensureVisible(find.text('مشاركة الصورة'));
      await tester.tap(find.text('مشاركة الصورة'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1500)),
      );
      await tester.pump();
      expect(platform.sharedFileName, startsWith('hamish-dhikr-7-'));
      expect(platform.sharedBytes, greaterThan(1000));
      expect(platform.sharedText, contains(_dhikr.text));
      expect(platform.sharedText, contains('رواه مسلم'));
    });
  });

  group('اهتزاز الإشعارات', () {
    test('يعمل افتراضياً ويحفظ إيقافه وحده بلا جدولة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(const NotificationSettings().vibrationEnabled, isTrue);
      expect(
        NotificationSettings.fromJson(const <String, Object?>{})
            .vibrationEnabled,
        isTrue,
      );
      final _FakeNotificationsPlatform platform = _FakeNotificationsPlatform();
      final NotificationsService service = NotificationsService(
        platform: platform,
      );
      final NotificationSettings saved = await service.applyVibration(false);
      expect(saved.vibrationEnabled, isFalse);
      expect((await service.loadSettings()).vibrationEnabled, isFalse);
      expect(platform.permissionRequests, 0);
      expect(platform.scheduledItems, isEmpty);
    });
  });

  group('بطاقة ذكر كل ٣ دقائق', () {
    testWidgets('المفتاحان يعملان افتراضياً والإيقاف يصل الخدمة', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _FakeNotificationsPlatform platform = _FakeNotificationsPlatform()
        ..granted = true;
      final NotificationsService service = NotificationsService(
        platform: platform,
        clock: () => DateTime(2026, 12, 30, 10, 0),
      );
      await tester.pumpWidget(_host(FrequentDhikrCard(service: service)));
      await tester.pumpAndSettle();
      expect(find.text('ذكر متكرر كل ٣ دقائق'), findsOneWidget);
      expect(find.text('هدوء ليلي'), findsOneWidget);
      final List<Switch> switches =
          tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches, hasLength(2));
      expect(switches.every((Switch s) => s.value), isTrue);
      // كل مفتاح بجانب عنوانه الحالي في الصف نفسه (مركزاهما
      // على خط أفقي واحد تقريباً)، فلا يبحث المستخدم عن مفتاح
      // بعيد عن معناه.
      final List<String> titles = <String>[
        'ذكر متكرر كل ٣ دقائق',
        'هدوء ليلي',
      ];
      for (int i = 0; i < titles.length; i++) {
        final double titleY = tester.getCenter(find.text(titles[i])).dy;
        final double switchY = tester.getCenter(find.byType(Switch).at(i)).dy;
        expect(
          (titleY - switchY).abs(),
          lessThan(28),
          reason: 'مفتاح «${titles[i]}» ليس بجانب عنوانه',
        );
      }
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(
        platform.cancelledIds,
        contains(NotificationPlanner.frequentDhikrId),
      );
      expect(find.text('أوقفنا الذكر المتكرر.'), findsOneWidget);
    });
  });
}
