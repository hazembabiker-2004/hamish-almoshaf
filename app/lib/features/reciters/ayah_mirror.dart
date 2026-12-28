/// عقد مرآة ملفات «آية آية» لبث تعلّم التلاوة: ملف mp3 مفرد
/// لكل آية يبثّ عند الطلب، لا حزمة تنزيل كبيرة على الهاتف.
///
/// المصدر الموثق: مشروع «تلاوات سودانية آية بآية»
/// (Dafa-Alla/sudanese-reciters-ayah-by-ayah) إصدار v1.0، ثلاثة
/// مشايخ، 6,348 ملفاً لكل قارئ (6,236 آية + 112 بسملة) بتسمية
/// `SSSAAA.mp3` والبسملة `SSS000.mp3`، 64kbps، مرخص
/// CC BY-NC-ND 4.0 وقفاً مجانياً غير تجاري مع النسبة وبلا
/// تعديل في التلاوة. المرآة نسخة حرفية من ملفات الإصدار بعد
/// تحقق بصمات SHA256SUMS؛ يجهزها `tool/mirror_ayah_audio.py`
/// ويرفعها حازم إلى مستودع التطبيق العام، فلا مفاتيح ولا
/// أسرار في أي رابط هنا.
///
/// القاعدة الافتراضية ملفات المستودع الخام، والبديل الموثق
/// jsDelivr على المستودع نفسه إن تعذرت الأولى، وكلتاهما
/// قابلة للضبط وقت البناء بـ`--dart-define` أو في الاختبار.
library;

/// مشايخ آية بآية الثلاثة بمعرّفات ملفاتهم في المصدر والمرآة.
enum AyahTeacher {
  hajali(
    mirrorId: 'hajali',
    reciterId: 'teacher-mohamed-othman-haj-ali',
    name: 'محمد عثمان حاج علي',
  ),
  taher(
    mirrorId: 'taher',
    reciterId: 'teacher-ahmed-mohamed-taher',
    name: 'أحمد محمد طاهر',
  ),
  halim(
    mirrorId: 'halim',
    reciterId: 'teacher-abdul-halim-hussein',
    name: 'عبد الحليم حسين',
  );

  const AyahTeacher({
    required this.mirrorId,
    required this.reciterId,
    required this.name,
  });

  /// مجلد القارئ في المرآة: `audio/ayah/<mirrorId>/SSSAAA.mp3`.
  final String mirrorId;

  /// معرّف الشيخ في كتالوج القراء ([kTeachers] في reciters_data).
  final String reciterId;

  /// اسم الشيخ كما ينسب في الواجهة والمصادر.
  final String name;

  /// الشيخ بمعرّف الكتالوج، أو `null` لمن ليس من الثلاثة.
  static AyahTeacher? byReciterId(String reciterId) {
    for (final AyahTeacher teacher in values) {
      if (teacher.reciterId == reciterId) {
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

  /// مستودع المصدر وإصداره الذي أخذت منه الملفات.
  static const String sourceUrl =
      'https://github.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah';
  static const String sourceRelease = 'v1.0';

  /// الترخيص: وقف مجاني غير تجاري، نسبة وبلا تعديل.
  static const String licenseName = 'CC BY-NC-ND 4.0';
  static const String licenseUrl =
      'https://creativecommons.org/licenses/by-nc-nd/4.0/deed.ar';

  /// نص النسبة الكامل الظاهر للمستخدم في لوح تعلّم التلاوة.
  static const String notice = 'تلاوة آية آية من مشروع تلاوات سودانية آية بآية '
      '(Dafa-Alla/sudanese-reciters-ayah-by-ayah، إصدار v1.0)، '
      'وقف لوجه الله مرخص CC BY-NC-ND 4.0: استعمال مجاني غير '
      'تجاري مع ذكر القارئ والمصدر، وبلا أي تعديل في التلاوة. '
      'تبثّ كل آية ملفاً مفرداً من مرآة التطبيق العامة.';
}

/// عدد آيات كل سورة بترتيب المصحف، مجموعه 6,236. به يتحقق
/// بنّاء الروابط من كل آية وبسملة قبل تركيب أي رابط، فلا رابط
/// لآية غير موجودة أبداً.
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

/// بنّاء روابط مرآة آية بآية: قاعدة أساسية وبديلة قابلتان
/// للضبط، بلا مفاتيح وبلا ترويسات خاصة.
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

  /// القاعدة الافتراضية: ملفات مستودع التطبيق العام الخام.
  static const String defaultBaseUrl =
      'https://raw.githubusercontent.com/hazembabiker-2004/'
      'hamish-almoshaf/main/audio/ayah';

  /// البديل الموثق: jsDelivr يخدم ملفات المستودع العام نفسه
  /// من فرع main، فيعمل إن تعذر الخام ولا يحتاج مفتاحاً.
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

  /// هل للسورة ملف بسملة مفرد؟ كل السور عدا الفاتحة (بسملتها
  /// آيتها الأولى) والتوبة (لا بسملة في أولها): 112 بسملة.
  static bool hasBasmala(int surahNumber) {
    RangeError.checkValueInInterval(surahNumber, 1, 114, 'surahNumber');
    return surahNumber != 1 && surahNumber != 9;
  }

  /// اسم ملف الآية `SSSAAA.mp3`؛ الآية 0 هي البسملة `SSS000`
  /// حيث توجد. يرمي [ArgumentError] لسورة أو آية غير موجودة،
  /// فلا يتركب رابط مخمّن أبداً.
  static String fileName(int surahNumber, int ayahNumber) {
    if (surahNumber < 1 || surahNumber > 114) {
      throw ArgumentError.value(
        surahNumber,
        'surahNumber',
        'رقم السورة بين 1 و114',
      );
    }
    final int count = kSurahAyahCounts[surahNumber - 1];
    if (ayahNumber == 0) {
      if (!hasBasmala(surahNumber)) {
        throw ArgumentError.value(
          ayahNumber,
          'ayahNumber',
          'لا ملف بسملة مفرد لسورة $surahNumber',
        );
      }
    } else if (ayahNumber < 1 || ayahNumber > count) {
      throw ArgumentError.value(
        ayahNumber,
        'ayahNumber',
        'آيات سورة $surahNumber بين 1 و$count',
      );
    }
    final String surah = surahNumber.toString().padLeft(3, '0');
    final String ayah = ayahNumber.toString().padLeft(3, '0');
    return '$surah$ayah.mp3';
  }

  /// رابط بث آية واحدة (أو بسملة برقم 0) من القاعدة الأساسية.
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
  /// إن طلبت، لتنزيل اختياري آية آية إلى ذاكرة الهاتف العامة.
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

/// مرآة التطبيق المضبوطة وقت البناء، يستعملها لوح المعلّم
/// وبوابة الصوت ما لم تمرر مرآة أخرى في الاختبار.
final AyahAudioMirror kAyahAudioMirror = AyahAudioMirror.fromEnvironment();
