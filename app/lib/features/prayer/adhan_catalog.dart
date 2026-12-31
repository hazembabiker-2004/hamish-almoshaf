/// كتالوج مؤذني الأذان: ١٤ تسجيلاً مختاراً بعناية يختار
/// المستخدم واحداً منها فينزّل صوته مرة واحدة إلى هاتفه،
/// ثم يعمل الأذان عند دخول وقت كل صلاة بلا إنترنت
/// نهائياً، ولا يدخل أي صوت في حجم التطبيق (حد ٢٥MB).
///
/// الترتيب بأمر حازم: مؤذنو مكة والمدينة والقدس أهم
/// أولاً، ثم الباقون بعدة صيغ (عام وفجر وجمعة ومغرب)
/// وتسجيلات حديثة لا قديمة. حذف من الثلاثين السابقين
/// غير الضروريين: القديم (١٩٨٥ و١٩٩٢ و٢٠٠٥)، والميداني
/// المشوش بأجواء سوق وحمام وبحر وشارع، والقصير الناقص،
/// ومكررات المدينة الواحدة. من اختار محذوفاً من قبل يبقى
/// صوته المنزّل يعمل من مساره المحفوظ حتى يختار غيره.
///
/// الحقوق بصدق: لا تسجيل لمؤذن مشهور بلا ترخيص واضح هنا.
/// كل تسجيل برخصة حرة معلنة في مصدره (CC0 أو ملكية عامة أو
/// CC BY أو CC BY-SA)، ومصدره ورخصته ورابط رخصته مكتوبة
/// في كل عنصر وتعرض للمستخدم في ورقة الاختيار. حيث لم يسمّ
/// المصدر المؤذن كتب «مؤذن غير مسمى في المصدر» ونسب
/// التسجيل لمكانه ومسجّله، بلا اختراع أسماء. بعضها تسجيلات
/// ميدانية من مساجد حقيقية قد تسمع فيها أجواء المكان،
/// وبعضها قصير، وحجم كل ملف ومدته معروضان قبل التنزيل.
///
/// روابط الباقين فحصت حية في ٢٠٢٦-١٢-٣٠، والجدد
/// (مكة والقدس وأسوان) تحقق مصدرها ورخصتها وحجمها
/// ومدتها من صفحة مصدرها في اليوم نفسه. التنزيل في
/// adhan_service.dart.
///
/// أذان مكة أولاً وأعيد فحصه في ٢٠٢٦-١٢-٣١: بحث في
/// Wikimedia Commons وFreesound وInternet Archive
/// وMasmaa عن تسجيل مكي أحدث كامل برخصة حرة موثقة،
/// فلم يوجد. أحدث ما وجد مقطع مسعى مكة ٢٠٢٦ برخصة
/// CC BY لكنه ١٩ ثانية من عبارة واحدة فليس أذاناً
/// كاملاً، وتسجيلات المؤذنين المشهورين في الأرشيف
/// بلا رخصة معلنة فلا تدخل. لذلك يبقى تسجيل الحرم
/// ٢٠١٣ أولاً: أذان كامل ٣:١٧ برخصة CC BY 3.0 منسوب
/// لمسجله Seyfula Islam، وهو أحدث تسجيل مكي كامل
/// بحقوق واضحة، ولا يدعى أنه تسجيل اليوم.
library;

/// مؤذن واحد في الكتالوج: اسمه أو مكانه، ومصدر تسجيله
/// وحقوقه، ورابط الصوت المباشر الذي ينزّل منه مرة واحدة.
final class AdhanMuezzin {
  const AdhanMuezzin({
    required this.id,
    required this.nameAr,
    required this.placeAr,
    required this.recorder,
    required this.sourceUrl,
    required this.audioUrl,
    required this.licenseName,
    required this.licenseUrl,
    required this.sizeBytes,
    required this.durationSeconds,
    this.noteAr = '',
    this.groupAr = 'صيغ وأصوات مختارة',
    this.formulaAr = 'أذان عام',
  });

