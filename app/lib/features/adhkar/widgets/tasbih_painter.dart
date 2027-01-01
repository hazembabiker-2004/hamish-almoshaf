import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_style.dart';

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

/// هندسة وضعية واحدة: موضع مركز الحلقة ونصفا قطريها وميلانها
/// وشكلها (بيضاوية أو قلبية أو لانهائية بمقدار مزج كل منهما)
/// ونقطة تعليق الشاهد منها واتجاه خروجه واتجاه شرابته وحجم
/// الخرز وطول الشرابة. الانتقال بين وضعيتين مزج خطي بين
/// هندستيهما فتتموّج السبحة كلها بسلاسة.
class _Geometry {
  const _Geometry({
    required this.centerY,
    required this.radiusX,
    required this.radiusY,
    required this.rotation,
    required this.anchorDx,
    required this.anchorDy,
    required this.dirX,
    required this.dirY,
    required this.tasselSide,
    required this.shahidGap,
    required this.beadScale,
    required this.tasselLength,
    this.heart = 0,
    this.infinity = 0,
  });

  /// مركز الحلقة نسبة إلى ارتفاع المسرح.
  final double centerY;

  /// نصف قطر الحلقة الأفقي نسبة إلى عرض المسرح.
  final double radiusX;

  /// نصف قطر الحلقة العمودي نسبة إلى ارتفاع المسرح.
  final double radiusY;

  /// ميلان الحلقة كلها بالراديان، والشرابة تبقى متدلية عمودياً.
  final double rotation;

  /// إزاحة نقطة تعليق الشاهد أفقياً بوحدة نصف القطر الأفقي:
  /// صفر أسفل الوسط أو أعلاه، وواحد عند جانب الحلقة.
  final double anchorDx;

  /// إزاحة نقطة تعليق الشاهد عمودياً بوحدة نصف القطر العمودي:
  /// واحد أسفل الحلقة وسالب واحد أعلاها وصفر بجانبها.
  final double anchorDy;

  /// اتجاه خروج الشاهد من نقطة تعليقه أفقياً: واحد إلى الجانب.
  final double dirX;

  /// اتجاه خروج الشاهد من نقطة تعليقه عمودياً: واحد إلى الأسفل
  /// وسالب واحد إلى الأعلى وصفر عند الشاهد الجانبي.
  final double dirY;

  /// اتجاه الشرابة من الشاهد: واحد متدلية إلى الأسفل وسالب
  /// واحد صاعدة فوقه، وبينهما أثناء تموّج الوضعية.
  final double tasselSide;

  /// بعد الشاهد عن نقطة تعليقه بوحدة الرسم.
  final double shahidGap;

  /// مضاعف حجم الخرزة في هذه الوضعية.
  final double beadScale;

  /// طول خيوط الشرابة بوحدة الرسم.
  final double tasselLength;

  /// مقدار شكل القلب في الحلقة: صفر بيضاوية وواحد قلب كامل.
  final double heart;

  /// مقدار شكل اللانهاية في الحلقة: صفر بيضاوية وواحد كامل.
  final double infinity;

