import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/prayer/city.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer/prayer_screen.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';
import 'package:hamish_almushaf/features/prayer/widgets/prayer_clock.dart';
import 'package:hamish_almushaf/features/prayer/widgets/prayer_times_layouts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

class _FakeLocationService implements PreciseLocationService {
  _FakeLocationService(this.result);

  PreciseLocationResult result;
  int requests = 0;
  int settingsOpened = 0;
  // ignore: close_sinks
  final StreamController<HeadingReading> headings =
      StreamController<HeadingReading>.broadcast();

  @override
  Future<PreciseLocationResult> requestPreciseLocation() async {
    requests++;
    return result;
  }

  @override
  Future<bool> openLocationSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Stream<HeadingReading> headingStream({
    double? latitude,
    double? longitude,
  }) =>
      headings.stream;
}

List<PrayerEntry> _entries(DateTime day) {
  PrayerEntry at(String name, int hour, int minute, {bool prayer = true}) {
    return PrayerEntry(
      name: name,
      at: DateTime(day.year, day.month, day.day, hour, minute),
      isPrayer: prayer,
    );
  }

  return <PrayerEntry>[
    at('الفجر', 4, 52),
    at('الشروق', 6, 15, prayer: false),
    at('الظهر', 11, 51),
    at('العصر', 15, 4),
    at('المغرب', 17, 27),
    at('العشاء', 18, 42),
  ];
}

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });
  group('ساعة ١٢ في كل التطبيق', () {
    test('منتصف الليل والظهر وآخر اليوم بنظام ١٢ وفترة مكتوبة', () {
      expect(formatClock12Ar(DateTime(2026, 12, 30, 0, 5)), '١٢:٠٥');
      expect(formatClock12Ar(DateTime(2026, 12, 30, 12, 0)), '١٢:٠٠');
      expect(formatClock12Ar(DateTime(2026, 12, 30, 13, 7)), '١:٠٧');
      expect(formatClock12Ar(DateTime(2026, 12, 30, 18, 30)), '٦:٣٠');
      expect(formatClock12Ar(DateTime(2026, 12, 30, 23, 59)), '١١:٥٩');
      expect(formatClock12ArParts(6, 0), '٦:٠٠');
      expect(hour12Of(0), 12);
      expect(hour12Of(12), 12);
      expect(hour12Of(15), 3);
    });

    test('ساعة الصلاة نفسها بنظام ١٢ لا ٢٤', () {
      final PrayerEntry isha = PrayerEntry(
        name: 'العشاء',
        at: DateTime(2026, 12, 30, 18, 42),
        isPrayer: true,
      );
      expect(isha.clockLabel, '٦:٤٢');
      expect(isha.clockLabel, isNot(contains('18')));
    });
  });

  group('تصاميم الساعة ووضعيات المواقيت', () {
    test('الحفظ بالاسم والافتراضي عند قيمة غريبة', () {
      for (final PrayerClockDesign design in PrayerClockDesign.values) {
        expect(PrayerClockDesign.fromStorage(design.name), design);
      }
      for (final PrayerTimesLayout layout in PrayerTimesLayout.values) {
        expect(PrayerTimesLayout.fromStorage(layout.name), layout);
      }
      expect(
        PrayerClockDesign.fromStorage('غريب'),
        PrayerClockDesign.kiswaDial,
      );
      expect(PrayerTimesLayout.fromStorage(null), PrayerTimesLayout.rows);
      expect(PrayerClockDesign.values, hasLength(6));
      expect(PrayerTimesLayout.values, hasLength(4));
    });

    testWidgets('كل تصميم ساعة يعرض القادمة بوقتها بنظام ١٢',
        (WidgetTester tester) async {
      final DateTime now = DateTime(2026, 12, 30, 16, 20);
      final List<PrayerEntry> entries = _entries(now);
      for (final PrayerClockDesign design in PrayerClockDesign.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PrayerClock(
                  design: design,
                  now: now,
                  next: entries[4],
                  entries: entries,
                  progress: 0.6,
                  animate: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('المغرب'), findsOneWidget, reason: design.nameAr);
        expect(
          find.textContaining('٥:٢٧'),
          findsOneWidget,
          reason: design.nameAr,
        );
        expect(find.textContaining('17:27'), findsNothing);
        expect(tester.takeException(), isNull, reason: design.nameAr);
      }
    });

    testWidgets('البطاقات وخط اليوم يعرضان الكل بأجراس ومشاركة',
        (WidgetTester tester) async {
      final DateTime now = DateTime(2026, 12, 30, 16, 20);
      final List<PrayerEntry> entries = _entries(now);
      final List<String> toggled = <String>[];
      for (final PrayerTimesLayout layout in <PrayerTimesLayout>[
        PrayerTimesLayout.cards,
        PrayerTimesLayout.timeline,
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PrayerTimesView(
                  layout: layout,
                  entries: entries,
                  now: now,
                  nextName: 'المغرب',
                  nextIsToday: true,
                  alertsOn: const <String>{'المغرب'},
                  onToggleAlert: (PrayerEntry e) => toggled.add(e.name),
                  onShare: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 700));
        for (final PrayerEntry entry in entries) {
          expect(find.textContaining(entry.name), findsWidgets);
          expect(find.text(entry.clockLabel), findsWidgets);
        }
        expect(find.textContaining('18:42'), findsNothing);
        expect(tester.takeException(), isNull, reason: layout.nameAr);
      }
    });

    testWidgets('المدار المتحرك: لمس صلاة يعرض تفاصيلها وجرسها يعمل',
        (WidgetTester tester) async {
      final DateTime now = DateTime(2026, 12, 30, 16, 20);
      final List<PrayerEntry> entries = _entries(now);
      final List<String> toggled = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PrayerTimesView(
                layout: PrayerTimesLayout.orbit,
                entries: entries,
                now: now,
                nextName: 'المغرب',
                nextIsToday: true,
                alertsOn: const <String>{'المغرب', 'العشاء'},
                onToggleAlert: (PrayerEntry e) => toggled.add(e.name),
                onShare: (_) {},
              ),
            ),
          ),
        ),
      );
      // دخول متتابع سلس ثم استقرار.
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.textContaining('المدار'), findsWidgets);
      expect(find.text('المغرب · ٥:٢٧'), findsOneWidget);
      await tester.tap(find.text('العشاء').first);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('العشاء · ٦:٤٢'), findsOneWidget);
      final Finder bell = find.byWidgetPredicate(
        (Widget w) =>
            w is Semantics &&
            (w.properties.label ?? '').startsWith('تنبيه العشاء'),
      );
      await tester.ensureVisible(bell);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(bell);
      await tester.pump();
      expect(toggled, contains('العشاء'));
      expect(tester.takeException(), isNull);
    });
  });

  group('بوصلة القبلة الدقيقة والمعايرة', () {
    test('المجال المغناطيسي المضطرب يطلب المعايرة بسبب مكتوب', () {
      const HeadingReading disturbed = HeadingReading(
        degrees: 48,
        accuracy: 3,
        magneticFieldMicroTesla: 120,
      );
      expect(disturbed.magneticDisturbance, isTrue);
      expect(disturbed.needsCalibration, isTrue);
      expect(disturbed.calibrationReasonAr, contains('مضطرب'));
      const HeadingReading calm = HeadingReading(
        degrees: 48,
        accuracy: 3,
        headingAccuracyDegrees: 4,
        magneticFieldMicroTesla: 45,
      );
      expect(calm.needsCalibration, isFalse);
      expect(calm.accuracyLabelAr, contains('عالية'));
      expect(calm.accuracyLabelAr, contains('4'));
    });
  });

  group('شاشة المواقيت: تغيير وحفظ وإذنا القبلة', () {
    Future<_FakeLocationService> pumpScreen(
      WidgetTester tester,
      PreciseLocationResult result, {
      Map<String, Object> prefs = const <String, Object>{},
    }) async {
      SharedPreferences.setMockInitialValues(prefs);
      final _FakeLocationService service = _FakeLocationService(result);
      final CitiesRepository repository = CitiesRepository(
        loader: (_) async =>
            '{"cities":[{"nameAr":"الخرطوم","countryAr":"السودان",'
            '"lat":15.5007,"lng":32.5599,"utcOffset":2}]}',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PrayerScreen(
              citiesRepository: repository,
              locationService: service,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      return service;
    }

    testWidgets('تغيير تصميم الساعة والوضعية يحفظ على الهاتف',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpScreen(
        tester,
        const PreciseLocationResult(status: PreciseLocationStatus.denied),
      );
      // الخيارات في ورقة من الأسفل تفتح بزرها، لا في متن
      // الشاشة.
      expect(find.text('شكل الساعة ووضعية المواقيت'), findsOneWidget);
      expect(find.text('قوس المحراب'), findsNothing);
      await tester.ensureVisible(find.text('شكل الساعة ووضعية المواقيت'));
      await tester.tap(find.text('شكل الساعة ووضعية المواقيت'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('شكل الساعة ووضعية المواقيت'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('قوس المحراب'),
        120,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 40,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('قوس المحراب'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(
        find.text('المدار المتحرك'),
        120,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 40,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('المدار المتحرك'));
      await tester.pump(const Duration(milliseconds: 300));
      final SharedPreferences saved = await SharedPreferences.getInstance();
      expect(saved.getString('hamish_prayer_clock_design'), 'mihrabArch');
      expect(saved.getString('hamish_prayer_times_layout'), 'orbit');
      expect(find.textContaining('بنظام ١٢'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('المحفوظ يعود كما ترك عند فتح الشاشة',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        const PreciseLocationResult(status: PreciseLocationStatus.denied),
        prefs: const <String, Object>{
          'hamish_prayer_clock_design': 'sunPath',
          'hamish_prayer_times_layout': 'cards',
        },
      );
      expect(
        find.textContaining('بتصميم مسار الشمس'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('إذن الموقع من الشاشة: رفض نهائي يفتح الإعدادات',
        (WidgetTester tester) async {
      final _FakeLocationService service = await pumpScreen(
        tester,
        const PreciseLocationResult(
          status: PreciseLocationStatus.deniedForever,
        ),
      );
      expect(service.requests, 0);
      await tester.ensureVisible(find.text('استخدم موقعي الدقيق'));
      await tester.tap(find.text('استخدم موقعي الدقيق'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(service.requests, 1);
      expect(find.text('فتح إعدادات الموقع في هاتفي'), findsOneWidget);
      await tester.ensureVisible(find.text('فتح إعدادات الموقع في هاتفي'));
      await tester.tap(find.text('فتح إعدادات الموقع في هاتفي'));
      await tester.pump();
      expect(service.settingsOpened, 1);
    });

    testWidgets('إذن الموقع من الشاشة: المنح يجعلها موقعي الحالي',
        (WidgetTester tester) async {
      final _FakeLocationService service = await pumpScreen(
        tester,
        const PreciseLocationResult(
          status: PreciseLocationStatus.granted,
          latitude: 15.6,
          longitude: 32.5,
          accuracyMeters: 8,
          isPrecise: true,
        ),
      );
      await tester.ensureVisible(find.text('استخدم موقعي الدقيق'));
      await tester.tap(find.text('استخدم موقعي الدقيق'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(service.requests, 1);
      expect(find.textContaining('موقعي الحالي'), findsWidgets);
      expect(find.text('حدّث موقعي الدقيق'), findsOneWidget);
    });

    testWidgets('معاينات الساعة الست بلا فيض في ارتفاع 108 بالخطوط الحقيقية',
        (WidgetTester tester) async {
      final DateTime now = DateTime(2026, 12, 31, 12, 5);
      final List<PrayerEntry> entries = _entries(now);
      for (final PrayerClockDesign design in PrayerClockDesign.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 112,
                  height: 108,
                  child: Center(
                    child: PrayerClock(
                      design: design,
                      now: now,
                      next: entries[2],
                      entries: entries,
                      progress: 0.5,
                      animate: false,
                      compact: true,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: 'فيض معاينة ${design.nameAr} عند 360×640');
      }
    });
  });
}
