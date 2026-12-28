/// بيانات نموذج صفحة «اليوم» في هذه الشريحة.
///
/// كلها بيانات مثال موسومة في الواجهة بـ«نموذج تصميم للتجربة — بيانات
/// مثال»، وتستبدل ببيانات حقيقية في شرائح لاحقة. أسماء القراء من
/// النموذج المعتمد، وبورتريهاتهم مرسومة لا صور حقيقية.
class TodayReciter {
  const TodayReciter({
    required this.name,
    required this.riwaya,
    required this.seed,
    required this.categories,
  });

  final String name;
  final String riwaya;

  /// تنويعة البورتريه المرسوم.
  final int seed;

  /// مفاتيح التصنيفات التي ينتمي إليها في شرائح التصنيفات.
  final Set<String> categories;
}

class TodayCategory {
  const TodayCategory(this.key, this.label);

  final String key;
  final String label;
}

const List<TodayCategory> todayCategories = <TodayCategory>[
  TodayCategory('all', 'الكل'),
  TodayCategory('sudan', 'قراء السودان'),
  TodayCategory('murattal', 'مرتّل'),
  TodayCategory('mujawwad', 'مجوّد'),
  TodayCategory('hafs', 'حفص'),
  TodayCategory('duri', 'الدوري'),
];

const List<TodayReciter> todayReciters = <TodayReciter>[
  TodayReciter(
    name: 'مشاري راشد العفاسي',
    riwaya: 'حفص عن عاصم',
    seed: 3,
    categories: <String>{'murattal', 'hafs'},
  ),
  TodayReciter(
    name: 'محمد عثمان حاج علي',
    riwaya: 'حفص عن عاصم',
    seed: 0,
    categories: <String>{'sudan', 'murattal', 'hafs'},
  ),
  TodayReciter(
    name: 'أحمد محمد طاهر',
    riwaya: 'حفص عن عاصم',
    seed: 1,
    categories: <String>{'sudan', 'murattal', 'hafs'},
  ),
  TodayReciter(
    name: 'عبد الحليم حسين',
    riwaya: 'حفص عن عاصم',
    seed: 2,
    categories: <String>{'sudan', 'mujawwad', 'hafs'},
  ),
  TodayReciter(
    name: 'محمود خليل الحصري',
    riwaya: 'حفص عن عاصم',
    seed: 4,
    categories: <String>{'murattal', 'hafs'},
  ),
  TodayReciter(
    name: 'عبد الباسط عبد الصمد',
    riwaya: 'حفص عن عاصم · مجوّد',
    seed: 5,
    categories: <String>{'mujawwad', 'hafs'},
  ),
];

/// حضور آخر ٢٨ يوماً في النموذج: 1 حاضر، 0 فائت، 2 اليوم.
const List<int> todayPresence = <int>[
  1, 1, 0, 1, 1, 1, 0, //
  1, 1, 1, 1, 0, 1, 1, //
  1, 0, 1, 1, 1, 1, 1, //
  1, 1, 1, 0, 1, 1, 2,
];
