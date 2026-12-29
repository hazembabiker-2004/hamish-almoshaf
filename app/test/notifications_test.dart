/// اختبارات الإشعارات المحلية: مخطط نقي، إعدادات، عقد
/// MethodChannel بقناة وهمية، وخدمة بمنصة وهمية تثبت أن
/// الإذن يطلب عند التفعيل فقط ولا يطلب عند التجديد.
library;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مدينة الخرطوم للاختبار: UTC+2.
const City _khartoum = City(
  nameAr: 'الخرطوم',
  countryAr: 'السودان',
  latitude: 15.5007,
  longitude: 32.5599,
  utcOffsetHours: 2,
);

/// مواقيت وهمية ثابتة لكل يوم: فجر 5 وظهر 12 وعصر 15
/// ومغرب 18 وعشاء 19:30 على ساعة الجهاز.
Map<PrayerKind, DateTime> _fakePrayers(DateTime day) {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(day.year, day.month, day.day, hour, minute);
  return <PrayerKind, DateTime>{
    PrayerKind.fajr: at(5),
    PrayerKind.dhuhr: at(12),
    PrayerKind.asr: at(15),
    PrayerKind.maghrib: at(18),
    PrayerKind.isha: at(19, 30),
  };
}

final class _FakePlatform implements NotificationsPlatform {
  bool granted = false;
  bool exactAllowed = true;
  int permissionRequests = 0;
  final List<ScheduledNotificationItem> scheduledItems =
      <ScheduledNotificationItem>[];
  final List<NotificationCategory> cancelledCategories =
      <NotificationCategory>[];

