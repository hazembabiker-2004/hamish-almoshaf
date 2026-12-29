import 'dart:async';

import 'package:flutter/services.dart';

/// وضعية السبحة الكاملة كما يختارها المستخدم ويحفظها: شكل الحلقة
/// وموضع الشاهد وشرابته يتغيران معاً، والانتقال بين وضعيتين
/// تموّج ناعم لا قفزة.
enum TasbihPosture {
  /// متدلّية: حلقة بيضاوية طويلة والشاهد أسفلها، الوضع المعتمد.
  hanging,

  /// دائرية: حلقة مستديرة والشاهد أسفلها.
  round,

  /// أفقية واسعة: حلقة عريضة منخفضة والشاهد أسفل وسطها.
  wide,

  /// معلّقة من الأعلى: الشاهد وشرابته فوق الحلقة كأنها بيد صاحبها.
  suspended,

  /// مائلة: الحلقة مائلة على جنبها والشرابة تتدلى عمودياً منها.
  tilted,
}

/// أسماء الوضعيات المكتوبة بجانب أزرار اختيارها.
extension TasbihPostureLabel on TasbihPosture {
  String get label => switch (this) {
        TasbihPosture.hanging => 'متدلّية',
        TasbihPosture.round => 'دائرية',
        TasbihPosture.wide => 'أفقية واسعة',
        TasbihPosture.suspended => 'معلّقة من الأعلى',
        TasbihPosture.tilted => 'مائلة',
      };
}

/// شكل الخرزة الواحدة، يختاره المستخدم ويحفظه.
enum TasbihBeadShape {
  /// كروية مجسّمة، الشكل المعتمد.
  round,

  /// بيضاوية ممتدة على اتجاه الخيط.
  oval,

  /// مضلّعة بوجوه مقطوعة تلمع مع الدوران.
  faceted,

  /// مسطّحة كقرص عريض بحافة واضحة.
  disc,
}

/// أسماء أشكال الخرز المكتوبة بجانب أزرار اختيارها.
extension TasbihBeadShapeLabel on TasbihBeadShape {
  String get label => switch (this) {
        TasbihBeadShape.round => 'كروي',
        TasbihBeadShape.oval => 'بيضاوي',
        TasbihBeadShape.faceted => 'مضلّع',
        TasbihBeadShape.disc => 'مسطّح',
      };
}

/// اتجاه دوران السبحة عند النقر وزر العدّ: الخرزة التالية تأتي
/// من اليمين أو من اليسار كما يرتاح المستخدم. السحب بإصبعه
/// يبقى طبيعياً في الاتجاهين ويعدّ ما يتجاوزه.
enum TasbihDirection {
  /// الخرز يتقدم يميناً.
  right,

  /// الخرز يتقدم يساراً.
  left,
}

/// أسماء اتجاهي الدوران وإشارة كل منهما في زاوية الدوران.
extension TasbihDirectionStyle on TasbihDirection {
  String get label => switch (this) {
        TasbihDirection.right => 'يميناً',
        TasbihDirection.left => 'يساراً',
      };

  /// إشارة خطوة العدّ الواحدة في زاوية دوران الحلقة.
  double get sign => this == TasbihDirection.right ? 1 : -1;
}

/// ميلان الجهاز مطبّعاً: [x] يميناً و[y] نحو المستخدم، وكلاهما
/// بين ‎-١ و١ تقريباً، وصفر عند استواء الهاتف.
class TasbihTilt {
  const TasbihTilt(this.x, this.y);

  static const TasbihTilt zero = TasbihTilt(0, 0);

  final double x;
  final double y;

  TasbihTilt lerpTo(TasbihTilt other, double t) =>
      TasbihTilt(x + (other.x - x) * t, y + (other.y - y) * t);

  bool get isNearZero => x.abs() < 0.001 && y.abs() < 0.001;
}

/// عقد قناة ميلان الجهاز الأصلية، بلا أي تبعية خارجية.
///
/// القناة أحداث باسم [channelName]، والمعالج الأصلي (خارج حدود
/// ملفات السبحة) يرسل خرائط `{x: double, y: double}` من حساس
/// الجاذبية أو التسارع بعد ترشيح منخفض، مطبّعة بقسمة مركّبتي
/// الجاذبية على ٩٫٨١، وبمعدل لا يتجاوز نحو ٣٠ إرسالاً بالثانية
/// ولا يرسل عند ثبات الميلان. إن غاب المعالج أو الحساس وصل
/// خطأ إلى التيار فتقف السبحة عن التفاعل مع الميلان بهدوء
/// وتبقى كل وظائفها الأخرى كاملة، ويظهر للمستخدم تنبيه صادق.
abstract final class TasbihTiltChannel {
  static const String channelName = 'app.hamishalmushaf.quran/tasbih_tilt';

  static const EventChannel _channel = EventChannel(channelName);

  /// تيار الميلان؛ القيم الشاذة تُهمل، والخطأ يمر كما هو
  /// ليعرف المستمع أن الحساس غير متاح.
  static Stream<TasbihTilt> stream() {
    return _channel.receiveBroadcastStream().map((Object? event) {
      if (event is Map) {
        final Object? x = event['x'];
        final Object? y = event['y'];
        if (x is num && y is num && x.isFinite && y.isFinite) {
          return TasbihTilt(
            x.toDouble().clamp(-1.2, 1.2),
            y.toDouble().clamp(-1.2, 1.2),
          );
        }
      }
      return TasbihTilt.zero;
    });
  }
}
