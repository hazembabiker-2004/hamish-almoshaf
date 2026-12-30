/// كتالوج مؤذني الأذان: ٣٠ تسجيلاً مختلفاً يختار المستخدم
/// واحداً منها فينزّل صوته مرة واحدة إلى هاتفه، ثم يعمل
/// الأذان عند دخول وقت كل صلاة بلا إنترنت نهائياً، ولا
/// يدخل أي صوت في حجم التطبيق (حد ٢٥MB محفوظ).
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
/// فحصت الروابط المباشرة كلها حية بطلب نطاق جزئي أعاد
/// 206 في ٢٠٢٦-١٢-٣٠. التنزيل في adhan_service.dart.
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
const String _bySa3 = 'https://creativecommons.org/licenses/by-sa/3.0/';
const String _bySa4 = 'https://creativecommons.org/licenses/by-sa/4.0/';

/// المؤذنون الثلاثون، أولهم الافتراضي المقترح: تسجيل نقي
/// كامل برخصة CC0 من صانعه نفسه.
const List<AdhanMuezzin> adhanCatalog = <AdhanMuezzin>[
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
  ),
  AdhanMuezzin(
    id: 'sabah-fakhry',
    nameAr: 'صباح فخري',
    placeAr: 'حلب، سوريا، تسجيل ١٩٨٥',
    recorder: 'Sabah Fakhri',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:Call_to_prayer_by_Sabah_Fakhry.mp3',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/2/27/Call_to_prayer_by_Sabah_Fakhry.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2530742,
    durationSeconds: 158,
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
  ),
  AdhanMuezzin(
    id: 'moazzam-mirza',
    nameAr: 'معظم ميرزا',
    placeAr: 'أحمد آباد، الهند، أذان عشاء ٢٠١٣',
    recorder: 'Moazzam Mirza',
    sourceUrl: 'https://archive.org/details/IshaAzanByMoazzambegMirza07092013',
    audioUrl:
        'https://archive.org/download/IshaAzanByMoazzambegMirza07092013/Isha%20Azan%20by%20Moazzambeg%20Mirza%20(07-09-2013).ogg',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2906585,
    durationSeconds: 272,
  ),
  AdhanMuezzin(
    id: 'naif-isha',
    nameAr: 'نايف',
    placeAr: 'أذان عشاء ٢٠٠٩',
    recorder: 'sheikhmaahir',
    sourceUrl: 'https://archive.org/details/AzanNaifIshaAzan',
    audioUrl:
        'https://archive.org/download/AzanNaifIshaAzan/AzanNaifIshaAzan28thOct09.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 3791049,
    durationSeconds: 237,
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
    id: 'aishatu',
    nameAr: 'عائشة',
    placeAr: 'تسجيل ذاتي ٢٠٢٦',
    recorder: 'Aishatu98',
    sourceUrl: 'https://commons.wikimedia.org/wiki/File:Adhan.ogg',
    audioUrl: 'https://upload.wikimedia.org/wikipedia/commons/e/e7/Adhan.ogg',
    licenseName: 'CC0 1.0',
    licenseUrl: _cc0,
    sizeBytes: 338741,
    durationSeconds: 42,
    noteAr: 'تسجيل قصير',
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
  ),
  AdhanMuezzin(
    id: 'doha-dhuhr',
    nameAr: 'الدوحة، ظهر',
    placeAr: 'الدوحة، قطر، مؤذن غير مسمى في المصدر',
    recorder: 'Doha, Qatar',
    sourceUrl: 'https://archive.org/details/adhan.recordings.from.doha.qatar',
    audioUrl:
        'https://archive.org/download/adhan.recordings.from.doha.qatar/Adhan_Doha_Qatar_02_Dhuhr_Adhan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2419879,
    durationSeconds: 179,
  ),
  AdhanMuezzin(
    id: 'doha-asr',
    nameAr: 'الدوحة، عصر',
    placeAr: 'الدوحة، قطر، مؤذن غير مسمى في المصدر',
    recorder: 'Doha, Qatar',
    sourceUrl: 'https://archive.org/details/adhan.recordings.from.doha.qatar',
    audioUrl:
        'https://archive.org/download/adhan.recordings.from.doha.qatar/Adhan_Doha_Qatar_03_Asr_Adhan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2521361,
    durationSeconds: 187,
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
  ),
  AdhanMuezzin(
    id: 'doha-isha',
    nameAr: 'الدوحة، عشاء',
    placeAr: 'الدوحة، قطر، مؤذن غير مسمى في المصدر',
    recorder: 'Doha, Qatar',
    sourceUrl: 'https://archive.org/details/adhan.recordings.from.doha.qatar',
    audioUrl:
        'https://archive.org/download/adhan.recordings.from.doha.qatar/Adhan_Doha_Qatar_05_Isha_Adhan.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 2438980,
    durationSeconds: 181,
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
    id: 'shalqar-kazakhstan',
    nameAr: 'مسجد قوقانولي',
    placeAr: 'شالقار، كازاخستان، مؤذن غير مسمى في المصدر',
    recorder: 'Esetok',
    sourceUrl:
        'https://commons.wikimedia.org/wiki/File:Adhan_in_Shalqar_mosque.webm',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/transcoded/4/4f/Adhan_in_Shalqar_mosque.webm/Adhan_in_Shalqar_mosque.webm.240p.vp9.webm',
    licenseName: 'CC BY-SA 4.0',
    licenseUrl: _bySa4,
    sizeBytes: 3346515,
    durationSeconds: 155,
    noteAr: 'صوت من تسجيل مرئي داخل المسجد',
  ),
  AdhanMuezzin(
    id: 'nigeria-call',
    nameAr: 'نيجيريا',
    placeAr: 'نيجيريا ٢٠٢٦، مؤذن غير مسمى في المصدر',
    recorder: 'Isaacayodele32',
    sourceUrl: 'https://commons.wikimedia.org/wiki/File:Call_to_prayer.ogg',
    audioUrl:
        'https://upload.wikimedia.org/wikipedia/commons/6/68/Call_to_prayer.ogg',
    licenseName: 'CC BY-SA 4.0',
    licenseUrl: _bySa4,
    sizeBytes: 625484,
    durationSeconds: 65,
    noteAr: 'تسجيل قصير',
  ),
  AdhanMuezzin(
    id: 'bali-bedugul',
    nameAr: 'بيدوغول',
    placeAr: 'بالي، إندونيسيا، مؤذن غير مسمى في المصدر',
    recorder: 'Martin Lauer',
    sourceUrl: 'https://archive.org/details/aporee_66815_77291',
    audioUrl:
        'https://archive.org/download/aporee_66815_77291/Beduguladhanmotorky.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 1600162,
    durationSeconds: 72,
    noteAr: 'تسجيل ميداني قصير تسمع فيه أجواء الشارع',
  ),
  AdhanMuezzin(
    id: 'patara-fajr',
    nameAr: 'باتارا، فجر',
    placeAr: 'قرية باتارا، تركيا، فجر ١٩٩٢ بلا مكبرات',
    recorder: 'sazman',
    sourceUrl: 'https://freesound.org/people/sazman/sounds/28775/',
    audioUrl: 'https://cdn.freesound.org/previews/28/28775_5726-hq.mp3',
    licenseName: 'CC BY 4.0',
    licenseUrl: _by4,
    sizeBytes: 9151477,
    durationSeconds: 398,
    noteAr: 'تسجيل ميداني طويل بصيغة الفجر، تسمع فيه صراصير الليل',
  ),
  AdhanMuezzin(
    id: 'eminonu-yeni-camii',
    nameAr: 'الجامع الجديد',
    placeAr: 'إمينونو، إسطنبول، ٢٠١١',
    recorder: 'akile nazli kaya',
    sourceUrl: 'https://archive.org/details/aporee_9473_11375',
    audioUrl: 'https://archive.org/download/aporee_9473_11375/ezan.ogg',
    licenseName: 'CC BY-SA 3.0',
    licenseUrl: _bySa3,
    sizeBytes: 3831244,
    durationSeconds: 364,
    noteAr: 'تسجيل ميداني طويل',
  ),
  AdhanMuezzin(
    id: 'sultanahmet-istanbul',
    nameAr: 'الجامع الأزرق',
    placeAr: 'سلطان أحمد، إسطنبول',
    recorder: 'Jean-Charles Baudot',
    sourceUrl: 'https://archive.org/details/aporee_4325_5692',
    audioUrl:
        'https://archive.org/download/aporee_4325_5692/appelpriereistambul.ogg',
    licenseName: 'CC BY-SA 3.0',
    licenseUrl: _bySa3,
    sizeBytes: 5004223,
    durationSeconds: 476,
    noteAr: 'تسجيل ميداني طويل',
  ),
  AdhanMuezzin(
    id: 'istanbul-pigeons',
    nameAr: 'إسطنبول، حمام وأذان',
    placeAr: 'إمينونو، إسطنبول، ٢٠١٠',
    recorder: 'john grzinich',
    sourceUrl: 'https://archive.org/details/aporee_6183_7710',
    audioUrl:
        'https://archive.org/download/aporee_6183_7710/SwarmingPigeonswithAdhan.ogg',
    licenseName: 'CC BY-SA 3.0',
    licenseUrl: _bySa3,
    sizeBytes: 2836707,
    durationSeconds: 224,
    noteAr: 'تسجيل ميداني تسمع فيه أسراب الحمام',
  ),
  AdhanMuezzin(
    id: 'golden-horn-istanbul',
    nameAr: 'القرن الذهبي',
    placeAr: 'إسطنبول، أذانات متداخلة من مساجد عدة',
    recorder: 'john grzinich',
    sourceUrl: 'https://archive.org/details/aporee_6184_7711',
    audioUrl:
        'https://archive.org/download/aporee_6184_7711/GoldenhornmultipleAdhans.ogg',
    licenseName: 'CC BY-SA 3.0',
    licenseUrl: _bySa3,
    sizeBytes: 3885191,
    durationSeconds: 333,
    noteAr: 'مؤذنون عدة يتداخلون كما في المدينة',
  ),
  AdhanMuezzin(
    id: 'dalyan-market',
    nameAr: 'داليان',
    placeAr: 'داليان، تركيا، من السوق ٢٠١٦',
    recorder: 'RorySmith',
    sourceUrl: 'https://archive.org/details/aporee_33970_39071',
    audioUrl:
        'https://archive.org/download/aporee_33970_39071/CalltoPrayerheardfromthemarket.ogg',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 3064371,
    durationSeconds: 280,
    noteAr: 'تسجيل ميداني من السوق',
  ),
  AdhanMuezzin(
    id: 'gocek-morning',
    nameAr: 'غوتشيك، صباح',
    placeAr: 'مارينا غوتشيك، تركيا، من قارب ٢٠٢٢',
    recorder: 'Piotrek Zyla',
    sourceUrl: 'https://archive.org/details/aporee_58324_66900',
    audioUrl:
        'https://archive.org/download/aporee_58324_66900/912ABGOCEKMuezzincallat527220918MixPre639.mp3',
    licenseName: 'ملكية عامة',
    licenseUrl: _pdMark,
    sizeBytes: 6796731,
    durationSeconds: 305,
    noteAr: 'تسجيل ميداني طويل من المارينا',
  ),
  AdhanMuezzin(
    id: 'hamtramck-evening',
    nameAr: 'هامترامك',
    placeAr: 'هامترامك، أمريكا، مساء ٢٠١٥',
    recorder: 'rjstefanski86',
    sourceUrl: 'https://archive.org/details/aporee_30902_35533',
    audioUrl:
        'https://archive.org/download/aporee_30902_35533/NightimeAdhanHolbrook.ogg',
    licenseName: 'CC BY 3.0',
    licenseUrl: _by3,
    sizeBytes: 2953644,
    durationSeconds: 268,
    noteAr: 'تسجيل ميداني من الرصيف',
  ),
  AdhanMuezzin(
    id: 'plovdiv',
    nameAr: 'بلوفديف',
    placeAr: 'بلوفديف، بلغاريا، ٢٠٠٥',
    recorder: 'juL McOisans',
    sourceUrl: 'https://archive.org/details/aporee_12124_14214',
    audioUrl:
        'https://archive.org/download/aporee_12124_14214/PRAYERandCHARLESTONplovdiv.ogg',
    licenseName: 'CC BY-SA 3.0',
    licenseUrl: _bySa3,
    sizeBytes: 5166597,
    durationSeconds: 420,
    noteAr: 'تسجيل ميداني طويل من داخل المسجد وخارجه',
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
