/// كتالوج القراء الحقيقي في الواجهة، بالروابط المتحقق منها فعلياً
/// في `RECITERS_CATALOG.md` (بحث وكيل المحتوى والتراخيص 2026-12-28):
/// كل رابط هنا فُحص بطلب HTTP حقيقي على عينة سور، ولا رابط مخمّن.
///
/// - mp3quran CDN: `cdn.mp3quran.net/audio/<slug>/r<N>/<surah:003>.mp3`
///   وسياسته المنشورة تجيز لأي مطور استعمال أي مادة أو رابط منه.
/// - Islamic Network: `cdn.islamic.network/quran/audio-surah/128/
///   <edition>/<surah>.mp3` لمن ثبت له ملف سورة-سورة عنده فقط؛
///   الباقون عنده آية-آية فقط وطلب السورة لهم يرد 403 موثقاً.
/// - archive.org وAssabile وIslamWeb: روابطها تعمل، لكن عناصرها
///   بلا ترخيص منشور؛ بث فقط وبوابة إذن قبل أي تنزيل إلى التخزين
///   العام، وزر التنزيل معطّل بسبب مكتوب.
/// - من لا مصدر قابل للبرمجة وجد له يبقى بوسم «قيد الجمع» بلا
///   رابط وبلا أزرار تشغيل، ولا يُخترع له رابط أبداً.
/// - مشايخ آية بآية يبثّون كل آية حياً مقطعاً من ملف السورة
///   الكامل على archive.org بتوقيتات إصدار مشروعهم المرخص
///   v1.0، عقدها في ayah_mirror.dart؛ وتنزيل الآية المفردة
///   معطّل بصدق الآن فلا ملف آية مفرد ينزّل كما هو.
library;

import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';

/// قسم القارئ في شاشة القراء.
enum ReciterGroup { teacher, sudanese, general }

/// مصدر تسجيلات القارئ كما وثّق في الكتالوج.
enum ReciterAudioSource {
  mp3Quran('mp3quran'),
  islamicNetwork('Islamic Network'),
  archiveOrg('archive.org'),
  islamWeb('IslamWeb'),
  assabile('Assabile'),
  ayahByAyahProject('مشروع تلاوات سودانية آية بآية'),
  quranCom('Quran.com'),
  collecting('قيد الجمع');

  const ReciterAudioSource(this.label);

  /// اسم المصدر كما يظهر للمستخدم في صفحة القارئ.
  final String label;
}

/// حكم تنزيل تلاوات القارئ إلى تخزين الهاتف العام.
enum ReciterDownloadRights {
  /// تنزيل مسموح: إذن mp3quran العام أو شروط Islamic Network
  /// للتطبيقات المجانية، مع النسبة للقارئ والمصدر.
  allowed('تنزيل مسموح'),

  /// بث فقط: المصدر بلا ترخيص منشور، والتنزيل ينتظر إذن القارئ
  /// أو ورثته أو الجهة المنتجة قبل أن يفتح.
  streamOnly('بث فقط — التنزيل ينتظر الإذن');

  const ReciterDownloadRights(this.label);

  final String label;
}

/// نمط بناء رابط صوت السورة عند مصدر القارئ.
enum _UrlPattern {
  /// قاعدة تنتهي بشرطة مائلة ثم رقم السورة بثلاث خانات.
  padded,

  /// أسماء ملفات عربية في عنصر archive.org لحاج علي:
  /// `<surah:003> - <اسم السورة>.mp3` بجدول [kArchiveSurahFileNames].
  archiveArabicNames,

  /// لا رابط مباشر: قيد الجمع، أو مصحف بلا قالب صرف (كامل البيلي).
  none,
}

/// قارئ واحد في الكتالوج.
class Reciter {
  const Reciter({
    required this.id,
    required this.name,
    required this.group,
    required this.country,
    required this.note,
    required this.riwaya,
    required this.portraitSeed,
    required this.photoAsset,
    required this.source,
    required this.completeMushaf,
    required this.downloadRights,
    required this.rightsNote,
    this.availableSurahs,
    this.audioBaseUrl,
    this.ayahTeacher,
    this.explicitSurahUrls,
    this.needsReferer = false,
    this.collecting = false,
    _UrlPattern pattern = _UrlPattern.none,
  }) : _pattern = pattern;

