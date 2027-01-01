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
/// جذر عطل «القبلة لا تحدد والكعبة لا تتفاعل» الذي
/// بقي بعد الإصلاحات السابقة: نبضة «كل ثانية» الأصلية
/// كانت داخل معالج حدث الحساس نفسه، ومتجه الدوران لا
/// يرسل حدثاً والهاتف ثابت، فصمت البث واعتبره مراقب
/// Dart ميتاً فأعاد الاستماع دورياً بلا توقف، فاهتزت
/// البوصلة أو تجمدت. الآن نبضة قلب أصلية مستقلة بمؤقت
/// تعيد آخر اتجاه كل ٨٠٠ms ما دام مستمع حاضراً، فالثبات
/// حياة لا موت. ويرسل الأصلي قيام الهاتف أيضاً فتتفاعل
/// الكعبة مع ميله. وفي الواجهة تتقدم الكعبة مع كل قراءة
/// مباشرة لا بنبضة رسم وحدها، فكتم النبضة لا يجمدها.
///
/// جذر عطل «لا حساس اتجاه» على سامسونج حازم: إعادة
/// الاستماع كل ٦٠٠ms حتى أول قراءة كانت تلغي التسجيل
/// الأصلي وتبدأه من جديد، وحساس بطيء الإقلاع يحتاج
/// أكثر من ذلك لأول حدث فيخنقه الإلغاء المتكرر ولا
/// تصل قراءة أبداً. الآن يرسل المعالج نبضة «waiting»
/// فور نجاح تسجيله، فيكف Dart عن إعادة الاستماع وينتظر
/// أول قراءة بمهلة واسعة، والمعالج نفسه يعيد التسجيل
/// بجولات بدائل إن صمت مصدره.
///
/// سبب عطل سابق أصلح هنا وفي المعالج الأصلي: قنواتنا
/// الأصلية تسجل بعد أول إطار بمهلة، فمن فتح القبلة فور
/// إقلاع التطبيق سمع خطأ «قناة غائبة» وبقيت البوصلة ميتة
/// بلا إعادة محاولة؛ وحساس الاتجاه كان يحسب سمت أعلى
/// الهاتف وحده فينهار معناه والهاتف قائم في اليد كما يمسكه
/// الناس فعلاً، ولم تكن دقة الحساس تصل الواجهة فلا يعرف
/// المستخدم أن المعايرة لازمة. ثم ثبت على الجهاز أن إعادة
/// المحاولة عند خطأ «قناة غائبة» وحدها لا تكفي: فشل تفعيل
/// قناة الأحداث قد يكون صامتاً بلا حدث ولا خطأ، فتبقى
/// البوصلة ميتة. الآن يعاد الاستماع دورياً حتى أول قراءة
/// حقيقية مع انتظار إلغاء كل سابق، ويراقب صمت الحساس
/// بعدها فيعاد التشغيل، ويحسب الاتجاه من إسقاط أعلى
/// الشاشة أو ظهر الهاتف أيهما أقوى أفقاً، وتصل الدقة إلى
/// الواجهة. المعالج الأصلي للبوصلة وحده في
/// `CompassChannelHandler` (متجه دوران وبديل تسارع
/// ومغناطيسي حي إن صمت)، وقناة الموقع كما هي.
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
  const HeadingReading({
    required this.degrees,
    this.accuracy = -1,
    this.headingAccuracyDegrees,
    this.magneticFieldMicroTesla,
    this.calibrationFlag = false,
    this.tiltDegrees,
  });

  /// اتجاه وجه الهاتف بالدرجات من الشمال الحقيقي [0, 360).
  final double degrees;

  /// دقة الحساس كما يبلغها النظام: 0 غير موثوقة، 1 منخفضة،
  /// 2 متوسطة، 3 عالية، و-1 لم يبلغها النظام بعد.
  final int accuracy;

  /// هامش خطأ الاتجاه بالدرجات كما يقدره متجه الدوران
  /// الأصلي إن أبلغه، فيعرف المستخدم دقة البوصلة برقم.
  final double? headingAccuracyDegrees;

  /// قوة المجال المغناطيسي حول الهاتف بالميكروتسلا إن
  /// أبلغها الأصلي؛ مجال الأرض نحو ٢٥..٦٥، وخارجه يعني
  /// حديداً أو مغناطيساً قريباً يشوش الاتجاه.
  final double? magneticFieldMicroTesla;

  /// علامة المعايرة الصريحة من الأصلي (دقة منخفضة أو
  /// مجال مغناطيسي مضطرب).
  final bool calibrationFlag;

  /// قيام الهاتف بالدرجات إن أبلغه الأصلي: صفر مسطحاً
  /// على ظهره و٩٠ قائماً في اليد، فتتفاعل الكعبة مع
  /// ميل الهاتف نفسه لا مع دورانه فقط.
  final double? tiltDegrees;

  /// هل المجال المغناطيسي حول الهاتف مضطرب بقرب حديد؟
  bool get magneticDisturbance {
    final double? field = magneticFieldMicroTesla;
    return field != null && (field < 20 || field > 70);
  }

  /// هل تطلب المعايرة (حركة الثمانية بعيداً عن الحديد)؟
  bool get needsCalibration =>
      calibrationFlag || accuracy == 0 || accuracy == 1 || magneticDisturbance;

  /// سبب طلب المعايرة مكتوباً، أو فارغ إن لم تطلب.
  String get calibrationReasonAr {
    if (magneticDisturbance) {
      return 'المجال المغناطيسي مضطرب ويحتاج معايرة: ابعد '
          'الهاتف عن الحديد وحرّكه على شكل ثمانية.';
    }
    if (needsCalibration) {
      return 'حساس الاتجاه يحتاج معايرة: حرّك الهاتف على '
          'شكل ثمانية بعيداً عن الحديد حتى يستقر.';
    }
    return '';
  }

  /// دقة الحساس مكتوبة للمستخدم، بهامش خطئها إن عرف.
  String get accuracyLabelAr {
    final String base = switch (accuracy) {
      3 => 'دقة الحساس عالية',
      2 => 'دقة الحساس متوسطة',
      1 => 'دقة الحساس منخفضة',
      0 => 'دقة الحساس غير موثوقة بعد',
      _ => 'دقة الحساس غير مبلغة بعد',
    };
    final double? margin = headingAccuracyDegrees;
    if (margin == null || !margin.isFinite || margin <= 0) {
      return base;
    }
    return '$base، بهامش نحو ${margin.round()} درجة';
  }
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
///
/// والمستمع الأصلي ذاتي الشفاء، وهو جذر عطل «البوصلة لا
/// تحدد من وضعية الهاتف» على جهاز حازم: قنواتنا تسجل بعد
/// أول إطار بمهلة، وفشل تفعيل قناة الأحداث قد يكون صامتاً
/// تماماً (لا حدث ولا خطأ يصل Dart، كما ثبت في قناة
/// المشغل)، فإعادة المحاولة عند خطأ «قناة غائبة» وحده
/// تترك البوصلة ميتة بلا أي إشارة. هنا يعاد الاستماع
/// دورياً حتى أول قراءة حقيقية، وكل إعادة تنتظر اكتمال
/// إلغاء سابقتها فلا يمحو إلغاء متأخر معالج رسائل
/// الاستماع الجديد، وبعد أول قراءة يراقب مؤقت صمت الحساس
/// (الأصلي ينبض كل ثانية على الأقل ولو ثبت الهاتف) فيعيد
/// التشغيل إن انقطعت القراءات. خطأ «لا حساس» الصريح من
/// الأصلي وحده يصل الواجهة فوراً بلا إعادة، فالبديل
/// الصادق لا يتأخر على جهاز بلا بوصلة فعلاً.
final class PlatformPreciseLocationService implements PreciseLocationService {
  PlatformPreciseLocationService({
    MethodChannel? locationChannel,
    EventChannel? headingChannel,
    Duration headingRetryInterval = const Duration(milliseconds: 900),
    Duration headingWatchdogTimeout = const Duration(milliseconds: 3500),
    int headingMaxAttempts = 25,
  })  : _location = locationChannel ??
            const MethodChannel('app.hamishalmushaf.quran/location'),
        _heading = headingChannel ??
            const EventChannel('app.hamishalmushaf.quran/heading'),
        _headingRetryInterval = headingRetryInterval,
        _headingWatchdogTimeout = headingWatchdogTimeout,
        _headingMaxAttempts = headingMaxAttempts;

