/// تحويل كتالوج Quran.com إلى قراء التطبيق: كل تلاوة سور
/// بطاقة قارئ بصورته البارزة وأصوات سورها الموثقة، بلا مفاتيح.
///
/// الحقوق ببساطة في الواجهة: الاستماع مباشرة من Quran.com،
/// والتنزيل إلى ذاكرة الهاتف العامة ينتظر إذناً مكتوباً من
/// Quran Foundation لأن شروطهم تشترط تخزين التطبيق الخاص؛
/// لذلك كل تلاوة هنا «بث فقط» حتى يصل الإذن. تلاوتان بلا
/// روابط صوت موثقة بعد تظهران بصورتيهما وسبب بسيط، بلا
/// رابط مخمّن. تفاصيل البوابات في `qurancom_data.dart`.
library;

import 'package:hamish_almushaf/features/reciters/qurancom_data.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

List<Reciter>? _cached;
Future<List<Reciter>>? _loading;

/// قراء Quran.com محمّلين مرة واحدة من الكتالوج المحلي؛
/// تعذر التحميل يعيد قائمة فارغة فلا ينكسر قسم القراء.
Future<List<Reciter>> loadQuranComReciters() {
  final List<Reciter>? cached = _cached;
  if (cached != null) {
    return Future<List<Reciter>>.value(cached);
  }
  return _loading ??= () async {
    try {
      final QuranComCatalog catalog = await QuranComCatalog.load();
      return _cached = quranComRecitersOf(catalog);
    } on Object {
      return _cached = const <Reciter>[];
    }
  }();
}

/// بحث قارئ Quran.com بمعرفه بعد تحميل الكتالوج، لزر
/// السابق والتالي في المشغل.
Reciter? quranComReciterById(String id) {
  for (final Reciter reciter in _cached ?? const <Reciter>[]) {
    if (reciter.id == id) {
      return reciter;
    }
  }
  return null;
}

/// كل تلاوة سور في الكتالوج قارئاً مستقلاً بأسلوبها، فعبد
/// الباسط المجود والمرتل بطاقتان كما في Quran.com نفسه.
List<Reciter> quranComRecitersOf(QuranComCatalog catalog) {
  final List<Reciter> reciters = <Reciter>[];
  for (final QuranComReciter reciter in catalog.reciters) {
    for (final QuranComChapterRecitation recitation in reciter.recitations) {
      final bool hasAudio = recitation.hasVerifiedSurahUrls;
      reciters.add(
        Reciter(
          id: 'qurancom-${recitation.chapterRecitationId}',
          name: reciter.nameAr,
          group: ReciterGroup.general,
          country: 'Quran.com',
          note: hasAudio
              ? '${recitation.styleAr} · مصحف كامل 114 سورة · من Quran.com'
              : '${recitation.styleAr} · صورته هنا وصوته ينتظر إذن المصدر',
          riwaya: recitation.qirat,
          portraitSeed: reciter.reciterId,
          photoAsset: reciter.photoAsset,
          source: ReciterAudioSource.quranCom,
          completeMushaf: hasAudio && recitation.surahs.length >= 114,
          downloadRights: ReciterDownloadRights.streamOnly,
          rightsNote: 'استمع مباشرة من Quran.com. '
              'التنزيل ينتظر إذن صاحب الحق.',
          availableSurahs: hasAudio ? null : const <int>[],
          explicitSurahUrls: hasAudio
              ? <int, String>{
                  for (final QuranComSurahAudio surah in recitation.surahs)
                    surah.surah: surah.streamUrl,
                }
              : const <int, String>{},
          collecting: !hasAudio,
        ),
      );
    }
  }
  return reciters;
}