  /// معرّف ثابت لا يتغير بتغير الاسم المعروض.
  final String id;
  final String name;
  final ReciterGroup group;

  /// بلد القارئ؛ عفيف محمد تاج تحت إثيوبيا لا السودان.
  final String country;

  /// سطر تعريفي قصير تحت الاسم في البطاقة.
  final String note;

  /// الرواية كما وثّقت في الكتالوج، و«غير مثبتة بعد» إن لم تثبت.
  final String riwaya;

  /// بذرة لونية للبورتريه المرسوم عند غياب صورة حقيقية مرخصة.
  final int portraitSeed;

  /// مسار الصورة الحقيقية المرخصة المحلية، أو `null` لمن لا صورة
  /// مرخصة وجدت له فيبقى بورتريه مرسوماً. المرخصة سبع فقط،
  /// موثقة في `assets/reciters/README.md` وصفحة المصادر.
  final String? photoAsset;

  final ReciterAudioSource source;

  /// هل له مصحف كامل 114 سورة موثق، أم تلاوات مختارة فقط.
  final bool completeMushaf;

  /// حكم التنزيل إلى التخزين العام لهذا القارئ بعينه.
  final ReciterDownloadRights downloadRights;

  /// سبب الحكم مكتوباً كما يظهر في صفحة القارئ.
  final String rightsNote;

  /// السور المتاحة فعلاً للتشغيل بترتيب المصحف، و`null` يعني
  /// المصحف كله 114. القائمة الفارغة تعني لا تشغيل بعد.
  final List<int>? availableSurahs;

  /// قاعدة رابط صوت السورة المتحقق منها، أو `null` بلا رابط.
  final String? audioBaseUrl;

  /// شيخ آية بآية إن كان من الثلاثة، فتبثّ كل آية من آياته
  /// حياً مقطعاً من ملف سورتها الكامل بتوقيتات المصدر،
  /// وإلا `null`.
  final AyahTeacher? ayahTeacher;

  /// روابط سور صريحة موثقة لكل سورة كما في كتالوج Quran.com،
  /// تتقدم قالب الرابط؛ `null` لمن يعمل بالقالب وحده.
  final Map<int, String>? explicitSurahUrls;

  /// مصدره يحمي الربط الساخن: يجب إرسال ترويسة Referer من
  /// IslamWeb وإلا ردّ صفحة HTML لا صوتاً (فحص فعلي في الكتالوج).
  final bool needsReferer;

  /// بوسم «قيد الجمع»: لا مصدر قابل للبرمجة وجد بعد.
  final bool collecting;

  final _UrlPattern _pattern;

  /// السور القابلة للتشغيل فعلاً بترتيب المصحف.
  List<int> get playableSurahs {
    final Map<int, String>? explicit = explicitSurahUrls;
    if (explicit != null) {
      return explicit.keys.toList()..sort();
    }
    final List<int> surahs = availableSurahs ??
        List<int>.generate(114, (int i) => i + 1, growable: false);
    if (_pattern == _UrlPattern.none || audioBaseUrl == null) {
      return const <int>[];
    }
    return surahs;
  }

  bool get hasPlayableAudio => playableSurahs.isNotEmpty;

  /// له ملفات آية بآية في المرآة: 6,236 آية و112 بسملة.
  bool get hasAyahAudio => ayahTeacher != null;

  bool get downloadAllowed =>
      downloadRights == ReciterDownloadRights.allowed &&
      (hasPlayableAudio || hasAyahAudio);

  /// رابط صوت سورة برقمها على نمط مصدره المتحقق، أو `null` إن
  /// لم تكن السورة متاحة عنده أو لم يثبت له رابط مباشر.
  String? surahAudioUrl(int surahNumber) {
    if (surahNumber < 1 || surahNumber > 114) {
      return null;
    }
    final String? explicit = explicitSurahUrls?[surahNumber];
    if (explicit != null) {
      return explicit;
    }
    final List<int>? available = availableSurahs;
    if (available != null && !available.contains(surahNumber)) {
      return null;
    }
    final String? base = audioBaseUrl;
    if (base == null) {
      return null;
    }
    final String padded = surahNumber.toString().padLeft(3, '0');
    return switch (_pattern) {
      _UrlPattern.padded => '$base$padded.mp3',
      _UrlPattern.archiveArabicNames =>
        '$base${Uri.encodeComponent('$padded - ${kArchiveSurahFileNames[surahNumber - 1]}.mp3')}',
      _UrlPattern.none => null,
    };
  }

