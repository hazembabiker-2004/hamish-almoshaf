import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// بورتريه شيخ بلا صورة: ظل وقور هادئ داخل قوس محراب،
/// مرسوم بالكامل بـ[CustomPainter] بلا ملامح وجه وبلا ادعاء
/// شبه بشخص بعينه. تنويعة اللون وغطاء الرأس من [seed] وحده،
/// فيثبت شكل الشيخ في كل موضع ولا يتغير بين الشاشات.
/// الصورة الحقيقية المرخصة وحدها تسبقه حيث وجدت.
class ReciterPortrait extends StatelessWidget {
  const ReciterPortrait({super.key, this.seed = 0, this.semanticLabel});

  /// يختار تنويعة الألوان وغطاء الرأس؛ القيم المتتالية تعطي تنويعات مختلفة.
  final int seed;

  /// وصف لقارئ الشاشة، مثل «بورتريه مرسوم للشيخ …».
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: semanticLabel ?? 'بورتريه قارئ مرسوم',
      child: CustomPaint(
        painter: _ReciterPortraitPainter(seed),
        size: Size.infinite,
      ),
    );
  }
}

/// تنبيه صغير يرافق البورتريهات المرسومة بصدق.
class ReciterPortraitNote extends StatelessWidget {
  const ReciterPortraitNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'البورتريهات مرسومة في هذا النموذج، والصور الحقيقية المرخّصة في الإصدار.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 14,
        height: 1.7,
        color: AppColors.ink.withValues(alpha: 0.72),
      ),
    );
  }
}

enum _Headwear { turban, cap, ghutra }

class _Palette {
  const _Palette({
    required this.top,
    required this.bottom,
    required this.arch,
    required this.silhouette,
    required this.garment,
    required this.trim,
    required this.headwear,
  });

  /// تدرج الخلفية من الأعلى إلى الأسفل، ألوان ورقية هادئة.
  final Color top;
  final Color bottom;

  /// لون قوس المحراب وزخرفته الخفيفة.
  final Color arch;

  /// لون الظل: رأس وغطاء بلون عميق واحد بلا تفاصيل.
  final Color silhouette;

  /// لون الثوب أسفل الظل.
  final Color garment;

  /// خيط ذهبي رفيع على الياقة وحافة الغطاء.
  final Color trim;
  final _Headwear headwear;
}

/// تنويعات هادئة من هوية التطبيق: مسجد وذهب ورمل وطين،
/// بلا ألوان صارخة وبلا ملامح منسوبة لشخص بعينه.
const List<_Palette> _palettes = <_Palette>[
  _Palette(
    top: Color(0xFFF6EDD4),
    bottom: Color(0xFFEAD9AE),
    arch: Color(0xFF17573A),
    silhouette: Color(0xFF14452F),
    garment: Color(0xFF1E5C3F),
    trim: Color(0xFFB08A3C),
    headwear: _Headwear.turban,
  ),
  _Palette(
    top: Color(0xFFF3E8C8),
    bottom: Color(0xFFE2CFA0),
    arch: Color(0xFF7A5A1E),
    silhouette: Color(0xFF4A3826),
    garment: Color(0xFF5C4630),
    trim: Color(0xFFD9B96A),
    headwear: _Headwear.cap,
  ),
  _Palette(
    top: Color(0xFFEAF0E2),
    bottom: Color(0xFFD3DFC4),
    arch: Color(0xFF2E5E46),
    silhouette: Color(0xFF0E3D28),
    garment: Color(0xFF17573A),
    trim: Color(0xFFC9A24B),
    headwear: _Headwear.ghutra,
  ),
  _Palette(
    top: Color(0xFFF7E9D2),
    bottom: Color(0xFFEBD3AC),
    arch: Color(0xFFA34A2A),
    silhouette: Color(0xFF5E3520),
    garment: Color(0xFF7A4A2E),
    trim: Color(0xFFE0BE78),
    headwear: _Headwear.turban,
  ),
  _Palette(
    top: Color(0xFFEDE6D6),
    bottom: Color(0xFFDCCBA6),
    arch: Color(0xFF3E4A3A),
    silhouette: Color(0xFF2B332A),
    garment: Color(0xFF3E4A3A),
    trim: Color(0xFFB08A3C),
    headwear: _Headwear.cap,
  ),
  _Palette(
    top: Color(0xFFF6EDD4),
    bottom: Color(0xFFE7D9B8),
    arch: Color(0xFF17573A),
    silhouette: Color(0xFF6B4A2A),
    garment: Color(0xFF8A6136),
    trim: Color(0xFFF0DFAE),
    headwear: _Headwear.ghutra,
  ),
];

