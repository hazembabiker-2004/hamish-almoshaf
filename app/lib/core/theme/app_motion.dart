import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// حركة «هامش المصحف» الواحدة لكل فتح وإغلاق وتداخل وتنزيل
/// وقسم وتنزيل محتوى: منحنى واحد هادئ متماثل سرعته صفر عند
/// طرفيه، فلا قفزة عند البدء، ولا تسارع محسوس في الوسط، ولا
/// تجاوز ولا ارتداد عند الاستقرار، ومدد سخية قليلاً حتى تُرى
/// الحركة ناعمة لا خاطفة. كل الشاشات والأقسام والألواح
/// والحوارات تقرأ من هنا حتى لا تختلف حركة باب عن حركة قسم
/// أو لوح أو حوار.
///
/// تقليل حركة النظام محترم في كل مدخل: [durationFor] و
/// [sheetStyleFor] و[expansionStyleFor] تعيد صفراً/لا حركة،
/// وانتقال الصفحات يعرض الصفحة مباشرة، و[HamishPageRoute]
/// و[showHamishDialog] يقصران مدتهما إلى صفر عند تمرير
/// تقليل الحركة أو قراءته من السياق.
abstract final class HamishMotion {
  /// المنحنى الهادئ الواحد: تسارع وتباطؤ متماثلان تماماً،
  /// السرعة صفر عند الطرفين وأقصاها في الوسط بلا تجاوز
  /// للهدف، فلا ارتداد ولا تسارع مفاجئ في أي اتجاه.
  static const Curve curve = Cubic(0.42, 0, 0.58, 1);

  /// منحنى الإغلاق والرجوع والتنزيل: المنحنى نفسه متماثلاً،
  /// فالإغلاق صورة الفتح لا سحباً أسرع منه.
  static const Curve reverseCurve = curve;

  /// فتح صفحة أو باب أو شاشة فوق الأبواب.
  static const Duration page = Duration(milliseconds: 560);

  /// إغلاق صفحة أو رجوع منها.
  static const Duration pageReverse = Duration(milliseconds: 440);

  /// فتح قسم مطوي في الإعدادات أو غيرها.
  static const Duration section = Duration(milliseconds: 480);

  /// طي قسم مطوي وإغلاقه.
  static const Duration sectionReverse = Duration(milliseconds: 400);

  /// صعود لوح سفلي عند فتحه.
  static const Duration sheet = Duration(milliseconds: 520);

  /// تنزيل لوح سفلي وإغلاقه.
  static const Duration sheetReverse = Duration(milliseconds: 420);

  /// ظهور حوار فوق الصفحة.
  static const Duration dialog = Duration(milliseconds: 420);

  /// إغلاق حوار ورجوعه.
  static const Duration dialogReverse = Duration(milliseconds: 340);

  /// تداخل محتوى يتبدل مكانه: شرائح، حالات تحميل، غطاء فتح.
  static const Duration overlap = Duration(milliseconds: 420);

  /// تقدم تنزيل أو شريط يمتلئ بقيمة جديدة: ينساب لقيمته
  /// بالمنحنى الهادئ لا يقفز إليها مع كل تحديث.
  static const Duration progress = Duration(milliseconds: 480);

  /// حركات صغيرة: تمييز باب، شريحة مختارة، ظهور تنبيه.
  static const Duration small = Duration(milliseconds: 340);

  /// تمرير فهرس إلى قسمه.
  static const Duration scroll = Duration(milliseconds: 520);

  /// منحنى الدخول الانسيابي: يبدأ بلا قفزة سرعة، وينساب
  /// ويستقر بذيل طويل ناعم بلا تجاوز، لدخول الصفحات
  /// وصعود الأقسام من الأسفل والعناصر المتدرجة ونبض
  /// الضغط وتبديل الأيقونات. سرعته الابتدائية نحو نصف
  /// منحنيات easeOut الحادة المعتادة، فلا تسارع مزعج في
  /// أول الحركة ولا وقوف مفاجئ في آخرها.
  static const Curve enterCurve = Cubic(0.32, 0.72, 0.24, 1);

  /// منحنى الخروج: يغادر بهدوء ويتسارع تسارعاً خفيفاً
  /// وحده في آخره، صورة هادئة لمنحنى الدخول لا سحباً حاداً.
  static const Curve exitCurve = Cubic(0.55, 0.06, 0.68, 0.55);

