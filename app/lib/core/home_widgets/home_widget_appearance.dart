/// مظهر ودجتات الشاشة الرئيسية القابل للتعديل.
///
/// الاختيار الخاص بكل ودجت يتم من شاشة إعداده على الشاشة
/// الرئيسية نفسها بلا فتح التطبيق (التصميم والوضعية واللون
/// والخط وحجمه، وزر يرجعه لاختيار التطبيق العام)؛ هذه
/// القيم اختيار عام تكتبه الواجهة، ويرجع إليه ودجت بلا
/// اختيار خاص. التصاميم والوضعيات والألوان تطابق
/// HamishWidgetAppearance.kt حرفياً.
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
/// - الأسبقية كالأسلوب واللون تماماً: اختيار خاص
///   `widget_font_family_<appWidgetId>` و
///   `widget_font_scale_percent_<appWidgetId>` إن وجدا من شاشة
///   إعداد الودجت، ثم العام هنا، ثم الافتراضي. حذف الودجت
///   يمسح مفتاحيه الخاصين مع مفتاحي الأسلوب واللون.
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

enum HomeWidgetStyle {
  liquid('liquid', 'زجاجي سائل'),
  paper('paper', 'ورقي دافئ'),
  night('night', 'ليلي'),
  mosque('mosque', 'مسجدي'),
  mihrab('mihrab', 'محراب'),
  zellij('zellij', 'زليج'),
  dawn('dawn', 'فجر'),
  sand('sand', 'رملي'),
  transparent('transparent', 'شفاف');

  const HomeWidgetStyle(this.id, this.labelAr);

  final String id;
  final String labelAr;

  static HomeWidgetStyle fromStorage(String? value) => values.firstWhere(
        (HomeWidgetStyle style) => style.id == value,
        orElse: () => HomeWidgetStyle.liquid,
      );

  /// خلفية داكنة يكتب عليها بالعاجي، كما في الأصلي
  /// (HamishWidgetAppearance.isDark).
  bool get isDark =>
      this == HomeWidgetStyle.night ||
      this == HomeWidgetStyle.mosque ||
      this == HomeWidgetStyle.mihrab ||
      this == HomeWidgetStyle.zellij;
}

/// وضعيات عرض الودجتات: هامش مؤطر بشريط نجومه، زجاجي
/// بسيط بلا إطار ولا شريط، بطل كبير يخفي الثانوي ويكبر
/// الأساسي، ومدمج يخفي اسم التطبيق والشريط. تختار من
/// الإعدادات اختياراً عاماً أو لكل ودجت وحده من شاشة
/// إعداده على الشاشة الرئيسية، وتحفظ في الحالين.
enum HomeWidgetMode {
  hamish('hamish', 'هامش'),
  glass('glass', 'زجاجي بسيط'),
  hero('hero', 'بطل كبير'),
  compact('compact', 'مدمج');

  const HomeWidgetMode(this.id, this.labelAr);

  final String id;
  final String labelAr;

  static HomeWidgetMode fromStorage(String? value) => values.firstWhere(
        (HomeWidgetMode mode) => mode.id == value,
        orElse: () => HomeWidgetMode.hamish,
      );
}

enum HomeWidgetAccent {
  mosque('mosque', 'أخضر المسجد'),
  gold('gold', 'ذهبي'),
  clay('clay', 'طيني'),
  night('night', 'كحلي'),
  rose('rose', 'وردي هادئ'),
  teal('teal', 'فيروزي');

  const HomeWidgetAccent(this.id, this.labelAr);

  final String id;
  final String labelAr;

  static HomeWidgetAccent fromStorage(String? value) => values.firstWhere(
        (HomeWidgetAccent accent) => accent.id == value,
        orElse: () => HomeWidgetAccent.mosque,
      );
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
  poppins('poppins', 'بوبينز الرفيع', AppFonts.poppins),
  oswald('oswald', 'أوزوالد المكثف', AppFonts.oswald);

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
    this.style = HomeWidgetStyle.liquid,
    this.accent = HomeWidgetAccent.mosque,
    this.mode = HomeWidgetMode.hamish,
    this.fontFamily = HomeWidgetFontFamily.plex,
    this.fontSize = HomeWidgetFontSize.normal,
  });

  /// مفاتيح الحفظ المحلي داخل التطبيق لاختيار المظهر العام،
  /// وهي غير مفاتيح عقد الودجت الأصلي في [toWidgetValues].
  static const String styleStorageKey = 'hamish_widget_style';
  static const String accentStorageKey = 'hamish_widget_accent';
  static const String modeStorageKey = 'hamish_widget_mode';
  static const String fontFamilyStorageKey = 'hamish_widget_font_family';
  static const String fontSizeStorageKey = 'hamish_widget_font_scale_percent';

  final HomeWidgetStyle style;
  final HomeWidgetAccent accent;
  final HomeWidgetMode mode;
  final HomeWidgetFontFamily fontFamily;
  final HomeWidgetFontSize fontSize;

  HomeWidgetAppearance copyWith({
    HomeWidgetStyle? style,
    HomeWidgetAccent? accent,
    HomeWidgetMode? mode,
    HomeWidgetFontFamily? fontFamily,
    HomeWidgetFontSize? fontSize,
  }) {
    return HomeWidgetAppearance(
      style: style ?? this.style,
      accent: accent ?? this.accent,
      mode: mode ?? this.mode,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
    );
  }

  /// خريطة عقد الودجت الأصلي كاملة: التصميم واللون
  /// والوضعية والخط وحجمه، تكتب معاً دائماً فلا يصل
  /// الودجت نصف اختيار. مفاتيحها العامة، ولكل ودجت
  /// وحده مفاتيحها مع `_<appWidgetId>` من شاشة إعداده
  /// تسبق العامة في الأصلي.
  Map<String, Object?> toWidgetValues() => <String, Object?>{
        'widget_style': style.id,
        'widget_accent': accent.id,
        'widget_mode': mode.id,
        'widget_font_family': fontFamily.id,
        'widget_font_scale_percent': fontSize.percent,
      };
}
