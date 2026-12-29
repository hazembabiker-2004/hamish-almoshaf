/// اختبارات أداء المصحف والبحث: سورة كبيرة افتراضية كسولة
/// تفتح فوراً، آية عميقة تظهر بمميزاتها وسماعها من البحث،
/// شريط مميزات متحرك ينسحب ويعود، وبحث قراء بالاسم متسامح.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_search.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';

import '../helpers/hamish_harness.dart';
import 'fake_repositories.dart';

Surah _baqarah() => fakeSurah(
      id: 2,
      nameAr: 'البقرة',
      ayahCount: 286,
      startAyahId: 8,
      revelationType: RevelationType.medinan,
    );

List<Ayah> _baqarahAyahs() => <Ayah>[
      for (int i = 0; i < 286; i++)
        fakeAyah(
          id: 8 + i,
          surahId: 2,
          ayahNo: i + 1,
          textUthmani: i == 254
              ? 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ'
              : List<String>.filled(
                  6,
                  'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ',
                ).join(' '),
          page: 2 + i ~/ 10,
        ),
    ];

Widget _page({
  required List<Ayah> ayahs,
  required int selectedAyahId,
  ValueChanged<Ayah>? onSelect,
}) {
  return SizedBox(
    height: 620,
    child: AyahPage(
      surah: _baqarah(),
      ayahs: ayahs,
      basmalaText: FakeQuranRepository.basmala,
      selectedAyahId: selectedAyahId,
      bookmarkedAyahIds: const <int>{},
      onSelectAyah: onSelect ?? (_) {},
      onTafsir: () {},
      onWordByWord: () {},
      onToggleBookmark: () {},
      onShare: () {},
      onListen: () {},
    ),
  );
}

