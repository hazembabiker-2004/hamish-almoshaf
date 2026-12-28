import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// أيقونات «هامش المصحف» الإسلامية الرسمية، مرسومة أصلية موحدة
/// الأسلوب والسماكة والزوايا من مفردات: قوس المحراب، النجمة
/// الثمانية، المصحف على كرسي، القارئ في محراب، السبحة، المئذنة
/// والقبة، الفانوس، الكعبة، وبوصلة القبلة. بلا إيموجي وبلا حزم
/// أيقونات منسوخة، ورموز التحكم داخل الروح نفسها.
enum HamishIcon {
  today,
  mushaf,
  reciter,
  tasbih,
  minaret,
  settings,
  star,
  lantern,
  kaaba,
  compass,
  bookmark,
  search,
  play,
  pause,
  download,
  check,
  chevron,
}

/// يعرض أيقونة من [HamishIcon] بحجم ولون موحدين.
///
/// [chevron] يشير لليسار، وهو اتجاه «التالي/افتح» في واجهة عربية RTL؛
/// و[flipHorizontal] يقلبه لليمين لاتجاه «السابق/رجوع».
class HamishIconView extends StatelessWidget {
  const HamishIconView({
    required this.icon,
    super.key,
    this.size = 24,
    this.color,
    this.flipHorizontal = false,
  });

  final HamishIcon icon;
  final double size;
  final Color? color;
  final bool flipHorizontal;

  @override
  Widget build(BuildContext context) {
    // الأيقونات أكبر بالحجم المريح لكل الأعمار: الحجم المطلوب
    // يكبر ربعاً وبحد أدنى 26، فلا أيقونة صغيرة في أي موضع.
    final double effective = size * 1.25 < 26 ? 26 : size * 1.25;
    final Widget iconPaint = CustomPaint(
      size: Size.square(effective),
      painter:
          _HamishIconPainter(icon: icon, color: color ?? AppColors.mosqueDark),
    );
    return ExcludeSemantics(
      child: flipHorizontal
          ? Transform.scale(scaleX: -1, child: iconPaint)
          : iconPaint,
    );
  }
}

class _HamishIconPainter extends CustomPainter {
  const _HamishIconPainter({required this.icon, required this.color});

