/// مشاركة الآية صورة في «هامش المصحف» — يوسف التفاعل.
///
/// المدخل الوحيد للربط من المصحف هو [showShareAyahSheet] تمرر له
/// السورة والآية المختارتان كما هما من بيانات المصحف. البطاقة
/// بهوية الهامش الحيّ والنجمة الثمانية وخط أميري ونسبة السورة
/// والآية وإسناد Tanzil واسم التطبيق بالرقعة كاملاً، بمقاسات
/// مربعة وطولية وقصصية وخلفيات فاتحة وداكنة قوية التباين،
/// وتلتقط RepaintBoundary إلى PNG بعرض 1080.
///
/// الحفظ في ذاكرة الهاتف العامة والمشاركة الأصلية يمران بعقد
/// MethodChannel موثق في share_ayah_platform.dart وCONTRACT.md
/// بجانب هذا الملف؛ جانب Dart منفذ كاملاً، والتنفيذ الأصلي في
/// Kotlin وربط زر المصحف عند المنسق لأنهما خارج حدود هذه الميزة.
library;

export 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';
export 'package:hamish_almushaf/features/share_ayah/share_ayah_platform.dart';
export 'package:hamish_almushaf/features/share_ayah/share_ayah_sheet.dart';