void main() {
  group('أداء المصحف', () {
    testWidgets('سورة 286 آية تبنى حول الشاشة فقط لا كاملة', (tester) async {
      await pumpScreen(
        tester,
        _page(ayahs: _baqarahAyahs(), selectedAyahId: 8),
      );
      await tester.pump();
      // قبل الافتراضية: 286 حاوية متحركة و300 نص غني و7896
      // عنصراً. الآن ما حول الشاشة وحده.
      expect(find.byType(AnimatedContainer).evaluate().length, lessThan(4));
      expect(find.byType(InkWell).evaluate().length, lessThan(24));
      expect(tester.allElements.length, lessThan(1400));
      expect(
        find.textContaining('﴿286﴾', findRichText: true, skipOffstage: false),
        findsNothing,
      );
      expect(find.text('استمع وتابع'), findsOneWidget);
      expectNoLayoutException(tester, 'سورة كبيرة افتراضية');
    });

    testWidgets('فتح عند آية عميقة يظهرها بمميزاتها فوراً', (tester) async {
      await pumpScreen(
        tester,
        _page(ayahs: _baqarahAyahs(), selectedAyahId: 8 + 254),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('الآية المختارة: 255'), findsOneWidget);
      expect(
        find.textContaining('ٱلْحَىُّ ٱلْقَيُّومُ', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('استمع وتابع'), findsOneWidget);
      expect(find.text('تفسير'), findsOneWidget);
      expect(tester.allElements.length, lessThan(1400));
    });

    testWidgets('شريط المميزات ينسحب بالتمرير ويعود بزر الإظهار',
        (tester) async {
      await pumpScreen(
        tester,
        _page(ayahs: _baqarahAyahs(), selectedAyahId: 8),
      );
      await tester.pump();
      expect(find.text('إخفاء'), findsOneWidget);

      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, -520),
        1400,
      );
      await tester.pump(const Duration(milliseconds: 700));
      // الشريط منسحب وزر إظهاره صاعد مكانه.
      final Finder showButton = find.text('مميزات الآية');
      expect(showButton, findsOneWidget);
      expect(tester.getCenter(showButton).dy, lessThan(844));

      await tester.tap(showButton);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('استمع وتابع'), findsOneWidget);
      await tester.tap(find.text('إخفاء'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getCenter(find.text('مميزات الآية')).dy, lessThan(844));
      expectNoLayoutException(tester, 'شريط مميزات متحرك');
    });

    testWidgets('فهرس 114 سورة افتراضي وبحثه فوري', (tester) async {
      final List<Surah> surahs = <Surah>[
        for (int i = 1; i <= 114; i++)
          fakeSurah(id: i, nameAr: 'سورة $i', ayahCount: 10, startAyahId: i),
      ];
      await pumpScreen(
        tester,
        SizedBox(
          height: 620,
          child: SurahIndex(surahs: surahs, selectedId: 1, onSelect: (_) {}),
        ),
      );
      await tester.pump();
      expect(find.byType(InkWell).evaluate().length, lessThan(24));
      await tester.enterText(find.byType(TextField), '114');
      await tester.pump();
      expect(find.text('سورة 114'), findsOneWidget);
    });

    testWidgets('إعادة فتح سورة من الذاكرة بلا استعلام جديد', (tester) async {
      final _CountingRepository repository = _CountingRepository();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: repository,
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      Future<void> openFromIndex(String name) async {
        await tester.tap(find.text('فهرس السور والبحث'));
        await tester.pump();
        await tester.ensureVisible(find.text(name));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(find.text(name));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      }

      await openFromIndex('الإخلاص');
      await openFromIndex('الفاتحة');
      await openFromIndex('الإخلاص');
      expect(repository.ayahsInSurahCalls[112], 1);
      expect(find.textContaining('الآية المختارة: 1'), findsOneWidget);
    });
  });

  group('بحث الآيات', () {
    testWidgets('نتيجة تظهر مباشرة والمخزنة بلا انتظار ولا استعلام',
        (tester) async {
      final _CountingRepository repository = _CountingRepository();
      SearchHit? opened;
      await pumpScreen(
        tester,
        SizedBox(
          height: 620,
          child: AyahSearch(
            repository: repository,
            surahNameOf: (_) => 'الفاتحة',
            onOpenHit: (SearchHit hit) => opened = hit,
          ),
        ),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'اياك نعبد');
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(
        find.textContaining('سورة الفاتحة، الآية 5'),
        findsOneWidget,
      );
      expect(
        find.text('اضغط لفتح الآية ومميزاتها والاستماع إليها'),
        findsOneWidget,
      );
      final int callsAfterFirst = repository.searchCalls;

      await tester.tap(find.text('امسح عبارة البحث'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'اياك نعبد');
      // إطار واحد فقط: النتيجة المخزنة لا تنتظر مهلة بحث.
      await tester.pump();
      expect(find.textContaining('سورة الفاتحة، الآية 5'), findsOneWidget);
      expect(repository.searchCalls, callsAfterFirst);

      await tester.tap(find.textContaining('سورة الفاتحة، الآية 5'));
      await tester.pump();
      expect(opened?.ayah.id, 5);
    });

    testWidgets('نتيجة بحث قديم لا تظهر فوق بحث أحدث', (tester) async {
      final _StaleSearchRepository repository = _StaleSearchRepository();
      await pumpScreen(
        tester,
        SizedBox(
          height: 620,
          child: AyahSearch(
            repository: repository,
            surahNameOf: (_) => 'الفاتحة',
            onOpenHit: (_) {},
          ),
        ),
      );
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'عبارة أولى');
      await tester.pump(const Duration(milliseconds: 120));
      await tester.enterText(find.byType(TextField), 'عبارة ثانية');
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(find.textContaining('سورة الفاتحة، الآية 5'), findsOneWidget);

      repository.completeFirst();
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('سورة الفاتحة، الآية 5'), findsOneWidget);
      expect(find.textContaining('الآية 2،'), findsNothing);
    });

    testWidgets('ضغط نتيجة عميقة يفتح الآية بمميزاتها وسماعها فوراً',
        (tester) async {
      final _DeepSearchRepository repository = _DeepSearchRepository();
      final _FakeGateway gateway = _FakeGateway();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: repository,
          userRepository: FakeUserRepository(),
          audioGateway: gateway,
        ),
      );
      await tester.pump();
      await tester.tap(find.text('فهرس السور والبحث'));
      await tester.pump();
      await tester.tap(find.text('بحث في الآيات'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'الحي القيوم');
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump();
      expect(find.textContaining('سورة البقرة، الآية 255'), findsOneWidget);

      await tester.tap(find.textContaining('سورة البقرة، الآية 255'));
      await tester.pump();
      // آيات السورة الكاملة لم تصل بعد، والآية نفسها ظاهرة
      // بمميزاتها وزر سماعها من بذرة نتيجة البحث.
      expect(find.textContaining('الآية المختارة: 255'), findsOneWidget);
      expect(find.text('استمع وتابع'), findsOneWidget);
      expect(find.text('تفسير'), findsOneWidget);

      repository.completeBaqarah();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('الآية المختارة: 255'), findsOneWidget);
      expect(
        find.textContaining('ٱلْحَىُّ ٱلْقَيُّومُ', findRichText: true),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('استمع وتابع'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('استمع وتابع'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('محمد عثمان حاج علي'), findsOneWidget);
      await tester.ensureVisible(find.text('محمد عثمان حاج علي'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('محمد عثمان حاج علي'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.surahNumber, 2);
      expect(gateway.played.single.ayahNumber, 255);
    });
  });

  group('بحث القراء بالاسم', () {
    test('تطبيع الاسم بلا تشكيل ولا مسافات زائدة', () {
      expect(normalizeArabicName('  عَبْدُ   ٱلصَّمَد  '), 'عبد الصمد');
      expect(normalizeArabicName('إبراهيم'), 'ابراهيم');
    });

    testWidgets('بحث بلا مسافات وبكلمات الاسم والرواية يجد القارئ مباشرة',
        (tester) async {
      await pumpScreen(tester, RecitersScreen(audioGateway: _FakeGateway()));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(find.byType(TextField), 'عبدالصمد');
      await tester.pump();
      expect(find.text('عبد الباسط عبد الصمد'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'الحصري ورش');
      await tester.pump();
      expect(find.text('محمود خليل الحصري'), findsOneWidget);
      expect(find.textContaining('وجدنا'), findsOneWidget);
    });
  });
}

class _CountingRepository extends FakeQuranRepository {
  int searchCalls = 0;
  final Map<int, int> ayahsInSurahCalls = <int, int>{};

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) {
    ayahsInSurahCalls[surahId] = (ayahsInSurahCalls[surahId] ?? 0) + 1;
    return super.ayahsInSurah(surahId);
  }

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) {
    searchCalls++;
    return super.search(query, limit: limit);
  }
}