  /// معرف ثابت يحفظ اختيار المستخدم به.
  final String id;

  /// الاسم المعروض: المؤذن إن سماه المصدر، وإلا مكانه.
  final String nameAr;

  /// مكان التسجيل كما يعرض.
  final String placeAr;

  /// من سجل أو رفع التسجيل، للإسناد الذي تطلبه الرخصة.
  final String recorder;

  /// صفحة المصدر الأصلية.
  final String sourceUrl;

  /// رابط الصوت المباشر المنزّل مرة واحدة.
  final String audioUrl;

  /// اسم الرخصة كما في المصدر.
  final String licenseName;

  /// رابط نص الرخصة.
  final String licenseUrl;

  /// حجم الملف التقريبي بالبايت كما في المصدر.
  final int sizeBytes;

  /// مدة التسجيل بالثواني كما في المصدر.
  final int durationSeconds;

  /// ملاحظة صادقة: قصر أو أجواء ميدانية أو أذان فجر.
  final String noteAr;

  /// مجموعة العرض في ورقة الاختيار.
  final String groupAr;

  /// صيغة الأذان: عام أو فجر أو جمعة أو مغرب.
  final String formulaAr;

  /// امتداد ملف الصوت من رابطه، لحفظه على الهاتف به.
  String get fileExtension {
    final String path = Uri.parse(audioUrl).path.toLowerCase();
    for (final String ext in <String>['mp3', 'ogg', 'oga', 'webm', 'wav']) {
      if (path.endsWith('.$ext')) {
        return ext;
      }
    }
    return 'mp3';
  }
}

const String _cc0 = 'https://creativecommons.org/publicdomain/zero/1.0/';
const String _pdMark = 'https://creativecommons.org/publicdomain/mark/1.0/';
const String _by3 = 'https://creativecommons.org/licenses/by/3.0/';
const String _by4 = 'https://creativecommons.org/licenses/by/4.0/';
const String _bySa4 = 'https://creativecommons.org/licenses/by-sa/4.0/';

