import 'package:flutter/material.dart';

/// ألوان «الهامش الحيّ»: ورق المصحف العاجي وحبره، والأخضر المسجدي
/// العميق، والذهبي المطفي للتذهيب، والأحمر الطيني بحدود ضيقة.
/// القيم مأخوذة من النموذج المعتمد `prototype/index.html`.
///
/// الوضع الليلي ليس قلباً ميكانيكياً: ورق ليلي أخضر مسجدي عميق
/// كقاعة مسجد بعد العشاء، وحبر عاجي دافئ، وذهب هادئ مقروء
/// بتباين عالٍ (انظر [HamishPalette.dark] ونسب التباين الموثقة
/// في `test/dark_mode_test.dart`).
///
/// ملحوظة للمنسّق والفرق: الألوان الخام هنا دوال قراءة من
/// اللوحة المختارة بسطوع الآن، فتنقلب قيمها مع المود ولون
/// التطبيق، لكن ويدجتاً قرأها في بنائه لا يعيد البناء وحده
/// عند التبدل. جذر التطبيق في `lib/app.dart` يعيد بناء
/// الشجرة كلها مرة واحدة عند أي تبدل مظهر مع بقاء الحالة،
/// فتنقلب الشاشات القارئة لهذه الألوان كلها معاً. الألوان
/// الثابتة حرفياً `Color(0x…)` داخل شاشة لا تنقلب بهذا ولا
/// بغيره، فلا تستعمل إلا لعمل فني مقصود بلونه في الوضعين.
abstract final class AppColors {
  /// علم الليل يضبطه جذر التطبيق من سطوع الثيم قبل بناء الشاشات،
  /// فتنقلب كل الشاشات القارئة لهذه الألوان مع الوضع الليلي.
  static bool night = false;

  /// لون التطبيق المختار من الإعدادات؛ يضبطه متحكم المظهر عند
  /// القراءة والتغيير قبل إعلام المستمعين، فتتبدل الألوان الخام
  /// والثيم معاً في الإطار نفسه. الافتراضي «ورق المصحف» وهو
  /// هوية التطبيق الأصلية بلا أي تغيير.
  static AppColorChoice choice = AppColorChoice.paper;

  /// لوحة اللون المختار بسطوع الآن؛ كل الألوان الخام تحتها
  /// أدوار منها حتى يتبدل التطبيق كله من مكان واحد.
  static HamishPalette get palette =>
      HamishPalette.forChoice(choice, night: night);

  /// ورق البطاقات والصفحات بلون التطبيق المختار.
  static Color get paper => palette.card;

  /// خلفية الشاشة والهامش بلون التطبيق المختار.
  static Color get paperWarm => palette.scaffold;

  /// حبر النص الأساسي بلون التطبيق المختار.
  static Color get ink => palette.ink;

  /// اللون الرئيسي نصاً وأيقونة بلون التطبيق المختار.
  static Color get mosque => palette.primary;

  /// لون العناوين الوقورة بلون التطبيق المختار.
  static Color get mosqueDark => palette.heading;

  /// ذهب التذهيب والفواصل والنجوم الثمانية.
  static Color get gold => palette.gold;

  /// ذهب مقروء: نصوص وأيقونات ذهبية على الورق.
  static Color get goldDark => palette.goldText;

  /// أحمر طيني محدود: تنبيهات وقورة وعلامات قليلة.
  static Color get clay => palette.clay;

  /// ضباب خفيف: فواصل وخلفيات خفيفة وحدود هادئة.
  static Color get mist => palette.mist;

  // ---- ورق الليل: نفس الهوية بعد العشاء ----

  /// خلفية الشاشة ليلاً: أخضر مسجدي شبه أسود، لا أسود محايد.
  static const Color nightScaffold = Color(0xFF081711);

  /// ورق ليلي: سطح الصفحات الأساسي.
  static const Color nightPaper = Color(0xFF0E2419);

  /// بطاقة ليلية: أفتح درجة من الورق الليلي حتى تنفصل عنه.
  static const Color nightCard = Color(0xFF122B1E);

