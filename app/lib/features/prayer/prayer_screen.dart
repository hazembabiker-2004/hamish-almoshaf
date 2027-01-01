import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show HijriDate, formatGregorianAr;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart'
    show ltrIsolate;
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';
import 'package:hamish_almushaf/features/prayer/widgets/adhan_picker_sheet.dart';
import 'package:hamish_almushaf/features/prayer/widgets/prayer_clock.dart';
import 'package:hamish_almushaf/features/prayer/widgets/prayer_times_layouts.dart';
import 'package:hamish_almushaf/features/prayer/widgets/prayer_widget_card.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_sheet.dart';
import 'package:hamish_almushaf/features/prayer_share/prayer_share.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// شاشة المواقيت بترتيب أولوية ظاهر: المدينة والتاريخ
/// الهجري ومدخلا القبلة والمشاركة أعلى الصفحة، ثم بطل
/// الصلاة القادمة، ثم قبلة مبكرة حية، ثم مواقيت اليوم
/// بأجراسها، ثم الأذان والمدينة وطريقة الحساب، وشكل
/// الساعة ووضعية المواقيت في ورقة من الأسفل عند الحاجة.
/// مربوطة بالحساب المحلي الحقيقي: بطل الصلاة القادمة
/// بعدّ تنازلي حيّ من ساعة الجهاز، مواقيت اليوم لمدينة مختارة
/// (الخرطوم افتراضياً) بطريقة حساب وعامل عصر يختارهما المستخدم
/// ويحفظان على هاتفه، بطاقات الصلوات والشروق بأجراس تنبيه تعمل،
/// وقبلة ببطاقة موجزة تفتح ورقة من أسفل الشاشة بحركة سلسة
/// فيها بوصلة حية بحساس الاتجاه وكعبة ثلاثية الأبعاد تدور
/// معه ودرجة ومسافة محسوبتين محلياً، وبطاقة القبلة نفسها
/// حية ما دامت الشاشة ظاهرة،
/// وزر موقع دقيق لا يطلب الإذن إلا بضغط المستخدم فتصير
/// المواقيت والقبلة من موضعه، وبديل مدينة يدوي دائم. على بنية أنصت وداوِم: الصلاة القادمة وعدّها أول ما يرى،
/// وشريط مواقيت اليوم وتقدم الوقت نحوها في البطل نفسه، وكل
/// الحساب على الهاتف.
class PrayerScreen extends StatefulWidget {
  const PrayerScreen({
    super.key,
    this.citiesRepository,
    this.onOpenCalendar,
    this.locationService,
  });

  /// مستودع المدن الحقيقي يمرره الهيكل؛ بلا تمرير ينشأ هنا.
  final CitiesRepository? citiesRepository;

  /// خدمة الموقع الدقيق؛ تمرر في الاختبارات، وبلا تمرير
  /// تنشأ خدمة المنصة الحقيقية هنا.
  final PreciseLocationService? locationService;

  /// فتح التقويم الهجري والمناسبات، يمرره الهيكل.
  final VoidCallback? onOpenCalendar;

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  static const String _cityKey = 'hamish_prayer_city';
  static const String _methodKey = 'hamish_prayer_method';
  static const String _asrKey = 'hamish_prayer_asr_factor';
  static const String _alertsKey = 'hamish_prayer_alerts';
  static const String _clockDesignKey = 'hamish_prayer_clock_design';
  static const String _timesLayoutKey = 'hamish_prayer_times_layout';

  late final CitiesRepository _citiesRepository =
      widget.citiesRepository ?? createCitiesRepository();
  late final PreciseLocationService _locationService =
      widget.locationService ?? PlatformPreciseLocationService();