/// المؤذنون الأربعة عشر: مكة والمدينة والقدس أولاً،
/// ثم صيغ وأصوات مختارة حديثة. الافتراضي المقترح عند
/// أول اختيار هو أذان الحرم المكي نفسه.
const List<AdhanMuezzin> adhanCatalog = <AdhanMuezzin>[
  AdhanMuezzin(
    id: 'makkah-haram',
    nameAr: 'الحرم المكي',
    placeAr: 'مكة المكرمة، المسجد الحرام، ٢٠١٣، مؤذن غير مسمى في المصدر',
    recorder: 'Seyfula Islam',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:Adhan,_Great_Mosque_of_Mecca_-_Jan_21,_2013.webm',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/transcoded/a/a7/Adhan%2C_Great_Mosque_of_Mecca_-_Jan_21%2C_2013.webm/Adhan%2C_Great_Mosque_of_Mecca_-_Jan_21%2C_2013.webm.240p.vp9.webm',
    licenseName: 'CC BY 3.0',
    licenseUrl: _by3,
    sizeBytes: 7880000,
    durationSeconds: 197,
    noteAr: 'أذان كامل من الحرم المكي (٣:١٧)، أحدث تسجيل مكي '
        'كامل برخصة حرة موثقة، صوته من تسجيل مرئي',
    groupAr: 'مكة والمدينة والقدس',
  ),
  AdhanMuezzin(
    id: 'madinah-prophet-mosque',
    nameAr: 'المسجد النبوي',
    placeAr: 'المدينة المنورة، مؤذن غير مسمى في المصدر',
    recorder: 'ejaz215',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/7/7c/33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg',
    licenseName: 'CC BY 3.0',
    licenseUrl: _by3,
    sizeBytes: 2974689,
    durationSeconds: 187,
    noteAr: 'تسجيل ميداني من داخل المسجد النبوي',
    groupAr: 'مكة والمدينة والقدس',
  ),
  AdhanMuezzin(
    id: 'jerusalem-old-city',
    nameAr: 'القدس، البلدة القديمة',
    placeAr: 'القدس، البلدة القديمة، ٢٠١٣، مؤذن غير مسمى في المصدر',
    recorder: 'Zabuhailo (Denis Nelubin)',
    sourceUrl: 'https://freesound.org/people/Zabuhailo/sounds/191866/',
    audioUrl: 'https://cdn.freesound.org/previews/191/191866_2580450-hq.mp3',
    licenseName: 'CC BY 4.0',
    licenseUrl: _by4,
    sizeBytes: 1744000,
    durationSeconds: 109,
    noteAr: 'أذان حي يسمع في البلدة القديمة، تسجيل ميداني',
    groupAr: 'مكة والمدينة والقدس',
  ),
  AdhanMuezzin(
    id: 'beautiful-adhan',
    nameAr: 'أذان جميل',
    placeAr: 'تسجيل استوديو، المؤذن غير مسمى في المصدر',
    recorder: 'Adam-synagda',
    sourceUrl: 'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/b/b0/Beautiful_adhan.ogg',
    licenseName: 'CC0 1.0',
    licenseUrl: _cc0,
    sizeBytes: 1229032,
    durationSeconds: 154,
  ),
  AdhanMuezzin(
    id: 'aaqib-azeez',
    nameAr: 'عاقب عزيز',
    placeAr: 'تسجيل استوديو',
    recorder: 'Atcovi',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/7/7d/The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3',
    licenseName: 'CC0 1.0',
    licenseUrl: _cc0,
    sizeBytes: 1448294,
    durationSeconds: 87,
  ),
  AdhanMuezzin(
    id: 'asim-javed',
    nameAr: 'عاصم جاويد',
    placeAr: 'أذان جمعة أول، ٢٠٢٤',
    recorder: 'Asim Javed',
    sourceUrl:
        'https://archive.org/details/icr-friday-prayer-1st-adhan-17th-may-2024-9th-dhul-qadah-1445-by-asim-javed',
    audioUrl:
        'https://archive.org/download/icr-friday-prayer-1st-adhan-17th-may-2024-9th-dhul-qadah-1445-by-asim-javed/ICR_Friday_Prayer_1st_Adhan_17th_May_2024_9th_Dhul_Qadah_1445_by_Asim_Javed.mp3',
    licenseName: 'CC0 1.0',
    licenseUrl: _cc0,
    sizeBytes: 2184121,
    durationSeconds: 220,
    formulaAr: 'أذان جمعة أول',
  ),
  AdhanMuezzin(
    id: 'fouad-adan-fajr',
    nameAr: 'فؤاد أدان',
    placeAr: 'أذان فجر',
    recorder: 'Adhan Fouad Adan',
    sourceUrl: 'https://archive.org/details/AdanAlfajrFouadAdan',
    audioUrl:
        'https://archive.org/download/AdanAlfajrFouadAdan/adan%20alfajr%20%20fouad%20adan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2742983,
    durationSeconds: 137,
    noteAr: 'بصيغة أذان الفجر',
    formulaAr: 'أذان فجر',
  ),
  AdhanMuezzin(
    id: 'doha-fajr',
    nameAr: 'الدوحة، فجر',
    placeAr: 'الدوحة، قطر، مؤذن غير مسمى في المصدر',
    recorder: 'Doha, Qatar',
    sourceUrl: 'https://archive.org/details/adhan.recordings.from.doha.qatar',
    audioUrl:
        'https://archive.org/download/adhan.recordings.from.doha.qatar/Adhan_Doha_Qatar_01_Fajr_Adhan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2901706,
    durationSeconds: 217,
    noteAr: 'بصيغة أذان الفجر',
    formulaAr: 'أذان فجر',
  ),
  AdhanMuezzin(
    id: 'doha-maghrib',
    nameAr: 'الدوحة، مغرب',
    placeAr: 'الدوحة، قطر، مؤذن غير مسمى في المصدر',
    recorder: 'Doha, Qatar',
    sourceUrl: 'https://archive.org/details/adhan.recordings.from.doha.qatar',
    audioUrl:
        'https://archive.org/download/adhan.recordings.from.doha.qatar/Adhan_Doha_Qatar_04_Maghrib_Adhan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2693329,
    durationSeconds: 199,
    formulaAr: 'أذان مغرب',
  ),
  AdhanMuezzin(
    id: 'andrewler',
    nameAr: 'أندرولر',
    placeAr: 'تسجيل ذاتي ٢٠٢٢',
    recorder: 'Andrewler',
    sourceUrl: 'https://commons.wikimedia.org/wiki/File:Azan.ogg',
    audioUrl: 'https://upload.wikimedia.org/wikipedia/commons/8/86/Azan.ogg',
    licenseName: 'CC BY-SA 4.0',
    licenseUrl: _bySa4,
    sizeBytes: 1473809,
    durationSeconds: 183,
  ),
  AdhanMuezzin(
    id: 'hassan-ii-casablanca',
    nameAr: 'مسجد الحسن الثاني',
    placeAr: 'الدار البيضاء، المغرب، مؤذن غير مسمى في المصدر',
    recorder: 'Fraguando',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:Llamada_a_oraci%C3%B3n_Mezquita_Hassan_II.wav',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/transcoded/9/9c/Llamada_a_oraci%C3%B3n_Mezquita_Hassan_II.wav/Llamada_a_oraci%C3%B3n_Mezquita_Hassan_II.wav.mp3',
    licenseName: 'CC BY-SA 4.0',
    licenseUrl: _bySa4,
    sizeBytes: 2953783,
    durationSeconds: 176,
    noteAr: 'تسجيل ميداني تسمع فيه أجواء البحر',
  ),
  AdhanMuezzin(
    id: 'klcc-kuala-lumpur',
    nameAr: 'مسجد KLCC',
    placeAr: 'كوالالمبور، ماليزيا، أذان ظهر',
    recorder: 'Bryce Fegley',
    sourceUrl: 'https://archive.org/details/AzanZhurMasjidKlcc',
    audioUrl:
        'https://archive.org/download/AzanZhurMasjidKlcc/CallToPrayer.mp3',
    licenseName: 'CC0 1.0',
    licenseUrl: _cc0,
    sizeBytes: 1868662,
    durationSeconds: 187,
    noteAr: 'تسجيل ميداني من حديقة المسجد',
    formulaAr: 'أذان ظهر',
  ),
  AdhanMuezzin(
    id: 'bishkek-jamal',
    nameAr: 'مسجد جمال',
    placeAr: 'بيشكيك، قيرغيزستان، رمضان ٢٠٢٤',
    recorder: 'elenaburtseva',
    sourceUrl: 'https://archive.org/details/aporee_63346_72880',
    audioUrl:
        'https://archive.org/download/aporee_63346_72880/namaz1311130324.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 3106768,
    durationSeconds: 142,
    noteAr: 'تسجيل ميداني',
  ),
  AdhanMuezzin(
    id: 'aswan-2026',
    nameAr: 'أسوان',
    placeAr: 'أسوان، مصر، مساء ٢٠٢٦، مؤذن غير مسمى في المصدر',
    recorder: 'Kevin Luce (kevp888)',
    sourceUrl: 'https://freesound.org/people/kevp888/sounds/885000/',
    audioUrl: 'https://cdn.freesound.org/previews/885/885000_9034501-hq.mp3',
    licenseName: 'CC BY 4.0',
    licenseUrl: _by4,
    sizeBytes: 3792000,
    durationSeconds: 237,
    noteAr: 'تسجيل حديث عالي الجودة أمام المسجد مساءً',
    formulaAr: 'أذان مساء',
  ),
];

/// المؤذن بمعرفه، أو null إن لم يوجد.
AdhanMuezzin? adhanMuezzinById(String id) {
  for (final AdhanMuezzin muezzin in adhanCatalog) {
    if (muezzin.id == id) {
      return muezzin;
    }
  }
  return null;
}