/// يرسم في فضاء تصميم 200×250 ويُقاس ليملأ المساحة المعطاة
/// مع قص الفائض، فيبقى الظل بارزاً في الدائرة الصغيرة
/// والكبيرة على السواء.
class _ReciterPortraitPainter extends CustomPainter {
  const _ReciterPortraitPainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final _Palette p = _palettes[seed.abs() % _palettes.length];
    final double scale = math.max(size.width / 200, size.height / 250);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - 200 * scale) / 2,
      (size.height - 250 * scale) / 2,
    );
    canvas.scale(scale);

    _paintBackdrop(canvas, p);
    _paintGarment(canvas, p);
    _paintSilhouette(canvas, p);
    canvas.restore();
  }

  Paint _fill(Color color, [double alpha = 1]) =>
      Paint()..color = color.withValues(alpha: alpha);

  Paint _stroke(Color color, double width, [double alpha = 1]) => Paint()
    ..color = color.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Path _arch(double inset, double top) {
    return Path()
      ..moveTo(inset, 250)
      ..lineTo(inset, top + 72)
      ..cubicTo(inset, top + 26, 60, top + 6, 100, top)
      ..cubicTo(140, top + 6, 200 - inset, top + 26, 200 - inset, top + 72)
      ..lineTo(200 - inset, 250)
      ..close();
  }

  void _paintBackdrop(Canvas canvas, _Palette p) {
    const Rect bounds = Rect.fromLTWH(0, 0, 200, 250);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[p.top, p.bottom],
        ).createShader(bounds),
    );
    // هالة ضوء ناعمة خلف الرأس، وقوسا محراب رفيعان.
    canvas.drawCircle(
      const Offset(100, 104),
      66,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromCircle(center: const Offset(100, 104), radius: 66),
        ),
    );
    canvas.drawPath(_arch(24, 12), _fill(p.arch, 0.10));
    canvas.drawPath(_arch(24, 12), _stroke(p.arch, 2, 0.38));
    canvas.drawPath(_arch(36, 26), _stroke(p.arch, 1.4, 0.30));
    // نجمة ثمانية صغيرة في قمة القوس، زخرفة واحدة هادئة.
    _paintStar(canvas, const Offset(100, 34), 8, p.trim, 0.75);
  }

  void _paintStar(
    Canvas canvas,
    Offset center,
    double half,
    Color color,
    double alpha,
  ) {
    for (final double angle in const <double>[0, math.pi / 4]) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: half * 1.5,
          height: half * 1.5,
        ),
        _stroke(color, 1.8, alpha),
      );
      canvas.restore();
    }
    canvas.drawCircle(center, 2.2, _fill(color, alpha));
  }

  void _paintGarment(Canvas canvas, _Palette p) {
    final Path shoulders = Path()
      ..moveTo(8, 250)
      ..cubicTo(14, 198, 50, 176, 100, 176)
      ..cubicTo(150, 176, 186, 198, 192, 250)
      ..close();
    canvas.drawPath(shoulders, _fill(p.garment));
    // ياقة بخيط ذهبي رفيع، بلا تفاصيل زائدة.
    final Path collar = Path()
      ..moveTo(76, 180)
      ..cubicTo(87, 200, 94, 210, 100, 216)
      ..cubicTo(106, 210, 113, 200, 124, 180);
    canvas.drawPath(collar, _stroke(p.trim, 3, 0.9));
  }

  /// رأس وغطاؤه ظلاً واحداً وقوراً: بلا عينين ولا ملامح،
  /// فلا يدعي شبهاً بأحد ويبقى هادئاً في أصغر دائرة.
  void _paintSilhouette(Canvas canvas, _Palette p) {
    // الرقبة والرأس.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(87, 146, 26, 42),
        const Radius.circular(9),
      ),
      _fill(p.silhouette),
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(100, 110), width: 82, height: 100),
      _fill(p.silhouette),
    );
    switch (p.headwear) {
      case _Headwear.turban:
        final Path wrap = Path()
          ..moveTo(47, 102)
          ..cubicTo(41, 50, 68, 26, 100, 26)
          ..cubicTo(132, 26, 159, 50, 153, 102)
          ..cubicTo(133, 80, 67, 80, 47, 102)
          ..close();
        canvas.drawPath(wrap, _fill(p.silhouette));
        final Path fold = Path()
          ..moveTo(54, 84)
          ..cubicTo(76, 60, 124, 60, 146, 84);
        canvas.drawPath(fold, _stroke(p.trim, 2.6, 0.55));
        final Path tail = Path()
          ..moveTo(149, 98)
          ..lineTo(159, 154)
          ..lineTo(142, 158)
          ..lineTo(139, 104)
          ..close();
        canvas.drawPath(tail, _fill(p.silhouette));
      case _Headwear.cap:
        final Path dome = Path()
          ..moveTo(55, 94)
          ..cubicTo(57, 52, 76, 36, 100, 36)
          ..cubicTo(124, 36, 143, 52, 145, 94)
          ..cubicTo(122, 79, 78, 79, 55, 94)
          ..close();
        canvas.drawPath(dome, _fill(p.silhouette));
        final Path band = Path()
          ..moveTo(55, 94)
          ..cubicTo(78, 79, 122, 79, 145, 94);
        canvas.drawPath(band, _stroke(p.trim, 3, 0.7));
      case _Headwear.ghutra:
        final Path drape = Path()
          ..moveTo(43, 166)
          ..cubicTo(39, 72, 64, 28, 100, 28)
          ..cubicTo(136, 28, 161, 72, 157, 166)
          ..lineTo(135, 166)
          ..cubicTo(140, 100, 129, 66, 100, 64)
          ..cubicTo(71, 66, 60, 100, 65, 166)
          ..close();
        canvas.drawPath(drape, _fill(p.silhouette));
        final Path agal = Path()
          ..moveTo(64, 58)
          ..cubicTo(82, 42, 118, 42, 136, 58);
        canvas.drawPath(agal, _stroke(p.trim, 3.4, 0.65));
    }
  }

  @override
  bool shouldRepaint(_ReciterPortraitPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
