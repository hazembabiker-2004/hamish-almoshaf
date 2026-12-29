/// مظهر ودجتات الشاشة الرئيسية القابل للتعديل.
///
/// الاختيار الخاص بكل ودجت يتم من شاشة إعداده على الشاشة
/// الرئيسية نفسها بلا فتح التطبيق؛ هذه القيم اختيار عام
/// اختياري تكتبه الواجهة إن أرادت، ويرجع إليه ودجت بلا اختيار
/// خاص. الأساليب والألوان تطابق HamishWidgetAppearance.kt.
library;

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
}

final class HomeWidgetAppearance {
  const HomeWidgetAppearance({
    this.style = HomeWidgetStyle.liquid,
    this.accent = HomeWidgetAccent.mosque,
  });

  final HomeWidgetStyle style;
  final HomeWidgetAccent accent;

  Map<String, Object?> toWidgetValues() => <String, Object?>{
        'widget_style': style.id,
        'widget_accent': accent.id,
      };
}
