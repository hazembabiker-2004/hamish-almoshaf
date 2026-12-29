import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';

/// نجمة هامش المصحف الثمانية في الإنترو، تُبنى أمام العين كما في
/// الزخرفة الهندسية: نقطة نور تولد في المركز وتصعد إلى رأس الدائرة،
/// ترسم الدائرة كاملة، ثم المربع المدوّر ٤٥ درجة، ثم تنحدر على نصف
/// القطر لترسم المربع القائم، فيتقاطع المربعان نجمة ثمانية، ويملأ
/// قلبها تذهيب مطفي وتعود نقطة النور إلى المركز وتستقر فيه.
///
/// كل الرسم [CustomPainter] خفيف بلا أي أصل صوري: ثلاثة مسارات صغيرة
/// تقصّ بـ[ui.PathMetric] كل إطار، فلا يكلّف شيئاً يذكر عند 60fps.
/// التذهيب مطفي دائماً: ذهبي الهامش بألفا منخفضة، بلا توهّج صارخ
/// وبلا وميض؛ نقطة النور هالة رقيقة تتحرك باستمرار ولا تنطفئ فجأة.
class IntroStar extends StatelessWidget {
  const IntroStar({super.key, required this.progress, required this.size});

  /// تقدّم البناء من 0 (نقطة النور وحدها) إلى 1 (نجمة مكتملة).
  final double progress;

  /// ضلع مربع الرسم.
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: IntroStarPainter(progress: progress.clamp(0.0, 1.0)),
      ),
    );
  }
}

/// رسّام النجمة؛ مكشوف للاختبار حتى تثبت مراحله بلا واجهة.
class IntroStarPainter extends CustomPainter {
  const IntroStarPainter({required this.progress});

  final double progress;

  // فضاء تصميم 200×200، المركز (100,100)، نصف قطر الدائرة 72.
  static const Offset _center = Offset(100, 100);
  static const double _radius = 72;
  static const Offset _top = Offset(100, 100 - _radius);

  @override
  void paint(Canvas canvas, Size size) {
    final double unit = size.shortestSide / 200;
    canvas.save();
    canvas.translate(
      (size.width - 200 * unit) / 2,
      (size.height - 200 * unit) / 2,
    );
    canvas.scale(unit);

    _paintOuterRing(canvas);
    _paintCircle(canvas);
    _paintVertexDots(canvas);
    _paintSquare(canvas, rotated: true);
    _paintSquare(canvas, rotated: false);
    _paintGilding(canvas);
    _paintLightPoint(canvas);
    canvas.restore();
  }