  /// دخول عنصر واحد في التدرج المتتابع داخل الشاشة.
  static const Duration entrance = Duration(milliseconds: 640);

  /// فاصل بدء كل عنصر عن سابقه في الدخول المتدرج.
  static const Duration staggerStep = Duration(milliseconds: 70);

  /// انضغاط زر تحت الإصبع وعودته: قصير محسوس لا بطيء.
  static const Duration press = Duration(milliseconds: 160);

  /// عودة الزر بعد رفع الإصبع بمرونة هادئة.
  static const Duration pressRelease = Duration(milliseconds: 320);

  /// انتظار استقرار فتح القسم قبل بدء تحميله الثقيل: مدة
  /// الفتح وستون ملي ثانية سكون بعدها، فلا ينافس التحميل
  /// الحركة ولا يجمدها.
  static const Duration afterSection = Duration(milliseconds: 540);

  /// أسلوب حركة الأقسام المطوية الجاهز لـExpansionTile.
  static const AnimationStyle expansionStyle = AnimationStyle(
    duration: section,
    reverseDuration: sectionReverse,
    curve: enterCurve,
    reverseCurve: exitCurve,
  );

  /// أسلوب حركة الألواح السفلية صعوداً وتنزيلاً وإغلاقاً.
  static const AnimationStyle sheetStyle = AnimationStyle(
    duration: sheet,
    reverseDuration: sheetReverse,
    curve: enterCurve,
    reverseCurve: exitCurve,
  );

  /// هل طلب نظام الهاتف تقليل الحركة في هذا السياق؟
  static bool reduceMotionOf(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  /// المدة نفسها، أو صفر مع تقليل الحركة: كل حركة يدوية
  /// (AnimatedContainer وAnimatedSwitcher وAnimateTo وأمثالها)
  /// تمر من هنا فلا تنسى احترام تقليل الحركة.
  static Duration durationFor(BuildContext context, Duration duration) =>
      reduceMotionOf(context) ? Duration.zero : duration;

  /// أسلوب ألواح يحترم تقليل الحركة: لا حركة إطلاقاً عندها.
  static AnimationStyle sheetStyleFor(BuildContext context) =>
      reduceMotionOf(context) ? AnimationStyle.noAnimation : sheetStyle;

  /// أسلوب أقسام مطوية يحترم تقليل الحركة.
  static AnimationStyle expansionStyleFor(BuildContext context) =>
      reduceMotionOf(context) ? AnimationStyle.noAnimation : expansionStyle;
}

/// انتقال صفحات «الهامش»: الصفحة الداخلة تتلاشى ظهوراً وتصعد
/// صعوداً خفيفاً وتكبر كبراً لا يكاد يرى، والخارجة تتلاشى
/// وتنزل نزولاً أخف، بمنحنى [HamishMotion] الهادئ وحده فلا
/// انزلاق حاد ولا تسارع مزعج في أي اتجاه. يركّب في الثيم لكل
/// المنصات فيشمل كل Route يفتح أو يغلق في التطبيق، ومع
/// تقليل الحركة تظهر الصفحة مباشرة بلا أي تحويل.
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
      curve: HamishMotion.enterCurve,
      reverseCurve: HamishMotion.exitCurve,
    );
    final Animation<double> leaving = CurvedAnimation(
      parent: secondaryAnimation,
      curve: HamishMotion.enterCurve,
      reverseCurve: HamishMotion.exitCurve,
    );
    // حد الرسم حول الصفحة: طبقتها ترسم مرة وتتركب أثناء
    // التلاشي والصعود، فلا يعاد رسم محتواها كل إطار.
    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(entering),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.022),
          end: Offset.zero,
        ).animate(entering),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.992, end: 1).animate(entering),
          child: FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0.35).animate(leaving),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset.zero,
                end: const Offset(0, -0.02),
              ).animate(leaving),
              child: RepaintBoundary(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// صفحة تفتح وتغلق بمدد [HamishMotion] فعلاً: انتقال الثيم
/// وحده لا يغير مدة Route الافتراضية (٣٠٠ ملي ثانية)، فكل
/// دفع صفحة جديدة يمر من هنا حتى تكون مدة الفتح ٥٦٠ والإغلاق
/// ٤٤٠ بمنحنى الهامش، ومع تقليل الحركة صفراً بلا انتظار
/// خفي خلف صفحة ثابتة.
final class HamishPageRoute<T> extends MaterialPageRoute<T> {
  HamishPageRoute({
    required super.builder,
    super.settings,
    super.maintainState,
    super.fullscreenDialog,
    bool reduceMotion = false,
  }) : _reduceMotion = reduceMotion;

  final bool _reduceMotion;

  @override
  Duration get transitionDuration =>
      _reduceMotion ? Duration.zero : HamishMotion.page;

  @override
  Duration get reverseTransitionDuration =>
      _reduceMotion ? Duration.zero : HamishMotion.pageReverse;
}

/// لوح سفلي يصعد وينزّل ويغلق بمدد [HamishMotion] ومنحناه،
/// ويحترم تقليل الحركة، بدل استدعاء showModalBottomSheet
/// مباشرة بمدده الافتراضية المختلفة عن بقية التطبيق.
Future<T?> showHamishSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Color? backgroundColor,
  ShapeBorder? shape,
  bool isScrollControlled = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    builder: builder,
    backgroundColor: backgroundColor,
    shape: shape,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: useSafeArea,
    sheetAnimationStyle: HamishMotion.sheetStyleFor(context),
  );
}

