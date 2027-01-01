/// تنسيق الساعة الواحد للتطبيق كله: نظام ١٢ ساعة دائماً
/// بأرقام عربية مشرقية والساعة فقط، بلا «صباحاً/مساءً»
/// بقرار حازم، في المواقيت والودجت والإشعارات والإعدادات.
///
/// لا موضع في التطبيق يعرض ساعة بنظام ٢٤؛ كل موضع تنسيق
/// وقت يمر من هنا (ويطابقه `clockLabel` الأصلي في
/// `HamishWidgetNativeData.kt` للودجت حين لا يعمل Dart).
library;

import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show arabicIndicDigits;

/// ساعة اليوم بنظام ١٢ من ساعة ٢٤: صفر و١٢ كلاهما ١٢.
int hour12Of(int hour24) {
  final int hour = hour24 % 24;
  final int rest = hour % 12;
  return rest == 0 ? 12 : rest;
}

/// ساعة ودقيقة بنظام ١٢ والساعة فقط: «٦:٠٥» و«١٢:٠٠».
String formatClock12ArParts(int hour24, int minute) {
  final String minuteText = minute.toString().padLeft(2, '0');
  return '${arabicIndicDigits(hour12Of(hour24))}:'
      '${arabicIndicDigits(minuteText)}';
}

/// لحظة على ساعة الجهاز بنظام ١٢، وهي صيغة كل ساعة معروضة.
String formatClock12Ar(DateTime moment) {
  final DateTime local = moment.toLocal();
  return formatClock12ArParts(local.hour, local.minute);
}

/// ساعة بنظام ١٢ بلا فترة، لمواضع ضيقة الفترة فيها مكتوبة
/// بجانبها أصلاً أو اسم الصلاة يدل عليها: «٦:٠٥».
String formatClock12ArShort(DateTime moment) {
  final DateTime local = moment.toLocal();
  final String minuteText = local.minute.toString().padLeft(2, '0');
  return '${arabicIndicDigits(hour12Of(local.hour))}:'
      '${arabicIndicDigits(minuteText)}';
}

/// عزل اتجاه أيسر-لأيمن لنص رقمي (عد تنازلي أو ساعة)
/// داخل جملة عربية، فلا ينعكس ترتيب مجموعات أرقامه
/// بفعل اتجاه الفقرة اليميني: «٠١:٢٣:٤٥» تبقى كما هي.
String ltrIsolate(String text) => '\u2066$text\u2069';
