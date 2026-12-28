/// مستودع مصحف وهمي كامل البنية لاختبارات لوح المعلّم:
/// 114 سورة بعدد آياتها الحقيقي ومجموع 6236 آية، على عقد
/// [QuranRepository] نفسه الذي تقرأ منه بذرة Tanzil. نصوص
/// آياته مولّدة للاختبار إلا مواضع موسومة بنصها، فلا يدّعي
/// أنه نص البذرة.
library;

import 'package:hamish_almushaf/core/data/arabic_search.dart'
    show normalizeArabic;
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart'
    show kSurahAyahCounts;

final class TeacherFakeRepository implements QuranRepository {
  TeacherFakeRepository();

  static const Map<int, String> _names = <int, String>{
    1: 'الفاتحة',
    2: 'البقرة',
    9: 'التوبة',
    18: 'الكهف',
    36: 'يس',
    112: 'الإخلاص',
    113: 'الفلق',
    114: 'الناس',
  };

  static const Map<String, String> _markedTexts = <String, String>{
    '1:1': 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    '1:5': 'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
    '112:1': 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ قُلْ هُوَ ٱللَّهُ أَحَدٌ',
  };

  int surahsCalls = 0;
  int searchCalls = 0;
  final List<int> ayahsInSurahCalls = <int>[];

  List<Surah> _buildSurahs() {
    int start = 1;
    return <Surah>[
      for (int id = 1; id <= 114; id++)
        Surah(
          id: id,
          ayahCount: kSurahAyahCounts[id - 1],
          startAyahId: start,
          nameAr: _names[id] ?? 'سورة $id',
          nameTranslit: '',
          nameEn: '',
          revelationType: RevelationType.meccan,
          revelationOrder: id,
          rukuCount: 1,
        ).also((Surah _) => start += kSurahAyahCounts[id - 1]),
    ];
  }

  Ayah _ayah(int surahId, int ayahNo) {
    final int start = kSurahAyahCounts
        .take(surahId - 1)
        .fold<int>(1, (int sum, int count) => sum + count);
    return Ayah(
      id: start + ayahNo - 1,
      surahId: surahId,
      ayahNo: ayahNo,
      textUthmani:
          _markedTexts['$surahId:$ayahNo'] ?? 'نص آية $ayahNo من سورة $surahId',
      juz: 1,
      hizbQuarter: 1,
      manzil: 1,
      ruku: 1,
      page: 1,
      sajdahType: null,
    );
  }

  @override
  Future<List<Surah>> surahs() async {
    surahsCalls++;
    return _buildSurahs();
  }

  @override
  Future<Surah> surah(int surahId) async => (await surahs())[surahId - 1];

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async {
    ayahsInSurahCalls.add(surahId);
    return <Ayah>[
      for (int ayahNo = 1; ayahNo <= kSurahAyahCounts[surahId - 1]; ayahNo++)
        _ayah(surahId, ayahNo),
    ];
  }

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) async =>
      const <Ayah>[];

  @override
  Future<Ayah> ayahById(int ayahId) async {
    int remaining = ayahId;
    for (int surahId = 1; surahId <= 114; surahId++) {
      if (remaining <= kSurahAyahCounts[surahId - 1]) {
        return _ayah(surahId, remaining);
      }
      remaining -= kSurahAyahCounts[surahId - 1];
    }
    throw RangeError.value(ayahId, 'ayahId');
  }

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async =>
      _ayah(surahId, ayahNo);

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) async => <Ayah>[
        for (int id = fromId; id <= toId; id++) await ayahById(id),
      ];

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) async => const <int>[1];

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async {
    searchCalls++;
    final String needle = normalizeArabic(query);
    final List<SearchHit> hits = <SearchHit>[];
    for (final MapEntry<String, String> entry in _markedTexts.entries) {
      if (normalizeArabic(entry.value).contains(needle)) {
        final List<String> ref = entry.key.split(':');
        hits.add(SearchHit(
          ayah: _ayah(int.parse(ref[0]), int.parse(ref[1])),
          matchStart: 0,
          matchEnd: needle.length,
        ));
      }
    }
    return hits.take(limit).toList();
  }

  @override
  Future<Map<String, String>> meta() async => const <String, String>{};

  @override
  Future<void> close() async {}
}

extension<T> on T {
  T also(void Function(T) action) {
    action(this);
    return this;
  }
}
