import 'package:flutter/material.dart';

/// حركة «هامش المصحف» الواحدة لكل فتح وإغلاق وتداخل وتنزيل:
/// منحنى واحد هادئ جداً يبدأ وينتهي بلا قفزة وبلا تسارع مزعج
/// وبلا ارتداد، ومدد سخية قليلاً حتى تُرى الحركة ناعمة لا
/// خاطفة. كل الشاشات والأقسام والألواح تقرأ من هنا حتى لا
/// تختلف حركة باب عن حركة قسم أو لوح.
///
/// مع تقليل حركة النظام تستعمل الواجهات [Duration.zero] بدل
/// هذه المدد؛ المنحنى نفسه لا يفرض حركة على من أوقفها.
abstract final class HamishMotion {
  /// المنحنى الهادئ الواحد: تسارع وتباطؤ متماثلان ناعمان،
  /// أبطأ في الطرفين منه في الوسط، بلا تجاوز ولا ارتداد.
  static const Curve curve = Cubic(0.45, 0.05, 0.25, 1);

  /// منحنى الإغلاق والرجوع: أهدأ قليلاً في أوله حتى لا يبدو
  /// الإغلاق سحباً مفاجئاً.
  static const Curve reverseCurve = Cubic(0.35, 0.05, 0.3, 1);

  /// فتح صفحة أو باب أو شاشة فوق الأبواب.
  static const Duration page = Duration(milliseconds: 560);

  /// إغلاق صفحة أو رجوع منها.
  static const Duration pageReverse = Duration(milliseconds: 440);

  /// فتح قسم مطوي في الإعدادات أو إغلاقه.
  static const Duration section = Duration(milliseconds: 480);

  /// صعود لوح سفلي أو تنزيله وإغلاقه.
  static const Duration sheet = Duration(milliseconds: 520);

  /// حركات صغيرة: تمييز باب، شريحة مختارة، ظهور تنبيه.
  static const Duration small = Duration(milliseconds: 340);

  /// تمرير فهرس إلى قسمه.
  static const Duration scroll = Duration(milliseconds: 520);

  /// أسلوب حركة الأقسام المطوية الجاهز لـExpansionTile.
  static const AnimationStyle expansionStyle = AnimationStyle(
    duration: section,
    reverseDuration: Duration(milliseconds: 400),
    curve: curve,
    reverseCurve: reverseCurve,
  );

  /// أسلوب حركة الألواح السفلية صعوداً وتنزيلاً.
  static const AnimationStyle sheetStyle = AnimationStyle(
    duration: sheet,
    reverseDuration: Duration(milliseconds: 420),
    curve: curve,
    reverseCurve: reverseCurve,
  );
}

/// انتقال صفحات «الهامش»: الصفحة الداخلة تتلاشى ظهوراً وتصعد
/// صعوداً خفيفاً وتكبر كبراً لا يكاد يرى، والخارجة تتلاشى
/// وتنزل نزولاً أخف، بمنحنى [HamishMotion] الهادئ وحده فلا
/// انزلاق حاد ولا تسارع مزعج في أي اتجاه. يركّب في الثيم لكل
/// المنصات فيشمل كل Route يفتح أو يغلق في التطبيق.
final class HamishPageTransitionsBuilder extends PageTransitionsBuilder {
  const HamishPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final Animation<double> entering = CurvedAnimation(
      parent: animation,
      curve: HamishMotion.curve,
      reverseCurve: HamishMotion.reverseCurve,
    );
    final Animation<double> leaving = CurvedAnimation(
      parent: secondaryAnimation,
      curve: HamishMotion.curve,
      reverseCurve: HamishMotion.reverseCurve,
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(entering),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(entering),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1).animate(entering),
          child: FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0.35).animate(leaving),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset.zero,
                end: const Offset(0, -0.02),
              ).animate(leaving),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
