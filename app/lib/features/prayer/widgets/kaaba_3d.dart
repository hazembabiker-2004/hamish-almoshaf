import 'dart:math' as math;

import 'package:flutter/material.dart';

/// كعبة ثلاثية الأبعاد أصلية مرسومة بـCustomPainter، بلا
/// نموذج خارجي وبلا بايت أصول واحد: مكعب بكسوته السوداء
/// وحزامه الذهبي المطرز وبابه الذهبي، على صحن مطاف بيضاوي،
/// يدور حول محوره العمودي بمنظور حي مع اتجاه الجهاز ودرجة
/// القبلة، فيرى المستخدم وجه الباب مستقيماً أمامه لحظة
/// استقباله القبلة، وجانب الكعبة كلما ابتعد عنها.
///
/// لماذا لا نموذج GLB مفتوح المصدر؟ وجد نموذج كعبة CC0
/// حجمه 1.6MB، وعارضه في Flutter ‏(model_viewer_plus،
/// Apache-2.0) يضم WebView ومكتبة model-viewer.min.js
/// ويحتاج خادم localhost بنص واضح وminSdk 24، ومزامنة
/// دورانه مع حساس الاتجاه تمر بجسر JavaScript هش؛ مجموع
/// ذلك أكثر من 2.5MB نحو سقف 25MB مقابل مكعب هندسي يرسم
/// هنا في مئات الأسطر ويتحرك مع الإبرة نفسها بلا وسيط.
///
/// الإحداثيات: x يميناً، y أعلى، z نحو المشاهد. وجه الباب
/// هو الوجه الأمامي (z موجب). [yawDegrees] موجب يعني
/// القبلة يمين وجه المستخدم، فيدور المكعب باتجاه عقارب
/// الساعة من الأعلى ويظهر جانبه الأيمن، كإبرة البوصلة
/// نفسها. الكاميرا مرتفعة قليلاً فيرى المستخدم السطح
/// العلوي أيضاً، وإسقاط منظوري خفيف يعطي العمق.

/// وجه واحد من وجوه الكعبة بعد الإسقاط، بوحدة عرض الكعبة.
final class KaabaFace {
  const KaabaFace({
    required this.name,
    required this.points,
    required this.depth,
    required this.shade,
    required this.isDoorFace,
    required this.isTop,
  });

  /// front/back/right/left/top.
  final String name;

  /// زوايا الوجه الأربع مسقطة، مرتبة حول محيطه.
  final List<Offset> points;

  /// متوسط عمق الوجه نحو المشاهد؛ الأكبر أقرب.
  final double depth;

  /// إضاءة الوجه بين 0 و1 من اتجاه نور ثابت هادئ.
  final double shade;

  final bool isDoorFace;
  final bool isTop;
}

const double _halfWidth = 0.5;
const double _halfDepth = 0.43;
const double _height = 1.04;
const double defaultKaabaElevationRadians = 0.31;
const double _focal = 3.4;

typedef _Vec = (double, double, double);

_Vec _rotate(_Vec point, double yawRadians,
    [double elevationRadians = defaultKaabaElevationRadians]) {
  final (double x, double y, double z) = point;
  // دوران حول العمودي باتجاه عقارب الساعة من الأعلى.
  final double yawX = x * math.cos(yawRadians) - z * math.sin(yawRadians);
  final double yawZ = x * math.sin(yawRadians) + z * math.cos(yawRadians);
  // ميل الكاميرا إلى أسفل قليلاً فيظهر السطح العلوي.
  final double viewY =
      y * math.cos(elevationRadians) - yawZ * math.sin(elevationRadians);
  final double viewZ =
      y * math.sin(elevationRadians) + yawZ * math.cos(elevationRadians);
  return (yawX, viewY, viewZ);
}