/// حوار يظهر ويغلق بتلاشٍ وصعود خفيف وتكبير لا يكاد يرى
/// بمدد [HamishMotion] ومنحناه، بدل قفزة الحوار الافتراضية
/// الأسرع من بقية التطبيق. مع تقليل الحركة يظهر ويغلق فوراً.
Future<T?> showHamishDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final bool reduceMotion = HamishMotion.reduceMotionOf(context);
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: reduceMotion ? Duration.zero : HamishMotion.dialog,
    transitionBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation, Widget child) {
      if (reduceMotion) {
        return child;
      }
      final Animation<double> curved = CurvedAnimation(
        parent: animation,
        curve: HamishMotion.enterCurve,
        reverseCurve: HamishMotion.exitCurve,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(curved),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.992, end: 1).animate(curved),
            child: child,
          ),
        ),
      );
    },
    pageBuilder: (BuildContext context, Animation<double> animation,
        Animation<double> secondaryAnimation) {
      return builder(context);
    },
  );
}

/// تداخل محتوى يتبدل مكانه بحركة الهامش الواحدة: الداخل
/// يتلاشى ظهوراً ويصعد خفيفاً والخارج يتلاشى، بمدة
/// [HamishMotion.overlap] ومنحناه، وصفر مع تقليل الحركة.
/// يصلح لحالات التحميل والشرائح وأغطية الفتح وكل تبديل
/// محتوى في مكانه بدل AnimatedSwitcher بمدد متفرقة.
class HamishOverlap extends StatelessWidget {
  const HamishOverlap({super.key, required this.child, this.duration});

  final Widget child;

  /// مدة بديلة عند الحاجة، وإلا مدة التداخل الموحدة.
  final Duration? duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration:
          HamishMotion.durationFor(context, duration ?? HamishMotion.overlap),
      switchInCurve: HamishMotion.curve,
      switchOutCurve: HamishMotion.reverseCurve,
      transitionBuilder: (Widget child, Animation<double> animation) {
        final Animation<double> curved = CurvedAnimation(
          parent: animation,
          curve: HamishMotion.enterCurve,
          reverseCurve: HamishMotion.exitCurve,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.018),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.992, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// انكشاف محتوى قسم مطوي بحركة الهامش: ارتفاع ينفتح وتلاشٍ
/// وصعود خفيف بمنحنى واحد، والمحتوى داخل حد رسم يرسم مرة
/// واحدة ثم يقصّ ويتركب أثناء الحركة، فلا يعاد رسم قسم
/// طويل (كالتركيز) كل إطار ولا تجمد الحركة. يقودها متحكم
/// القسم نفسه بمدتي [HamishMotion.section] وطيّه.
class HamishReveal extends StatelessWidget {
  const HamishReveal({super.key, required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        final double t =
            HamishMotion.curve.transform(animation.value).clamp(0.0, 1.0);
        return ClipRect(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            heightFactor: t,
            child: Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 12 * (1 - t)),
                child: child,
              ),
            ),
          ),
        );
      },
      child: RepaintBoundary(child: child),
    );
  }
}

/// تمرير هادئ إلى هدف بمدة [HamishMotion.scroll] ومنحناه،
/// وفوري مع تقليل الحركة، حتى لا تختلف قفزة فهرس عن أخرى.
Future<void> hamishScrollTo(
  BuildContext context, {
  double alignment = 0,
}) {
  return Scrollable.ensureVisible(
    context,
    alignment: alignment,
    duration: HamishMotion.durationFor(context, HamishMotion.scroll),
    curve: HamishMotion.curve,
  );
}

