/// بيانات نموذج لهيكل المصحف في الموجة الأولى.
/// الفهرس مختصر موسوم «نموذج»، وآيات قصار السور المعروضة نصها الحقيقي،
/// وبقية السور تدخل مع نص المصحف الكامل المراجع في موجة لاحقة.
class SurahSample {
  const SurahSample({
    required this.number,
    required this.name,
    required this.ayahCount,
    required this.revelation,
  });

  final int number;
  final String name;
  final int ayahCount;
  final String revelation;
}

const List<SurahSample> kSurahIndexSample = [
  SurahSample(number: 1, name: 'الفاتحة', ayahCount: 7, revelation: 'مكية'),
  SurahSample(number: 2, name: 'البقرة', ayahCount: 286, revelation: 'مدنية'),
  SurahSample(number: 3, name: 'آل عمران', ayahCount: 200, revelation: 'مدنية'),
  SurahSample(number: 4, name: 'النساء', ayahCount: 176, revelation: 'مدنية'),
  SurahSample(number: 5, name: 'المائدة', ayahCount: 120, revelation: 'مدنية'),
  SurahSample(number: 6, name: 'الأنعام', ayahCount: 165, revelation: 'مكية'),
  SurahSample(number: 7, name: 'الأعراف', ayahCount: 206, revelation: 'مكية'),
  SurahSample(number: 8, name: 'الأنفال', ayahCount: 75, revelation: 'مدنية'),
  SurahSample(number: 9, name: 'التوبة', ayahCount: 129, revelation: 'مدنية'),
  SurahSample(number: 10, name: 'يونس', ayahCount: 109, revelation: 'مكية'),
  SurahSample(number: 11, name: 'هود', ayahCount: 123, revelation: 'مكية'),
  SurahSample(number: 12, name: 'يوسف', ayahCount: 111, revelation: 'مكية'),
  SurahSample(number: 18, name: 'الكهف', ayahCount: 110, revelation: 'مكية'),
  SurahSample(number: 19, name: 'مريم', ayahCount: 98, revelation: 'مكية'),
  SurahSample(number: 20, name: 'طه', ayahCount: 135, revelation: 'مكية'),
  SurahSample(number: 36, name: 'يس', ayahCount: 83, revelation: 'مكية'),
  SurahSample(number: 55, name: 'الرحمن', ayahCount: 78, revelation: 'مدنية'),
  SurahSample(number: 56, name: 'الواقعة', ayahCount: 96, revelation: 'مكية'),
  SurahSample(number: 67, name: 'الملك', ayahCount: 30, revelation: 'مكية'),
  SurahSample(number: 78, name: 'النبأ', ayahCount: 40, revelation: 'مكية'),
  SurahSample(number: 87, name: 'الأعلى', ayahCount: 19, revelation: 'مكية'),
  SurahSample(number: 93, name: 'الضحى', ayahCount: 11, revelation: 'مكية'),
  SurahSample(number: 94, name: 'الشرح', ayahCount: 8, revelation: 'مكية'),
  SurahSample(number: 97, name: 'القدر', ayahCount: 5, revelation: 'مكية'),
  SurahSample(number: 103, name: 'العصر', ayahCount: 3, revelation: 'مكية'),
  SurahSample(number: 108, name: 'الكوثر', ayahCount: 3, revelation: 'مكية'),
  SurahSample(number: 112, name: 'الإخلاص', ayahCount: 4, revelation: 'مكية'),
  SurahSample(number: 113, name: 'الفلق', ayahCount: 5, revelation: 'مكية'),
  SurahSample(number: 114, name: 'الناس', ayahCount: 6, revelation: 'مكية'),
];

