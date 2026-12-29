/// مظهر ودجتات الشاشة الرئيسية القابل للتعديل.
///
/// الاختيار الخاص بكل ودجت يتم من شاشة إعداده على الشاشة
/// الرئيسية نفسها بلا فتح التطبيق؛ هذه القيم اختيار عام
/// اختياري تكتبه الواجهة إن أرادت، ويرجع إليه ودجت بلا اختيار
/// خاص. الأساليب والألوان تطابق HamishWidgetAppearance.kt.
///
/// عقد خط الودجتات للجانب الأصلي (Kotlin خارج حدود هذه
/// الشريحة، ينفذه وكيل الودجتات الأصلية):
/// - `widget_font_family` نصاً: `plex` أو `amiri` أو `ruqaa`،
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
/// - يطبق الخط والحجم على نصوص الودجت كلها (العنوان
///   والأساسي والثانوي والثالثي والتذييل وزر الإجراء)، ويبقى
///   اسم التطبيق «هامش المصحف» بالرقعة دائماً كما هو الآن.
/// - موارد الخط الأصلية: الرقعة موجودة `@font/aref_ruqaa`،
///   ويلزم الأصلي إضافة موردي Amiri وIBMPlexSansArabic من
///   ملفي التطبيق المرخصين نفسيهما، وتطبيق العائلة والحجم
///   على RemoteViews بما يدعمه إصدار أندرويد، مع رجوع هادئ
///   لخط النظام عند تعذر عائلة على جهاز قديم بدل كسر الودجت.
library;

import 'package:hamish_almushaf/core/theme/app_theme.dart';

enum HomeWidgetStyle {
  liquid('liquid', 'Liquid زجاجي'),
  paper('paper', 'ورقي دافئ'),
  night('night', 'ليلي'),
  mosque('mosque', 'مسجدي'),
  sand('sand', 'رملي'),
  transparent('transparent', 'شفاف');

  const HomeWidgetStyle(this.id, this.labelAr);

  final String id;
  final String labelAr;

  static HomeWidgetStyle fromStorage(String? value) => values.firstWhere(
        (HomeWidgetStyle style) => style.id == value,
        orElse: () => HomeWidgetStyle.liquid,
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
  amiri('amiri', 'أميري', AppFonts.amiri),
  ruqaa('ruqaa', 'رقعة', AppFonts.ruqaa);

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
    this.fontFamily = HomeWidgetFontFamily.plex,
    this.fontSize = HomeWidgetFontSize.normal,
  });

  /// مفاتيح الحفظ المحلي داخل التطبيق لاختيار المظهر العام،
  /// وهي غير مفاتيح عقد الودجت الأصلي في [toWidgetValues].
  static const String styleStorageKey = 'hamish_widget_style';
  static const String accentStorageKey = 'hamish_widget_accent';
  static const String fontFamilyStorageKey = 'hamish_widget_font_family';
  static const String fontSizeStorageKey = 'hamish_widget_font_scale_percent';

  final HomeWidgetStyle style;
  final HomeWidgetAccent accent;
  final HomeWidgetFontFamily fontFamily;
  final HomeWidgetFontSize fontSize;

  HomeWidgetAppearance copyWith({
    HomeWidgetStyle? style,
    HomeWidgetAccent? accent,
    HomeWidgetFontFamily? fontFamily,
    HomeWidgetFontSize? fontSize,
  }) {
    return HomeWidgetAppearance(
      style: style ?? this.style,
      accent: accent ?? this.accent,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
    );
  }

  /// خريطة عقد الودجت الأصلي كاملة: الأسلوب واللون والخط
  /// وحجمه، تكتب معاً دائماً فلا يصل الودجت نصف اختيار.
  Map<String, Object?> toWidgetValues() => <String, Object?>{
        'widget_style': style.id,
        'widget_accent': accent.id,
        'widget_font_family': fontFamily.id,
        'widget_font_scale_percent': fontSize.percent,
      };
}
