/// تفسير كامل لكل آية من السور الـ114 (6,236 آية) من
/// مصدر موثق: AlQuran Cloud التابع لـ Islamic Network،
/// واجهته مجانية بلا مفتاح وشروطه منشورة في
/// https://alquran.cloud/terms-and-conditions
/// (آخر تحديث معلن فيها 13 نوفمبر 2026، قرئت
/// 2026-12-30): الاستعمال والعرض مجاناً مع نسبة كل
/// طبعة لمؤلفها، وحقوق الترجمات والتسجيلات لأصحابها.
///
/// فحص حي في 2026-12-30: طبعتا الجلالين والميسر
/// ردّتا للسور الـ114 كلها بعدد آيات كل سورة كاملاً
/// (6,236 آية لكل طبعة) بلا آية فارغة.
///
/// حدود الحقوق بصدق: العرض المتصل آية آية مع النسبة،
/// لا تجميع نص طبعة كاملة داخل التطبيق ولا حزمة
/// تنزيل: طبعات الرقمنة عند المصدر غير مسماة،
/// والتفسير الميسر إصدار مجمع الملك فهد وحق تضمينه
/// دون إنترنت ينتظر رد المجمع المكتوب (انظر
/// `TAFSIR_RIGHTS.md`)، فلا يقدم الميسر مضمناً ولا
/// يدّعى له ترخيص. الافتراضي الجلالين: مؤلفاه جلال
/// الدين المحلي والسيوطي رحمهما الله، عمل كلاسيكي
/// يعرض منسوباً كما نشره المصدر.
library;

import 'dart:convert';
import 'dart:io';

/// طبعة تفسير عربية كاملة عند AlQuran Cloud.
final class TafsirEdition {
  const TafsirEdition({
    required this.identifier,
    required this.name,
    required this.author,
    required this.rightsNote,
  });

  /// معرف الطبعة عند المصدر، مثل `ar.jalalayn`.
  final String identifier;

  /// اسم التفسير كما يعرض.
  final String name;

  /// مؤلفه أو جهة إصداره كما تعرض للنسبة.
  final String author;

  /// حدود استعماله بصدق كما تعرض معه.
  final String rightsNote;

  /// رابط تفسير سورة برقمها عند المصدر.
  String surahUrl(int surahNumber) =>
      'https://api.alquran.cloud/v1/surah/$surahNumber/$identifier';

  /// رابط تفسير آية واحدة عند المصدر.
  String ayahUrl(int surahNumber, int ayahNumber) =>
      'https://api.alquran.cloud/v1/ayah/$surahNumber:$ayahNumber/$identifier';
}

const String _onlineRights = 'يعرض متصلاً من AlQuran Cloud (Islamic Network) '
    'منسوباً لمؤلفه، بلا تجميع ولا حزمة تنزيل.';

/// طبعات التفسير العربية الكاملة عند المصدر،
/// الافتراضي أولها.
const List<TafsirEdition> tafsirEditions = <TafsirEdition>[
  TafsirEdition(
    identifier: 'ar.jalalayn',
    name: 'تفسير الجلالين',
    author: 'جلال الدين المحلي وجلال الدين السيوطي',
    rightsNote: _onlineRights,
  ),
  TafsirEdition(
    identifier: 'ar.muyassar',
    name: 'التفسير الميسر',
    author: 'نخبة من العلماء، إصدار مجمع الملك فهد لطباعة المصحف الشريف',
    rightsNote: 'يعرض متصلاً من AlQuran Cloud منسوباً '
        'للمجمع؛ تضمينه داخل التطبيق دون إنترنت ينتظر '
        'إذن المجمع المكتوب فلا يجمع ولا ينزّل.',
  ),
  TafsirEdition(
    identifier: 'ar.qurtubi',
    name: 'تفسير القرطبي',
    author: 'أبو عبد الله محمد بن أحمد القرطبي',
    rightsNote: _onlineRights,
  ),
  TafsirEdition(
    identifier: 'ar.baghawi',
    name: 'تفسير البغوي',
    author: 'أبو محمد الحسين بن مسعود البغوي',
    rightsNote: _onlineRights,
  ),
  TafsirEdition(
    identifier: 'ar.miqbas',
    name: 'تنوير المقباس من تفسير ابن عباس',
    author: 'منسوب إلى عبد الله بن عباس رضي الله عنهما',
    rightsNote: _onlineRights,
  ),
];

