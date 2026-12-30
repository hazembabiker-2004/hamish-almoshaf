# AAB والتوقيع وقياس حجم التنزيل لكل جهاز

جهّز عماد البنية في 2026-12-28 وحدّث لآخر نسخة **0.2.8+18** في 2026-12-30، بلا أي مفتاح في المستودع، وبلا نشر في Play،
وبلا إنشاء مفتاح رفع نيابة عن حازم. هذا الملف يشرح ما جهز، وما قيس
فعلاً، وما بقي لحازم وحده.

## ما جهز في المشروع

| الملف | ما فيه |
|---|---|
| `app/android/app/build.gradle.kts` | إعداد توقيع إصدار يقرأ `key.properties` خارج Git: من متغير البيئة `HAMISH_KEY_PROPERTIES` (الأفضل، ملف خارج مجلد المشروع أصلاً) أو `android/key.properties` المستثنى في `.gitignore`. يتحقق من اكتمال المفاتيح الأربعة ووجود ملف المخزن ويفشل بأسماء الناقص فقط دون طباعة أي قيمة |
| `app/android/key.properties.example` | مثال موثق بلا أي قيم: `storeFile` و`storePassword` و`keyAlias` و`keyPassword` فارغة، وشرح الحفظ والفقدان |
| `app/.gitignore` | `key.properties` و`**/key.properties` و`*.keystore` و`*.jks` و`*.aab` و`*.apks` مستثناة، والمثال وحده مستثنى من الاستثناء. فاحص الأسرار `app/tool/secret_scan.py` يرفض `key.properties` الحقيقي إن دخل الشجرة |
| `app/tool/build_aab.sh` | بناء النشر الرسمي: `flutter build appbundle --release` ثم قياس bundletool وبوابة الحجم |
| `app/tool/build_aab_manual.py` | بناء AAB يدوي للقياس فقط من وسائط APK اليدوي، وقياس أي AAB بـ`--measure` |

سلوك غياب المفتاح مقصود وصريح: بلا `key.properties` يوقّع بناء
الإصدار بمفتاح debug مع تحذير Gradle واضح، فيصلح للقياس والتجربة
فقط ولا يصلح للنشر. وبضبط `HAMISH_REQUIRE_RELEASE_SIGNING=1`
يفشل البناء مغلقاً قبل إنتاج أي حزمة، وهو الوضع الواجب لبناء
النشر الرسمي حتى لا تخرج حزمة موقعة خطأً بصمت.

## بناء AAB الرسمي وقياسه

```bash
cd app
HAMISH_KEY_PROPERTIES=/مسار/خارج/المستودع/key.properties \
HAMISH_REQUIRE_RELEASE_SIGNING=1 \
tool/build_aab.sh
```

ينتج `build/app/outputs/bundle/release/app-release.aab` موقّعاً
بمفتاح الرفع، ثم يشغّل السكربت bundletool الرسمي:
`validate` ثم `build-apks` ثم
`get-size total --dimensions=ABI,SCREEN_DENSITY,LANGUAGE`،
ويفشل إن تجاوز أكبر حجم تنزيل لجهاز واحد سقف 25,000,000 بايت،
وينذر إن تجاوز هدف 24,000,000 (`SIZE_BUDGET.md`).
bundletool من `BUNDLETOOL_JAR` أو
`~/workspace/toolchains/bundletool/bundletool-all-*.jar`
(المثبت محلياً 1.18.3 من إصدارات google/bundletool الرسمية)
أو أمر `bundletool` على PATH. لا يدخل bundletool المستودع.

تنبيه بيئة صادق: بناء Gradle نفسه لم يشغّل هنا لأن بيئة التنفيذ
تقتل عملية Gradle daemon عند أول اتصال
(`Could not dispatch a message to the daemon`، موثق في
`BUILD_STATUS.md` و`android/gradle.properties`)، فإعداد التوقيع
مكتوب بنمط Flutter الرسمي ولم يقيّم ببناء Gradle محلي بعد؛ أول
تشغيل له يكون في CI أو جهاز حازم، وقياس AAB الناتج بالسكربت نفسه.

## ما بني وقيس فعلاً في 2026-12-28 (للقياس فقط)

بنى `tool/build_aab_manual.py` حزمة AAB حقيقية الشكل من وسائط آخر
APK يدوي موثق نفسه (موارد proto مقلّصة بـR8، وdex، ومكتبات
arm64-v8a، وأصول Flutter) بـbundletool 1.18.3 `build-bundle`
بتقسيم معمارية/كثافة/لغة ومكتبات أصلية غير مضغوطة في حزم
الأجهزة وبذرة المصحف `.gz` مخزنة بلا إعادة ضغط، ووقّعها بمفتاح
debug المحلي. اسمها نفسه يقول حقيقتها:
`app/build/manual/aab/hamish-almushaf-0.1.0-debug-signed-measurement-only.aab`
— **ليست AAB نشر** ولا ترفع إلى Play.

