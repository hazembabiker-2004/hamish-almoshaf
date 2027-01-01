import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';

/// أرقام عربية مشرقية (٠١٢٣٤٥٦٧٨٩) من أي مدخل، بلا
/// إنجليزي وبلا انعكاس: الأرقام الغربية (٠١٢٣٤٥٦٧٨٩)
/// والمشرقية الممتدة (۰۱۲۳۴۵۶۷۸۹) تتحول كلها إلى
/// المشرقية العربية، وعلامة النسبة الغربية (%) إلى
/// العربية (٪)، وبقية النص العربي وعلاماته (: / . - ° ×)
/// تبقى كما هي. هذه هي الدالة الواحدة التي تمر بها
/// الأوقات والتواريخ والأعداد في الودجتات ومعايناتها،
/// فلا يصل رقم غربي إلى الشاشة ولو كتبه مصدر ما غربياً.
String easternDigits(Object value) {
  const String eastern = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer out = StringBuffer();
  for (final int rune in value.toString().runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      out.write(eastern[rune - 0x30]);
    } else if (rune >= 0x6F0 && rune <= 0x6F9) {
      out.write(eastern[rune - 0x6F0]);
    } else if (rune == 0x25) {
      out.write('٪');
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// هل في النص رقم غربي أو ممتد أو نسبة غربية؟ للاختبارات
/// والحراسة: النص المعروض في الودجتات لا يجوز أن يحملها.
bool hasNonEasternDigits(String value) => value.runes.any(
      (int rune) =>
          (rune >= 0x30 && rune <= 0x39) ||
          (rune >= 0x6F0 && rune <= 0x6F9) ||
          rune == 0x25,
    );

/// رقم أو وقت أو تاريخ أو عدّ لا ينعكس ولا يتفكك داخل
/// النص العربي RTL، وبأرقام عربية مشرقية دائماً.
///
/// المشكلة: رقم بفواصل أو علامات («١٢:٣٠»، «٧٥٪»، «٣/٥»،
/// «٣١/١٢/٢٠٢٦») داخل جملة عربية قد يعيد محرك bidi ترتيب
/// أجزائه فيظهر معكوساً أو تنفصل علامته عنه. الحل مزدوج:
/// [Directionality] LTR حول النص وحده، وعزل bidi
/// (U+2066 … U+2069) حوله فلا تتسرب إعادة الترتيب إليه
/// ولا منه إلى ما حوله، فيبقى ترتيب الخانات كما كتب تماماً.
///
/// التحويل للمشرقية هنا لا على المستدعي: مرر «12:30» أو
/// «١٢:٣٠» فيعرض «١٢:٣٠» في الحالتين، و«75%» تعرض
/// «٧٥٪». أرقام متساوية العرض (tabular) تضاف تلقائياً فلا
/// يهتز العدّاد أثناء تغيره، وخط النظام المكبر محترم كما
/// هو بلا تصغير قسري. خطوط الوقت في صور الودجتات
/// (بوبينز وأوزوالد) لا تحمل الأرقام المشرقية أصلاً،
/// فتضاف عائلات عربية احتياطية تحملها بتناغم، فلا يرسم
/// الرقم بخط نظام غريب عن التصميم.
///
/// الاستعمال:
/// ```dart
/// NumberText('١٢:٣٠', style: style)
/// NumberText('${done}/${goal}')
/// // داخل جملة عربية واحدة: اعزل الرقم داخل النص نفسه:
/// Text('بقي ${NumberText.isolate('٠٥:٠٠')} على الأذان')
/// ```
class NumberText extends StatelessWidget {
  const NumberText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.semanticsLabel,
  });

  /// الرقم بأي أرقام كتب؛ يعرض مشرقياً دائماً.
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// بلا حد افتراضياً: الرقم الطويل يلتف ولا يقص بنقاط.
  final int? maxLines;

  /// وصف قارئ الشاشة إن اختلف عن النص المرئي؛ الافتراضي
  /// النص المعروض نفسه بلا علامات عزل.
  final String? semanticsLabel;

  /// عزل bidi لرقم داخل جملة عربية واحدة، مع تحويله
  /// للمشرقية، انظر توثيق [NumberText]. يعيد النص محاطاً
  /// بـU+2066 وU+2069.
  static String isolate(String text) => '\u2066${easternDigits(text)}\u2069';

  @override
  Widget build(BuildContext context) {
    final String shown = easternDigits(text);
    final TextStyle base = style ?? DefaultTextStyle.of(context).style;
    final TextStyle tabular = base.copyWith(
      fontFeatures: <FontFeature>[
        ...?base.fontFeatures,
        const FontFeature.tabularFigures(),
      ],
      fontFamilyFallback: <String>[
        ...?base.fontFamilyFallback,
        AppFonts.plexArabic,
        AppFonts.amiri,
        // علامات × و° و· لا تحملها العائلات العربية.
        AppFonts.oswald,
      ],
    );
    return Semantics(
      label: semanticsLabel == null ? shown : easternDigits(semanticsLabel!),
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            isolate(shown),
            style: tabular,
            textAlign: textAlign,
            textDirection: TextDirection.ltr,
            maxLines: maxLines,
          ),
        ),
      ),
    );
  }
}

/// اسم بديل لرقم قصير لا ينعكس، انظر [NumberText] لتوثيق
/// الاستعمال. الأرقام فيه مشرقية أيضاً، فلا إنجليزي.
typedef LtrText = NumberText;
