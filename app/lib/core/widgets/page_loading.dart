import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// نجمة الهامش الثمانية: مربعان متقاطعان تبنيهما نقطة نور.
///
/// [progress] من 0 إلى 1؛ عند الصفر تظهر نقطة النور وحدها، ثم ترسم
/// المربع الأول فالثاني، ويظهر التذهيب الداخلي والدائرة الوسطى في
/// الثلث الأخير. تستعملها شاشة الإنترو و[PageLoading].
class HamishStar extends StatelessWidget {
  const HamishStar({
    super.key,
    required this.progress,
    this.size = 150,
    this.showLightDot = true,
  });

  final double progress;
  final double size;
  final bool showLightDot;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _HamishStarPainter(
          progress: progress.clamp(0.0, 1.0),
          showLightDot: showLightDot,
        ),
      ),
    );
  }
}

class _HamishStarPainter extends CustomPainter {
  const _HamishStarPainter({
    required this.progress,
    required this.showLightDot,
  });

  final double progress;
  final bool showLightDot;

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.shortestSide / 200;
    canvas.save();
    canvas.translate(
      (size.width - 200 * unit) / 2,
      (size.height - 200 * unit) / 2,
    );
    canvas.scale(unit);

    _paintGuide(canvas);
    final Offset? dot = _paintSquares(canvas);
    _paintGilding(canvas);
    if (showLightDot && dot != null) {
      _paintLightDot(canvas, dot);
    }
    canvas.restore();
  }

  /// دائرة إرشاد منقطة ونقاط الرؤوس الثمانية، تظهر ثم تخفت بهدوء.
  void _paintGuide(Canvas canvas) {
    final double fadeIn = _segment(progress, 0, 0.12);
    final double fadeOut = 1 - _segment(progress, 0.62, 0.85);
    final double alpha = 0.55 * fadeIn * fadeOut;
    if (alpha <= 0.01) {
      return;
    }
    final Paint dashed = Paint()
      ..color = AppColors.gold.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    const double radius = 72;
    const int dashes = 36;
    for (int i = 0; i < dashes; i += 2) {
      final double start = i / dashes * math.pi * 2;
      canvas.drawArc(
        Rect.fromCircle(center: const Offset(100, 100), radius: radius),
        start,
        math.pi * 2 / dashes,
        false,
        dashed,
      );
    }
    final Paint dotPaint = Paint()
      ..color = AppColors.goldDark.withValues(alpha: alpha);
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi / 4 - math.pi / 2;
      canvas.drawCircle(
        Offset(100 + radius * math.cos(angle), 100 + radius * math.sin(angle)),
        4,
        dotPaint,
      );
    }
  }

  /// يرسم المربعين تباعاً ويعيد موضع رأس الرسم لنقطة النور.
  Offset? _paintSquares(Canvas canvas) {
    final Paint stroke = Paint()
      ..color = AppColors.mosque
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round;
    Offset? head;
    for (int square = 0; square < 2; square++) {
      final double local = _segment(
        progress,
        square * 0.42,
        square * 0.42 + 0.42,
      );
      if (local <= 0) {
        continue;
      }
      final Path path = _squarePath(square == 1);
      final ui.PathMetric metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * local),
        stroke,
      );
      if (local < 1) {
        head = metric.getTangentForOffset(metric.length * local)?.position;
      }
    }
    if (progress <= 0.001) {
      head = const Offset(49, 49);
    }
    return head;
  }

  Path _squarePath(bool rotated) {
    const double inset = 49;
    const double side = 102;
    final List<Offset> corners = <Offset>[
      const Offset(inset, inset),
      const Offset(inset + side, inset),
      const Offset(inset + side, inset + side),
      const Offset(inset, inset + side),
    ];
    Offset place(Offset point) {
      if (!rotated) {
        return point;
      }
      final double dx = point.dx - 100;
      final double dy = point.dy - 100;
      final double c = math.cos(math.pi / 4);
      final double s = math.sin(math.pi / 4);
      return Offset(100 + dx * c - dy * s, 100 + dx * s + dy * c);
    }

    final Path path = Path()
      ..moveTo(place(corners[0]).dx, place(corners[0]).dy);
    for (final Offset corner in corners.skip(1)) {
      final Offset placed = place(corner);
      path.lineTo(placed.dx, placed.dy);
    }
    return path..close();
  }

  /// التذهيب الداخلي والدائرة الوسطى يظهران بعد اكتمال المربعين.
  void _paintGilding(Canvas canvas) {
    final double alpha = _segment(progress, 0.8, 1);
    if (alpha <= 0.01) {
      return;
    }
    const List<Offset> points = <Offset>[
      Offset(100, 38),
      Offset(122, 78),
      Offset(162, 100),
      Offset(122, 122),
      Offset(100, 162),
      Offset(78, 122),
      Offset(38, 100),
      Offset(78, 78),
    ];
    final Path star = Path()..moveTo(points.first.dx, points.first.dy);
    for (final Offset point in points.skip(1)) {
      star.lineTo(point.dx, point.dy);
    }
    star.close();
    canvas.drawPath(
      star,
      Paint()..color = AppColors.gold.withValues(alpha: 0.3 * alpha),
    );
    canvas.drawPath(
      star,
      Paint()
        ..color = AppColors.goldDark.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      const Offset(100, 100),
      17,
      Paint()..color = AppColors.paper.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      const Offset(100, 100),
      17,
      Paint()
        ..color = AppColors.goldDark.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  void _paintLightDot(Canvas canvas, Offset center) {
    canvas.drawCircle(
      center,
      15,
      Paint()..color = AppColors.gold.withValues(alpha: 0.28),
    );
    canvas.drawCircle(center, 8, Paint()..color = AppColors.gold);
    canvas.drawCircle(
      center,
      3.5,
      Paint()..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  double _segment(double value, double start, double end) =>
      ((value - start) / (end - start)).clamp(0.0, 1.0);

  @override
  bool shouldRepaint(_HamishStarPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.showLightDot != showLightDot;
}

/// Loading أساسي هادئ يظهر عند فتح كل صفحة: قوس محراب فيه نجمة تُبنى،
/// واسم التطبيق بالرقعة، واسم الصفحة، و«لحظة هادئة…»، وشريط يمتلئ.
///
/// قصير بطبيعته (نحو 0.56 ثانية)؛ من يعرضه يخفيه بعد اكتماله بقليل.
/// مع تقليل الحركة يظهر ثابتاً مكتملاً بلا أي تحريك.
class PageLoading extends StatefulWidget {
  const PageLoading({super.key, required this.pageName});

  final String pageName;

  @override
  State<PageLoading> createState() => _PageLoadingState();
}

class _PageLoadingState extends State<PageLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HamishMotion.page,
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    // الغطاء يحجب اللمس عما تحته، ودلالاته الداخلية مدمجة في
    // إعلان واحد باسم الصفحة فلا يصل قارئ الشاشة لصفحة لم تكتمل.
    return AbsorbPointer(
      child: Semantics(
        liveRegion: true,
        label: 'جارٍ فتح ${widget.pageName}، لحظة هادئة',
        child: ExcludeSemantics(
          child: ColoredBox(
            color: AppColors.paper.withValues(alpha: 0.78),
            // بطاقة القوس تتمدد مع خط النظام المكبر ولا تفيض أبداً:
            // عند ضيق الارتفاع (280 وخط 200% أو لوح سفلي قصير)
            // تتمرر البطاقة كاملة بدل قصّ الاسم أو فيض التخطيط.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight.isFinite
                          ? constraints.maxHeight
                          : 0,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (BuildContext context, Widget? child) {
                            final double t = HamishMotion.curve.transform(
                              _controller.value,
                            );
                            return Transform.translate(
                              offset: Offset(0, 12 * (1 - t)),
                              child: Transform.scale(
                                scale: 0.98 + 0.02 * t,
                                child: _archCard(context, width, t),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _archCard(BuildContext context, double screenWidth, double t) {
    final double cardWidth = math.min(308, screenWidth - 44);
    return Container(
      width: cardWidth,
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFFFFFDF4), Color(0xFFF7F0DF)],
        ),
        border: Border.all(color: AppColors.gold, width: 2),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(154),
          bottom: Radius.circular(28),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.mosqueDark.withValues(alpha: 0.32),
            blurRadius: 44,
            offset: const Offset(0, 22),
          ),
        ],
      ),
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: _mosaic(t)),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Transform.rotate(
                angle: -0.38 * (1 - t),
                child: HamishStar(
                  progress: t,
                  size: 96,
                  showLightDot: t < 1,
                ),
              ),
              const SizedBox(height: 2),
              // الاسم يلتف سطرين عند خط نظام مكبّر بدل تصغيره
              // قسراً، فيبقى كاملاً ومقروءاً بحجمه الحقيقي.
              Padding(
                padding: AppFonts.ruqaaNamePadding(34),
                child: Text(
                  'هامش المصحف',
                  textAlign: TextAlign.center,
                  style: AppFonts.ruqaaNameStyle(fontSize: 34),
                  strutStyle: AppFonts.ruqaaNameStrut(34),
                ),
              ),
              Text(
                widget.pageName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosque,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'لحظة هادئة…',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink.withValues(alpha: 0.66),
                ),
              ),
              const SizedBox(height: 16),
              _progressBar(t),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mosaic(double t) {
    const List<Alignment> spots = <Alignment>[
      Alignment(-0.78, -0.82),
      Alignment(-0.92, -0.42),
      Alignment(0.78, -0.82),
      Alignment(0.92, -0.42),
      Alignment(-0.85, 0.88),
      Alignment(0.85, 0.88),
    ];
    return Stack(
      children: <Widget>[
        for (int i = 0; i < spots.length; i++)
          Align(
            alignment: spots[i],
            child: Opacity(
              opacity: 0.16 + 0.3 * _twinkle(t, i),
              child: Transform.rotate(
                angle: 0.78 * _twinkle(t, i),
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: i.isEven ? 18 : 13,
                  color: AppColors.gold,
                ),
              ),
            ),
          ),
      ],
    );
  }

  double _twinkle(double t, int index) =>
      ((t - index * 0.09) / 0.55).clamp(0.0, 1.0);

  Widget _progressBar(double t) {
    return Container(
      height: 8,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: 0.04 + 0.96 * t,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[AppColors.mosque, AppColors.gold],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
