/// اختبارات ربط شرائح الدمج: قسم فتح الودجت إلى بابه، جمع
/// بيانات الودجتات السبعة بمفاتيح عقدها، إذن الإشعارات عند
/// التفعيل فقط من واجهة الإعدادات، ومسار أذونات التركيز
/// واحداً واحداً عند أول ضغط على البدء فقط، ونقر بطاقة الورد.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/focus/focus.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart';
import 'package:hamish_almushaf/core/notifications/notifications.dart';
import 'package:hamish_almushaf/features/home/today_cards.dart';
import 'package:hamish_almushaf/features/settings/widgets/focus_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/notifications_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

const String _citiesJson = '''
{"cities":[{"nameAr":"الخرطوم","countryAr":"السودان","lat":15.5007,
"lng":32.5599,"utcOffset":2}]}
''';

const String _adhkarJson = '''
{"adhkar":[
{"id":1,"category":"morning","text":"سبحان الله وبحمده","repeat":100,
"source":"حصن المسلم","grade":"صحيح"},
{"id":2,"category":"evening","text":"أمسينا وأمسى الملك لله","repeat":1,
"source":"حصن المسلم","grade":"صحيح"},
{"id":3,"category":"afterPrayer","text":"أستغفر الله","repeat":3,
"source":"حصن المسلم","grade":"صحيح"},
{"id":4,"category":"sleep","text":"باسمك اللهم أموت وأحيا","repeat":1,
"source":"حصن المسلم","grade":"صحيح"},
{"id":5,"category":"istighfar","text":"أستغفر الله العظيم","repeat":100,
"source":"حصن المسلم","grade":"—"},
{"id":6,"category":"ruqyah","text":"بسم الله أرقيك","repeat":1,
"source":"حصن المسلم","grade":"—"}
]}
''';

CitiesRepository _cities() =>
    CitiesRepository(loader: (String path) async => _citiesJson);

final class _FakeQuran implements QuranRepository {
  Ayah _ayah(int id, int surahId, int ayahNo) => Ayah(
        id: id,
        surahId: surahId,
        ayahNo: ayahNo,
        textUthmani: 'نص آية الاختبار',
        juz: 1,
        hizbQuarter: 1,
        manzil: 1,
        ruku: 1,
        page: 83,
        sajdahType: null,
      );

  @override
  Future<Ayah> ayahById(int ayahId) async => _ayah(ayahId, 4, 29);

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async =>
      _ayah(ayahNo, surahId, ayahNo);

  @override
  Future<Surah> surah(int surahId) async => Surah(
        id: surahId,
        ayahCount: 10,
        startAyahId: 1,
        nameAr: surahId == 4 ? 'النساء' : 'سورة الاختبار',
        nameTranslit: '',
        nameEn: '',
        revelationType: RevelationType.medinan,
        revelationOrder: surahId,
        rukuCount: 1,
      );

  @override
  Future<List<Surah>> surahs() async => <Surah>[await surah(4)];

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async =>
      <Ayah>[_ayah(1, surahId, 1)];

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) async =>
      const <Ayah>[];

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) async => const <Ayah>[];

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) async => const <int>[];

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async =>
      const <SearchHit>[];

  @override
  Future<Map<String, String>> meta() async => const <String, String>{};

  @override
  Future<void> close() async {}
}

final class _FakeUser implements UserRepository {
  @override
  Future<LastPosition?> lastPosition() async => LastPosition(
        ayahId: 500,
        page: 83,
        updatedAt: DateTime.utc(2026, 12, 27),
      );

  @override
  Future<List<Bookmark>> bookmarks() async => const <Bookmark>[];

  @override
  Future<bool> isBookmarked(int ayahId) async => false;

  @override
  Future<bool> toggleBookmark(int ayahId) async => true;

  @override
  Future<void> setBookmarkNote(int ayahId, String? note) async {}

  @override
  Future<void> saveLastPosition({
    required int ayahId,
    int? page,
    DateTime? updatedAt,
  }) async {}

  @override
  Future<void> recordReading({
    required String day,
    required int ayahId,
    required int ayahsRead,
  }) async {}

  @override
  Future<ReadingProgress?> readingProgressFor(String day) async => null;

  @override
  Future<List<ReadingProgress>> allReadingProgress() async =>
      const <ReadingProgress>[];

  @override
  Future<void> setReadingProgress(ReadingProgress progress) async {}

  @override
  Future<void> replaceBookmarks(List<Bookmark> bookmarks) async {}

  @override
  Future<void> clearLastPosition() async {}

