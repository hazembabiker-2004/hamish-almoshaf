/// الموقع الدقيق وحساس الاتجاه لبوصلة القبلة ومواقيت الصلاة.
///
/// الإذن لا يطلب أبداً عند فتح التطبيق أو الشاشة أو الورقة؛
/// يطلب فقط عندما يضغط المستخدم زر «استخدم موقعي الدقيق»
/// بعد شرح مكتوب بجانب الزر أن الموقع يستعمل على هاتفه وحده
/// لحساب القبلة والمواقيت ولا يرسل إلى أي جهة. إن رفض بقي
/// اختيار المدينة يدوياً هو البديل الكامل بلا أي نقص.
///
/// العقد الأصلي (أندرويد، `PreciseLocationChannelHandler`):
/// - قناة أوامر `app.hamishalmushaf.quran/location`:
///   * `requestPreciseLocation` يطلب إذن الموقع الدقيق
///     (ومعه التقريبي ليختار المستخدم في أندرويد 12+) ثم يقرأ
///     موقعاً واحداً في المقدمة فقط، ويعيد خريطة
///     `{status, latitude, longitude, accuracyMeters, precise}`
///     حيث status واحد من granted/denied/deniedForever/
///     serviceOff/unavailable، وprecise هل منح الدقيق فعلاً
///     لا التقريبي وحده.
///   * `openLocationSettings` يفتح صفحة التطبيق في إعدادات
///     النظام بضغط المستخدم، ويعيد هل فتحت.
/// - قناة أحداث `app.hamishalmushaf.quran/heading`: اتجاه
///   الهاتف بالدرجات من الشمال الحقيقي (بعد تصحيح الانحراف
///   المغناطيسي إن مررت إحداثيات المدينة عند الاستماع)،
///   وتعمل فقط ما دامت ورقة القبلة مفتوحة مستمعة، فلا حساس
///   يعمل في الخلفية أبداً.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/prayer/city.dart';

/// نتيجة طلب الموقع الدقيق كما أبلغها النظام فعلاً.
enum PreciseLocationStatus {
  /// منح الإذن وقرئ موقع صالح.
  granted,

  /// رفض المستخدم هذه المرة؛ يجوز أن يطلب لاحقاً بضغطه.
  denied,

  /// رفض نهائي أو «لا تسأل مجدداً»؛ التغيير من الإعدادات فقط.
  deniedForever,

  /// خدمة الموقع مطفأة على الهاتف كله.
  serviceOff,

  /// تعذر القراءة في هذا البناء أو الجهاز؛ لا ادعاء.
  unavailable,
}

/// قراءة موقع واحدة بدقتها كما أبلغها النظام.
final class PreciseLocationResult {
  const PreciseLocationResult({
    required this.status,
    this.latitude,
    this.longitude,
    this.accuracyMeters,
    this.isPrecise = false,
  });

  const PreciseLocationResult.unavailable()
      : this(status: PreciseLocationStatus.unavailable);

  final PreciseLocationStatus status;
  final double? latitude;
  final double? longitude;

  /// نصف قطر الدقة بالأمتار كما أبلغه النظام، إن أبلغه.
  final double? accuracyMeters;

  /// هل منح المستخدم الموقع الدقيق فعلاً لا التقريبي وحده.
  final bool isPrecise;

  bool get hasFix =>
      status == PreciseLocationStatus.granted &&
      latitude != null &&
      longitude != null;

  /// المدينة الحسابية من الموقع: فارق توقيت هاتف المستخدم
  /// نفسه، فتكون المواقيت والقبلة من موضعه هو لا من مدينة
  /// قريبة. الاسم مكتوب صادقاً «موقعي الحالي».
  City? toCity({DateTime? now}) {
    if (!hasFix) {
      return null;
    }
    final Duration offset = (now ?? DateTime.now()).timeZoneOffset;
    return City(
      nameAr: 'موقعي الحالي',
      countryAr: 'بإذن الموقع الدقيق',
      latitude: latitude!,
      longitude: longitude!,
      utcOffsetHours: offset.inMinutes / 60,
    );
  }
}

/// ما تحتاجه واجهة القبلة من المنصة؛ تنفيذ وهمي في الاختبارات.
abstract interface class PreciseLocationService {
  /// يطلب الإذن ويقرأ موقعاً واحداً. لا يستدعى إلا بضغط
  /// المستخدم على زر الموقع الدقيق بعد الشرح المكتوب.
  Future<PreciseLocationResult> requestPreciseLocation();

  /// يفتح صفحة التطبيق في إعدادات النظام بضغط المستخدم.
  Future<bool> openLocationSettings();

  /// اتجاه الهاتف بالدرجات من الشمال الحقيقي، أو تيار فارغ
  /// إن غاب الحساس. [latitude]/[longitude] لتصحيح الانحراف
  /// المغناطيسي فقط، ولا يغادران الهاتف.
  Stream<double> headingStream({double? latitude, double? longitude});
}

/// تنفيذ المنصة الحقيقي فوق القناتين الأصليتين.
final class PlatformPreciseLocationService implements PreciseLocationService {
  PlatformPreciseLocationService({
    MethodChannel? locationChannel,
    EventChannel? headingChannel,
  })  : _location = locationChannel ??
            const MethodChannel('app.hamishalmushaf.quran/location'),
        _heading = headingChannel ??
            const EventChannel('app.hamishalmushaf.quran/heading');