/// دخول متدرج سلس لعناصر أي شاشة: كل عنصر يتلاشى ظهوراً
/// ويصعد ويكبر كبراً خفيفاً بمنحنى الدخول الانسيابي،
/// ويبدأ بعد سابقه بفاصل [HamishMotion.staggerStep] مضروباً
/// في [index]، فتدخل البطاقات والصفوف موجة واحدة هادئة لا
/// دفعة جامدة. يرسم العنصر مرة واحدة داخل حد رسم ثم
/// يتركّب أثناء الحركة، فلا يكلّف إطارات زائدة. مع تقليل
/// حركة النظام يظهر فوراً بلا أي تحويل.
class HamishEntrance extends StatefulWidget {
  const HamishEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.rise = 18,
  });

  final Widget child;

  /// ترتيب العنصر في موجة الدخول؛ صفر للأول.
  final int index;

  /// مقدار الصعود بالبكسل المنطقي عند البدء.
  final double rise;

  @override
  State<HamishEntrance> createState() => _HamishEntranceState();
}

class _HamishEntranceState extends State<HamishEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HamishMotion.entrance +
        HamishMotion.staggerStep * widget.index.clamp(0, 12),
  );

  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _startFraction,
      1,
      curve: HamishMotion.enterCurve,
    ),
  );

  double get _startFraction {
    final int total = _controller.duration!.inMilliseconds;
    if (total <= 0) {
      return 0;
    }
    return (HamishMotion.staggerStep.inMilliseconds *
            widget.index.clamp(0, 12)) /
        total;
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (HamishMotion.reduceMotionOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (BuildContext context, Widget? child) {
        final double t = _animation.value.clamp(0.0, 1.0);
        if (t >= 1) {
          return child!;
        }
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.rise * (1 - t)),
            child: Transform.scale(
              scale: 0.97 + 0.03 * t,
              child: child,
            ),
          ),
        );
      },
      child: RepaintBoundary(child: widget.child),
    );
  }
}

/// انضغاط مرن تحت الإصبع لأي زر أو بطاقة قابلة للنقر:
/// يصغر العنصر قليلاً عند اللمس ويعود بمرونة هادئة عند
/// الرفع أو الإلغاء، باهتزاز خفيف اختياري. لا يستهلك
/// اللمس أبداً (مستمع سلبي) فلا يعطّل نقر العنصر نفسه ولا
/// تمرير الشاشة، ومع تقليل الحركة لا يتحرك.
class HamishPressable extends StatefulWidget {
  const HamishPressable({
    super.key,
    required this.child,
    this.scale = 0.965,
    this.haptic = false,
  });

  final Widget child;

  /// مقدار الانضغاط عند اللمس.
  final double scale;

  /// اهتزاز خفيف عند بدء اللمس.
  final bool haptic;

  @override
  State<HamishPressable> createState() => _HamishPressableState();
}

class _HamishPressableState extends State<HamishPressable> {
  bool _pressed = false;

  void _set(bool value) {
    if (_pressed == value || !mounted) {
      return;
    }
    if (value && widget.haptic) {
      HapticFeedback.selectionClick().ignore();
    }
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduce = HamishMotion.reduceMotionOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: reduce || !_pressed ? 1 : widget.scale,
        duration: reduce
            ? Duration.zero
            : _pressed
                ? HamishMotion.press
                : HamishMotion.pressRelease,
        curve: _pressed ? HamishMotion.exitCurve : HamishMotion.enterCurve,
        child: widget.child,
      ),
    );
  }
}

/// رقم ينساب من قيمته القديمة إلى الجديدة بدل قفزه،
/// لعدّادات الورد والتقدم والنسب. [format] يحوّل الرقم
/// لنصه العربي، ومع تقليل الحركة يقفز فوراً لقيمته.
class HamishAnimatedInt extends StatelessWidget {
  const HamishAnimatedInt({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.textAlign,
  });

  final int value;
  final String Function(int value) format;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: value, end: value),
      duration: HamishMotion.durationFor(context, HamishMotion.progress),
      curve: HamishMotion.enterCurve,
      builder: (BuildContext context, int animated, Widget? child) {
        return Text(
          format(animated),
          style: style,
          textAlign: textAlign,
        );
      },
    );
  }
}
