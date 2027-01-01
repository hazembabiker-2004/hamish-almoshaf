import 'package:flutter/material.dart';

/// أرقام لا تنعكس ولا تتفكك داخل النص العربي RTL.
///
/// المشكلة: رقم بفواصل أو علامات («١٢:٣٠»، «٧٥٪»، «٣/٥»،
/// «+٩٦٦») داخل جملة عربية قد يعيد محرك bidi ترتيب أجزائه
/// فيظهر معكوساً أو تنفصل علامته عنه. الحل هنا مزدوج:
/// [Directionality] LTR حول النص وحده، وعزل bidi
/// (U+2066 … U+2069) حوله فلا تتسرب إعادة الترتيب إليه
/// ولا منه إلى ما حوله.
///
/// الاستعمال للمنسق وبقية الصفحات:
/// ```dart
/// // رقم أو وقت أو نسبة قائمة بذاتها (بطاقة، عدّاد، شريط):
/// NumberText('١٢:٣٠', style: style)
/// NumberText('${arabicDigits(done)}/${arabicDigits(goal)}')
///
/// // داخل جملة عربية واحدة: اعزل الرقم داخل النص نفسه:
/// Text('بقي ${NumberText.isolate('٠٥:٠٠')} على الأذان')
/// // أو كقطعة مستقلة في صف:
/// Row(children: [Text('التقدم'), NumberText('٧٥٪')])
/// ```
/// النص يمر كما هو: التحويل لأرقام عربية مشرقية مسؤولية
/// المستدعي (arabicDigits) قبل التمرير. أرقام متساوية
/// العرض (tabular) تضاف تلقائياً فلا يهتز العدّاد أثناء
/// تغيره، وخط النظام المكبر محترم كما هو بلا تصغير قسري.
class NumberText extends StatelessWidget {
  const NumberText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.semanticsLabel,
  });

  /// الرقم منسقاً جاهزاً للعرض، بفواصله وعلاماته.
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// بلا حد افتراضياً: الرقم الطويل يلتف ولا يقص بنقاط.
  final int? maxLines;

  /// وصف قارئ الشاشة إن اختلف عن النص المرئي؛ الافتراضي
  /// النص نفسه بلا علامات عزل.
  final String? semanticsLabel;

  /// عزل bidi لرقم داخل جملة عربية واحدة، انظر توثيق
  /// [NumberText]. يعيد النص محاطاً بـU+2066 وU+2069.
  static String isolate(String text) => '\u2066$text\u2069';

  @override
  Widget build(BuildContext context) {
    final TextStyle base = style ?? DefaultTextStyle.of(context).style;
    final TextStyle tabular = base.copyWith(
      fontFeatures: <FontFeature>[
        ...?base.fontFeatures,
        const FontFeature.tabularFigures(),
      ],
    );
    return Semantics(
      label: semanticsLabel ?? text,
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            isolate(text),
            style: tabular,
            textAlign: textAlign,
            maxLines: maxLines,
          ),
        ),
      ),
    );
  }
}

/// اسم بديل لرقم أو رمز لاتيني قصير لا ينعكس، انظر
/// [NumberText] لتوثيق الاستعمال.
typedef LtrText = NumberText;
