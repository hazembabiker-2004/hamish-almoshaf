import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// بوصلة قبلة مرسومة محفورة: درجات وجهات وعلامة كعبة عند درجة القبلة،
/// والإرشاد مكتوب بجانبها فلا يعتمد على الرسم وحده.
class QiblaCompass extends StatelessWidget {
  const QiblaCompass({
    super.key,
    required this.degrees,
    this.directionName,
    this.size = 248,
  });

  final double degrees;

  /// اسم الجهة مكتوباً لقارئ الشاشة إن مرر.
  final String? directionName;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'بوصلة قبلة مرسومة ثابتة الشمال في أعلاها، '
          'اتجاه القبلة ${degrees.round()} درجة من الشمال'
          '${directionName == null ? '' : ' نحو $directionName'}، '
          'وهي لا تتحرك مع دوران الهاتف',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _CompassPainter(degrees: degrees)),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter({required this.degrees});

  final double degrees;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;

    canvas.drawCircle(center, radius, Paint()..color = AppColors.paper);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.mosque
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      center,
      radius - 10,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // علامات الدرجات كل 15 درجة، والرئيسية أطول
    for (var deg = 0; deg < 360; deg += 15) {
      final major = deg % 90 == 0;
      final angle = (deg - 90) * math.pi / 180;
      final outer = radius - 12;
      final inner = outer - (major ? 16 : 9);
      canvas.drawLine(
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Offset(
          center.dx + outer * math.cos(angle),
          center.dy + outer * math.sin(angle),
        ),
        Paint()
          ..color = major ? AppColors.mosqueDark : AppColors.goldDark
          ..strokeWidth = major ? 2.2 : 1.2,
      );
    }

    // الجهات مكتوبة
    _label(canvas, 'شمال', Offset(center.dx, center.dy - radius + 34));
    _label(canvas, 'شرق', Offset(center.dx + radius - 36, center.dy));
    _label(canvas, 'جنوب', Offset(center.dx, center.dy + radius - 34));
    _label(canvas, 'غرب', Offset(center.dx - radius + 36, center.dy));

    // سهم القبلة
    final qiblaAngle = (degrees - 90) * math.pi / 180;
    final tip = Offset(
      center.dx + (radius - 34) * math.cos(qiblaAngle),
      center.dy + (radius - 34) * math.sin(qiblaAngle),
    );
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = AppColors.clay
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round,
    );
    // رأس السهم
    for (final spread in [2.75, -2.75]) {
      final a = qiblaAngle + spread;
      canvas.drawLine(
        tip,
        Offset(tip.dx + 16 * math.cos(a), tip.dy + 16 * math.sin(a)),
        Paint()
          ..color = AppColors.clay
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }

    // علامة كعبة مرسومة عند طرف السهم: مكعب صغير بشريط ذهبي
    final kaabaCenter = Offset(
      center.dx + (radius - 56) * math.cos(qiblaAngle),
      center.dy + (radius - 56) * math.sin(qiblaAngle),
    );
    final kaabaRect = Rect.fromCenter(
      center: kaabaCenter,
      width: 26,
      height: 24,
    );
    canvas.drawRect(kaabaRect, Paint()..color = AppColors.ink);
    canvas.drawRect(
      Rect.fromLTWH(kaabaRect.left, kaabaRect.top + 5, 26, 5),
      Paint()..color = AppColors.gold,
    );

    // نجمة ثمانية في المركز
    _star(canvas, center, 15, AppColors.goldDark);
    canvas.drawCircle(center, 3, Paint()..color = AppColors.mosqueDark);
  }

  void _label(Canvas canvas, String text, Offset center) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: AppColors.goldDark,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  void _star(Canvas canvas, Offset center, double r, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final turn in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = turn + i * math.pi / 2 - math.pi / 2;
        final point = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) =>
      oldDelegate.degrees != degrees;
}

/// جرس تنبيه مرسوم، لأن قيم HamishIcon المعتمدة لا تحمل جرساً بعد.
class DrawnBell extends StatelessWidget {
  const DrawnBell({super.key, required this.active, this.size = 28});

  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BellPainter(active: active)),
    );
  }
}

class _BellPainter extends CustomPainter {
  const _BellPainter({required this.active});

  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final color = active ? AppColors.mosque : AppColors.goldDark;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2;
    final bell = Path()
      ..moveTo(cx, size.height * 0.10)
      ..quadraticBezierTo(
        cx + size.width * 0.30,
        size.height * 0.16,
        cx + size.width * 0.30,
        size.height * 0.52,
      )
      ..lineTo(cx + size.width * 0.38, size.height * 0.72)
      ..lineTo(cx - size.width * 0.38, size.height * 0.72)
      ..lineTo(cx - size.width * 0.30, size.height * 0.52)
      ..quadraticBezierTo(
        cx - size.width * 0.30,
        size.height * 0.16,
        cx,
        size.height * 0.10,
      );
    canvas.drawPath(bell, paint);
    canvas.drawCircle(
      Offset(cx, size.height * 0.84),
      size.width * 0.08,
      Paint()..color = color,
    );
    if (!active) {
      canvas.drawLine(
        Offset(size.width * 0.14, size.height * 0.90),
        Offset(size.width * 0.86, size.height * 0.10),
        Paint()
          ..color = AppColors.clay
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_BellPainter oldDelegate) => oldDelegate.active != active;
}
