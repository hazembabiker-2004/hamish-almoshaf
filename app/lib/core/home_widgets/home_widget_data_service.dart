/// كاتب بيانات ودجتات الشاشة الرئيسية السبعة وبذور حسابها
/// الأصلي: يجمع عند فتح التطبيق مواقيت اليوم من الحاسبة
/// والمدينة المحفوظة، والورد والحضور، وآخر موضع، وذكر
/// الفترة، وآية اليوم، والقبلة، ويكتبها عبر القناة الأصلية
/// في SharedPreferences باسم hamish_widgets بالمفاتيح نفسها
/// في HamishWidgetData.kt، فيبث الأصلي APPWIDGET_UPDATE
/// للودجتات الموجودة.
///
/// حرية التحديث: فتح التطبيق ليس شرط تحديث الودجتات. هنا
/// تكتب أيضاً بذور يعيد الأصلي الحساب منها وحده عند كل
/// تحديث (HamishWidgetNativeData وWidgetUpdateScheduler):
/// إحداثيات المدينة وطريقة الحساب وعامل العصر للمواقيت
/// والقبلة ورمضان، ودورة آيات اليوم الاثنتا عشرة كاملة،
/// وهدف الورد وأيام الحضور. والذكر يحسبه الأصلي من أصل
/// الأذكار في الحزمة، واختيار المدينة يقرؤه من اختيار
/// المواقيت المحفوظ نفسه، فتعمل الودجتات حتى قبل أول فتح
/// بعد التحديث وتستمر بعد إعادة تشغيل الهاتف.
///
/// صدق البيانات: ما لا مصدر حقيقياً له لا يكتب أصلاً فيحذف
/// مفتاحه ويعرض الودجت دعوته الصادقة لفتح التطبيق، لا بيانات
/// نموذجية. لذلك لا تاريخ هجري هنا (يحسبه الأصلي بتقويمه
/// الحسابي) ولا شرح آية ولا مفضلة قراء ولا عدّاد سبحة
/// محفوظ؛ عدّاد الذكر يبدأ من صفر بهدف تكراره الحقيقي من
/// حصن المسلم. المتبقي على الصلاة يعاد حسابه أصلياً عند
/// كل تحديث، لا عدّ ثوانٍ حيّ.
///
/// تتبع التلاوة الحي في الودجت (آية وكلمة وحرف كالمصحف)
/// لا يكتب هنا: مفاتيح `recitation_follow_*` يملكها جسر
/// المشغل الأصلي وحده (WidgetPlayerBridge و
/// WidgetLiveFollow)، يحسبها من موضع المشغل الفعلي
/// ونصوص بذرة المصحف وتوقيتات مشايخ آية بآية المخزنة
/// محلياً بنبض ٥٠٠ms أثناء التشغيل، فلا ترتبط بفتح
/// التطبيق ولا تفرغها بذرة آخر موضع هنا أثناء جلسة.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/home_widgets/app_section.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// كاتب الخريطة إلى الأصلي؛ يعيد عدد الودجتات التي حدّثت فعلاً.
typedef HomeWidgetDataWriter = Future<int> Function(
  Map<String, Object?> values,
);

/// جامع بيانات إضافي يدمج في الخريطة نفسها، لودجت رمضان
/// الذي تجمع بياناته شريحة رمضان من مواقيتها وحالتها
/// (features/ramadan/ramadan_widget_data.dart) فيبقى هذا
/// الكاتب في core بلا اعتماد على features.
typedef HomeWidgetExtraCollector = Future<Map<String, Object?>> Function();

/// آيات يوم قصيرة كاملة تدور بالأيام، بمرجعها سورة:آية؛ نصها
/// يقرأ من مستودع المصحف حرفياً لا يكتب هنا.
const List<(int, int)> ayahOfDayRefs = <(int, int)>[
  (13, 28),
  (94, 6),
  (94, 5),
  (55, 13),
  (112, 1),
  (108, 1),
  (103, 1),
  (1, 6),
  (2, 152),
  (40, 60),
  (3, 139),
  (9, 51),
];