  final MethodChannel _location;
  final EventChannel _heading;
  final Duration _headingRetryInterval;
  final Duration _headingWatchdogTimeout;
  final int _headingMaxAttempts;

  StreamController<HeadingReading>? _headingController;
  StreamSubscription<Object?>? _nativeHeading;
  Timer? _headingTimer;
  bool _headingWanted = false;
  bool _gotHeadingEvent = false;

  /// القناة الأصلية حية ومسجلة (وصلت نبضة انتظارها)؛
  /// عندها يكف إعادة الاستماع حتى لا يخنق حساس بطيء
  /// الإقلاع، وينتظر أول قراءة بمهلة واسعة.
  bool _channelAlive = false;
  int _waitingRestarts = 0;
  bool _startingNativeHeading = false;
  int _headingAttempts = 0;

  /// جيل دورة الاستماع الحالية: كل دورة أو خطأ صريح أو
  /// إيقاف يرفعه، فاشتراك كان جارياً وينتظر إلغاء سابقه
  /// يبطل نفسه ولا يحيي بثاً أعلن تعذره أو أوقف.
  int _headingGeneration = 0;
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
      onListen: _onHeadingListen,
      onCancel: _onHeadingCancel,
    );
    if (latitude != _headingLatitude || longitude != _headingLongitude) {
      _headingLatitude = latitude;
      _headingLongitude = longitude;
      if (_headingWanted) {
        // إحداثيات جديدة: انحراف مغناطيسي جديد، فيعاد تشغيل
        // المستمع الأصلي وحده والتيار المشترك لا ينقطع،
        // وتبقى آخر قراءة معروضة حتى تصل أول قراءة جديدة.
        _startNativeHeadingCycle();
      }
    } else if (_headingWanted &&
        _nativeHeading == null &&
        _headingTimer == null &&
        !_startingNativeHeading) {
      // مات المستمع الأصلي بخطأ سابق (لا حساس مثلاً) وعاد
      // مستمع واجهة يطلب: دورة محاولة جديدة بدل صمت دائم.
      _startNativeHeadingCycle();
    }
    return controller.stream;
  }

  void _onHeadingListen() {
    _headingWanted = true;
    _startNativeHeadingCycle();
  }

  void _onHeadingCancel() {
    // إلغاء واشتراك متعاقبان في اللحظة نفسها قد يصل
    // إلغاؤهما بعد اشتراك الجديد؛ ما دام مستمع حاضر
    // فالحساس لا يقف.
    if (_headingController?.hasListener ?? false) {
      return;
    }
    _headingWanted = false;
    _headingGeneration++;
    _headingTimer?.cancel();
    _headingTimer = null;
    _gotHeadingEvent = false;
    _channelAlive = false;
    _waitingRestarts = 0;
    _headingAttempts = 0;
    unawaited(_nativeHeading?.cancel());
    _nativeHeading = null;
  }

  /// دورة استماع أصلية جديدة: استماع فوري ثم إعادة دورية
  /// حتى أول قراءة حقيقية، لأن فشل التفعيل قد يكون صامتاً
  /// بلا حدث ولا خطأ. نفاد المحاولات بلا قراءة يعني قناة
  /// أو حساساً غائباً فعلاً فيعلن التعذر بصدق.
  void _startNativeHeadingCycle({bool resetWaitingRestarts = true}) {
    if (!_headingWanted) {
      return;
    }
    _gotHeadingEvent = false;
    _channelAlive = false;
    if (resetWaitingRestarts) {
      _waitingRestarts = 0;
    }
    _headingAttempts = 0;
    _headingGeneration++;
    _headingTimer?.cancel();
    unawaited(_subscribeNativeHeading());
    _headingTimer = Timer.periodic(_headingRetryInterval, (Timer timer) {
      if (!_headingWanted || _gotHeadingEvent) {
        timer.cancel();
        if (identical(_headingTimer, timer)) {
          _headingTimer = null;
        }
        return;
      }
      if (_headingAttempts >= _headingMaxAttempts) {
        timer.cancel();
        _headingTimer = null;
        unawaited(_nativeHeading?.cancel());
        _nativeHeading = null;
        _headingController?.addError(
          PlatformException(
            code: 'unavailable',
            message: 'لا حساس اتجاه',
          ),
        );
        return;
      }
      unawaited(_subscribeNativeHeading());
    });
  }

  /// استماع أصلي واحد مرتب: ينتظر اكتمال إلغاء سابقه قبل
  /// أن يبدأ، فلا يمحو إلغاء متأخر معالج رسائل القناة
  /// للاستماع الجديد فيموت البث صامتاً.
  Future<void> _subscribeNativeHeading() async {
    if (!_headingWanted ||
        _startingNativeHeading ||
        _gotHeadingEvent ||
        _channelAlive) {
      return;
    }
    _startingNativeHeading = true;
    _headingAttempts++;
    final int generation = _headingGeneration;
    final StreamSubscription<Object?>? old = _nativeHeading;
    _nativeHeading = null;
    await old?.cancel();
    _startingNativeHeading = false;
    if (!_headingWanted ||
        _gotHeadingEvent ||
        _channelAlive ||
        generation != _headingGeneration) {
      return;
    }
    _nativeHeading = _heading.receiveBroadcastStream(<String, Object?>{
      'latitude': _headingLatitude,
      'longitude': _headingLongitude,
    }).listen(
      (Object? event) {
        // قراءة من استماع سابق (انحراف مغناطيسي قديم مثلاً)
        // لا تصل الواجهة بعد بدء دورة أحدث.
        if (generation == _headingGeneration) {
          _onNativeHeadingEvent(event);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (generation == _headingGeneration) {
          _onNativeHeadingError(error, stackTrace);
        }
      },
      onDone: () {
        // أغلق الأصلي البث بعد قراءات حية: يعاد التشغيل
        // فوراً. إغلاق استماع سابق أو بعد خطأ صريح لا
        // يحيي دورة أوقفت، وقبل أول قراءة دورة إعادة
        // الاستماع الدورية جارية أصلاً.
        if (generation == _headingGeneration &&
            _headingWanted &&
            _gotHeadingEvent) {
          _nativeHeading = null;
          _startNativeHeadingCycle();
        }
      },
    );
  }

  void _onNativeHeadingEvent(Object? event) {
    // نبضة انتظار من المعالج: القناة مسجلة والحساس يقلع.
    // نكف إعادة الاستماع فوراً (كانت تخنق حساس سامسونج
    // البطيء قبل أول حدث) ونمنح أول قراءة مهلة واسعة؛
    // المعالج نفسه يبدل مصادره إن صمتت، وإن نفدت المهلة
    // أعدنا الدورة مرة واحدة ثم أعلنا التعذر بصدق.
    if (event is Map && event['waiting'] == true) {
      if (_gotHeadingEvent || _channelAlive) {
        return;
      }
      _channelAlive = true;
      _headingTimer?.cancel();
      _headingTimer = Timer(const Duration(seconds: 16), () {
        _headingTimer = null;
        if (!_headingWanted || _gotHeadingEvent) {
          return;
        }
        if (_waitingRestarts < 1) {
          _waitingRestarts++;
          _startNativeHeadingCycle(resetWaitingRestarts: false);
        } else {
          unawaited(_nativeHeading?.cancel());
          _nativeHeading = null;
          _channelAlive = false;
          _headingController?.addError(
            PlatformException(
              code: 'unavailable',
              message: 'لا حساس اتجاه',
            ),
          );
        }
      });
      return;
    }
    final HeadingReading? reading = _parseHeading(event);
    if (reading == null) {
      return;
    }
    _gotHeadingEvent = true;
    _channelAlive = false;
    _waitingRestarts = 0;
    _headingAttempts = 0;
    // مراقب الصمت: الأصلي ينبض كل ثانية على الأقل ولو
    // ثبت الهاتف، فصمت أطول من المهلة يعني بثاً ميتاً
    // يعاد تشغيله بدل بوصلة مجمدة تدعي أنها حية.
    _headingTimer?.cancel();
    _headingTimer = Timer(_headingWatchdogTimeout, () {
      _headingTimer = null;
      if (_headingWanted) {
        _startNativeHeadingCycle();
      }
    });
    _headingController?.add(reading);
  }

  void _onNativeHeadingError(Object error, StackTrace stackTrace) {
    if (error is MissingPluginException) {
      // القناة لم تسجل بعد (مهلة ما بعد أول إطار) أو
      // فشل تفعيل صامت رافقه خطأ: إعادة الاستماع الدورية
      // في الدورة هي العلاج، ولا تعذر يعلن قبل نفادها.
      return;
    }
    // خطأ صريح من الأصلي (لا حساس مثلاً): يصل الواجهة
    // فوراً بصدق ولا إعادة تدور على جهاز بلا بوصلة.
    _headingGeneration++;
    _headingTimer?.cancel();
    _headingTimer = null;
    _channelAlive = false;
    unawaited(_nativeHeading?.cancel());
    _nativeHeading = null;
    _headingController?.addError(error, stackTrace);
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
      final Object? margin = event['headingAccuracyDegrees'];
      final Object? field = event['magneticFieldMicroTesla'];
      final Object? tilt = event['tiltDegrees'];
      if (heading is num && heading.isFinite) {
        return HeadingReading(
          degrees: normalizeDegrees(heading.toDouble()),
          accuracy: accuracy is num ? accuracy.toInt() : -1,
          headingAccuracyDegrees:
              margin is num && margin.isFinite ? margin.toDouble() : null,
          magneticFieldMicroTesla:
              field is num && field.isFinite ? field.toDouble() : null,
          calibrationFlag: event['needsCalibration'] == true,
          tiltDegrees: tilt is num && tilt.isFinite ? tilt.toDouble() : null,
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
