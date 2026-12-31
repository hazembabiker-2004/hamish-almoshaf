import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';

/// حالة تحميل تفسير الآية أثناء جلبه من مصدره: قوس محراب
/// بهوية «هامش المصحف» فيه النجمة الثمانية تُبنى نقطة نور
/// ثم مربعين وتذهيباً، حولها حلقة زخرفة منقطة بثماني نقاط
/// تدور عكسها ببطء، واسم التطبيق يُكتب بالرقعة من اليمين
/// بسنّ قلم ذهبي، ثم يهدأ المشهد ويتلاشى ليبدأ من جديد
/// بلا قفزة: كل حركة دورية مغلقة على نفسها (الدوران بمقدار
/// تناظر النجمة الثماني، والتنفس والتلاشي بجيب دورة كاملة).
///
/// التحميل وحده يتحرك؛ الواجهة حوله حية: اختيار الطبعة
/// وزر تدبر أمجد يعملان أثناء الجلب، ولا يحجب اللمس شيئاً.
/// مع تقليل حركة النظام يظهر المشهد مكتملاً ثابتاً بلا أي
/// تحريك. ألوانه من لوحة لون التطبيق المختار فيتزامن مع
/// اللون والليل.
class TafsirLoading extends StatefulWidget {
  const TafsirLoading({
    super.key,
    required this.editionName,
    required this.surahName,
  });

  /// اسم طبعة التفسير الجاري جلبها، كما يعرض للمستخدم.
  final String editionName;

  /// اسم السورة الجاري جلب تفسيرها.
  final String surahName;

  @override
  State<TafsirLoading> createState() => _TafsirLoadingState();
}

