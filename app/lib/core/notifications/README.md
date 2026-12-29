# الإشعارات المحلية — العقد والتكامل

إشعارات «هامش المصحف» محلية بمنبهات `AlarmManager` على
الجهاز نفسه، ودفع Firebase للمناسبات والتحديثات وحده، بلا
Supabase وبلا أي حزمة خارجية. خمس قنوات Android: مواقيت
(`hamish_prayer`، أهمية عالية)، أذكار (`hamish_adhkar`)،
ورد (`hamish_wird`)، رمضان (`hamish_ramadan`، أهمية عالية:
قبل الإفطار وعنده وقبل الإمساك وعنده)، مناسبات وتحديثات
(`hamish_occasions`، لدفع Firebase)، وكلها بأيقونة التطبيق
الرسمية صغيرة (`ic_stat_hamish`) وكبيرة بجانب النص ولون
المسجد من الهوية.

## الإشعار الغني الكامل (0.1.8)

كل إشعار بكل بياناته بلا إزعاج: عنوان، ونص كامل مفتوح —
ذكر كامل من حصن المسلم يتناوب كل يوم في الأذكار وبعد
الصلاة، وآية كاملة بسورةها ورقمها في الورد، ووقت الصلاة
ومدينتها في المواقيت، ويوم رمضان ووقت الإفطار والإمساك
ومدينتهما ودعاء في رمضان — وسطر بيانات تحت العنوان
(المصدر وعدد التكرار والوقت والمدينة حيث يناسب)، وأزرار
«فتح» على باب الإشعار في التطبيق و«استماع» حيث يناسب
و«ذكر لاحقاً» يعيد جدولة الإشعار نفسه بعد 15 دقيقة بلا
فتح التطبيق. دفع Firebase يعرض بالغنى نفسه من بيانات
الرسالة (`title` و`body` و`subText` و`section` و
`listenSection` و`snoozeMinutes` و`channel`)، ورسائل
الخلفية يعرضها النظام على قناة المناسبات بالأيقونة
الرسمية ولون الهوية من المانيفست.

## الملفات

- Dart: `lib/core/notifications/` — نماذج وإعدادات قابلة للضبط
  (`notification_models.dart`)، مخطط نقي (`notification_planner.dart`)،
  عقد منصة وتنفيذه (`notifications_platform.dart`)، خدمة تحفظ
  الإعدادات وتحسب المواقيت وتجدول (`notifications_service.dart`).
- Kotlin: `android/app/src/main/kotlin/app/hamishalmushaf/quran/notifications/`
  — القنوات، المخزن، المجدول، مستقبِل المنبه والعرض، مستقبِل
  الإقلاع، ومعالج MethodChannel.
- مقتطف manifest للدمج: `android/notifications_manifest_snippet.xml.txt`
  (وكيل الإشعارات لا يعدل manifest ولا MainActivity ولا الشاشات؛
  الدمج بيد القائد التقني كما تحت).

## كيف تحسب المواقيت من Dart وتمرر

Android لا يحسب شيئاً؛ كل الحساب في Dart:

1. `NotificationsService.prayerInstantsForDay(city:, method:, asrFactor:)`
   ينادي `PrayerCalculator.compute` الموجودة في
   `lib/core/data/prayer/` بإحداثيات المدينة المختارة وفارقها عن
   UTC وطريقة الحساب ومثل العصر، وهي الاختيارات نفسها المحفوظة
   في شاشة المواقيت.
2. الحاسبة تعيد أوقاتاً حاملة ساعة المدينة. لحظة الإطلاق
   الحقيقية = ساعة المدينة ناقص فارقها عن UTC، وتبنى UTC
   صراحة في الخدمة، فيصح التنبيه ولو اختلفت منطقة ساعة الجهاز
   عن المدينة المختارة. الشروق لا إشعار له؛ الصلوات الخمس فقط.
3. `NotificationPlanner.plan` يبني خطة أفق 7 أيام: صلوات كل
   يوم (ناقص دقائق التذكير المضبوطة قبلها إن وجدت)، وأذكار
   صباح/مساء وورد بأوقاتها المضبوطة على ساعة الجهاز، وتنبيهات
   رمضان في أيامه بالتقويم الهجري الحسابي الجدولي (أو أيام
   تجربة وضع رمضان اليدوية إن مررت للخدمة): قبل الإفطار
   بدقائق مضبوطة (افتراضياً 15) وعند مغربه، وقبل الإمساك
   بدقائق مضبوطة (افتراضياً صفر) وعند فجره. إن كانت مواقيت
   الصلاة مفعلة عند الوقت نفسه بلا دقائق قبل، لم يتكرر تنبيه
   «عنده» في اللحظة نفسها. الحساب قد يختلف عن رؤية الهلال أو
   إعلان البلد بيوم، وإعلان البلد هو المعتمد في الصيام.
   ويحذف المخطط ما فات وقته، ويرتب بالإطلاق.
