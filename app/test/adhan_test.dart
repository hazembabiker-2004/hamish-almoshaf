/// اختبارات الأذان الصوتي: كتالوج أربعة عشر مؤذناً مختاراً بمصادر
/// وحقوق، وتخطيط الأذان عند الوقت نفسه في كل الحالات،
/// وتنزيل الصوت والتحقق منه، وورقة الاختيار.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/core/notifications/notification_planner.dart';
import 'package:hamish_almushaf/features/prayer/adhan_catalog.dart';
import 'package:hamish_almushaf/features/prayer/adhan_service.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/widgets/adhan_picker_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('كتالوج المؤذنين', () {
    test('أربعة عشر مؤذناً بمعرفات فريدة ومصدر وحقوق لكل صوت', () {
      expect(adhanCatalog, hasLength(14));
      expect(
        adhanCatalog.map((AdhanMuezzin m) => m.id).toSet(),
        hasLength(14),
      );
      for (final AdhanMuezzin muezzin in adhanCatalog) {
        expect(muezzin.nameAr, isNotEmpty, reason: muezzin.id);
        expect(muezzin.placeAr, isNotEmpty, reason: muezzin.id);
        expect(muezzin.recorder, isNotEmpty, reason: muezzin.id);
        expect(muezzin.sourceUrl, startsWith('https://'), reason: muezzin.id);
        expect(muezzin.audioUrl, startsWith('https://'), reason: muezzin.id);
        expect(muezzin.licenseName, isNotEmpty, reason: muezzin.id);
        expect(
          muezzin.licenseUrl,
          startsWith('https://creativecommons.org/'),
          reason: muezzin.id,
        );
        expect(muezzin.sizeBytes, greaterThan(50 * 1024), reason: muezzin.id);
        expect(muezzin.durationSeconds, greaterThan(30), reason: muezzin.id);
        expect(
          muezzin.fileExtension,
          isIn(<String>['mp3', 'ogg', 'oga', 'webm']),
          reason: muezzin.id,
        );
      }
    });

    test('مكة والمدينة والقدس أولاً ثم صيغ متعددة حديثة', () {
      expect(
        adhanCatalog.take(3).map((AdhanMuezzin m) => m.id).toList(),
        <String>[
          'makkah-haram',
          'madinah-prophet-mosque',
          'jerusalem-old-city'
        ],
      );
      expect(
        adhanCatalog.take(3).every(
              (AdhanMuezzin m) => m.groupAr == 'مكة والمدينة والقدس',
            ),
        isTrue,
      );
      final Set<String> formulas =
          adhanCatalog.map((AdhanMuezzin m) => m.formulaAr).toSet();
      expect(
        formulas,
        containsAll(<String>[
          'أذان عام',
          'أذان فجر',
          'أذان جمعة أول',
          'أذان مغرب',
          'أذان مساء',
        ]),
      );
      // القديم والمشوش والقصير حذفوا من القائمة.
      final Set<String> ids =
          adhanCatalog.map((AdhanMuezzin m) => m.id).toSet();
      expect(
        ids.intersection(<String>{
          'sabah-fakhry',
          'patara-fajr',
          'plovdiv',
          'istanbul-pigeons',
          'aishatu',
          'doha-dhuhr',
        }),
        isEmpty,
      );
      expect(ids, contains('aswan-2026'));
    });

    test('أذان مكة أولاً كاملاً بمصدر وحقوق موثقة', () {
      // إعادة فحص 2026-12-31 في ADHAN_SOURCES.md: لا
      // تسجيل مكي أحدث كامل برخصة حرة موثقة، فالأول هو
      // أحدث الموثق الكامل ولا يدعى أنه تسجيل اليوم.
      final AdhanMuezzin makkah = adhanCatalog.first;
      expect(makkah.id, 'makkah-haram');
      expect(makkah.nameAr, 'الحرم المكي');
      expect(makkah.placeAr, contains('مكة المكرمة'));
      expect(makkah.placeAr, contains('المسجد الحرام'));
      // كامل لا مقطع: 3:17 كما في صفحة مصدره.
      expect(makkah.durationSeconds, 197);
      expect(makkah.noteAr, contains('كامل'));
      expect(makkah.recorder, 'Seyfula Islam');
      expect(
        makkah.sourceUrl,
        'https://commons.wikimedia.org/wiki/'
        'File:Adhan,_Great_Mosque_of_Mecca_-_Jan_21,_2013.webm',
      );
      expect(makkah.licenseName, 'CC BY 3.0');
      expect(
        makkah.licenseUrl,
        'https://creativecommons.org/licenses/by/3.0/',
      );
      expect(makkah.groupAr, 'مكة والمدينة والقدس');
    });
  });

  group('تخطيط الأذان', () {
    final DateTime now = DateTime(2026, 12, 30, 3);
    Map<PrayerKind, DateTime> instants(DateTime day) => <PrayerKind, DateTime>{
          PrayerKind.fajr: DateTime(day.year, day.month, day.day, 5, 10),
          PrayerKind.dhuhr: DateTime(day.year, day.month, day.day, 12, 15),
          PrayerKind.asr: DateTime(day.year, day.month, day.day, 15, 30),
          PrayerKind.maghrib: DateTime(day.year, day.month, day.day, 17, 45),
          PrayerKind.isha: DateTime(day.year, day.month, day.day, 19, 5),
        };

    const NotificationSettings adhanOnly = NotificationSettings(
      adhanEnabled: true,
      adhanMuezzinId: 'beautiful-adhan',
      adhanFilePath: '/data/adhan/beautiful-adhan.ogg',
      adhanMuezzinNameAr: 'أذان جميل',
    );

    test('أذان وحده بلا تنبيه صلاة: خمسة منبهات عند الوقت نفسه', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: adhanOnly,
        now: now,
        prayerInstantsForDay: instants,
        cityNameAr: 'الخرطوم',
        horizonDays: 1,
      );
      final List<ScheduledNotificationItem> adhanItems = plan
          .where((ScheduledNotificationItem i) => i.adhanFilePath.isNotEmpty)
          .toList();
      expect(adhanItems, hasLength(5));
      expect(adhanItems.first.triggerAt, DateTime(2026, 12, 30, 5, 10));
      expect(adhanItems.first.title, contains('الفجر'));
      expect(adhanItems.first.snoozeMinutes, 0);
    });

    test('تذكير قبل الصلاة لا يؤذن قبله، والأذان عند الوقت', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: adhanOnly.copyWith(
          prayerEnabled: true,
          prayerReminderMinutesBefore: 10,
        ),
        now: now,
        prayerInstantsForDay: instants,
        horizonDays: 1,
      );
      final List<ScheduledNotificationItem> reminders =
          plan.where((ScheduledNotificationItem i) => i.id < 150000).toList();
      final List<ScheduledNotificationItem> adhanItems = plan
          .where((ScheduledNotificationItem i) => i.adhanFilePath.isNotEmpty)
          .toList();
      expect(reminders, hasLength(5));
      expect(
        reminders
            .every((ScheduledNotificationItem i) => i.adhanFilePath.isEmpty),
        isTrue,
      );
      expect(adhanItems, hasLength(5));
      expect(adhanItems.first.triggerAt, DateTime(2026, 12, 30, 5, 10));
    });

    test('تنبيه عند الوقت يحمل الأذان نفسه بلا منبه مكرر', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: adhanOnly.copyWith(prayerEnabled: true),
        now: now,
        prayerInstantsForDay: instants,
        horizonDays: 1,
      );
      expect(plan, hasLength(5));
      expect(
        plan.every((ScheduledNotificationItem i) => i.adhanFilePath.isNotEmpty),
        isTrue,
      );
    });

    test('أذان مفعّل بلا ملف منزّل لا يجدول شيئاً بصدق', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: const NotificationSettings(
          adhanEnabled: true,
          frequentDhikrEnabled: false,
        ),
        now: now,
        prayerInstantsForDay: instants,
        horizonDays: 1,
      );
      expect(plan, isEmpty);
      expect(
        const NotificationSettings(
          adhanEnabled: true,
          frequentDhikrEnabled: false,
        ).anyEnabled,
        isFalse,
      );
    });

    test('رمضان لا يكرر تنبيه الإمساك والإفطار مع الأذان', () {
      final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
        settings: adhanOnly.copyWith(
          ramadanEnabled: true,
          imsakMinutesBefore: 0,
          iftarMinutesBefore: 0,
        ),
        now: now,
        prayerInstantsForDay: instants,
        ramadanDayForDay: (DateTime day) => 1,
        horizonDays: 1,
      );
      expect(
        plan.where((ScheduledNotificationItem i) =>
            i.category == NotificationCategory.ramadan),
        isEmpty,
      );
      expect(
        plan.where((ScheduledNotificationItem i) => i.adhanFilePath.isNotEmpty),
        hasLength(5),
      );
    });

    test('إعدادات الأذان تحفظ وتعود كما هي', () {
      final NotificationSettings restored =
          NotificationSettings.fromJson(adhanOnly.toJson());
      expect(restored, adhanOnly);
      expect(restored.adhanActive, isTrue);
      expect(restored.isEnabled(NotificationCategory.prayer), isTrue);
    });
  });

  group('تنزيل صوت المؤذن', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('adhan_test');
    });

    tearDown(() async {
      await tempDir.delete(recursive: true);
    });

    AdhanService serviceServing(List<int> bytes, {int status = 200}) {
      return AdhanService(
        supportDirectory: () async => tempDir,
        httpClient: () => _FakeHttpClient(bytes, status),
      );
    }

    test('ينزّل ويتحقق من بصمة الصوت ويحفظ على الهاتف', () async {
      final List<int> bytes = <int>[
        ...'OggS'.codeUnits,
        ...List<int>.filled(80 * 1024, 7),
      ];
      final AdhanService service = serviceServing(bytes);
      final AdhanMuezzin muezzin = adhanCatalog.first;
      final String? path = await service.download(muezzin);
      expect(path, isNotNull);
      expect(File(path!).lengthSync(), bytes.length);
      expect(await service.isDownloaded(muezzin), isTrue);
      // تنزيل ثانٍ لا يحتاج شبكة: الملف على الهاتف.
      expect(await service.download(muezzin), path);
    });

    test('صفحة خطأ لا تمر كأنها أذان', () async {
      final List<int> bytes = <int>[
        ...'<html>not found</html>'.codeUnits,
        ...List<int>.filled(80 * 1024, 32),
      ];
      final AdhanService service = serviceServing(bytes);
      expect(await service.download(adhanCatalog.first), isNull);
      expect(await service.isDownloaded(adhanCatalog.first), isFalse);
    });

    test('فشل الشبكة يعيد null بلا ملف ناقص', () async {
      final AdhanService service = serviceServing(const <int>[], status: 503);
      expect(await service.download(adhanCatalog.first), isNull);
      expect(await service.isDownloaded(adhanCatalog.first), isFalse);
    });
  });

  testWidgets('ورقة المؤذنين تعرض نسبة عربية قصيرة وزر التنزيل',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final Directory tempDir = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('adhan_sheet_test'),
    ))!;
    addTearDown(() => tempDir.delete(recursive: true));
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: AdhanPickerSheet(
              city: const City(
                nameAr: 'الخرطوم',
                countryAr: 'السودان',
                latitude: 15.5,
                longitude: 32.5,
                utcOffsetHours: 2,
              ),
              method: CalculationMethod.egyptian,
              asrFactor: 1,
              service: AdhanService(
                supportDirectory: () async => tempDir,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 800)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('مؤذن الأذان'), findsOneWidget);
    expect(
      find.textContaining('مكة والمدينة والقدس أولاً'),
      findsOneWidget,
    );
    expect(find.text('الحرم المكي'), findsOneWidget);
    // سطر نسبة عربي قصير فقط؛ روابط الحقوق الإنجليزية بقيت
    // في الكتالوج (مختبَرة أعلاه) وخرجت من الورقة.
    expect(find.textContaining('ونشره برخصة حرة'), findsWidgets);
    expect(find.textContaining('CC BY 3.0'), findsNothing);
    expect(find.textContaining('commons.wikimedia.org'), findsNothing);
    expect(find.text('تنزيل واختيار'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

/// عميل HTTP وهمي يعيد بايتات ثابتة بلا شبكة.
final class _FakeHttpClient implements HttpClient {
  _FakeHttpClient(this.bytes, this.status);

  final List<int> bytes;
  final int status;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async =>
      _FakeHttpClientRequest(bytes, status);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeHttpClientRequest implements HttpClientRequest {
  _FakeHttpClientRequest(this.bytes, this.status);

  final List<int> bytes;
  final int status;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async =>
      _FakeHttpClientResponse(bytes, status);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeHttpHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _FakeHttpClientResponse(this.bytes, this.status);

  final List<int> bytes;
  final int status;

  @override
  int get statusCode => status;

  @override
  int get contentLength => bytes.length;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
