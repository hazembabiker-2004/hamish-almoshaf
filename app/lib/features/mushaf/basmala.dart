import 'package:hamish_almushaf/core/data/models.dart';

/// فصل البسملة للعرض فقط، كما قرر في TANZIL_SLICE.md §3.
///
/// البسملة مخزنة مدمجة في الآية الأولى حرفياً ولا تحذف من البيانات.
/// إن بدأت الآية الأولى بنص البسملة نفسه متبوعاً بمسافة، تعرض عنواناً
/// فوق الصفحة ويعرض الباقي آية أولى برقمها، والربط بينهما بمسافة واحدة
/// يعيد النص الأصلي حرفاً حرفاً (مثبت باختبار).
/// سورتا التين والقدر ببسملة إدغام مختلفة الصورة، فلا تفصلان وتبقى
/// آيتهما الأولى كاملة كما هي، والتوبة بلا بسملة أصلاً.
({String? heading, String rest}) splitBasmalaForDisplay(
  String firstAyahText,
  String basmalaText,
) {
  final prefix = '$basmalaText ';
  if (basmalaText.isNotEmpty && firstAyahText.startsWith(prefix)) {
    return (
      heading: basmalaText,
      rest: firstAyahText.substring(prefix.length),
    );
  }
  return (heading: null, rest: firstAyahText);
}

/// اسم مكان النزول بالعربية من نوع النزول في بيانات المصحف.
String revelationLabel(RevelationType revelationType) {
  return switch (revelationType) {
    RevelationType.meccan => 'مكية',
    RevelationType.medinan => 'مدنية',
  };
}