  /// السورة التالية المتاحة بعده في قائمته، أو `null` عند آخرها.
  int? nextSurahAfter(int surahNumber) {
    for (final int surah in playableSurahs) {
      if (surah > surahNumber) {
        return surah;
      }
    }
    return null;
  }
}

const String _mp3QuranRights =
    'تنزيل مسموح: سياسة mp3quran المنشورة تجيز لأي مطور استعمال '
    'أي مادة أو رابط من الموقع، مع نسبة التلاوة لقارئها ومصدرها.';
const String _archiveRights =
    'بث فقط الآن: عنصر archive.org بلا ترخيص منشور، والتنزيل إلى '
    'تخزين هاتفك ينتظر إذن القارئ أو ورثته أو الجهة المنتجة.';

Reciter _mp3Quran({
  required String id,
  required String name,
  required ReciterGroup group,
  required String country,
  required String note,
  required String riwaya,
  required int seed,
  required String slugPath,
  String? photoAsset,
}) {
  return Reciter(
    id: id,
    name: name,
    group: group,
    country: country,
    note: note,
    riwaya: riwaya,
    portraitSeed: seed,
    photoAsset: photoAsset,
    source: ReciterAudioSource.mp3Quran,
    completeMushaf: true,
    downloadRights: ReciterDownloadRights.allowed,
    rightsNote: _mp3QuranRights,
    audioBaseUrl: 'https://cdn.mp3quran.net/audio/$slugPath/',
    pattern: _UrlPattern.padded,
  );
}

Reciter _archive({
  required String id,
  required String name,
  required String note,
  required String riwaya,
  required int seed,
  required String identifier,
  bool complete = true,
  List<int>? availableSurahs,
  _UrlPattern pattern = _UrlPattern.padded,
}) {
  return Reciter(
    id: id,
    name: name,
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: note,
    riwaya: riwaya,
    portraitSeed: seed,
    photoAsset: null,
    source: ReciterAudioSource.archiveOrg,
    completeMushaf: complete,
    downloadRights: ReciterDownloadRights.streamOnly,
    rightsNote: _archiveRights,
    availableSurahs: availableSurahs,
    audioBaseUrl: 'https://archive.org/download/$identifier/',
    pattern: pattern,
  );
}

Reciter _collecting({
  required String id,
  required String name,
  required int seed,
  required String gatheringNote,
}) {
  return Reciter(
    id: id,
    name: name,
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'تلاوات مختارة — قيد الجمع · السودان',
    riwaya: 'غير مثبتة من مصدر صوتي بعد',
    portraitSeed: seed,
    photoAsset: null,
    source: ReciterAudioSource.collecting,
    completeMushaf: false,
    downloadRights: ReciterDownloadRights.streamOnly,
    rightsNote: gatheringNote,
    availableSurahs: const <int>[],
    collecting: true,
  );
}

