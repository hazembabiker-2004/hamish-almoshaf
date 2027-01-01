import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';

/// ما يطلبه المستخدم من ورقة القبلة ويكمله الأب بعد إغلاقها.
enum QiblaSheetAction {
  /// اختيار مدينة يدوياً، البديل الكامل عن إذن الموقع.
  manualCity,
}

/// ورقة القبلة تصعد من أسفل الشاشة بحركة واحدة سلسة جداً:
/// انزلاق طويل بمنحنى هادئ يتباطأ عند الاستقرار، مع خفوت
/// الخلفية، فلا قفزة ولا ارتداد. مساحة الشاشة للمواقيت،
/// والقبلة ببوصلة كبيرة حية في ورقتها الخاصة.
Future<QiblaSheetAction?> showQiblaSheet(
  BuildContext context, {
  required City city,
  required bool usingPreciseLocation,
  required PreciseLocationService locationService,
  required Future<void> Function(City city, PreciseLocationResult result)
      onPreciseLocation,
}) {
  return showGeneralDialog<QiblaSheetAction>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق ورقة القبلة',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: HamishMotion.durationFor(
      context,
      HamishMotion.sheet,
    ),
    pageBuilder: (context, animation, secondaryAnimation) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: QiblaSheet(
          city: city,
          usingPreciseLocation: usingPreciseLocation,
          locationService: locationService,
          onPreciseLocation: onPreciseLocation,
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final Animation<double> curved = CurvedAnimation(
        parent: animation,
        curve: HamishMotion.curve,
        reverseCurve: HamishMotion.reverseCurve,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// محتوى ورقة القبلة: بوصلة حية بحساس الاتجاه، درجة ومسافة
/// محسوبتان محلياً، وزر موقع دقيق لا يطلب الإذن إلا بضغط
/// المستخدم بعد شرح مكتوب، وبديل مدينة يدوي دائم الحضور.
class QiblaSheet extends StatefulWidget {
  const QiblaSheet({
    super.key,
    required this.city,
    required this.usingPreciseLocation,
    required this.locationService,
    required this.onPreciseLocation,
  });

  final City city;
  final bool usingPreciseLocation;
  final PreciseLocationService locationService;
  final Future<void> Function(City city, PreciseLocationResult result)
      onPreciseLocation;

  @override
  State<QiblaSheet> createState() => _QiblaSheetState();
}

class _QiblaSheetState extends State<QiblaSheet> {
  late City _city = widget.city;
  late bool _usingPrecise = widget.usingPreciseLocation;
  StreamSubscription<HeadingReading>? _headingSubscription;
  double? _headingLatitude;
  double? _headingLongitude;
  double? _heading;
  bool _needsCalibration = false;
  HeadingReading? _headingReading;
  bool _sensorUnavailable = false;

  /// تشخيص المعالج الأصلي: الهاتف بلا حساس مغناطيسي
  /// أصلاً، فالبديل اليدوي هو الطريق لا إعادة المحاولة.
  bool _noMagneticHardware = false;

  /// اتجاه يدوي يضبطه المستخدم بالمنزلق عند غياب الحساس،
  /// فيدور القرص والكعبة معه كأنه وجه هاتفه.
  double? _manualHeading;
  bool _wasAligned = false;
  bool _busy = false;
  String? _note;
  PreciseLocationStatus? _lastStatus;

  double get _degrees => qiblaDegreesFor(_city);
  bool get _aligned => _wasAligned;

  /// الاتجاه المعروض: الحساس الحي، أو اليدوي عند غيابه.
  double? get _effectiveHeading =>
      _heading ?? (_sensorUnavailable ? _manualHeading : null);

  @override
  void initState() {
    super.initState();
    _listenHeading();
  }

  void _listenHeading({bool force = false}) {
    // اشتراك حي للمدينة نفسها يبقى كما هو؛ إعادة البناء
    // بلا سبب تهز قناة الحساس ولا تضيف شيئاً. إعادة
    // المحاولة الصريحة بعد تعذر الحساس تستثنى.
    if (!force &&
        _headingSubscription != null &&
        _headingLatitude == _city.latitude &&
        _headingLongitude == _city.longitude) {
      return;
    }
    if (force) {
      setState(() {
        _sensorUnavailable = false;
        _note = null;
      });
    }
    _headingLatitude = _city.latitude;
    _headingLongitude = _city.longitude;
    _headingSubscription?.cancel();
    // الحساس يعمل فقط والورقة مفتوحة مستمعة؛ إغلاقها يوقفه.
    _headingSubscription = widget.locationService
        .headingStream(latitude: _city.latitude, longitude: _city.longitude)
        .listen(
      (HeadingReading reading) {
        if (!mounted) {
          return;
        }
        final bool aligned = alignedWithHysteresis(
          wasAligned: _wasAligned,
          headingDegrees: reading.degrees,
          qiblaDegrees: _degrees,
        );
        if (aligned && !_wasAligned) {
          unawaited(HapticFeedback.lightImpact());
        }
        final bool calibrationChanged =
            reading.needsCalibration != _needsCalibration ||
                reading.accuracy != _headingReading?.accuracy ||
                reading.magneticDisturbance !=
                    (_headingReading?.magneticDisturbance ?? false);
        final bool alignedChanged = aligned != _wasAligned;
        _wasAligned = aligned;
        // الحساس يرسل عشرات القراءات في الثانية وإعادة
        // بناء الورقة كلها عند كل واحدة تخنق هاتفاً ضعيفاً
        // فتبدو البوصلة واقفة؛ نصف درجة خطوة كافية لأن
        // نبضة البوصلة تنعّم العرض بين القراءات.
        final double? shown = _heading;
        final bool moved = shown == null ||
            shortestAngleDelta(shown, reading.degrees).abs() >= 0.3;
        if (!moved &&
            !calibrationChanged &&
            !alignedChanged &&
            !_sensorUnavailable) {
          return;
        }
        setState(() {
          _heading = reading.degrees;
          _needsCalibration = reading.needsCalibration;
          _headingReading = reading;
          _sensorUnavailable = false;
        });
      },
      onError: (Object error) {
        // لا حساس على هذا الهاتف: البديل اليدوي الواضح
        // والإرشاد مكتوباً بصدق، ولا ادعاء أنها حية.
        _headingLatitude = null;
        _headingLongitude = null;
        bool noMagnetic = false;
        if (error is PlatformException && error.details is Map) {
          final Map<Object?, Object?> details =
              error.details! as Map<Object?, Object?>;
          noMagnetic = details['magneticField'] == false &&
              details['rotationVector'] == false &&
              details['geomagneticRotationVector'] == false;
        }
        if (mounted) {
          setState(() {
            _heading = null;
            _needsCalibration = false;
            _headingReading = null;
            _sensorUnavailable = true;
            _noMagneticHardware = noMagnetic;
            _manualHeading ??= 0;
            _wasAligned = false;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _headingSubscription?.cancel();
    super.dispose();
  }

  Future<void> _requestPrecise() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    // هذا هو موضع طلب الإذن الوحيد: ضغطة المستخدم على الزر
    // بعد الشرح المكتوب فوقه، لا عند فتح الورقة أبداً.
    final PreciseLocationResult result =
        await widget.locationService.requestPreciseLocation();
    if (!mounted) {
      return;
    }
    final City? preciseCity = result.toCity();
    if (preciseCity != null) {
      await widget.onPreciseLocation(preciseCity, result);
      if (!mounted) {
        return;
      }
      setState(() {
        _city = preciseCity;
        _usingPrecise = true;
        _busy = false;
        _lastStatus = result.status;
        _note = result.isPrecise
            ? 'حُدّد موقعك الدقيق، وصارت القبلة والمواقيت منه.'
            : 'منحت الموقع التقريبي فقط، فالقبلة والمواقيت '
                'منه تقريباً؛ للدقة الكاملة اختر «دقيق» عند '
                'طلب الإذن أو من إعدادات هاتفك.';
      });
      _listenHeading();
      return;
    }
    setState(() {
      _busy = false;
      _lastStatus = result.status;
      _note = switch (result.status) {
        PreciseLocationStatus.denied =>
          'لم تمنح إذن الموقع، ولا بأس؛ اختر مدينتك يدوياً '
              'وستبقى القبلة والمواقيت منها.',
        PreciseLocationStatus.deniedForever =>
          'إذن الموقع مرفوض نهائياً الآن؛ غيّره من إعدادات '
              'هاتفك إن أردت، أو اختر مدينتك يدوياً.',
        PreciseLocationStatus.serviceOff =>
          'خدمة الموقع مطفأة على هاتفك؛ شغّلها إن أردت، '
              'أو اختر مدينتك يدوياً.',
        _ => 'تعذر تحديد موقعك الآن؛ اختر مدينتك يدوياً '
            'وستبقى القبلة والمواقيت منها.',
      };
    });
  }

  /// معلومة واحدة لا تكرار: حالة الاستقبال أو الباقي
  /// من الدوران أو إرشاد البديل اليدوي، في سطر واحد.
  String get _statusLine {
    final double? heading = _effectiveHeading;
    if (heading == null) {
      return 'جارٍ تشغيل حساس الاتجاه… حرّك هاتفك قليلاً';
    }
    if (_heading != null && _aligned) {
      return 'أنت تستقبل القبلة الآن، تقبل الله.';
    }
    final double delta = qiblaRelativeDegrees(
      headingDegrees: heading,
      qiblaDegrees: _degrees,
    );
    if (delta.abs() <= 3) {
      return 'أنت تستقبل القبلة الآن، تقبل الله.';
    }
    final String turn = delta > 0
        ? 'باقي ${delta.abs().round()} درجة يميناً'
        : 'باقي ${delta.abs().round()} درجة يساراً';
    return _heading == null
        ? 'يدوياً: $turn من الشمال حتى يستقيم وجه الكعبة أمامك'
        : '$turn حتى يستقيم وجه الكعبة أمامك';
  }

  @override
  Widget build(BuildContext context) {
    final double width = MediaQuery.sizeOf(context).width;
    final double compassSize = math.min(width - 72, 330);
    return Material(
      color: AppColors.paper,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.94,
          maxWidth: 640,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 46,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'القبلة',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close, color: AppColors.ink),
                    ),
                  ],
                ),
                Text(
                  _usingPrecise
                      ? 'محسوبة من موقعك الحالي على هاتفك.'
                      : 'محسوبة من مدينة ${_city.nameAr} على هاتفك.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: QiblaCompass(
                    degrees: _degrees,
                    directionName: qiblaDirectionName(_degrees),
                    headingDegrees: _effectiveHeading,
                    tiltDegrees: _headingReading?.tiltDegrees,
                    size: compassSize,
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 450),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: Text(
                    _statusLine,
                    // المفتاح بحالة الإرشاد لا بنصه المتغير كل
                    // درجة، وإلا أعيدت حركة التبديل بلا توقف.
                    key: ValueKey<String>(
                      _effectiveHeading == null
                          ? 'waiting'
                          : _aligned
                              ? 'aligned'
                              : 'turn',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      height: 1.6,
                      fontWeight: FontWeight.w800,
                      color: _aligned ? AppColors.mosque : AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // درجة بطل واحدة ومعلومتها في سطر واحد،
                // بلا شرائح تكرر الدرجة والجهة والمسافة.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    '${_degrees.round()}°',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 44,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                Text(
                  'من الشمال نحو ${qiblaDirectionName(_degrees)} · '
                  'إلى الكعبة نحو ${qiblaDistanceKmFor(_city).round()} كم'
                  '${_headingReading == null ? '' : ' · ${_headingReading!.accuracyLabelAr}'}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
                if (_sensorUnavailable) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    decoration: BoxDecoration(
                      color: AppColors.paperWarm,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _noMagneticHardware
                              ? 'هاتفك بلا حساس مغناطيسي، فهذا بديلك اليدوي'
                              : 'حساس الاتجاه غير متاح الآن، فهذا بديلك اليدوي',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'اعرف الشمال حولك (شروق الشمس شرقاً مثلاً)، '
                          'ثم حرّك المنزلق حتى يطابق شمال القرص '
                          'شمالك، ووجّه أعلى هاتفك نحو الكعبة.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.65,
                            fontWeight: FontWeight.w600,
                            color: AppColors.goldDark,
                          ),
                        ),
                        Slider(
                          value: (_manualHeading ?? 0).clamp(0, 360),
                          min: 0,
                          max: 360,
                          divisions: 360,
                          label: '${(_manualHeading ?? 0).round()} درجة',
                          activeColor: AppColors.mosque,
                          onChanged: (double value) =>
                              setState(() => _manualHeading = value),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: OutlinedButton.icon(
                            onPressed: () => _listenHeading(force: true),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.mosque,
                              side: BorderSide(
                                color: AppColors.mosque,
                                width: 1.4,
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.refresh),
                            label: const Text('إعادة تشغيل حساس الاتجاه'),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
                if (_needsCalibration) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.paperWarm,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Text(
                      _headingReading?.calibrationReasonAr ??
                          'حساس الاتجاه يحتاج معايرة: حرّك الهاتف على شكل ثمانية '
                              'بعيداً عن الحديد حتى يستقر الاتجاه.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14.5,
                        height: 1.7,
                        fontWeight: FontWeight.w800,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.paperWarm,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'موقعك الدقيق لمواقيت وقبلة أدق',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'بضغط الزر نطلب إذن موقعك مرة واحدة لحساب '
                        'القبلة والمواقيت من موضعك. يبقى على هاتفك '
                        'وحده، وتستطيع رفضه واختيار مدينتك يدوياً.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          height: 1.7,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 56),
                        child: FilledButton.icon(
                          onPressed:
                              _busy ? null : () => unawaited(_requestPrecise()),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.mosque,
                            foregroundColor: AppColors.paper,
                            textStyle: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: _busy
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: AppColors.paper,
                                  ),
                                )
                              : const Icon(Icons.my_location),
                          label: Text(
                            _busy
                                ? 'جارٍ تحديد موقعك…'
                                : _usingPrecise
                                    ? 'حدّث موقعي الدقيق'
                                    : 'استخدم موقعي الدقيق',
                          ),
                        ),
                      ),
                      if (_lastStatus == PreciseLocationStatus.deniedForever ||
                          _lastStatus == PreciseLocationStatus.serviceOff) ...[
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 52),
                          child: OutlinedButton(
                            onPressed: () => unawaited(
                              widget.locationService.openLocationSettings(),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.mosque,
                              side: BorderSide(
                                color: AppColors.mosque,
                                width: 1.4,
                              ),
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: const Text('فتح إعدادات الموقع في هاتفي'),
                          ),
                        ),
                      ],
                      if (_note != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _note!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.7,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).pop(QiblaSheetAction.manualCity),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosque,
                      side: BorderSide(color: AppColors.mosque, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('اختر مدينة يدوياً بدلاً من الموقع'),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'امسك الهاتف مسطحاً أو قائماً كما يريحك؛ '
                  'البوصلة تقرأ وجهه في الحالين.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13.5,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
