# تنزيل هامش المصحف من GitHub Actions

workflow في `.github/workflows/build-apk.yml` يبني APK وAAB موقعين
بمفتاح الإصدار من GitHub Secrets فقط، ويرفعهما artifact، وينشرهما
في GitHub Release دائم عند وسم `v*` أو تشغيل يدوي بوسم. لا سر ولا
مفتاح ولا ملف Firebase في المستودع العام أبداً.

## الحالة المتحققة 2026-12-29

- صلاحيات حازم وصلت Secure Vault كموصل `custom.hamish-github-actions`
  واستعملت بلا كشف أي سر؛ الأسرار الخمسة (`RELEASE_KEYSTORE_BASE64`
  و`RELEASE_STORE_PASSWORD` و`RELEASE_KEY_ALIAS` و`RELEASE_KEY_PASSWORD`
  و`GOOGLE_SERVICES_JSON_BASE64`) وضعت مشفرة في GitHub Secrets من
  الملفات الخاصة محلياً بلا طباعة قيم.
- أول تشغيل أخضر كامل: 52398366773
  https://github.com/hazembabiker-2004/hamish-almoshaf/actions/runs/52398366773
  تحليل صفر واختبارات (عدا اللقطات الذهبية المحلية) وبناء APK/AAB
  وقياس حجم وartifact وRelease.
- Release دائم v0.1.2:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.1.2
  APK arm64 ‏23,074,192 بايت SHA-256
  `8e02daef4e2fe45f72b8ca52e1d0c9f0e990f966300fcd68781970b9784a3531`
  موقع بشهادة CN=Hamish Al-Mushaf ومتحقق بعد التنزيل، وAAB
  ‏60,091,964 بايت.
- Release دائم v0.1.3 تشخيصي آمن بعد انهيار إقلاع 0.1.2 على
  جهاز حازم: https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.1.3
  بلا R8 وبلا Firebase ومكتبات أصلية مضغوطة تستخرج عند
  التثبيت، APK arm64 ‏14,748,604 بايت SHA-256
  `de6fd528e1c7c0dc444b826f58e36b5a0c77a19702dc7babfadd03fce4e9946b`
  موقع بمفتاح الإصدار نفسه ومتحقق بعد التنزيل، وتشغيل أخضر
  52404131681. يثبت فوق 0.1.2 مباشرة بلا حذف. يعاد R8 وحده
  ثم Firebase وحده بعد ثبوت الفتح على الجهاز.
- التنزيل الدائم من Releases؛ artifact كل تشغيل من صفحة التشغيل.
  تشغيل يدوي جديد: Actions ثم workflow ثم Run workflow ووسم إصدار
  إن أريد Release.
- Release دائم v0.2.0 النهائي 2026-12-29:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.2.0
  تشغيل dispatch أخضر 52478286935، APK arm64 ‏12,425,721 بايت
  SHA-256 `5897273846be100629b2f69911e33fcd85b16ea5591f91c2780158c61ba6329d`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها ومتحقق بعد التنزيل، وAAB
  ‏61,039,030 بايت SHA-256
  `e110b364567e16ea63f747fd59255a649c028a95e0d80e96c9d3993dcfcf3f51`.
- Release دائم v0.2.3 ‏2026-12-29:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.2.3
  تشغيل dispatch أخضر 52550127638 بعد فشل أول 52549560664
  للقطة قبلة ذهبية بفرق بكسل 0.42% في CI فاستثنيت كسائر
  اللقطات الذهبية وتفحص محلياً، APK arm64 ‏12,543,534 بايت
  SHA-256 `4a706d56881912143d0270792b36fad73e14858ec6db90ab9e475d3efbea16cd`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها ومتحقق بعد التنزيل،
  وAAB ‏61,584,431 بايت SHA-256
  `550741e37fa8216225e1c1c07f4ee6958a21638f021a0ad50979d7740cc6b703`.
- Release دائم v0.2.4 ‏2026-12-29:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.2.4
  تشغيل dispatch أخضر 52566260949، APK arm64 ‏12,574,758 بايت
  SHA-256 `cfa2b2a2e65a84f30fd5a48ff12b8bd2eaf7d5f9bb3abd7429cc9813644426f8`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها ومتحقق بعد التنزيل،
  وAAB ‏61,741,029 بايت SHA-256
  `d6bbd876db848967f5e72eb86d7f6af4cc9fd7de914a1308d6d303a39774d71c`.
- Release دائم v0.2.8 ‏2026-12-30:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.2.8
  تشغيل dispatch أخضر 52820662805 بعد إلغاء push المكرر
  52820653762، APK arm64 ‏13,261,344 بايت
  SHA-256 `b277153fe8c6453e87fa133ae79e79cbbe51c5fc08f4d7137c9ebb91453214cd`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها (بصمة شهادة
  59f8454f… مطابقة لشهادة 0.2.7) ومتحقق بعد التنزيل
  apksigner وzipalign وQuran.com صفر، وAAB
  ‏64,646,182 بايت SHA-256
  `78f1c61dac869a6bb305bdf148e737eef2b57b8d06571474455a113edea34de4`.
  Issue #64، فرع fixes-0.2.8، دمج merges API في 529180b.
- Release دائم v0.2.9 ‏2026-12-31:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.2.9
  تشغيل dispatch أخضر 52852147150 بعد إلغاء push المكرر
  52852143734، APK arm64 ‏13,374,916 بايت
  SHA-256 `6255680512f86e08f193f74fa66ccc1601270daee610555979eabb8316a4b450`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها (بصمة شهادة
  59f8454f… مطابقة لشهادة 0.2.8) ومتحقق بعد التنزيل
  apksigner وzipalign وQuran.com صفر، وAAB
  ‏65,334,670 بايت SHA-256
  `6ebb8ba946119e4927e4743925efbccb42ce987a13e22e2e76dfae46bf932daa`.
  Issue #65، فرع fixes-0.2.9، دمج merges API في 4183fa4.
- Release دائم v0.3.0 ‏2026-12-31:
  https://github.com/hazembabiker-2004/hamish-almoshaf/releases/tag/v0.3.0
  تشغيل dispatch أخضر 52904993038 بعد إلغاء push المكرر
  52904975639، APK arm64 ‏13,484,868 بايت
  SHA-256 `ad02f18e04ef9bfe6888b95f103cb38b11bc1c685f848d17604b482a4464c0b3`
  موقع بشهادة CN=Hamish Al-Mushaf نفسها (بصمة شهادة
  59f8454f… مطابقة لشهادة 0.2.9) ومتحقق بعد التنزيل
  apksigner وzipalign وQuran.com صفر.
  Issue #66، فرع fixes-0.3.0، دمج merges API في 523eedc.