  static _Geometry of(TasbihPosture posture) => switch (posture) {
        TasbihPosture.hanging => const _Geometry(
            centerY: 0.42,
            radiusX: 0.315,
            radiusY: 0.325,
            rotation: 0,
            anchorDx: 0,
            anchorDy: 1,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 30,
            beadScale: 1,
            tasselLength: 44,
          ),
        TasbihPosture.round => const _Geometry(
            centerY: 0.40,
            radiusX: 0.34,
            radiusY: 0.30,
            rotation: 0,
            anchorDx: 0,
            anchorDy: 1,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 30,
            beadScale: 1.05,
            tasselLength: 40,
          ),
        TasbihPosture.wide => const _Geometry(
            centerY: 0.38,
            radiusX: 0.415,
            radiusY: 0.19,
            rotation: 0,
            anchorDx: 0,
            anchorDy: 1,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 34,
            beadScale: 0.95,
            tasselLength: 46,
          ),
        TasbihPosture.suspended => const _Geometry(
            centerY: 0.53,
            radiusX: 0.315,
            radiusY: 0.30,
            rotation: 0,
            anchorDx: 0,
            anchorDy: -1,
            dirX: 0,
            dirY: -1,
            tasselSide: -1,
            shahidGap: 26,
            beadScale: 1,
            tasselLength: 32,
          ),
        // نقطة تعليق الشاهد أسفل الحلقة المائلة بعينها:
        // إزاحتها الأفقية والعمودية محسوبة من زاوية ميلانها.
        TasbihPosture.tilted => const _Geometry(
            centerY: 0.42,
            radiusX: 0.315,
            radiusY: 0.325,
            rotation: -0.30,
            anchorDx: 0.333,
            anchorDy: 0.955,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 30,
            beadScale: 1,
            tasselLength: 44,
          ),
        // قلب: طرفه الأسفل عند نقطة التعليق فيتدلى الشاهد منه.
        TasbihPosture.heart => const _Geometry(
            centerY: 0.44,
            radiusX: 0.34,
            radiusY: 0.27,
            rotation: 0,
            anchorDx: 0,
            anchorDy: 1.12,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 24,
            beadScale: 1,
            tasselLength: 36,
            heart: 1,
          ),
        // لانهاية: الشاهد يتدلى من وسطها بين الحلقتين.
        TasbihPosture.infinity => const _Geometry(
            centerY: 0.42,
            radiusX: 0.40,
            radiusY: 0.30,
            rotation: 0,
            anchorDx: 0,
            anchorDy: 0.55,
            dirX: 0,
            dirY: 1,
            tasselSide: 1,
            shahidGap: 34,
            beadScale: 0.95,
            tasselLength: 44,
            infinity: 1,
          ),
        // شاهد جانبي: يخرج من جانب الحلقة وشرابته تتدلى منه.
        TasbihPosture.sideShahid => const _Geometry(
            centerY: 0.42,
            radiusX: 0.30,
            radiusY: 0.325,
            rotation: 0,
            anchorDx: 1,
            anchorDy: 0,
            dirX: 1,
            dirY: 0,
            tasselSide: 1,
            shahidGap: 30,
            beadScale: 1,
            tasselLength: 48,
          ),
      };

  _Geometry lerpTo(_Geometry other, double t) {
    double mix(double a, double b) => a + (b - a) * t;
    return _Geometry(
      centerY: mix(centerY, other.centerY),
      radiusX: mix(radiusX, other.radiusX),
      radiusY: mix(radiusY, other.radiusY),
      rotation: mix(rotation, other.rotation),
      anchorDx: mix(anchorDx, other.anchorDx),
      anchorDy: mix(anchorDy, other.anchorDy),
      dirX: mix(dirX, other.dirX),
      dirY: mix(dirY, other.dirY),
      tasselSide: mix(tasselSide, other.tasselSide),
      shahidGap: mix(shahidGap, other.shahidGap),
      beadScale: mix(beadScale, other.beadScale),
      tasselLength: mix(tasselLength, other.tasselLength),
      heart: mix(heart, other.heart),
      infinity: mix(infinity, other.infinity),
    );
  }
}

