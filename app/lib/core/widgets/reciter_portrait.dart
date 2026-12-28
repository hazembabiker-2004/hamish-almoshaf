import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// بورتريه قارئ مرسوم بالكامل بـ[CustomPainter] داخل قوس محراب.
///
/// وجه عام وقور بتنويعات ألوان وغطاء رأس يحددها [seed]، وليس وجهاً
/// مولّداً منسوباً إلى قارئ حقيقي. الصور الحقيقية المرخّصة تأتي في
/// الإصدار، ويوضح ذلك [ReciterPortraitNote] أينما عُرضت البورتريهات.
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
        fontSize: 12.5,
        height: 1.7,
        color: AppColors.ink.withValues(alpha: 0.62),
      ),
    );
  }
}

enum _Headwear { turban, cap, ghutra, coloredTurban }

class _Palette {
  const _Palette({
    required this.background,
    required this.arch,
    required this.skin,
    required this.skinShade,
    required this.garment,
    required this.trim,
    required this.headwear,
    required this.headColor,
    required this.beard,
    required this.glasses,
  });

  final Color background;
  final Color arch;
  final Color skin;
  final Color skinShade;
  final Color garment;
  final Color trim;
  final _Headwear headwear;
  final Color headColor;
  final Color beard;
  final bool glasses;
}

/// تنويعات النموذج المعتمد نفسها، بلا أي ملامح منسوبة لشخص بعينه.
const List<_Palette> _palettes = <_Palette>[
  _Palette(
    background: Color(0xFFEFE3C2),
    arch: Color(0xFF17573A),
    skin: Color(0xFF8A5A3B),
    skinShade: Color(0xFF74482C),
    garment: Color(0xFFFFFDF4),
    trim: Color(0xFFB08A3C),
    headwear: _Headwear.turban,
    headColor: Color(0xFFFFFDF4),
    beard: Color(0xFF2B2118),
    glasses: false,
  ),
  _Palette(
    background: Color(0xFFE7D9B8),
    arch: Color(0xFF7A5A1E),
    skin: Color(0xFF6E452A),
    skinShade: Color(0xFF5C3820),
    garment: Color(0xFF17573A),
    trim: Color(0xFFF0DFAE),
    headwear: _Headwear.cap,
    headColor: Color(0xFF0E3D28),
    beard: Color(0xFF1E1710),
    glasses: true,
  ),
  _Palette(
    background: Color(0xFFF3E8C8),
    arch: Color(0xFFA34A2A),
    skin: Color(0xFF9C6B45),
    skinShade: Color(0xFF845631),
    garment: Color(0xFFF7F0DF),
    trim: Color(0xFF17573A),
    headwear: _Headwear.coloredTurban,
    headColor: Color(0xFFB08A3C),
    beard: Color(0xFF3A2A1A),
    glasses: false,
  ),
  _Palette(
    background: Color(0xFFEFE3C2),
    arch: Color(0xFF0E3D28),
    skin: Color(0xFFC08A5E),
    skinShade: Color(0xFFA87448),
    garment: Color(0xFFFFFDF4),
    trim: Color(0xFF7A5A1E),
    headwear: _Headwear.ghutra,
    headColor: Color(0xFFFFFDF4),
    beard: Color(0xFF241A10),
    glasses: false,
  ),
  _Palette(
    background: Color(0xFFE7D9B8),
    arch: Color(0xFF17573A),
    skin: Color(0xFFB57F52),
    skinShade: Color(0xFF9A6A40),
    garment: Color(0xFF2B2118),
    trim: Color(0xFFB08A3C),
    headwear: _Headwear.cap,
    headColor: Color(0xFF7A5A1E),
    beard: Color(0xFF4A3826),
    glasses: true,
  ),
  _Palette(
    background: Color(0xFFF3E8C8),
    arch: Color(0xFF7A5A1E),
    skin: Color(0xFFA87448),
    skinShade: Color(0xFF8F5E36),
    garment: Color(0xFF0E3D28),
    trim: Color(0xFFF0DFAE),
    headwear: _Headwear.coloredTurban,
    headColor: Color(0xFFFFFDF4),
    beard: Color(0xFF2B2118),
    glasses: false,
  ),
];

