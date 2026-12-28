import 'dart:math' as math;

import 'package:flutter/material.dart';

/// ألوان خرز السبحة الثلاثة في التصميم المعتمد:
/// أخضر مسجدي، وذهبي مطفي، وعاجي.
enum TasbihBeadColor { green, gold, ivory }

/// تدرجات كل لون خرز كما في `beadThemes` بالتصميم المعتمد.
extension TasbihBeadColorStyle on TasbihBeadColor {
  /// الاسم المكتوب الذي يظهر بجانب عيّنة اللون، فلا يعتمد الاختيار
  /// على اللون وحده.
  String get label => switch (this) {
        TasbihBeadColor.green => 'أخضر مسجدي',
        TasbihBeadColor.gold => 'ذهبي مطفي',
        TasbihBeadColor.ivory => 'عاجي',
      };

  /// لمعة الخرزة العليا.
  Color get highlight => switch (this) {
        TasbihBeadColor.green => const Color(0xFF5FA87E),
        TasbihBeadColor.gold => const Color(0xFFEFDB9E),
        TasbihBeadColor.ivory => const Color(0xFFFFFDF4),
      };

  /// لون جسم الخرزة الأساسي.
  Color get base => switch (this) {
        TasbihBeadColor.green => const Color(0xFF1E6B45),
        TasbihBeadColor.gold => const Color(0xFFB08A3C),
        TasbihBeadColor.ivory => const Color(0xFFEFE3C2),
      };

  /// ظل الخرزة السفلي.
  Color get dark => switch (this) {
        TasbihBeadColor.green => const Color(0xFF0A2D1E),
        TasbihBeadColor.gold => const Color(0xFF6E5016),
        TasbihBeadColor.ivory => const Color(0xFFB49B68),
      };

  /// حافة الخرزة الدقيقة.
  Color get rim => switch (this) {
        TasbihBeadColor.green => const Color(0xFF06231A),
        TasbihBeadColor.gold => const Color(0xFF4A3408),
        TasbihBeadColor.ivory => const Color(0xFF8A744A),
      };
}

/// رسّام السبحة ثلاثية الأبعاد بمطابقة رسم Canvas في التصميم المعتمد:
/// ٣٣ خرزة مجسّمة على خيط إهليجي بعمق منظور، والخرزة الأمامية التالية
/// محاطة بحلقة ذهبية، وشاهد ذهبي بنجمة ثمانية، وشرابة من سبعة خيوط
/// تنتهي بحبات ذهبية، وظل أرضي ناعم تحت السبحة كلها.
///
/// تحسينات فوق التصميم دون كسر الهوية: قصّ الإضاءة والظل داخل جسم
/// الخرزة، وظلال ناعمة للخرز الأمامي، وتمايل خفيف للشرابة مع الدوران،
/// وهالة ذهبية حول الشاهد عند إتمام الهدف.
class TasbihPainter extends CustomPainter {
  const TasbihPainter({
    required this.offset,
    required this.beadColor,
    this.sway = 0,
    this.completed = false,
  });

  /// عدد خرز السبحة الكاملة.
  static const int beadCount = 33;

  /// زاوية خطوة خرزة واحدة.
  static const double stepAngle = 2 * math.pi / beadCount;

  /// زاوية دوران السبحة الحالية بالراديان.
  final double offset;

  /// لون الخرز المختار.
  final TasbihBeadColor beadColor;

  /// تمايل الشرابة بالراديان، صفر عند السكون أو تقليل الحركة.
  final double sway;

  /// هل أُتمّ الهدف، فتظهر هالة ذهبية حول الشاهد.
  final bool completed;

  static const Color _thread = Color(0xFF8A6D2F);
  static const Color _gold = Color(0xFFB08A3C);
  static const Color _goldDark = Color(0xFF7A5A1E);
  static const Color _mosque = Color(0xFF17573A);
  static const Color _mosqueDark = Color(0xFF0E3D28);
  static const Color _ink = Color(0xFF2B2118);

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final unit = width / 340;
    final centerX = width / 2;
    final centerY = height * 0.42;
    final radiusX = width * 0.315;
    final radiusY = height * 0.325;

