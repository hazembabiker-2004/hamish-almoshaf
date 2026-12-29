# اللقطات الذهبية

هنا تحفظ لقطات اليوم والقراء والإعدادات بمقاس هاتف 390×844:

- `today_phone.png`
- `reciters_phone.png`
- `settings_phone.png`
- `qibla_kaaba_3d.png` (بوصلة القبلة بالكعبة ثلاثية الأبعاد: يميناً واستقبالاً ويساراً، تولد بـ`flutter test --update-goldens test/qibla_screenshot_test.dart`)

تولَّد بعد دمج الشاشات والخطوط الحقيقية، وتراجع بصرياً قبل الاعتماد:

```bash
flutter test --update-goldens test/golden_screens_test.dart
```

لا تعتمد لقطة مولدة قبل وصول الخطوط الحقيقية إلى `assets`؛
عندها تكون بخط الاختبار الافتراضي ولا تمثل التصميم.
