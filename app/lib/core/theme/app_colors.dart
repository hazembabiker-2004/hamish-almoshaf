import 'package:flutter/material.dart';

/// ألوان «الهامش الحيّ»: ورق المصحف العاجي وحبره، والأخضر المسجدي
/// العميق، والذهبي المطفي للتذهيب، والأحمر الطيني بحدود ضيقة.
/// القيم مأخوذة من النموذج المعتمد `prototype/index.html`.
///
/// الوضع الليلي ليس قلباً ميكانيكياً: ورق ليلي أخضر مسجدي عميق
/// كقاعة مسجد بعد العشاء، وحبر عاجي دافئ، وذهب مضيء مقروء
/// بتباين عالٍ (انظر [HamishPalette.dark] ونسب التباين الموثقة
/// في `test/dark_mode_test.dart`).
///
/// ملحوظة للمنسّق والفرق: الثوابت هنا قيم خام ثابتة وقت الترجمة،
/// فلا تنقلب وحدها مع الثيم. أي ويدجت يريد الانقلاب فاتح/ليلي
/// يقرأ [HamishPalette] عبر `context.hamish` أو ألوان
/// `Theme.of(context).colorScheme`، لا `AppColors.paper` مباشرة.
abstract final class AppColors {
  /// علم الليل يضبطه جذر التطبيق من سطوع الثيم قبل بناء الشاشات،
  /// فتنقلب كل الشاشات القارئة لهذه الألوان مع الوضع الليلي.
  static bool night = false;

  /// ورق عاجي فاتح: خلفية الصفحات والبطاقات.
  static Color get paper => night ? nightCard : const Color(0xFFFFFDF4);

  /// ورق دافئ: خلفية الشاشة والهامش.
  static Color get paperWarm => night ? nightScaffold : const Color(0xFFFFF8E6);

  /// حبر أسود مائل للبني: النص الأساسي.
  static Color get ink => night ? nightInk : const Color(0xFF2B2118);

  /// أخضر مسجدي: اللون الرئيسي والأبواب والعناوين.
  static Color get mosque => night ? nightMosque : const Color(0xFF17573A);

  /// أخضر مسجدي عميق: الترويسات والخلفيات الوقورة.
  static Color get mosqueDark => night ? nightGold : const Color(0xFF0E3D28);

  /// ذهبي مطفي: التذهيب والفواصل والنجوم الثمانية.
  static Color get gold => night ? nightGoldBorder : const Color(0xFFB08A3C);

  /// ذهبي غامق: نصوص وأيقونات ذهبية مقروءة على الورق.
  static Color get goldDark => night ? nightGold : const Color(0xFF7A5A1E);

  /// أحمر طيني محدود: تنبيهات وقورة وعلامات قليلة.
  static Color get clay => night ? nightClay : const Color(0xFFA34A2A);

  /// ضباب ذهبي فاتح: فواصل وخلفيات خفيفة وحدود هادئة.
  static Color get mist => night ? nightMist : const Color(0xFFF0DFAE);

  // ---- ورق الليل: نفس الهوية بعد العشاء ----

  /// خلفية الشاشة ليلاً: أخضر مسجدي شبه أسود، لا أسود محايد.
  static const Color nightScaffold = Color(0xFF081711);

  /// ورق ليلي: سطح الصفحات الأساسي.
  static const Color nightPaper = Color(0xFF0E2419);

  /// بطاقة ليلية: أفتح درجة من الورق الليلي حتى تنفصل عنه.
  static const Color nightCard = Color(0xFF122B1E);

  /// سطح ليلي مرتفع: حاويات وحالات مختارة هادئة.
  static const Color nightHigh = Color(0xFF1A3A28);

  /// أعلى سطح ليلي: تلميحات وبطاقات فوق البطاقات.
  static const Color nightHighest = Color(0xFF224631);

  /// حبر عاجي دافئ: النص الأساسي ليلاً، ليس أبيض صارخاً.
  /// تباينه على [nightPaper] نحو 13.9:1.
  static const Color nightInk = Color(0xFFF5ECD7);

  /// حبر عاجي خافت: نصوص ثانوية ليلاً، تباينه نحو 10.2:1.
  static const Color nightInkMuted = Color(0xFFDCCBA6);