    _paintStageGlow(canvas, size, centerX, centerY);
    _paintGroundShadow(canvas, height, centerX, radiusX, unit);
    _paintThread(canvas, centerX, centerY, radiusX, radiusY, unit);
    _paintBeads(canvas, centerX, centerY, radiusX, radiusY, unit);
    _paintShahid(canvas, height, centerX, centerY, radiusY, unit);
  }

  /// توهج المسرح الورقي خلف السبحة كما في خلفية التصميم.
  void _paintStageGlow(
    Canvas canvas,
    Size size,
    double centerX,
    double centerY,
  ) {
    final rect = Rect.fromCenter(
      center: Offset(centerX, size.height * 0.42),
      width: size.width * 1.56,
      height: size.height * 1.24,
    );
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFFDF4),
          const Color(0xFFFBF4DE),
          const Color(0xFFFBF4DE).withValues(alpha: 0),
        ],
        stops: const [0, 0.58, 1],
      ).createShader(rect);
    canvas.drawOval(rect, paint);
  }

  void _paintGroundShadow(
    Canvas canvas,
    double height,
    double centerX,
    double radiusX,
    double unit,
  ) {
    final rect = Rect.fromCenter(
      center: Offset(centerX, height * 0.905),
      width: radiusX * 1.64,
      height: 22 * unit,
    );
    canvas.drawOval(
      rect,
      Paint()..color = _ink.withValues(alpha: 0.18),
    );
  }

  /// خيط منحنى مزدوج: خط رئيسي وخط داخلي خفيف يعطي سماكة الخيط.
  void _paintThread(
    Canvas canvas,
    double centerX,
    double centerY,
    double radiusX,
    double radiusY,
    double unit,
  ) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, centerY),
        width: radiusX * 2,
        height: radiusY * 2,
      ),
      Paint()
        ..color = _thread
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * unit,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, centerY),
        width: radiusX * 2 * 0.93,
        height: radiusY * 2 * 0.93,
      ),
      Paint()
        ..color = _thread.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * unit,
    );
  }

  void _paintBeads(
    Canvas canvas,
    double centerX,
    double centerY,
    double radiusX,
    double radiusY,
    double unit,
  ) {
    final beads = <({double x, double y, double r, double depth})>[];
    for (var i = 0; i < beadCount; i++) {
      final angle = offset + i * stepAngle;
      final depth = math.cos(angle);
      beads.add((
        x: centerX + radiusX * math.sin(angle),
        y: centerY + radiusY * depth,
        r: 12.6 * unit * (0.70 + 0.42 * ((depth + 1) / 2)),
        depth: depth,
      ));
    }
    // من الأبعد إلى الأقرب حتى يغطي الأمامي ما خلفه.
    beads.sort((a, b) => a.depth.compareTo(b.depth));
    for (var i = 0; i < beads.length; i++) {
      final bead = beads[i];
      final isFront = i == beads.length - 1;
      if (bead.depth > 0.35) {
        canvas.drawShadow(
          Path()
            ..addOval(
              Rect.fromCircle(center: Offset(bead.x, bead.y), radius: bead.r),
            ),
          _ink.withValues(alpha: 0.35),
          4 * unit,
          false,
        );
      }
      _paintBead(canvas, bead.x, bead.y, bead.r, unit, ring: isFront);
    }
  }

  /// خرزة مجسّمة: تدرج شعاعي وإضاءة علوية وظل سفلي مقصوصان داخل
  /// جسمها، وحلقة ذهبية للخرزة الأمامية التالية للعدّ.
  void _paintBead(
    Canvas canvas,
    double x,
    double y,
    double r,
    double unit, {
    required bool ring,
  }) {
    final center = Offset(x, y);
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.42),
          radius: 1.05,
          colors: [beadColor.highlight, beadColor.base, beadColor.dark],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(rect));
    canvas.save();
    canvas.translate(x - r * 0.36, y - r * 0.44);
    canvas.rotate(-0.6);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 0.6, height: r * 0.34),
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
    canvas.restore();
    canvas.save();
    canvas.translate(x + r * 0.18, y + r * 0.52);
    canvas.rotate(0.3);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r, height: r * 0.4),
      Paint()..color = Colors.black.withValues(alpha: 0.16),
    );
    canvas.restore();
    canvas.restore();
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = beadColor.rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * unit,
    );
    if (ring) {
      canvas.drawCircle(
        center,
        r + 7.5 * unit,
        Paint()
          ..color = _gold.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * unit,
      );
      canvas.drawCircle(
        center,
        r + 4.5 * unit,
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * unit,
      );
    }
  }

  /// الشاهد الذهبي بنجمة ثمانية وشرابته ذات الخيوط السبعة.
  void _paintShahid(
    Canvas canvas,
    double height,
    double centerX,
    double centerY,
    double radiusY,
    double unit,
  ) {
    final shahidY = centerY + radiusY + 30 * unit;
    canvas.drawLine(
      Offset(centerX, centerY + radiusY + 4 * unit),
      Offset(centerX, shahidY - 16 * unit),
      Paint()
        ..color = _thread
        ..strokeWidth = 2.6 * unit
        ..strokeCap = StrokeCap.round,
    );
    if (completed) {
      canvas.drawCircle(
        Offset(centerX, shahidY),
        30 * unit,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _gold.withValues(alpha: 0.45),
              _gold.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(centerX, shahidY),
              radius: 30 * unit,
            ),
          ),
      );
    }
    final shahidRect = Rect.fromCenter(
      center: Offset(centerX, shahidY),
      width: 27 * unit,
      height: 42 * unit,
    );
    canvas.drawShadow(
      Path()..addOval(shahidRect),
      _ink.withValues(alpha: 0.35),
      4 * unit,
      false,
    );
    canvas.drawOval(
      shahidRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.38),
          radius: 1.1,
          colors: [
            Color(0xFFEFDB9E),
            Color(0xFFB08A3C),
            Color(0xFF6E5016),
          ],
          stops: [0, 0.5, 1],
        ).createShader(shahidRect),
    );
    canvas.drawOval(
      shahidRect,
      Paint()
        ..color = const Color(0xFF4A3408)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * unit,
    );
    _paintStar8(canvas, centerX, shahidY, 10.5 * unit, unit);
    _paintTassel(canvas, height, centerX, shahidY, unit);
  }

  /// نجمة ثمانية من مربعين متقاطعين ودائرة وسطى، ختم الشاهد.
  void _paintStar8(
    Canvas canvas,
    double centerX,
    double centerY,
    double r,
    double unit,
  ) {
    final paint = Paint()
      ..color = _mosqueDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * unit;
    for (var k = 0; k < 2; k++) {
      canvas.save();
      canvas.translate(centerX, centerY);
      canvas.rotate(k * math.pi / 4);
      final side = r * 0.72;
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: side, height: side),
        paint,
      );
      canvas.restore();
    }
    canvas.drawCircle(Offset(centerX, centerY), r * 0.2, paint);
  }

  /// شرابة من سبعة خيوط منحنية متناوبة الذهبي والأخضر، تتمايل مع
  /// دوران السبحة وتنتهي بحبات ذهبية صغيرة.
  void _paintTassel(
    Canvas canvas,
    double height,
    double centerX,
    double shahidY,
    double unit,
  ) {
    final topY = shahidY + 20 * unit;
    final bottomY = math.min(height - 6, topY + 44 * unit);
    final swayX = math.sin(sway) * 26 * unit;
    for (var i = -3; i <= 3; i++) {
      final endX = centerX + i * 7.5 * unit + swayX;
      final path = Path()
        ..moveTo(centerX, topY)
        ..quadraticBezierTo(
          centerX + i * 3.4 * unit + swayX * 0.45,
          (topY + bottomY) / 2,
          endX,
          bottomY,
        );
      canvas.drawPath(
        path,
        Paint()
          ..color = i.isOdd ? _goldDark : _mosque
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * unit
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(endX, bottomY + 2.5 * unit),
        2.6 * unit,
        Paint()..color = _gold,
      );
    }
  }

  @override
  bool shouldRepaint(TasbihPainter oldDelegate) =>
      oldDelegate.offset != offset ||
      oldDelegate.beadColor != beadColor ||
      oldDelegate.sway != sway ||
      oldDelegate.completed != completed;
}