  Timer? _timer;
  StreamSubscription<HeadingReading>? _headingSubscription;
  double? _headingLatitude;
  double? _headingLongitude;
  double? _heading;
  bool _needsCalibration = false;
  bool _sensorUnavailable = false;
  HeadingReading? _headingReading;
  PrayerClockDesign _clockDesign = PrayerClockDesign.kiswaDial;
  PrayerTimesLayout _timesLayout = PrayerTimesLayout.rows;
  PreciseLocationStatus? _lastLocationStatus;
  bool _screenVisible = false;
  DateTime _now = DateTime.now();
  bool _loading = true;
  bool _failed = false;
  List<City> _cities = const <City>[];
  City? _city;
  bool _usingPreciseLocation = false;
  bool _locationBusy = false;
  String? _locationNote;
  CalculationMethod _method = CalculationMethod.egyptian;
  int _asrFactor = 1;
  final Set<String> _alertsOn = <String>{
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  };

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      // الصفحة المخفية خلف باب آخر لا تحدّث عدّادها (ع-7).
      if (mounted && TickerMode.of(context)) {
        setState(() => _now = DateTime.now());
      }
    });
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // الشاشة المخفية خلف باب آخر لا تشغّل حساساً (ع-7).
    _screenVisible = TickerMode.of(context);
    _syncHeadingSubscription();
  }

  /// بوصلة البطاقة حية ما دامت الشاشة ظاهرة ومدينة مختارة؛
  /// الاشتراك مشترك مع ورقة القبلة عبر الخدمة نفسها فلا
  /// يتنازعان قناة الحساس، وإخفاء الشاشة يوقفه.
  void _syncHeadingSubscription() {
    final City? city = _city;
    if (!_screenVisible || city == null) {
      unawaited(_headingSubscription?.cancel());
      _headingSubscription = null;
      _headingLatitude = null;
      _headingLongitude = null;
      return;
    }
    // تغير التبعيات وحده (حجم أو خط أو ظهور) ليس سبباً
    // لإلغاء اشتراك حي وإعادة بنائه؛ الاشتراك نفسه يبقى
    // ما دامت المدينة نفسها، فلا اهتزاز في قناة الحساس.
    if (_headingSubscription != null &&
        _headingLatitude == city.latitude &&
        _headingLongitude == city.longitude) {
      return;
    }
    _headingLatitude = city.latitude;
    _headingLongitude = city.longitude;
    unawaited(_headingSubscription?.cancel());
    _headingSubscription = _locationService
        .headingStream(latitude: city.latitude, longitude: city.longitude)
        .listen(
      (HeadingReading reading) {
        if (!mounted) {
          return;
        }
        final double? shown = _heading;
        final bool moved = shown == null ||
            shortestAngleDelta(shown, reading.degrees).abs() >= 0.3;
        final double? shownTilt = _headingReading?.tiltDegrees;
        final bool tiltMoved = reading.tiltDegrees != null &&
            (shownTilt == null ||
                (reading.tiltDegrees! - shownTilt).abs() >= 2);
        if (moved ||
            tiltMoved ||
            _sensorUnavailable ||
            reading.needsCalibration != _needsCalibration ||
            reading.accuracy != _headingReading?.accuracy) {
          setState(() {
            _heading = reading.degrees;
            _needsCalibration = reading.needsCalibration;
            _sensorUnavailable = false;
            _headingReading = reading;
          });
        }
      },
      onError: (Object _) {
        // لا حساس: البطاقة تقول ذلك بصدق وتعرض البديل
        // اليدوي في الورقة. تصفّر علامة المدينة كي تعيد
        // مزامنة لاحقة المحاولة، والمقبض يبقى لإلغائه.
        _headingLatitude = null;
        _headingLongitude = null;
        if (mounted && (!_sensorUnavailable || _heading != null)) {
          setState(() {
            _heading = null;
            _needsCalibration = false;
            _sensorUnavailable = true;
            _headingReading = null;
          });
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_headingSubscription?.cancel());
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final cities = await loadCities(_citiesRepository);
      String? savedCity;
      String? savedMethod;
      int? savedAsr;
      String? savedClockDesign;
      String? savedTimesLayout;
      double? preciseLatitude;
      double? preciseLongitude;
      try {
        final prefs = await SharedPreferences.getInstance()
            .timeout(const Duration(milliseconds: 300));
        savedCity = prefs.getString(_cityKey);
        savedMethod = prefs.getString(_methodKey);
        savedAsr = prefs.getInt(_asrKey);
        savedClockDesign = prefs.getString(_clockDesignKey);
        savedTimesLayout = prefs.getString(_timesLayoutKey);
        preciseLatitude = prefs.getDouble(PrayerChoiceKeys.preciseLatitude);
        preciseLongitude = prefs.getDouble(PrayerChoiceKeys.preciseLongitude);
        final List<String>? savedAlerts = prefs.getStringList(_alertsKey);
        if (savedAlerts != null) {
          _alertsOn
            ..clear()
            ..addAll(savedAlerts);
        }
      } on Object {
        // بلا تفضيلات محفوظة نبدأ بالخرطوم والطريقة المصرية.
      }
      if (!mounted) {
        return;
      }
      final double? savedLatitude = preciseLatitude;
      final double? savedLongitude = preciseLongitude;
      final bool hasPrecise = savedLatitude != null &&
          savedLongitude != null &&
          savedLatitude >= -90 &&
          savedLatitude <= 90 &&
          savedLongitude >= -180 &&
          savedLongitude <= 180;
      setState(() {
        _cities = cities;
        _usingPreciseLocation = hasPrecise;
        _city = hasPrecise
            ? City(
                nameAr: 'موقعي الحالي',
                countryAr: 'بإذن الموقع الدقيق',
                latitude: savedLatitude,
                longitude: savedLongitude,
                utcOffsetHours: DateTime.now().timeZoneOffset.inMinutes / 60,
              )
            : _pickCity(cities, savedCity);
        _method = CalculationMethod.values.firstWhere(
          (m) => m.name == savedMethod,
          orElse: () => CalculationMethod.egyptian,
        );
        _asrFactor = savedAsr == 2 ? 2 : 1;
        _clockDesign = PrayerClockDesign.fromStorage(savedClockDesign);
        _timesLayout = PrayerTimesLayout.fromStorage(savedTimesLayout);
        _loading = false;
        _failed = cities.isEmpty;
      });
      _syncHeadingSubscription();
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  /// المدينة المحفوظة إن وجدت، وإلا الخرطوم، وإلا أول مدينة.
  City? _pickCity(List<City> cities, String? saved) {
    if (cities.isEmpty) {
      return null;
    }
    for (final city in cities) {
      if ('${city.nameAr}|${city.countryAr}' == saved) {
        return city;
      }
    }
    for (final city in cities) {
      if (city.nameAr.contains('الخرطوم')) {
        return city;
      }
    }
    return cities.first;
  }

  Future<void> _remember() async {
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      final city = _city;
      if (city != null && _usingPreciseLocation) {
        await prefs.setDouble(
          PrayerChoiceKeys.preciseLatitude,
          city.latitude,
        );
        await prefs.setDouble(
          PrayerChoiceKeys.preciseLongitude,
          city.longitude,
        );
      } else if (city != null) {
        await prefs.remove(PrayerChoiceKeys.preciseLatitude);
        await prefs.remove(PrayerChoiceKeys.preciseLongitude);
        await prefs.remove(PrayerChoiceKeys.preciseAccuracy);
        await prefs.setString(_cityKey, '${city.nameAr}|${city.countryAr}');
      }
      await prefs.setString(_methodKey, _method.name);
      await prefs.setInt(_asrKey, _asrFactor);
      await prefs.setStringList(_alertsKey, _alertsOn.toList());
      await prefs.setString(_clockDesignKey, _clockDesign.name);
      await prefs.setString(_timesLayoutKey, _timesLayout.name);
    } on Object {
      // الحفظ تعذر هذه المرة؛ الاختيار يعمل في الجلسة.
    }
  }

  Future<void> _chooseCity() async {
    final chosen = await showHamishSheet<City>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      builder: (context) => _CityPicker(
        cities: _cities,
        selected: _city,
      ),
    );
    if (chosen != null && mounted) {
      setState(() {
        _city = chosen;
        _usingPreciseLocation = false;
        _locationNote = null;
      });
      _syncHeadingSubscription();
      unawaited(_remember());
    }
  }

  /// تطبيق موقع دقيق منحه المستخدم: المواقيت والقبلة منه،
  /// ويحفظ على هاتفه وحده حتى تقرأه الإشعارات والودجتات.
  Future<void> _applyPreciseLocation(
    City city,
    PreciseLocationResult result,
  ) async {
    if (!mounted) {
      return;
    }
    setState(() {
      _city = city;
      _usingPreciseLocation = true;
      _locationNote = null;
    });
    _syncHeadingSubscription();
    try {
      final prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      final double? accuracy = result.accuracyMeters;
      if (accuracy != null) {
        await prefs.setDouble(PrayerChoiceKeys.preciseAccuracy, accuracy);
      }
    } on Object {
      // الحفظ تعذر هذه المرة؛ الموقع يعمل في الجلسة.
    }
    await _remember();
  }

  /// زر الموقع الدقيق في بطاقة المدينة: موضع طلب الإذن
  /// الوحيد هنا، بضغط المستخدم بعد الشرح المكتوب بجانبه.
  Future<void> _requestPreciseLocation() async {
    if (_locationBusy) {
      return;
    }
    setState(() {
      _locationBusy = true;
      _locationNote = null;
    });
    final PreciseLocationResult result =
        await _locationService.requestPreciseLocation();
    if (!mounted) {
      return;
    }
    _lastLocationStatus = result.status;
    final City? preciseCity = result.toCity();
    if (preciseCity != null) {
      await _applyPreciseLocation(preciseCity, result);
      if (mounted) {
        setState(() {
          _locationBusy = false;
          _locationNote = result.isPrecise
              ? 'حُدّد موقعك الدقيق، وصارت المواقيت والقبلة منه.'
              : 'منحت الموقع التقريبي فقط، فالمواقيت والقبلة '
                  'منه تقريباً؛ للدقة الكاملة اختر «دقيق» عند '
                  'طلب الإذن أو من إعدادات هاتفك.';
        });
      }
      return;
    }
    setState(() {
      _locationBusy = false;
      _locationNote = switch (result.status) {
        PreciseLocationStatus.denied =>
          'لم تمنح إذن الموقع، ولا بأس؛ مدينتك اليدوية تبقى '
              'كما هي للمواقيت والقبلة.',
        PreciseLocationStatus.deniedForever =>
          'إذن الموقع مرفوض نهائياً الآن؛ غيّره من إعدادات '
              'هاتفك إن أردت، أو ابق على مدينتك اليدوية.',
        PreciseLocationStatus.serviceOff =>
          'خدمة الموقع مطفأة على هاتفك؛ شغّلها إن أردت، '
              'أو ابق على مدينتك اليدوية.',
        _ => 'تعذر تحديد موقعك الآن؛ مدينتك اليدوية تبقى '
            'كما هي للمواقيت والقبلة.',
      };
    });
  }

  /// ورقة القبلة من أسفل الشاشة، وبديلها اليدوي يعود هنا.
  Future<void> _openQiblaSheet() async {
    final City? city = _city;
    if (city == null) {
      return;
    }
    final QiblaSheetAction? action = await showQiblaSheet(
      context,
      city: city,
      usingPreciseLocation: _usingPreciseLocation,
      locationService: _locationService,
      onPreciseLocation: _applyPreciseLocation,
    );
    if (action == QiblaSheetAction.manualCity && mounted) {
      await _chooseCity();
    }
  }

  /// شكل الساعة ووضعية المواقيت في ورقة من الأسفل عند
  /// الحاجة، لا في قلب الصفحة؛ الاختيار يطبق فوراً على
  /// الصفحة خلف الورقة ويحفظ على الهاتف.
  Future<void> _openDisplaySheet(
    PrayerEntry next,
    List<PrayerEntry> today,
    double? clockProgress,
  ) {
    return showHamishSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setSheetState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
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
                      _DisplayChooserCard(
                        clockDesign: _clockDesign,
                        timesLayout: _timesLayout,
                        now: _now,
                        next: next,
                        entries: today,
                        progress: clockProgress,
                        onClockDesign: (PrayerClockDesign design) {
                          setState(() => _clockDesign = design);
                          setSheetState(() {});
                          unawaited(_remember());
                        },
                        onTimesLayout: (PrayerTimesLayout layout) {
                          setState(() => _timesLayout = layout);
                          setSheetState(() {});
                          unawaited(_remember());
                        },
                      ),
                      const SizedBox(height: 14),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 54),
                        child: FilledButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.mosque,
                            foregroundColor: AppColors.paper,
                            textStyle: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('تم'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  void _sharePrayers(
    BuildContext context,
    List<PrayerEntry> today,
    PrayerEntry next,
    PrayerEntry? initial,
  ) {
    final city = _city;
    if (city == null) return;
    unawaited(
      showPrayerShareSheet(
        context,
        entries: today,
        cityName: city.nameAr,
        countryName: city.countryAr,
        date: _now,
        methodName: _method.nameAr,
        highlightName: next.at.day == _now.day ? next.name : null,
        initialEntry: initial,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final city = _city;
    if (_loading || _failed || city == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: PrayerWidgetCard(
              title: 'مواقيت الصلاة',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _failed
                        ? 'تعذر تجهيز المواقيت على هاتفك، حاول مرة أخرى.'
                        : 'لحظة هادئة… جارٍ تجهيز المواقيت على هاتفك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.7,
                      color: AppColors.ink,
                    ),
                  ),
                  if (_failed) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 56,
                      child: FilledButton(
                        onPressed: () => unawaited(_load()),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.mosque,
                          foregroundColor: AppColors.paper,
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('إعادة المحاولة'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final today = computePrayerDay(
      city: city,
      date: _now,
      method: _method,
      asrFactor: _asrFactor,
    );
    final tomorrow = computePrayerDay(
      city: city,
      date: _now.add(const Duration(days: 1)),
      method: _method,
      asrFactor: _asrFactor,
    );
    final next = nextPrayerEntry(_now, today, tomorrow);
    final qiblaDegrees = qiblaDegreesFor(city);
    // تقدم الوقت من الصلاة السابقة إلى القادمة لقوس المحراب.
    PrayerEntry? previousPrayer;
    for (final PrayerEntry entry in today.where((e) => e.isPrayer)) {
      if (entry.at.isBefore(_now)) {
        previousPrayer = entry;
      }
    }
    double? clockProgress;
    if (previousPrayer != null) {
      final int span = next.at.difference(previousPrayer.at).inSeconds;
      if (span > 0) {
        clockProgress = (_now.difference(previousPrayer.at).inSeconds / span)
            .clamp(0.0, 1.0);
      }
    }
    void toggleAlert(PrayerEntry entry) {
      setState(() {
        if (_alertsOn.contains(entry.name)) {
          _alertsOn.remove(entry.name);
        } else {
          _alertsOn.add(entry.name);
        }
      });
      unawaited(_remember());
    }

    final settingsCard = PrayerWidgetCard(
      title: 'المدينة وطريقة الحساب',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: OutlinedButton(
              onPressed: () => unawaited(_chooseCity()),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosque,
                side: BorderSide(color: AppColors.mosque, width: 1.4),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(
                _usingPreciseLocation
                    ? 'الموقع: موقعي الحالي · اختيار مدينة يدوياً'
                    : 'المدينة: ${city.nameAr}، ${city.countryAr} · تغيير المدينة',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton.icon(
              onPressed: _locationBusy
                  ? null
                  : () => unawaited(_requestPreciseLocation()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: _locationBusy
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
                _locationBusy
                    ? 'جارٍ تحديد موقعك…'
                    : _usingPreciseLocation
                        ? 'حدّث موقعي الدقيق'
                        : 'استخدم موقعي الدقيق',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'بضغط الزر نطلب إذن موقعك مرة واحدة للمواقيت '
            'والقبلة من موضعك. يبقى على هاتفك وحده، وتستطيع '
            'رفضه والبقاء على مدينتك.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13.5,
              height: 1.7,
              fontWeight: FontWeight.w600,
              color: AppColors.goldDark,
            ),
          ),
          if (_locationNote != null) ...[
            const SizedBox(height: 8),
            Text(
              _locationNote!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.7,
                fontWeight: FontWeight.w800,
                color: AppColors.mosque,
              ),
            ),
          ],
          if (_lastLocationStatus == PreciseLocationStatus.deniedForever ||
              _lastLocationStatus == PreciseLocationStatus.serviceOff) ...[
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: OutlinedButton(
                onPressed: () => unawaited(
                  _locationService.openLocationSettings(),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.mosque,
                  side: BorderSide(color: AppColors.mosque, width: 1.4),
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
          const SizedBox(height: 14),
          Text(
            'طريقة الحساب',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final method in CalculationMethod.values)
                _ChoiceChip(
                  label: method.nameAr,
                  selected: _method == method,
                  onTap: () {
                    setState(() => _method = method);
                    unawaited(_remember());
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'حساب العصر',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ChoiceChip(
                label: 'الجمهور: ظل المثل',
                selected: _asrFactor == 1,
                onTap: () {
                  setState(() => _asrFactor = 1);
                  unawaited(_remember());
                },
              ),
              _ChoiceChip(
                label: 'الحنفية: ظل المثلين',
                selected: _asrFactor == 2,
                onTap: () {
                  setState(() => _asrFactor = 2);
                  unawaited(_remember());
                },
              ),
            ],
          ),
        ],
      ),
    );

    final timesColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: PrayerWidgetHeader(title: 'مواقيت اليوم'),
            ),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: () => _sharePrayers(context, today, next, null),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                minimumSize: const Size(0, 52),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: const Icon(Icons.share_outlined, size: 20),
              label: const Text('تنزيل ومشاركة المواقيت'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 12),
          child: Text(
            'مواقيت ${city.nameAr} بطريقة ${_method.nameAr}. '
            'الجرس بجانب كل وقت لتنبيهه، والمشاركة بجانبه '
            'لصورته.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.65,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ),
        if (_timesLayout == PrayerTimesLayout.rows)
          for (final entry in today)
            _PrayerRow(
              entry: entry,
              isNext: entry.name == next.name && entry.at.day == _now.day,
              passed: entry.at.isBefore(_now),
              alertOn: _alertsOn.contains(entry.name),
              onShare: () => _sharePrayers(context, today, next, entry),
              onToggleAlert: entry.isPrayer ? () => toggleAlert(entry) : null,
            )
        else
          PrayerTimesView(
            layout: _timesLayout,
            entries: today,
            now: _now,
            nextName: next.name,
            nextIsToday: next.at.day == _now.day,
            alertsOn: _alertsOn,
            onToggleAlert: toggleAlert,
            onShare: (PrayerEntry entry) =>
                _sharePrayers(context, today, next, entry),
          ),
      ],
    );

    // قبلة مبكرة قريبة لا مدفونة أسفل تمرير طويل: بوصلة
    // حية مدمجة ودرجة بطل واحدة وزر الورقة الكاملة.
    final qiblaCard = PrayerWidgetCard(
      title: 'القبلة',
      icon: HamishIcon.kaaba,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              QiblaCompass(
                degrees: qiblaDegrees,
                directionName: qiblaDirectionName(qiblaDegrees),
                headingDegrees: _heading,
                tiltDegrees: _headingReading?.tiltDegrees,
                size: 132,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${qiblaDegrees.round()}°',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 40,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    Text(
                      'من الشمال نحو '
                      '${qiblaDirectionName(qiblaDegrees)} من '
                      '${city.nameAr} · إلى الكعبة نحو '
                      '${qiblaDistanceKmFor(city).round()} كم',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14.5,
                        height: 1.6,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _heading != null
                          ? 'الحساس حي، والكعبة تدور مع هاتفك'
                          : _sensorUnavailable
                              ? 'لا حساس اتجاه على هذا الهاتف؛ '
                                  'البديل اليدوي في الورقة'
                              : 'جارٍ تشغيل حساس الاتجاه…',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: _heading == null
                            ? AppColors.goldDark
                            : AppColors.mosque,
                      ),
                    ),
                    if (_needsCalibration) ...[
                      const SizedBox(height: 6),
                      Text(
                        _headingReading?.calibrationReasonAr ??
                            'حساس الاتجاه يحتاج معايرة: حرّك الهاتف على شكل ثمانية '
                                'بعيداً عن الحديد.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.6,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton.icon(
              onPressed: () => unawaited(_openQiblaSheet()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: const Icon(Icons.explore_outlined),
              label: const Text('افتح بوصلة القبلة الحية'),
            ),
          ),
        ],
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              // ترتيب الأولوية ظاهر: مدينة وتاريخ ومداخل،
              // بطل القادمة، قبلة مبكرة، مواقيت، أذان،
              // مدينة وطريقة، تخصيص العرض، تقويم.
              final Widget header = PrayerWidgetCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        HamishIconView(
                          icon: HamishIcon.minaret,
                          size: 40,
                          color: AppColors.mosque,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  _usingPreciseLocation
                                      ? 'موقعي الحالي'
                                      : '${city.nameAr}، ${city.countryAr}',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 30,
                                    height: 1.25,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.mosqueDark,
                                  ),
                                ),
                              ),
                              Text(
                                '${HijriDate.fromGregorian(_now).formatAr()}'
                                ' · ${formatGregorianAr(_now, withWeekday: false)}',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () => unawaited(_chooseCity()),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.mosque,
                            side: BorderSide(
                              color: AppColors.mosque,
                              width: 1.4,
                            ),
                            minimumSize: const Size(0, 52),
                            textStyle: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('تغيير المدينة'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => unawaited(_openQiblaSheet()),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.mosque,
                              foregroundColor: AppColors.paper,
                              minimumSize: const Size.fromHeight(56),
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.explore_outlined),
                            label: Text(
                              'القبلة ${qiblaDegrees.round()}°',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _sharePrayers(context, today, next, null),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.mosqueDark,
                              side: BorderSide(
                                color: AppColors.goldDark,
                                width: 1.4,
                              ),
                              minimumSize: const Size.fromHeight(56),
                              textStyle: const TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('تنزيل ومشاركة'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
              final Widget hero = PrayerWidgetCard(
                title: 'الصلاة القادمة',
                child: Column(
                  children: [
                    PrayerClock(
                      design: _clockDesign,
                      now: _now,
                      next: next,
                      entries: today,
                      progress: clockProgress,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'في ${city.nameAr} · ساعة بنظام ١٢ '
                      'بتصميم ${_clockDesign.nameAr}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _DayStrip(
                      entries: today,
                      nextName: next.name,
                      nextDay: next.at.day,
                      now: _now,
                    ),
                  ],
                ),
              );
              final Widget adhanCard = PrayerWidgetCard(
                title: 'أذان وقت الصلاة',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'مكة والمدينة والقدس أولاً. اختر مؤذناً '
                      'فينزّل صوته مرة واحدة، ثم يؤذن عند كل '
                      'صلاة بلا إنترنت.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.65,
                        fontWeight: FontWeight.w600,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => showAdhanPickerSheet(
                        context,
                        city: city,
                        method: _method,
                        asrFactor: _asrFactor,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mosque,
                        foregroundColor: AppColors.paper,
                        minimumSize: const Size.fromHeight(54),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('اختيار المؤذن وتفعيل الأذان'),
                    ),
                  ],
                ),
              );
              final Widget displayButton = ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: OutlinedButton.icon(
                  onPressed: () => unawaited(
                    _openDisplaySheet(next, today, clockProgress),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    backgroundColor: AppColors.paperWarm,
                    side: BorderSide(color: AppColors.gold, width: 1.5),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: HamishIconView(
                    icon: HamishIcon.settings,
                    size: 26,
                    color: AppColors.mosque,
                  ),
                  label: const Text('شكل الساعة ووضعية المواقيت'),
                ),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 14),
                  hero,
                  const SizedBox(height: 14),
                  qiblaCard,
                  const SizedBox(height: 18),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: timesColumn),
                        const SizedBox(width: 24),
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              adhanCard,
                              const SizedBox(height: 14),
                              settingsCard,
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    timesColumn,
                    const SizedBox(height: 14),
                    adhanCard,
                    const SizedBox(height: 14),
                    settingsCard,
                  ],
                  const SizedBox(height: 14),
                  displayButton,
                  if (widget.onOpenCalendar != null) ...[
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: OutlinedButton.icon(
                        onPressed: widget.onOpenCalendar,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          backgroundColor: AppColors.paperWarm,
                          side: BorderSide(
                            color: AppColors.gold,
                            width: 1.5,
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: HamishIconView(
                          icon: HamishIcon.star,
                          size: 26,
                          color: AppColors.mosque,
                        ),
                        label: Text(
                          'التقويم الهجري والمناسبات · '
                          '${HijriDate.fromGregorian(_now).formatAr(withWeekday: false)}',
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// شريط مواقيت اليوم في بطل الصلاة القادمة على بنية داوِم:
/// كل وقت باسمه وساعته، والقادمة مميزة، وما مضى باهت بعلامة،
/// وشريط تقدم الوقت من الصلاة السابقة إلى القادمة.
class _DayStrip extends StatelessWidget {
  const _DayStrip({
    required this.entries,
    required this.nextName,
    required this.nextDay,
    required this.now,
  });

  final List<PrayerEntry> entries;
  final String nextName;
  final int nextDay;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    PrayerEntry? previous;
    PrayerEntry? next;
    for (final PrayerEntry entry in entries.where((e) => e.isPrayer)) {
      if (entry.at.isBefore(now)) {
        previous = entry;
      }
      if (entry.name == nextName && entry.at.day == now.day) {
        next = entry;
      }
    }
    double? progress;
    if (previous != null && next != null) {
      final int span = next.at.difference(previous.at).inSeconds;
      if (span > 0) {
        progress =
            (now.difference(previous.at).inSeconds / span).clamp(0.0, 1.0);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final PrayerEntry entry in entries)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: entry.name == nextName && nextDay == now.day
                      ? AppColors.mosque
                      : AppColors.mist.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Text(
                  '${entry.at.isBefore(now) ? '✓ ' : ''}'
                  '${entry.name} ${ltrIsolate(entry.clockLabel)}',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: entry.name == nextName && nextDay == now.day
                        ? AppColors.paper
                        : AppColors.mosqueDark.withValues(
                            alpha: entry.at.isBefore(now) ? 0.65 : 1),
                  ),
                ),
              ),
          ],
        ),
        if (progress != null && previous != null && next != null) ...[
          const SizedBox(height: 12),
          Semantics(
            label: 'مضى ${(progress * 100).round()} بالمئة من الوقت '
                'بين ${previous.name} و${next.name}',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: AppColors.mist,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.mosque),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'من ${previous.name} إلى ${next.name}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ],
      ],
    );
  }
}

/// شريحة اختيار بأسلوب شرائح الأذكار نفسه وهدف لمس كبير.
class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 112),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
                    ),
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

/// قائمة المدن من الأسفل ببحث مكتوب وأهداف لمس كبيرة.
class _CityPicker extends StatefulWidget {
  const _CityPicker({required this.cities, required this.selected});

  final List<City> cities;
  final City? selected;

  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  String _query = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim();
    final visible = query.isEmpty
        ? widget.cities
        : widget.cities
            .where(
              (c) => c.nameAr.contains(query) || c.countryAr.contains(query),
            )
            .toList();
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'اختر مدينتك',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 17,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  labelText: 'بحث في المدن',
                  hintText: 'ابحث باسم المدينة أو البلد',
                  hintStyle: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    color: AppColors.goldDark,
                  ),
                  border: const OutlineInputBorder(),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.mosque, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: _query.trim().isEmpty
                      ? null
                      : () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    side: BorderSide(
                      color: AppColors.goldDark,
                      width: 1.4,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('امسح بحث المدن'),
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  'المدن المعروضة الآن ${visible.length} مدينة.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: visible.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'لا مدينة بهذا الاسم في القائمة.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final city = visible[index];
                          final selectedCity = widget.selected;
                          final selected = selectedCity != null &&
                              city.nameAr == selectedCity.nameAr &&
                              city.countryAr == selectedCity.countryAr;
                          return Semantics(
                            button: true,
                            selected: selected,
                            label: '${city.nameAr}، ${city.countryAr}'
                                '${selected ? ", مختارة الآن" : ""}',
                            child: ExcludeSemantics(
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(city),
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 60),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.mist
                                        : AppColors.paper,
                                    border: Border(
                                      bottom: BorderSide(color: AppColors.gold),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${city.nameAr}، ${city.countryAr}',
                                          style: TextStyle(
                                            fontFamily: 'IBMPlexSansArabic',
                                            fontSize: 17,
                                            fontWeight: selected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                      if (selected)
                                        HamishIconView(
                                          icon: HamishIcon.check,
                                          size: 24,
                                          color: AppColors.mosque,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.entry,
    required this.isNext,
    required this.passed,
    required this.alertOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final PrayerEntry entry;
  final bool isNext;
  final bool passed;
  final bool alertOn;
  final VoidCallback? onToggleAlert;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 68),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: isNext ? AppColors.mist : AppColors.paper,
        border: Border.all(
          color: isNext
              ? AppColors.mosque
              : AppColors.night
                  ? AppColors.gold
                  : PrayerWidgetCard.widgetGold,
          width: isNext ? 1.8 : 1.5,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // صف واحد ما اتسع، وتكديس عند الضيق أو خط نظام كبير:
          // زر المشاركة بجانب الجرس كان يفيض بالصف (18px عند
          // 280 وخط 200%)، فلا يقص اسم ولا وقت ولا يصغر هدف
          // لمس عن 56 في أي وضع.
          final bool stacked = constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(1) > 1.3;
          final Widget nameColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.name,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: isNext ? AppColors.mosqueDark : AppColors.ink,
                ),
              ),
              Text(
                isNext
                    ? 'الصلاة القادمة'
                    : passed
                        ? entry.isPrayer
                            ? 'دخل وقتها اليوم'
                            : 'شروق اليوم مضى'
                        : entry.isPrayer
                            ? 'محسوبة لمدينتك'
                            : 'علامة وقت الشروق',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          );
          final Widget timeText = Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              ltrIsolate(entry.clockLabel),
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          );
          final Widget shareButton = IconButton(
            constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
            padding: EdgeInsets.zero,
            onPressed: onShare,
            tooltip: 'تنزيل ومشاركة ${entry.name} بالصورة',
            icon: Icon(
              Icons.share_outlined,
              color: AppColors.mosqueDark,
            ),
          );
          final Widget alert = onToggleAlert != null
              ? Semantics(
                  button: true,
                  selected: alertOn,
                  label: alertOn
                      ? 'تنبيه ${entry.name} مختار ومحفوظ، اضغط لإلغاء اختياره'
                      : 'تنبيه ${entry.name} غير مختار، اضغط لاختياره وحفظه',
                  onTap: onToggleAlert,
                  child: ExcludeSemantics(
                    child: InkWell(
                      onTap: onToggleAlert,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 64, minHeight: 56),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 6),
                        decoration: BoxDecoration(
                          color:
                              alertOn ? AppColors.paperWarm : AppColors.paper,
                          border: Border.all(color: AppColors.goldDark),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            DrawnBell(active: alertOn),
                            Text(
                              alertOn ? 'التنبيه مختار' : 'التنبيه غير مختار',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.goldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : SizedBox(
                  width: 64,
                  child: Text(
                    'بلا تنبيه',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: nameColumn),
                    timeText,
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: alert),
                    const SizedBox(width: 8),
                    shareButton,
                  ],
                ),
              ],
            );
          }
          return Row(
            children: [
              Expanded(flex: 3, child: nameColumn),
              timeText,
              const SizedBox(width: 6),
              // الجرس بجانب الوقت مباشرة، والمشاركة بعده.
              Flexible(flex: 2, child: alert),
              shareButton,
            ],
          );
        },
      ),
    );
  }
}

