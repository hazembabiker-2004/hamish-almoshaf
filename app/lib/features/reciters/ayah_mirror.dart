/// عقد بث «آية آية» الحي لتعلّم التلاوة، ومرآة الملفات المفردة
/// عقداً مستقبلياً لا يدّعى أنها تعمل اليوم.
///
/// المصدر الموثق: مشروع «تلاوات سودانية آية بآية»
/// (Dafa-Alla/sudanese-reciters-ayah-by-ayah) إصدار v1.0، ثلاثة
/// مشايخ، 6,236 آية + 112 بسملة لكل قارئ، مرخص CC BY-NC-ND 4.0
/// وقفاً مجانياً غير تجاري مع النسبة وبلا تعديل في التلاوة.
///
/// البث الأساسي الآن مقطع حي: ملف السورة الكامل على archive.org
/// (عنصر كل شيخ في [AyahTeacher.archiveItem]) وتوقيتات المصدر
/// نفسه من وسم v1.0 المثبت ([timingsUrls])، فيقفز المشغل إلى
/// بداية الآية ويقف أو يكرر عند نهايتها ([AyahSegment] و
/// `AudioTrack.clipStart/clipEnd` في محرك الصوت). فحص حي
/// 2026-12-28 في MIRROR_UPLOAD.md: التوقيتات كاملة 114/6,236/112
/// لكل شيخ، وبصمات MD5 ملفات السور تطابقها 114/114 لكل شيخ،
/// وarchive.org يرد على طلبات Range بصوت فيبث المقطع بلا تنزيل
/// السورة. لا مفاتيح ولا أسرار في أي رابط هنا.
///
/// مرآة ملفات الآية المفردة ([AyahAudioMirror]) شجرتها مجهزة
/// محلياً (19,044 ملفاً، 2.437GB) لكنها لم ترفع بعد وروابطها
/// ترد 404 اليوم، فتبقى عقداً مستقبلياً إن رفعت يوماً بلا تغيير
/// واجهة، ولا يستعملها البث الحالي ولا يدّعى أنها تعمل.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;

/// مشايخ آية بآية الثلاثة بمعرّفات ملفاتهم في المصدر والمرآة
/// وعناصر ملفات سورهم الكاملة على archive.org.
enum AyahTeacher {
  hajali(
    mirrorId: 'hajali',
    reciterId: 'teacher-mohamed-othman-haj-ali',
    name: 'محمد عثمان حاج علي',
    archiveItem: 'z250926_1526xxxs',
  ),
  taher(
    mirrorId: 'taher',
    reciterId: 'teacher-ahmed-mohamed-taher',
    name: 'أحمد محمد طاهر',
    archiveItem: 'z_201904zzzzzzzzzzzzzzz15',
  ),
  halim(
    mirrorId: 'halim',
    reciterId: 'teacher-abdul-halim-hussein',
    name: 'عبد الحليم حسين',
    archiveItem: 'Abdualhaleem-Hussain',
    // خادم العنصر المباشر من بيانات archive.org نفسها
    // (server/dir)، فحص 2026-12-29: سوره الـ114 كلها
    // 206 audio/mpeg منه، وأول بايت صوت أسرع نحو ثلاث
    // مرات من رابط التحويل archive.org/download (0.84
    // مقابل 2.63 ثانية في العينة). سبب تعطل عبد الحليم
    // كثيراً ليس الرابط ميتاً بل ملفاته: كل ملف يبدأ
    // بوسم ID3 فيه صورة مضمنة بحجم 1,564,807–1,566,042
    // بايتاً قبل أول إطار صوتي (الـ114 كلها مفحوصة)،
    // ومعدلها نحو 259kbps VBR بلا ترويسة Xing، مقابل
    // 128kbps ووسم 63,360 بايتاً عند طاهر و128kbps عند
    // حاج علي؛ فعلى اتصال بطيء ينتظر المشغل 1.5MB قبل
    // أي صوت وتتأخر قفزة الآية داخل ملف يصل 246MB
    // (البقرة) حتى مهلة التجهيز والقفز. الرابط المباشر
    // يختصر تحويلاً وبطء عقدة، وبديله القانوني عند
    // تعذره في محرك الصوت (archive_fallback.dart) يعيد
    // المحاولة بالرابط الآخر أو بخادم البيانات الحالي،
    // فلا يكسر انتقال العنصر لخادم آخر يوماً.
    directBaseUrl: 'https://ia801506.us.archive.org/3/items/'
        'Abdualhaleem-Hussain/',
  );