/// مشايخ «تعلّم التلاوة» الثلاثة فقط، من مشروع «تلاوات سودانية
/// آية بآية» المرخص CC BY-NC-ND 4.0 وقفاً. البث الحي الآن:
/// كل آية مقطع من ملف السورة الكامل على archive.org بتوقيتات
/// إصدار المصدر v1.0، بلا حزمة تنزيل كبيرة وبلا مفاتيح؛ عقد
/// الروابط والنسبة في ayah_mirror.dart. الترخيص نفسه يجيز
/// الاستعمال المجاني غير التجاري مع النسبة وبلا تعديل، لكن
/// تنزيل الآية المفردة أو آيات السورة آية آية معطّل بصدق الآن
/// في لوح المعلّم: لا ملف آية مفرد ينزّل كما هو بالمقطع الحي،
/// ولا نقصّ التلاوة ادعاءً بملف المصدر، ولا نقدّم ملف سورة
/// كاملاً على أنه تنزيل آية؛ يفعَّل إن رُفعت مرآة الملفات
/// المفردة يوماً. ومصاحفهم سورة-سورة في قسم قراء السودان
/// بأسمائهم نفسها.
final List<Reciter> kTeachers = [
  for (final (AyahTeacher teacher, int seed) in const [
    (AyahTeacher.hajali, 9),
    (AyahTeacher.taher, 5),
    (AyahTeacher.halim, 12),
  ])
    Reciter(
      id: teacher.reciterId,
      name: teacher.name,
      group: ReciterGroup.teacher,
      country: 'السودان',
      note: 'مصحف كامل 114 سورة · آية آية',
      riwaya: 'حفص عن عاصم',
      portraitSeed: seed,
      photoAsset: null,
      source: ReciterAudioSource.ayahByAyahProject,
      completeMushaf: true,
      downloadRights: ReciterDownloadRights.allowed,
      rightsNote: 'بث حي الآن: مشروع آية بآية مرخص '
          'CC BY-NC-ND 4.0 وقفاً للتطبيقات المجانية غير '
          'التجارية مع ذكر القارئ والمصدر وبلا تعديل في '
          'التلاوة؛ تبثّ كل آية مقطعاً من ملف السورة الكامل '
          'على archive.org بتوقيتات المصدر نفسه. تنزيل الآية '
          'المفردة غير متاح الآن ومعطّل بصدق في لوح المعلّم: '
          'لا ملف آية مفرد ينزّل كما هو، ولا نقصّ التلاوة '
          'ادعاءً بملف المصدر. البث والتكرار يعملان كما هما.',
      availableSurahs: const <int>[],
      ayahTeacher: teacher,
    ),
];

