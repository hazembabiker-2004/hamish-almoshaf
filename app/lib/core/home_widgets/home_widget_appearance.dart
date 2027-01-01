/// مظهر ودجتات الشاشة الرئيسية القابل للتعديل.
///
/// الاختيار الخاص بكل ودجت يتم من شاشة إعداده على الشاشة
/// الرئيسية نفسها بلا فتح التطبيق؛ هذه القيم اختيار عام
/// تكتبه الواجهة، ويرجع إليه ودجت بلا اختيار خاص. متغير
/// التصميم هو ما يقرؤه العارض الأصلي الجديد
/// (`widget_design_variant`) ويطابق
/// HamishWidgetAppearance.DESIGN_VARIANTS حرفياً، ومعه
/// الخط وحجمه؛ لا أسلوب ولا وضعية ولا لون تمييز بعد،
/// إذ لا تصل العارض فلا تعرض خيارات وهمية.
///
/// عقد خط الودجتات للجانب الأصلي (Kotlin خارج حدود هذه
/// الشريحة، ينفذه وكيل الودجتات الأصلية):
/// - `widget_font_family` نصاً: `plex` أو `cairo` أو
///   `tajawal` أو `amiri` أو `ruqaa` أو `thuluth`
///   أو `almarai` أو `poppins` أو `oswald` (خطوط
///   صور الودجتات بالتحديد)،
///   وهي عائلات التطبيق المرخصة نفسها (IBMPlexSansArabic
///   وAmiri وArefRuqaa في `assets/fonts`). أي قيمة غريبة أو
///   غائبة تعني `plex`.
/// - `widget_font_scale_percent` عدداً صحيحاً: 85 أو 100 أو
///   115 أو 130، يضرب في حجم كل نص أصلي في التخطيط، ويقصّ
///   الأصلي أي قيمة خارج 85..130 إلى أقرب حد. الغائب يعني 100.
/// - الأسبقية كمتغير التصميم تماماً: اختيار خاص
///   `widget_font_family_<appWidgetId>` و
///   `widget_font_scale_percent_<appWidgetId>` إن وجدا من شاشة
///   إعداد الودجت، ثم العام هنا، ثم الافتراضي. حذف الودجت
///   يمسح مفتاحيه الخاصين مع مفتاح متغير التصميم.
///   الخاص يثبّت ما اختلف عن العام وحده؛ ما ساواه يرث
///   العام دائماً، فتغيير الخط هنا يصل فوراً كل ودجت لم
///   يختر خطاً مختلفاً عمداً من شاشة إعداده (وكان اعتماد
///   شاشة الإعداد يثبّت كل شيء صامتاً فلا يصل العام
///   الودجتات المضافة أبداً؛ أصلح في الأصلي مع مسح
///   مرة واحدة لتثبيتات الخط القديمة كلها فيرث
///   الجميع العام، والخاص المقصود يعاد اختياره).
/// - يطبق الخط والحجم على نصوص الودجت كلها (العنوان
///   والأساسي والثانوي والثالثي والتذييل وزر الإجراء)، ويبقى
///   اسم التطبيق «هامش المصحف» بالرقعة دائماً كما هو الآن.
/// - موارد الخط الأصلية في `res/font` من ملفات التطبيق
///   المرخصة نفسها، والعائلة في تخطيط الودجت نفسه
///   (نسخ مولدة لكل عائلة يختارها المزود) لا بانعكاس
///   RemoteViews، والحجم بفعل `setTextViewTextSize`
///   الرسمي وحده، فلا «Can't load widget».
library;

import 'package:hamish_almushaf/core/theme/app_theme.dart';

/// متغيرات تصميم عارض الودجتات الأصلي الجديد، بنظام واحد
/// لكل الودجتات: كل متغير يبدل السطح والصورة والتمييز
/// ويبقي معلومة بطل الودجت وهدفه. [id] قيمة عقد الودجت
/// الأصلي `widget_design_variant` والحفظ المحلي الثابتة،
/// و[labelAr] الاسم العربي الكامل كما في
/// HamishWidgetAppearance.DESIGN_VARIANTS حرفياً.
enum HomeWidgetDesignVariant {
  glassDark('glass_dark', 'زجاجي داكن'),
  brightPhoto('bright_photo', 'أبيض مشرق بصورة'),
  thuluthGold('thuluth_gold', 'ثلث ذهبي'),
  nabawi('nabawi', 'المسجد النبوي'),
  kaaba('kaaba', 'الكعبة كاملة');

  const HomeWidgetDesignVariant(this.id, this.labelAr);

  /// قيمة عقد الودجت الأصلي والحفظ المحلي الثابتة.
  final String id;

  /// الاسم العربي الكامل كما يظهر في قسم الودجتات بالإعدادات.
  final String labelAr;

