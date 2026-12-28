/// ثوابت قاعدة بذرة المصحف المثبتة — TANZIL_SLICE.md §8 و§9.2.
///
/// القاعدة وأصلها المضغوط أصول بناء تولّد وقت البناء بـ
/// `tool/build_quran_seed.py` ولا تدخل Git. أي اختلاف بين تقرير
/// المولّد وهذه الثوابت يوقف البناء، وأي اختلاف على الجهاز يعالجه
/// مثبت البذرة بإعادة استخراج واحدة ثم خطأ مكتوب النوع.
abstract final class QuranSeedManifest {
  /// مسار الأصل المضغوط داخل حزمة التطبيق.
  static const String assetPath = 'assets/quran_seed.db.gz';

  /// إصدار مخطط قاعدة البذرة (`PRAGMA user_version`).
  static const int schemaVersion = 1;

  /// اسم ملف القاعدة المستخرجة على الجهاز، بإصداره لاستبدال جانبي.
  static const String installedFileName = 'quran_seed_v1.db';

  /// `PRAGMA application_id` لقاعدة البذرة كما يثبته المولّد حرفياً
  /// (`APPLICATION_ID` في `tool/build_quran_seed.py`).
  static const int applicationId = 1212498248;

  /// بصمة SHA-256 المتوقعة للقاعدة الخام بعد فك الضغط (§8).
  static const String expectedDatabaseSha256 =
      'ec0d0b6aa72eb1b9f121c2bef9be8259caae2eb9026fd2a7330f29dabfb9d9a2';

  /// بصمة SHA-256 المتوقعة للأصل المضغوط نفسه (§8).
  static const String expectedAssetSha256 =
      '4036e0ef6b2d8146ff1db2d75e86f2292140e97eb9a629f12199606c5ea36246';

  /// حجم الأصل المضغوط المولّد بالبايت (§8).
  static const int assetBytes = 653855;

  /// حجم القاعدة الخام بعد الاستخراج بالبايت (§8) — تخزين لا تنزيل.
  static const int databaseBytes = 2494464;

  /// بند حجم نص المصحف وبياناته في ميزانية الحجم (SIZE_BUDGET.md).
  static const int budgetBytes = 1300000;

  /// عدد السور المتوقع في قاعدة سليمة.
  static const int surahCount = 114;

  /// عدد الآيات المتوقع، ومعرف الآية الشامل من 1 إلى هذا العدد.
  static const int ayahCount = 6236;
}