/// قراء السودان الأربعة عشر أولاً بترتيب الكتالوج المعتمد:
/// تسعة بمصحف كامل قابل للتشغيل، واثنان بمختارات موسومة (وضاح
/// وهمام)، وكامل البيلي كامل عند Assabile بلا قالب صرف، وثلاثة
/// بوسم «قيد الجمع» بلا رابط ولا أزرار تشغيل كاذبة.
final List<Reciter> kSudaneseReciters = [
  _mp3Quran(
    id: 'nourin-mohamed-siddig',
    name: 'نورين محمد صديق',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'الدوري عن أبي عمرو، مرتل',
    seed: 1,
    slugPath: 'noreen-siddiq/r1',
  ),
  _mp3Quran(
    id: 'alzain-mohamed-ahmed',
    name: 'الزين محمد أحمد',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 2,
    slugPath: 'zain-ahmad/r1',
    photoAsset: 'assets/reciters/alzain-mohamed-ahmed.webp',
  ),
  _mp3Quran(
    id: 'alfateh-mohamed-alzubair',
    name: 'الفاتح محمد الزبير',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'الدوري عن أبي عمرو، مرتل',
    seed: 3,
    slugPath: 'fateh-zubair/r1',
  ),
  _archive(
    id: 'saleh-ahmed-saleh',
    name: 'صالح أحمد صالح',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'الدوري عن أبي عمرو، مرتل',
    seed: 4,
    identifier: 'Al-Quran_Dory_tilawat_Salih_Ahmed_Salih',
  ),
  _archive(
    id: 'ahmed-mohamed-taher',
    name: 'أحمد محمد طاهر',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 5,
    identifier: 'z_201904zzzzzzzzzzzzzzz15',
  ),
  _collecting(
    id: 'siddig-ahmed-hamdoun',
    name: 'صديق أحمد حمدون',
    seed: 6,
    gatheringNote: 'تلاواته قيد الجمع من أرشيف الإذاعة السودانية وورثته؛ '
        'لا رابط تشغيل حتى يثبت مصدر مرخص، فلا أزرار كاذبة.',
  ),
  _mp3Quran(
    id: 'mohamed-abdul-karim',
    name: 'محمد عبد الكريم',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم، مرتل (وله ورش عن الأصبهاني كامل)',
    seed: 7,
    slugPath: 'muhammad-abdulkareem/r1',
  ),
  const Reciter(
    id: 'waddah-khidir-hussein',
    name: 'وضاح خضر حسين',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'تلاوات مختارة · السودان',
    riwaya: 'حفص عن عاصم أساساً، وله مواد بروايات أخرى',
    portraitSeed: 8,
    photoAsset: null,
    source: ReciterAudioSource.islamWeb,
    completeMushaf: false,
    downloadRights: ReciterDownloadRights.streamOnly,
    rightsNote: 'بث فقط الآن: IslamWeb بلا ترخيص إعادة استعمال منشور، '
        'والتنزيل ينتظر إذن القارئ أو IslamWeb. مصدره يحمي '
        'الربط الساخن فيرسل التطبيق ترويسة Referer من IslamWeb.',
    // سوره الست المرتلة الفعلية عند IslamWeb، أعيد فحصها
    // 2026-12-28: كلها 206 audio/mpeg بترويسة Referer.
    // مجموعة صلاة 1435هـ في الكتالوج لم يرد نمط ملفاتها إلا
    // 404 عند إعادة الفحص، فلا تدخل حتى تجمع روابطها فعلاً.
    availableSurahs: <int>[37, 45, 53, 70, 77, 88],
    audioBaseUrl:
        'https://quran-fjamfcbbeybteyat.z01.azurefd.net/Audio3/quran/WadahKhaderHussein/',
    needsReferer: true,
    pattern: _UrlPattern.padded,
  ),
  _archive(
    id: 'mohamed-othman-haj-ali',
    name: 'محمد عثمان حاج علي',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 9,
    identifier: 'z250926_1526xxxs',
    pattern: _UrlPattern.archiveArabicNames,
  ),
  _collecting(
    id: 'mohamed-nour-alislam',
    name: 'محمد نور الإسلام',
    seed: 10,
    gatheringNote: 'تلاواته قيد الجمع من القارئ مباشرة أو الجهة الناشرة '
        'لتلاواته؛ لا رابط تشغيل حتى يثبت مصدر مرخص.',
  ),
  const Reciter(
    id: 'kamel-albaili',
    name: 'كامل البيلي',
    group: ReciterGroup.sudanese,
    country: 'السودان',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم وورش عن نافع، مرتل',
    portraitSeed: 11,
    photoAsset: null,
    source: ReciterAudioSource.assabile,
    completeMushaf: true,
    downloadRights: ReciterDownloadRights.streamOnly,
    rightsNote: 'مصحفاه الكاملان عند Assabile، لكن روابط ملفاته تحمل '
        'معرّفات مسار فليست قالب سورة صرفاً؛ التشغيل ينتظر جمع '
        'روابط صفحاته وتثبيتها وإذن النشر، فلا زر كاذب الآن.',
    availableSurahs: <int>[],
  ),
  _archive(
    id: 'abdul-halim-hussein',
    name: 'عبد الحليم حسين',
    note: 'مصحف كامل 114 سورة · السودان',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 12,
    identifier: 'Abdualhaleem-Hussain',
  ),
  _archive(
    id: 'hammam-taj-alsir',
    name: 'همام تاج السر',
    note: 'تلاوات مختارة 58 سورة · السودان',
    riwaya: 'غير مذكورة في مصدره بعد، لا تُجزم',
    seed: 13,
    identifier: 'hammam-taj-al-sir',
    complete: false,
    // سوره الـ58 المعدودة فعلاً في عنصر archive.org.
    availableSurahs: <int>[
      1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, //
      17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 31, 32, //
      33, 35, 36, 39, 41, 43, 50, 51, 52, 55, 56, 59, 61, 62, //
      63, 66, 67, 69, 71, 72, 73, 75, 76, 78, 79, 89, 91, 93,
    ],
  ),
  _collecting(
    id: 'ahmed-nour-alislam',
    name: 'أحمد نور الإسلام',
    seed: 14,
    gatheringNote: 'تلاواته قيد الجمع من مؤسسة نقاء أو القارئ؛ لا رابط '
        'تشغيل حتى يثبت مصدر مرخص.',
  ),
];