/// إسقاط نقطة من فضاء الكعبة إلى وحدة عرضها، مركزها صفر.
/// [y] من قاعدة الكعبة (0) إلى سطحها، ويطرح نصف الارتفاع
/// داخلياً فيكون المركز وسط المكعب.
Offset projectKaabaPoint(
  double x,
  double y,
  double z,
  double yawDegrees, {
  double elevationRadians = defaultKaabaElevationRadians,
}) {
  final _Vec view = _rotate(
    (x, y - _height / 2, z),
    yawDegrees * math.pi / 180,
    elevationRadians,
  );
  final double scale = _focal / (_focal - view.$3);
  return Offset(view.$1 * scale, -view.$2 * scale);
}

final class _FaceSpec {
  const _FaceSpec(this.name, this.corners, this.normal);
  final String name;
  final List<_Vec> corners;
  final _Vec normal;
}

const List<_FaceSpec> _faces = <_FaceSpec>[
  _FaceSpec('front', <_Vec>[
    (-_halfWidth, 0, _halfDepth),
    (_halfWidth, 0, _halfDepth),
    (_halfWidth, _height, _halfDepth),
    (-_halfWidth, _height, _halfDepth),
  ], (
    0,
    0,
    1
  )),
  _FaceSpec('back', <_Vec>[
    (_halfWidth, 0, -_halfDepth),
    (-_halfWidth, 0, -_halfDepth),
    (-_halfWidth, _height, -_halfDepth),
    (_halfWidth, _height, -_halfDepth),
  ], (
    0,
    0,
    -1
  )),
  _FaceSpec('right', <_Vec>[
    (_halfWidth, 0, _halfDepth),
    (_halfWidth, 0, -_halfDepth),
    (_halfWidth, _height, -_halfDepth),
    (_halfWidth, _height, _halfDepth),
  ], (
    1,
    0,
    0
  )),
  _FaceSpec('left', <_Vec>[
    (-_halfWidth, 0, -_halfDepth),
    (-_halfWidth, 0, _halfDepth),
    (-_halfWidth, _height, _halfDepth),
    (-_halfWidth, _height, -_halfDepth),
  ], (
    -1,
    0,
    0
  )),
  _FaceSpec('top', <_Vec>[
    (-_halfWidth, _height, _halfDepth),
    (_halfWidth, _height, _halfDepth),
    (_halfWidth, _height, -_halfDepth),
    (-_halfWidth, _height, -_halfDepth),
  ], (
    0,
    1,
    0
  )),
];

/// الوجوه المرئية عند دوران [yawDegrees]، مرتبة من الأبعد
/// إلى الأقرب لترسم بهذا الترتيب فيغطي القريب البعيد.
List<KaabaFace> kaabaFaces(
  double yawDegrees, {
  double elevationRadians = defaultKaabaElevationRadians,
}) {
  final double yaw = yawDegrees * math.pi / 180;
  // نور هادئ من أعلى اليسار نحو المشاهد.
  const _Vec light = (-0.42, 0.72, 0.55);
  final List<KaabaFace> visible = <KaabaFace>[];
  for (final _FaceSpec spec in _faces) {
    final _Vec normal = _rotate(spec.normal, yaw, elevationRadians);
    if (normal.$3 <= 0.015) {
      continue;
    }
    double depth = 0;
    final List<Offset> points = <Offset>[];
    for (final _Vec corner in spec.corners) {
      final _Vec view = _rotate(
        (corner.$1, corner.$2 - _height / 2, corner.$3),
        yaw,
        elevationRadians,
      );
      depth += view.$3;
      final double scale = _focal / (_focal - view.$3);
      points.add(Offset(view.$1 * scale, -view.$2 * scale));
    }
    final double lit = math.max<double>(
      0,
      normal.$1 * light.$1 + normal.$2 * light.$2 + normal.$3 * light.$3,
    );
    visible.add(
      KaabaFace(
        name: spec.name,
        points: points,
        depth: depth / spec.corners.length,
        shade: (0.38 + 0.62 * lit).clamp(0.0, 1.0),
        isDoorFace: spec.name == 'front',
        isTop: spec.name == 'top',
      ),
    );
  }
  visible.sort((a, b) => a.depth.compareTo(b.depth));
  return visible;
}

