import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/prayer/city.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_calculator.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer_choice.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';
import 'package:hamish_almushaf/features/prayer/widgets/kaaba_3d.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocationService implements PreciseLocationService {
  _FakeLocationService(this.result);

  PreciseLocationResult result;
  int requests = 0;
  // ignore: close_sinks
  final StreamController<HeadingReading> headings =
      StreamController<HeadingReading>.broadcast();

  @override
  Future<PreciseLocationResult> requestPreciseLocation() async {
    requests++;
    return result;
  }

  @override
  Future<bool> openLocationSettings() async => true;

  @override
  Stream<HeadingReading> headingStream({
    double? latitude,
    double? longitude,
  }) =>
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

  group('حساب القبلة لمدن معروفة', () {
    test('درجات ومسافات صحيحة من الشمال الحقيقي', () {
      // الخرطوم شمال شرقي، والقاهرة جنوب شرقي، ولندن جنوب
      // شرقي، وجاكرتا شمال غربي، ونيويورك شمال شرقي.
      expect(
          PrayerCalculator.qiblaBearing(15.5007, 32.5599), closeTo(48.2, 0.3));
      expect(
          PrayerCalculator.qiblaBearing(30.0444, 31.2357), closeTo(136.1, 0.3));
      expect(
          PrayerCalculator.qiblaBearing(51.5074, -0.1278), closeTo(119.0, 0.3));
      expect(PrayerCalculator.qiblaBearing(-6.2088, 106.8456),
          closeTo(295.2, 0.3));
      expect(
          PrayerCalculator.qiblaBearing(40.7128, -74.0060), closeTo(58.5, 0.3));
      expect(PrayerCalculator.qiblaDistanceKm(15.5007, 32.5599),
          closeTo(1010, 15));
      expect(PrayerCalculator.qiblaDistanceKm(51.5074, -0.1278),
          closeTo(4794, 25));
    });

    test('عند الكعبة نفسها المسافة صفر تقريباً', () {
      expect(
        PrayerCalculator.qiblaDistanceKm(
          PrayerCalculator.kaabaLatitude,
          PrayerCalculator.kaabaLongitude,
        ),
        closeTo(0, 0.01),
      );
    });
  });

  group('اتجاه الهاتف مسطحاً وقائماً', () {
    test('مسطح نحو الشمال والشرق', () {
      // مصفوفة الوحدة: أعلى الشاشة شمالاً.
      expect(
        headingFromRotationMatrix(
          <double>[1, 0, 0, 0, 1, 0, 0, 0, 1],
        ),
        closeTo(0, 0.001),
      );
      // أعلى الشاشة شرقاً ويمينها جنوباً.
      expect(
        headingFromRotationMatrix(
          <double>[0, 1, 0, -1, 0, 0, 0, 0, 1],
        ),
        closeTo(90, 0.001),
      );
    });

    test('قائم في اليد نحو الشمال والشرق لا ينهار', () {
      // الأعلى إلى السماء وظهر الهاتف شمالاً: سمت الأعلى
      // وحده صفر الإسقاط، والظهر هو الذي يحدد.
      expect(
        headingFromRotationMatrix(
          <double>[1, 0, 0, 0, 0, -1, 0, 1, 0],
        ),
        closeTo(0, 0.001),
      );
      // قائم وظهره شرقاً.
      expect(
        headingFromRotationMatrix(
          <double>[0, 0, -1, -1, 0, 0, 0, 1, 0],
        ),
        closeTo(90, 0.001),
      );
    });

    test('تخلفية الاستقبال تمنع الوميض', () {
      expect(
        alignedWithHysteresis(
          wasAligned: false,
          headingDegrees: 44,
          qiblaDegrees: 48,
        ),
        isFalse,
      );
      expect(
        alignedWithHysteresis(
          wasAligned: true,
          headingDegrees: 44,
          qiblaDegrees: 48,
        ),
        isTrue,
      );
      expect(
        alignedWithHysteresis(
          wasAligned: true,
          headingDegrees: 42,
          qiblaDegrees: 48,
        ),
        isFalse,
      );
      expect(
        qiblaRelativeDegrees(headingDegrees: 350, qiblaDegrees: 10),
        20,
      );
      expect(
        qiblaRelativeDegrees(headingDegrees: 10, qiblaDegrees: 350),
        -20,
      );
    });

    test('دقة الحساس المنخفضة تطلب المعايرة', () {
      expect(const HeadingReading(degrees: 10, accuracy: 1).needsCalibration,
          isTrue);
      expect(const HeadingReading(degrees: 10, accuracy: 0).needsCalibration,
          isTrue);
      expect(const HeadingReading(degrees: 10, accuracy: 3).needsCalibration,
          isFalse);
      expect(const HeadingReading(degrees: 10).needsCalibration, isFalse);
    });
  });

  group('الكعبة ثلاثية الأبعاد', () {
    List<String> names(double yaw) =>
        kaabaFaces(yaw).map((KaabaFace f) => f.name).toList();

    test('عند الاستقبال وجه الباب والسطح فقط', () {
      expect(names(0), containsAll(<String>['front', 'top']));
      expect(names(0), isNot(contains('right')));
      expect(names(0), isNot(contains('left')));
      expect(names(0), isNot(contains('back')));
    });

    test('القبلة يميناً يظهر الجانب الأيمن ويساراً الأيسر', () {
      expect(names(40), containsAll(<String>['front', 'right', 'top']));
      expect(names(-40), containsAll(<String>['front', 'left', 'top']));
    });

    test('القبلة خلف المستخدم يظهر ظهر الكعبة لا بابها', () {
      expect(names(180), contains('back'));
      expect(names(180), isNot(contains('front')));
    });

    test('ميل الهاتف يغير نظر الكعبة: مسطحاً سطح أوسع', () {
      double topSpan(double elevation) {
        final KaabaFace top = kaabaFaces(0, elevationRadians: elevation)
            .firstWhere((KaabaFace f) => f.name == 'top');
        final List<double> ys = top.points.map((Offset o) => o.dy).toList()
          ..sort();
        return ys.last - ys.first;
      }

      // هاتف مسطح: نظر من أعلى فالسطح ممتد؛ قائم: أضيق.
      expect(topSpan(0.58), greaterThan(topSpan(0.12)));
    });

    testWidgets('الكعبة تتفاعل مع القراءة ولو كتمت نبضة الرسم',
        (WidgetTester tester) async {
      Widget compass(double heading) => MaterialApp(
            home: TickerMode(
              enabled: false,
              child: Scaffold(
                body: QiblaCompass(
                  degrees: 48,
                  headingDegrees: heading,
                  tiltDegrees: 80,
                  size: 240,
                ),
              ),
            ),
          );
      await tester.pumpWidget(compass(0));
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('تستقبل القبلة الآن')), findsNothing);
      // دوران الهاتف إلى القبلة: بلا نبضة رسم حية يجب أن
      // تلحق الكعبة القراءة مباشرة لا أن تتجمد.
      await tester.pumpWidget(compass(48));
      await tester.pump();
      expect(
          find.bySemanticsLabel(RegExp('تستقبل القبلة الآن')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('الوجوه مرتبة من الأبعد إلى الأقرب وإضاءتها محدودة', () {
      final List<KaabaFace> faces = kaabaFaces(35);
      for (var i = 1; i < faces.length; i++) {
        expect(faces[i].depth, greaterThanOrEqualTo(faces[i - 1].depth));
      }
      for (final KaabaFace face in faces) {
        expect(face.shade, inInclusiveRange(0, 1));
        expect(face.points, hasLength(4));
      }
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

    testWidgets('الحساس الحي يعرض الباقي وطلب المعايرة عند لزومها',
        (tester) async {
      final _FakeLocationService service = await pumpSheet(
        tester,
        const PreciseLocationResult(status: PreciseLocationStatus.denied),
      );
      // قبلة الخرطوم نحو 48 درجة؛ وجه الهاتف عند 18 فيبقى
      // 30 درجة يميناً، والدقة منخفضة فتطلب المعايرة.
      service.headings.add(const HeadingReading(degrees: 18, accuracy: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('باقي 30 درجة يميناً'), findsOneWidget);
      expect(find.textContaining('يحتاج معايرة'), findsOneWidget);
      service.headings.add(const HeadingReading(degrees: 48, accuracy: 3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.textContaining('أنت تستقبل القبلة الآن'),
        findsOneWidget,
      );
      expect(find.textContaining('يحتاج معايرة'), findsNothing);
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