  static HomeWidgetDesignVariant fromStorage(String? value) =>
      values.firstWhere(
        (HomeWidgetDesignVariant variant) => variant.id == value,
        orElse: () => HomeWidgetDesignVariant.glassDark,
      );

  /// خلفية داكنة يكتب عليها بالأبيض، كما في ثيمات العارض
  /// الأصلي (WidgetGlassRenderer): الزجاجي الداكن والثلث
  /// الذهبي والكعبة داكنة، والمشرق والنبوي فاتحان.
  bool get isDark =>
      this == HomeWidgetDesignVariant.glassDark ||
      this == HomeWidgetDesignVariant.thuluthGold ||
      this == HomeWidgetDesignVariant.kaaba;
}

/// عائلات خطوط التطبيق المرخصة الموجودة، تختار لودجتات
/// الشاشة الرئيسية من الإعدادات. [flutterFamily] هي عائلة
/// المعاينة داخل التطبيق، و[id] قيمة عقد الودجت الأصلي.
enum HomeWidgetFontFamily {
  plex('plex', 'خط الواجهة', AppFonts.plexArabic),
  cairo('cairo', 'القاهرة العريض', AppFonts.cairo),
  tajawal('tajawal', 'تجوال', AppFonts.tajawal),
  amiri('amiri', 'أميري', AppFonts.amiri),
  ruqaa('ruqaa', 'رقعة', AppFonts.ruqaa),
  thuluth('thuluth', 'ثلث', AppFonts.katibeh),
  almarai('almarai', 'المراعي العريض', AppFonts.almarai),
  poppins('poppins', 'رفيع زجاجي', AppFonts.poppins),
  oswald('oswald', 'مكثف ضخم', AppFonts.oswald);

  const HomeWidgetFontFamily(this.id, this.labelAr, this.flutterFamily);

  /// قيمة عقد الودجت الأصلي والحفظ المحلي الثابتة.
  final String id;

  /// الاسم العربي كما يظهر في قسم الودجتات بالإعدادات.
  final String labelAr;

  /// عائلة الخط داخل التطبيق لمعاينة الاختيار بخطه نفسه.
  final String flutterFamily;

  static HomeWidgetFontFamily fromStorage(String? value) => values.firstWhere(
        (HomeWidgetFontFamily family) => family.id == value,
        orElse: () => HomeWidgetFontFamily.plex,
      );
}

/// أحجام خط الودجتات نسبةً إلى حجمها الأصلي في كل تخطيط،
/// حتى يكبر النص ويصغر بلا كسر مقاسات الودجتات الثلاثة.
enum HomeWidgetFontSize {
  small(85, 'صغير', '٨٥٪'),
  normal(100, 'عادي', '١٠٠٪'),
  large(115, 'كبير', '١١٥٪'),
  extraLarge(130, 'أكبر', '١٣٠٪');

  const HomeWidgetFontSize(this.percent, this.labelAr, this.percentLabelAr);

  /// النسبة المئوية عدداً صحيحاً كما في عقد الودجت الأصلي.
  final int percent;

  /// الاسم العربي كما يظهر في قسم الودجتات بالإعدادات.
  final String labelAr;

  /// النسبة بأرقام عربية مشرقية كما في بقية التطبيق.
  final String percentLabelAr;

  /// معامل ضرب حجم النص في المعاينة داخل التطبيق.
  double get scale => percent / 100;

  static HomeWidgetFontSize fromStorage(int? value) => values.firstWhere(
        (HomeWidgetFontSize size) => size.percent == value,
        orElse: () => HomeWidgetFontSize.normal,
      );
}

final class HomeWidgetAppearance {
  const HomeWidgetAppearance({
    this.designVariant = HomeWidgetDesignVariant.glassDark,
    this.fontFamily = HomeWidgetFontFamily.plex,
    this.fontSize = HomeWidgetFontSize.normal,
  });

  /// مفاتيح الحفظ المحلي داخل التطبيق لاختيار المظهر العام،
  /// وهي غير مفاتيح عقد الودجت الأصلي في [toWidgetValues].
  static const String designVariantStorageKey = 'hamish_widget_design_variant';
  static const String fontFamilyStorageKey = 'hamish_widget_font_family';
  static const String fontSizeStorageKey = 'hamish_widget_font_scale_percent';

  /// متغير التصميم العام الذي يقرؤه العارض الأصلي الجديد.
  final HomeWidgetDesignVariant designVariant;
  final HomeWidgetFontFamily fontFamily;
  final HomeWidgetFontSize fontSize;

  HomeWidgetAppearance copyWith({
    HomeWidgetDesignVariant? designVariant,
    HomeWidgetFontFamily? fontFamily,
    HomeWidgetFontSize? fontSize,
  }) {
    return HomeWidgetAppearance(
      designVariant: designVariant ?? this.designVariant,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
    );
  }

