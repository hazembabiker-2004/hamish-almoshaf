/// اختبارات بذور الحساب الأصلي للودجتات: إحداثيات المدينة
/// المحفوظة وطريقة الحساب وعامل العصر، ودورة آيات اليوم
/// كاملة، وبذرة الورد والحضور، حتى يعيد الأصلي حساب
/// الودجتات وحده بلا فتح التطبيق (HamishWidgetNativeData).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _citiesJson = '''
{"cities":[{"nameAr":"الخرطوم","countryAr":"السودان","lat":15.5007,
"lng":32.5599,"utcOffset":2}]}
''';

const String _adhkarJson = '''
{"adhkar":[
{"id":1,"category":"morning","text":"سبحان الله وبحمده","repeat":100,
"source":"حصن المسلم","grade":"صحيح"},
{"id":2,"category":"evening","text":"أمسينا وأمسى الملك لله","repeat":1,
"source":"حصن المسلم","grade":"صحيح"}
]}
''';

final class _FakeQuran implements QuranRepository {
  Ayah _ayah(int surahId, int ayahNo) => Ayah(
        id: ayahNo,
        surahId: surahId,
        ayahNo: ayahNo,
        textUthmani: 'نص $surahId:$ayahNo',
        juz: 1,
        hizbQuarter: 1,
        manzil: 1,
        ruku: 1,
        page: 1,
        sajdahType: null,
      );

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async =>
      _ayah(surahId, ayahNo);

  @override
  Future<Surah> surah(int surahId) async => Surah(
        id: surahId,
        ayahCount: 10,
        startAyahId: 1,
        nameAr: 'سورة $surahId',
        nameTranslit: '',
        nameEn: '',
        revelationType: RevelationType.medinan,
        revelationOrder: surahId,
        rukuCount: 1,
      );

  @override
  Future<Ayah> ayahById(int ayahId) async => _ayah(1, ayahId);

  @override
  Future<List<Surah>> surahs() async => const <Surah>[];

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async => const <Ayah>[];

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
  Future<LastPosition?> lastPosition() async => null;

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('بذور الحساب الأصلي تكتب كاملة مع بيانات العرض', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Map<String, Object?>? written;
    final DateTime now = DateTime(2026, 12, 29, 10);
    final HomeWidgetDataService service = HomeWidgetDataService(
      citiesRepository:
          CitiesRepository(loader: (String path) async => _citiesJson),
      quranRepository: _FakeQuran(),
      userRepository: _FakeUser(),
      adhkarRepository:
          AdhkarRepository(loader: (String path) async => _adhkarJson),
      wirdRepository: InMemoryWirdRepository(
        WirdState(
          days: <String, WirdDayRecord>{
            // حضور داخل نافذة ٢٨ يوماً وآخر خارجها لا يكتب.
            wirdDayKey(now): const WirdDayRecord(wirdAyahs: 7),
            wirdDayKey(now.subtract(const Duration(days: 3))):
                const WirdDayRecord(wirdAyahs: 20),
            wirdDayKey(now.subtract(const Duration(days: 40))):
                const WirdDayRecord(wirdAyahs: 20),
          },
        ),
      ),
      clock: () => now,
      writer: (Map<String, Object?> values) async {
        written = values;
        return 7;
      },
    );
    expect(await service.refresh(), 7);
    final Map<String, Object?> values = written!;

    // بذرة المدينة: إحداثيات الخرطوم × مليون وفارقها
    // والمصرية ومثل العصر، افتراض شاشة المواقيت نفسه.
    expect(values['widget_city_name'], 'الخرطوم');
    expect(values['widget_latitude_e6'], 15500700);
    expect(values['widget_longitude_e6'], 32559900);
    expect(values['widget_utc_offset_minutes'], 120);
    expect(values['widget_method'], 'egyptian');
    expect(values['widget_asr_factor'], 1);
    expect(values['prayer_next_at_epoch_millis'], isA<int>());

    // دورة آيات اليوم كاملة بمواضعها، وآية اليوم منها.
    expect(values['ayah_rotation_count'], ayahOfDayRefs.length);
    for (int index = 0; index < ayahOfDayRefs.length; index++) {
      final (int surahId, int ayahNo) = ayahOfDayRefs[index];
      expect(values['ayah_rotation_${index}_text'], 'نص $surahId:$ayahNo');
      expect(values['ayah_rotation_${index}_ref'], contains('الآية'));
    }
    final (int todaySurah, int todayAyah) = ayahOfDayRef(now);
    expect(values['ayah_text'], 'نص $todaySurah:$todayAyah');

    // بذرة الورد: هدف افتراضي ٢٠ آية وإنجاز اليوم ٧
    // وحضور يومين داخل النافذة فقط.
    expect(values['wird_goal_count'], 20);
    expect(values['wird_unit_label'], 'آية');
    expect(values['wird_done_count'], 7);
    expect(values['wird_state_day_key'], wirdDayKey(now));
    expect(
      values['wird_presence_day_keys'],
      '${wirdDayKey(now.subtract(const Duration(days: 3)))},'
      '${wirdDayKey(now)}',
    );
  });

  test('دورة آية اليوم ثابتة في اليوم وتدور بالأيام', () {
    expect(
      ayahOfDayRef(DateTime(2026, 12, 29, 1)),
      ayahOfDayRef(DateTime(2026, 12, 29, 23)),
    );
    expect(
      ayahOfDayRef(DateTime(2026, 12, 30)),
      isNot(ayahOfDayRef(DateTime(2026, 12, 29))),
    );
  });
}
