# عقد ربط «مشاركة الآية صورة» — للمنسق

منفذ في هذه الميزة (Dart كاملاً): بطاقة آية بهوية الهامش الحيّ
والنجمة الثمانية وخط أميري ونسبة السورة والآية وإسناد Tanzil واسم
التطبيق بالرقعة كاملاً، مقاسات مربعة 1080×1080 وطولية 1080×1350
وقصصية طولية 1080×1920، خلفيات فاتحة وداكنة قوية التباين، لوح
اختيار بأزرار مكتوبة بارتفاع 56 على الأقل، التقاط RepaintBoundary
إلى PNG بعرض 1080، وعميل MethodChannel كامل بترجمة أخطاء عربية
صادقة. بلا أي أيقونة حالة، وبلا أي وضع بديل للواجهة.

غير منفذ لأنه خارج حدود ملفات الميزة، ويحتاج المنسق خطوتين:

## 1. ربط زر المشاركة في المصحف (نبيل الهامش / المنسق)

في `lib/features/mushaf/mushaf_screen.dart` الدالة `_share()`
تعرض حالياً حوار نسخ نصي. الاستبدال المقترح بسطر واحد مع إبقاء
النسخ النصي إن أراده حازم خياراً ثانياً داخل الحوار:

```dart
import 'package:hamish_almushaf/features/share_ayah/share_ayah.dart';

void _share() {
  final surah = _surah;
  final selected = _selectedAyah;
  if (surah == null || selected == null) return;
  unawaited(showShareAyahSheet(context, surah: surah, ayah: selected));
}
```

لا تغيير في `ayah_page.dart`: زر «مشاركة» الحالي و`onShare` كما هما.
نص الآية يمرر حرفياً `selected.textUthmani`؛ إن كانت الآية الأولى
من سورة فيها بسملة مدمجة ظهرت البسملة في الصورة كما في المصحف،
وهذا قرار عرض عند المنسق إن أراد فصلها كما في صفحة القراءة.

## 2. التنفيذ الأصلي في Kotlin (عماد البنية / المنسق)

لا توجد قناة أصلية جاهزة لحفظ صورة أو مشاركتها؛ قنوات الصوت
والتنزيل خاصة بالصوت في `Music/هامش المصحف`. تسجل في
`MainActivity.kt` قناة جديدة بجانب القنوات الحالية:

- اسم القناة حرفياً: `app.hamishalmushaf.quran/share_ayah`

### الطريقة `saveImage`

الوسائط من Dart: `fileName` (نص مثل
`hamish-ayah-112-1-square-paper.png`)، و`pngBytes` (ByteArray)،
و`mimeType` وهو `image/png`.

المطلوب: حفظ الصورة في ذاكرة الهاتف العامة تحت
`Pictures/هامش المصحف` لتبقى بعد حذف التطبيق وتظهر في المعرض:

- Android 10 (API 29) فأحدث: MediaStore Images بمسار نسبي
  `Pictures/هامش المصحف` و`IS_PENDING` أثناء الكتابة، بلا إذن
  تخزين. إن وجد ملف بالاسم نفسه أضف لاحقة رقمية ولا تستبدل صورة
  سابقة للمستخدم.
- Android 8–9 (API 26–28): الكتابة في المجلد العام
  `Pictures/هامش المصحف` ثم مسح وسائط (MediaScannerConnection)،
  ويحتاج إذن `WRITE_EXTERNAL_STORAGE` بـ `maxSdkVersion="28"` في
  المانيفست يطلب عند أول حفظ فقط. غياب الإذن يرجع خطأ
  `permission_denied`.
- النجاح يرجع خريطة: `uri` (نص، مثل `content://...`)،
  و`displayPath` (نص مكتوب للمستخدم، مثل
  `Pictures/هامش المصحف`)، و`sizeBytes` (عدد بايتات الملف).
- الفشل يرجع PlatformException برمز `save_failed` أو
  `permission_denied` أو `invalid_arguments` عند وسائط ناقصة.

### الطريقة `shareImage`

الوسائط من Dart: `fileName` و`pngBytes` و`mimeType` كما سبق،
و`chooserTitle` (نص عنوان نافذة الاختيار)، و`text` (نص الآية
ونسبتها وإسناد Tanzil مرافقاً للصورة).

المطلوب: مشاركة أصلية بصورة واحدة:

- كتابة البايتات في `cacheDir/share_ayah/<fileName>` (مجلد مؤقت
  خاص بالتطبيق، لا ذاكرة عامة، فالمشاركة لا تترك نسخة في المعرض).
- معرف `content://` عبر FileProvider بسلطة
  `${applicationId}.fileprovider`؛ يحتاج المنسق إضافة provider في
  المانيفست وملف `res/xml/file_paths.xml` فيه
  `<cache-path name="share_ayah" path="share_ayah/"/>` فقط.
- Intent بنوع `ACTION_SEND` وtype هو `image/png`، و`EXTRA_STREAM`
  المعرف، و`EXTRA_TEXT` النص المرافق، وعلم
  `FLAG_GRANT_READ_URI_PERMISSION`، ثم
  `Intent.createChooser(intent, chooserTitle)`.
- النجاح يرجع `true` عند فتح نافذة الاختيار. الفشل يرجع
  PlatformException برمز `share_failed` أو `invalid_arguments`.

### قبل تنفيذ Kotlin

جانب Dart جاهز وسيظهر للمستخدم بصدق: «حفظ الصورة ومشاركتها غير
متاحين بعد على هذا الجهاز» عند غياب القناة، فلا نجاح مدعى. بعد
تنفيذ Kotlin تختبر الميزة على جهاز حقيقي: حفظ في المعرض، ومشاركة
إلى تطبيق خارجي، ورفض إذن التخزين على Android 8–9 إن توفر جهاز.