  const AyahTeacher({
    required this.mirrorId,
    required this.reciterId,
    required this.name,
    required this.archiveItem,
    this.directBaseUrl,
  });

  /// مجلد القارئ في المرآة المستقبلية واسم ملف توقيتاته في
  /// المصدر: `timings/<mirrorId>.json` على وسم v1.0.
  final String mirrorId;

  /// معرّف الشيخ في كتالوج القراء ([kTeachers] في reciters_data).
  final String reciterId;

  /// اسم الشيخ كما ينسب في الواجهة والمصادر.
  final String name;

  /// عنصر archive.org الذي يحمل ملفات سور الشيخ الكاملة، وهو
  /// العنصر نفسه المثبت في `source.archive_org_item` داخل ملف
  /// توقيتاته، فتتحقق التوقيتات منه قبل الاستعمال.
  final String archiveItem;

  /// قاعدة خادم العنصر المباشر إن ثبت بفحص حي أنها
  /// أسرع من رابط تحويل archive.org، وإلا `null` فيستعمل
  /// الرابط القانوني. لعبد الحليم وحده الآن لثقل ملفاته
  /// الموثق عند تعريفه؛ وحاج علي وطاهر على القانوني
  /// لأنه يعمل معهما، وبديل المحرك يغطي الجميع.
  final String? directBaseUrl;

  /// معرّف الشيخ نفسه في قسم قراء السودان (سورة سورة):
  /// به تعرف متابعة المصحف توقيتات آياته الموثقة عند
  /// تشغيل سورته كاملة أيضاً، فلا تقدر آيات الثلاثة
  /// تقديراً وحدودها الموثقة موجودة.
  String get surahReciterId => switch (this) {
        AyahTeacher.hajali => 'mohamed-othman-haj-ali',
        AyahTeacher.taher => 'ahmed-mohamed-taher',
        AyahTeacher.halim => 'abdul-halim-hussein',
      };

  /// الشيخ بمعرّف الكتالوج، معلماً كان أو قارئ سورة في
  /// قسم السودان، أو `null` لمن ليس من الثلاثة.
  static AyahTeacher? byReciterId(String reciterId) {
    for (final AyahTeacher teacher in values) {
      if (teacher.reciterId == reciterId ||
          teacher.surahReciterId == reciterId) {
        return teacher;
      }
    }
    return null;
  }
}

/// نسبة مصدر آية بآية وترخيصه كما تعرض في الواجهة والمصادر،
/// حرفياً بلا اختصار يخفي شرطاً.
abstract final class AyahMirrorAttribution {
  /// اسم المشروع المصدر.
  static const String sourceName = 'مشروع تلاوات سودانية آية بآية';

  /// مستودع المصدر وإصداره الذي أخذت منه التوقيتات.
  static const String sourceUrl =
      'https://github.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah';
  static const String sourceRelease = 'v1.0';

  /// الترخيص: وقف مجاني غير تجاري، نسبة وبلا تعديل.
  static const String licenseName = 'CC BY-NC-ND 4.0';
  static const String licenseUrl =
      'https://creativecommons.org/licenses/by-nc-nd/4.0/deed.ar';