/// رسّام السبحة ثلاثية الأبعاد بمطابقة رسم Canvas في التصميم المعتمد:
/// ٣٣ خرزة مجسّمة على خيط إهليجي بعمق منظور، والخرزة الأمامية التالية
/// محاطة بحلقة ذهبية، وشاهد ذهبي بنجمة ثمانية، وشرابة من سبعة خيوط
/// تنتهي بحبات ذهبية، وظل أرضي ناعم تحت السبحة كلها.
///
/// فوق التصميم: وضعيات كاملة يختارها المستخدم (متدلّية ودائرية
/// وأفقية واسعة ومعلّقة من الأعلى ومائلة وقلبية ولانهائية
/// وشاهد جانبي) تتموّج بينها هندسة الحلقة وشكلها والشاهد
/// والشرابة، وأشكال خرز (كروي وبيضاوي ومضلّع ومسطّح)، وتمايل
/// شرابة يتبع سرعة الدوران وحده، وهالة ذهبية حول الشاهد عند
/// إتمام الهدف. السبحة ثابتة في مكانها لا تتبع ميلان الجهاز.
class TasbihPainter extends CustomPainter {
  const TasbihPainter({
    required this.offset,
    required this.beadColor,
    this.sway = 0,
    this.completed = false,
    this.posture = TasbihPosture.hanging,
    this.previousPosture,
    this.postureBlend = 1,
    this.beadShape = TasbihBeadShape.round,
  });

  /// عدد خرز السبحة الكاملة.
  static const int beadCount = 33;

  /// زاوية خطوة خرزة واحدة.
  static const double stepAngle = 2 * math.pi / beadCount;

  /// زاوية دوران السبحة الحالية بالراديان.
  final double offset;

  /// لون الخرز المختار.
  final TasbihBeadColor beadColor;

  /// تمايل الشرابة بالراديان من سرعة الدوران، صفر عند السكون.
  final double sway;

  /// هل أُتمّ الهدف، فتظهر هالة ذهبية حول الشاهد.
  final bool completed;

  /// الوضعية المقصودة الآن.
  final TasbihPosture posture;

  /// الوضعية التي يأتي منها التموّج، إن كان جارياً.
  final TasbihPosture? previousPosture;

  /// تقدم التموّج بين الوضعيتين: صفر عند السابقة و١ عند الحالية.
  final double postureBlend;

  /// شكل الخرزة المختار.
  final TasbihBeadShape beadShape;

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
    final geometry = previousPosture == null || postureBlend >= 1
        ? _Geometry.of(posture)
        : _Geometry.of(previousPosture!)
            .lerpTo(_Geometry.of(posture), postureBlend.clamp(0, 1));
    // جسم السبحة ثابت في مكانه: لا ينزاح إلا بتموّج وضعيته.
    final centerX = width / 2;
    final centerY = height * geometry.centerY;
    final radiusX = width * geometry.radiusX;
    final radiusY = height * geometry.radiusY;

    _paintStageGlow(canvas, size, centerX, centerY);
    _paintGroundShadow(canvas, height, centerX, radiusX, unit);
    canvas.save();
    canvas.translate(centerX, centerY);
    canvas.rotate(geometry.rotation);
    canvas.translate(-centerX, -centerY);
    _paintThread(canvas, centerX, centerY, radiusX, radiusY, unit, geometry);
    _paintBeads(canvas, centerX, centerY, radiusX, radiusY, unit, geometry);
    canvas.restore();
    _paintShahid(
      canvas,
      size,
      centerX,
      centerY,
      radiusY,
      unit,
      geometry,
    );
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
        center: const Alignment(0, -0.1),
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