4. الخطة تعبر MethodChannel دفعة واحدة إلى Kotlin فيسلّح
   منبهاً لكل إشعار ويحفظه في مخزن SharedPreferences.

معرفات ثابتة لا تتداخل، وإعادة التخطيط تستبدل القديم لا
تضاعفه: مواقيت `100000 + يوم×10 + ترتيب الصلاة`، أذكار
`200000 + يوم×10 (+1 للمساء)`، ورد `300000 + يوم×10`،
رمضان `400000 + يوم×10 + خانة` (0 قبل الإمساك، 1 عنده،
2 قبل الإفطار، 3 عنده)، تجربة الإعدادات
`900000 + ترتيب الفئة`.

الأفق حد صادق: المنبهات لا تتجدد وحدها ولا خادم يوقظ التطبيق،
فإن لم يفتح التطبيق 7 أيام توقفت الإشعارات حتى يفتح فيجدد
الأفق بـ `refresh`. إعادة الإقلاع تسلّح ما بقي في المخزن فقط
وترمي ما فات دون عرضه متأخراً.

## عقد MethodChannel

الاسم حرفياً: `app.hamishalmushaf.quran/notifications`

| الطريقة | الوسائط | العائد |
|---|---|---|
| `getPermissionStatus` | — | `{notificationsGranted, exactAlarmsAllowed, sdkInt}` |
| `requestNotificationPermission` | — | `bool` المنح؛ يطلب الحوار إن لزم |
| `openExactAlarmSettings` | — | `bool` فتحت الشاشة فعلاً |
| `openNotificationSettings` | — | `bool` فتحت الشاشة فعلاً |
| `schedule` | `{items: [{id, channel, title, body, triggerAtMillis}]}` | `{scheduled, exact, inexact, skippedPast}` |
| `cancel` | `{ids: [int]}` | `int` عدد الملغى |
| `cancelChannel` | `{channel}` | `int` عدد الملغى |
| `cancelAll` | — | `int` عدد الملغى |
| `getScheduled` | — | قائمة عناصر بصورة `schedule` نفسها |
| `showNow` | عنصر واحد بحقول `schedule` | `bool` عرض فعلاً |

`channel` إحدى `hamish_prayer` / `hamish_adhkar` / `hamish_wird` /
`hamish_ramadan`
وغيرها خطأ صريح `bad_args`/`bad_item`، لا صمت. الماضي في
`schedule` يرفض ويعدّ في `skippedPast` ولا يعرض فوراً.

## الأذونات والدقة بصدق

- إذن الإشعارات (`POST_NOTIFICATIONS`، Android 13+) يطلب عند
  تفعيل المستخدم فئة من الإعدادات فقط، عبر
  `NotificationsService.applySettings`؛ فتح التطبيق و`refresh`
  لا يطلبان شيئاً أبداً. إن رفض، تحفظ الإعدادات وتجدول
  المنبهات لكن النظام لن يعرض حتى يمنح، وعلى الواجهة إظهار
  ذلك من `permissionStatus` وعرض `openNotificationSettings`.
- المنبه الدقيق (Android 12+) بإذن `SCHEDULE_EXACT_ALARM` يمنحه
  المستخدم من إعدادات النظام. عند وجوده
  `setExactAndAllowWhileIdle` فيصل التنبيه في وقته؛ وعند غيابه
  `setAndAllowWhileIdle` غير الدقيق وقد يؤخره النظام ويجمعه،
  وحصيلة `schedule` تقول كم إشعاراً غير دقيق لتعرض الواجهة
  التحذير وزر `openExactAlarmSettings` بموافقة المستخدم، لا
  فتح تلقائي. لا نستعمل `USE_EXACT_ALARM` المقيد في Play.
- إعادة الجدولة بعد الإقلاع وتحديث التطبيق وتغيير الساعة أو
  المنطقة الزمنية بمستقبِل `BootReceiver` من المخزن المحلي.

## التكامل المطلوب من القائد التقني (لم ينفذ هنا)

1. دمج مقتطف `android/notifications_manifest_snippet.xml.txt`:
   الأذونات الثلاثة داخل `manifest` والمستقبِلان داخل
   `application`.