/// الأساسيون الثمانية بمصاحف حفص مرتلة كاملة من mp3quran CDN
/// بأنماطها الدقيقة، ثم عفيف محمد تاج تحت إثيوبيا بمختاراته
/// الـ22 المعدودة عند archive.org لا مصحفاً كاملاً كما صحّح
/// الكتالوج. الصور المرخصة هنا ست من الأساسيين، ولا صورة
/// لعبد الباسط والشاطري وعفيف حتى إذن.
final List<Reciter> kGeneralReciters = [
  _mp3Quran(
    id: 'mishari-rashid-alafasy',
    name: 'مشاري راشد العفاسي',
    group: ReciterGroup.general,
    country: 'الكويت',
    note: 'مصحف كامل 114 سورة · الكويت',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 15,
    slugPath: 'mishary-alafasy/r1',
    photoAsset: 'assets/reciters/mishari-rashid-alafasy.webp',
  ),
  _mp3Quran(
    id: 'mahmoud-khalil-alhusary',
    name: 'محمود خليل الحصري',
    group: ReciterGroup.general,
    country: 'مصر',
    note: 'مصحف كامل 114 سورة · مصر',
    riwaya: 'حفص عن عاصم، مرتل (وله روايات أخرى كاملة)',
    seed: 16,
    slugPath: 'mahmoud-husary/r1',
    photoAsset: 'assets/reciters/mahmoud-khalil-alhusary.webp',
  ),
  _mp3Quran(
    id: 'mohamed-siddig-alminshawi',
    name: 'محمد صديق المنشاوي',
    group: ReciterGroup.general,
    country: 'مصر',
    note: 'مصحف كامل 114 سورة · مصر',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 17,
    slugPath: 'muhammad-minshawi/r1',
    photoAsset: 'assets/reciters/mohamed-siddig-alminshawi.webp',
  ),
  _mp3Quran(
    id: 'abdul-basit-abdul-samad',
    name: 'عبد الباسط عبد الصمد',
    group: ReciterGroup.general,
    country: 'مصر',
    note: 'مصحف كامل 114 سورة · مصر',
    riwaya: 'حفص عن عاصم، مرتل (وله مجود وورش)',
    seed: 18,
    // المرتل عنده r3 لا r1: r1 مجود وr2 ورش كما في الكتالوج.
    slugPath: 'abdulbasit-abdulsamad/r3',
  ),
  _mp3Quran(
    id: 'abdul-rahman-alsudais',
    name: 'عبد الرحمن السديس',
    group: ReciterGroup.general,
    country: 'السعودية',
    note: 'مصحف كامل 114 سورة · السعودية',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 19,
    slugPath: 'abdulrahman-sudais/r1',
    photoAsset: 'assets/reciters/abdul-rahman-alsudais.webp',
  ),
  _mp3Quran(
    id: 'saud-alshuraim',
    name: 'سعود الشريم',
    group: ReciterGroup.general,
    country: 'السعودية',
    note: 'مصحف كامل 114 سورة · السعودية',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 20,
    slugPath: 'saud-shuraim/r1',
    photoAsset: 'assets/reciters/saud-alshuraim.webp',
  ),
  _mp3Quran(
    id: 'maher-almuaiqly',
    name: 'ماهر المعيقلي',
    group: ReciterGroup.general,
    country: 'السعودية',
    note: 'مصحف كامل 114 سورة · السعودية',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 21,
    slugPath: 'maher-muaiqly/r1',
    photoAsset: 'assets/reciters/maher-almuaiqly.webp',
  ),
  _mp3Quran(
    id: 'abu-bakr-alshatri',
    name: 'أبو بكر الشاطري',
    group: ReciterGroup.general,
    country: 'السعودية',
    note: 'مصحف كامل 114 سورة · السعودية',
    riwaya: 'حفص عن عاصم، مرتل',
    seed: 22,
    slugPath: 'abubakr-shatri/r1',
  ),
  const Reciter(
    id: 'afif-mohamed-taj',
    name: 'عفيف محمد تاج',
    group: ReciterGroup.general,
    country: 'إثيوبيا',
    note: 'تلاوات مختارة 22 سورة · إثيوبيا',
    riwaya: 'حفص عن عاصم',
    portraitSeed: 23,
    photoAsset: null,
    source: ReciterAudioSource.archiveOrg,
    completeMushaf: false,
    downloadRights: ReciterDownloadRights.streamOnly,
    rightsNote: _archiveRights,
    // سوره الـ22 المعدودة فعلاً؛ لا مصحف كامل موثق له.
    availableSurahs: const <int>[
      1, 2, 12, 18, 19, 30, 31, 36, 44, 48, 49, 52, 55, 58, //
      59, 67, 68, 84, 91, 93, 97, 112,
    ],
    audioBaseUrl: 'https://archive.org/download/AfifMohammedTaj/',
    pattern: _UrlPattern.padded,
  ),
];