  /// نص النسبة الكامل الظاهر للمستخدم في لوح تعلّم التلاوة:
  /// القارئ ينسب باسمه في اللوح نفسه، والمصدر والإصدار والترخيص
  /// وطريقة البث الحالية هنا بلا ادعاء ملف آية مفرد.
  static const String notice = 'تلاوة آية آية من مشروع تلاوات سودانية آية بآية '
      '(Dafa-Alla/sudanese-reciters-ayah-by-ayah، إصدار v1.0)، '
      'وقف لوجه الله مرخص CC BY-NC-ND 4.0: استعمال مجاني غير '
      'تجاري في هذا التطبيق المجاني مع ذكر القارئ والمصدر، وبلا '
      'أي تعديل في التلاوة. تجلب كل آية ملفاً مفرداً من حزمة '
      'إصدار المصدر نفسه وتخزن مؤقتاً على الهاتف، فإن تعذر '
      'بثّت مقطعاً من ملف السورة الكامل على archive.org '
      'بتوقيتات المصدر نفسه، فيبدأ المشغل من أول الآية '
      'ويقف عند آخرها.';

  /// سبب تعطيل تنزيل الآية المفردة مكتوباً بصدق: بالمقطع الحي
  /// لا يوجد ملف آية مفرد ينزّل كما هو، ولا نقصّ الصوت في
  /// التطبيق ادعاءً بملف المصدر، ولا نقدّم ملف سورة كاملاً
  /// (البقرة وحدها 113–247MB بحسب الشيخ) على أنه تنزيل آية.
  /// يفعّل التنزيل إن رفعت مرآة الملفات المفردة يوماً.
  static const String ayahDownloadBlockReason =
      'تنزيل الآية المفردة إلى تخزين الهاتف غير متاح الآن: '
      'ملف الآية يجلب من حزمة المصدر للتشغيل ويخزن مؤقتاً '
      'داخل التطبيق وحده، ولا يصدّر إلى مجلدات الهاتف العامة، '
      'ولا نقصّ التلاوة ادعاءً بملف المصدر. '
      'البث والتكرار يعملان كما هما.';
}

/// عدد آيات كل سورة بترتيب المصحف، مجموعه 6,236. به يتحقق
/// بنّاء الروابط والتوقيتات من كل آية وبسملة قبل تركيب أي رابط
/// أو قبول أي توقيت، فلا رابط ولا مقطع لآية غير موجودة أبداً.
const List<int> kSurahAyahCounts = <int>[
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, //
  123, 111, 43, 52, 99, 128, 111, 110, 98, 135, //
  112, 78, 118, 64, 77, 227, 93, 88, 69, 60, //
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85, //
  54, 53, 89, 59, 37, 35, 38, 29, 18, 45, //
  60, 49, 62, 55, 78, 96, 29, 22, 24, 13, //
  14, 11, 11, 18, 12, 12, 30, 52, 52, 44, //
  28, 28, 20, 56, 40, 31, 50, 40, 46, 42, //
  29, 19, 36, 25, 22, 17, 19, 26, 30, 20, //
  15, 21, 11, 8, 8, 19, 5, 8, 8, 11, //
  11, 8, 3, 9, 5, 4, 7, 3, 6, 3, //
  5, 4, 5, 6,
];

