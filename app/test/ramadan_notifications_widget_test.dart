/// اختبارات إشعارات إفطار رمضان وإمساكه وودجته السابع:
/// مخطط قبل المغرب وعنده وقبل الفجر وعنده في أيام الشهر
/// بالتقويم الحسابي وتجربة الوضع فقط، بلا تكرار مع مواقيت
/// الصلاة عند الوقت نفسه، وبيانات ودجت ثلاثة أيام بلحظات
/// epoch يعيد الأصلي حساب المتبقي منها كل تحديث دوري.
///
/// التواريخ بمرجع calendar_test وramadan_test: ١ رمضان
/// ١٤٤٨ = ٨ فبراير ٢٠٢٧، و١٧ فبراير = ١٠ رمضان،
/// و٢٨ ديسمبر ٢٠٢٦ خارج الشهر ورمضان بعده بـ٤٢ يوماً.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/core/push/push_service.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

const City _khartoum = City(
  nameAr: 'الخرطوم',
  countryAr: 'السودان',
  latitude: 15.5007,
  longitude: 32.5599,
  utcOffsetHours: 2,
);

const SavedPrayerChoice _choice = (
  city: _khartoum,
  method: CalculationMethod.egyptian,
  asrFactor: 1,
);

/// مواقيت وهمية ثابتة: فجر ٥ ومغرب ١٨ على ساعة الجهاز.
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
  bool granted = true;
  int permissionRequests = 0;
  final List<ScheduledNotificationItem> scheduledItems =
      <ScheduledNotificationItem>[];
  final List<NotificationCategory> cancelledCategories =
      <NotificationCategory>[];
  final List<ScheduledNotificationItem> shownNow =
      <ScheduledNotificationItem>[];

  @override
  Future<NotificationPermissionStatus> permissionStatus() async {
    return NotificationPermissionStatus(
      notificationsGranted: granted,
      exactAlarmsAllowed: true,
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
      exact: items.length,
      inexact: 0,
      skippedPast: 0,
    );
  }

  @override
  Future<int> cancel(List<int> ids) async => ids.length;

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