  /// سطح ليلي مرتفع: حاويات وحالات مختارة هادئة.
  static const Color nightHigh = Color(0xFF1A3A28);

  /// أعلى سطح ليلي: تلميحات وبطاقات فوق البطاقات.
  static const Color nightHighest = Color(0xFF224631);

  /// حبر عاجي دافئ: النص الأساسي ليلاً، ليس أبيض صارخاً.
  /// تباينه على [nightPaper] نحو 13.9:1.
  static const Color nightInk = Color(0xFFF5ECD7);

  /// حبر عاجي خافت: نصوص ثانوية ليلاً، تباينه نحو 9.8:1.
  static const Color nightInkMuted = Color(0xFFD3C7AF);

  /// ذهب ليلي هادئ: نصوص وأيقونات ذهبية مقروءة ليلاً،
  /// تباينه على [nightPaper] نحو 9.2:1.
  static const Color nightGold = Color(0xFFDCC9A6);

  /// ذهب حدود ليلي: إطارات التذهيب والنجوم، تباينه نحو 6.3:1
  /// فلا يذوب في الورق الليلي.
  static const Color nightGoldBorder = Color(0xFFB59E6B);

  /// أخضر مسجدي هادئ: نصوص وأيقونات رئيسية على الورق الليلي،
  /// تباينه نحو 9.2:1.
  static const Color nightMosque = Color(0xFFA7CAB7);

  /// أخضر زر ليلي: خلفية الأزرار الممتلئة، والنص العاجي
  /// فوقه بتباين نحو 6.7:1.
  static const Color nightMosqueButton = Color(0xFF1E5C3D);

  /// طيني ليلي هادئ: تنبيهات مقروءة ليلاً، تباينه نحو 8.1:1.
  static const Color nightClay = Color(0xFFD9AD98);

  /// ضباب ليلي: حاويات خفيفة وفواصل هادئة على الورق الليلي.
  static const Color nightMist = Color(0xFF2A4A36);

  /// حدّ ليلي خافت: حدود زخرفية فقط، لا يحمل معنى وحده.
  static const Color nightOutlineVariant = Color(0xFF46634F);
}

/// ألوان التطبيق الأربعة كما في بطاقة مشاركة الآية نفسها:
/// «ورق المصحف» و«ضباب ذهبي» و«أخضر مسجدي» و«حبر ليلي»،
/// بنفس المعرفات والأسماء وقيم الخلفية والإطار والنجمة، حتى
/// يكون لون التطبيق ولون الصورة المشاركة هوية واحدة. لكل لون
/// لوحة فاتحة وأخرى ليلية (انظر [HamishPalette.forChoice])،
/// فيعمل مع «فاتح/ليلي/حسب النظام» ولا يلغيه.
///
/// أيقونة الهاتف: لكل لون اسم مكوّن بديل على أندرويد
/// ([androidIconAlias]) يفعّله الجانب الأصلي عبر عقد
/// `app_icon_platform.dart`؛ «ورق المصحف» هو الأيقونة الأصلية
/// نفسها فلا بديل لها.
enum AppColorChoice {
  /// ورق المصحف العاجي وحبره: هوية التطبيق الأصلية.
  paper(
    id: 'paper',
    labelAr: 'ورق المصحف',
    descriptionAr: 'الورق العاجي والأخضر المسجدي والذهب كما عرفته',
    shareBackground: Color(0xFFFFF8E6),
    shareInner: Color(0xFFFFFDF4),
    shareFrame: Color(0xFF17573A),
    shareStar: Color(0xFF7A5A1E),
    androidIconAlias: null,
  ),

  /// ضباب ذهبي فاتح بحبر غامق.
  mist(
    id: 'mist',
    labelAr: 'ضباب ذهبي',
    descriptionAr: 'ضباب ذهبي دافئ يغمر الشاشات وإطاراتها',
    shareBackground: Color(0xFFF0DFAE),
    shareInner: Color(0xFFFFF8E6),
    shareFrame: Color(0xFF0E3D28),
    shareStar: Color(0xFF17573A),
    androidIconAlias: '.MainActivityMist',
  ),

