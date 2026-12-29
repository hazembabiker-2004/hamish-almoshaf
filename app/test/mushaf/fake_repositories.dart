/// مستودعات وهمية لاختبارات شاشة المصحف والمصادر، على عقد
/// TANZIL_SLICE.md §9 نفسه. بياناتها صغيرة: الفاتحة والإخلاص
/// بنصهما العثماني، ونص بحث بلا تشكيل للآيات المعروضة.
library;

import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';

Surah fakeSurah({
  required int id,
  required String nameAr,
  required int ayahCount,
  required int startAyahId,
  RevelationType revelationType = RevelationType.meccan,
}) {
  return Surah(
    id: id,
    ayahCount: ayahCount,
    startAyahId: startAyahId,
    nameAr: nameAr,
    nameTranslit: '',
    nameEn: '',
    revelationType: revelationType,
    revelationOrder: id,
    rukuCount: 1,
  );
}

Ayah fakeAyah({
  required int id,
  required int surahId,
  required int ayahNo,
  required String textUthmani,
  int page = 1,
  int juz = 1,
  SajdahType? sajdahType,
}) {
  return Ayah(
    id: id,
    surahId: surahId,
    ayahNo: ayahNo,
    textUthmani: textUthmani,
    juz: juz,
    hizbQuarter: 1,
    manzil: 1,
    ruku: 1,
    page: page,
    sajdahType: sajdahType,
  );
}

class FakeQuranRepository implements QuranRepository {
  FakeQuranRepository({this.failSurahsTimes = 0});

  int failSurahsTimes;

  static const String basmala = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ';

  final List<Surah> _surahs = [
    fakeSurah(id: 1, nameAr: 'الفاتحة', ayahCount: 7, startAyahId: 1),
    fakeSurah(
      id: 2,
      nameAr: 'البقرة',
      ayahCount: 286,
      startAyahId: 8,
      revelationType: RevelationType.medinan,
    ),
    fakeSurah(id: 112, nameAr: 'الإخلاص', ayahCount: 4, startAyahId: 6222),
  ];

  final Map<int, List<Ayah>> _ayahs = {
    1: [
      fakeAyah(id: 1, surahId: 1, ayahNo: 1, textUthmani: basmala),
      fakeAyah(
        id: 2,
        surahId: 1,
        ayahNo: 2,
        textUthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ',
      ),
      fakeAyah(
        id: 5,
        surahId: 1,
        ayahNo: 5,
        textUthmani: 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
      ),
    ],
    2: [
      fakeAyah(
        id: 8,
        surahId: 2,
        ayahNo: 1,
        textUthmani: '$basmala الٓمٓ',
        page: 2,
      ),
    ],
    112: [
      fakeAyah(
        id: 6222,
        surahId: 112,
        ayahNo: 1,
        textUthmani: '$basmala قُلْ هُوَ ٱللَّهُ أَحَدٌ',
        page: 604,
        juz: 30,
      ),
    ],
  };

  /// نص بحث بلا تشكيل بمعرف الآية، كما يفعل المستودع الحقيقي داخلياً.
  final Map<int, String> _searchText = {
    2: 'الحمد لله رب العالمين',
    5: 'اياك نعبد واياك نستعين',
    6222: 'بسم الله الرحمن الرحيم قل هو الله احد',
  };

  @override
  Future<List<Surah>> surahs() async {
    if (failSurahsTimes > 0) {
      failSurahsTimes--;
      throw StateError('fake failure');
    }
    return _surahs;
  }