- حجم ملف AAB: **11,709,276 بايت**، SHA-256:
  `0de90a837d8bd441c1e0c5e138bca308fb302c7c53fca450d06fc49ea355dcdf`
  (المكتبات الأصلية مضغوطة داخل ملف الحزمة نفسه، فحجمه أصغر من
  APK؛ الرقم الملزم هو حجم تنزيل الجهاز أدناه لا حجم الملف).
- `bundletool validate`: ناجح، و`jarsigner -verify`: موقّعة
  بشهادة debug ذاتية التوقيع كما هو متوقع للقياس فقط.
- حجم التنزيل لكل جهاز (`get-size total`، 518 تركيبة
  معمارية/كثافة/لغة، عمود MAX): أكبر قيمة **11,328,780 بايت**
  (arm64-v8a وXXXHDPI)، وللعربية XXXHDPI ‏11,327,482 بايت،
  وأصغر قيمة 11,287,710 بايت. هذا حجم التنزيل المضغوط كما
  يقدره bundletool لتسليم Play، وهو دون هدف 24,000,000 بهامش
  12,671,220 بايت ودون سقف 25,000,000 بهامش 13,671,220 بايت.
- للمقارنة الصادقة مع قياس APK اليدوي السابق: مجموع حزم الجهاز
  المثبتة نفسها (master + arm64-v8a + XXXHDPI + العربية) =
  **22,134,267 بايت**، وهو أيضاً دون الهدف والسقف، ويقارب APK
  اليدوي 22,431,641 بايت لأن الجهاز لا ينزّل إلا معماريته
  وكثافته ولغته.
- حدود القياس: معمارية arm64-v8a وحدها لأن وسائط البناء اليدوي
  arm64 فقط. AAB النشر من Gradle سيحمل أيضاً armeabi-v7a
  وx86_64 فيكبر ملف الحزمة، لكن كل جهاز ينزّل معماريته وحدها
  فيبقى حجم تنزيله قريباً من هذا القياس، ويعاد القياس إلزامياً
  على AAB النشر نفسه قبل أي رفع.

## حالة 0.2.8 المنشورة — 2026-12-30 (الأحدث)

Release دائم v0.2.8 على GitHub فيه APK ‏arm64 ‏**13,261,344 بايت**
(تحت سقف 25,000,000 بهامش 11,738,656) SHA-256
`b277153fe8c6453e87fa133ae79e79cbbe51c5fc08f4d7137c9ebb91453214cd`
وAAB ‏**64,646,182 بايت** SHA-256
`78f1c61dac869a6bb305bdf148e737eef2b57b8d06571474455a113edea34de4`.
APK المنزّل متحقق: حزمة `app.hamishalmushaf.quran` إصدار 0.2.8
رمز 2018، minSdk ‏26، targetSdk ‏36، توقيع v2 بشهادة
CN=Hamish Al-Mushaf نفسها فيثبت فوق 0.2.7، zipalign ناجح، وبلا
`google-services.json` داخله. حجم ملف AAB متعدد المعماريات ليس
حجم تنزيل جهاز؛ قياس bundletool لتنزيل كل جهاز يعاد على AAB رفع
Play نفسه قبل رفعه، وبوابة 25,000,000 قائمة في `tool/build_aab.sh`.

## ما بقي لحازم وحده: مفتاح الرفع

1. إنشاء مفتاح الرفع Upload Key مرة واحدة على جهازه بـkeytool
   (مثال القالب، والقيم وكلمات المرور يختارها هو ولا ترسل في
   محادثة):
   `keytool -genkeypair -v -keystore <مسار-خارج-المستودع>/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias <اسم-مستعار>`
2. حفظ ملف المخزن وكلمة مروره في مكانين منفصلين آمنين، ونسخ
   `key.properties.example` إلى `key.properties` خارج Git وملؤه
   هناك وحده. فقدهما يمنع تحديث التطبيق بهويته نفسها حتى يعيد
   تعيين مفتاح الرفع دعم Play.
3. عند أول رفع: تفعيل Play App Signing في Play Console فيحفظ
   Google مفتاح التوقيع النهائي، ويبقى مفتاح الرفع مسؤوليته.
4. بناء AAB النشر بـ`tool/build_aab.sh` مع
   `HAMISH_REQUIRE_RELEASE_SIGNING=1`، واعتماد قياس bundletool
   على ذلك الملف نفسه، ثم الرفع بقراره وحده.

لا مفتاح أنشئ في هذه الخطوة، ولا قيمة سر كتبت في أي ملف، ولا
شيء رفع إلى Play Console.