  /// أخضر مسجدي عميق بورق عاجي.
  mosque(
    id: 'mosque',
    labelAr: 'أخضر مسجدي',
    descriptionAr: 'الأخضر المسجدي العميق لوناً غالباً بهدوء',
    shareBackground: Color(0xFF0E3D28),
    shareInner: Color(0xFF17573A),
    shareFrame: Color(0xFFB08A3C),
    shareStar: Color(0xFFF0DFAE),
    androidIconAlias: '.MainActivityMosque',
  ),

  /// حبر ليلي بورق عاجي وتذهيب.
  ink(
    id: 'ink',
    labelAr: 'حبر ليلي',
    descriptionAr: 'حبر بني ليلي وورق عاجي وتذهيب مطفي',
    shareBackground: Color(0xFF2B2118),
    shareInner: Color(0xFF3A2C1E),
    shareFrame: Color(0xFFB08A3C),
    shareStar: Color(0xFFF0DFAE),
    androidIconAlias: '.MainActivityInk',
  );

  const AppColorChoice({
    required this.id,
    required this.labelAr,
    required this.descriptionAr,
    required this.shareBackground,
    required this.shareInner,
    required this.shareFrame,
    required this.shareStar,
    required this.androidIconAlias,
  });

  /// معرف ثابت للحفظ المحلي ولعقد الأيقونة، وهو معرف خلفية
  /// بطاقة مشاركة الآية نفسه.
  final String id;

  /// الاسم العربي كما يظهر في الإعدادات وبطاقة المشاركة.
  final String labelAr;

  /// شرح قصير تحت الاسم في قسم المظهر.
  final String descriptionAr;

  /// خلفية بطاقة المشاركة بهذا اللون، لمعاينة الاختيار.
  final Color shareBackground;

  /// وجه بطاقة المشاركة الداخلي بهذا اللون، للمعاينة.
  final Color shareInner;

  /// إطار بطاقة المشاركة الخارجي بهذا اللون، للمعاينة.
  final Color shareFrame;

  /// نجمة بطاقة المشاركة بهذا اللون، للمعاينة.
  final Color shareStar;

  /// اسم مكوّن الأيقونة البديلة على أندرويد، أو null للأصلية.
  final String? androidIconAlias;

  /// قيمة الحفظ المحلي الثابتة.
  String get storageValue => id;

  /// قراءة قيمة محفوظة؛ أي قيمة غريبة أو غائبة تعني «ورق
  /// المصحف» فلا ينكسر التطبيق بخيار تالف.
  static AppColorChoice fromStorage(String? value) => switch (value) {
        'mist' => AppColorChoice.mist,
        'mosque' => AppColorChoice.mosque,
        'ink' => AppColorChoice.ink,
        _ => AppColorChoice.paper,
      };
}

/// لوحة «الهامش الحيّ» الدلالية كامتداد ثيم: نفس الأدوار
/// (ورق، حبر، ذهب، أخضر مسجدي) بقيم فاتحة وليلية، حتى ينقلب
/// أي ويدجت يقرأها مع اختيار المستخدم دون لمس قيم خام.
///
/// الاستعمال: `final HamishPalette c = context.hamish;`
/// ثم `c.card` للبطاقة و`c.ink` للنص و`c.goldText` للذهب
/// المقروء. خريطة الترحيل من الثوابت الخام:
/// `paper→card`، `paperWarm→scaffold`، `ink→ink`،
/// `mosque→primary`، `mosqueDark→heading`، `gold→gold`،
/// `goldDark→goldText`، `clay→clay`، `mist→mist`.
@immutable
final class HamishPalette extends ThemeExtension<HamishPalette> {
  const HamishPalette({
    required this.scaffold,
    required this.card,
    required this.ink,
    required this.inkMuted,
    required this.heading,
    required this.primary,
    required this.primaryButton,
    required this.onPrimaryButton,
    required this.gold,
    required this.goldText,
    required this.clay,
    required this.mist,
    required this.divider,
    required this.frameBorder,
    required this.snackBar,
    required this.onSnackBar,
  });