/// كل قراء الكتالوج بلا مشايخ تعلّم التلاوة، للبحث بالمعرّف.
final List<Reciter> kAllReciters = <Reciter>[
  ...kSudaneseReciters,
  ...kGeneralReciters,
];

/// قارئ بمعرّفه في الكتالوج، أو `null`.
Reciter? reciterById(String id) {
  for (final Reciter reciter in kAllReciters) {
    if (reciter.id == id) {
      return reciter;
    }
  }
  return null;
}

/// نسبة صورة قارئ مرخصة كما تعرض في صفحة المصادر.
class ReciterPhotoCredit {
  const ReciterPhotoCredit({
    required this.reciterName,
    required this.license,
    required this.photographer,
    required this.commonsFile,
  });

  final String reciterName;
  final String license;
  final String photographer;

  /// اسم ملف Wikimedia Commons الأصلي.
  final String commonsFile;
}

/// الصور السبع المرخصة وحدها، من Wikimedia Commons؛ تفصيلها
/// وروابطها في `assets/reciters/README.md`. من عداهم بورتريه
/// مرسوم حتى إذن مكتوب، ولا صورة مولدة تقدم كحقيقية أبداً.
const List<ReciterPhotoCredit> kReciterPhotoCredits = [
  ReciterPhotoCredit(
    reciterName: 'الزين محمد أحمد',
    license: 'CC BY-SA 4.0',
    photographer: 'Hammam haom',
    commonsFile: 'File:الزين محمد أحمد.png',
  ),
  ReciterPhotoCredit(
    reciterName: 'مشاري راشد العفاسي',
    license: 'CC BY-SA 4.0',
    photographer: 'مشاري راشد العفاسي (صاحب الحق، إذن المصور موثق)',
    commonsFile: 'File:Mishary Rashid Alafasy portrait blue background.jpg',
  ),
  ReciterPhotoCredit(
    reciterName: 'محمود خليل الحصري',
    license: 'ملك عام',
    photographer: 'Zubairkhan1',
    commonsFile: 'File:Hussary.jpg',
  ),
  ReciterPhotoCredit(
    reciterName: 'محمد صديق المنشاوي',
    license: 'ملك عام',
    photographer: 'مؤلف غير معروف',
    commonsFile: 'File:Elminshwey.jpg',
  ),
  ReciterPhotoCredit(
    reciterName: 'عبد الرحمن السديس',
    license: 'CC BY-SA 4.0',
    photographer: 'Avraham',
    commonsFile: 'File:Abdul Rahman Al-Sudais - Cropped.png',
  ),
  ReciterPhotoCredit(
    reciterName: 'سعود الشريم',
    license: 'CC BY-SA 4.0',
    photographer: 'Sobi2203',
    commonsFile: 'File:Saud Shuraim doing the Khutbah.png',
  ),
  ReciterPhotoCredit(
    reciterName: 'ماهر المعيقلي',
    license: 'CC BY-SA 3.0',
    photographer: 'الشيخ هيثم الدخين',
    commonsFile: 'File:Maher Al Mueaqly.jpg',
  ),
];

