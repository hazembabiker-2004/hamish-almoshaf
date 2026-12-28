/// بيانات نموذج لهيكل القراء في الموجة الأولى.
/// المشايخ الثلاثة المعلمون كما اعتمدوا، وبقية الأسماء أمثلة نموذج
/// حتى يدخل كتالوج التلاوات المرخص، والصور مرسومة لا حقيقية.
enum ReciterGroup { teacher, sudanese, general }

class ReciterSample {
  const ReciterSample({
    required this.name,
    required this.group,
    required this.note,
    required this.portraitSeed,
  });

  final String name;
  final ReciterGroup group;
  final String note;

  /// بذرة لونية للبورتريه المرسوم حتى ترخص الصور الحقيقية.
  final int portraitSeed;
}

/// مشايخ «تعلّم التلاوة» الثلاثة فقط، من مشروع تلاوات آية بآية.
const List<ReciterSample> kTeachersSample = [
  ReciterSample(
    name: 'محمد عثمان حاج علي',
    group: ReciterGroup.teacher,
    note: 'مصحف كامل 114 سورة · آية آية',
    portraitSeed: 1,
  ),
  ReciterSample(
    name: 'أحمد محمد طاهر',
    group: ReciterGroup.teacher,
    note: 'مصحف كامل 114 سورة · آية آية',
    portraitSeed: 2,
  ),
  ReciterSample(
    name: 'عبد الحليم حسين',
    group: ReciterGroup.teacher,
    note: 'مصحف كامل 114 سورة · آية آية',
    portraitSeed: 3,
  ),
];

/// قراء السودان أولاً كما اعتمد.
const List<ReciterSample> kSudaneseRecitersSample = [
  ReciterSample(
    name: 'نورين محمد صديق',
    group: ReciterGroup.sudanese,
    note: 'تلاوة سودانية · نموذج',
    portraitSeed: 4,
  ),
  ReciterSample(
    name: 'الزين محمد أحمد',
    group: ReciterGroup.sudanese,
    note: 'تلاوة سودانية · نموذج',
    portraitSeed: 5,
  ),
  ReciterSample(
    name: 'محمد عثمان حاج علي',
    group: ReciterGroup.sudanese,
    note: 'تلاوة سودانية · نموذج',
    portraitSeed: 1,
  ),
  ReciterSample(
    name: 'عبد الحليم حسين',
    group: ReciterGroup.sudanese,
    note: 'تلاوة سودانية · نموذج',
    portraitSeed: 3,
  ),
];

const List<ReciterSample> kGeneralRecitersSample = [
  ReciterSample(
    name: 'عبد الباسط عبد الصمد',
    group: ReciterGroup.general,
    note: 'تلاوة مرتلة · نموذج',
    portraitSeed: 6,
  ),
  ReciterSample(
    name: 'محمود خليل الحصري',
    group: ReciterGroup.general,
    note: 'تلاوة تعليمية · نموذج',
    portraitSeed: 7,
  ),
  ReciterSample(
    name: 'محمد صديق المنشاوي',
    group: ReciterGroup.general,
    note: 'تلاوة مرتلة · نموذج',
    portraitSeed: 8,
  ),
  ReciterSample(
    name: 'مشاري راشد العفاسي',
    group: ReciterGroup.general,
    note: 'تلاوة مرتلة · نموذج',
    portraitSeed: 9,
  ),
];

/// سور نموذج تظهر في صفحة القارئ السفلية.
const List<(String, String)> kReciterSurahsSample = [
  ('الفاتحة', 'نموذج'),
  ('الكهف', 'نموذج'),
  ('يس', 'نموذج'),
  ('الرحمن', 'نموذج'),
  ('الملك', 'نموذج'),
  ('الإخلاص', 'نموذج'),
];