  @override
  Future<void> close() async {}
}

final class _FakeNotificationsPlatform implements NotificationsPlatform {
  bool granted = false;
  int permissionRequests = 0;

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
  ) async =>
      ScheduleResult(
        scheduled: items.length,
        exact: items.length,
        inexact: 0,
        skippedPast: 0,
      );

  @override
  Future<int> cancel(List<int> ids) async => ids.length;

  @override
  Future<int> cancelCategory(NotificationCategory category) async => 0;

  @override
  Future<int> cancelAll() async => 0;

  @override
  Future<List<ScheduledNotificationItem>> scheduled() async =>
      const <ScheduledNotificationItem>[];

  @override
  Future<bool> showNow(ScheduledNotificationItem item) async => granted;
}

final class _FakeFocusPlatform implements FocusPlatform {
  final Map<FocusPermission, bool> granted = <FocusPermission, bool>{
    for (final FocusPermission permission in FocusPermission.values)
      permission: permission != FocusPermission.usageAccess,
  };
  int permissionStatusCalls = 0;
  FocusSessionStatus session = FocusSessionStatus.inactive;

  @override
  Future<FocusPermissionStatus> permissionStatus() async {
    permissionStatusCalls++;
    return FocusPermissionStatus(Map<FocusPermission, bool>.of(granted));
  }

  @override
  Future<bool> openPermissionSettings(FocusPermission permission) async {
    granted[permission] = true;
    return true;
  }

  @override
  Future<List<FocusAppInfo>> launchableApps() async => const <FocusAppInfo>[
        FocusAppInfo(
          packageName: 'com.example.social',
          label: 'تطبيق التواصل',
          category: 'social',
          isSystem: false,
          neverBlocked: false,
          neverBlockReason: null,
        ),
        FocusAppInfo(
          packageName: 'com.android.dialer',
          label: 'الهاتف',
          category: 'undefined',
          isSystem: true,
          neverBlocked: true,
          neverBlockReason: 'calls',
        ),
      ];