  /// خلفية الشاشة والهامش.
  final Color scaffold;

  /// خلفية البطاقات وإطار الهامش.
  final Color card;

  /// النص الأساسي.
  final Color ink;

  /// النص الثانوي والشرح.
  final Color inkMuted;

  /// العناوين الوقورة الكبيرة.
  final Color heading;

  /// الأخضر المسجدي كنص وأيقونة على خلفية الشاشة.
  final Color primary;

  /// خلفية الزر الممتلئ الرئيسي.
  final Color primaryButton;

  /// نص الزر الممتلئ الرئيسي.
  final Color onPrimaryButton;

  /// ذهب التذهيب: حدود ونجوم وفواصل مزخرفة.
  final Color gold;

  /// ذهب مقروء: نصوص وأيقونات ذهبية صغيرة.
  final Color goldText;

  /// الطيني المحدود للتنبيهات الوقورة.
  final Color clay;

  /// حاوية خفيفة مختارة أو مظللة بهدوء.
  final Color mist;

  /// لون الفواصل.
  final Color divider;

  /// حدّ إطار الهامش الخارجي.
  final Color frameBorder;

  /// خلفية شريط التنبيه العابر.
  final Color snackBar;

  /// نص شريط التنبيه العابر.
  final Color onSnackBar;

  /// اللوحة الفاتحة: قيم النموذج المعتمد نفسها بلا تغيير.
  static const HamishPalette light = HamishPalette(
    scaffold: Color(0xFFFFF8E6),
    card: Color(0xFFFFFDF4),
    ink: Color(0xFF2B2118),
    inkMuted: Color(0xFF7A5A1E),
    heading: Color(0xFF0E3D28),
    primary: Color(0xFF17573A),
    primaryButton: Color(0xFF17573A),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFA18650),
    goldText: Color(0xFF7A5A1E),
    clay: Color(0xFF93543D),
    mist: Color(0xFFE5DBBF),
    divider: Color(0xFFE5DBBF),
    frameBorder: Color(0xFF17573A),
    snackBar: Color(0xFF0E3D28),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// اللوحة الليلية: ورق ليلي أخضر عميق وحبر عاجي وذهب هادئ،
  /// كل نص فيها فوق 6.3:1 على خلفيته (موثق بالاختبارات).
  static const HamishPalette dark = HamishPalette(
    scaffold: AppColors.nightScaffold,
    card: AppColors.nightCard,
    ink: AppColors.nightInk,
    inkMuted: AppColors.nightInkMuted,
    heading: AppColors.nightGold,
    primary: AppColors.nightMosque,
    primaryButton: AppColors.nightMosqueButton,
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: AppColors.nightGoldBorder,
    goldText: AppColors.nightGold,
    clay: AppColors.nightClay,
    mist: AppColors.nightMist,
    divider: AppColors.nightOutlineVariant,
    frameBorder: AppColors.nightGoldBorder,
    snackBar: AppColors.nightHighest,
    onSnackBar: AppColors.nightInk,
  );

  /// لوحة لون التطبيق المختار بسطوعه: «ورق المصحف» هي
  /// [light]/[dark] الأصليتان بلا تغيير، والبقية مشتقة من
  /// قيم بطاقة مشاركة الآية نفسها. نص كل لوحة فوق 4.5:1 على
  /// بطاقتها وخلفيتها (موثق بالاختبارات).
  static HamishPalette forChoice(
    AppColorChoice choice, {
    required bool night,
  }) =>
      switch ((choice, night)) {
        (AppColorChoice.paper, false) => light,
        (AppColorChoice.paper, true) => dark,
        (AppColorChoice.mist, false) => mistLight,
        (AppColorChoice.mist, true) => mistDark,
        (AppColorChoice.mosque, false) => mosqueLight,
        (AppColorChoice.mosque, true) => mosqueDark,
        (AppColorChoice.ink, false) => inkLight,
        (AppColorChoice.ink, true) => inkDark,
      };

