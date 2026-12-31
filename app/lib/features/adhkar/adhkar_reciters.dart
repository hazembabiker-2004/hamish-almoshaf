/// قراء أذكار حقيقيون بجانب متحدثي نطق الهاتف: تسجيلات
/// بشرية لكل ذكر على حدة من مصدرين موثقين، يختار المستخدم
/// قارئه فيسمع الذكر بصوته داخل التطبيق، وينزّل تسجيلات
/// من يسمح مصدره بالتنزيل للاستعمال بلا إنترنت.
///
/// الحقوق بصدق، وتفصيلها في ADHKAR_RECITERS_SOURCES.md:
/// - محمد جمعة (OpenDua): رخصة CC BY 4.0 صريحة من صفحة
///   ترخيص الصوت الرسمية، تسمح بالبث والاستضافة والتضمين
///   في تطبيق والتنزيل للاستعمال بلا إنترنت بشرط النسبة
///   «Recitation by Muhammad Jumah for OpenDua» وذكر
///   الرخصة ورابطها، بلا إيحاء بتأييد.
/// - حمد الدريهم (hisnmuslim.com موقع كتاب حصن المسلم):
///   لا ترخيص إعادة نشر أو تنزيل منشور وجد للمصدر، فصوته
///   استماع داخل التطبيق من موقع الكتاب وحده، بلا زر
///   تنزيل وبلا ادعاء رخصة، ونسبته ظاهرة للمستخدم.
///
/// ربط كل ذكر برقمه في «حصن المسلم» تحقق نصاً بنص من
/// بيانات OpenDua الرسمية في 2026-12-31، وروابط القارئين
/// كلها فحصت حية في اليوم نفسه (107 روابط، كلها 206
/// audio/mpeg بطلب Range). ما لا مقابل له في حصن المسلم
/// من أذكار التطبيق لا يربط بتسجيل قريب المعنى، بل يبقى
/// على نطق الهاتف مع إعلان صادق للمستخدم.
library;

/// مرجع ذكر التطبيق في «حصن المسلم»: رقم الذكر في الكتاب،
/// وجزؤه عند اختلاف صيغة الصباح عن المساء (1 صباحاً و2
/// مساءً كما في ملفات OpenDua)، وكون التسجيل يجمع السور
/// الثلاث (الإخلاص والفلق والناس) كما في الكتاب.
final class HisnDhikrRef {
  const HisnDhikrRef(this.number, {this.part, this.combinedMuawwidhat = false});

  /// رقم الذكر في «حصن المسلم».
  final int number;

  /// 1 لصيغة الصباح و2 لصيغة المساء، وnull لصيغة واحدة.
  final int? part;

  /// التسجيل يجمع الإخلاص والفلق والناس في ملف واحد.
  final bool combinedMuawwidhat;
}