/// أسماء السور كما هي حرفياً في أسماء ملفات عنصر حاج علي على
/// archive.org (`001 - الفاتحة.mp3`)، عدّت من بيانات العنصر
/// نفسه وفحصت الـ114 كلها؛ تختلف عن أسماء العرض في سورة 84
/// وحدها: «الإنشقاق» في اسم الملف لا «الانشقاق». مكررة هنا
/// عمداً لأن كتالوج القراء يستورد هذا الملف، فاستيراده منه
/// دائري، واختبار يقارن القائمتين فلا تنحرفان بصمت.
const List<String> kAyahSurahFileNames = <String>[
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

/// يتحقق أن السورة والآية موجودتان فعلاً، والآية 0 هي البسملة
/// حيث توجد. يرمي [ArgumentError] لغير الموجود.
void _validateAyah(int surahNumber, int ayahNumber) {
  if (surahNumber < 1 || surahNumber > 114) {
    throw ArgumentError.value(
      surahNumber,
      'surahNumber',
      'رقم السورة بين 1 و114',
    );
  }
  final int count = kSurahAyahCounts[surahNumber - 1];
  if (ayahNumber == 0) {
    if (!AyahAudioMirror.hasBasmala(surahNumber)) {
      throw ArgumentError.value(
        ayahNumber,
        'ayahNumber',
        'لا بسملة مفردة لسورة $surahNumber',
      );
    }
  } else if (ayahNumber < 1 || ayahNumber > count) {
    throw ArgumentError.value(
      ayahNumber,
      'ayahNumber',
      'آيات سورة $surahNumber بين 1 و$count',
    );
  }
}

String _paddedSurah(int surahNumber) => surahNumber.toString().padLeft(3, '0');

/// اسم ملف السورة الكامل في عنصر الشيخ على archive.org:
/// طاهر وحسين `SSS.mp3`، وحاج علي `SSS - <اسم السورة>.mp3`
/// بأسماء [kAyahSurahFileNames] حرفياً (84 «الإنشقاق»).
String surahFileName(AyahTeacher teacher, int surahNumber) {
  if (surahNumber < 1 || surahNumber > 114) {
    throw ArgumentError.value(
      surahNumber,
      'surahNumber',
      'رقم السورة بين 1 و114',
    );
  }
  final String padded = _paddedSurah(surahNumber);
  return switch (teacher) {
    AyahTeacher.hajali =>
      '$padded - ${kAyahSurahFileNames[surahNumber - 1]}.mp3',
    AyahTeacher.taher || AyahTeacher.halim => '$padded.mp3',
  };
}

/// رابط ملف السورة الكامل على archive.org بلا مفاتيح، مشفراً
/// اسم الملف العربي ترميز URL. archive.org يرد على طلبات
/// Range بصوت، فيقفز المشغل لبداية الآية ويبث منها بلا تنزيل
/// السورة كلها. لعبد الحليم خادمه المباشر المفحوص أولاً
/// لثقل ملفاته (انظر [AyahTeacher.directBaseUrl])، وبديله
/// القانوني [canonicalSurahFileUrl] يجربه محرك الصوت إن
/// تعذر المباشر.
String surahFileUrl(AyahTeacher teacher, int surahNumber) {
  final String file = Uri.encodeComponent(
    surahFileName(teacher, surahNumber),
  );
  final String? direct = teacher.directBaseUrl;
  if (direct != null) {
    return '$direct$file';
  }
  return 'https://archive.org/download/${teacher.archiveItem}/$file';
}

/// رابط ملف السورة القانوني عبر تحويل archive.org دائماً،
/// بديلاً موثقاً إن تعذر الخادم المباشر أو انتقل العنصر.
String canonicalSurahFileUrl(AyahTeacher teacher, int surahNumber) =>
    'https://archive.org/download/${teacher.archiveItem}/'
    '${Uri.encodeComponent(surahFileName(teacher, surahNumber))}';

/// رابطا توقيتات الشيخ من وسم v1.0 المثبت بترتيب المحاولة:
/// raw أساسي وjsDelivr بديل، بالبايتات نفسها وبلا مفاتيح.
/// الوسم لا فرع main حتى لا تنحرف التوقيتات عن الصوت. تجلب
/// مرة واحدة (141–144KB) وتخزن محلياً وتتحقق قبل الاستعمال
/// في بوابة الصوت.
List<String> timingsUrls(AyahTeacher teacher) => <String>[
      'https://raw.githubusercontent.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah/v1.0/timings/${teacher.mirrorId}.json',
      'https://cdn.jsdelivr.net/gh/Dafa-Alla/sudanese-reciters-ayah-by-ayah@v1.0/timings/${teacher.mirrorId}.json',
    ];

/// مقطع آية واحدة حي: رابط ملف السورة الكامل وبداية الآية
/// ونهايتها داخله من توقيتات المصدر (الآية 0 هي البسملة حيث
/// توجد). المشغل يقفز إلى [start] ويقف أو يكرر عند [end] عبر
/// `AudioTrack.clipStart/clipEnd`؛ لا يعتمد على `#t=` في الرابط
/// لأن المشغل الأصلي قد يتجاهل جزء الرابط.
@immutable
class AyahSegment {
  const AyahSegment({
    required this.teacher,
    required this.surahNumber,
    required this.ayahNumber,
    required this.surahUrl,
    required this.start,
    required this.end,
  });

  final AyahTeacher teacher;
  final int surahNumber;

  /// رقم الآية، و0 للبسملة حيث توجد.
  final int ayahNumber;

  /// رابط ملف السورة الكامل الذي يبث منه المقطع.
  final String surahUrl;

  /// بداية الآية داخل ملف السورة.
  final Duration start;

  /// نهاية الآية داخل ملف السورة، بعد [start] دائماً.
  final Duration end;

  /// مدة المقطع وحده.
  Duration get duration => end - start;

  @override
  bool operator ==(Object other) =>
      other is AyahSegment &&
      other.teacher == teacher &&
      other.surahNumber == surahNumber &&
      other.ayahNumber == ayahNumber &&
      other.surahUrl == surahUrl &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode =>
      Object.hash(teacher, surahNumber, ayahNumber, surahUrl, start, end);

  @override
  String toString() =>
      'AyahSegment(${teacher.mirrorId} $surahNumber:$ayahNumber '
      '$start-$end)';
}

/// توقيتات شيخ واحد محللة ومتحقق منها كاملة قبل أي استعمال:
/// المعرّف والوحدة وعنصر archive.org يطابقون الشيخ، و114 سورة
/// و6,236 آية و112 بسملة بأعداد المصحف، وكل مقطع بداية قبل
/// نهاية ومتسلسل لا يرجع للخلف، وبصمات MD5 لملفات السور الـ114
/// موجودة بصيغتها. أي خلل يرمي [FormatException] فلا يبث مقطع
/// من توقيتات ناقصة أو لشيخ آخر أو لعنصر آخر.
class AyahTimings {
  AyahTimings._(this.teacher, this._segments, this._bySurah);

  /// يحلل نص JSON توقيتات [teacher] ويتحقق منه كاملاً.
  factory AyahTimings.parse(AyahTeacher teacher, String jsonText) {
    final Object? decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('توقيتات الآية ليست كائن JSON');
    }
    if (decoded['id'] != teacher.mirrorId) {
      throw FormatException(
        'معرّف التوقيتات ${decoded['id']} لا يطابق ${teacher.mirrorId}',
      );
    }
    if (decoded['unit'] != 'seconds') {
      throw FormatException('وحدة التوقيتات ${decoded['unit']} ليست ثواني');
    }
    final Object? source = decoded['source'];
    if (source is! Map<String, dynamic> ||
        source['archive_org_item'] != teacher.archiveItem) {
      throw const FormatException(
        'عنصر archive.org في التوقيتات لا يطابق عنصر الشيخ',
      );
    }
    final Object? fileMd5 = source['file_md5'];
    if (fileMd5 is! Map<String, dynamic> || fileMd5.length != 114) {
      throw const FormatException('بصمات ملفات السور ليست 114');
    }
    final RegExp md5Pattern = RegExp(r'^[0-9a-f]{32}$');
    for (int surah = 1; surah <= 114; surah++) {
      final Object? md5 = fileMd5[_paddedSurah(surah)];
      if (md5 is! String || !md5Pattern.hasMatch(md5)) {
        throw FormatException('بصمة ملف سورة $surah ناقصة أو فاسدة');
      }
    }
    final Object? suras = decoded['suras'];
    if (suras is! Map<String, dynamic> || suras.length != 114) {
      throw const FormatException('سور التوقيتات ليست 114');
    }
    final Map<String, AyahSegment> segments = <String, AyahSegment>{};
    final Map<int, List<AyahSegment>> bySurah = <int, List<AyahSegment>>{};
    int ayahCount = 0;
    int basmalaCount = 0;
    for (int surah = 1; surah <= 114; surah++) {
      final Object? sura = suras[_paddedSurah(surah)];
      if (sura is! Map<String, dynamic>) {
        throw FormatException('سورة $surah غائبة من التوقيتات');
      }
      final Object? ayat = sura['ayat'];
      final int expected = kSurahAyahCounts[surah - 1];
      if (ayat is! Map<String, dynamic> || ayat.length != expected) {
        throw FormatException(
          'آيات سورة $surah في التوقيتات ليست $expected',
        );
      }
      final bool expectBasmala = AyahAudioMirror.hasBasmala(surah);
      final Object? basmala = sura['basmala'];
      if (expectBasmala != (basmala != null)) {
        throw FormatException(
          expectBasmala
              ? 'بسملة سورة $surah غائبة من التوقيتات'
              : 'بسملة مفردة زائدة لسورة $surah في التوقيتات',
        );
      }
      Duration previousEnd = Duration.zero;
      void addSegment(int ayah, Object? raw) {
        if (raw is! List<dynamic> || raw.length != 2) {
          throw FormatException('توقيت $surah:$ayah ليس بداية ونهاية');
        }
        final Object? rawStart = raw[0];
        final Object? rawEnd = raw[1];
        if (rawStart is! num ||
            rawEnd is! num ||
            !rawStart.isFinite ||
            !rawEnd.isFinite) {
          throw FormatException('توقيت $surah:$ayah ليس عدداً');
        }
        final Duration start =
            Duration(milliseconds: (rawStart * 1000).round());
        final Duration end = Duration(milliseconds: (rawEnd * 1000).round());
        if (start < Duration.zero || end <= start) {
          throw FormatException('توقيت $surah:$ayah نهاية قبل بداية');
        }
        if (start < previousEnd) {
          throw FormatException('توقيت $surah:$ayah يرجع للخلف');
        }
        previousEnd = end;
        final AyahSegment segment = AyahSegment(
          teacher: teacher,
          surahNumber: surah,
          ayahNumber: ayah,
          surahUrl: surahFileUrl(teacher, surah),
          start: start,
          end: end,
        );
        segments['$surah:$ayah'] = segment;
        (bySurah[surah] ??= <AyahSegment>[]).add(segment);
      }

      if (basmala != null) {
        addSegment(0, basmala);
        basmalaCount++;
      }
      for (int ayah = 1; ayah <= expected; ayah++) {
        if (!ayat.containsKey('$ayah')) {
          throw FormatException('آية $surah:$ayah غائبة من التوقيتات');
        }
        addSegment(ayah, ayat['$ayah']);
        ayahCount++;
      }
    }
    if (ayahCount != AyahAudioMirror.totalAyahs ||
        basmalaCount != AyahAudioMirror.totalBasmalas) {
      throw FormatException(
        'مجموع التوقيتات $ayahCount آية و$basmalaCount بسملة، '
        'والمطلوب 6236 و112',
      );
    }
    return AyahTimings._(teacher, segments, bySurah);
  }

  /// الشيخ صاحب التوقيتات.
  final AyahTeacher teacher;

  final Map<String, AyahSegment> _segments;
  final Map<int, List<AyahSegment>> _bySurah;

  /// عدد السور المتحقق منها: 114 دائماً بعد نجاح التحليل.
  int get surahCount => 114;

  /// عدد الآيات المتحقق منها: 6,236 دائماً بعد نجاح التحليل.
  int get ayahCount => AyahAudioMirror.totalAyahs;

  /// عدد البسملات المتحقق منها: 112 دائماً بعد نجاح التحليل.
  int get basmalaCount => AyahAudioMirror.totalBasmalas;

  /// مقطع آية واحدة (أو البسملة برقم 0 حيث توجد). يرمي
  /// [ArgumentError] لآية غير موجودة.
  AyahSegment segment(int surahNumber, int ayahNumber) {
    _validateAyah(surahNumber, ayahNumber);
    final AyahSegment? found = _segments['$surahNumber:$ayahNumber'];
    if (found == null) {
      // لا يحدث بعد تحقق التحليل الكامل، ويرمى بصدق إن حدث.
      throw StateError('لا مقطع $surahNumber:$ayahNumber في التوقيتات');
    }
    return found;
  }

  /// الآية الجارية عند [position] داخل ملف سورة كاملة يبثّ
  /// كله (لا مقطع آية): آخر مقطع بدأ قبل الموضع أو عنده،
  /// والبسملة برقم 0 قبل الآية الأولى حيث توجد. قبل أول
  /// مقطع يعيد أول مقطع، وبعد آخر آية يعيدها هي، فتتابع
  /// الواجهة آية حقيقية دائماً ما دام الصوت من ملف الشيخ.
  /// يرمي [ArgumentError] لسورة غير موجودة.
  AyahSegment ayahAt(int surahNumber, Duration position) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(
        surahNumber,
        'surahNumber',
        'رقم السورة بين 1 و114',
      );
    }
    final List<AyahSegment> segments = _bySurah[surahNumber]!;
    AyahSegment current = segments.first;
    for (final AyahSegment segment in segments) {
      if (position < segment.start) {
        break;
      }
      current = segment;
    }
    return current;
  }

  /// كل مقاطع سورة بترتيبها، البسملة أولاً حيث توجد.
  List<AyahSegment> segmentsOf(int surahNumber) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(
        surahNumber,
        'surahNumber',
        'رقم السورة بين 1 و114',
      );
    }
    return List<AyahSegment>.unmodifiable(_bySurah[surahNumber]!);
  }
}