/// آيات حقيقية للسور القصيرة المعروضة في هيكل الصفحة.
const Map<int, List<String>> kAyahsSample = {
  1: [
    'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ',
    'ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
    'مَـٰلِكِ يَوْمِ ٱلدِّينِ',
    'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
    'ٱهْدِنَا ٱلصِّرَٰطَ ٱلْمُسْتَقِيمَ',
    'صِرَٰطَ ٱلَّذِينَ أَنْعَمْتَ عَلَيْهِمْ غَيْرِ ٱلْمَغْضُوبِ عَلَيْهِمْ وَلَا ٱلضَّآلِّينَ',
  ],
  103: [
    'وَٱلْعَصْرِ',
    'إِنَّ ٱلْإِنسَـٰنَ لَفِى خُسْرٍ',
    'إِلَّا ٱلَّذِينَ ءَامَنُوا۟ وَعَمِلُوا۟ ٱلصَّـٰلِحَـٰتِ وَتَوَاصَوْا۟ بِٱلْحَقِّ وَتَوَاصَوْا۟ بِٱلصَّبْرِ',
  ],
  108: [
    'إِنَّآ أَعْطَيْنَـٰكَ ٱلْكَوْثَرَ',
    'فَصَلِّ لِرَبِّكَ وَٱنْحَرْ',
    'إِنَّ شَانِئَكَ هُوَ ٱلْأَبْتَرُ',
  ],
  112: [
    'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
    'ٱللَّهُ ٱلصَّمَدُ',
    'لَمْ يَلِدْ وَلَمْ يُولَدْ',
    'وَلَمْ يَكُن لَّهُۥ كُفُوًا أَحَدٌۢ',
  ],
  113: [
    'قُلْ أَعُوذُ بِرَبِّ ٱلْفَلَقِ',
    'مِن شَرِّ مَا خَلَقَ',
    'وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ',
    'وَمِن شَرِّ ٱلنَّفَّـٰثَـٰتِ فِى ٱلْعُقَدِ',
    'وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ',
  ],
  114: [
    'قُلْ أَعُوذُ بِرَبِّ ٱلنَّاسِ',
    'مَلِكِ ٱلنَّاسِ',
    'إِلَـٰهِ ٱلنَّاسِ',
    'مِن شَرِّ ٱلْوَسْوَاسِ ٱلْخَنَّاسِ',
    'ٱلَّذِى يُوَسْوِسُ فِى صُدُورِ ٱلنَّاسِ',
    'مِنَ ٱلْجِنَّةِ وَٱلنَّاسِ',
  ],
};

/// شرح نموذج مختصر مكتوب للهيكل، لا ينسب إلى مفسر،
/// ويستبدل بالتفسير المراجع المعتمد في موجة المحتوى.
const Map<String, String> kTafsirSample = {
  '1:1': 'أبدأ قراءتي مستعيناً باسم الله، الرحمن بعباده، الرحيم بهم.',
  '1:2': 'الثناء الكامل لله وحده، وهو رب الخلق كلهم ومدبر أمورهم.',
  '1:3': 'الرحمن واسع الرحمة، الرحيم الموصل رحمته إلى من يشاء من عباده.',
  '1:4': 'هو وحده المتصرف في يوم الحساب والجزاء.',
  '1:5': 'نخصك وحدك بالعبادة، ونطلب عونك وحدك في كل أمورنا.',
  '1:6': 'دلنا وثبتنا على الطريق المستقيم الذي يرضيك.',
  '1:7':
      'طريق من أنعمت عليهم بالهداية، لا طريق من عرف الحق وتركه ولا من ضل عنه.',
};

const String kTafsirSampleFallback =
    'شرح نموذج مختصر لهذه الآية، ويدخل التفسير المراجع المعتمد مع محتوى المصحف الكامل.';

/// معاني كلمات نموذج لآية البسملة، لعرض هيكل «كلمة كلمة».
const List<(String, String)> kWordByWordSample = [
  ('بِسْمِ', 'باسم'),
  ('ٱللَّهِ', 'الله'),
  ('ٱلرَّحْمَـٰنِ', 'واسع الرحمة'),
  ('ٱلرَّحِيمِ', 'المنعم برحمته'),
];