  /// «ضباب ذهبي» فاتحاً: خلفية البطاقة المشاركة ضباباً للشاشة
  /// ووجهها الداخلي بطاقة، وإطارها الأخضر العميق عنواناً وزراً.
  static const HamishPalette mistLight = HamishPalette(
    scaffold: Color(0xFFE5DBBF),
    card: Color(0xFFFFF8E6),
    ink: Color(0xFF2B2118),
    inkMuted: Color(0xFF7A5A1E),
    heading: Color(0xFF0E3D28),
    primary: Color(0xFF17573A),
    primaryButton: Color(0xFF0E3D28),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFA18650),
    goldText: Color(0xFF7A5A1E),
    clay: Color(0xFF8A4E36),
    mist: Color(0xFFD8C89F),
    divider: Color(0xFFC8B78B),
    frameBorder: Color(0xFF0E3D28),
    snackBar: Color(0xFF0E3D28),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// «ضباب ذهبي» ليلاً: ورق ليلي كهرماني عميق وحبر عاجي.
  static const HamishPalette mistDark = HamishPalette(
    scaffold: Color(0xFF211806),
    card: Color(0xFF2E210C),
    ink: Color(0xFFF5ECD7),
    inkMuted: Color(0xFFD7C9AA),
    heading: Color(0xFFDCC9A6),
    primary: Color(0xFFDAC59C),
    primaryButton: Color(0xFF7A5A1E),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFB59E6B),
    goldText: Color(0xFFDCC9A6),
    clay: Color(0xFFD9AD98),
    mist: Color(0xFF453312),
    divider: Color(0xFF6B5322),
    frameBorder: Color(0xFFB59E6B),
    snackBar: Color(0xFF453312),
    onSnackBar: Color(0xFFF5ECD7),
  );

  /// «أخضر مسجدي» فاتحاً: ورق مائل للأخضر وبطاقة عاجية،
  /// والأخضر العميق عنواناً وزراً وإطاراً.
  static const HamishPalette mosqueLight = HamishPalette(
    scaffold: Color(0xFFE6EFE3),
    card: Color(0xFFFFFDF4),
    ink: Color(0xFF10261B),
    inkMuted: Color(0xFF17573A),
    heading: Color(0xFF0E3D28),
    primary: Color(0xFF17573A),
    primaryButton: Color(0xFF0E3D28),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFA18650),
    goldText: Color(0xFF7A5A1E),
    clay: Color(0xFF93543D),
    mist: Color(0xFFD2E0D4),
    divider: Color(0xFFBDCEBF),
    frameBorder: Color(0xFF17573A),
    snackBar: Color(0xFF0E3D28),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// «أخضر مسجدي» ليلاً: قيم بطاقة المشاركة نفسها، خلفيتها
  /// العميقة شاشة ووجهها الداخلي بطاقة ونجمتها الضبابية نصاً
  /// وزراً بحبر أخضر عميق فوقه.
  static const HamishPalette mosqueDark = HamishPalette(
    scaffold: Color(0xFF0E3D28),
    card: Color(0xFF17573A),
    ink: Color(0xFFFFFDF4),
    inkMuted: Color(0xFFE5DBBF),
    heading: Color(0xFFE5DBBF),
    primary: Color(0xFFE5DBBF),
    primaryButton: Color(0xFFE5DBBF),
    onPrimaryButton: Color(0xFF0E3D28),
    gold: Color(0xFFA18650),
    goldText: Color(0xFFE5DBBF),
    clay: Color(0xFFE6C4AB),
    mist: Color(0xFF1E5C3D),
    divider: Color(0xFF2A7A52),
    frameBorder: Color(0xFFA18650),
    snackBar: Color(0xFF082A1B),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// «حبر ليلي» فاتحاً: ورق دافئ مائل للبني وحبره عنواناً
  /// وزراً وإطاراً، بلا أخضر غالب.
  static const HamishPalette inkLight = HamishPalette(
    scaffold: Color(0xFFF3EAD9),
    card: Color(0xFFFFFDF4),
    ink: Color(0xFF2B2118),
    inkMuted: Color(0xFF6B4E2E),
    heading: Color(0xFF2B2118),
    primary: Color(0xFF3A2C1E),
    primaryButton: Color(0xFF2B2118),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFA18650),
    goldText: Color(0xFF7A5A1E),
    clay: Color(0xFF93543D),
    mist: Color(0xFFEADFC6),
    divider: Color(0xFFD8C39A),
    frameBorder: Color(0xFF3A2C1E),
    snackBar: Color(0xFF2B2118),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// «حبر ليلي» ليلاً: قيم بطاقة المشاركة نفسها، خلفيتها
  /// الحبرية شاشة ووجهها الداخلي بطاقة وذهبها زراً بحبر فوقه.
  static const HamishPalette inkDark = HamishPalette(
    scaffold: Color(0xFF2B2118),
    card: Color(0xFF3A2C1E),
    ink: Color(0xFFFFFDF4),
    inkMuted: Color(0xFFE5DBBF),
    heading: Color(0xFFE5DBBF),
    primary: Color(0xFFDCC9A6),
    primaryButton: Color(0xFFA18650),
    onPrimaryButton: Color(0xFF2B2118),
    gold: Color(0xFFA18650),
    goldText: Color(0xFFE5DBBF),
    clay: Color(0xFFD9AD98),
    mist: Color(0xFF4A3826),
    divider: Color(0xFF6E5638),
    frameBorder: Color(0xFFA18650),
    snackBar: Color(0xFF1D150E),
    onSnackBar: Color(0xFFFFFDF4),
  );

  @override
  HamishPalette copyWith({
    Color? scaffold,
    Color? card,
    Color? ink,
    Color? inkMuted,
    Color? heading,
    Color? primary,
    Color? primaryButton,
    Color? onPrimaryButton,
    Color? gold,
    Color? goldText,
    Color? clay,
    Color? mist,
    Color? divider,
    Color? frameBorder,
    Color? snackBar,
    Color? onSnackBar,
  }) {
    return HamishPalette(
      scaffold: scaffold ?? this.scaffold,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      heading: heading ?? this.heading,
      primary: primary ?? this.primary,
      primaryButton: primaryButton ?? this.primaryButton,
      onPrimaryButton: onPrimaryButton ?? this.onPrimaryButton,
      gold: gold ?? this.gold,
      goldText: goldText ?? this.goldText,
      clay: clay ?? this.clay,
      mist: mist ?? this.mist,
      divider: divider ?? this.divider,
      frameBorder: frameBorder ?? this.frameBorder,
      snackBar: snackBar ?? this.snackBar,
      onSnackBar: onSnackBar ?? this.onSnackBar,
    );
  }

  @override
  HamishPalette lerp(ThemeExtension<HamishPalette>? other, double t) {
    if (other is! HamishPalette) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return HamishPalette(
      scaffold: mix(scaffold, other.scaffold),
      card: mix(card, other.card),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      heading: mix(heading, other.heading),
      primary: mix(primary, other.primary),
      primaryButton: mix(primaryButton, other.primaryButton),
      onPrimaryButton: mix(onPrimaryButton, other.onPrimaryButton),
      gold: mix(gold, other.gold),
      goldText: mix(goldText, other.goldText),
      clay: mix(clay, other.clay),
      mist: mix(mist, other.mist),
      divider: mix(divider, other.divider),
      frameBorder: mix(frameBorder, other.frameBorder),
      snackBar: mix(snackBar, other.snackBar),
      onSnackBar: mix(onSnackBar, other.onSnackBar),
    );
  }
}

/// وصول مختصر للوحة الهامش من أي سياق، مع رجوع آمن للوحة
/// الفاتحة إن غاب الامتداد (اختبارات قديمة بثيم مجرد).
extension HamishPaletteContext on BuildContext {
  HamishPalette get hamish =>
      Theme.of(this).extension<HamishPalette>() ?? HamishPalette.light;

  /// هل الثيم الفعّال الآن ليلي، بعد حسم «حسب النظام»؟
  bool get isNight => Theme.of(this).brightness == Brightness.dark;
}
