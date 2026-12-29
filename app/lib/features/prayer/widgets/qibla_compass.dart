import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';

/// بوصلة قبلة متقدمة هادئة مستوحاة من مرجع Nusuk على Behance
/// (كسوة الكعبة السوداء بحزامها الذهبي المطرز وحركة سلسة
/// متصلة بلا قفز): قرص عميق كالكسوة، حزام ذهبي بمعينات
/// مطرزة حول الحافة، إبرة ذهبية منسابة إلى علامة كعبة عند
/// درجة القبلة، ونجمة ثمانية في المركز.
///
/// بحساس اتجاه ([headingDegrees]) يدور القرص عكس دوران
/// الهاتف بتنعيم زاوي على أقصر طريق، فيصعد سهم الكعبة إلى
/// مؤشر أعلى الشاشة كلما استقبل المستخدم القبلة، وعند
/// الاستقبال تحيط بالقرص هالة خضراء هادئة. بلا حساس يبقى
/// الشمال في الأعلى ثابتاً والإرشاد مكتوباً بجانبها بصدق،
/// فلا يعتمد المعنى على الرسم وحده أبداً.
class QiblaCompass extends StatefulWidget {
  const QiblaCompass({
    super.key,
    required this.degrees,
    this.directionName,
    this.headingDegrees,
    this.size = 300,
  });

  /// درجة القبلة من الشمال الحقيقي.
  final double degrees;

  /// اسم الجهة مكتوباً لقارئ الشاشة إن مرر.
  final String? directionName;

  /// اتجاه الهاتف الحي من الحساس إن وجد، وإلا null.
  final double? headingDegrees;
  final double size;

  @override
  State<QiblaCompass> createState() => _QiblaCompassState();
}