/// بنّاء روابط مرآة ملفات الآية المفردة المستقبلية: قاعدة
/// أساسية وبديلة قابلتان للضبط، بلا مفاتيح وبلا ترويسات خاصة.
///
/// الشجرة (19,044 ملفاً) لم ترفع بعد وروابطها ترد 404 اليوم،
/// فهذا عقد مستقبلي يفعّل إن رفعت يوماً، والبث الحالي من
/// [AyahSegment] الحي لا من هنا. لا تحذف ولا تدّع أنها تعمل.
class AyahAudioMirror {
  const AyahAudioMirror({
    this.baseUrl = defaultBaseUrl,
    this.fallbackBaseUrl = defaultFallbackBaseUrl,
  });

  /// المرآة كما تضبط وقت البناء:
  /// `--dart-define=AYAH_MIRROR_BASE_URL=...` وبديلها
  /// `AYAH_MIRROR_FALLBACK_BASE_URL`، وإلا الافتراضيان تحت.
  factory AyahAudioMirror.fromEnvironment() {
    return const AyahAudioMirror(
      baseUrl: String.fromEnvironment(
        'AYAH_MIRROR_BASE_URL',
        defaultValue: defaultBaseUrl,
      ),
      fallbackBaseUrl: String.fromEnvironment(
        'AYAH_MIRROR_FALLBACK_BASE_URL',
        defaultValue: defaultFallbackBaseUrl,
      ),
    );
  }