/// يرسم في فضاء تصميم 200×250 كما في النموذج المعتمد، ويُقاس ليملأ
/// المساحة المعطاة مع قصّ الفائض (slice) حتى تبقى الصورة بارزة.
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
    _paintFace(canvas, p);
    _paintHeadwear(canvas, p);
    if (p.glasses) {
      _paintGlasses(canvas);
    }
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
      ..lineTo(inset, top + 68)
      ..cubicTo(inset, top + 24, 62, top + 6, 100, top)
      ..cubicTo(138, top + 6, 200 - inset, top + 24, 200 - inset, top + 68)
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
          colors: <Color>[
            Color.lerp(p.background, Colors.white, 0.35)!,
            p.background,
          ],
        ).createShader(bounds),
    );
    canvas.drawPath(_arch(28, 14), _fill(p.arch, 0.16));
    canvas.drawPath(_arch(40, 29), _stroke(p.arch, 2.5, 0.45));
    for (final Offset dot in const <Offset>[
      Offset(24, 42),
      Offset(176, 42),
      Offset(24, 120),
      Offset(176, 120),
    ]) {
      canvas.drawCircle(dot, 3, _fill(p.arch, 0.35));
    }
  }

  void _paintGarment(Canvas canvas, _Palette p) {
    final Path shoulders = Path()
      ..moveTo(16, 250)
      ..cubicTo(22, 204, 54, 186, 100, 186)
      ..cubicTo(146, 186, 178, 204, 184, 250)
      ..close();
    canvas.drawPath(shoulders, _fill(p.garment));
    final Path collar = Path()
      ..moveTo(80, 190)
      ..lineTo(100, 226)
      ..lineTo(120, 190)
      ..lineTo(109, 186)
      ..lineTo(100, 208)
      ..lineTo(91, 186)
      ..close();
    canvas.drawPath(collar, _fill(p.trim));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(87, 152, 26, 38),
        const Radius.circular(9),
      ),
      _fill(p.skinShade),
    );
  }

  void _paintFace(Canvas canvas, _Palette p) {
    canvas.drawCircle(const Offset(57, 116), 9, _fill(p.skin));
    canvas.drawCircle(const Offset(143, 116), 9, _fill(p.skin));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(100, 110), width: 86, height: 108),
      _fill(p.skin),
    );
    final Path beard = Path()
      ..moveTo(59, 104)
      ..cubicTo(56, 156, 74, 192, 100, 194)
      ..cubicTo(126, 192, 144, 156, 141, 104)
      ..cubicTo(134, 142, 121, 156, 100, 156)
      ..cubicTo(79, 156, 66, 142, 59, 104)
      ..close();
    canvas.drawPath(beard, _fill(p.beard));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(100, 150), width: 34, height: 20),
      _fill(p.skin),
    );
    final Path moustache = Path()
      ..moveTo(86, 143)
      ..cubicTo(93, 138, 107, 138, 114, 143)
      ..cubicTo(108, 150, 92, 150, 86, 143)
      ..close();
    canvas.drawPath(moustache, _fill(p.beard));
    final Path mouth = Path()
      ..moveTo(90, 154)
      ..cubicTo(96, 158, 104, 158, 110, 154);
    canvas.drawPath(mouth, _stroke(const Color(0xFF7C4A2D), 3));
    final Path nose = Path()
      ..moveTo(100, 116)
      ..lineTo(96, 134)
      ..cubicTo(99, 138, 104, 138, 106, 135);
    canvas.drawPath(nose, _stroke(p.skinShade, 3));
    final Path browStart = Path()
      ..moveTo(70, 100)
      ..cubicTo(77, 95, 88, 95, 94, 100);
    final Path browEnd = Path()
      ..moveTo(106, 100)
      ..cubicTo(112, 95, 123, 95, 130, 100);
    canvas.drawPath(browStart, _stroke(p.beard, 4.5));
    canvas.drawPath(browEnd, _stroke(p.beard, 4.5));
    // عينان هادئتان بخطين قصيرين؛ ملامح عامة لا تشبه شخصاً بعينه.
    final Path eyeStart = Path()
      ..moveTo(76, 111)
      ..cubicTo(80, 114, 86, 114, 90, 111);
    final Path eyeEnd = Path()
      ..moveTo(110, 111)
      ..cubicTo(114, 114, 120, 114, 124, 111);
    canvas.drawPath(eyeStart, _stroke(p.beard, 3.2));
    canvas.drawPath(eyeEnd, _stroke(p.beard, 3.2));
  }

  void _paintHeadwear(Canvas canvas, _Palette p) {
    switch (p.headwear) {
      case _Headwear.turban:
      case _Headwear.coloredTurban:
        final Path wrap = Path()
          ..moveTo(50, 96)
          ..cubicTo(46, 50, 70, 28, 100, 28)
          ..cubicTo(130, 28, 154, 50, 150, 96)
          ..cubicTo(132, 76, 68, 76, 50, 96)
          ..close();
        canvas.drawPath(wrap, _fill(p.headColor));
        canvas.drawPath(wrap, _stroke(const Color(0xFFD9C9A3), 2.5));
        final Path fold1 = Path()
          ..moveTo(56, 78)
          ..cubicTo(76, 60, 124, 60, 144, 78);
        final Path fold2 = Path()
          ..moveTo(64, 58)
          ..cubicTo(82, 44, 118, 44, 136, 58);
        canvas.drawPath(fold1, _stroke(const Color(0xFFD9C9A3), 3));
        canvas.drawPath(fold2, _stroke(const Color(0xFFD9C9A3), 3));
        if (p.headwear == _Headwear.coloredTurban) {
          _paintStarEmblem(canvas, const Offset(100, 52), 11);
        } else {
          final Path tail = Path()
            ..moveTo(146, 92)
            ..lineTo(158, 150)
            ..lineTo(142, 154)
            ..lineTo(136, 100)
            ..close();
          canvas.drawPath(tail, _fill(p.headColor));
          canvas.drawPath(tail, _stroke(const Color(0xFFD9C9A3), 2.5));
        }
      case _Headwear.cap:
        final Path dome = Path()
          ..moveTo(57, 90)
          ..cubicTo(59, 52, 77, 38, 100, 38)
          ..cubicTo(123, 38, 141, 52, 143, 90)
          ..cubicTo(121, 77, 79, 77, 57, 90)
          ..close();
        canvas.drawPath(dome, _fill(p.headColor));
        final Path band = Path()
          ..moveTo(57, 90)
          ..cubicTo(79, 77, 121, 77, 143, 90)
          ..lineTo(143, 99)
          ..cubicTo(121, 86, 79, 86, 57, 99)
          ..close();
        canvas.drawPath(band, _fill(p.trim));
        for (final Offset dot in const <Offset>[
          Offset(78, 62),
          Offset(100, 54),
          Offset(122, 62),
          Offset(89, 72),
          Offset(111, 72),
        ]) {
          canvas.drawCircle(dot, 3, _fill(p.trim, 0.85));
        }
      case _Headwear.ghutra:
        final Path drape = Path()
          ..moveTo(46, 158)
          ..cubicTo(42, 72, 64, 32, 100, 32)
          ..cubicTo(136, 32, 158, 72, 154, 158)
          ..lineTo(134, 158)
          ..cubicTo(139, 98, 128, 68, 100, 66)
          ..cubicTo(72, 68, 61, 98, 66, 158)
          ..close();
        canvas.drawPath(drape, _fill(p.headColor));
        canvas.drawPath(drape, _stroke(const Color(0xFFD9C9A3), 2.5));
        final Path agal1 = Path()
          ..moveTo(62, 58)
          ..cubicTo(80, 42, 120, 42, 138, 58);
        final Path agal2 = Path()
          ..moveTo(66, 68)
          ..cubicTo(82, 54, 118, 54, 134, 68);
        canvas.drawPath(agal1, _stroke(const Color(0xFF2B2118), 6));
        canvas.drawPath(agal2, _stroke(const Color(0xFF2B2118), 5));
    }
  }

  void _paintStarEmblem(Canvas canvas, Offset center, double half) {
    for (final double angle in const <double>[0, math.pi / 4]) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: half * 2, height: half * 2),
        _stroke(const Color(0xFF7A5A1E), 3),
      );
      canvas.restore();
    }
    canvas.drawCircle(center, 4, _fill(const Color(0xFF17573A)));
  }

  void _paintGlasses(Canvas canvas) {
    final Paint frame = _stroke(const Color(0xFF2B2118), 3);
    canvas.drawCircle(const Offset(82, 112), 13, frame);
    canvas.drawCircle(const Offset(118, 112), 13, frame);
    canvas.drawLine(const Offset(95, 112), const Offset(105, 112), frame);
  }

  @override
  bool shouldRepaint(_ReciterPortraitPainter oldDelegate) =>
      oldDelegate.seed != seed;
}