  /// نقطة على حلقة السبحة عند زاوية [angle]: بيضاوية في الأصل،
  /// وتتموّج إلى قلب أو علامة لانهاية بمقدار شكل الوضعية،
  /// فالخرز والخيط يتبعان الشكل نفسه دائماً.
  Offset _shapePoint(
    double angle,
    double centerX,
    double centerY,
    double radiusX,
    double radiusY,
    _Geometry geometry,
  ) {
    final double sinA = math.sin(angle);
    final double cosA = math.cos(angle);
    // البيضاوية: أسفل الحلقة عند الزاوية صفر.
    double x = radiusX * sinA;
    double y = radiusY * cosA;
    final double ellipseWeight = 1 - geometry.heart - geometry.infinity;
    double blendedX = x * ellipseWeight;
    double blendedY = y * ellipseWeight;
    if (geometry.heart > 0) {
      // قلب: طرفه الأسفل عند الزاوية صفر وفصّاه في الأعلى،
      // بمعادلة القلب المعروفة منقولة إلى اتجاه دوران السبحة،
      // مع تعميق شقّه العلوي حتى يقرأ قلباً لا بيضة.
      final double heartX = 1.12 * radiusX * sinA * sinA * sinA;
      final double notchDistance =
          math.atan2(math.sin(angle - math.pi), math.cos(angle - math.pi));
      final double heartY = radiusY *
          (1.12 *
                  -(-13 * cosA -
                      5 * math.cos(2 * angle) +
                      2 * math.cos(3 * angle) -
                      math.cos(4 * angle)) /
                  17 +
              0.20 * math.exp(-math.pow(notchDistance / 0.38, 2).toDouble()));
      blendedX += heartX * geometry.heart;
      blendedY += heartY * geometry.heart;
    }
    if (geometry.infinity > 0) {
      // لانهاية أفقية بحلقتين متقاطعتين في الوسط، والخرز
      // يعبر التقاطع بسلاسة من حلقة إلى أختها.
      final double infinityX = radiusX * sinA;
      final double infinityY = -0.92 * radiusY * math.sin(2 * angle);
      blendedX += infinityX * geometry.infinity;
      blendedY += infinityY * geometry.infinity;
    }
    x = blendedX;
    y = blendedY;
    return Offset(centerX + x, centerY + y);
  }

