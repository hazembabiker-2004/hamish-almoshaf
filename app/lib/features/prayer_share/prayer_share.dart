/// مشاركة مواقيت الصلاة صورة في «هامش المصحف».
///
/// المدخل الوحيد للربط من صفحة المواقيت هو [showPrayerShareSheet]:
/// تمرر له مواقيت اليوم كما حسبتها الصفحة واسم المدينة وبلدها
/// وطريقة الحساب، فيفتح لوحاً سفلياً يختار فيه المستخدم بطاقة
/// مواقيت اليوم كاملة أو بطاقة صلاة واحدة لوحدها وخلفيتها من
/// خلفيات مشاركة الآية نفسها، ثم ينزل الصورة في ذاكرة الهاتف
/// العامة أو يشاركها مشاركة أصلية.
///
/// التنزيل والمشاركة والالتقاط يعاد استعمالها من مشاركة الآية
/// كما هي دون تعديلها: قناة MethodChannel الأصلية نفسها
/// (app.hamishalmushaf.quran/share_ayah) تحفظ تحت
/// Pictures/هامش المصحف وتفتح نافذة اختيار التطبيق، فلا كود
/// أصلي جديد ولا إذن جديد لهذه الميزة.
library;

export 'package:hamish_almushaf/features/prayer_share/prayer_image_card.dart';
export 'package:hamish_almushaf/features/prayer_share/prayer_share_data.dart';
export 'package:hamish_almushaf/features/prayer_share/prayer_share_sheet.dart';