  @override
  Future<Surah> surah(int surahId) async =>
      _surahs.firstWhere((item) => item.id == surahId);

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async =>
      _ayahs[surahId] ?? const [];

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) async {
    if (kind != DivisionKind.page) {
      return const [];
    }
    final List<Ayah> page = <Ayah>[
      for (final List<Ayah> list in _ayahs.values)
        for (final Ayah ayah in list)
          if (ayah.page == index) ayah,
    ]..sort((Ayah a, Ayah b) => a.id.compareTo(b.id));
    return page;
  }

  @override
  Future<Ayah> ayahById(int ayahId) async {
    for (final list in _ayahs.values) {
      for (final ayah in list) {
        if (ayah.id == ayahId) return ayah;
      }
    }
    throw RangeError.value(ayahId);
  }

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async {
    return _ayahs[surahId]!.firstWhere((item) => item.ayahNo == ayahNo);
  }

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) async => const [];

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) async {
    if (kind != DivisionKind.page) {
      return const [];
    }
    // بدايات صفحات عينة متناثرة على عقد الحقيقية: 604
    // بداية متزايدة، مثبتة عند صفحات الآيات المعروفة
    // (الفاتحة 1، البقرة 2، الإخلاص 604) ومتدرجة بينها.
    return List<int>.generate(604, (int i) {
      final int page = i + 1;
      if (page == 1) {
        return 1;
      }
      if (page == 604) {
        return 6222;
      }
      return 8 + ((page - 2) * (6222 - 8) ~/ 602);
    });
  }

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async {
    final hits = <SearchHit>[];
    for (final entry in _searchText.entries) {
      final start = entry.value.indexOf(query.trim());
      if (start >= 0) {
        hits.add(
          SearchHit(
            ayah: await ayahById(entry.key),
            matchStart: start,
            matchEnd: start + query.trim().length,
          ),
        );
      }
    }
    return hits.take(limit).toList();
  }

  @override
  Future<void> close() async {}

  @override
  Future<Map<String, String>> meta() async => const {
        'attribution_ar': 'نص القرآن الكريم: مشروع Tanzil — النص العثماني، '
            'الإصدار 1.1، منسوخ حرفياً دون أي تغيير. '
            'المصدر: https://tanzil.net — الترخيص: '
            'Creative Commons Attribution 3.0.',
        'source': 'Tanzil Project',
        'source_url': 'https://tanzil.net',
        'text_version': 'Uthmani 1.1; Simple Clean 1.1 (search only)',
        'metadata_version': '1.0',
        'license': 'Creative Commons Attribution 3.0',
        'metadata_license': 'cc-by (version not stated in quran-data.xml 1.0)',
        'updates_url': 'http://tanzil.net/updates/',
        'copyright_notice_uthmani':
            'PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK',
        'copyright_notice_simple_clean':
            'PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK',
      };
}

class FakeUserRepository implements UserRepository {
  FakeUserRepository({LastPosition? initialLastPosition})
      : _lastPosition = initialLastPosition;

  final Set<int> bookmarkedIds = <int>{};
  LastPosition? _lastPosition;
  int? savedAyahId;
  int? savedPage;

  @override
  Future<List<Bookmark>> bookmarks() async => [
        for (final id in bookmarkedIds)
          Bookmark(
            ayahId: id,
            note: null,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
      ];

  @override
  Future<bool> isBookmarked(int ayahId) async => bookmarkedIds.contains(ayahId);

  @override
  Future<bool> toggleBookmark(int ayahId) async {
    if (bookmarkedIds.contains(ayahId)) {
      bookmarkedIds.remove(ayahId);
      return false;
    }
    bookmarkedIds.add(ayahId);
    return true;
  }

  @override
  Future<void> setBookmarkNote(int ayahId, String? note) async {}

  @override
  Future<LastPosition?> lastPosition() async => _lastPosition;

  @override
  Future<void> saveLastPosition({
    required int ayahId,
    int? page,
    DateTime? updatedAt,
  }) async {
    savedAyahId = ayahId;
    savedPage = page;
    _lastPosition = LastPosition(
      ayahId: ayahId,
      page: page,
      updatedAt: DateTime.utc(2026),
    );
  }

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
  Future<void> replaceBookmarks(List<Bookmark> bookmarks) async {
    bookmarkedIds
      ..clear()
      ..addAll(bookmarks.map((Bookmark b) => b.ayahId));
  }

  @override
  Future<void> clearLastPosition() async {
    _lastPosition = null;
  }

  @override
  Future<void> close() async {}
}
