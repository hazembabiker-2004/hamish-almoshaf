# تنزيل هامش المصحف من GitHub Actions

workflow في `.github/workflows/build-apk.yml` يبني APK وAAB موقعين
بمفتاح الإصدار من GitHub Secrets فقط، ويرفعهما artifact، وينشرهما
في GitHub Release دائم عند وسم `v*` أو تشغيل يدوي بوسم. لا سر ولا
مفتاح ولا ملف Firebase في المستودع العام أبداً.

## خطوات حازم وحده من واجهة GitHub

1. منح صلاحية workflows: افتح المستودع ثم Settings ثم Actions ثم
   General واختر Read and write permissions واحفظ. وإن منع دفع ملف
   workflow من Muse لصلاحية تطبيق GitHub، أنشئ الملف بنفسك من
   واجهة GitHub: Add file ثم Create new file واكتب المسار
   `.github/workflows/build-apk.yml` والصق محتوى الملف المحلي نفسه.
2. إضافة الأسرار: Settings ثم Secrets and variables ثم Actions ثم
   New repository secret، وأضف:
   - `RELEASE_KEYSTORE_BASE64`: ملف مفتاح الإصدار مشفراً base64.
   - `RELEASE_STORE_PASSWORD`: كلمة سر المخزن.
   - `RELEASE_KEY_ALIAS`: اسم المفتاح.
   - `RELEASE_KEY_PASSWORD`: كلمة سر المفتاح.
   - `GOOGLE_SERVICES_JSON_BASE64`: ملف google-services.json مشفراً
     base64 لتفعيل Firebase في بناء Actions.
   لا ترسل أياً منها في المحادثة ولا تضعها في ملف بالمستودع.
3. التشغيل: تبويب Actions ثم workflow البناء ثم Run workflow،
   واكتب وسم إصدار مثل `v0.1.0` إن أردت Release دائماً.
4. التنزيل: من صفحة التشغيل قسم Artifacts، أو من Releases عند
   نشر وسم، وطابق حجم APK وبصمته في ملخص التشغيل.

لا يعد CI عاملاً قبل أول تشغيل أخضر فعلي وتنزيل متحقق منه.
