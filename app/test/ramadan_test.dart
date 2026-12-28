/// اختبارات «وضع رمضان»: ظهور تلقائي في الشهر بالتقويم الهجري
/// الحسابي، تفعيل يدوي للتجربة من بطاقة «اليوم»، عدّاد إفطار
/// وإمساك من مواقيت محلية، ورد وختمة على مستودع الورد نفسه،
/// أذكار من الموجود، وتتبع صيام محلي بلا حساب وبلا عقاب.
///
/// التواريخ بمرجع التقويم الحسابي المثبت في calendar_test:
/// ١ رمضان ١٤٤٨ = ٨ فبراير ٢٠٢٧، و٢٨ ديسمبر ٢٠٢٦ = ١٨ رجب
/// ١٤٤٨ ورمضان بعده بـ٤٢ يوماً.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيار مواقيت ثابت: الخرطوم والطريقة المصرية كما يبدأ التطبيق.
const SavedPrayerChoice _khartoum = (
  city: City(
    nameAr: 'الخرطوم',
    countryAr: 'السودان',
    latitude: 15.5007,
    longitude: 32.5599,
    utcOffsetHours: 2,
  ),
  method: CalculationMethod.egyptian,
  asrFactor: 1,
);

/// أذكار وهمية صغيرة بكل الفئات الست لاختبار العرض فقط.
AdhkarRepository _fakeAdhkar() {
  final String json = jsonEncode(<String, Object?>{
    'adhkar': <Map<String, Object?>>[
      for (final (int, String) entry in <(int, String)>[
        (1, 'morning'),
        (2, 'evening'),
        (3, 'afterPrayer'),
        (4, 'sleep'),
        (5, 'istighfar'),
        (6, 'ruqyah'),
      ])
        <String, Object?>{
          'id': entry.$1,
          'category': entry.$2,
          'text': 'ذكر اختبار ${entry.$2}',
          'repeat': 3,
          'source': 'حصن المسلم',
          'grade': '—',
        },
    ],
  });
  return AdhkarRepository(loader: (String path) async => json);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (BuildContext context, Widget? built) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: built!,
          ),
        );
      },
      home: Scaffold(body: ListView(children: <Widget>[child])),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  group('حالة رمضان بالتقويم الحسابي', () {
    test('داخل رمضان يظهر تلقائياً بيومه والعشر الأواخر', () {
      final RamadanStatus day10 = RamadanStatus.of(DateTime(2027, 2, 17, 12));
      expect(day10.isRamadan, isTrue);
      expect(day10.dayOfRamadan, 10);
      expect(day10.ramadanYear, 1448);
      expect(day10.daysLeftInRamadan, 21);
      expect(day10.isLastTenNights, isFalse);
      expect(day10.isActive(manualTrial: false), isTrue);

      // ٢٨ فبراير ٢٠٢٧ = ٢١ رمضان ١٤٤٨ حسابياً.
      final RamadanStatus day21 = RamadanStatus.of(DateTime(2027, 2, 28, 12));
      expect(day21.dayOfRamadan, 21);
      expect(day21.isLastTenNights, isTrue);
      expect(day21.isOddNightOfLastTen, isTrue);
    });

    test('خارج رمضان عدّاد للغرّة والتجربة اليدوية تفعّله', () {
      final RamadanStatus rajab = RamadanStatus.of(DateTime(2026, 12, 28));
      expect(rajab.isRamadan, isFalse);
      expect(rajab.daysUntilRamadan, 42);
      expect(rajab.ramadanYear, 1448);
      expect(rajab.isActive(manualTrial: false), isFalse);
      expect(rajab.isActive(manualTrial: true), isTrue);
      expect(rajab.headlineAr, contains('بعد ٤٢ يوماً'));

      // بعد رمضان ينتقل العدّاد لرمضان السنة التالية.
      final RamadanStatus shawwal = RamadanStatus.of(DateTime(2027, 3, 15));
      expect(shawwal.isRamadan, isFalse);
      expect(shawwal.ramadanYear, 1449);
    });

    test('جزء اليوم وصفحاته تقريباً بلا تجاوز المصحف', () {
      expect(juzForRamadanDay(1), 1);
      expect(juzForRamadanDay(30), 30);
      expect(pagesForJuz(1), (1, 20));
      expect(pagesForJuz(30).$2, kTotalPages);
      for (int juz = 1; juz <= 30; juz++) {
        final (int start, int end) = pagesForJuz(juz);
        expect(start, lessThanOrEqualTo(end), reason: 'جزء $juz');
        expect(end, lessThanOrEqualTo(kTotalPages));
      }
    });
  });

  group('عدّاد الإفطار والإمساك', () {
    PrayerTimes times(DateTime day) => PrayerTimes(
          fajr: DateTime(day.year, day.month, day.day, 4, 40),
          sunrise: DateTime(day.year, day.month, day.day, 6, 5),
          dhuhr: DateTime(day.year, day.month, day.day, 12, 20),
          asr: DateTime(day.year, day.month, day.day, 15, 40),
          maghrib: DateTime(day.year, day.month, day.day, 18, 10),
          isha: DateTime(day.year, day.month, day.day, 19, 30),
        );

    test('قبل الفجر إمساك، وبعده إفطار، وبعد المغرب إمساك الغد', () {
      final DateTime day = DateTime(2027, 2, 17);
      final PrayerTimes today = times(day);
      final PrayerTimes tomorrow = times(day.add(const Duration(days: 1)));

      final RamadanCountdown beforeFajr = nextRamadanCountdown(
        now: DateTime(2027, 2, 17, 3),
        today: today,
        tomorrow: tomorrow,
      );
      expect(beforeFajr.kind, RamadanCountdownKind.imsak);
      expect(beforeFajr.at, today.fajr);

      final RamadanCountdown noon = nextRamadanCountdown(
        now: DateTime(2027, 2, 17, 12),
        today: today,
        tomorrow: tomorrow,
      );
      expect(noon.kind, RamadanCountdownKind.iftar);
      expect(noon.at, today.maghrib);
      expect(formatRemainingAr(noon.remaining(DateTime(2027, 2, 17, 12))),
          '٦ ساعات و١٠ دقائق');

      final RamadanCountdown night = nextRamadanCountdown(
        now: DateTime(2027, 2, 17, 20),
        today: today,
        tomorrow: tomorrow,
      );
      expect(night.kind, RamadanCountdownKind.imsak);
      expect(night.at, tomorrow.fajr);
    });

    test('صياغة المدة والساعة بالعربية', () {
      expect(formatRemainingAr(const Duration(minutes: 45)), '٤٥ دقيقة');
      expect(formatRemainingAr(const Duration(minutes: 1)), 'دقيقة');
      expect(formatRemainingAr(const Duration(hours: 2)), 'ساعتان');
      expect(formatRemainingAr(Duration.zero), 'أقل من دقيقة');
      expect(formatClockAr(DateTime(2027, 2, 17, 18, 5)), '٦:٠٥ مساءً');
      expect(formatClockAr(DateTime(2027, 2, 17, 4, 40)), '٤:٤٠ صباحاً');
    });
  });

  group('تتبع الصيام بلا عقاب', () {
    test('العلامات تدور بهدوء والمسح لا يمس بقية الأيام', () {
      RamadanState state = const RamadanState();
      state = state.withMark(1448, 1, FastMark.fasted);
      state = state.withMark(1448, 2, FastMark.excused);
      expect(state.fastedCount(1448), 1);
      expect(state.excusedCount(1448), 1);
      expect(FastMark.none.next, FastMark.fasted);
      expect(FastMark.fasted.next, FastMark.excused);
      expect(FastMark.excused.next, FastMark.none);

      state = state.withMark(1448, 1, FastMark.none);
      expect(state.markFor(1448, 1), FastMark.none);
      expect(state.markFor(1448, 2), FastMark.excused);
    });

    test('صيام التجربة منفصل عن سجل رمضان الحقيقي', () {
      final RamadanState state =
          const RamadanState().withTrialFasted(DateTime(2026, 12, 28), true);
      expect(state.trialFastedOn(DateTime(2026, 12, 28)), isTrue);
      expect(state.fastedCount(1448), 0);
    });

    test('JSON يذهب ويعود، والمشوّه يعود آمناً', () {
      final RamadanState state = const RamadanState(manualTrial: true)
          .withMark(1448, 3, FastMark.fasted)
          .withMark(1448, 4, FastMark.excused)
          .withTrialFasted(DateTime(2026, 12, 28), true);
      final RamadanState back = RamadanState.fromJson(state.toJson());
      expect(back.manualTrial, isTrue);
      expect(back.markFor(1448, 3), FastMark.fasted);
      expect(back.markFor(1448, 4), FastMark.excused);
      expect(back.trialFastedOn(DateTime(2026, 12, 28)), isTrue);

      final RamadanState tolerant = RamadanState.fromJson(
        <String, Object?>{
          'manualTrial': 'نعم',
          'fastedDays': <String, Object?>{
            '1448': <Object?>[1, 31, 'x'],
            'bad': <Object?>[2],
          },
        },
      );
      expect(tolerant.manualTrial, isFalse);
      expect(tolerant.fastedCount(1448), 1);
    });

    test('المستودع المحلي يحفظ ويقرأ، والمشوّه ينسخ احتياطياً', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      const SharedPreferencesRamadanRepository repository =
          SharedPreferencesRamadanRepository();
      await repository.save(
        const RamadanState(manualTrial: true)
            .withMark(1448, 1, FastMark.fasted),
      );
      final RamadanState loaded = await repository.load();
      expect(loaded.manualTrial, isTrue);
      expect(loaded.markFor(1448, 1), FastMark.fasted);

      SharedPreferences.setMockInitialValues(<String, Object>{
        SharedPreferencesRamadanRepository.storageKey: 'ليس JSON',
      });
      final RamadanState safe = await repository.load();
      expect(safe.manualTrial, isFalse);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(SharedPreferencesRamadanRepository.corruptBackupKey),
        'ليس JSON',
      );
    });
  });

  group('بطاقة اليوم', () {
    testWidgets('خارج رمضان هادئة، والتجربة تفتح الشاشة وتحفظ',
        (WidgetTester tester) async {
      final InMemoryRamadanRepository repository = InMemoryRamadanRepository();
      bool? active;
      await _pump(
        tester,
        RamadanCard(
          clock: () => DateTime(2026, 12, 28, 12),
          repository: repository,
          fixedPrayerChoice: _khartoum,
          onActiveChanged: (bool value) => active = value,
        ),
      );
      expect(find.text('وضع رمضان'), findsOneWidget);
      expect(find.textContaining('بعد ٤٢ يوماً'), findsOneWidget);
      expect(find.textContaining('الإفطار بعد'), findsOneWidget);
      expect(active, isFalse);

      await tester.tap(find.text('جرّب وضع رمضان الآن'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(repository.current.manualTrial, isTrue);
      expect(find.text('وضع رمضان — تجربة يدوية'), findsOneWidget);
      expect(find.textContaining('إفطار اليوم'), findsOneWidget);

      await tester.tap(find.text('رجوع'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('وضع رمضان — تجربة'), findsOneWidget);
      expect(find.text('إيقاف التجربة'), findsOneWidget);
      expect(active, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('في رمضان تظهر تلقائياً بعدّاد وتسجيل صيام',
        (WidgetTester tester) async {
      final InMemoryRamadanRepository repository = InMemoryRamadanRepository();
      bool? active;
      await _pump(
        tester,
        RamadanCard(
          clock: () => DateTime(2027, 2, 17, 12),
          repository: repository,
          fixedPrayerChoice: _khartoum,
          onActiveChanged: (bool value) => active = value,
        ),
      );
      expect(find.text('رمضان مبارك'), findsOneWidget);
      expect(find.textContaining('اليوم ١٠ من رمضان'), findsOneWidget);
      expect(find.textContaining('الإفطار بعد'), findsOneWidget);
      expect(find.textContaining('الخرطوم'), findsOneWidget);
      expect(active, isTrue);

      await tester.tap(find.text('سجّل صيام اليوم'));
      await tester.pump();
      expect(repository.current.markFor(1448, 10), FastMark.fasted);
      expect(find.text('صمت اليوم، تقبل الله'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('شاشة رمضان', () {
    testWidgets('صيام وختمة وورد وأذكار في رمضان', (WidgetTester tester) async {
      final InMemoryRamadanRepository repository = InMemoryRamadanRepository();
      final InMemoryWirdRepository wirdRepository = InMemoryWirdRepository();
      await _pump(
        tester,
        SizedBox(
          height: 844,
          child: RamadanScreen(
            clock: () => DateTime(2027, 2, 17, 12),
            repository: repository,
            wirdRepository: wirdRepository,
            adhkarRepository: _fakeAdhkar(),
            fixedPrayerChoice: _khartoum,
            onBack: () {},
          ),
        ),
      );
      expect(find.text('رمضان مبارك'), findsOneWidget);
      expect(find.textContaining('الإفطار بعد'), findsOneWidget);
      expect(find.text('تتبع الصيام'), findsOneWidget);

      // نقر يوم مضى في الشبكة يعلّمه صائماً.
      final Finder day9 = find.bySemanticsLabel(RegExp('٩ رمضان.*اضغط'));
      await tester.ensureVisible(day9);
      await tester.pump();
      await tester.tap(day9);
      await tester.pump();
      expect(repository.current.markFor(1448, 9), FastMark.fasted);

      // عذر اليوم من الشرائح، بلا لوم في النص.
      await tester.ensureVisible(find.text('أفطرت لعذر'));
      await tester.pump();
      await tester.tap(find.text('أفطرت لعذر'));
      await tester.pump();
      expect(repository.current.markFor(1448, 10), FastMark.excused);
      expect(find.textContaining('بلا عجلة ولا لوم'), findsOneWidget);

      // بدء ختمة رمضان ثم إتمام مقدار اليوم على مستودع الورد نفسه.
      await tester.ensureVisible(find.text('ابدأ ختمة رمضان'));
      await tester.pump();
      await tester.tap(find.text('ابدأ ختمة رمضان'));
      await tester.pump();
      expect(wirdRepository.current.khatma.started, isTrue);
      expect(wirdRepository.current.khatma.totalDays, 21);

      await tester.ensureVisible(find.text('أتممت مقدار اليوم'));
      await tester.pump();
      await tester.tap(find.text('أتممت مقدار اليوم'));
      await tester.pump();
      expect(
        wirdRepository.current.recordFor(DateTime(2027, 2, 17)).khatmaAyahs,
        greaterThan(0),
      );

      // إتمام الورد اليومي.
      await tester.ensureVisible(find.text('أتممت ورد اليوم'));
      await tester.pump();
      await tester.tap(find.text('أتممت ورد اليوم'));
      await tester.pump();
      expect(
        wirdRepository.current.wirdDoneToday(DateTime(2027, 2, 17)),
        wirdRepository.current.daily.goal,
      );

      // أذكار الاستغفار من الموجود بمصدرها.
      await tester.ensureVisible(find.text('أذكار رمضان'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('الاستغفار والتوبة'), findsOneWidget);
      expect(find.text('ذكر اختبار istighfar'), findsOneWidget);
      expect(find.textContaining('حصن المسلم'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('تجاوب ٢٨٠ وخط مكبر ٢٠٠٪ بلا فيض', (WidgetTester tester) async {
      await _pump(
        tester,
        SizedBox(
          height: 800,
          child: RamadanScreen(
            clock: () => DateTime(2027, 2, 28, 12),
            repository: InMemoryRamadanRepository(
              const RamadanState(manualTrial: true),
            ),
            wirdRepository: InMemoryWirdRepository(),
            adhkarRepository: _fakeAdhkar(),
            fixedPrayerChoice: _khartoum,
            onBack: () {},
          ),
        ),
        size: const Size(280, 800),
        textScale: 2,
      );
      expect(find.text('وضع رمضان'), findsWidgets);
      expect(find.textContaining('العشر الأواخر'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