  /// القاعدة الافتراضية: ملفات مستودع التطبيق العام الخام،
  /// إن رفعت الشجرة إليه يوماً.
  static const String defaultBaseUrl =
      'https://raw.githubusercontent.com/hazembabiker-2004/'
      'hamish-almoshaf/main/audio/ayah';

  /// البديل الموثق: jsDelivr يخدم ملفات المستودع العام نفسه
  /// من فرع main إن رفعت، فيعمل إن تعذر الخام ولا يحتاج مفتاحاً.
  static const String defaultFallbackBaseUrl =
      'https://cdn.jsdelivr.net/gh/hazembabiker-2004/'
      'hamish-almoshaf@main/audio/ayah';

  /// مجموع ملفات القارئ الواحد: 6,236 آية + 112 بسملة.
  static const int filesPerTeacher = 6348;
  static const int totalAyahs = 6236;
  static const int totalBasmalas = 112;

  /// قاعدة الروابط الأساسية بلا شرطة أخيرة.
  final String baseUrl;

  /// قاعدة البديل، أو فارغة لتعطيل البديل.
  final String fallbackBaseUrl;

  static String _trimmed(String base) =>
      base.endsWith('/') ? base.substring(0, base.length - 1) : base;

  /// هل للسورة بسملة مفردة؟ كل السور عدا الفاتحة (بسملتها
  /// آيتها الأولى) والتوبة (لا بسملة في أولها): 112 بسملة.
  static bool hasBasmala(int surahNumber) {
    RangeError.checkValueInInterval(surahNumber, 1, 114, 'surahNumber');
    return surahNumber != 1 && surahNumber != 9;
  }