  /// ذهب ليلي مضيء: نصوص وأيقونات ذهبية مقروءة ليلاً،
  /// تباينه على [nightPaper] نحو 10.1:1.
  static const Color nightGold = Color(0xFFE6C87E);

  /// ذهب حدود ليلي: إطارات التذهيب والنجوم، تباينه نحو 6.8:1
  /// فلا يذوب في الورق الليلي.
  static const Color nightGoldBorder = Color(0xFFC9A24B);

  /// أخضر مسجدي مضيء: نصوص وأيقونات رئيسية على الورق الليلي،
  /// تباينه نحو 9.2:1.
  static const Color nightMosque = Color(0xFF8FD0AC);

  /// أخضر زر ليلي: خلفية الأزرار الممتلئة، والنص العاجي
  /// فوقه بتباين نحو 6.7:1.
  static const Color nightMosqueButton = Color(0xFF1E5C3D);

  /// طيني ليلي مضيء: تنبيهات مقروءة ليلاً، تباينه نحو 7.9:1.
  static const Color nightClay = Color(0xFFEEA27E);

  /// ضباب ليلي: حاويات خفيفة وفواصل هادئة على الورق الليلي.
  static const Color nightMist = Color(0xFF2A4A36);

  /// حدّ ليلي خافت: حدود زخرفية فقط، لا يحمل معنى وحده.
  static const Color nightOutlineVariant = Color(0xFF46634F);
}

/// لوحة «الهامش الحيّ» الدلالية كامتداد ثيم: نفس الأدوار
/// (ورق، حبر، ذهب، أخضر مسجدي) بقيم فاتحة وليلية، حتى ينقلب
/// أي ويدجت يقرأها مع اختيار المستخدم دون لمس قيم خام.
///
/// الاستعمال: `final HamishPalette c = context.hamish;`
/// ثم `c.card` للبطاقة و`c.ink` للنص و`c.goldText` للذهب
/// المقروء. خريطة الترحيل من الثوابت الخام:
/// `paper→card`، `paperWarm→scaffold`، `ink→ink`،
/// `mosque→primary`، `mosqueDark→heading`، `gold→gold`،
/// `goldDark→goldText`، `clay→clay`، `mist→mist`.
@immutable
final class HamishPalette extends ThemeExtension<HamishPalette> {
  const HamishPalette({
    required this.scaffold,
    required this.card,
    required this.ink,
    required this.inkMuted,
    required this.heading,
    required this.primary,
    required this.primaryButton,
    required this.onPrimaryButton,
    required this.gold,
    required this.goldText,
    required this.clay,
    required this.mist,
    required this.divider,
    required this.frameBorder,
    required this.snackBar,
    required this.onSnackBar,
  });

  /// خلفية الشاشة والهامش.
  final Color scaffold;

  /// خلفية البطاقات وإطار الهامش.
  final Color card;

  /// النص الأساسي.
  final Color ink;

  /// النص الثانوي والشرح.
  final Color inkMuted;

  /// العناوين الوقورة الكبيرة.
  final Color heading;

  /// الأخضر المسجدي كنص وأيقونة على خلفية الشاشة.
  final Color primary;

  /// خلفية الزر الممتلئ الرئيسي.
  final Color primaryButton;

  /// نص الزر الممتلئ الرئيسي.
  final Color onPrimaryButton;

  /// ذهب التذهيب: حدود ونجوم وفواصل مزخرفة.
  final Color gold;

  /// ذهب مقروء: نصوص وأيقونات ذهبية صغيرة.
  final Color goldText;

  /// الطيني المحدود للتنبيهات الوقورة.
  final Color clay;

  /// حاوية خفيفة مختارة أو مظللة بهدوء.
  final Color mist;

  /// لون الفواصل.
  final Color divider;

  /// حدّ إطار الهامش الخارجي.
  final Color frameBorder;

  /// خلفية شريط التنبيه العابر.
  final Color snackBar;

  /// نص شريط التنبيه العابر.
  final Color onSnackBar;