  /// خيط منحنى مزدوج يتبع شكل الحلقة: خط رئيسي وخط داخلي
  /// خفيف مصغّر نحو المركز يعطي سماكة الخيط.
  void _paintThread(
    Canvas canvas,
    double centerX,
    double centerY,
    double radiusX,
    double radiusY,
    double unit,
    _Geometry geometry,
  ) {
    Path threadPath(double scale) {
      final Path path = Path();
      const int samples = 120;
      for (var i = 0; i <= samples; i++) {
        final double angle = i / samples * 2 * math.pi;
        final Offset point = _shapePoint(
          angle,
          centerX,
          centerY,
          radiusX,
          radiusY,
          geometry,
        );
        final Offset scaled = Offset(
          centerX + (point.dx - centerX) * scale,
          centerY + (point.dy - centerY) * scale,
        );
        if (i == 0) {
          path.moveTo(scaled.dx, scaled.dy);
        } else {
          path.lineTo(scaled.dx, scaled.dy);
        }
      }
      return path..close();
    }

    canvas.drawPath(
      threadPath(1),
      Paint()
        ..color = _thread
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * unit,
    );
    canvas.drawPath(
      threadPath(0.93),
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
    _Geometry geometry,
  ) {
    final beads =
        <({double x, double y, double r, double depth, double tangent})>[];
    for (var i = 0; i < beadCount; i++) {
      final angle = offset + i * stepAngle;
      final Offset point = _shapePoint(
        angle,
        centerX,
        centerY,
        radiusX,
        radiusY,
        geometry,
      );
      // العمق من موضع الخرزة العمودي في الشكل نفسه: الأسفل
      // أقرب وأكبر في كل وضعية، قلباً كانت أو لانهاية.
      final double depth = ((point.dy - centerY) / radiusY).clamp(-1.0, 1.0);
      final Offset ahead = _shapePoint(
        angle + 0.01,
        centerX,
        centerY,
        radiusX,
        radiusY,
        geometry,
      );
      final Offset behind = _shapePoint(
        angle - 0.01,
        centerX,
        centerY,
        radiusX,
        radiusY,
        geometry,
      );
      beads.add((
        x: point.dx,
        y: point.dy,
        r: 12.6 * unit * geometry.beadScale * (0.70 + 0.42 * ((depth + 1) / 2)),
        depth: depth,
        tangent: math.atan2(ahead.dy - behind.dy, ahead.dx - behind.dx),
      ));
    }
    // من الأبعد إلى الأقرب حتى يغطي الأمامي ما خلفه.
    beads.sort((a, b) => a.depth.compareTo(b.depth));
    for (var i = 0; i < beads.length; i++) {
      final bead = beads[i];
      final isFront = i == beads.length - 1;
      if (bead.depth > 0.35) {
        canvas.drawShadow(
          _beadPath(Offset(bead.x, bead.y), bead.r, bead.tangent),
          _ink.withValues(alpha: 0.35),
          4 * unit,
          false,
        );
      }
      _paintBead(
        canvas,
        bead.x,
        bead.y,
        bead.r,
        unit,
        tangent: bead.tangent,
        ring: isFront,
      );
    }
  }

  /// مسار جسم الخرزة بحسب شكلها المختار، ممتداً على اتجاه
  /// الخيط في البيضاوي والمضلّع، وأفقياً في المسطّح.
  Path _beadPath(Offset center, double r, double tangent) {
    switch (beadShape) {
      case TasbihBeadShape.round:
        return Path()..addOval(Rect.fromCircle(center: center, radius: r));
      case TasbihBeadShape.oval:
        return _rotatedOval(center, r * 1.28, r * 0.80, tangent);
      case TasbihBeadShape.disc:
        return _rotatedOval(center, r * 1.32, r * 0.58, 0);
      case TasbihBeadShape.faceted:
        final path = Path();
        for (var i = 0; i < 8; i++) {
          final a = tangent + math.pi / 8 + i * math.pi / 4;
          final point = Offset(
            center.dx + r * 1.14 * math.cos(a),
            center.dy + r * 1.14 * math.sin(a),
          );
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        return path..close();
    }
  }

  Path _rotatedOval(Offset center, double rx, double ry, double angle) {
    final matrix = Matrix4.identity()
      ..translateByDouble(center.dx, center.dy, 0, 1)
      ..rotateZ(angle);
    final oval = Path()
      ..addOval(
        Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      );
    return oval.transform(matrix.storage);
  }

  /// خرزة مجسّمة: تدرج شعاعي وإضاءة علوية ثابتة وظل سفلي
  /// مقصوصان داخل جسمها، وحلقة ذهبية للخرزة الأمامية
  /// التالية للعدّ.
  void _paintBead(
    Canvas canvas,
    double x,
    double y,
    double r,
    double unit, {
    required double tangent,
    required bool ring,
  }) {
    final center = Offset(x, y);
    final path = _beadPath(center, r, tangent);
    final rect = Rect.fromCircle(center: center, radius: r * 1.35);
    canvas.drawPath(
      path,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.42),
          radius: 1.05,
          colors: [beadColor.highlight, beadColor.base, beadColor.dark],
          stops: const [0, 0.45, 1],
        ).createShader(rect),
    );
    canvas.save();
    canvas.clipPath(path);
    canvas.save();
    canvas.translate(
      x - r * 0.36,
      y - r * 0.44,
    );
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
    if (beadShape == TasbihBeadShape.faceted) {
      // خطوط وجوه المضلّع من مركزه إلى رؤوسه بلمعان ثابت.
      final facetPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.30)
        ..strokeWidth = 0.9 * unit;
      for (var i = 0; i < 8; i++) {
        final a = tangent + math.pi / 8 + i * math.pi / 4;
        canvas.drawLine(
          center,
          Offset(
            x + r * 1.14 * math.cos(a),
            y + r * 1.14 * math.sin(a),
          ),
          facetPaint,
        );
      }
    }
    if (beadShape == TasbihBeadShape.disc) {
      // حافة القرص الوسطى خط أفقي يفصل وجهه عن سماكته.
      canvas.drawLine(
        Offset(x - r * 1.28, y + r * 0.16),
        Offset(x + r * 1.28, y + r * 0.16),
        Paint()
          ..color = beadColor.rim.withValues(alpha: 0.55)
          ..strokeWidth = 1.1 * unit,
      );
    }
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..color = beadColor.rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * unit,
    );
    if (ring) {
      final ringR = r * (beadShape == TasbihBeadShape.round ? 1 : 1.3);
      canvas.drawCircle(
        center,
        ringR + 7.5 * unit,
        Paint()
          ..color = _gold.withValues(alpha: 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5 * unit,
      );
      canvas.drawCircle(
        center,
        ringR + 4.5 * unit,
        Paint()
          ..color = _gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * unit,
      );
    }
  }

  /// الشاهد الذهبي بنجمة ثمانية وشرابته ذات الخيوط السبعة،
  /// يخرج من نقطة تعليقه في الحلقة باتجاه وضعيته: أسفلها أو
  /// أعلاها أو بجانبها أو من طرف القلب أو وسط اللانهاية،
  /// وينتقل بينها بسلاسة أثناء تموّج الوضعية.
  void _paintShahid(
    Canvas canvas,
    Size size,
    double centerX,
    double centerY,
    double radiusY,
    double unit,
    _Geometry geometry,
  ) {
    final double radiusX = size.width * geometry.radiusX;
    final double anchorX = centerX + geometry.anchorDx * radiusX;
    final double anchorY = centerY + geometry.anchorDy * radiusY;
    final double shahidX = anchorX + geometry.dirX * geometry.shahidGap * unit;
    final double shahidY = anchorY + geometry.dirY * geometry.shahidGap * unit;
    canvas.drawLine(
      Offset(
        anchorX + geometry.dirX * 4 * unit,
        anchorY + geometry.dirY * 4 * unit,
      ),
      Offset(
        shahidX - geometry.dirX * 16 * unit,
        shahidY - geometry.dirY * 16 * unit,
      ),
      Paint()
        ..color = _thread
        ..strokeWidth = 2.6 * unit
        ..strokeCap = StrokeCap.round,
    );
    if (completed) {
      canvas.drawCircle(
        Offset(shahidX, shahidY),
        30 * unit,
        Paint()
          ..shader = RadialGradient(
            colors: [
              _gold.withValues(alpha: 0.45),
              _gold.withValues(alpha: 0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(shahidX, shahidY),
              radius: 30 * unit,
            ),
          ),
      );
    }
    final shahidRect = Rect.fromCenter(
      center: Offset(shahidX, shahidY),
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
    _paintStar8(canvas, shahidX, shahidY, 10.5 * unit, unit);
    _paintTassel(canvas, size, shahidX, shahidY, unit, geometry);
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

  /// شرابة من سبعة خيوط منحنية متناوبة الذهبي والأخضر، تتمايل
  /// مع سرعة دوران السبحة وحدها وتنتهي بحبات ذهبية صغيرة،
  /// وتتدلى أسفل الشاهد أو تصعد فوقه بحسب الوضعية.
  void _paintTassel(
    Canvas canvas,
    Size size,
    double shahidX,
    double shahidY,
    double unit,
    _Geometry geometry,
  ) {
    final side = geometry.tasselSide;
    final topY = shahidY + side * 20 * unit;
    final maxY = size.height > 12 ? size.height - 6 : 6.0;
    final endY = (topY + side * geometry.tasselLength * unit).clamp(6.0, maxY);
    final swayX = math.sin(sway) * 26 * unit;
    for (var i = -3; i <= 3; i++) {
      final endX = shahidX + i * 7.5 * unit + swayX;
      final path = Path()
        ..moveTo(shahidX, topY)
        ..quadraticBezierTo(
          shahidX + i * 3.4 * unit + swayX * 0.45,
          (topY + endY) / 2,
          endX,
          endY,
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
        Offset(endX, endY + side * 2.5 * unit),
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
      oldDelegate.completed != completed ||
      oldDelegate.posture != posture ||
      oldDelegate.previousPosture != previousPosture ||
      oldDelegate.postureBlend != postureBlend ||
      oldDelegate.beadShape != beadShape;
}
