import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/mushaf/tafsir_service.dart';
import 'package:hamish_almushaf/features/reciters/qurancom_data.dart';
import 'package:hamish_almushaf/features/reciters/qurancom_reciters.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('كتالوج Quran.com: 17 قارئاً و21 تلاوة و2166 رابطاً و20 تفسيراً',
      () async {
    final QuranComCatalog catalog = await QuranComCatalog.load();
    expect(catalog.reciters, hasLength(17));
    expect(catalog.chapterRecitationCount, 21);
    expect(catalog.surahAudioEntryCount, 2166);
    expect(catalog.tafsirResources, hasLength(20));
    expect(
      catalog.tafsirResources.where((r) => r.language == 'arabic'),
      hasLength(7),
    );
    expect(catalog.downloadToPublicStorageAllowedByTerms, isFalse);
    for (final QuranComReciter reciter in catalog.reciters) {
      expect(reciter.photoAsset, startsWith('assets/reciters/'));
    }
  });

  test('تلاوات Quran.com قراء بصور وأصوات وبث فقط وبلا رابط مخمّن', () async {
    final List<Reciter> reciters = await loadQuranComReciters();
    expect(reciters, hasLength(21));
    final List<Reciter> withAudio =
        reciters.where((r) => r.hasPlayableAudio).toList();
    expect(withAudio, hasLength(19));
    for (final Reciter reciter in withAudio) {
      expect(reciter.playableSurahs, hasLength(114), reason: reciter.name);
      expect(reciter.surahAudioUrl(1), startsWith('https://'));
      expect(reciter.surahAudioUrl(114), startsWith('https://'));
      expect(reciter.photoAsset, isNotNull);
      expect(reciter.downloadAllowed, isFalse, reason: reciter.name);
      expect(reciter.source, ReciterAudioSource.quranCom);
    }
    final List<Reciter> waiting =
        reciters.where((r) => !r.hasPlayableAudio).toList();
    expect(waiting, hasLength(2));
    for (final Reciter reciter in waiting) {
      expect(reciter.surahAudioUrl(1), isNull);
      expect(reciter.note, contains('ينتظر إذن المصدر'));
    }
    expect(quranComReciterById(reciters.first.id), reciters.first);
  });

  test('تفسير آية يجلب عند الطلب وينقى ويحفظ أسبوعاً', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    var calls = 0;
    final TafsirService service = TafsirService(
      fetcher: (Uri url) async {
        calls++;
        expect(url.toString(), contains('/tafsirs/16/by_ayah/2:255'));
        return jsonEncode(<String, Object>{
          'tafsir': <String, Object>{
            'text': '<p>الله لا إله إلا هو</p><p>الحي القيوم</p>',
          },
        });
      },
    );
    expect(await service.ayahTafsir(16, 2, 255),
        'الله لا إله إلا هو\n\nالحي القيوم');
    expect(await service.ayahTafsir(16, 2, 255),
        'الله لا إله إلا هو\n\nالحي القيوم');
    expect(calls, 1, reason: 'المرة الثانية من ذاكرة الأسبوع');
  });

  test('تعذر جلب التفسير يرمي لرسالة بسيطة بلا كسر المصحف', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final TafsirService service = TafsirService(
      fetcher: (Uri url) async => throw Exception('offline'),
    );
    await expectLater(service.ayahTafsir(16, 1, 1), throwsException);
  });
}
