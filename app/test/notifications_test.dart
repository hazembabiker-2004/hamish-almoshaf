/// اختبارات الإشعارات المحلية: مخطط نقي، إعدادات، عقد
/// MethodChannel بقناة وهمية، وخدمة بمنصة وهمية تثبت أن
/// الإذن يطلب عند التفعيل أو أول فتح ولا يطلب عند التجديد.
library;

import 'dart:io';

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
  bool grantOnRequest = true;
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
    granted = grantOnRequest;
    return granted;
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
      expect(fajr.subText, contains('٥:٠٠'));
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
        body: 'دخل وقت صلاة الفجر الساعة ٥:٠٠',
        triggerAt: now,
        subText: 'صلاة الفجر · ٥:٠٠ · الخرطوم',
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
    test('الافتراضي: ذكر كل ٣ دقائق وهدوؤه الليلي يعملان وحدهما', () {
      const NotificationSettings settings = NotificationSettings();
      expect(settings.frequentDhikrEnabled, isTrue);
      expect(settings.frequentDhikrQuietNightEnabled, isTrue);
      expect(settings.prayerEnabled, isFalse);
      expect(settings.adhkarEnabled, isFalse);
      expect(settings.wirdEnabled, isFalse);
      expect(settings.anyEnabled, isTrue);
      expect(settings.isEnabled(NotificationCategory.adhkar), isTrue);
      // محفوظ قديم بلا الحقلين يأخذ الافتراضي الجديد،
      // وإيقاف صريح محفوظ يبقى موقفاً.
      expect(
        NotificationSettings.fromJson(const <String, Object?>{})
            .frequentDhikrEnabled,
        isTrue,
      );
      expect(
        NotificationSettings.fromJson(
          const <String, Object?>{'frequentDhikrEnabled': false},
        ).frequentDhikrEnabled,
        isFalse,
      );
    });

    test('فاصل الذكر المتكرر ووقتا هدوئه يعدّلان ويحفظان ويجدولان', () {
      const NotificationSettings settings = NotificationSettings(
        frequentDhikrIntervalMinutes: 10,
        frequentDhikrQuietStart: DayTime(22, 30),
        frequentDhikrQuietEnd: DayTime(4, 45),
      );
      final NotificationSettings restored =
          NotificationSettings.fromJson(settings.toJson());
      expect(restored, settings);
      final ScheduledNotificationItem? item =
          NotificationPlanner.frequentDhikrItem(
        settings: settings,
        now: DateTime(2026, 12, 31, 12, 0),
        pool: const <({String text, String source, int repeat})>[
          (text: 'سبحان الله', source: 'متفق عليه', repeat: 1),
        ],
      );
      expect(item, isNotNull);
      expect(item!.repeatEveryMinutes, 10);
      expect(item.quietStartMinutes, 22 * 60 + 30);
      expect(item.quietEndMinutes, 4 * 60 + 45);
      expect(item.triggerAt, DateTime(2026, 12, 31, 12, 10));
      // نافذة هدوء لا تعبر منتصف الليل تعمل أيضاً.
      expect(
        NotificationPlanner.isQuietNight(
          DateTime(2026, 12, 31, 14, 0),
          startMinutes: 13 * 60,
          endMinutes: 15 * 60,
        ),
        isTrue,
      );
      expect(
        NotificationPlanner.nextFrequentTrigger(
          DateTime(2026, 12, 31, 23, 0),
          quietNight: true,
          startMinutes: 22 * 60 + 30,
          endMinutes: 4 * 60 + 45,
        ),
        DateTime(2027, 1, 1, 4, 45),
      );
      // كل إشعارات الذكر في الإعدادات بوقت ظهور سهل.
      final String section = File(
        'lib/features/settings/widgets/notifications_section.dart',
      ).readAsStringSync();
      expect(section, contains("'إشعارات الذكر'"));
      expect(section, contains("'كل كم دقيقة يأتي الذكر؟'"));
      expect(section, contains("'بداية الهدوء'"));
      expect(section, contains("'نهاية الهدوء واستئناف الذكر'"));
      // محاضرات: دوري نصف ساعة بلا تصفير مؤقت عند الفتح.
      final String lectures = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'lectures/LectureFeedSync.kt',
      ).readAsStringSync();
      expect(lectures, contains('PERIOD_MS = 30L * 60 * 1000'));
      expect(lectures, contains('getPendingJob(JOB_PERIODIC)'));
      expect(lectures, contains('setExpedited(true)'));
      expect(lectures, contains('newFixedThreadPool(6)'));
      // خط الودجت: تغيير العام يمسح التثبيتات الخاصة.
      final String main = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'MainActivity.kt',
      ).readAsStringSync();
      expect(main, contains('key.startsWith("widget_font_family_")'));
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
      // إغلاق كل شيء يشمل ذكر كل ٣ دقائق العامل افتراضياً.
      await service.applySettings(
        const NotificationSettings(frequentDhikrEnabled: false),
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

    group('تجربة كل فئة تعرض غنياً كالمجدول تماماً', () {
      late _FakePlatform platform;
      late NotificationsService service;

      setUp(() {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        platform = _FakePlatform()..granted = true;
        service = NotificationsService(
          platform: platform,
          clock: () => DateTime(2026, 12, 28, 12, 34, 56),
        );
      });

      // عنوان العينة وقسم فتحها وقسم استماعها لكل فئة، كما
      // سيصل إشعارها المجدول أو المدفوع فعلاً.
      const Map<NotificationCategory, (String, String, String)> expected =
          <NotificationCategory, (String, String, String)>{
        NotificationCategory.prayer: ('حان وقت صلاة الفجر', 'prayer', ''),
        NotificationCategory.adhkar: ('أذكار الصباح', 'adhkar', 'adhkar'),
        NotificationCategory.wird: ('وردك اليومي', 'mushaf', 'reciters'),
        NotificationCategory.ramadan: ('حان الإفطار', 'ramadan', ''),
        NotificationCategory.occasions: ('بداية رمضان', '', ''),
        NotificationCategory.lectures: (
          'فيديو جديد: تدبر سورة الكافرون',
          'lectures',
          ''
        ),
        NotificationCategory.appUpdate: (
          'تحديث جديد لهامش المصحف',
          'update',
          ''
        ),
      };

      for (final NotificationCategory category in NotificationCategory.values) {
        test('تجربة ${category.nameAr} بقناتها وبياناتها وأزرارها', () async {
          expect(
            await service.showTest(category, cityNameAr: 'الخرطوم'),
            isTrue,
          );
          expect(platform.shownNow, hasLength(1));
          final ScheduledNotificationItem item = platform.shownNow.single;
          final (String title, String section, String listen) =
              expected[category]!;
          expect(item.category, category);
          expect(item.id, 900000 + category.index);
          expect(item.title, title);
          expect(item.body, isNot(contains('هكذا سيصلك')));
          expect(item.body.trim(), isNotEmpty);
          expect(item.subText.trim(), isNotEmpty);
          expect(item.section, section);
          expect(item.listenSection, listen);
          expect(item.snoozeMinutes, 15);
          final Map<String, Object?> map = item.toChannelMap();
          expect(map['channel'], category.channelId);
          expect(map['appName'], 'هامش المصحف');
          expect(map['rtl'], isTrue);
          expect(map['title'], startsWith('\u200F'));
          expect(map['body'], startsWith('\u200F'));
          expect(map['subText'], startsWith('\u200Fهامش المصحف · '));
          if (category == NotificationCategory.prayer ||
              category == NotificationCategory.ramadan) {
            expect(item.body, contains('الخرطوم'));
          }
          if (category == NotificationCategory.ramadan) {
            expect(item.body, contains('اليوم ١ من رمضان'));
          }
        });
      }

      test('قنوات كل الفئات حالية، والقديمة تحول إلى فئتها', () {
        expect(
          NotificationCategory.values
              .map((NotificationCategory c) => c.channelId)
              .toList(),
          <String>[
            'hamish_prayer',
            'hamish_adhkar_v2',
            'hamish_wird_v2',
            'hamish_ramadan',
            'hamish_occasions_v2',
            'hamish_lectures',
            'hamish_app_update',
          ],
        );
        expect(
          NotificationCategory.fromChannelId('hamish_adhkar'),
          NotificationCategory.adhkar,
        );
        expect(
          NotificationCategory.fromChannelId('hamish_wird'),
          NotificationCategory.wird,
        );
        expect(
          NotificationCategory.fromChannelId('hamish_occasions'),
          NotificationCategory.occasions,
        );
        expect(NotificationCategory.fromChannelId('مجهولة'), isNull);
      });

      test('زر التجربة يطلب الإذن عند الضغط فيعرض، ورفضه لا يعرض', () async {
        platform.granted = false;
        expect(
          await service.showTest(NotificationCategory.adhkar),
          isTrue,
        );
        expect(platform.permissionRequests, 1);
        expect(platform.shownNow, hasLength(1));

        platform
          ..granted = false
          ..grantOnRequest = false;
        expect(
          await service.showTest(NotificationCategory.wird),
          isFalse,
        );
        expect(platform.shownNow, hasLength(1), reason: 'لا عرض بلا إذن');
      });

      test('ذكر وآية اليوم يعرضان بقناتيهما وأزرارهما', () async {
        expect(await service.showDhikrNow(), isTrue);
        expect(await service.showAyahNow(), isTrue);
        final ScheduledNotificationItem dhikr = platform.shownNow.first;
        expect(dhikr.toChannelMap()['channel'], 'hamish_adhkar_v2');
        expect(dhikr.section, 'adhkar');
        expect(dhikr.listenSection, 'adhkar');
        expect(dhikr.snoozeMinutes, 15);
        final ScheduledNotificationItem ayah = platform.shownNow.last;
        expect(ayah.toChannelMap()['channel'], 'hamish_wird_v2');
        expect(ayah.section, 'mushaf');
        expect(ayah.listenSection, 'reciters');
        expect(ayah.snoozeMinutes, 15);
      });

      test('تجديد الأفق لا يلغي مؤجلاً بذكر لاحقاً ولا يستبدله', () async {
        await service.applySettings(
          const NotificationSettings(adhkarEnabled: true),
          city: _khartoum,
        );
        final ScheduledNotificationItem planned = platform.scheduledItems
            .firstWhere((ScheduledNotificationItem item) => item.id == 200001);
        final ScheduledNotificationItem snoozed = ScheduledNotificationItem(
          id: planned.id,
          category: planned.category,
          title: planned.title,
          body: planned.body,
          triggerAt: DateTime(2026, 12, 28, 12, 49),
          subText: planned.subText,
          section: planned.section,
          listenSection: planned.listenSection,
          snoozeMinutes: planned.snoozeMinutes,
          snoozed: true,
        );
        platform.scheduledItems
          ..removeWhere(
            (ScheduledNotificationItem item) => item.id == planned.id,
          )
          ..add(snoozed);
        await service.refresh(city: _khartoum);
        expect(platform.cancelledIds, isNot(contains(200001)));
        expect(
          platform.scheduledItems
              .firstWhere(
                (ScheduledNotificationItem item) => item.id == 200001,
              )
              .triggerAt,
          DateTime(2026, 12, 28, 12, 49),
        );
      });

      test('عقد Android: قنوات عالية وأيقونة وRTL وحظر صادق', () {
        final String channels = File(
          'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
          'notifications/NotificationChannels.kt',
        ).readAsStringSync();
        expect(
          'IMPORTANCE_HIGH'.allMatches(channels).length,
          greaterThanOrEqualTo(5),
        );
        expect(channels, isNot(contains('IMPORTANCE_DEFAULT')));
        for (final NotificationCategory category
            in NotificationCategory.values) {
          expect(channels, contains('"${category.channelId}"'));
        }

        final String receiver = File(
          'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
          'notifications/NotificationReceiver.kt',
        ).readAsStringSync();
        expect(receiver, contains('setSmallIcon(R.drawable.ic_stat_hamish)'));
        expect(receiver, contains('setLargeIcon'));
        expect(receiver, contains('BigTextStyle'));
        expect(receiver, contains('areNotificationsEnabled()'));
        expect(receiver, contains('IMPORTANCE_NONE'));
        expect(receiver, contains('rtlFirst(title)'));
        expect(receiver, contains('"فتح"'));
        expect(receiver, contains('"استماع"'));
        expect(receiver, contains('"ذكر لاحقاً"'));
        expect(receiver, contains('snoozed = true'));

        final String manifest =
            File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
        expect(manifest, contains('android:value="hamish_occasions_v2"'));
        expect(
          manifest,
          contains(
            'default_notification_icon"\n'
            '            android:resource="@drawable/ic_stat_hamish"',
          ),
        );
        expect(manifest, contains('android:supportsRtl="true"'));

        final String fallback = File(
          'android/app/src/noFirebase/kotlin/app/hamishalmushaf/'
          'quran/push/HamishPushServiceFallback.kt',
        ).readAsStringSync();
        expect(fallback, contains('NotificationPoster.show'));
        expect(fallback, contains('NotificationChannels.OCCASIONS'));
        expect(fallback, isNot(contains('NotificationChannels.RAMADAN')));
      });
    });
  });
}