/// الطبعة الافتراضية: الجلالين.
const TafsirEdition defaultTafsirEdition = TafsirEdition(
  identifier: 'ar.jalalayn',
  name: 'تفسير الجلالين',
  author: 'جلال الدين المحلي وجلال الدين السيوطي',
  rightsNote: _onlineRights,
);

/// نسبة مصدر التفسير كما تعرض معه في التطبيق.
const String tafsirAttribution =
    'التفسير من AlQuran Cloud التابع لـ Islamic Network، '
    'منسوباً لطبعاته ومؤلفيها، وشروطه في '
    'alquran.cloud/terms-and-conditions';

/// تفسير آية واحدة من طبعة.
final class AyahTafsir {
  const AyahTafsir({
    required this.surahNumber,
    required this.ayahNumber,
    required this.text,
    required this.edition,
  });

  final int surahNumber;
  final int ayahNumber;
  final String text;
  final TafsirEdition edition;
}

/// يجلب تفسير سورة كاملة آية آية من المصدر، ويتحقق
/// أن عدد آياته [expectedAyahCount] إن مرر، فلا يعرض
/// ناقصاً على أنه كامل. يرمي عند تعذر الجلب أو نقصه
/// لتعرض الواجهة رسالة صادقة وزر إعادة محاولة.
Future<List<AyahTafsir>> fetchSurahTafsir(
  int surahNumber, {
  TafsirEdition edition = defaultTafsirEdition,
  int? expectedAyahCount,
}) async {
  if (surahNumber < 1 || surahNumber > 114) {
    throw ArgumentError.value(surahNumber, 'surahNumber', 'خارج 1..114');
  }
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final HttpClientRequest request =
        await client.getUrl(Uri.parse(edition.surahUrl(surahNumber)));
    request.headers.set(HttpHeaders.userAgentHeader, 'HamishAlmushaf');
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 25));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('tafsir ${response.statusCode}');
    }
    // قراءة الجسم بمهلة أيضاً فلا يعلّق اتصال بطيء بلا
    // نهاية خلف مهلة الواجهة؛ عند انقضائها يغلق العميل
    // في `finally` وترى الواجهة فشلاً تعرض إعادة محاولته.
    final String body = await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 25));
    return parseSurahTafsir(
      body,
      surahNumber: surahNumber,
      edition: edition,
      expectedAyahCount: expectedAyahCount,
    );
  } finally {
    client.close(force: true);
  }
}

/// يحلل رد المصدر لتفسير سورة، ويرمي إن نقص أو فرغت
/// آية منه.
List<AyahTafsir> parseSurahTafsir(
  String body, {
  required int surahNumber,
  required TafsirEdition edition,
  int? expectedAyahCount,
}) {
  final Object? decoded = jsonDecode(body);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('tafsir: رد غير متوقع');
  }
  final Object? data = decoded['data'];
  if (data is! Map<String, Object?>) {
    throw const FormatException('tafsir: بلا بيانات');
  }
  final Object? ayahs = data['ayahs'];
  if (ayahs is! List<Object?> || ayahs.isEmpty) {
    throw const FormatException('tafsir: بلا آيات');
  }
  final List<AyahTafsir> result = <AyahTafsir>[];
  for (final Object? raw in ayahs) {
    if (raw is! Map<String, Object?>) {
      throw const FormatException('tafsir: آية غير متوقعة');
    }
    final Object? text = raw['text'];
    final Object? numberInSurah = raw['numberInSurah'];
    if (text is! String || text.trim().isEmpty || numberInSurah is! int) {
      throw const FormatException('tafsir: آية فارغة');
    }
    result.add(
      AyahTafsir(
        surahNumber: surahNumber,
        ayahNumber: numberInSurah,
        text: text.trim(),
        edition: edition,
      ),
    );
  }
  result.sort(
    (AyahTafsir a, AyahTafsir b) => a.ayahNumber.compareTo(b.ayahNumber),
  );
  if (expectedAyahCount != null && result.length != expectedAyahCount) {
    throw FormatException(
      'tafsir: ${result.length} آية بدل $expectedAyahCount',
    );
  }
  for (int i = 0; i < result.length; i++) {
    if (result[i].ayahNumber != i + 1) {
      throw const FormatException('tafsir: ترقيم آيات ناقص');
    }
  }
  return result;
}