/// مرجع آية اليوم لتاريخ ما، ثابت طوال اليوم ويدور بالأيام.
(int, int) ayahOfDayRef(DateTime day) {
  final int days = DateTime.utc(day.year, day.month, day.day)
      .difference(DateTime.utc(2026, 1, 1))
      .inDays;
  final int index = days % ayahOfDayRefs.length;
  return ayahOfDayRefs[index < 0 ? index + ayahOfDayRefs.length : index];
}

/// أرقام عربية مشرقية كما في بقية التطبيق.
String arabicDigits(Object value) {
  const List<String> digits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  return value.toString().split('').map((String ch) {
    final int? digit = int.tryParse(ch);
    return digit == null ? ch : digits[digit];
  }).join();
}

final class HomeWidgetDataService {
  HomeWidgetDataService({
    required CitiesRepository citiesRepository,
    required QuranRepository quranRepository,
    required UserRepository userRepository,
    required AdhkarRepository adhkarRepository,
    WirdRepository? wirdRepository,
    DateTime Function()? clock,
    HomeWidgetDataWriter? writer,
    MethodChannel? channel,
    HomeWidgetExtraCollector? extraCollector,
  })  : _citiesRepository = citiesRepository,
        _quranRepository = quranRepository,
        _userRepository = userRepository,
        _adhkarRepository = adhkarRepository,
        _wirdRepository =
            wirdRepository ?? const SharedPreferencesWirdRepository(),
        _clock = clock ?? DateTime.now,
        _writer = writer,
        _extraCollector = extraCollector,
        _channel = channel ?? const MethodChannel(HomeWidgetsChannel.name);

  final CitiesRepository _citiesRepository;
  final QuranRepository _quranRepository;
  final UserRepository _userRepository;
  final AdhkarRepository _adhkarRepository;
  final WirdRepository _wirdRepository;
  final DateTime Function() _clock;
  final HomeWidgetDataWriter? _writer;
  final HomeWidgetExtraCollector? _extraCollector;
  final MethodChannel _channel;