/// نقطة داخل وجه بمعاملين: [u] عبر الوجه و[v] من قاعدته
/// إلى أعلاه، باستيفاء ثنائي بين زواياه المسقطة.
Offset _facePoint(KaabaFace face, double u, double v) {
  final Offset bottom = Offset.lerp(face.points[0], face.points[1], u)!;
  final Offset top = Offset.lerp(face.points[3], face.points[2], u)!;
  return Offset.lerp(bottom, top, v)!;
}

Path _quad(List<Offset> points) {
  final Path path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final Offset point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  return path..close();
}

abstract final class _KaabaColors {
  static const Color kiswaDark = Color(0xFF0C0A07);
  static const Color kiswaLit = Color(0xFF33291B);
  static const Color gold = Color(0xFFC9A24B);
  static const Color goldSoft = Color(0xFFE6C87E);
  static const Color goldDeep = Color(0xFF8A6D2F);
  static const Color ivory = Color(0xFFF5ECD7);
  static const Color aligned = Color(0xFF8FD0AC);
}

/// رسم الكعبة ثلاثية الأبعاد في [center] بعرض [width]،
/// دائرة بـ[yawDegrees]، وهالة استقبال هادئة بقوة [glow].
void paintKaaba3D(
  Canvas canvas, {
  required Offset center,
  required double width,
  required double yawDegrees,
  double glow = 0,
  double elevationRadians = defaultKaabaElevationRadians,
}) {
  Offset at(Offset unit) => center + unit * width;

  // هالة الاستقبال خلف الكعبة.
  if (glow > 0.01) {
    canvas.drawCircle(
      center,
      width * 0.78,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            _KaabaColors.aligned.withValues(alpha: 0.30 * glow),
            _KaabaColors.aligned.withValues(alpha: 0),
          ],
        ).createShader(
          Rect.fromCircle(center: center, radius: width * 0.78),
        ),
    );
  }

  // صحن المطاف: حلقة بيضاوية تدور علاماتها مع الكعبة،
  // وظل ناعم تحت المكعب.
  List<Offset> ring(double radius) => <Offset>[
        for (var i = 0; i <= 48; i++)
          at(
            projectKaabaPoint(
              radius * math.sin(i / 48 * 2 * math.pi),
              0,
              radius * math.cos(i / 48 * 2 * math.pi),
              yawDegrees,
              elevationRadians: elevationRadians,
            ),
          ),
      ];
  final Path mataf = _quad(ring(0.84));
  canvas.drawPath(
    mataf,
    Paint()..color = _KaabaColors.ivory.withValues(alpha: 0.10),
  );
  canvas.drawPath(
    mataf,
    Paint()
      ..color = _KaabaColors.gold.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, width * 0.008),
  );
  // علامات الطواف على الحلقة الداخلية تدور مع الدوران.
  final double yawTurn = yawDegrees / 360;
  for (var i = 0; i < 24; i++) {
    final double a = (i / 24 - yawTurn) * 2 * math.pi;
    final Offset inner = at(
      projectKaabaPoint(0.66 * math.sin(a), 0, 0.66 * math.cos(a), 0,
          elevationRadians: elevationRadians),
    );
    final Offset outer = at(
      projectKaabaPoint(0.74 * math.sin(a), 0, 0.74 * math.cos(a), 0,
          elevationRadians: elevationRadians),
    );
    canvas.drawLine(
      inner,
      outer,
      Paint()
        ..color = _KaabaColors.goldSoft.withValues(alpha: 0.35)
        ..strokeWidth = math.max(1, width * 0.007),
    );
  }
  canvas.drawOval(
    Rect.fromCenter(
      center: center + Offset(0, width * 0.52),
      width: width * 1.18,
      height: width * 0.30,
    ),
    Paint()..color = Colors.black.withValues(alpha: 0.28),
  );

  for (final KaabaFace face
      in kaabaFaces(yawDegrees, elevationRadians: elevationRadians)) {
    final List<Offset> points = face.points.map(at).toList();
    final Path path = _quad(points);
    final Color kiswa = Color.lerp(
      _KaabaColors.kiswaDark,
      _KaabaColors.kiswaLit,
      face.shade,
    )!;
    canvas.drawPath(path, Paint()..color = kiswa);
    if (face.isTop) {
      canvas.drawPath(
        path,
        Paint()
          ..color = _KaabaColors.gold.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, width * 0.009),
      );
      continue;
    }

    Offset fp(double u, double v) => at(_facePoint(face, u, v));

    // درزات الكسوة العمودية خفيفة.
    for (final double u in <double>[0.25, 0.5, 0.75]) {
      canvas.drawLine(
        fp(u, 0.02),
        fp(u, 0.98),
        Paint()
          ..color = _KaabaColors.ivory.withValues(alpha: 0.05)
          ..strokeWidth = math.max(0.7, width * 0.005),
      );
    }

    // الحزام الذهبي المطرز في الثلث العلوي، بمعينات داخله
    // مقصوصة على شريطه فلا تخرج عن الوجه مهما دار.
    final Path band = _quad(<Offset>[
      fp(0, 0.67),
      fp(1, 0.67),
      fp(1, 0.83),
      fp(0, 0.83),
    ]);
    final Color bandColor = Color.lerp(
      _KaabaColors.goldDeep,
      _KaabaColors.goldSoft,
      face.shade,
    )!;
    canvas.drawPath(band, Paint()..color = bandColor);
    canvas.save();
    canvas.clipPath(band);
    for (var i = 0; i < 7; i++) {
      final Offset c = fp((i + 0.5) / 7, 0.75);
      final double r = width * 0.030;
      canvas.drawPath(
        _quad(<Offset>[
          c + Offset(0, -r),
          c + Offset(r * 0.62, 0),
          c + Offset(0, r),
          c + Offset(-r * 0.62, 0),
        ]),
        Paint()..color = _KaabaColors.kiswaDark.withValues(alpha: 0.55),
      );
    }
    canvas.restore();
    for (final double v in <double>[0.645, 0.855]) {
      canvas.drawLine(
        fp(0, v),
        fp(1, v),
        Paint()
          ..color = bandColor.withValues(alpha: 0.8)
          ..strokeWidth = math.max(0.8, width * 0.006),
      );
    }

    // الباب الذهبي المرتفع على وجهه، بقوس ودرز وسط وحلقتين.
    if (face.isDoorFace) {
      final Path door = Path()
        ..moveTo(fp(0.60, 0.16).dx, fp(0.60, 0.16).dy)
        ..lineTo(fp(0.60, 0.55).dx, fp(0.60, 0.55).dy)
        ..quadraticBezierTo(
          fp(0.73, 0.64).dx,
          fp(0.73, 0.64).dy,
          fp(0.86, 0.55).dx,
          fp(0.86, 0.55).dy,
        )
        ..lineTo(fp(0.86, 0.16).dx, fp(0.86, 0.16).dy)
        ..close();
      canvas.drawPath(
        door,
        Paint()
          ..color = Color.lerp(
            _KaabaColors.goldDeep,
            _KaabaColors.gold,
            face.shade,
          )!,
      );
      canvas.drawPath(
        door,
        Paint()
          ..color = _KaabaColors.kiswaDark.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, width * 0.008),
      );
      canvas.drawLine(
        fp(0.73, 0.16),
        fp(0.73, 0.60),
        Paint()
          ..color = _KaabaColors.kiswaDark.withValues(alpha: 0.55)
          ..strokeWidth = math.max(0.8, width * 0.006),
      );
      for (final double u in <double>[0.685, 0.775]) {
        canvas.drawCircle(
          fp(u, 0.38),
          math.max(1.4, width * 0.014),
          Paint()
            ..color = _KaabaColors.kiswaDark.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.8, width * 0.006),
        );
      }
    }

    // حافة الوجه الذهبية الخفيفة تفصله عن جاره.
    canvas.drawPath(
      path,
      Paint()
        ..color = _KaabaColors.gold.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, width * 0.006),
    );
  }
}