  /// اللوحة الفاتحة: قيم النموذج المعتمد نفسها بلا تغيير.
  static const HamishPalette light = HamishPalette(
    scaffold: Color(0xFFFFF8E6),
    card: Color(0xFFFFFDF4),
    ink: Color(0xFF2B2118),
    inkMuted: Color(0xFF7A5A1E),
    heading: Color(0xFF0E3D28),
    primary: Color(0xFF17573A),
    primaryButton: Color(0xFF17573A),
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: Color(0xFFB08A3C),
    goldText: Color(0xFF7A5A1E),
    clay: Color(0xFFA34A2A),
    mist: Color(0xFFF0DFAE),
    divider: Color(0xFFF0DFAE),
    frameBorder: Color(0xFF17573A),
    snackBar: Color(0xFF0E3D28),
    onSnackBar: Color(0xFFFFFDF4),
  );

  /// اللوحة الليلية: ورق ليلي أخضر عميق وحبر عاجي وذهب مضيء،
  /// كل نص فيها فوق 6.7:1 على خلفيته (موثق بالاختبارات).
  static const HamishPalette dark = HamishPalette(
    scaffold: AppColors.nightScaffold,
    card: AppColors.nightCard,
    ink: AppColors.nightInk,
    inkMuted: AppColors.nightInkMuted,
    heading: AppColors.nightGold,
    primary: AppColors.nightMosque,
    primaryButton: AppColors.nightMosqueButton,
    onPrimaryButton: Color(0xFFFFFDF4),
    gold: AppColors.nightGoldBorder,
    goldText: AppColors.nightGold,
    clay: AppColors.nightClay,
    mist: AppColors.nightMist,
    divider: AppColors.nightOutlineVariant,
    frameBorder: AppColors.nightGoldBorder,
    snackBar: AppColors.nightHighest,
    onSnackBar: AppColors.nightInk,
  );

  @override
  HamishPalette copyWith({
    Color? scaffold,
    Color? card,
    Color? ink,
    Color? inkMuted,
    Color? heading,
    Color? primary,
    Color? primaryButton,
    Color? onPrimaryButton,
    Color? gold,
    Color? goldText,
    Color? clay,
    Color? mist,
    Color? divider,
    Color? frameBorder,
    Color? snackBar,
    Color? onSnackBar,
  }) {
    return HamishPalette(
      scaffold: scaffold ?? this.scaffold,
      card: card ?? this.card,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      heading: heading ?? this.heading,
      primary: primary ?? this.primary,
      primaryButton: primaryButton ?? this.primaryButton,
      onPrimaryButton: onPrimaryButton ?? this.onPrimaryButton,
      gold: gold ?? this.gold,
      goldText: goldText ?? this.goldText,
      clay: clay ?? this.clay,
      mist: mist ?? this.mist,
      divider: divider ?? this.divider,
      frameBorder: frameBorder ?? this.frameBorder,
      snackBar: snackBar ?? this.snackBar,
      onSnackBar: onSnackBar ?? this.onSnackBar,
    );
  }

  @override
  HamishPalette lerp(ThemeExtension<HamishPalette>? other, double t) {
    if (other is! HamishPalette) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return HamishPalette(
      scaffold: mix(scaffold, other.scaffold),
      card: mix(card, other.card),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      heading: mix(heading, other.heading),
      primary: mix(primary, other.primary),
      primaryButton: mix(primaryButton, other.primaryButton),
      onPrimaryButton: mix(onPrimaryButton, other.onPrimaryButton),
      gold: mix(gold, other.gold),
      goldText: mix(goldText, other.goldText),
      clay: mix(clay, other.clay),
      mist: mix(mist, other.mist),
      divider: mix(divider, other.divider),
      frameBorder: mix(frameBorder, other.frameBorder),
      snackBar: mix(snackBar, other.snackBar),
      onSnackBar: mix(onSnackBar, other.onSnackBar),
    );
  }
}

/// وصول مختصر للوحة الهامش من أي سياق، مع رجوع آمن للوحة
/// الفاتحة إن غاب الامتداد (اختبارات قديمة بثيم مجرد).
extension HamishPaletteContext on BuildContext {
  HamishPalette get hamish =>
      Theme.of(this).extension<HamishPalette>() ?? HamishPalette.light;

  /// هل الثيم الفعّال الآن ليلي، بعد حسم «حسب النظام»؟
  bool get isNight => Theme.of(this).brightness == Brightness.dark;
}
