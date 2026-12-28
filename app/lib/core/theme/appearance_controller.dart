import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// اختيار مظهر «هامش المصحف»: فاتح على الورق العاجي، أو ليلي
/// على الورق الليلي الأخضر العميق، أو حسب نظام الهاتف.
/// لا وضع مبسط ولا خيار رابع: راحة كل الأعمار هي الافتراض الوحيد.
enum AppearanceMode {
  light,
  dark,
  system;

  /// وضع Material المقابل، يحسم «حسب النظام» من إعداد الهاتف.
  ThemeMode get themeMode => switch (this) {
        AppearanceMode.light => ThemeMode.light,
        AppearanceMode.dark => ThemeMode.dark,
        AppearanceMode.system => ThemeMode.system,
      };

  /// الاسم العربي كما يظهر في قسم المظهر بالإعدادات.
  String get labelAr => switch (this) {
        AppearanceMode.light => 'فاتح',
        AppearanceMode.dark => 'ليلي',
        AppearanceMode.system => 'حسب النظام',
      };

  /// شرح قصير تحت الاسم في قسم المظهر.
  String get descriptionAr => switch (this) {
        AppearanceMode.light => 'ورق المصحف العاجي وحبره كما هو دائماً',
        AppearanceMode.dark => 'ورق ليلي أخضر عميق وحبر عاجي وذهب مضيء',
        AppearanceMode.system => 'يتبع مظهر هاتفك ويتبدل معه وحده',
      };

  /// قيمة الحفظ المحلي الثابتة، لا تتغير بتغير النصوص.
  String get storageValue => name;

  /// قراءة قيمة محفوظة؛ أي قيمة غريبة أو غائبة تعني «حسب النظام»
  /// فلا ينكسر التطبيق بخيار تالف.
  static AppearanceMode fromStorage(String? value) => switch (value) {
        'light' => AppearanceMode.light,
        'dark' => AppearanceMode.dark,
        _ => AppearanceMode.system,
      };
}

/// متحكم المظهر الواحد للتطبيق كله: يحمل الاختيار الحالي،
/// يحفظه محلياً على الجهاز فقط، ويُعلم المستمعين فوراً حتى
/// ينقلب التطبيق والمصحف في اللحظة نفسها بلا إعادة تشغيل.
///
/// الاستعمال: [AppearanceController.shared] هو النسخة الحية؛
/// `HamishApp` يستمع لها، وقسم المظهر في الإعدادات يغيّرها،
/// فلا حاجة لأي ربط إضافي بينهما. الحقن بمزود تفضيلات آخر
/// للاختبارات فقط.
final class AppearanceController extends ChangeNotifier {
  AppearanceController({
    Future<SharedPreferences> Function()? preferencesProvider,
  }) : _preferencesProvider =
            preferencesProvider ?? SharedPreferences.getInstance;

  /// مفتاح الحفظ المحلي المُصدَّر بإصدار.
  static const String storageKey = 'hamish.appearance.mode.v1';

  /// النسخة الحية المشتركة بين جذر التطبيق وقسم المظهر.
  static final AppearanceController shared = AppearanceController();

  final Future<SharedPreferences> Function() _preferencesProvider;

  AppearanceMode _mode = AppearanceMode.system;
  bool _loaded = false;

  /// الاختيار الحالي؛ قبل [load] يكون «حسب النظام».
  AppearanceMode get mode => _mode;

  /// هل قُرئ الاختيار المحفوظ من الجهاز بعد؟
  bool get loaded => _loaded;

  /// قراءة الاختيار المحفوظ مرة عند بدء التطبيق (في `main`
  /// قبل أول إطار حتى لا يومض مظهر ثم يتبدل). تعذر القراءة
  /// لأي سبب يبقي «حسب النظام» ولا يعطل الإقلاع.
  Future<void> load() async {
    try {
      final SharedPreferences prefs = await _preferencesProvider();
      _mode = AppearanceMode.fromStorage(prefs.getString(storageKey));
    } on Object {
      _mode = AppearanceMode.system;
    }
    _loaded = true;
    notifyListeners();
  }

  /// تغيير الاختيار: ينقلب المظهر فوراً على الشاشة، ثم يحفظ
  /// محلياً. تعذر الحفظ لا يلغي اختيار الجلسة الحالية.
  Future<void> setMode(AppearanceMode mode) async {
    if (mode != _mode) {
      _mode = mode;
      notifyListeners();
    }
    _loaded = true;
    try {
      final SharedPreferences prefs = await _preferencesProvider();
      await prefs.setString(storageKey, mode.storageValue);
    } on Object {
      // الاختيار يعمل الآن، وإن تعذر حفظه يعود «حسب النظام»
      // في التشغيل التالي بدل أن يتعطل التطبيق.
    }
  }
}