class _StaleSearchRepository extends FakeQuranRepository {
  final Completer<List<SearchHit>> _first = Completer<List<SearchHit>>();

  SearchHit _hit(int ayahId) => SearchHit(
        ayah: fakeAyah(
          id: ayahId,
          surahId: 1,
          ayahNo: ayahId,
          textUthmani: 'نص الآية $ayahId',
        ),
        matchStart: 0,
        matchEnd: 2,
      );

  void completeFirst() {
    if (!_first.isCompleted) {
      _first.complete(<SearchHit>[_hit(2)]);
    }
  }

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) {
    if (query.contains('أولى')) {
      return _first.future;
    }
    if (query.contains('ثانية')) {
      return Future<List<SearchHit>>.value(<SearchHit>[_hit(5)]);
    }
    return Future<List<SearchHit>>.value(const <SearchHit>[]);
  }
}

class _DeepSearchRepository extends FakeQuranRepository {
  final Completer<List<Ayah>> _baqarah = Completer<List<Ayah>>();
  final List<Ayah> _ayahs = _baqarahAyahs();

  void completeBaqarah() {
    if (!_baqarah.isCompleted) {
      _baqarah.complete(_ayahs);
    }
  }

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) {
    if (surahId == 2) {
      return _baqarah.future;
    }
    return super.ayahsInSurah(surahId);
  }

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async {
    if (query.contains('القيوم')) {
      return <SearchHit>[
        SearchHit(ayah: _ayahs[254], matchStart: 0, matchEnd: 5),
      ];
    }
    return const <SearchHit>[];
  }
}

class _FakeGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final List<AudioTrackRequest> played = <AudioTrackRequest>[];

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      ValueNotifier<Map<String, AudioDownloadState>>(
        const <String, AudioDownloadState>{},
      );

  @override
  Future<void> play(AudioTrackRequest request) async {
    played.add(request);
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.playing,
      request: request,
    );
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async => null;

  @override
  Future<void> download(AudioTrackRequest request) async {}
}