  /// يجمع البيانات ويكتبها ويبث تحديث الودجتات؛ ينادى عند فتح
  /// التطبيق. يعيد عدد الودجتات المحدثة، وصفراً بصدق إن غابت
  /// القناة الأصلية في هذا البناء. لا يطلب إذناً أبداً.
  Future<int> refresh() async {
    final Map<String, Object?> values = await collect();
    final HomeWidgetDataWriter? writer = _writer;
    if (writer != null) {
      return writer(values);
    }
    try {
      return await _channel.invokeMethod<int>(
            'writeWidgetData',
            <String, Object?>{'values': values},
          ) ??
          0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  /// يكتب اختيار مظهر عاماً لكل الودجتات بلا اختيار خاص؛
  /// اختيار كل ودجت وحده من شاشة إعداده على الشاشة الرئيسية.
  Future<int> writeAppearance(HomeWidgetAppearance appearance) async {
    final Map<String, Object?> values = appearance.toWidgetValues();
    final HomeWidgetDataWriter? writer = _writer;
    if (writer != null) return writer(values);
    try {
      return await _channel.invokeMethod<int>(
            'writeWidgetData',
            <String, Object?>{'values': values},
          ) ??
          0;
    } on MissingPluginException {
      return 0;
    } on PlatformException {
      return 0;
    }
  }

  /// خريطة المفاتيح كما في عقد HamishWidgetData حرفياً؛ كل مصدر
  /// يجمع وحده فتعذر مصدر لا يفرغ بقية الودجتات.
  Future<Map<String, Object?>> collect() async {
    final DateTime now = _clock();
    final Map<String, Object?> values = <String, Object?>{};
    SavedPrayerChoice? choice;
    try {
      choice = await loadSavedPrayerChoice(_citiesRepository);
    } on Object {
      choice = null;
    }
    if (choice != null) {
      _collectPrayerAndQibla(values, choice, now);
    }
    await _collectWirdAndLastPosition(values, now);
    await _collectDhikr(values, now);
    await _collectAyahOfDay(values, now);
    await _collectAppearance(values);
    final HomeWidgetExtraCollector? extraCollector = _extraCollector;
    if (extraCollector != null) {
      try {
        values.addAll(await extraCollector());
      } on Object {
        // تعذر الجامع الإضافي لا يفرغ بقية الودجتات.
      }
    }
    return values;
  }

  /// اختيار مظهر الودجتات العام المحفوظ في الإعدادات (التصميم
  /// واللون والوضعية والخط وحجمه) يعاد كتابته مع كل فتح، فلو تعذرت
  /// كتابته لحظة اختياره وصل الودجتات عند الفتح التالي، ولا
  /// يبقى خط اختاره المستخدم محفوظاً بلا تطبيق. بلا اختيار
  /// محفوظ لا يكتب شيء، فيبقى اختيار كل ودجت الخاص أو
  /// الافتراضي الأصلي كما هو.
  Future<void> _collectAppearance(Map<String, Object?> values) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? styleId =
          prefs.getString(HomeWidgetAppearance.styleStorageKey);
      final String? accentId =
          prefs.getString(HomeWidgetAppearance.accentStorageKey);
      final String? modeId =
          prefs.getString(HomeWidgetAppearance.modeStorageKey);
      final String? fontFamilyId =
          prefs.getString(HomeWidgetAppearance.fontFamilyStorageKey);
      final int? fontScalePercent =
          prefs.getInt(HomeWidgetAppearance.fontSizeStorageKey);
      if (styleId == null &&
          accentId == null &&
          modeId == null &&
          fontFamilyId == null &&
          fontScalePercent == null) {
        return;
      }
      values.addAll(
        HomeWidgetAppearance(
          style: HomeWidgetStyle.fromStorage(styleId),
          accent: HomeWidgetAccent.fromStorage(accentId),
          mode: HomeWidgetMode.fromStorage(modeId),
          fontFamily: HomeWidgetFontFamily.fromStorage(fontFamilyId),
          fontSize: HomeWidgetFontSize.fromStorage(fontScalePercent),
        ).toWidgetValues(),
      );
    } on Object {
      // تعذر قراءة المظهر لا يفرغ بقية الودجتات.
    }
  }