  /// اسم ملف الآية `SSSAAA.mp3`؛ الآية 0 هي البسملة `SSS000`
  /// حيث توجد. يرمي [ArgumentError] لسورة أو آية غير موجودة،
  /// فلا يتركب رابط مخمّن أبداً.
  static String fileName(int surahNumber, int ayahNumber) {
    _validateAyah(surahNumber, ayahNumber);
    final String ayah = ayahNumber.toString().padLeft(3, '0');
    return '${_paddedSurah(surahNumber)}$ayah.mp3';
  }

  /// رابط بث آية واحدة (أو بسملة برقم 0) من القاعدة الأساسية،
  /// إن رفعت المرآة يوماً.
  String ayahUrl(AyahTeacher teacher, int surahNumber, int ayahNumber) {
    return '${_trimmed(baseUrl)}/${teacher.mirrorId}/'
        '${fileName(surahNumber, ayahNumber)}';
  }

  /// رابط الآية نفسها من البديل، أو `null` إن عطّل البديل.
  String? fallbackAyahUrl(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) {
    if (fallbackBaseUrl.trim().isEmpty) {
      return null;
    }
    return '${_trimmed(fallbackBaseUrl)}/${teacher.mirrorId}/'
        '${fileName(surahNumber, ayahNumber)}';
  }

