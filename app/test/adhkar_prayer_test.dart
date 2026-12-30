import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';

Future<String> _readAsset(String path) => File(path).readAsString();

int _minutesOfDay(DateTime time) => time.hour * 60 + time.minute;

void main() {
  group('الأذكار — نصوص القرآن والسنة بترتيب التطبيق', () {
    late List<Dhikr> adhkar;

    setUpAll(() async {
      adhkar = AdhkarRepository.parseAdhkar(
        await _readAsset(AdhkarRepository.assetPath),
      );
    });

    test('العدد الكلي بين 90 و110 وكل فئة ممثلة بأربعة عشر فأكثر', () {
      expect(adhkar.length, inInclusiveRange(90, 110));
      for (final AdhkarCategory category in AdhkarCategory.values) {
        final int count =
            adhkar.where((Dhikr d) => d.category == category).length;
        expect(count, greaterThanOrEqualTo(14), reason: category.nameAr);
      }
    });

    test('كل ذكر نصه ومصدره ودرجته غير فارغة وتكراره صحيح', () {
      const Set<String> grades = <String>{'صحيح', 'حسن', '—'};
      for (final Dhikr dhikr in adhkar) {
        expect(dhikr.text.trim(), isNotEmpty, reason: 'ذكر ${dhikr.id}');
        expect(dhikr.source.trim(), isNotEmpty, reason: 'ذكر ${dhikr.id}');
        expect(grades, contains(dhikr.grade), reason: 'ذكر ${dhikr.id}');
        expect(dhikr.repeat, greaterThanOrEqualTo(1));
        // صدق المحتوى والمصدر: لا مصدر وحيد هو «حصن المسلم»،
        // فكل نص منسوب للقرآن أو كتاب سنة، والقرآني بلا درجة.
        expect(dhikr.source, isNot('حصن المسلم'), reason: 'ذكر ${dhikr.id}');
        expect(
          dhikr.source.startsWith('القرآن الكريم') ||
              dhikr.source.contains('رواه') ||
              dhikr.source.contains('متفق عليه'),
          isTrue,
          reason: 'ذكر ${dhikr.id}: ${dhikr.source}',
        );
        if (dhikr.source.startsWith('القرآن الكريم') &&
            !dhikr.source.contains('رواه') &&
            !dhikr.source.contains('متفق عليه')) {
          expect(dhikr.grade, '—', reason: 'ذكر ${dhikr.id}');
        }
      }
    });

    test('المعرفات فريدة والمستودع يعطي بالفئة', () async {
      expect(adhkar.map((Dhikr d) => d.id).toSet(), hasLength(adhkar.length));
      final AdhkarRepository repository = AdhkarRepository(loader: _readAsset);
      final List<Dhikr> morning =
          await repository.byCategory(AdhkarCategory.morning);
      expect(morning, isNotEmpty);
      expect(
        morning.every((Dhikr d) => d.category == AdhkarCategory.morning),
        isTrue,
      );
      expect(await repository.loadAll(), hasLength(adhkar.length));
    });
  });

  group('المدن', () {
    test('بين 60 و100 مدينة والسودان ممثل والخرطوم موجودة', () async {
      final CitiesRepository repository = CitiesRepository(loader: _readAsset);
      final List<City> cities = await repository.loadAll();
      expect(cities.length, inInclusiveRange(60, 100));
      final List<City> sudan =
          cities.where((City c) => c.countryAr == 'السودان').toList();
      expect(sudan.length, greaterThanOrEqualTo(15));
      final City khartoum =
          cities.firstWhere((City c) => c.nameAr == 'الخرطوم');
      expect(khartoum.latitude, closeTo(15.5007, 0.01));
      expect(khartoum.longitude, closeTo(32.5599, 0.01));
      expect(khartoum.utcOffsetHours, 2);
      expect(await repository.search('كسلا'), hasLength(1));
    });
  });

  group('مواقيت الخرطوم', () {
    // قيم معروفة للخرطوم 2026-12-28 بالطريقة المصرية (المستعملة
    // في السودان): الفجر نحو 4:52 كما في جداول المواقيت المنشورة،
    // والبقية ضمن دقائق منها. الهامش 5 دقائق لاختلاف الجداول.
    final PrayerTimes times = PrayerCalculator.compute(
      date: DateTime(2026, 12, 28),
      latitude: 15.5007,
      longitude: 32.5599,
      utcOffsetHours: 2,
    );

    test('ضمن هامش دقائق معقول من القيم المعروفة', () {
      void near(DateTime actual, int hour, int minute, String name) {
        expect(
          (_minutesOfDay(actual) - (hour * 60 + minute)).abs(),
          lessThanOrEqualTo(5),
          reason: '$name: $actual',
        );
      }

      near(times.fajr, 4, 52, 'الفجر');
      near(times.sunrise, 6, 15, 'الشروق');
      near(times.dhuhr, 11, 51, 'الظهر');
      near(times.asr, 15, 4, 'العصر');
      near(times.maghrib, 17, 27, 'المغرب');
      near(times.isha, 18, 42, 'العشاء');
    });

    test('الترتيب متصاعد طوال اليوم', () {
      final List<DateTime> ordered = times.inOrder;
      for (int i = 1; i < ordered.length; i++) {
        expect(ordered[i].isAfter(ordered[i - 1]), isTrue);
      }
    });
  });

  group('اختلاف الطرق والعصر', () {
    PrayerTimes compute({
      CalculationMethod method = CalculationMethod.egyptian,
      int asrFactor = 1,
    }) {
      return PrayerCalculator.compute(
        date: DateTime(2026, 12, 28),
        latitude: 15.5007,
        longitude: 32.5599,
        utcOffsetHours: 2,
        method: method,
        asrFactor: asrFactor,
      );
    }

    test('زاوية أصغر تعني فجراً متأخراً وعشاء مبكراً', () {
      final PrayerTimes egyptian = compute();
      final PrayerTimes isna = compute(method: CalculationMethod.isna);
      expect(isna.fajr.isAfter(egyptian.fajr), isTrue);
      expect(isna.isha.isBefore(egyptian.isha), isTrue);
      // الشروق والظهر والمغرب لا تتغير بالطريقة.
      expect(isna.sunrise, egyptian.sunrise);
      expect(isna.dhuhr, egyptian.dhuhr);
      expect(isna.maghrib, egyptian.maghrib);
    });

    test('أم القرى: العشاء بعد المغرب بتسعين دقيقة تماماً', () {
      final PrayerTimes ummAlQura =
          compute(method: CalculationMethod.ummAlQura);
      expect(
        ummAlQura.isha.difference(ummAlQura.maghrib),
        const Duration(minutes: 90),
      );
    });

    test('عصر الحنفية (ظل مثلين) متأخر عن عصر الجمهور', () {
      final PrayerTimes standard = compute();
      final PrayerTimes hanafi = compute(asrFactor: 2);
      expect(hanafi.asr.isAfter(standard.asr), isTrue);
      expect(
        hanafi.asr.difference(standard.asr).inMinutes,
        greaterThan(20),
      );
    });

    test('كل الطرق الست مرتبة في يوم صيفي أيضاً', () {
      for (final CalculationMethod method in CalculationMethod.values) {
        final PrayerTimes summer = PrayerCalculator.compute(
          date: DateTime(2026, 6, 21),
          latitude: 15.5007,
          longitude: 32.5599,
          utcOffsetHours: 2,
          method: method,
        );
        final List<DateTime> ordered = summer.inOrder;
        for (int i = 1; i < ordered.length; i++) {
          expect(ordered[i].isAfter(ordered[i - 1]), isTrue,
              reason: method.nameAr);
        }
      }
    });
  });

  group('القبلة', () {
    test('الخرطوم نحو 48.2 درجة شمالاً شرقياً ونحو 1010 كم', () {
      // تنبيه موثق: زاوية 58-59 التي وردت في التكليف لا تصح
      // للخرطوم؛ الحساب على الدائرة العظمى وجداول القبلة
      // المنشورة متفقة على 48.2° من الشمال الحقيقي.
      expect(PrayerCalculator.qiblaBearing(15.5007, 32.5599), closeTo(48.2, 1));
      expect(PrayerCalculator.qiblaDistanceKm(15.5007, 32.5599),
          closeTo(1010, 30));
    });

    test('مدن معروفة الاتجاه: القاهرة وجاكرتا', () {
      expect(
          PrayerCalculator.qiblaBearing(30.0444, 31.2357), closeTo(136.1, 2));
      expect(
          PrayerCalculator.qiblaBearing(-6.2088, 106.8456), closeTo(295.2, 2));
    });
  });
}