class _QiblaCompassState extends State<QiblaCompass>
    with TickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Ticker? _ticker;
  double? _displayHeading;
  double _glow = 0;

  bool get _aligned =>
      _displayHeading != null &&
      isFacingQibla(
        headingDegrees: _displayHeading!,
        qiblaDegrees: widget.degrees,
      );

  @override
  void initState() {
    super.initState();
    _displayHeading = widget.headingDegrees;
    _entrance.forward();
    _syncTicker();
  }

  @override
  void didUpdateWidget(QiblaCompass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.headingDegrees != null && _displayHeading == null) {
      _displayHeading = widget.headingDegrees;
    }
    _syncTicker();
  }

  /// نبضة تنعيم واحدة ما دام الحساس حياً: تقترب الإبرة من
  /// قراءة الحساس بخطوات صغيرة على أقصر طريق زاوي فتنساب
  /// ولا ترتجف، وتخفت الهالة وتشتد بسلاسة مع الاستقبال.
  void _syncTicker() {
    final bool needed = widget.headingDegrees != null;
    if (needed && _ticker == null) {
      _ticker = createTicker((_) {
        final double? target = widget.headingDegrees;
        final double? current = _displayHeading;
        if (target == null || current == null || !mounted) {
          return;
        }
        final double next = smoothHeading(current, target, factor: 0.14);
        final double glowTarget = _aligned ? 1 : 0;
        final double nextGlow = _glow + (glowTarget - _glow) * 0.08;
        if (shortestAngleDelta(current, next).abs() > 0.01 ||
            (nextGlow - _glow).abs() > 0.005) {
          setState(() {
            _displayHeading = next;
            _glow = nextGlow;
          });
        }
      })
        ..start();
    } else if (!needed && _ticker != null) {
      _ticker?.dispose();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool live = widget.headingDegrees != null;
    return Semantics(
      image: true,
      label: live
          ? 'بوصلة قبلة حية تدور مع هاتفك، اتجاه القبلة '
              '${widget.degrees.round()} درجة من الشمال'
              '${widget.directionName == null ? '' : ' نحو ${widget.directionName}'}'
              '${_aligned ? '، وأنت تستقبل القبلة الآن' : ''}'
          : 'بوصلة قبلة مرسومة ثابتة الشمال في أعلاها، '
              'اتجاه القبلة ${widget.degrees.round()} درجة من الشمال'
              '${widget.directionName == null ? '' : ' نحو ${widget.directionName}'}',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _entrance,
          builder: (context, child) {
            final double t = Curves.easeOutCubic.transform(_entrance.value);
            return Opacity(
              opacity: t,
              child: Transform.scale(
                scale: 0.94 + 0.06 * t,
                child: CustomPaint(
                  painter: _CompassPainter(
                    degrees: widget.degrees,
                    headingDegrees: _displayHeading,
                    entranceTurn: (1 - t) * -55,
                    glow: _glow,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// ألوان القرص الهادئة: عمق الكسوة وذهب حزامها وعاجي
/// علاماتها، ثابتة في الفاتح والليلي كي تبقى البوصلة قطعة
/// واحدة مألوفة، ولا لون مشع فيها.
abstract final class _Kiswa {
  static const Color disc = Color(0xFF18241D);
  static const Color discDeep = Color(0xFF0D1511);
  static const Color gold = Color(0xFFC9A24B);
  static const Color goldSoft = Color(0xFFE6C87E);
  static const Color ivory = Color(0xFFF5ECD7);
  static const Color aligned = Color(0xFF8FD0AC);
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter({
    required this.degrees,
    required this.headingDegrees,
    required this.entranceTurn,
    required this.glow,
  });

  final double degrees;
  final double? headingDegrees;
  final double entranceTurn;
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2 - 6;
    final double dialTurn = dialRotationDegrees(
          qiblaDegrees: degrees,
          headingDegrees: headingDegrees,
        ) +
        entranceTurn;

    // هالة الاستقبال الهادئة حول القرص.
    if (glow > 0.01) {
      canvas.drawCircle(
        center,
        radius + 3,
        Paint()
          ..color = _Kiswa.aligned.withValues(alpha: 0.35 * glow)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }

    // قرص الكسوة بتدرج عمق هادئ من المركز إلى الحافة.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: const [_Kiswa.disc, _Kiswa.discDeep],
          stops: const [0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // الحزام الذهبي المطرز حول الحافة بمعينات صغيرة.
    final double bandRadius = radius - 13;
    canvas.drawCircle(
      center,
      bandRadius,
      Paint()
        ..color = _Kiswa.gold.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 17,
    );
    canvas.drawCircle(
      center,
      radius - 4.5,
      Paint()
        ..color = _Kiswa.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      center,
      radius - 21.5,
      Paint()
        ..color = _Kiswa.gold.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (var i = 0; i < 36; i++) {
      final double angle = compassRadians(i * 10 + dialTurn);
      final Offset point = Offset(
        center.dx + bandRadius * math.cos(angle),
        center.dy + bandRadius * math.sin(angle),
      );
      _diamond(canvas, point, 3.4, _Kiswa.goldSoft.withValues(alpha: 0.8));
    }

    // علامات الدرجات كل 5، والرئيسية أطول وأوضح.
    for (var deg = 0; deg < 360; deg += 5) {
      final bool major = deg % 30 == 0;
      final double angle = compassRadians(deg + dialTurn);
      final double outer = radius - 27;
      final double inner = outer - (major ? 13 : 6);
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
          ..color = _Kiswa.ivory.withValues(alpha: major ? 0.85 : 0.32)
          ..strokeWidth = major ? 1.8 : 1,
      );
    }

    // الجهات مكتوبة تدور مع القرص ونصها مستقيم دائماً.
    const List<(double, String)> cardinals = [
      (0, 'شمال'),
      (90, 'شرق'),
      (180, 'جنوب'),
      (270, 'غرب'),
    ];
    for (final (double deg, String label) in cardinals) {
      final double angle = compassRadians(deg + dialTurn);
      final double at = radius - 52;
      _label(
        canvas,
        label,
        Offset(
          center.dx + at * math.cos(angle),
          center.dy + at * math.sin(angle),
        ),
        color: deg == 0 ? _Kiswa.goldSoft : _Kiswa.ivory,
        fontSize: deg == 0 ? 16 : 14,
      );
    }

    // إبرة القبلة الذهبية المنسابة إلى علامة الكعبة.
    final double qiblaAngle = compassRadians(degrees + dialTurn);
    final Offset tip = Offset(
      center.dx + (radius - 34) * math.cos(qiblaAngle),
      center.dy + (radius - 34) * math.sin(qiblaAngle),
    );
    final Offset tail = Offset(
      center.dx - (radius * 0.34) * math.cos(qiblaAngle),
      center.dy - (radius * 0.34) * math.sin(qiblaAngle),
    );
    final double side = qiblaAngle + math.pi / 2;
    final Path needle = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        center.dx + 7 * math.cos(side),
        center.dy + 7 * math.sin(side),
      )
      ..lineTo(tail.dx, tail.dy)
      ..lineTo(
        center.dx - 7 * math.cos(side),
        center.dy - 7 * math.sin(side),
      )
      ..close();
    canvas.drawPath(
      needle,
      Paint()..color = Color.lerp(_Kiswa.gold, _Kiswa.aligned, glow * 0.55)!,
    );

    // علامة الكعبة عند طرف الإبرة: مكعب كسوة بحزام ذهبي.
    final Offset kaabaCenter = Offset(
      center.dx + (radius - 34) * math.cos(qiblaAngle),
      center.dy + (radius - 34) * math.sin(qiblaAngle),
    );
    final Rect kaaba = Rect.fromCenter(
      center: kaabaCenter,
      width: 27,
      height: 25,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaaba, const Radius.circular(3)),
      Paint()..color = const Color(0xFF0A0A09),
    );
    canvas.drawRect(
      Rect.fromLTWH(kaaba.left, kaaba.top + 5, kaaba.width, 5),
      Paint()..color = _Kiswa.gold,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(kaaba, const Radius.circular(3)),
      Paint()
        ..color = _Kiswa.goldSoft.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // نجمة ثمانية في المركز ونقطة محور.
    _star(canvas, center, 16, _Kiswa.goldSoft.withValues(alpha: 0.9));
    canvas.drawCircle(center, 4, Paint()..color = _Kiswa.gold);
    canvas.drawCircle(center, 1.8, Paint()..color = _Kiswa.discDeep);

    // مؤشر وجه الهاتف الثابت في أعلى الشاشة بحساس حي فقط.
    if (headingDegrees != null) {
      final Path notch = Path()
        ..moveTo(center.dx - 9, 1)
        ..lineTo(center.dx + 9, 1)
        ..lineTo(center.dx, 15)
        ..close();
      canvas.drawPath(
        notch,
        Paint()..color = Color.lerp(_Kiswa.goldSoft, _Kiswa.aligned, glow)!,
      );
    }
  }

  void _diamond(Canvas canvas, Offset center, double r, Color color) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.62, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.62, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _label(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double fontSize,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: color,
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
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final double turn in [0.0, math.pi / 4]) {
      final Path path = Path();
      for (var i = 0; i < 4; i++) {
        final double angle = turn + i * math.pi / 2 - math.pi / 2;
        final Offset point = Offset(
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
      oldDelegate.degrees != degrees ||
      oldDelegate.headingDegrees != headingDegrees ||
      oldDelegate.entranceTurn != entranceTurn ||
      oldDelegate.glow != glow;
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