  void _collectPrayerAndQibla(
    Map<String, Object?> values,
    SavedPrayerChoice choice,
    DateTime now,
  ) {
    final City city = choice.city;
    PrayerTimes timesFor(DateTime date) => PrayerCalculator.compute(
          date: date,
          latitude: city.latitude,
          longitude: city.longitude,
          utcOffsetHours: city.utcOffsetHours,
          method: choice.method,
          asrFactor: choice.asrFactor,
        );
    final PrayerTimes today = timesFor(now);
    final List<(String, DateTime)> prayers = <(String, DateTime)>[
      ('الفجر', today.fajr),
      ('الظهر', today.dhuhr),
      ('العصر', today.asr),
      ('المغرب', today.maghrib),
      ('العشاء', today.isha),
    ];
    // لحظة الإطلاق الحقيقية: ساعة المدينة ناقص فارقها عن UTC،
    // كما في خدمة الإشعارات، فيصح المتبقي ولو اختلفت ساعة الجهاز.
    DateTime instant(DateTime cityClock) => DateTime.utc(
          cityClock.year,
          cityClock.month,
          cityClock.day,
          cityClock.hour,
          cityClock.minute,
          cityClock.second,
        ).subtract(Duration(minutes: (city.utcOffsetHours * 60).round()));
    final DateTime nowUtc = now.toUtc();
    (String, DateTime)? next;
    (String, DateTime)? after;
    for (int i = 0; i < prayers.length; i++) {
      if (instant(prayers[i].$2).isAfter(nowUtc)) {
        next = prayers[i];
        after = i + 1 < prayers.length ? prayers[i + 1] : null;
        break;
      }
    }
    if (next == null) {
      final PrayerTimes tomorrow = timesFor(now.add(const Duration(days: 1)));
      next = ('الفجر', tomorrow.fajr);
      after = ('الظهر', tomorrow.dhuhr);
    }
    // بذرة الحساب الأصلي: إحداثيات مضروبة في مليون عدداً
    // صحيحاً لأن قناة الكتابة تحول العشري إلى Long فيضيع
    // كسره، فيعيد الأصلي حساب المواقيت والقبلة ورمضان
    // لأي يوم قادم وحده بلا فتح التطبيق.
    values['widget_city_name'] = city.nameAr;
    values['widget_latitude_e6'] = (city.latitude * 1000000).round();
    values['widget_longitude_e6'] = (city.longitude * 1000000).round();
    values['widget_utc_offset_minutes'] = (city.utcOffsetHours * 60).round();
    values['widget_method'] = choice.method.name;
    values['widget_asr_factor'] = choice.asrFactor;
    values['prayer_city'] = city.nameAr;
    values['prayer_date_label'] = _gregorianLabel(now);
    values['prayer_next_name'] = next.$1;
    values['prayer_next_time'] = _clockLabel(next.$2);
    values['prayer_next_remaining_label'] =
        _remainingLabel(instant(next.$2).difference(nowUtc));
    values['prayer_next_at_epoch_millis'] =
        instant(next.$2).millisecondsSinceEpoch;
    if (after != null) {
      values['prayer_after_name'] = after.$1;
      values['prayer_after_time'] = _clockLabel(after.$2);
    }
    values['prayer_fajr'] = _clockLabel(today.fajr);
    values['prayer_sunrise'] = _clockLabel(today.sunrise);
    values['prayer_dhuhr'] = _clockLabel(today.dhuhr);
    values['prayer_asr'] = _clockLabel(today.asr);
    values['prayer_maghrib'] = _clockLabel(today.maghrib);
    values['prayer_isha'] = _clockLabel(today.isha);

    final double degrees =
        PrayerCalculator.qiblaBearing(city.latitude, city.longitude);
    values['qibla_degrees_label'] =
        'القبلة ${arabicDigits(degrees.round())}° من الشمال';
    values['qibla_city'] = city.nameAr;
    values['qibla_distance_label'] =
        'إلى الكعبة ${arabicDigits(PrayerCalculator.qiblaDistanceKm(city.latitude, city.longitude).round())} كم';
    values['qibla_friday_label'] = _fridayLabel(now);
    values['qibla_gregorian_label'] = _gregorianLabel(now);
  }