  @override
  Future<FocusSessionStatus> startSession(FocusStartRequest request) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    session = FocusSessionStatus(
      active: true,
      startedAtMillis: now,
      endsAtMillis: now + request.minutes * 60 * 1000,
      remainingMillis: request.minutes * 60 * 1000,
      blockedPackages: request.blockedPackages,
      doNotDisturbApplied: request.enableDoNotDisturb,
    );
    return session;
  }

  @override
  Future<FocusSessionStatus> stopSession() async {
    session = FocusSessionStatus.inactive;
    return session;
  }

  @override
  Future<FocusSessionStatus> sessionStatus() async => session;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('قسم فتح الودجت يوجه إلى بابه، والمجهول لا يوجه', () {
    expect(AppSection.fromId('prayer')!.doorIndex, 4);
    expect(AppSection.fromId('qibla')!.doorIndex, 4);
    expect(AppSection.fromId('mushaf')!.doorIndex, 1);
    expect(AppSection.fromId('ayah')!.doorIndex, 1);
    expect(AppSection.fromId('adhkar')!.doorIndex, 3);
    expect(AppSection.fromId('reciters')!.doorIndex, 2);
    expect(AppSection.fromId('unknown'), isNull);
    expect(AppSection.fromId(null), isNull);
  });

  test('خدمة الودجتات تجمع المواقيت والورد والذكر والآية والقبلة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Map<String, Object?>? written;
    final DateTime now = DateTime(2026, 12, 28, 10);
    final HomeWidgetDataService service = HomeWidgetDataService(
      citiesRepository: _cities(),
      quranRepository: _FakeQuran(),
      userRepository: _FakeUser(),
      adhkarRepository:
          AdhkarRepository(loader: (String path) async => _adhkarJson),
      wirdRepository: InMemoryWirdRepository(
        WirdState(
          days: <String, WirdDayRecord>{
            wirdDayKey(now): const WirdDayRecord(wirdAyahs: 20),
          },
        ),
      ),
      clock: () => now,
      writer: (Map<String, Object?> values) async {
        written = values;
        return 6;
      },
    );
    expect(await service.refresh(), 6);
    final Map<String, Object?> values = written!;
    expect(values['prayer_city'], 'الخرطوم');
    expect(values['prayer_next_name'], isNotEmpty);
    expect(values['prayer_next_time'], isNotEmpty);
    expect(values['prayer_fajr'], isNotEmpty);
    expect(values['prayer_isha'], isNotEmpty);
    expect(values['wird_presence_label'], contains('٢٨'));
    expect(values['wird_done_today'], isTrue);
    expect(values['wird_last_position_label'], contains('النساء'));
    expect(values['dhikr_text'], isNotEmpty);
    expect(values['dhikr_period_label'], 'صباحاً');
    expect(values['ayah_text'], isNotEmpty);
    expect(values['ayah_ref_label'], contains('الآية'));
    expect(values['qibla_degrees_label'], contains('القبلة'));
    expect(values['qibla_city'], 'الخرطوم');
    expect(values['recitation_surah_label'], contains('النساء'));
    // لا تاريخ هجري مخترع بلا حاسبة هجرية في التطبيق.
    expect(values.containsKey('qibla_hijri_label'), isFalse);
  });

  testWidgets('بطاقة ورد اليوم تفتح الورد عند النقر', (tester) async {
    int taps = 0;
    await pumpScreen(
      tester,
      SingleChildScrollView(child: WirdCard(onTap: () => taps++)),
    );
    await tester.tap(find.text('افتح الورد والختمة والحفظ'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('إذن الإشعارات يطلب عند التفعيل فقط من الإعدادات',
      (tester) async {
    final _FakeNotificationsPlatform platform = _FakeNotificationsPlatform();
    await pumpScreen(
      tester,
      SingleChildScrollView(
        child: NotificationsSection(
          service: NotificationsService(platform: platform),
          citiesRepository: _cities(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(platform.permissionRequests, 0);
    expect(find.text('مواقيت الصلاة'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(platform.permissionRequests, 1);
    expect(find.text('التذكير قبل الصلاة'), findsOneWidget);

    // تغيير دقائق التذكير ليس تفعيلاً فلا يعاد طلب الإذن.
    platform.granted = false;
    await tester.tap(find.text('قبل ٥ دقيقة'));
    await tester.pumpAndSettle();
    expect(platform.permissionRequests, 1);

    // الإغلاق أيضاً لا يطلب إذناً.
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(platform.permissionRequests, 1);
  });

  testWidgets('أذونات التركيز عند أول ضغط فقط واحداً واحداً ثم يبدأ',
      (tester) async {
    final _FakeFocusPlatform platform = _FakeFocusPlatform();
    await pumpScreen(
      tester,
      SingleChildScrollView(
        child: FocusSection(controller: FocusController(platform)),
      ),
      size: const Size(390, 1400),
    );
    await tester.pumpAndSettle();
    // فتح الإعدادات وقراءة التطبيقات لا يطلبان إذناً ولا يفحصانه.
    expect(platform.permissionStatusCalls, 0);
    expect(find.text('تطبيق التواصل'), findsOneWidget);
    expect(find.text('المكالمات لا تحظر أبداً'), findsOneWidget);

    // رقائق المدد كلها من FocusDurations ونص الالتزام قبل البدء.
    for (final String label in <String>[
      '٥ دقائق',
      '١٥ دقيقة',
      'ساعة',
      'ساعتان',
      '٨ ساعات',
    ]) {
      expect(find.text(label), findsOneWidget,
          reason: 'رقيقة مدة الحجب «$label» غائبة');
    }
    expect(find.textContaining('التزامك: بمجرد أن تبدأ'), findsOneWidget);
    expect(find.textContaining('لا يوجد زر إنهاء مبكر'), findsOneWidget);

    await tester.ensureVisible(find.text('تطبيق التواصل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تطبيق التواصل'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('ابدأ التركيز ٣٠ دقيقة'));
    await tester.tap(find.text('ابدأ التركيز ٣٠ دقيقة'));
    await tester.pumpAndSettle();
    // خطوة إذن واحدة بشرحها، ولا جلسة بعد.
    expect(find.textContaining('إذن معرفة التطبيق المفتوح'), findsOneWidget);
    expect(platform.session.active, isFalse);

    await tester.ensureVisible(find.text('فتح صفحة الإذن في الإعدادات'));
    await tester.tap(find.text('فتح صفحة الإذن في الإعدادات'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('أكملت، تحقق وابدأ'));
    await tester.tap(find.text('أكملت، تحقق وابدأ'));
    await tester.pumpAndSettle();
    expect(platform.session.active, isTrue);
    // لا زر إنهاء مبكر: الحجب يستمر حتى ينتهي وقته وحده.
    expect(find.text('إنهاء التركيز الآن'), findsNothing);
    expect(
      find.textContaining('الحجب مستمر حتى ينتهي وقته وحده'),
      findsOneWidget,
    );
    expect(platform.session.active, isTrue);
  });
}