  /// خريطة عقد الودجت الأصلي كاملة: متغير التصميم والخط
  /// وحجمه، تكتب معاً دائماً فلا يصل الودجت نصف اختيار.
  /// مفاتيحها العامة، ولكل ودجت وحده مفاتيحها مع
  /// `_<appWidgetId>` من شاشة إعداده تسبق العامة في الأصلي.
  Map<String, Object?> toWidgetValues() => <String, Object?>{
        'widget_design_variant': designVariant.id,
        'widget_font_family': fontFamily.id,
        'widget_font_scale_percent': fontSize.percent,
      };
}

/// أدوار خطوط الودجتات بتناغم صور حازم، كما ينفذها
/// العارض الأصلي حرفياً وتنفذها معاينة الإعدادات هنا،
/// فما يراه المستخدم في المعاينة هو ما يصل شاشته:
///
/// - بلا عائلة عربية مختارة (خط الواجهة أو بوبينز أو
///   أوزوالد): العربي العريض بالمراعي، واليوم والعنوان
///   بكاتبه الثلث، والآية بأميري، والوقت الزجاجي الرفيع
///   ببوبينز، والوقت الضخم المكثف بأوزوالد.
/// - عائلة عربية مختارة (القاهرة، تجوال، أميري، رقعة،
///   ثلث، المراعي) تصير خط العربي واليوم والآية كله،
///   ويبقى دورا الرقم لبوبينز وأوزوالد.
/// - بوبينز وأوزوالد يتبادلان دور الرقم ولا يرسمان
///   عربياً أبداً: اختيار أوزوالد يجعل الوقت الزجاجي
///   مكثفاً، واختيار بوبينز يجعل الوقت الضخم رفيعاً.
/// - بوبينز وأوزوالد لا يحملان الأرقام المشرقية
///   (٠١٢٣٤٥٦٧٨٩) في ملفيهما، فأرقام الوقت ترسم
///   بالاحتياطي العربي المتناغم مع الدور: رفيع مقروء
///   للزجاجي، وعريض للقاهرة للضخم المكثف، وعائلة
///   العربي المختارة بعدهما. النقطتان والفواصل من خط
///   الوقت نفسه كما في الصور.
final class HomeWidgetFontRoles {
  const HomeWidgetFontRoles(this.family);

  /// العائلة التي اختارها المستخدم من الإعدادات.
  final HomeWidgetFontFamily family;

  /// هل اختار عائلة عربية تصير خط العربي كله؟
  bool get arabicChosen => switch (family) {
        HomeWidgetFontFamily.cairo ||
        HomeWidgetFontFamily.tajawal ||
        HomeWidgetFontFamily.amiri ||
        HomeWidgetFontFamily.ruqaa ||
        HomeWidgetFontFamily.thuluth ||
        HomeWidgetFontFamily.almarai =>
          true,
        HomeWidgetFontFamily.plex ||
        HomeWidgetFontFamily.poppins ||
        HomeWidgetFontFamily.oswald =>
          false,
      };

  /// خط العربي العريض: المراعي افتراضياً كما في الصورة
  /// الأولى، أو العائلة العربية المختارة.
  String get arabic => arabicChosen ? family.flutterFamily : AppFonts.almarai;

  /// خط اليوم والعنوان العرضي: كاتبه الثلث افتراضياً كما
  /// في الصورة الثالثة، أو العائلة العربية المختارة.
  String get display => arabicChosen ? family.flutterFamily : AppFonts.katibeh;

  /// خط الآية المقروء: أميري افتراضياً، أو العائلة
  /// العربية المختارة.
  String get ayah => arabicChosen ? family.flutterFamily : AppFonts.amiri;

  /// خط الوقت الزجاجي الرفيع فوق الصورة: بوبينز، إلا إن
  /// اختار المستخدم أوزوالد فيصير مكثفاً باختياره.
  String get heroThin => family == HomeWidgetFontFamily.oswald
      ? AppFonts.oswald
      : AppFonts.poppins;

  /// خط الوقت الضخم المكثف: أوزوالد، إلا إن اختار
  /// المستخدم بوبينز فيصير رفيعاً باختياره.
  String get heroCondensed => family == HomeWidgetFontFamily.poppins
      ? AppFonts.poppins
      : AppFonts.oswald;

  /// احتياطي أرقام الوقت الزجاجي المشرقية، رفيعاً مقروءاً
  /// بتناغم بوبينز الرفيع ثم خط العربي.
  List<String> get heroThinFallback =>
      <String>[AppFonts.plexArabic, arabic, AppFonts.amiri];

  /// احتياطي أرقام الوقت الضخم المشرقية، عريضاً بتناغم
  /// أوزوالد المكثف ثم خط العربي.
  List<String> get heroCondensedFallback =>
      <String>[AppFonts.cairo, arabic, AppFonts.amiri];
}