  /// حلقة خارجية رقيقة جداً تظهر مع التذهيب إطاراً هادئاً للنجمة.
  void _paintOuterRing(Canvas canvas) {
    final double alpha = 0.16 * _ease(progress, 0.82, 1);
    if (alpha <= 0.01) {
      return;
    }
    canvas.drawCircle(
      _center,
      88,
      Paint()
        ..color = AppColors.gold.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  /// الدائرة ترسمها نقطة النور من الرأس، وتبقى خيطاً ذهبياً رقيقاً.
  void _paintCircle(Canvas canvas) {
    final double drawn = _ease(progress, 0.1, 0.34);
    if (drawn <= 0) {
      return;
    }
    // بعد اكتمالها تخفت قليلاً لتتقدّم المربعان عليها.
    final double settle = 1 - 0.35 * _ease(progress, 0.34, 0.6);
    canvas.drawArc(
      Rect.fromCircle(center: _center, radius: _radius),
      -math.pi / 2,
      math.pi * 2 * drawn,
      false,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.55 * settle)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  /// نقاط الرؤوس الثمانية على الدائرة، علامات البنّاء قبل المربعين،
  /// تخفت بعد قيام النجمة فلا تزاحمها.
  void _paintVertexDots(Canvas canvas) {
    final double alpha =
        0.75 * _ease(progress, 0.3, 0.42) * (1 - _ease(progress, 0.8, 0.95));
    if (alpha <= 0.01) {
      return;
    }
    final Paint dot = Paint()
      ..color = AppColors.goldDark.withValues(alpha: alpha);
    for (int i = 0; i < 8; i++) {
      final double angle = i * math.pi / 4 - math.pi / 2;
      canvas.drawCircle(
        Offset(
          _center.dx + _radius * math.cos(angle),
          _center.dy + _radius * math.sin(angle),
        ),
        3.2,
        dot,
      );
    }
  }

  /// مربع يرسم بمساره كاملاً: المدوّر ٤٥ درجة رؤوسه على الجهات
  /// الأربع، والقائم رؤوسه على الأقطار؛ تقاطعهما هو النجمة الثمانية.
  void _paintSquare(Canvas canvas, {required bool rotated}) {
    final double drawn =
        rotated ? _ease(progress, 0.36, 0.6) : _ease(progress, 0.62, 0.86);
    if (drawn <= 0) {
      return;
    }
    final Path path = _squarePath(rotated: rotated);
    final ui.PathMetric metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * drawn),
      Paint()
        ..color = rotated ? AppColors.mosque : AppColors.goldDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = rotated ? 4.6 : 4
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  Path _squarePath({required bool rotated}) {
    if (rotated) {
      return Path()
        ..moveTo(_top.dx, _top.dy)
        ..lineTo(100 + _radius, 100)
        ..lineTo(100, 100 + _radius)
        ..lineTo(100 - _radius, 100)
        ..close();
    }
    // يبدأ من منتصف الضلع العلوي حتى تصل نقطة النور إليه بانحدار
    // مستقيم على نصف القطر من رأس المربع المدوّر، بلا قفزة.
    const double half = 51; // رأس القائم على الدائرة: 51×√2 ≈ 72
    return Path()
      ..moveTo(100, 100 - half)
      ..lineTo(100 + half, 100 - half)
      ..lineTo(100 + half, 100 + half)
      ..lineTo(100 - half, 100 + half)
      ..lineTo(100 - half, 100 - half)
      ..close();
  }

  /// التذهيب المطفي: نجمة ثمانية صغيرة في القلب بملء ذهبي منخفض
  /// الألفا يتدرّج بهدوء، ودائرة ورق في المركز بحلقة ذهبية.
  void _paintGilding(Canvas canvas) {
    final double alpha = _ease(progress, 0.84, 1);
    if (alpha <= 0.01) {
      return;
    }
    final Path star = Path();
    for (int i = 0; i < 16; i++) {
      final double r = i.isEven ? 52 : 30;
      final double angle = i * math.pi / 8 - math.pi / 2;
      final Offset point = Offset(
        _center.dx + r * math.cos(angle),
        _center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        star.moveTo(point.dx, point.dy);
      } else {
        star.lineTo(point.dx, point.dy);
      }
    }
    star.close();
    final Rect bounds = Rect.fromCircle(center: _center, radius: 50);
    canvas.drawPath(
      star,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.topRight,
          bounds.bottomLeft,
          <Color>[
            AppColors.gold.withValues(alpha: 0.22 * alpha),
            AppColors.goldDark.withValues(alpha: 0.10 * alpha),
          ],
        ),
    );
    canvas.drawPath(
      star,
      Paint()
        ..color = AppColors.goldDark.withValues(alpha: 0.85 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      _center,
      16,
      Paint()..color = AppColors.paper.withValues(alpha: alpha),
    );
    canvas.drawCircle(
      _center,
      16,
      Paint()
        ..color = AppColors.goldDark.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );
  }

  /// نقطة النور: تولد في المركز، تصعد، ترسم، ثم تعود وتستقر نقطة
  /// ذهبية في قلب النجمة. موضعها متواصل دائماً فلا تقفز ولا تومض.
  void _paintLightPoint(Canvas canvas) {
    final double birth = _ease(progress, 0, 0.06);
    if (birth <= 0) {
      return;
    }
    final Offset position = _lightPosition();
    // الهالة تنكمش عند الاستقرار الأخير فيبقى قلب ذهبي هادئ.
    final double settle = _ease(progress, 0.9, 1);
    final double haloRadius = (13 - 6 * settle) * birth;
    // تدرّج شعاعي بدل Blur: هالة ناعمة بلا كلفة ترشيح كل إطار.
    canvas.drawCircle(
      position,
      haloRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          position,
          haloRadius,
          <Color>[
            AppColors.gold.withValues(alpha: 0.15 * birth),
            AppColors.gold.withValues(alpha: 0),
          ],
        ),
    );
    canvas.drawCircle(
      position,
      (5.6 - 1.4 * settle) * birth,
      Paint()..color = AppColors.gold,
    );
    // قلب النقطة الورقي يذوب عند الاستقرار فيبقى مركز ذهبي صلب،
    // لا حلقة تشبه عيناً في قلب النجمة.
    canvas.drawCircle(
      position,
      2.4 * birth * (1 - settle),
      Paint()..color = AppColors.paper.withValues(alpha: 0.95),
    );
  }

  Offset _lightPosition() {
    if (progress < 0.1) {
      // الصعود من المركز إلى رأس الدائرة.
      return Offset.lerp(_center, _top, _ease(progress, 0.03, 0.1))!;
    }
    if (progress < 0.34) {
      // على محيط الدائرة مع رأس الرسم.
      final double angle =
          -math.pi / 2 + math.pi * 2 * _ease(progress, 0.1, 0.34);
      return Offset(
        _center.dx + _radius * math.cos(angle),
        _center.dy + _radius * math.sin(angle),
      );
    }
    if (progress < 0.36) {
      return _top;
    }
    if (progress < 0.6) {
      return _pathHead(rotated: true, drawn: _ease(progress, 0.36, 0.6));
    }
    if (progress < 0.62) {
      // الانحدار على نصف القطر إلى منتصف ضلع المربع القائم.
      return Offset.lerp(
        _top,
        const Offset(100, 49),
        _ease(progress, 0.6, 0.62),
      )!;
    }
    if (progress < 0.86) {
      return _pathHead(rotated: false, drawn: _ease(progress, 0.62, 0.86));
    }
    // العودة إلى المركز والاستقرار فيه.
    return Offset.lerp(
      const Offset(100, 49),
      _center,
      _ease(progress, 0.86, 0.96),
    )!;
  }

  Offset _pathHead({required bool rotated, required double drawn}) {
    final ui.PathMetric metric =
        _squarePath(rotated: rotated).computeMetrics().first;
    return metric.getTangentForOffset(metric.length * drawn)?.position ?? _top;
  }

  double _segment(double value, double start, double end) =>
      ((value - start) / (end - start)).clamp(0.0, 1.0);

  double _ease(double value, double start, double end) =>
      HamishMotion.curve.transform(_segment(value, start, end));

  @override
  bool shouldRepaint(IntroStarPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