  final HamishIcon icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // كل الأيقونات مرسومة على شبكة 24×24 ثم تقاس إلى الحجم المطلوب.
    final double s = size.shortestSide / 24;
    canvas.scale(s);
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint thin = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Paint fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (icon) {
      case HamishIcon.today:
        _today(canvas, stroke, fill);
      case HamishIcon.mushaf:
        _mushaf(canvas, stroke, thin);
      case HamishIcon.reciter:
        _reciter(canvas, stroke, thin, fill);
      case HamishIcon.tasbih:
        _tasbih(canvas, stroke, fill);
      case HamishIcon.minaret:
        _minaret(canvas, stroke, thin, fill);
      case HamishIcon.settings:
        _settings(canvas, stroke, fill);
      case HamishIcon.star:
        _star8(canvas, stroke, const Offset(12, 12), 8.6);
        canvas.drawCircle(const Offset(12, 12), 1.6, fill);
      case HamishIcon.lantern:
        _lantern(canvas, stroke, thin, fill);
      case HamishIcon.kaaba:
        _kaaba(canvas, stroke, thin);
      case HamishIcon.compass:
        _compass(canvas, stroke, thin, fill);
      case HamishIcon.bookmark:
        _bookmark(canvas, stroke, fill);
      case HamishIcon.search:
        canvas.drawCircle(const Offset(10.5, 10.5), 6.2, stroke);
        canvas.drawLine(const Offset(15.2, 15.2), const Offset(20, 20), stroke);
        _star8(canvas, thin, const Offset(10.5, 10.5), 2.9);
      case HamishIcon.play:
        final Path tri = Path()
          ..moveTo(9.2, 6.4)
          ..lineTo(17.6, 12)
          ..lineTo(9.2, 17.6)
          ..close();
        canvas.drawPath(tri, fill);
      case HamishIcon.pause:
        canvas.drawLine(const Offset(9, 6.4), const Offset(9, 17.6), stroke);
        canvas.drawLine(
          const Offset(15, 6.4),
          const Offset(15, 17.6),
          stroke,
        );
      case HamishIcon.download:
        canvas.drawLine(const Offset(12, 4), const Offset(12, 14.6), stroke);
        final Path head = Path()
          ..moveTo(7.4, 10.4)
          ..lineTo(12, 15.2)
          ..lineTo(16.6, 10.4);
        canvas.drawPath(head, stroke);
        final Path tray = Path()
          ..moveTo(4.6, 16.8)
          ..lineTo(4.6, 19.4)
          ..quadraticBezierTo(4.6, 20.4, 5.8, 20.4)
          ..lineTo(18.2, 20.4)
          ..quadraticBezierTo(19.4, 20.4, 19.4, 19.4)
          ..lineTo(19.4, 16.8);
        canvas.drawPath(tray, stroke);
      case HamishIcon.check:
        _star8(canvas, thin, const Offset(12, 12), 9);
        final Path tick = Path()
          ..moveTo(8.2, 12.4)
          ..lineTo(11, 15.2)
          ..lineTo(16, 9.4);
        canvas.drawPath(tick, stroke);
      case HamishIcon.chevron:
        final Path chev = Path()
          ..moveTo(14.6, 5.6)
          ..lineTo(8.6, 12)
          ..lineTo(14.6, 18.4);
        canvas.drawPath(chev, stroke);
    }
  }

  /// قوس محراب مدبب: قاعدة عند [bottom] وقمة عند [top].
  Path _arch(double left, double right, double top, double bottom) {
    final double cx = (left + right) / 2;
    final double shoulder = top + (bottom - top) * 0.34;
    return Path()
      ..moveTo(left, bottom)
      ..lineTo(left, shoulder)
      ..quadraticBezierTo(left, top + 1.2, cx, top)
      ..quadraticBezierTo(right, top + 1.2, right, shoulder)
      ..lineTo(right, bottom);
  }

  /// نجمة ثمانية: مربعان أحدهما مدور 45 درجة.
  void _star8(Canvas canvas, Paint paint, Offset center, double radius) {
    for (int k = 0; k < 2; k++) {
      final Path square = Path();
      for (int i = 0; i < 4; i++) {
        final double a = (k * 45 + i * 90 - 90) * math.pi / 180;
        final Offset p = Offset(
          center.dx + radius * math.cos(a),
          center.dy + radius * math.sin(a),
        );
        if (i == 0) {
          square.moveTo(p.dx, p.dy);
        } else {
          square.lineTo(p.dx, p.dy);
        }
      }
      square.close();
      canvas.drawPath(square, paint);
    }
  }

  void _today(Canvas canvas, Paint stroke, Paint fill) {
    canvas.drawPath(_arch(4.6, 19.4, 3.2, 20.6), stroke);
    canvas.drawLine(const Offset(3.2, 20.6), const Offset(20.8, 20.6), stroke);
    _star8(canvas, stroke, const Offset(12, 12.6), 4.4);
    canvas.drawCircle(const Offset(12, 12.6), 1.3, fill);
  }

  void _mushaf(Canvas canvas, Paint stroke, Paint thin) {
    // صفحتا مصحف مفتوح.
    final Path pages = Path()
      ..moveTo(12, 6.2)
      ..quadraticBezierTo(8.6, 4.6, 4.8, 5.2)
      ..lineTo(4.8, 14.6)
      ..quadraticBezierTo(8.6, 14, 12, 15.6)
      ..quadraticBezierTo(15.4, 14, 19.2, 14.6)
      ..lineTo(19.2, 5.2)
      ..quadraticBezierTo(15.4, 4.6, 12, 6.2);
    canvas.drawPath(pages, stroke);
    canvas.drawLine(const Offset(12, 6.2), const Offset(12, 15.6), thin);
    canvas.drawLine(const Offset(7, 8.4), const Offset(10.2, 9.2), thin);
    canvas.drawLine(const Offset(7, 11.2), const Offset(10.2, 12), thin);
    canvas.drawLine(const Offset(13.8, 9.2), const Offset(17, 8.4), thin);
    canvas.drawLine(const Offset(13.8, 12), const Offset(17, 11.2), thin);
    // كرسي المصحف المتقاطع.
    canvas.drawLine(const Offset(6.4, 16.2), const Offset(17.6, 20.8), stroke);
    canvas.drawLine(const Offset(17.6, 16.2), const Offset(6.4, 20.8), stroke);
  }

  void _reciter(Canvas canvas, Paint stroke, Paint thin, Paint fill) {
    canvas.drawPath(_arch(3.8, 20.2, 2.8, 21), stroke);
    canvas.drawLine(const Offset(2.8, 21), const Offset(21.2, 21), stroke);
    // رأس القارئ وكتفاه.
    canvas.drawCircle(const Offset(12, 9.4), 2.9, stroke);
    final Path shoulders = Path()
      ..moveTo(7.2, 17.4)
      ..quadraticBezierTo(7.6, 13.6, 12, 13.4)
      ..quadraticBezierTo(16.4, 13.6, 16.8, 17.4);
    canvas.drawPath(shoulders, stroke);
    // مصحف صغير بين يديه.
    final Path book = Path()
      ..moveTo(12, 16.6)
      ..quadraticBezierTo(10.2, 15.8, 8.4, 16.1)
      ..lineTo(8.4, 19.4)
      ..quadraticBezierTo(10.2, 19.1, 12, 19.9)
      ..quadraticBezierTo(13.8, 19.1, 15.6, 19.4)
      ..lineTo(15.6, 16.1)
      ..quadraticBezierTo(13.8, 15.8, 12, 16.6);
    canvas.drawPath(book, thin);
    canvas.drawCircle(const Offset(12, 5.6), 0.9, fill);
  }

  void _tasbih(Canvas canvas, Paint stroke, Paint fill) {
    const Offset center = Offset(12, 10.6);
    const double ring = 6.9;
    for (int i = 0; i < 12; i++) {
      final double a = i * 30 * math.pi / 180 - math.pi / 2;
      final Offset bead = Offset(
        center.dx + ring * math.cos(a),
        center.dy + ring * math.sin(a),
      );
      canvas.drawCircle(bead, 1.55, fill);
    }
    // حبة الإمام والشرابة أسفل السبحة.
    canvas.drawCircle(const Offset(12, 19.4), 1.7, fill);
    canvas.drawLine(const Offset(12, 17.6), const Offset(12, 18.2), stroke);
    canvas.drawLine(const Offset(10.6, 21), const Offset(12, 20.6), stroke);
    canvas.drawLine(const Offset(13.4, 21), const Offset(12, 20.6), stroke);
  }

  void _minaret(Canvas canvas, Paint stroke, Paint thin, Paint fill) {
    // قبة وقاعدتها.
    final Path dome = Path()
      ..moveTo(3.6, 15.4)
      ..quadraticBezierTo(3.8, 9.8, 8.6, 7.6)
      ..quadraticBezierTo(13.4, 9.8, 13.6, 15.4);
    canvas.drawPath(dome, stroke);
    canvas.drawLine(const Offset(8.6, 7.6), const Offset(8.6, 5.4), stroke);
    canvas.drawCircle(const Offset(8.6, 4.4), 1.1, fill);
    canvas.drawLine(const Offset(2.8, 15.4), const Offset(14.4, 15.4), stroke);
    canvas.drawLine(const Offset(3.6, 20.6), const Offset(3.6, 15.4), stroke);
    canvas.drawLine(const Offset(13.6, 20.6), const Offset(13.6, 15.4), stroke);
    canvas.drawPath(_arch(6.6, 10.6, 16.6, 20.6), thin);
    // مئذنة بشرفة وقمة مدببة.
    canvas.drawLine(const Offset(17.2, 20.6), const Offset(17.2, 10.8), stroke);
    canvas.drawLine(const Offset(20.4, 20.6), const Offset(20.4, 10.8), stroke);
    canvas.drawLine(const Offset(16.2, 10.8), const Offset(21.4, 10.8), stroke);
    final Path cap = Path()
      ..moveTo(17, 10.8)
      ..quadraticBezierTo(17.4, 6.6, 18.8, 4.4)
      ..quadraticBezierTo(20.2, 6.6, 20.6, 10.8);
    canvas.drawPath(cap, stroke);
    canvas.drawLine(const Offset(18.8, 4.4), const Offset(18.8, 3), stroke);
    canvas.drawLine(const Offset(17.2, 14.6), const Offset(20.4, 14.6), thin);
    canvas.drawLine(const Offset(2.4, 20.6), const Offset(21.6, 20.6), stroke);
  }

  void _settings(Canvas canvas, Paint stroke, Paint fill) {
    _star8(canvas, stroke, const Offset(12, 12), 8.8);
    canvas.drawCircle(const Offset(12, 12), 3.4, stroke);
    canvas.drawCircle(const Offset(12, 12), 1.2, fill);
  }

  void _lantern(Canvas canvas, Paint stroke, Paint thin, Paint fill) {
    canvas.drawCircle(const Offset(12, 3.6), 1.7, stroke);
    canvas.drawLine(const Offset(12, 5.3), const Offset(12, 6.6), stroke);
    final Path body = Path()
      ..moveTo(8.2, 6.6)
      ..lineTo(15.8, 6.6)
      ..lineTo(17.6, 10)
      ..lineTo(16.4, 17.4)
      ..lineTo(7.6, 17.4)
      ..lineTo(6.4, 10)
      ..close();
    canvas.drawPath(body, stroke);
    canvas.drawLine(const Offset(6.4, 10), const Offset(17.6, 10), thin);
    canvas.drawLine(const Offset(12, 10), const Offset(12, 17.4), thin);
    canvas.drawLine(const Offset(8.8, 10), const Offset(9.4, 17.4), thin);
    canvas.drawLine(const Offset(15.2, 10), const Offset(14.6, 17.4), thin);
    canvas.drawCircle(const Offset(12, 13.6), 1.5, fill);
    canvas.drawLine(const Offset(9, 19.6), const Offset(15, 19.6), stroke);
    canvas.drawLine(const Offset(10.4, 17.4), const Offset(10.8, 19.6), stroke);
    canvas.drawLine(const Offset(13.6, 17.4), const Offset(13.2, 19.6), stroke);
  }

  void _kaaba(Canvas canvas, Paint stroke, Paint thin) {
    // مكعب الكعبة بمنظور وقور وحزامها.
    final Path top = Path()
      ..moveTo(12, 3.6)
      ..lineTo(20, 7.4)
      ..lineTo(12, 11.2)
      ..lineTo(4, 7.4)
      ..close();
    canvas.drawPath(top, stroke);
    canvas.drawLine(const Offset(4, 7.4), const Offset(4, 16.6), stroke);
    canvas.drawLine(const Offset(20, 7.4), const Offset(20, 16.6), stroke);
    canvas.drawLine(const Offset(12, 11.2), const Offset(12, 20.4), stroke);
    canvas.drawLine(const Offset(4, 16.6), const Offset(12, 20.4), stroke);
    canvas.drawLine(const Offset(20, 16.6), const Offset(12, 20.4), stroke);
    // الحزام المذهب على الوجهين.
    canvas.drawLine(const Offset(4, 10.6), const Offset(12, 14.4), thin);
    canvas.drawLine(const Offset(12, 14.4), const Offset(20, 10.6), thin);
    canvas.drawLine(const Offset(4, 12.6), const Offset(12, 16.4), thin);
    canvas.drawLine(const Offset(12, 16.4), const Offset(20, 12.6), thin);
    // باب الكعبة.
    canvas.drawLine(const Offset(15.4, 13.6), const Offset(15.4, 18), thin);
    canvas.drawLine(const Offset(18, 12.4), const Offset(18, 16.8), thin);
  }

  void _compass(Canvas canvas, Paint stroke, Paint thin, Paint fill) {
    canvas.drawCircle(const Offset(12, 12), 9, stroke);
    for (int i = 0; i < 8; i++) {
      final double a = i * 45 * math.pi / 180;
      final double inner = i.isEven ? 6.9 : 7.7;
      canvas.drawLine(
        Offset(12 + inner * math.cos(a), 12 + inner * math.sin(a)),
        Offset(12 + 8.4 * math.cos(a), 12 + 8.4 * math.sin(a)),
        thin,
      );
    }
    // إبرة القبلة: معين مدبب نحو الأعلى يميناً قليلاً.
    final Path needle = Path()
      ..moveTo(15.6, 8.4)
      ..lineTo(13.4, 13.4)
      ..lineTo(8.4, 15.6)
      ..lineTo(10.6, 10.6)
      ..close();
    canvas.drawPath(needle, stroke);
    canvas.drawCircle(const Offset(12, 12), 1.3, fill);
  }

  void _bookmark(Canvas canvas, Paint stroke, Paint fill) {
    final Path ribbon = Path()
      ..moveTo(7, 3.6)
      ..lineTo(17, 3.6)
      ..lineTo(17, 20.4)
      ..lineTo(12, 16.6)
      ..lineTo(7, 20.4)
      ..close();
    canvas.drawPath(ribbon, stroke);
    _star8(canvas, stroke, const Offset(12, 9.4), 3.1);
    canvas.drawCircle(const Offset(12, 9.4), 0.9, fill);
  }

  @override
  bool shouldRepaint(_HamishIconPainter oldDelegate) {
    return oldDelegate.icon != icon || oldDelegate.color != color;
  }
}
