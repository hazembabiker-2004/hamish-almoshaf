/// إصدار التطبيق المعروض في «عن التطبيق».
///
/// مصدره الواحد سطر `version` في pubspec.yaml بلا رقم البناء؛
/// اختبار في reciters_settings_test.dart يقرأ pubspec ويقارن
/// حرفياً فلا يفترق المعروض عن إصدار الحزمة أبداً.
library;

/// إصدار «هامش المصحف» الحالي كما في pubspec.yaml.
const String kAppVersion = '0.3.7';