  final MethodChannel _location;
  final EventChannel _heading;

  @override
  Future<PreciseLocationResult> requestPreciseLocation() async {
    try {
      final Map<Object?, Object?>? raw =
          await _location.invokeMapMethod<Object?, Object?>(
        'requestPreciseLocation',
      );
      if (raw == null) {
        return const PreciseLocationResult.unavailable();
      }
      final PreciseLocationStatus status = switch (raw['status']) {
        'granted' => PreciseLocationStatus.granted,
        'denied' => PreciseLocationStatus.denied,
        'deniedForever' => PreciseLocationStatus.deniedForever,
        'serviceOff' => PreciseLocationStatus.serviceOff,
        _ => PreciseLocationStatus.unavailable,
      };
      double? number(Object? value) =>
          value is num && value.isFinite ? value.toDouble() : null;
      final double? latitude = number(raw['latitude']);
      final double? longitude = number(raw['longitude']);
      if (status == PreciseLocationStatus.granted &&
          (latitude == null ||
              longitude == null ||
              latitude < -90 ||
              latitude > 90 ||
              longitude < -180 ||
              longitude > 180)) {
        return const PreciseLocationResult.unavailable();
      }
      return PreciseLocationResult(
        status: status,
        latitude: latitude,
        longitude: longitude,
        accuracyMeters: number(raw['accuracyMeters']),
        isPrecise: raw['precise'] == true,
      );
    } on Object {
      // القناة غائبة في هذا البناء: «تعذر» بصدق، والمدينة
      // اليدوية تبقى البديل الكامل.
      return const PreciseLocationResult.unavailable();
    }
  }

  @override
  Future<bool> openLocationSettings() async {
    try {
      return await _location.invokeMethod<bool>('openLocationSettings') ??
          false;
    } on Object {
      return false;
    }
  }

  @override
  Stream<double> headingStream({double? latitude, double? longitude}) {
    return _heading.receiveBroadcastStream(<String, Object?>{
      'latitude': latitude,
      'longitude': longitude,
    }).map((Object? event) {
      final double? value =
          event is num && event.isFinite ? event.toDouble() : null;
      return value == null ? double.nan : normalizeDegrees(value);
    }).where((double value) => !value.isNaN);
  }
}

/// تطبيع أي درجة إلى [0, 360).
double normalizeDegrees(double degrees) {
  final double value = degrees % 360;
  return value < 0 ? value + 360 : value;
}

/// أقصر فرق زاوي موقّع من [from] إلى [to] بين -180 و180،
/// حتى لا تدور البوصلة دورة كاملة عند عبور الشمال.
double shortestAngleDelta(double from, double to) {
  double delta = normalizeDegrees(to) - normalizeDegrees(from);
  if (delta > 180) {
    delta -= 360;
  } else if (delta < -180) {
    delta += 360;
  }
  return delta;
}

/// تنعيم اتجاه الحساس بخطوة واحدة نحو القراءة الجديدة على
/// أقصر طريق زاوي؛ [factor] بين 0 و1، والأصغر أنعم وأبطأ.
/// هذا ما يجعل إبرة البوصلة تنساب ولا ترتجف مع ضجيج الحساس.
double smoothHeading(double current, double target, {double factor = 0.18}) {
  final double clamped = factor.clamp(0.0, 1.0);
  return normalizeDegrees(
    current + shortestAngleDelta(current, target) * clamped,
  );
}

/// هل وجه الهاتف إلى القبلة ضمن سماحية مريحة بالدرجات؟
bool isFacingQibla({
  required double headingDegrees,
  required double qiblaDegrees,
  double toleranceDegrees = 3,
}) {
  return shortestAngleDelta(headingDegrees, qiblaDegrees).abs() <=
      toleranceDegrees;
}

/// زاوية دوران قرص البوصلة المعروضة: بلا حساس الشمال أعلى
/// القرص ثابتاً، وبحساس يدور القرص عكس اتجاه الهاتف فيبقى
/// مؤشر أعلى الشاشة هو وجه الهاتف وسهم الكعبة يصعد إليه
/// كلما استقبل المستخدم القبلة.
double dialRotationDegrees({
  required double qiblaDegrees,
  double? headingDegrees,
}) {
  if (headingDegrees == null) {
    return 0;
  }
  return -normalizeDegrees(headingDegrees);
}

/// موضع سهم الكعبة على الشاشة بالدرجات من أعلى الشاشة
/// باتجاه عقارب الساعة، وهو ما يراه المستخدم فعلاً.
double qiblaOnScreenDegrees({
  required double qiblaDegrees,
  double? headingDegrees,
}) {
  return normalizeDegrees(qiblaDegrees +
      dialRotationDegrees(
        qiblaDegrees: qiblaDegrees,
        headingDegrees: headingDegrees,
      ));
}

/// تحويل درجة بوصلة إلى راديان رسم (الأعلى صفر، عقارب الساعة).
double compassRadians(double degrees) =>
    (normalizeDegrees(degrees) - 90) * math.pi / 180;
