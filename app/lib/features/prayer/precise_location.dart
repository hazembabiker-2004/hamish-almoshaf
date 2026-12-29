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
/// - قناة أحداث `app.hamishalmushaf.quran/heading`: خريطة
///   `{heading, accuracy}` فيها اتجاه الهاتف بالدرجات من
///   الشمال الحقيقي (بعد تصحيح الانحراف المغناطيسي إن مررت
///   إحداثيات المدينة عند الاستماع) ودقة الحساس كما يبلغها
///   النظام (0 غير موثوقة … 3 عالية، و-1 غير معروفة بعد)،
///   وتعمل فقط ما دام مستمع واحد على الأقل حاضراً (شاشة
///   المواقيت الظاهرة أو ورقة القبلة)، فلا حساس يعمل في
///   الخلفية أبداً.
///
/// سبب عطل سابق أصلح هنا وفي المعالج الأصلي: قنواتنا
/// الأصلية تسجل بعد أول إطار بمهلة، فمن فتح القبلة فور
/// إقلاع التطبيق سمع خطأ «قناة غائبة» وبقيت البوصلة ميتة
/// بلا إعادة محاولة؛ وحساس الاتجاه كان يحسب سمت أعلى
/// الهاتف وحده فينهار معناه والهاتف قائم في اليد كما يمسكه
/// الناس فعلاً، ولم تكن دقة الحساس تصل الواجهة فلا يعرف
/// المستخدم أن المعايرة لازمة. الآن يعاد الاستماع تلقائياً
/// حتى تسجل القناة، ويحسب الاتجاه من إسقاط أعلى الشاشة أو
/// ظهر الهاتف أيهما أقوى أفقاً، وتصل الدقة إلى الواجهة.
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

/// قراءة حساس الاتجاه: الدرجة ودقة الحساس معاً، فلا تعرض
/// الواجهة اتجاهاً واثقاً والحساس نفسه يقول إنه غير معاير.
final class HeadingReading {
  const HeadingReading({required this.degrees, this.accuracy = -1});

  /// اتجاه وجه الهاتف بالدرجات من الشمال الحقيقي [0, 360).
  final double degrees;

  /// دقة الحساس كما يبلغها النظام: 0 غير موثوقة، 1 منخفضة،
  /// 2 متوسطة، 3 عالية، و-1 لم يبلغها النظام بعد.
  final int accuracy;

  /// هل يطلب النظام معايرة الحساس (حركة الثمانية)؟
  bool get needsCalibration => accuracy == 0 || accuracy == 1;
}

/// ما تحتاجه واجهة القبلة من المنصة؛ تنفيذ وهمي في الاختبارات.
abstract interface class PreciseLocationService {
  /// يطلب الإذن ويقرأ موقعاً واحداً. لا يستدعى إلا بضغط
  /// المستخدم على زر الموقع الدقيق بعد الشرح المكتوب.
  Future<PreciseLocationResult> requestPreciseLocation();

  /// يفتح صفحة التطبيق في إعدادات النظام بضغط المستخدم.
  Future<bool> openLocationSettings();

  /// اتجاه الهاتف من الشمال الحقيقي مع دقة الحساس، أو خطأ
  /// في التيار إن غاب الحساس. [latitude]/[longitude] لتصحيح
  /// الانحراف المغناطيسي فقط، ولا يغادران الهاتف.
  Stream<HeadingReading> headingStream({
    double? latitude,
    double? longitude,
  });
}