/// بطاقة تخصيص العرض: تصميم الساعة بمعاينة حقيقية مصغرة
/// لكل تصميم، ووضعية مواقيت اليوم بشرائح مكتوبة، وكل
/// اختيار يحفظ على هاتف المستخدم فور لمسه فيعود كما تركه.
class _DisplayChooserCard extends StatelessWidget {
  const _DisplayChooserCard({
    required this.clockDesign,
    required this.timesLayout,
    required this.now,
    required this.next,
    required this.entries,
    required this.progress,
    required this.onClockDesign,
    required this.onTimesLayout,
  });

  final PrayerClockDesign clockDesign;
  final PrayerTimesLayout timesLayout;
  final DateTime now;
  final PrayerEntry next;
  final List<PrayerEntry> entries;
  final double? progress;
  final ValueChanged<PrayerClockDesign> onClockDesign;
  final ValueChanged<PrayerTimesLayout> onTimesLayout;

  @override
  Widget build(BuildContext context) {
    return PrayerWidgetCard(
      title: 'شكل الساعة ووضعية المواقيت',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تصميم الساعة بنظام ١٢. المس تصميماً فيتغير '
            'فوراً ويحفظ على هاتفك.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.7,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final PrayerClockDesign design
                    in PrayerClockDesign.values) ...[
                  _ClockDesignOption(
                    design: design,
                    selected: clockDesign == design,
                    now: now,
                    next: next,
                    entries: entries,
                    progress: progress,
                    onTap: () => onClockDesign(design),
                  ),
                  const SizedBox(width: 12),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'وضعية مواقيت اليوم، والجرس بجانب كل وقت فيها.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.7,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final PrayerTimesLayout layout in PrayerTimesLayout.values)
                _ChoiceChip(
                  label: layout.nameAr,
                  selected: timesLayout == layout,
                  onTap: () => onTimesLayout(layout),
                ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: HamishMotion.durationFor(
              context,
              const Duration(milliseconds: 450),
            ),
            switchInCurve: HamishMotion.curve,
            switchOutCurve: HamishMotion.reverseCurve,
            child: Text(
              '${clockDesign.nameAr}: ${clockDesign.descriptionAr}. '
              '${timesLayout.nameAr}: ${timesLayout.descriptionAr}.',
              key: ValueKey<String>(
                '${clockDesign.name}-${timesLayout.name}',
              ),
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13.5,
                height: 1.7,
                fontWeight: FontWeight.w600,
                color: AppColors.goldDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// خيار تصميم ساعة بمعاينته الحقيقية المصغرة الثابتة،
/// واسمه مكتوباً، واختياره مميز بحد واسم دلالي.
class _ClockDesignOption extends StatelessWidget {
  const _ClockDesignOption({
    required this.design,
    required this.selected,
    required this.now,
    required this.next,
    required this.entries,
    required this.progress,
    required this.onTap,
  });

  final PrayerClockDesign design;
  final bool selected;
  final DateTime now;
  final PrayerEntry next;
  final List<PrayerEntry> entries;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'تصميم الساعة ${design.nameAr}، ${design.descriptionAr}'
          '${selected ? '، مختار الآن' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: HamishMotion.durationFor(
              context,
              const Duration(milliseconds: 450),
            ),
            curve: HamishMotion.curve,
            width: 132,
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.mist : AppColors.paper,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.mosque : AppColors.gold,
                width: selected ? 2.2 : 1.3,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 108,
                  child: Center(
                    child: PrayerClock(
                      design: design,
                      now: now,
                      next: next,
                      entries: entries,
                      progress: progress,
                      animate: false,
                      compact: true,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected) ...[
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 18,
                        color: AppColors.mosque,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        design.nameAr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