class _TafsirLoadingState extends State<TafsirLoading>
    with SingleTickerProviderStateMixin {
  /// دورة المشهد كاملة: بناء النجمة وكتابة الاسم، ثم هدوء
  /// طويل، ثم تلاشٍ قصير يصل آخر الدورة بأولها بلا قفزة.
  static const Duration _cycle = Duration(milliseconds: 4200);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _cycle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HamishMotion.reduceMotionOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// تقدم مقطع من الدورة بين [start] و[end] بمنحنى الهامش
  /// الهادئ، صفر قبله وواحد بعده.
  double _segment(double p, double start, double end) =>
      HamishMotion.curve.transform(
        ((p - start) / (end - start)).clamp(0.0, 1.0),
      );

  @override
  Widget build(BuildContext context) {
    final HamishPalette palette = context.hamish;
    final bool reduceMotion = HamishMotion.reduceMotionOf(context);
    final String message = 'لحظة هادئة… جارٍ جلب ${widget.editionName} '
        'لسورة ${widget.surahName} من مصدره.';
    return Semantics(
      liveRegion: true,
      label: message,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[palette.card, palette.scaffold],
            ),
            border: Border.all(color: palette.gold, width: 1.5),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(120),
              bottom: Radius.circular(24),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.heading.withValues(alpha: 0.16),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? child) {
                // مع تقليل الحركة يقف المشهد عند اكتماله: نجمة
                // مذهبة واسم مكتوب كاملاً وشريط ممتلئ.
                final double p = reduceMotion ? 0.7 : _controller.value;
                final double fade = reduceMotion
                    ? 1
                    : math.min(
                        _segment(p, 0, 0.07),
                        1 - _segment(p, 0.9, 1),
                      );
                final double starProgress =
                    reduceMotion ? 1 : _segment(p, 0.02, 0.42);
                final double writingProgress =
                    reduceMotion ? 1 : _segment(p, 0.08, 0.48);
                final double breath =
                    reduceMotion ? 1 : 1 + 0.025 * math.sin(p * math.pi * 2);
                final double sway =
                    reduceMotion ? 0 : 0.06 * math.sin(p * math.pi * 2);
                return Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox.square(
                        dimension: 104,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            // حلقة الزخرفة تدور عكس تمايل النجمة
                            // بمقدار تناظرها الثماني في الدورة،
                            // فتصل نهايتها ببدايتها تماماً.
                            Transform.rotate(
                              angle: reduceMotion ? 0 : -math.pi / 4 * p,
                              child: CustomPaint(
                                size: const Size.square(104),
                                painter: _OrnamentRingPainter(
                                  phase: reduceMotion ? 0.25 : p,
                                  goldColor: palette.gold,
                                  goldDarkColor: palette.goldText,
                                ),
                              ),
                            ),
                            Transform.rotate(
                              angle: sway,
                              child: Transform.scale(
                                scale: breath,
                                child: HamishStar(
                                  progress: starProgress,
                                  size: 80,
                                  showLightDot: starProgress < 1,
                                  primaryColor: palette.primary,
                                  goldColor: palette.gold,
                                  goldDarkColor: palette.goldText,
                                  paperColor: palette.card,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      // اسم التطبيق يُكتب بالرقعة من اليمين كما
                      // في تحميل الصفحات، بسنّ قلم ذهبي يمشي
                      // عند حد الكشف ثم يختفي عند التمام.
                      DivineNameRuqaaWriting(
                        name: 'هامش المصحف',
                        progress: writingProgress,
                        fontSize: 32,
                      ),
                      const SizedBox(height: 6),
                      _ornamentDivider(palette),
                      const SizedBox(height: 10),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15.5,
                          height: 1.8,
                          fontWeight: FontWeight.w700,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _progressBar(palette, p, reduceMotion),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// فاصل زخرفة: خطان ذهبيان تتوسطهما نجمة صغيرة مائلة.
  Widget _ornamentDivider(HamishPalette palette) {
    return Row(
      children: <Widget>[
        Expanded(child: Divider(color: palette.gold, height: 1)),
        const SizedBox(width: 10),
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              border: Border.all(color: palette.goldText, width: 1.6),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: Divider(color: palette.gold, height: 1)),
      ],
    );
  }

  /// شريط انتظار غير محدد: مقطع ذهبي ينساب ذهاباً وإياباً
  /// بجيب الدورة فلا يقفز عند طرفيه، وممتلئ ثابت مع تقليل
  /// الحركة.
  Widget _progressBar(HamishPalette palette, double p, bool reduceMotion) {
    return Container(
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: palette.mist,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.gold.withValues(alpha: 0.45)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment(
            reduceMotion ? 0 : math.sin(p * math.pi * 2) * 0.62,
            0,
          ),
          child: FractionallySizedBox(
            widthFactor: reduceMotion ? 1 : 0.34,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[palette.primary, palette.gold],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// حلقة زخرفة حول النجمة: دائرة منقطة وثماني نقاط على
/// رؤوسها تتلألأ تباعاً بطور الدورة، فتبدو كفسيفساء
/// هامش المصحف تدور ببطء حول نجمتها.
class _OrnamentRingPainter extends CustomPainter {
  const _OrnamentRingPainter({
    required this.phase,
    required this.goldColor,
    required this.goldDarkColor,
  });

  /// طور الدورة 0..1، يقود تلألؤ النقاط.
  final double phase;
  final Color goldColor;
  final Color goldDarkColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - 5;
    final Paint dashed = Paint()
      ..color = goldColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    const int dashes = 40;
    for (int i = 0; i < dashes; i += 2) {
      final double start = i / dashes * math.pi * 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        math.pi * 2 / dashes,
        false,
        dashed,
      );
    }
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi / 4 - math.pi / 2;
      final double twinkle =
          0.5 + 0.5 * math.sin((phase + i / 8) * math.pi * 2);
      canvas.drawCircle(
        Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        ),
        2.2 + 1.6 * twinkle,
        Paint()..color = goldDarkColor.withValues(alpha: 0.35 + 0.6 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(_OrnamentRingPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.goldColor != goldColor ||
      oldDelegate.goldDarkColor != goldDarkColor;
}