2. في `MainActivity.kt` تسجيل المعالج وتمرير نتيجة الإذن:

```kotlin
import app.hamishalmushaf.quran.notifications.NotificationsPlugin

// داخل configureFlutterEngine بعد تسجيل القنوات الموجودة:
notificationsPlugin = NotificationsPlugin.register(
    flutterEngine.dartExecutor.binaryMessenger, this)

// وداخل MainActivity:
override fun onRequestPermissionsResult(
    requestCode: Int, permissions: Array<out String>,
    grantResults: IntArray,
) {
    if (notificationsPlugin?.onRequestPermissionsResult(
            requestCode, grantResults) != true) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
```

   بلا تمرير نتيجة الإذن يبقى مستقبل
   `requestNotificationPermission` في Dart معلقاً عند أول طلب
   حقيقي على Android 13+؛ فهذا السطر شرط عمل لا تحسين.
3. واجهة الإعدادات: مفاتيح الفئات الأربع وأوقات الصباح/المساء/
   الورد ودقائق التذكير قبل الصلاة والإفطار والإمساك تنادي
   `applySettings` باختيار المدينة/الطريقة/العصر الحالي وحالة
   تجربة وضع رمضان، وتعرض تحذيري الإذن والدقة من الحصيلة،
   وزر تجربة `showTest`.
4. عند فتح التطبيق تنادى `refresh` باختيار المواقيت الحالي
   وحالة تجربة وضع رمضان لتجديد أفق الأيام السبعة، بلا طلب إذن.
5. البناء اليدوي بلا Gradle: ملفات Kotlin الستة في
   `notifications/` تدخل تجميع dex مع `MainActivity.kt`، ولا
   تبعية جديدة؛ `org.json` و`Notification.Builder` من Android
   نفسه وminSdk 26 يكفي للقنوات.

## RTL أولاً والمزامنة والذكر والآية الإضافيان (2026-12-29)

- كل إشعار يعبر إلى Android بعلامة RLM (`\u200F`) قبل العنوان
  والنص وسطر البيانات، وعلم `rtl: true` و`appName: هامش المصحف`
  في عقد القناة، واسم التطبيق أول سطر البيانات دائماً؛ فوق ذلك
  يعرض النظام اسم التطبيق من المانيفست وأيقونته الرسمية صغيرة
  وكبيرة كاملة بجانب النص كما في `NotificationPoster`.
- مزامنة فورية: كل `applySettings` أو `refresh` يحسب الخطة
  الجديدة ثم يحذف من النظام كل مجدول قديم لم يعد فيها
  (`cancel` بمعرفاته) قبل جدولة الجديد، وما بقي بمعرفه الثابت
  يستبدل نصه ووقته؛ فلا بقايا إعداد سابق ولا إشعار مكرر.
  `cancelNotification(id)` و`cancelAllNotifications()` حذف
  فوري صريح من الخدمة.
- إشعاران إضافيان مستقلان في `NotificationSettings`، مغلقان
  افتراضياً ككل الفئات: `dailyDhikrEnabled` ووقته (افتراضياً
  10:00، قناة الأذكار، معرف `200000 + يوم×10 + 2`، عنوان «ذكر
  اليوم» بذكر كامل ومصدره وتكراره) و`dailyAyahEnabled` ووقته
  (افتراضياً 07:00، قناة الورد، معرف `300000 + يوم×10 + 1`،
  عنوان «آية اليوم» بآية كاملة وسورتها ورقمها، مختلفة عن آية
  الورد المسائية). واجهة الإعدادات تحتاج مفتاحين ووقتين لهما
  ليفعّلهما المستخدم؛ الخدمة والمخطط جاهزان.
- فوري عند الطلب: `showDhikrNow()` و`showAyahNow()` يعرضان الآن
  بمحتوى حقيقي (ذكر من حصن المسلم، آية من المصحف) بمعرفين
  ثابتين 910001 و910002، فإعادة العرض تعدّل المعروض نفسه ولا
  تكدّس نسخاً؛ و`false` بصدق إن رفض إذن الإشعارات.
- حد صادق خارج Dart: حذف إشعار **معروض فعلاً** من درج النظام
  يحتاج `NotificationManager.cancel(id)` في
  `NotificationScheduler.cancel` بكوتلن؛ الحالي يلغي المنبه
  والمخزن فقط. تعديل المعروض بمعرفه نفسه يعمل أصلاً
  (`manager.notify(id, ...)` يستبدل).