  @override
  Future<NotificationPermissionStatus> permissionStatus() async {
    return NotificationPermissionStatus(
      notificationsGranted: granted,
      exactAlarmsAllowed: exactAllowed,
      sdkInt: 35,
    );
  }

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
        (ScheduledNotificationItem old) => items.any(
          (ScheduledNotificationItem item) => item.id == old.id,
        ),
      )
      ..addAll(items);
    return ScheduleResult(
      scheduled: items.length,
      exact: exactAllowed ? items.length : 0,
      inexact: exactAllowed ? 0 : items.length,
      skippedPast: 0,
    );
  }

  final List<int> cancelledIds = <int>[];
  final List<ScheduledNotificationItem> shownNow =
      <ScheduledNotificationItem>[];

  @override
  Future<int> cancel(List<int> ids) async {
    cancelledIds.addAll(ids);
    final int before = scheduledItems.length;
    scheduledItems.removeWhere(
      (ScheduledNotificationItem item) => ids.contains(item.id),
    );
    return before - scheduledItems.length;
  }

  @override
  Future<int> cancelCategory(NotificationCategory category) async {
    cancelledCategories.add(category);
    final int before = scheduledItems.length;
    scheduledItems.removeWhere(
      (ScheduledNotificationItem item) => item.category == category,
    );
    return before - scheduledItems.length;
  }

  @override
  Future<int> cancelAll() async {
    final int count = scheduledItems.length;
    scheduledItems.clear();
    return count;
  }

  @override
  Future<List<ScheduledNotificationItem>> scheduled() async =>
      List<ScheduledNotificationItem>.unmodifiable(scheduledItems);

  @override
  Future<bool> showNow(ScheduledNotificationItem item) async {
    shownNow.add(item);
    return granted;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('المخطط', () {
    final DateTime now = DateTime(2026, 12, 28, 4, 0);

    test('كل الفئات مغلقة تعني خطة فارغة', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(),
        now: now,
        prayerInstantsForDay: _fakePrayers,
      );
      expect(plan, isEmpty);
    });

    test('أفق 7 أيام: 5 صلوات وذكران وورد كل يوم بمعرفات فريدة', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          adhkarEnabled: true,
          wirdEnabled: true,
        ),
        now: now,
        prayerInstantsForDay: _fakePrayers,
        cityNameAr: 'الخرطوم',
      );
      expect(plan, hasLength(7 * 8));
      expect(
        plan.map((ScheduledNotificationItem item) => item.id).toSet(),
        hasLength(plan.length),
      );
      expect(plan.first.title, 'حان وقت صلاة الفجر');
      expect(plan.first.body, contains('الخرطوم'));
      expect(
        plan.where(
          (ScheduledNotificationItem item) =>
              item.category == NotificationCategory.adhkar,
        ),
        hasLength(14),
      );
    });

    test('ما فات وقته اليوم يحذف ولا يعرض متأخراً', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          adhkarEnabled: true,
          wirdEnabled: true,
        ),
        now: DateTime(2026, 12, 28, 18, 30),
        prayerInstantsForDay: _fakePrayers,
      );
      // بقي اليوم: عشاء 19:30 وورد 20:00 فقط، ثم 6 أيام كاملة.
      expect(plan, hasLength(2 + 6 * 8));
      expect(
        plan.every(
          (ScheduledNotificationItem item) =>
              item.triggerAt.isAfter(DateTime(2026, 12, 28, 18, 30)),
        ),
        isTrue,
      );
    });

    test('أوقات الأذكار والورد قابلة للضبط وتذكر قبل الصلاة', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          adhkarEnabled: true,
          wirdEnabled: true,
          prayerReminderMinutesBefore: 10,
          morningAdhkarTime: DayTime(5, 45),
          eveningAdhkarTime: DayTime(16, 15),
          wirdTime: DayTime(21, 5),
        ),
        now: now,
        prayerInstantsForDay: _fakePrayers,
        horizonDays: 1,
      );
      final Map<String, DateTime> byTitle = <String, DateTime>{
        for (final ScheduledNotificationItem item in plan)
          item.title: item.triggerAt,
      };
      expect(byTitle['اقترب وقت صلاة الفجر'], DateTime(2026, 12, 28, 4, 50));
      expect(byTitle['أذكار الصباح'], DateTime(2026, 12, 28, 5, 45));
      expect(byTitle['أذكار المساء'], DateTime(2026, 12, 28, 16, 15));
      expect(byTitle['وردك اليومي'], DateTime(2026, 12, 28, 21, 5));
    });

    test('إشعار غني كامل: ذكر وآية ومصدر وتكرار وأزرار', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          adhkarEnabled: true,
          wirdEnabled: true,
        ),
        now: now,
        prayerInstantsForDay: _fakePrayers,
        cityNameAr: 'الخرطوم',
        dhikrForSlot: (DateTime day, String slot) => (
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
          source: 'رواه مسلم',
          repeat: 100,
        ),
        ayahForDay: (DateTime day) => (
          text: 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
          surahNameAr: 'الرعد',
          ayahNo: 28,
        ),
        horizonDays: 1,
      );
      final ScheduledNotificationItem adhkar = plan.firstWhere(
        (ScheduledNotificationItem item) => item.title == 'أذكار الصباح',
      );
      expect(adhkar.body, contains('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ'));
      expect(adhkar.subText, contains('رواه مسلم'));
      expect(adhkar.subText, contains('يكرر ١٠٠ مرات'));
      expect(adhkar.section, 'adhkar');
      expect(adhkar.listenSection, 'adhkar');
      expect(adhkar.snoozeMinutes, 15);
      final ScheduledNotificationItem wird = plan.firstWhere(
        (ScheduledNotificationItem item) => item.title == 'وردك اليومي',
      );
      expect(wird.body, contains('تَطْمَئِنُّ الْقُلُوبُ'));
      expect(wird.body, contains('سورة الرعد'));
      expect(wird.subText, contains('الآية ٢٨'));
      expect(wird.listenSection, 'reciters');
      final ScheduledNotificationItem fajr = plan.firstWhere(
        (ScheduledNotificationItem item) => item.title == 'حان وقت صلاة الفجر',
      );
      expect(fajr.body, contains('الخرطوم'));
      expect(fajr.body, contains('أذكار بعد الصلاة'));
      expect(fajr.subText, contains('٥:٠٠ صباحاً'));
      expect(fajr.section, 'prayer');
    });

    test('ذكر وآية إضافيان بوقتيهما ومعرفيهما الثابتين', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          dailyDhikrEnabled: true,
          dailyAyahEnabled: true,
        ),
        now: now,
        dhikrForSlot: (DateTime day, String slot) => (
          text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
          source: 'رواه مسلم',
          repeat: 100,
        ),
        ayahForDay: (DateTime day) => (
          text: 'أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
          surahNameAr: 'الرعد',
          ayahNo: 28,
        ),
        horizonDays: 1,
      );
      expect(plan, hasLength(2));
      final ScheduledNotificationItem ayah = plan.first;
      expect(ayah.title, 'آية اليوم');
      expect(ayah.triggerAt, DateTime(2026, 12, 28, 7, 0));
      expect(ayah.body, contains('تَطْمَئِنُّ الْقُلُوبُ'));
      final ScheduledNotificationItem dhikr = plan.last;
      expect(dhikr.title, 'ذكر اليوم');
      expect(dhikr.triggerAt, DateTime(2026, 12, 28, 10, 0));
      expect(dhikr.body, contains('سُبْحَانَ اللَّهِ'));
      expect(dhikr.id, isNot(ayah.id));
    });

    test('عقد القناة RTL أولاً وباسم التطبيق أول البيانات', () {
      final ScheduledNotificationItem item = ScheduledNotificationItem(
        id: 1,
        category: NotificationCategory.prayer,
        title: 'حان وقت صلاة الفجر',
        body: 'دخل وقت صلاة الفجر الساعة ٥:٠٠ صباحاً',
        triggerAt: now,
        subText: 'صلاة الفجر · ٥:٠٠ صباحاً · الخرطوم',
      );
      final Map<String, Object?> map = item.toChannelMap();
      expect(map['appName'], 'هامش المصحف');
      expect(map['rtl'], isTrue);
      expect(map['title'], startsWith('\u200F'));
      expect(map['body'], startsWith('\u200F'));
      expect(map['subText'], startsWith('\u200Fهامش المصحف · '));
    });

    test('إعادة التخطيط تولد المعرفات نفسها فتستبدل لا تضاعف', () {
      const NotificationSettings settings = NotificationSettings(
        prayerEnabled: true,
        adhkarEnabled: true,
        wirdEnabled: true,
      );
      final List<int> first = NotificationPlanner.plan(
        settings: settings,
        now: now,
        prayerInstantsForDay: _fakePrayers,
      ).map((ScheduledNotificationItem item) => item.id).toList();
      final List<int> second = NotificationPlanner.plan(
        settings: settings,
        now: now,
        prayerInstantsForDay: _fakePrayers,
      ).map((ScheduledNotificationItem item) => item.id).toList();
      expect(second, first);
    });
  });

  group('الإعدادات', () {
    test('الافتراضي مغلق كله فلا إشعار ولا طلب إذن', () {
      const NotificationSettings settings = NotificationSettings();
      expect(settings.anyEnabled, isFalse);
    });

    test('حفظ وقراءة JSON بلا فقد', () {
      const NotificationSettings settings = NotificationSettings(
        prayerEnabled: true,
        wirdEnabled: true,
        prayerReminderMinutesBefore: 15,
        morningAdhkarTime: DayTime(5, 30),
        wirdTime: DayTime(22, 0),
      );
      expect(
        NotificationSettings.fromJson(settings.toJson()),
        settings,
      );
    });
  });

  group('تحويل مواقيت المدينة إلى لحظات إطلاق', () {
    test('فجر الخرطوم المحسوب يقع قبل ظهر UTC وترتيبه سليم', () {
      final PrayerInstantsForDay instants =
          NotificationsService.prayerInstantsForDay(city: _khartoum);
      final Map<PrayerKind, DateTime> day = instants(DateTime(2026, 12, 28));
      expect(day, hasLength(5));
      final List<DateTime> ordered = <DateTime>[
        for (final PrayerKind prayer in PrayerKind.values) day[prayer]!,
      ];
      for (int i = 1; i < ordered.length; i++) {
        expect(ordered[i].isAfter(ordered[i - 1]), isTrue);
      }
      // لحظة UTC: فجر الخرطوم نحو 03:xx UTC (05:xx محلياً UTC+2).
      expect(day[PrayerKind.fajr]!.isUtc, isTrue);
      expect(day[PrayerKind.fajr]!.hour, inInclusiveRange(2, 4));
      expect(day[PrayerKind.dhuhr]!.hour, inInclusiveRange(9, 11));
    });
  });

  group('عقد MethodChannel', () {
    const MethodChannel channel = MethodChannel(NotificationsChannel.name);
    final List<MethodCall> calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return switch (call.method) {
          'getPermissionStatus' => <String, Object?>{
              'notificationsGranted': true,
              'exactAlarmsAllowed': false,
              'sdkInt': 35,
            },
          'schedule' => <String, Object?>{
              'scheduled': 2,
              'exact': 0,
              'inexact': 2,
              'skippedPast': 1,
            },
          'getScheduled' => <Map<String, Object?>>[
              <String, Object?>{
                'id': 100000,
                'channel': 'hamish_prayer',
                'title': 'حان وقت صلاة الفجر',
                'body': 'دخل وقت صلاة الفجر',
                'triggerAtMillis': 1798761600000,
              },
            ],
          _ => true,
        };
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('اسم القناة حرفياً كما في العقد', () {
      expect(
        NotificationsChannel.name,
        'app.hamishalmushaf.quran/notifications',
      );
    });

    test('حالة الإذن والجدولة بصدق عن غير الدقيق', () async {
      final MethodChannelNotificationsPlatform platform =
          MethodChannelNotificationsPlatform();
      final NotificationPermissionStatus status =
          await platform.permissionStatus();
      expect(status.notificationsGranted, isTrue);
      expect(status.exactAlarmsAllowed, isFalse);
      expect(status.sdkInt, 35);

      final ScheduleResult result = await platform.schedule(
        <ScheduledNotificationItem>[
          ScheduledNotificationItem(
            id: 100000,
            category: NotificationCategory.prayer,
            title: 'حان وقت صلاة الفجر',
            body: 'دخل وقت صلاة الفجر',
            triggerAt: DateTime.utc(2026, 12, 29, 3),
          ),
        ],
      );
      expect(result.scheduled, 2);
      expect(result.inexact, 2);
      expect(result.skippedPast, 1);
      final MethodCall scheduleCall =
          calls.firstWhere((MethodCall call) => call.method == 'schedule');
      final Object? arguments = scheduleCall.arguments;
      expect(arguments, isA<Map<Object?, Object?>>());
      final Map<Object?, Object?> args = arguments is Map<Object?, Object?>
          ? arguments
          : const <Object?, Object?>{};
      final Object? rawItems = args['items'];
      expect(rawItems, isA<List<Object?>>());
      final List<Object?> items =
          rawItems is List<Object?> ? rawItems : const <Object?>[];
      final Object? rawItem = items.single;
      expect(rawItem, isA<Map<Object?, Object?>>());
      final Map<Object?, Object?> item = rawItem is Map<Object?, Object?>
          ? rawItem
          : const <Object?, Object?>{};
      expect(item['channel'], 'hamish_prayer');
      expect(item['triggerAtMillis'], isA<int>());
    });

    test('قراءة المجدول من النظام', () async {
      final MethodChannelNotificationsPlatform platform =
          MethodChannelNotificationsPlatform();
      final List<ScheduledNotificationItem> items = await platform.scheduled();
      expect(items, hasLength(1));
      expect(items.single.category, NotificationCategory.prayer);
      expect(items.single.id, 100000);
    });
  });

  group('الخدمة', () {
    late _FakePlatform platform;
    late NotificationsService service;

    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      platform = _FakePlatform();
      service = NotificationsService(
        platform: platform,
        clock: () => DateTime(2026, 12, 28, 4, 0),
      );
    });

    test('التفعيل يطلب الإذن مرة ويجدول، والتجديد لا يطلب أبداً', () async {
      final NotificationsApplyResult applied = await service.applySettings(
        const NotificationSettings(prayerEnabled: true, adhkarEnabled: true),
        city: _khartoum,
      );
      expect(platform.permissionRequests, 1);
      expect(applied.permissionStatus.notificationsGranted, isTrue);
      expect(applied.scheduleResult.scheduled, greaterThan(0));
      expect(
        platform.cancelledCategories,
        contains(NotificationCategory.wird),
      );

      platform.granted = false;
      final NotificationsApplyResult? refreshed =
          await service.refresh(city: _khartoum);
      expect(refreshed, isNotNull);
      expect(platform.permissionRequests, 1, reason: 'التجديد لا يطلب إذناً');
      expect(refreshed!.permissionStatus.notificationsGranted, isFalse);
    });

    test('إغلاق كل شيء لا يطلب إذناً ويلغي الفئات والتجديد صامت', () async {
      await service.applySettings(
        const NotificationSettings(),
        city: _khartoum,
      );
      expect(platform.permissionRequests, 0);
      expect(platform.cancelledCategories, hasLength(4));
      expect(await service.refresh(city: _khartoum), isNull);
    });

    test('الإعدادات تحفظ وتقرأ، والفاسد يعود للافتراضي المغلق', () async {
      const NotificationSettings settings = NotificationSettings(
        wirdEnabled: true,
        wirdTime: DayTime(19, 45),
      );
      await service.applySettings(settings, city: _khartoum);
      expect(await service.loadSettings(), settings);

      SharedPreferences.setMockInitialValues(<String, Object>{
        'hamish_notifications_settings_v1': 'ليس JSON',
      });
      expect(
        await service.loadSettings(),
        const NotificationSettings(),
      );
    });

    test('المزامنة تحذف المجدول القديم الذي خرج من الخطة', () async {
      await service.applySettings(
        const NotificationSettings(adhkarEnabled: true, wirdEnabled: true),
        city: _khartoum,
      );
      expect(platform.scheduledItems, isNotEmpty);
      // بقية مجدولة من إعداد سابق لا مكان لها في الخطة الجديدة.
      platform.scheduledItems.add(ScheduledNotificationItem(
        id: 999999,
        category: NotificationCategory.adhkar,
        title: 'قديم',
        body: 'بقية إعداد سابق',
        triggerAt: DateTime(2026, 12, 29, 20, 0),
      ));
      await service.applySettings(
        const NotificationSettings(adhkarEnabled: true),
        city: _khartoum,
      );
      expect(
        platform.scheduledItems.every(
          (ScheduledNotificationItem item) =>
              item.category == NotificationCategory.adhkar,
        ),
        isTrue,
      );
      expect(platform.cancelledIds, contains(999999));
    });

    test('ذكر وآية فورياً بمعرف ثابت يعدل المعروض', () async {
      platform.granted = true;
      expect(await service.showDhikrNow(), isTrue);
      expect(await service.showAyahNow(), isTrue);
      expect(platform.shownNow, hasLength(2));
      expect(platform.shownNow.first.title, 'ذكر اليوم');
      expect(platform.shownNow.first.id, 910001);
      expect(platform.shownNow.last.title, 'آية اليوم');
      expect(platform.shownNow.last.id, 910002);
    });

    test('غياب إذن الدقة يظهر في الحصيلة ولا يخفى', () async {
      platform.exactAllowed = false;
      final NotificationsApplyResult applied = await service.applySettings(
        const NotificationSettings(adhkarEnabled: true),
        city: _khartoum,
      );
      expect(applied.scheduleResult.exact, 0);
      expect(applied.scheduleResult.inexact, greaterThan(0));
      expect(applied.permissionStatus.exactAlarmsAllowed, isFalse);
    });
  });
}