List<ScheduledNotificationItem> _ramadanOnly(
  List<ScheduledNotificationItem> plan,
) {
  return plan
      .where(
        (ScheduledNotificationItem item) =>
            item.category == NotificationCategory.ramadan,
      )
      .toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  group('مخطط إشعارات رمضان', () {
    test('قبل الإفطار وعنده وقبل الإمساك وعنده بمعرفات ثابتة', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          ramadanEnabled: true,
          iftarMinutesBefore: 15,
          imsakMinutesBefore: 10,
        ),
        now: DateTime(2027, 2, 17, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay: (DateTime day) => 10,
        cityNameAr: 'الخرطوم',
        horizonDays: 1,
      );
      expect(plan, hasLength(4));
      final Map<int, ScheduledNotificationItem> byId =
          <int, ScheduledNotificationItem>{
        for (final ScheduledNotificationItem item in plan) item.id: item,
      };
      expect(byId[400000]!.title, 'اقترب الإمساك');
      expect(byId[400000]!.triggerAt, DateTime(2027, 2, 17, 4, 50));
      expect(byId[400000]!.body, contains('اليوم ١٠ من رمضان'));
      expect(byId[400000]!.body, contains('بعد ١٠ دقيقة'));
      expect(byId[400001]!.title, 'حان الإمساك');
      expect(byId[400001]!.triggerAt, DateTime(2027, 2, 17, 5));
      expect(byId[400002]!.title, 'اقترب الإفطار');
      expect(byId[400002]!.triggerAt, DateTime(2027, 2, 17, 17, 45));
      expect(byId[400002]!.body, contains('بعد ١٥ دقيقة'));
      expect(byId[400002]!.body, contains('الخرطوم'));
      expect(byId[400003]!.title, 'حان الإفطار');
      expect(byId[400003]!.triggerAt, DateTime(2027, 2, 17, 18));
      expect(
        plan.every(
          (ScheduledNotificationItem item) =>
              item.toChannelMap()['channel'] == 'hamish_ramadan',
        ),
        isTrue,
      );
    });

    test('صفر دقائق يعني عند الموعد فقط، والافتراضي إفطار ١٥ وإمساك صفر', () {
      const NotificationSettings defaults = NotificationSettings();
      expect(defaults.ramadanEnabled, isFalse);
      expect(defaults.iftarMinutesBefore, 15);
      expect(defaults.imsakMinutesBefore, 0);

      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          ramadanEnabled: true,
          iftarMinutesBefore: 0,
          imsakMinutesBefore: 0,
        ),
        now: DateTime(2027, 2, 17, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay: (DateTime day) => 10,
        horizonDays: 1,
      );
      expect(
        plan.map((ScheduledNotificationItem item) => item.title),
        <String>['حان الإمساك', 'حان الإفطار'],
      );
    });

    test('خارج رمضان لا شيء، وفي التجربة بلا رقم يوم مدّعى', () {
      final List<ScheduledNotificationItem> outside = NotificationPlanner.plan(
        settings: const NotificationSettings(ramadanEnabled: true),
        now: DateTime(2026, 12, 28, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay:
            NotificationsService.ramadanDayForDay(manualTrial: false),
        horizonDays: 7,
      );
      expect(outside, isEmpty);

      final List<ScheduledNotificationItem> trial = NotificationPlanner.plan(
        settings: const NotificationSettings(ramadanEnabled: true),
        now: DateTime(2026, 12, 28, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay:
            NotificationsService.ramadanDayForDay(manualTrial: true),
        horizonDays: 1,
      );
      expect(_ramadanOnly(trial), hasLength(3));
      expect(
        trial.every(
          (ScheduledNotificationItem item) => !item.body.contains('من رمضان'),
        ),
        isTrue,
      );
    });

    test('الأفق يعبر إلى رمضان فتبدأ التنبيهات من غرّته فقط', () {
      // ٦ فبراير ٢٠٢٧ قبل رمضان بيومين، والأفق ٧ أيام.
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(ramadanEnabled: true),
        now: DateTime(2027, 2, 6, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay:
            NotificationsService.ramadanDayForDay(manualTrial: false),
      );
      final List<ScheduledNotificationItem> ramadan = _ramadanOnly(plan);
      expect(ramadan, isNotEmpty);
      expect(
        ramadan.every(
          (ScheduledNotificationItem item) =>
              !item.triggerAt.isBefore(DateTime(2027, 2, 8)),
        ),
        isTrue,
      );
      expect(ramadan.first.body, contains('اليوم ١ من رمضان'));
    });

    test('مواقيت الصلاة عند الوقت نفسه لا تكرر تنبيه عنده', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          ramadanEnabled: true,
          imsakMinutesBefore: 10,
        ),
        now: DateTime(2027, 2, 17, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay: (DateTime day) => 10,
        horizonDays: 1,
      );
      final List<String> titles =
          plan.map((ScheduledNotificationItem item) => item.title).toList();
      expect(titles, contains('حان وقت صلاة الفجر'));
      expect(titles, contains('حان وقت صلاة المغرب'));
      expect(titles, isNot(contains('حان الإمساك')));
      expect(titles, isNot(contains('حان الإفطار')));
      expect(titles, contains('اقترب الإمساك'));
      expect(titles, contains('اقترب الإفطار'));

      // تذكير الصلاة قبلها يعيد تنبيه رمضان عند الموعد نفسه.
      final List<ScheduledNotificationItem> reminded = NotificationPlanner.plan(
        settings: const NotificationSettings(
          prayerEnabled: true,
          prayerReminderMinutesBefore: 5,
          ramadanEnabled: true,
        ),
        now: DateTime(2027, 2, 17, 3),
        prayerInstantsForDay: _fakePrayers,
        ramadanDayForDay: (DateTime day) => 10,
        horizonDays: 1,
      );
      expect(
        reminded.map((ScheduledNotificationItem item) => item.title),
        containsAll(<String>['حان الإمساك', 'حان الإفطار']),
      );
    });

    test('إعدادات رمضان تذهب وتعود في JSON وتُقصّ المشوّهة', () {
      const NotificationSettings settings = NotificationSettings(
        ramadanEnabled: true,
        iftarMinutesBefore: 30,
        imsakMinutesBefore: 5,
      );
      expect(NotificationSettings.fromJson(settings.toJson()), settings);
      expect(settings.anyEnabled, isTrue);
      expect(settings.isEnabled(NotificationCategory.ramadan), isTrue);

      final NotificationSettings tolerant =
          NotificationSettings.fromJson(const <String, Object?>{
        'ramadanEnabled': 'نعم',
        'iftarMinutesBefore': 999,
        'imsakMinutesBefore': -3,
      });
      expect(tolerant.ramadanEnabled, isFalse);
      expect(tolerant.iftarMinutesBefore, 60);
      expect(tolerant.imsakMinutesBefore, 0);
    });
  });

  group('خدمة إشعارات رمضان', () {
    test('في رمضان تجدول على قناتها، والإذن عند التفعيل فقط', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _FakePlatform platform = _FakePlatform()..granted = false;
      final NotificationsService service = NotificationsService(
        platform: platform,
        clock: () => DateTime(2027, 2, 17, 12),
      );
      final NotificationsApplyResult result = await service.applySettings(
        const NotificationSettings(ramadanEnabled: true),
        city: _khartoum,
      );
      expect(platform.permissionRequests, 1);
      final List<ScheduledNotificationItem> ramadan =
          _ramadanOnly(platform.scheduledItems);
      expect(ramadan, isNotEmpty);
      expect(ramadan.first.body, contains('اليوم ١٠ من رمضان'));
      expect(result.scheduleResult.scheduled, platform.scheduledItems.length);

      // التجديد عند الفتح لا يطلب إذناً ويبقي تنبيهات رمضان.
      platform.granted = false;
      final NotificationsApplyResult? refreshed =
          await service.refresh(city: _khartoum);
      expect(refreshed, isNotNull);
      expect(platform.permissionRequests, 1);
      expect(_ramadanOnly(platform.scheduledItems), isNotEmpty);
    });

    test('خارج رمضان بلا تجربة لا تنبيه، وبالتجربة تجدول', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _FakePlatform platform = _FakePlatform();
      final NotificationsService service = NotificationsService(
        platform: platform,
        clock: () => DateTime(2026, 12, 28, 12),
      );
      await service.applySettings(
        const NotificationSettings(ramadanEnabled: true),
        city: _khartoum,
      );
      expect(_ramadanOnly(platform.scheduledItems), isEmpty);

      await service.applySettings(
        const NotificationSettings(ramadanEnabled: true),
        city: _khartoum,
        requestPermissionIfNeeded: false,
        ramadanManualTrial: true,
      );
      expect(_ramadanOnly(platform.scheduledItems), isNotEmpty);

      // إغلاق الفئة يلغي قناتها وحدها.
      await service.applySettings(
        const NotificationSettings(),
        city: _khartoum,
        requestPermissionIfNeeded: false,
      );
      expect(
        platform.cancelledCategories,
        contains(NotificationCategory.ramadan),
      );
      expect(_ramadanOnly(platform.scheduledItems), isEmpty);
    });
  });

  group('بيانات ودجت رمضان', () {
    test('ثلاثة أيام إفطار وإمساك بلحظات ونصوص ساعة ومدينة وتجربة', () {
      final Map<String, Object?> values = ramadanWidgetValues(
        now: DateTime(2027, 2, 17, 12),
        choice: _choice,
        manualTrial: false,
      );
      expect(values.keys.toSet(), ramadanWidgetKeys.toSet());
      expect(values['ramadan_city'], 'الخرطوم');
      expect(values['ramadan_trial'], isFalse);
      for (int offset = 0; offset < kRamadanWidgetDays; offset++) {
        final int imsak =
            values['ramadan_imsak_${offset}_at_epoch_millis']! as int;
        final int iftar =
            values['ramadan_iftar_${offset}_at_epoch_millis']! as int;
        expect(imsak, lessThan(iftar), reason: 'يوم $offset');
        // الساعة فقط بلا صباحاً/مساءً بقرار حازم.
        expect(
          values['ramadan_imsak_${offset}_time_label'],
          isNot(contains('صباحاً')),
        );
        expect(
          values['ramadan_iftar_${offset}_time_label'],
          isNot(contains('مساءً')),
        );
        if (offset > 0) {
          final int previousIftar =
              values['ramadan_iftar_${offset - 1}_at_epoch_millis']! as int;
          expect(iftar, greaterThan(previousIftar));
          // إمساك الغد بعد إفطار اليوم، فيختار الودجت القادم
          // منهما عند كل تحديث دوري بلا فتح التطبيق.
          expect(imsak, greaterThan(previousIftar));
        }
      }
      // لحظة الإفطار هي مغرب المدينة ناقص فارقها عن UTC.
      final PrayerTimes today = PrayerCalculator.compute(
        date: DateTime(2027, 2, 17),
        latitude: _khartoum.latitude,
        longitude: _khartoum.longitude,
        utcOffsetHours: _khartoum.utcOffsetHours,
        method: CalculationMethod.egyptian,
        asrFactor: 1,
      );
      final DateTime expectedIftar = DateTime.utc(
        today.maghrib.year,
        today.maghrib.month,
        today.maghrib.day,
        today.maghrib.hour,
        today.maghrib.minute,
        today.maghrib.second,
      ).subtract(const Duration(hours: 2));
      expect(
        values['ramadan_iftar_0_at_epoch_millis'],
        expectedIftar.millisecondsSinceEpoch,
      );
    });

    test('بلا مدينة تحذف المفاتيح كلها بصدق، والتجربة تصل', () {
      final Map<String, Object?> empty = ramadanWidgetValues(
        now: DateTime(2026, 12, 28, 12),
        choice: null,
        manualTrial: true,
      );
      expect(empty.keys.toSet(), ramadanWidgetKeys.toSet());
      expect(empty.values.every((Object? value) => value == null), isTrue);

      final Map<String, Object?> trial = ramadanWidgetValues(
        now: DateTime(2026, 12, 28, 12),
        choice: _choice,
        manualTrial: true,
      );
      expect(trial['ramadan_trial'], isTrue);
    });

    test('الجمع من المحفوظ يدمج في كاتب الودجتات عند الفتح', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final CitiesRepository cities = CitiesRepository(
        loader: (String path) async => jsonEncode(<String, Object?>{
          'cities': <Map<String, Object?>>[
            <String, Object?>{
              'nameAr': 'الخرطوم',
              'countryAr': 'السودان',
              'lat': 15.5007,
              'lng': 32.5599,
              'utcOffset': 2,
            },
          ],
        }),
      );
      final Map<String, Object?> collected = await collectRamadanWidgetValues(
        citiesRepository: cities,
        ramadanRepository:
            InMemoryRamadanRepository(const RamadanState(manualTrial: true)),
        clock: () => DateTime(2027, 2, 17, 12),
      );
      expect(collected['ramadan_city'], 'الخرطوم');
      expect(collected['ramadan_trial'], isTrue);
      expect(collected['ramadan_iftar_0_at_epoch_millis'], isA<int>());
    });

    test('قسم فتح ودجت رمضان يوجّه إلى باب اليوم', () {
      expect(AppSection.fromId('ramadan'), AppSection.ramadan);
      expect(AppSection.ramadan.doorIndex, 0);
    });

    test('العقد الأصلي: مقدم وقناة ومقاسات وتحديث دوري في الملفات', () {
      final String manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('.widgets.RamadanWidgetProvider'));
      expect(manifest, contains('@xml/widget_ramadan_info'));

      final String info = File(
        'android/app/src/main/res/xml/widget_ramadan_info.xml',
      ).readAsStringSync();
      expect(info, contains('android:updatePeriodMillis="1800000"'));
      expect(info, contains('android:targetCellWidth="4"'));
      expect(info, contains('android:targetCellHeight="2"'));
      // كل الأحجام: حد أدنى صغير وبلا حد أقصى مثبت، وإعداد
      // عند الإضافة يختار الأسلوب واللون وقابل لإعادة الإعداد.
      expect(info, contains('android:minWidth="40dp"'));
      expect(info, contains('android:minHeight="40dp"'));
      expect(info, contains('android:minResizeWidth="40dp"'));
      expect(info, contains('android:minResizeHeight="40dp"'));
      expect(info, isNot(contains('android:maxResizeWidth')));
      expect(info, isNot(contains('android:maxResizeHeight')));
      expect(info, contains('android:resizeMode="horizontal|vertical"'));
      expect(info, contains('HamishWidgetConfigureActivity'));
      expect(info, contains('android:widgetFeatures="reconfigurable"'));
      expect(info, contains('android:previewLayout='));
      expect(info, contains('android:widgetCategory="home_screen"'));

      for (final String size in <String>['small', 'medium', 'large']) {
        final String layout = File(
          'android/app/src/main/res/layout/widget_ramadan_$size.xml',
        ).readAsStringSync();
        expect(layout, contains('@drawable/widget_ic_ramadan'));
        expect(layout, contains('android:text="رمضان"'));
        expect(layout, contains('android:layoutDirection="rtl"'));
        expect(layout, contains('@+id/widget_primary'));
        expect(layout, contains('@+id/widget_secondary'));
      }

      final String provider = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/widgets/'
        'RamadanWidget.kt',
      ).readAsStringSync();
      expect(provider, contains('override val section = "ramadan"'));
      expect(provider, contains('ramadan_iftar_'));
      expect(provider, contains('ramadan_imsak_'));

      final String channels = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'notifications/NotificationChannels.kt',
      ).readAsStringSync();
      expect(channels, contains('"hamish_ramadan"'));

      final String mainActivity = File(
        'android/app/src/main/kotlin/app/hamishalmushaf/quran/'
        'MainActivity.kt',
      ).readAsStringSync();
      expect(mainActivity, contains('"ramadan" -> RamadanWidgetProvider'));
      expect(mainActivity, contains('RamadanWidgetProvider::class.java'));
    });
  });

  group('واجهة الإعدادات', () {
    Future<void> pump(
      WidgetTester tester,
      Widget child, {
      Size size = const Size(390, 1400),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (BuildContext context, Widget? built) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: built!,
            );
          },
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('قسم الودجتات يعرض ودجت رمضان ضمن الأحد عشر بمقاساته',
        (WidgetTester tester) async {
      await pump(tester, const WidgetsSection(), size: const Size(390, 844));
      expect(find.text('عناصر الشاشة الرئيسية'), findsOneWidget);
      expect(find.text('رمضان: الإفطار والإمساك'), findsWidgets);
      expect(find.text('يفتح باب اليوم وبطاقة وضع رمضان'), findsOneWidget);
      expect(find.text('٢×٢'), findsNWidgets(11));
      expect(find.text('٤×٢'), findsNWidgets(11));
      expect(find.text('٤×٤'), findsNWidgets(11));
      // التصاميم الخمسة داخل لوح يفتح بضغط معاينة ودجت،
      // لا أساليب وألوان منفصلة في متن القسم، وصورة الشيخ
      // في التلاوة.
      expect(find.text('زجاجي داكن'), findsNothing);
      final Finder preview =
          find.bySemanticsLabel(RegExp('^عدّل مظهر ودجت رمضان')).first;
      await tester.ensureVisible(preview);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(preview);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('التصميم'), findsOneWidget);
      expect(find.text('زجاجي داكن'), findsOneWidget);
      expect(find.text('أبيض مشرق بصورة'), findsOneWidget);
      expect(find.text('ثلث ذهبي'), findsOneWidget);
      expect(find.text('المسجد النبوي'), findsOneWidget);
      expect(find.text('الكعبة كاملة'), findsOneWidget);
      expect(find.text('خط الودجتات'), findsOneWidget);
      expect(find.text('حجم خط الودجتات'), findsOneWidget);
      await tester.ensureVisible(find.text('تم، هذا تصميمي'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('تم، هذا تصميمي'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('خط الودجتات'), findsNothing);
      expect(find.byType(Image), findsWidgets);
      // وسم المعاينة مدمج في زر تعديل مظهرها لقارئ الشاشة.
      expect(
        find.bySemanticsLabel(
          RegExp(r'^عدّل مظهر ودجت تلاوة سريعة: التصميم والخط وحجمه$'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('قسم الإشعارات فيه مفتاحا ذكر اليوم وآية اليوم ووقتاهما',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'hamish_notifications_settings_v1': jsonEncode(
          const NotificationSettings(
            dailyDhikrEnabled: true,
            dailyDhikrTime: DayTime(10, 30),
            dailyAyahEnabled: true,
            dailyAyahTime: DayTime(7, 15),
          ).toJson(),
        ),
      });
      final _FakePlatform platform = _FakePlatform();
      await pump(
        tester,
        NotificationsSection(
          service: NotificationsService(
            platform: platform,
            clock: () => DateTime(2026, 12, 28, 6),
          ),
          citiesRepository: CitiesRepository(
            loader: (String path) async => jsonEncode(<String, Object?>{
              'cities': <Map<String, Object?>>[
                <String, Object?>{
                  'nameAr': 'الخرطوم',
                  'countryAr': 'السودان',
                  'lat': 15.5007,
                  'lng': 32.5599,
                  'utcOffset': 2,
                },
              ],
            }),
          ),
        ),
      );
      // عنوان الصف ورقاقة ملخصه في الأعلى.
      expect(find.text('ذكر اليوم'), findsNWidgets(2));
      expect(find.text('وقت ذكر اليوم'), findsOneWidget);
      expect(find.textContaining('١٠:٣٠'), findsWidgets);
      expect(find.text('تجربة تنبيه ذكر اليوم'), findsOneWidget);
      expect(find.text('آية اليوم'), findsOneWidget);
      expect(find.text('وقت آية اليوم'), findsOneWidget);
      expect(find.textContaining('٧:١٥'), findsWidgets);
      expect(find.text('تجربة تنبيه آية اليوم'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('قسم الإشعارات فيه مفتاح رمضان ودقائق إفطاره وإمساكه',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'hamish_notifications_settings_v1': jsonEncode(
          const NotificationSettings(ramadanEnabled: true).toJson(),
        ),
      });
      final _FakePlatform platform = _FakePlatform();
      await pump(
        tester,
        NotificationsSection(
          service: NotificationsService(
            platform: platform,
            clock: () => DateTime(2027, 2, 17, 12),
          ),
          citiesRepository: CitiesRepository(
            loader: (String path) async => jsonEncode(<String, Object?>{
              'cities': <Map<String, Object?>>[
                <String, Object?>{
                  'nameAr': 'الخرطوم',
                  'countryAr': 'السودان',
                  'lat': 15.5007,
                  'lng': 32.5599,
                  'utcOffset': 2,
                },
              ],
            }),
          ),
        ),
      );
      expect(find.text('رمضان: الإفطار والإمساك'), findsOneWidget);
      expect(find.text('التنبيه قبل الإفطار'), findsOneWidget);
      expect(find.text('التنبيه قبل الإمساك'), findsOneWidget);
      expect(find.text('عند المغرب فقط'), findsOneWidget);
      expect(find.text('عند الفجر فقط'), findsOneWidget);
      expect(
        find.text('تجربة تنبيه رمضان: الإفطار والإمساك'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('أزرار تجربة الفئات السبع كلها تعرض بقنواتها',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'hamish_notifications_settings_v1': jsonEncode(
          const NotificationSettings(
            prayerEnabled: true,
            adhkarEnabled: true,
            wirdEnabled: true,
            ramadanEnabled: true,
            dailyDhikrEnabled: true,
            dailyAyahEnabled: true,
          ).toJson(),
        ),
        'push_enabled': true,
      });
      const MethodChannel pushChannel =
          MethodChannel('app.hamishalmushaf.quran/push');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(pushChannel, (MethodCall call) async {
        return call.method == 'state' ? 'ready' : true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pushChannel, null);
      });
      final _FakePlatform platform = _FakePlatform();
      await pump(
        tester,
        NotificationsSection(
          service: NotificationsService(
            platform: platform,
            clock: () => DateTime(2026, 12, 28, 12, 34, 56),
          ),
          pushService: PushService(
            channel: pushChannel,
            notifications: platform,
          ),
          citiesRepository: CitiesRepository(
            loader: (String path) async => jsonEncode(<String, Object?>{
              'cities': <Map<String, Object?>>[
                <String, Object?>{
                  'nameAr': 'الخرطوم',
                  'countryAr': 'السودان',
                  'lat': 15.5007,
                  'lng': 32.5599,
                  'utcOffset': 2,
                },
              ],
            }),
          ),
        ),
        size: const Size(390, 2600),
      );
      await tester.pump(const Duration(milliseconds: 100));
      for (final String label in <String>[
        'تجربة تنبيه مواقيت الصلاة',
        'تجربة تنبيه الأذكار',
        'تجربة تنبيه ذكر اليوم',
        'تجربة تنبيه الورد اليومي',
        'تجربة تنبيه آية اليوم',
        'تجربة تنبيه رمضان: الإفطار والإمساك',
        'تجربة تنبيه المناسبات والتحديثات',
      ]) {
        final Finder button = find.text(label);
        expect(button, findsOneWidget, reason: label);
        await tester.ensureVisible(button);
        await tester.pump();
        // المحتوى الغني يحمل من أصول حقيقية، فينتظر بزمن
        // حقيقي لا بزمن اختبار الواجهة الوهمي.
        await tester.runAsync(() async {
          await tester.tap(button);
          await Future<void>.delayed(const Duration(milliseconds: 700));
        });
        await tester.pump();
      }
      expect(
        platform.shownNow
            .map((ScheduledNotificationItem item) => item.id)
            .toList(),
        <int>[900000, 900001, 910001, 900002, 910002, 900003, 900004],
      );
      expect(
        platform.shownNow
            .map(
              (ScheduledNotificationItem item) =>
                  item.toChannelMap()['channel'],
            )
            .toList(),
        <Object?>[
          'hamish_prayer',
          'hamish_adhkar_v2',
          'hamish_adhkar_v2',
          'hamish_wird_v2',
          'hamish_wird_v2',
          'hamish_ramadan',
          'hamish_occasions_v2',
        ],
      );
      expect(tester.takeException(), isNull);
    });
  });
}