  Future<void> _collectWirdAndLastPosition(
    Map<String, Object?> values,
    DateTime now,
  ) async {
    LastPosition? last;
    try {
      last = await _userRepository.lastPosition();
    } on Object {
      last = null;
    }
    String? lastLabel;
    if (last != null) {
      lastLabel = await _positionLabel(last.ayahId, page: last.page);
    }
    try {
      final WirdState state = await _wirdRepository.load();
      final int done = state.wirdDoneToday(now);
      final int goal = state.daily.goal;
      final String unit = state.daily.unit == WirdUnit.ayahs ? 'آية' : 'صفحة';
      values['wird_presence_label'] =
          'حضرت ${arabicDigits(state.presenceCount(now))} من ٢٨ يوماً';
      values['wird_today_label'] =
          'ورد اليوم: ${arabicDigits(done)} من ${arabicDigits(goal)} $unit';
      values['wird_done_today'] = done >= goal;
      values['wird_done_label'] = done >= goal
          ? 'أتممت ورد اليوم، تقبل الله'
          : 'بقي ${arabicDigits(goal - done)} $unit على ورد اليوم';
      // بذرة الورد للحساب الأصلي عند تبدل الأيام بلا فتح:
      // الهدف والوحدة وإنجاز يوم الكتابة وأيام الحضور في
      // نافذة الثمانية والعشرين، فيصفّر الأصلي إنجاز
      // اليوم الجديد ويخرج ما قدم من الحضور وحده.
      values['wird_goal_count'] = goal;
      values['wird_unit_label'] = unit;
      values['wird_done_count'] = done;
      values['wird_state_day_key'] = wirdDayKey(now);
      final String windowStart =
          wirdDayKey(now.subtract(const Duration(days: 27)));
      final List<String> presenceKeys = state.days.entries
          .where(
            (MapEntry<String, WirdDayRecord> entry) =>
                entry.value.present && entry.key.compareTo(windowStart) >= 0,
          )
          .map((MapEntry<String, WirdDayRecord> entry) => entry.key)
          .toList()
        ..sort();
      values['wird_presence_day_keys'] = presenceKeys.join(',');
      // داوم الودجت: شريط أسبوع وسلسلة وتقدم، يعيد
      // الأصلي حسابها عند تبدل اليوم من المفاتيح نفسها.
      final List<bool> presence28 = state.presenceLast28(now);
      values['wird_week_presence'] = presence28
          .sublist(presence28.length - 7)
          .map((bool present) => present ? '1' : '0')
          .join();
      int streak = 0;
      int streakIndex = presence28.length - 1;
      if (streakIndex >= 0 && !presence28[streakIndex]) {
        streakIndex--;
      }
      while (streakIndex >= 0 && presence28[streakIndex]) {
        streak++;
        streakIndex--;
      }
      values['wird_streak_count'] = streak;
      values['wird_streak_label'] = switch (streak) {
        0 => 'داوم: ابدأ سلسلتك اليوم',
        1 => 'داوم: يومك الأول في السلسلة',
        2 => 'داوم: يومان على التوالي',
        _ => 'داوم: ${arabicDigits(streak)} أيام على التوالي',
      };
      values['wird_progress_percent'] =
          goal <= 0 ? 0 : (done * 100 ~/ goal).clamp(0, 100);
      lastLabel ??= await _positionLabel(state.daily.positionAyahId);
    } on Object {
      // تعذر قراءة الورد لا يمنع آخر موضع ولا بقية الودجتات.
    }
    if (lastLabel != null) {
      values['wird_last_position_label'] = 'آخر موضع: $lastLabel';
      // تلاوة سريعة: سورة آخر موضع حقيقية، ولا قارئ ولا مفضلة
      // محفوظة في التطبيق بعد فلا تكتب.
      values['recitation_surah_label'] = lastLabel;
      values['recitation_status_label'] = 'افتح القراء للاستماع';
      values['recitation_last_label'] = 'آخر موضع: $lastLabel';
    }
  }

  Future<String?> _positionLabel(int ayahId, {int? page}) async {
    try {
      final Ayah ayah = await _quranRepository.ayahById(ayahId);
      final Surah surah = await _quranRepository.surah(ayah.surahId);
      final int shownPage = page ?? ayah.page;
      return 'سورة ${surah.nameAr}، الآية ${arabicDigits(ayah.ayahNo)}، '
          'صفحة ${arabicDigits(shownPage)}';
    } on Object {
      return null;
    }
  }

  Future<void> _collectDhikr(
    Map<String, Object?> values,
    DateTime now,
  ) async {
    final bool morning = now.hour < 12;
    try {
      final List<Dhikr> list = await _adhkarRepository.byCategory(
        morning ? AdhkarCategory.morning : AdhkarCategory.evening,
      );
      if (list.isEmpty) {
        return;
      }
      final int days = DateTime.utc(now.year, now.month, now.day)
          .difference(DateTime.utc(2026, 1, 1))
          .inDays;
      final Dhikr dhikr = list[days.abs() % list.length];
      values['dhikr_text'] = dhikr.text;
      values['dhikr_day_key'] =
          '${now.year}-${now.month}-${now.day}-${morning ? 'morning' : 'evening'}';
      values['dhikr_count'] = 0;
      values['dhikr_goal'] = dhikr.repeat;
      values['dhikr_count_label'] = '٠';
      values['dhikr_goal_label'] = 'من ${arabicDigits(dhikr.repeat)}';
      values['dhikr_period_label'] = morning ? 'صباحاً' : 'مساءً';
      values['dhikr_period_text'] =
          morning ? 'من أذكار الصباح' : 'من أذكار المساء';
    } on Object {
      // بلا أذكار مقروءة يبقى الودجت على دعوته الصادقة.
    }
  }

