import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/prayer/city.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_choice.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService implements PreciseLocationService {
  _FakeLocationService(this.result);

  PreciseLocationResult result;
  int requests = 0;
  // ignore: close_sinks
  final StreamController<double> headings =
      StreamController<double>.broadcast();

  @override
  Future<PreciseLocationResult> requestPreciseLocation() async {
    requests++;
    return result;
  }

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Stream<double> headingStream({double? latitude, double? longitude}) =>
      headings.stream;
}

const City _khartoum = City(
  nameAr: 'الخرطوم',
  countryAr: 'السودان',
  latitude: 15.5007,
  longitude: 32.5599,
  utcOffsetHours: 2,
);

void main() {
  group('حساب اتجاه البوصلة', () {
    test('أقصر فرق زاوي يعبر الشمال بلا دورة كاملة', () {
      expect(shortestAngleDelta(350, 10), 20);
      expect(shortestAngleDelta(10, 350), -20);
      expect(shortestAngleDelta(0, 180), 180);
    });

    test('التنعيم يقترب على أقصر طريق ولا يرتد', () {
      final double next = smoothHeading(358, 4, factor: 0.5);
      expect(next, closeTo(1, 0.001));
      expect(smoothHeading(90, 90), 90);
    });

    test('الاستقبال ضمن السماحية فقط', () {
      expect(
        isFacingQibla(headingDegrees: 48, qiblaDegrees: 50),
        isTrue,
      );
      expect(
        isFacingQibla(headingDegrees: 40, qiblaDegrees: 50),
        isFalse,
      );
      expect(
        isFacingQibla(headingDegrees: 359, qiblaDegrees: 1),
        isTrue,
      );
    });

    test('سهم الكعبة يصعد لأعلى الشاشة عند الاستقبال', () {
      expect(
        qiblaOnScreenDegrees(qiblaDegrees: 48, headingDegrees: 48),
        0,
      );
      expect(qiblaOnScreenDegrees(qiblaDegrees: 48), 48);
    });
  });

  group('الموقع الدقيق', () {
    test('القراءة الصالحة تصير مدينة موقعي الحالي بتوقيت الهاتف', () {
      const PreciseLocationResult result = PreciseLocationResult(
        status: PreciseLocationStatus.granted,
        latitude: 15.6,
        longitude: 32.5,
        accuracyMeters: 8,
        isPrecise: true,
      );
      final City? city = result.toCity();
      expect(city?.nameAr, 'موقعي الحالي');
      expect(city?.latitude, 15.6);
    });

    test('الرفض لا يصنع مدينة والبديل اليدوي يبقى', () {
      const PreciseLocationResult result = PreciseLocationResult(
        status: PreciseLocationStatus.denied,
      );
      expect(result.hasFix, isFalse);
      expect(result.toCity(), isNull);
    });

    test('الاختيار المحفوظ يقدم الموقع الدقيق على المدينة', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PrayerChoiceKeys.city: 'الخرطوم|السودان',
        PrayerChoiceKeys.preciseLatitude: 21.4225,
        PrayerChoiceKeys.preciseLongitude: 39.8262,
      });
      final CitiesRepository repository = CitiesRepository(
        loader: (_) async =>
            '{"cities":[{"nameAr":"الخرطوم","countryAr":"السودان",'
            '"lat":15.5007,"lng":32.5599,"utcOffset":2}]}',
      );
      final SavedPrayerChoice? choice = await loadSavedPrayerChoice(repository);
      expect(choice?.city.nameAr, 'موقعي الحالي');
      expect(choice?.city.latitude, 21.4225);
    });
  });

  group('ورقة القبلة', () {
    Future<_FakeLocationService> pumpSheet(
      WidgetTester tester,
      PreciseLocationResult result,
    ) async {
      final _FakeLocationService service = _FakeLocationService(result);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showQiblaSheet(
                  context,
                  city: _khartoum,
                  usingPreciseLocation: false,
                  locationService: service,
                  onPreciseLocation: (_, __) async {},
                ),
                child: const Text('افتح'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('افتح'));
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('تظهر من الأسفل ولا تطلب الإذن عند فتحها', (tester) async {
      final _FakeLocationService service = await pumpSheet(
        tester,
        const PreciseLocationResult(status: PreciseLocationStatus.denied),
      );
      expect(find.byType(QiblaCompass), findsOneWidget);
      expect(find.text('استخدم موقعي الدقيق'), findsOneWidget);
      expect(find.text('اختر مدينة يدوياً بدلاً من الموقع'), findsOneWidget);
      expect(service.requests, 0);
    });

    testWidgets('الرفض يبقي البديل اليدوي مكتوباً', (tester) async {
      final _FakeLocationService service = await pumpSheet(
        tester,
        const PreciseLocationResult(status: PreciseLocationStatus.denied),
      );
      await tester.ensureVisible(find.text('استخدم موقعي الدقيق'));
      await tester.tap(find.text('استخدم موقعي الدقيق'));
      await tester.pumpAndSettle();
      expect(service.requests, 1);
      expect(find.textContaining('اختر مدينتك يدوياً'), findsWidgets);
    });

    testWidgets('المنح يحدّث الورقة إلى موقعي الحالي', (tester) async {
      await pumpSheet(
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
      await tester.pumpAndSettle();
      expect(find.textContaining('موقعك الحالي'), findsWidgets);
      expect(find.text('حدّث موقعي الدقيق'), findsOneWidget);
    });
  });
}
