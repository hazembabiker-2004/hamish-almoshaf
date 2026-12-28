/// بيانات صفحة «اليوم»: قراء الهيدر المنزلق من كتالوج القراء
/// الحقيقي بنفس معرّفاتهم وصورهم المحلية، وحضور الورد اليومي.
class TodayReciter {
  const TodayReciter({
    required this.id,
    required this.name,
    required this.riwaya,
    required this.seed,
    required this.categories,
  });

  /// معرّف القارئ في كتالوج القراء، وبه تُبنى صورة الأصل المحلي.
  final String id;
  final String name;

  /// صورة حقيقية مرخصة محلية إن وُضعت في `assets/reciters/`،
  /// وإلا يعرض الهيدر البورتريه المرسوم ولا يدّعي غيره.
  String get photoAsset => 'assets/reciters/$id.webp';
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
    id: 'mishari-rashid-alafasy',
    name: 'مشاري راشد العفاسي',
    riwaya: 'حفص عن عاصم',
    seed: 3,
    categories: <String>{'murattal', 'hafs'},
  ),
  TodayReciter(
    id: 'mohamed-othman-haj-ali',
    name: 'محمد عثمان حاج علي',
    riwaya: 'حفص عن عاصم',
    seed: 0,
    categories: <String>{'sudan', 'murattal', 'hafs'},
  ),
  TodayReciter(
    id: 'ahmed-mohamed-taher',
    name: 'أحمد محمد طاهر',
    riwaya: 'حفص عن عاصم',
    seed: 1,
    categories: <String>{'sudan', 'murattal', 'hafs'},
  ),
  TodayReciter(
    id: 'abdul-halim-hussein',
    name: 'عبد الحليم حسين',
    riwaya: 'حفص عن عاصم',
    seed: 2,
    categories: <String>{'sudan', 'mujawwad', 'hafs'},
  ),
  TodayReciter(
    id: 'mahmoud-khalil-alhusary',
    name: 'محمود خليل الحصري',
    riwaya: 'حفص عن عاصم',
    seed: 4,
    categories: <String>{'murattal', 'hafs'},
  ),
  TodayReciter(
    id: 'abdul-basit-abdul-samad',
    name: 'عبد الباسط عبد الصمد',
    riwaya: 'حفص عن عاصم · مجوّد',
    seed: 5,
    categories: <String>{'mujawwad', 'hafs'},
  ),
];

/// حضور آخر ٢٨ يوماً: 1 حاضر، 0 فائت، 2 اليوم.
const List<int> todayPresence = <int>[
  1, 1, 0, 1, 1, 1, 0, //
  1, 1, 1, 1, 0, 1, 1, //
  1, 0, 1, 1, 1, 1, 1, //
  1, 1, 1, 0, 1, 1, 2,
];