  Future<void> _collectAyahOfDay(
    Map<String, Object?> values,
    DateTime now,
  ) async {
    try {
      // الدورة كلها بذرة للأصلي فيبدل آية اليوم وحده كل
      // يوم بدورة الأيام نفسها، وآية اليوم تكتب جاهزة
      // أيضاً لعرض فوري. تعذر أي آية يمنع كتابة الدورة
      // الناقصة فتبقى بذرة سابقة كاملة أو دعوة صادقة.
      final Map<String, Object?> rotation = <String, Object?>{};
      for (int index = 0; index < ayahOfDayRefs.length; index++) {
        final (int surahId, int ayahNo) = ayahOfDayRefs[index];
        final Ayah ayah = await _quranRepository.ayahByRef(surahId, ayahNo);
        final Surah surah = await _quranRepository.surah(surahId);
        rotation['ayah_rotation_${index}_text'] = ayah.textUthmani;
        rotation['ayah_rotation_${index}_ref'] =
            'سورة ${surah.nameAr} · الآية ${arabicDigits(ayahNo)}';
      }
      values.addAll(rotation);
      values['ayah_rotation_count'] = ayahOfDayRefs.length;
      final (int surahId, int ayahNo) = ayahOfDayRef(now);
      final int todayIndex = ayahOfDayRefs.indexOf((surahId, ayahNo));
      values['ayah_text'] = rotation['ayah_rotation_${todayIndex}_text'];
      values['ayah_ref_label'] = rotation['ayah_rotation_${todayIndex}_ref'];
    } on Object {
      // بلا آية مقروءة يبقى الودجت على دعوته الصادقة.
    }
  }

  /// ساعة الودجت بنظام ١٢ دائماً مع صباحاً/مساءً، كالتطبيق
  /// والإشعارات؛ يطابقها الأصلي في HamishWidgetNativeData.
  String _clockLabel(DateTime at) {
    final int hour12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final String minute = at.minute.toString().padLeft(2, '0');
    final String period = at.hour < 12 ? 'صباحاً' : 'مساءً';
    return '${arabicDigits(hour12)}:${arabicDigits(minute)} $period';
  }

  String _remainingLabel(Duration remaining) {
    if (remaining.inMinutes < 1) {
      return 'متبقٍّ أقل من دقيقة';
    }
    final int hours = remaining.inHours;
    final int minutes = remaining.inMinutes % 60;
    if (hours == 0) {
      return 'متبقٍّ ${arabicDigits(minutes)} دقيقة';
    }
    if (minutes == 0) {
      return 'متبقٍّ ${arabicDigits(hours)} ساعة';
    }
    return 'متبقٍّ ${arabicDigits(hours)} ساعة و${arabicDigits(minutes)} دقيقة';
  }

  String _gregorianLabel(DateTime day) {
    const List<String> weekdays = <String>[
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const List<String> months = <String>[
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${weekdays[day.weekday - 1]} ${arabicDigits(day.day)} '
        '${months[day.month - 1]} ${arabicDigits(day.year)}';
  }

  String _fridayLabel(DateTime now) {
    if (now.weekday == DateTime.friday) {
      return 'اليوم الجمعة';
    }
    final int untilFriday = (DateTime.friday - now.weekday) % 7;
    final DateTime friday = now.add(Duration(days: untilFriday));
    return 'الجمعة ${arabicDigits(friday.day)}/${arabicDigits(friday.month)}';
  }
}