/// خريطة أذكار التطبيق (بمعرفها في adhkar.json) إلى رقمها
/// في «حصن المسلم». الغائب منها 17 ذكراً لا مقابل مباشر
/// له في الكتاب (46، 51، 67، 68، 69، 72، 73، 76، 78،
/// 81، 82، 85، 86، 87، 91، 92، 96) فيبقى على نطق
/// الهاتف، ولا يخترع له تسجيل.
const Map<int, HisnDhikrRef> kDhikrHisnRefs = <int, HisnDhikrRef>{
  // أذكار الصباح 1..21 (باب الصباح والمساء 75..98).
  1: HisnDhikrRef(75),
  2: HisnDhikrRef(96),
  3: HisnDhikrRef(90, part: 1),
  4: HisnDhikrRef(77, part: 1),
  5: HisnDhikrRef(79),
  6: HisnDhikrRef(95),
  7: HisnDhikrRef(91),
  8: HisnDhikrRef(94),
  9: HisnDhikrRef(92),
  10: HisnDhikrRef(80, part: 1),
  11: HisnDhikrRef(78, part: 1),
  12: HisnDhikrRef(82),
  13: HisnDhikrRef(85),
  14: HisnDhikrRef(81, part: 1),
  15: HisnDhikrRef(86),
  16: HisnDhikrRef(83),
  17: HisnDhikrRef(87),
  18: HisnDhikrRef(76, combinedMuawwidhat: true),
  19: HisnDhikrRef(76, combinedMuawwidhat: true),
  20: HisnDhikrRef(76, combinedMuawwidhat: true),
  21: HisnDhikrRef(88),
  // أذكار المساء 22..40، صيغة المساء عند اختلافها.
  22: HisnDhikrRef(75),
  23: HisnDhikrRef(97),
  24: HisnDhikrRef(90, part: 2),
  25: HisnDhikrRef(77, part: 2),
  26: HisnDhikrRef(79),
  27: HisnDhikrRef(91),
  28: HisnDhikrRef(94),
  29: HisnDhikrRef(92),
  30: HisnDhikrRef(80, part: 2),
  31: HisnDhikrRef(78, part: 2),
  32: HisnDhikrRef(82),
  33: HisnDhikrRef(85),
  34: HisnDhikrRef(81, part: 2),
  35: HisnDhikrRef(86),
  36: HisnDhikrRef(83),
  37: HisnDhikrRef(87),
  38: HisnDhikrRef(76, combinedMuawwidhat: true),
  39: HisnDhikrRef(76, combinedMuawwidhat: true),
  40: HisnDhikrRef(76, combinedMuawwidhat: true),
  // أذكار بعد الصلاة 41..54.
  41: HisnDhikrRef(71),
  42: HisnDhikrRef(67),
  43: HisnDhikrRef(66),
  44: HisnDhikrRef(59),
  45: HisnDhikrRef(60),
  47: HisnDhikrRef(58),
  48: HisnDhikrRef(104),
  49: HisnDhikrRef(69),
  50: HisnDhikrRef(68),
  52: HisnDhikrRef(73),
  53: HisnDhikrRef(70, combinedMuawwidhat: true),
  54: HisnDhikrRef(72),
  // أذكار النوم 55..66.
  55: HisnDhikrRef(101),
  56: HisnDhikrRef(100),
  57: HisnDhikrRef(111),
  58: HisnDhikrRef(105),
  59: HisnDhikrRef(102),
  60: HisnDhikrRef(106),
  61: HisnDhikrRef(108),
  62: HisnDhikrRef(103),
  63: HisnDhikrRef(107),
  64: HisnDhikrRef(99, combinedMuawwidhat: true),
  65: HisnDhikrRef(99, combinedMuawwidhat: true),
  66: HisnDhikrRef(104),
  // الاستغفار والتوبة: ما له مقابل في الكتاب وحده.
  70: HisnDhikrRef(96),
  71: HisnDhikrRef(57),
  74: HisnDhikrRef(79),
  75: HisnDhikrRef(121),
  77: HisnDhikrRef(263),
  79: HisnDhikrRef(124),
  80: HisnDhikrRef(250),
  // الرقية الشرعية: ما له مقابل في الكتاب وحده.
  83: HisnDhikrRef(101),
  84: HisnDhikrRef(75),
  88: HisnDhikrRef(97),
  89: HisnDhikrRef(146),
  90: HisnDhikrRef(243),
  93: HisnDhikrRef(76, combinedMuawwidhat: true),
  94: HisnDhikrRef(148),
  95: HisnDhikrRef(113),
};

/// قارئ أذكار حقيقي بمصدره وحقوقه كما تعرض للمستخدم.
final class AdhkarReciter {
  const AdhkarReciter({
    required this.id,
    required this.name,
    required this.sourceName,
    required this.attribution,
    required this.rightsNote,
    required this.downloadAllowed,
    required this.coversEveningVariants,
  });

  /// معرف ثابت يحفظ به اختيار المستخدم على هاتفه.
  final String id;

  /// اسم القارئ كما يعرض.
  final String name;

  /// اسم مصدر التسجيلات.
  final String sourceName;

  /// نسبة التسجيل كما يطلبها مصدره، ظاهرة للمستخدم.
  final String attribution;

  /// حقوق المصدر بصدق كما تعرض تحت القارئ.
  final String rightsNote;

  /// التنزيل للاستعمال بلا إنترنت مسموح من المصدر صراحة.
  final bool downloadAllowed;

