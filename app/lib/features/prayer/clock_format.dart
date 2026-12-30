/// تنسيق الساعة الواحد للتطبيق كله: نظام ١٢ ساعة دائماً
/// بأرقام عربية مشرقية و«صباحاً/مساءً» مكتوبة، في المواقيت
/// والودجت والإشعارات والإعدادات والنسخ الاحتياطي والمشاركة.
///
/// لا موضع في التطبيق يعرض ساعة بنظام ٢٤؛ كل موضع تنسيق
/// وقت يمر من هنا (ويطابقه `clockLabel` الأصلي في
/// `HamishWidgetNativeData.kt` للودجت حين لا يعمل Dart)،
/// فلا تتفرق الصيغ ولا يرى المستخدم ١٨:٣٠ في مكان
/// و٦:٣٠ مساءً في آخر. مدد التشغيل والعد التنازلي ليست
/// ساعة يوم فتبقى بصيغتها المدة.
library;

import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show arabicIndicDigits;

/// ساعة اليوم بنظام ١٢ من ساعة ٢٤: صفر و١٢ كلاهما ١٢.
int hour12Of(int hour24) {
  final int hour = hour24 % 24;
  final int rest = hour % 12;
  return rest == 0 ? 12 : rest;
}

/// فترة اليوم مكتوبة من ساعة ٢٤: قبل الظهر صباحاً وبعده مساءً.
String clockPeriodAr(int hour24) => hour24 % 24 < 12 ? 'صباحاً' : 'مساءً';

/// ساعة ودقيقة بنظام ١٢: «٦:٠٥ مساءً» و«١٢:٠٠ صباحاً».
String formatClock12ArParts(int hour24, int minute) {
  final String minuteText = minute.toString().padLeft(2, '0');
  return '${arabicIndicDigits(hour12Of(hour24))}:'
      '${arabicIndicDigits(minuteText)} ${clockPeriodAr(hour24)}';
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