  /// رابطا الآية بترتيب المحاولة: الأساسي ثم البديل إن وجد
  /// واختلف عنه.
  List<String> ayahUrls(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) {
    final String primary = ayahUrl(teacher, surahNumber, ayahNumber);
    final String? fallback = fallbackAyahUrl(teacher, surahNumber, ayahNumber);
    return <String>[
      primary,
      if (fallback != null && fallback != primary) fallback,
    ];
  }

  /// روابط آيات سورة كاملة بترتيبها، تسبقها البسملة حيث توجد
  /// إن طلبت، لتنزيل اختياري آية آية إلى ذاكرة الهاتف العامة
  /// إن رفعت المرآة يوماً.
  List<String> surahAyahUrls(
    AyahTeacher teacher,
    int surahNumber, {
    bool includeBasmala = true,
  }) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(
        surahNumber,
        'surahNumber',
        'رقم السورة بين 1 و114',
      );
    }
    final int count = kSurahAyahCounts[surahNumber - 1];
    return <String>[
      if (includeBasmala && hasBasmala(surahNumber))
        ayahUrl(teacher, surahNumber, 0),
      for (int ayah = 1; ayah <= count; ayah++)
        ayahUrl(teacher, surahNumber, ayah),
    ];
  }
}

/// مرآة التطبيق المضبوطة وقت البناء، عقد مستقبلي إن رفعت
/// الشجرة يوماً؛ البث الحالي لا يستعملها.
final AyahAudioMirror kAyahAudioMirror = AyahAudioMirror.fromEnvironment();