  /// عنده تسجيل مستقل لصيغة المساء عند اختلافها عن الصباح.
  /// من لا يملكه لا يشغل تسجيل الصباح على ذكر مسائي، بل
  /// يبقى ذلك الذكر على نطق الهاتف بإعلان صادق.
  final bool coversEveningVariants;

  /// رابط تسجيل [ref] عند هذا القارئ، أو null إن لم يغطه.
  Uri? audioUri(HisnDhikrRef ref) {
    if (ref.part == 2 && !coversEveningVariants) {
      return null;
    }
    return switch (id) {
      'muhammad-jumah' => Uri.parse(
          'https://audio.opendua.org/hisn/v0.0.3/'
          'OD-${ref.number.toString().padLeft(3, '0')}'
          '${ref.part == null ? '' : '-${ref.part}'}.mp3',
        ),
      'hamad-al-durayhim' => Uri.parse(
          'https://www.hisnmuslim.com/audio/ar/${ref.number}.mp3',
        ),
      _ => null,
    };
  }

  /// اسم ملف التسجيل المنزل على الهاتف، ثابت لكل ذكر.
  String fileName(HisnDhikrRef ref) =>
      '${id}_${ref.number}${ref.part == null ? '' : '-${ref.part}'}.mp3';

  /// هل لهذا القارئ تسجيل للذكر [dhikrId] من أذكار التطبيق؟
  bool coversDhikr(int dhikrId) {
    final HisnDhikrRef? ref = kDhikrHisnRefs[dhikrId];
    return ref != null && audioUri(ref) != null;
  }

  /// عدد أذكار التطبيق الـ96 التي يغطيها هذا القارئ فعلاً.
  int get coveredCount => kDhikrHisnRefs.keys.where(coversDhikr).length;

  /// كل تسجيلاته المميزة لأذكار التطبيق، للتنزيل الكامل
  /// بلا تكرار ملف يخدم أكثر من ذكر.
  List<HisnDhikrRef> get distinctRefs {
    final Set<String> seen = <String>{};
    final List<HisnDhikrRef> refs = <HisnDhikrRef>[];
    for (final HisnDhikrRef ref in kDhikrHisnRefs.values) {
      if (audioUri(ref) == null) {
        continue;
      }
      if (seen.add(fileName(ref))) {
        refs.add(ref);
      }
    }
    return refs;
  }
}

/// قراء الأذكار الحقيقيون، بجانب متحدثي نطق الهاتف لا
/// بدلاً عنهم.
const List<AdhkarReciter> kAdhkarReciters = <AdhkarReciter>[
  AdhkarReciter(
    id: 'muhammad-jumah',
    name: 'محمد جمعة',
    sourceName: 'OpenDua',
    attribution: 'Recitation by Muhammad Jumah for OpenDua.',
    rightsNote: 'تسجيلات مرخصة CC BY 4.0 من OpenDua: الاستماع '
        'والتنزيل للاستعمال بلا إنترنت مسموحان بشرط النسبة. '
        'الرخصة: https://creativecommons.org/licenses/by/4.0/',
    downloadAllowed: true,
    coversEveningVariants: true,
  ),
  AdhkarReciter(
    id: 'hamad-al-durayhim',
    name: 'حمد الدريهم',
    sourceName: 'حصن المسلم hisnmuslim.com',
    attribution: 'قراءة حمد الدريهم من موقع كتاب حصن المسلم '
        'hisnmuslim.com.',
    rightsNote: 'الاستماع داخل التطبيق من موقع الكتاب. لا '
        'ترخيص تنزيل أو إعادة نشر منشور للمصدر، فلا تنزيل '
        'لهذا القارئ ولا ادعاء رخصة.',
    downloadAllowed: false,
    coversEveningVariants: false,
  ),
];

/// القارئ بمعرفه، وnull لغير المعروف فيعود الاختيار لنطق
/// الهاتف.
AdhkarReciter? adhkarReciterById(String? id) {
  for (final AdhkarReciter reciter in kAdhkarReciters) {
    if (reciter.id == id) {
      return reciter;
    }
  }
  return null;
}