/// تنفيذ المنصة الحقيقي فوق القناتين الأصليتين.
///
/// تيار الاتجاه واحد مشترك بين شاشة المواقيت وورقة القبلة:
/// قناة الأحداث الأصلية لا تميز مستمعاً من آخر، فاشتراكان
/// مباشران كانا يتنازعانها وإغلاق الورقة يقتل بوصلة
/// الشاشة. هنا مستمع أصلي واحد يبدأ بأول مستمع واجهة ويقف
/// بآخرهم، وتغير إحداثيات المدينة يعيد تشغيله بانحراف
/// مغناطيسي جديد دون أن ينقطع التيار عن الواجهة.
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

  StreamController<HeadingReading>? _headingController;
  StreamSubscription<HeadingReading>? _nativeHeading;
  double? _headingLatitude;
  double? _headingLongitude;

  @override
  Future<PreciseLocationResult> requestPreciseLocation() async {
    // القنوات الأصلية تسجل بعد أول إطار بمهلة؛ ضغطة مبكرة
    // جداً لا تعني أن الموقع متعذر، فنعيد المحاولة قليلاً
    // قبل إعلان التعذر. إعادة المحاولة آمنة: لم يطلب إذن
    // ولم يقرأ موقع ما دامت القناة غائبة.
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        return await _requestPreciseLocationOnce();
      } on MissingPluginException {
        if (attempt == 4) {
          return const PreciseLocationResult.unavailable();
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      } on Object {
        // خطأ منصة آخر: «تعذر» بصدق، والمدينة اليدوية تبقى
        // البديل الكامل.
        return const PreciseLocationResult.unavailable();
      }
    }
    return const PreciseLocationResult.unavailable();
  }

  Future<PreciseLocationResult> _requestPreciseLocationOnce() async {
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
  Stream<HeadingReading> headingStream({
    double? latitude,
    double? longitude,
  }) {
    // المتحكم يعيش بعمر الخدمة كي يبقى التيار مشتركاً بين
    // الشاشة والورقة؛ إغلاقه يقتل بوصلة من يعود لاحقاً.
    // ignore: close_sinks
    final StreamController<HeadingReading> controller =
        _headingController ??= StreamController<HeadingReading>.broadcast(
      onListen: _startNativeHeading,
      onCancel: _stopNativeHeading,
    );
    if (latitude != _headingLatitude || longitude != _headingLongitude) {
      _headingLatitude = latitude;
      _headingLongitude = longitude;
      if (controller.hasListener) {
        // إحداثيات جديدة: انحراف مغناطيسي جديد، فيعاد تشغيل
        // المستمع الأصلي وحده والتيار المشترك لا ينقطع.
        unawaited(_nativeHeading?.cancel());
        _nativeHeading = null;
        _startNativeHeading();
      }
    } else if (controller.hasListener && _nativeHeading == null) {
      // مات المستمع الأصلي بخطأ سابق (لا حساس مثلاً) وعاد
      // مستمع واجهة يطلب: محاولة جديدة بدل صمت دائم.
      _startNativeHeading();
    }
    return controller.stream;
  }

  void _startNativeHeading() {
    if (_nativeHeading != null) {
      return;
    }
    _nativeHeading = _nativeHeadingStream().listen(
      (HeadingReading reading) => _headingController?.add(reading),
      onError: (Object error, StackTrace stackTrace) {
        _nativeHeading = null;
        _headingController?.addError(error, stackTrace);
      },
      onDone: () => _nativeHeading = null,
    );
  }

  void _stopNativeHeading() {
    // إلغاء واشتراك متعاقبان في اللحظة نفسها (إعادة استماع
    // الورقة مثلاً) قد يصل إلغاؤهما بعد اشتراك الجديد؛
    // ما دام مستمع حاضر فالحساس لا يقف.
    if (_headingController?.hasListener ?? false) {
      return;
    }
    unawaited(_nativeHeading?.cancel());
    _nativeHeading = null;
  }

  /// التيار الأصلي مع إعادة محاولة ما دامت القناة لم تسجل
  /// بعد (مهلة ما بعد أول إطار). خطأ «لا حساس» من المعالج
  /// يصل الواجهة كما هو فتقول ذلك بصدق ولا تدور في حلقة.
  Stream<HeadingReading> _nativeHeadingStream() async* {
    for (var attempt = 0; attempt < 10; attempt++) {
      try {
        yield* _heading
            .receiveBroadcastStream(<String, Object?>{
              'latitude': _headingLatitude,
              'longitude': _headingLongitude,
            })
            .map(_parseHeading)
            .where((HeadingReading? reading) => reading != null)
            .cast<HeadingReading>();
        return;
      } on MissingPluginException {
        if (attempt == 9) {
          rethrow;
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
  }

  HeadingReading? _parseHeading(Object? event) {
    // الصيغة الحالية خريطة {heading, accuracy}، والعدد
    // وحده صيغة قديمة تقبل احتياطاً بلا دقة معروفة.
    if (event is num && event.isFinite) {
      return HeadingReading(degrees: normalizeDegrees(event.toDouble()));
    }
    if (event is Map) {
      final Object? heading = event['heading'];
      final Object? accuracy = event['accuracy'];
      if (heading is num && heading.isFinite) {
        return HeadingReading(
          degrees: normalizeDegrees(heading.toDouble()),
          accuracy: accuracy is num ? accuracy.toInt() : -1,
        );
      }
    }
    return null;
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

/// استقبال القبلة بتخلفية: الدخول ضمن 3 درجات والخروج بعد
/// 5، فلا يومض اللون والاهتزاز على حافة السماحية مع ضجيج
/// الحساس، ولا يهتز الهاتف إلا لحظة الدخول الحقيقية.
bool alignedWithHysteresis({
  required bool wasAligned,
  required double headingDegrees,
  required double qiblaDegrees,
}) {
  final double delta = shortestAngleDelta(headingDegrees, qiblaDegrees).abs();
  return wasAligned ? delta <= 5 : delta <= 3;
}

/// كم بقي على المستخدم أن يدور موقّعاً: موجب يعني القبلة
/// يمين وجهه فيدور يميناً، وسالب يعني يساراً.
double qiblaRelativeDegrees({
  required double headingDegrees,
  required double qiblaDegrees,
}) =>
    shortestAngleDelta(headingDegrees, qiblaDegrees);

/// اتجاه وجه الهاتف من مصفوفة دوران أندرويد (9 قيم، صفوف)
/// كما يحسبه المعالج الأصلي تماماً، مكتوباً هنا ليختبر.
///
/// المصفوفة تحول محاور الهاتف إلى العالم (شرق، شمال، أعلى).
/// اتجاه أعلى الشاشة هو العمود الثاني، واتجاه ظهر الهاتف
/// عكس العمود الثالث. الهاتف مسطحاً يكون إسقاط الأعلى على
/// الأفق كاملاً وإسقاط الظهر صفراً، وقائماً في اليد ينعكس
/// الأمر وينهار سمت الأعلى وحده (وهو سبب عطل سابق: بوصلة
/// لا تحدد والهاتف قائم). نأخذ الإسقاط الأقوى أفقاً؛ وعند
/// ميل 45 درجة يتفق السمتان، فالانتقال بينهما بلا قفزة.
double headingFromRotationMatrix(List<double> r) {
  assert(r.length == 9);
  final double topEast = r[1];
  final double topNorth = r[4];
  final double backEast = -r[2];
  final double backNorth = -r[5];
  final double topStrength = topEast * topEast + topNorth * topNorth;
  final double backStrength = backEast * backEast + backNorth * backNorth;
  final double east = topStrength >= backStrength ? topEast : backEast;
  final double north = topStrength >= backStrength ? topNorth : backNorth;
  return normalizeDegrees(math.atan2(east, north) * 180 / math.pi);
}