/// أسماء السور الـ114 بترتيب المصحف، لصفحة القارئ السفلية.
const List<String> kSurahNames = [
  'الفاتحة',
  'البقرة',
  'آل عمران',
  'النساء',
  'المائدة',
  'الأنعام',
  'الأعراف',
  'الأنفال',
  'التوبة',
  'يونس',
  'هود',
  'يوسف',
  'الرعد',
  'إبراهيم',
  'الحجر',
  'النحل',
  'الإسراء',
  'الكهف',
  'مريم',
  'طه',
  'الأنبياء',
  'الحج',
  'المؤمنون',
  'النور',
  'الفرقان',
  'الشعراء',
  'النمل',
  'القصص',
  'العنكبوت',
  'الروم',
  'لقمان',
  'السجدة',
  'الأحزاب',
  'سبأ',
  'فاطر',
  'يس',
  'الصافات',
  'ص',
  'الزمر',
  'غافر',
  'فصلت',
  'الشورى',
  'الزخرف',
  'الدخان',
  'الجاثية',
  'الأحقاف',
  'محمد',
  'الفتح',
  'الحجرات',
  'ق',
  'الذاريات',
  'الطور',
  'النجم',
  'القمر',
  'الرحمن',
  'الواقعة',
  'الحديد',
  'المجادلة',
  'الحشر',
  'الممتحنة',
  'الصف',
  'الجمعة',
  'المنافقون',
  'التغابن',
  'الطلاق',
  'التحريم',
  'الملك',
  'القلم',
  'الحاقة',
  'المعارج',
  'نوح',
  'الجن',
  'المزمل',
  'المدثر',
  'القيامة',
  'الإنسان',
  'المرسلات',
  'النبأ',
  'النازعات',
  'عبس',
  'التكوير',
  'الانفطار',
  'المطففين',
  'الانشقاق',
  'البروج',
  'الطارق',
  'الأعلى',
  'الغاشية',
  'الفجر',
  'البلد',
  'الشمس',
  'الليل',
  'الضحى',
  'الشرح',
  'التين',
  'العلق',
  'القدر',
  'البينة',
  'الزلزلة',
  'العاديات',
  'القارعة',
  'التكاثر',
  'العصر',
  'الهمزة',
  'الفيل',
  'قريش',
  'الماعون',
  'الكوثر',
  'الكافرون',
  'النصر',
  'المسد',
  'الإخلاص',
  'الفلق',
  'الناس',
];

/// أسماء السور كما هي حرفياً في أسماء ملفات عنصر حاج علي على
/// archive.org (`001 - الفاتحة.mp3`)، عدّت من بيانات العنصر
/// نفسها؛ تختلف عن أسماء العرض في سورة الانشقاق وحدها
/// («الإنشقاق» في اسم الملف).
const List<String> kArchiveSurahFileNames = [
  'الفاتحة',
  'البقرة',
  'آل عمران',
  'النساء',
  'المائدة',
  'الأنعام',
  'الأعراف',
  'الأنفال',
  'التوبة',
  'يونس',
  'هود',
  'يوسف',
  'الرعد',
  'إبراهيم',
  'الحجر',
  'النحل',
  'الإسراء',
  'الكهف',
  'مريم',
  'طه',
  'الأنبياء',
  'الحج',
  'المؤمنون',
  'النور',
  'الفرقان',
  'الشعراء',
  'النمل',
  'القصص',
  'العنكبوت',
  'الروم',
  'لقمان',
  'السجدة',
  'الأحزاب',
  'سبأ',
  'فاطر',
  'يس',
  'الصافات',
  'ص',
  'الزمر',
  'غافر',
  'فصلت',
  'الشورى',
  'الزخرف',
  'الدخان',
  'الجاثية',
  'الأحقاف',
  'محمد',
  'الفتح',
  'الحجرات',
  'ق',
  'الذاريات',
  'الطور',
  'النجم',
  'القمر',
  'الرحمن',
  'الواقعة',
  'الحديد',
  'المجادلة',
  'الحشر',
  'الممتحنة',
  'الصف',
  'الجمعة',
  'المنافقون',
  'التغابن',
  'الطلاق',
  'التحريم',
  'الملك',
  'القلم',
  'الحاقة',
  'المعارج',
  'نوح',
  'الجن',
  'المزمل',
  'المدثر',
  'القيامة',
  'الإنسان',
  'المرسلات',
  'النبأ',
  'النازعات',
  'عبس',
  'التكوير',
  'الانفطار',
  'المطففين',
  'الإنشقاق',
  'البروج',
  'الطارق',
  'الأعلى',
  'الغاشية',
  'الفجر',
  'البلد',
  'الشمس',
  'الليل',
  'الضحى',
  'الشرح',
  'التين',
  'العلق',
  'القدر',
  'البينة',
  'الزلزلة',
  'العاديات',
  'القارعة',
  'التكاثر',
  'العصر',
  'الهمزة',
  'الفيل',
  'قريش',
  'الماعون',
  'الكوثر',
  'الكافرون',
  'النصر',
  'المسد',
  'الإخلاص',
  'الفلق',
  'الناس',
];
