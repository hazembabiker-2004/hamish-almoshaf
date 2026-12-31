/// خدمة الإشعارات المحلية: تحفظ الإعدادات، وتحسب المواقيت في
/// Dart بـ PrayerCalculator، وتخطط أفق أيام، وتجدوله عند
/// Android. بلا Firebase وبلا Supabase وبلا أي خادم.
///
/// قاعدتا صدق تحكمانها:
/// - إذن الإشعارات يطلب عند فعل صريح من المستخدم:
///   تفعيله فئة ([applySettings] بفئة مفعلة) أو ضغطه زر
///   تجربة، أو في تدفق أذونات أول فتح الذي أمر به صاحب
///   التطبيق واحداً واحداً بكلمات بسيطة. تجديد الأفق
///   ([refresh]) وحده لا يطلب إذناً أبداً.
/// - غياب إذن المنبهات الدقيقة لا يخفى: حصيلة الجدولة تقول
///   كم إشعاراً غير دقيق قد يتأخر، لتعرضه الواجهة للمستخدم.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/calendar/islamic_occasions.dart'
    show IslamicOccasion, nextOccasion;
import 'package:hamish_almushaf/core/data/adhkar/adhkar_repository.dart';
import 'package:hamish_almushaf/core/data/adhkar/dhikr.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart' show kTotalAyahs;
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/core/notifications/notification_planner.dart';
import 'package:hamish_almushaf/core/notifications/notifications_platform.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حصيلة تطبيق إعدادات أو تجديد أفق، كما حدثت فعلاً.
@immutable
final class NotificationsApplyResult {
  const NotificationsApplyResult({
    required this.settings,
    required this.permissionStatus,
    required this.scheduleResult,
  });

  final NotificationSettings settings;

  /// حالة الإذنين بعد التطبيق؛ إن كان إذن الإشعارات مرفوضاً
  /// فالإعدادات محفوظة والجدولة قائمة لكن النظام لن يعرض
  /// شيئاً حتى يمنح، وعلى الواجهة أن تقول ذلك للمستخدم.
  final NotificationPermissionStatus permissionStatus;

  final ScheduleResult scheduleResult;
}

final class NotificationsService {
  NotificationsService({
    NotificationsPlatform? platform,
    DateTime Function()? clock,
    AdhkarRepository? adhkarRepository,
    QuranRepository? quranRepository,
  })  : _platform = platform ?? MethodChannelNotificationsPlatform(),
        _clock = clock ?? DateTime.now,
        _adhkarRepository = adhkarRepository ?? AdhkarRepository(),
        _quranRepository = quranRepository ?? SqliteQuranRepository.app();

  static const String _settingsKey = 'hamish_notifications_settings_v1';

  final NotificationsPlatform _platform;
  final DateTime Function() _clock;
  final AdhkarRepository _adhkarRepository;
  final QuranRepository _quranRepository;

  /// الإعدادات المحفوظة، أو الافتراضية المغلقة كلها إن لا شيء
  /// أو فسد المحفوظ؛ لا يرمى خطأ في وجه المستخدم لفساد تخزين.
  Future<NotificationSettings> loadSettings() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_settingsKey);
    if (raw == null) {
      return const NotificationSettings();
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?>) {
        return NotificationSettings.fromJson(decoded);
      }
    } on FormatException {
      // محفوظ فاسد: نعود للافتراضي المغلق بدل كسر الإعدادات.
    }
    return const NotificationSettings();
  }

  /// يطبق إعدادات جديدة من شاشة الإعدادات: يحفظها، ويطلب إذن
  /// الإشعارات إن فعّل المستخدم فئة ولم يكن ممنوحاً (هذه هي
  /// لحظة الطلب الوحيدة)، ويلغي فئات أغلقها، ويجدول خطة
  /// الأفق للفئات المفعلة. [city] و[method] و[asrFactor] هي
  /// اختيار المواقيت الحالي نفسه في شاشة المواقيت.
  /// [requestPermissionIfNeeded] يبقى true عند تفعيل المستخدم
  /// فئة فقط؛ تغيير وقت أو إغلاق فئة يمرره false فلا يعاد طلب
  /// الإذن في غير لحظة التفعيل. [ramadanManualTrial] حالة
  /// تجربة وضع رمضان اليدوية من مستودعها، فتجدول تنبيهات
  /// الإفطار والإمساك في أيام التجربة أيضاً خارج الشهر.
  Future<NotificationsApplyResult> applySettings(
    NotificationSettings settings, {
    required City city,
    CalculationMethod method = CalculationMethod.egyptian,
    int asrFactor = 1,
    bool requestPermissionIfNeeded = true,
    bool ramadanManualTrial = false,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));

    NotificationPermissionStatus status = await _platform.permissionStatus();
    if (requestPermissionIfNeeded &&
        settings.anyEnabled &&
        !status.notificationsGranted) {
      await _platform.requestNotificationPermission();
      status = await _platform.permissionStatus();
    }
    return _reschedule(
      settings,
      city,
      method,
      asrFactor,
      status,
      ramadanManualTrial: ramadanManualTrial,
    );
  }

  /// يجدد أفق الجدولة بالإعدادات المحفوظة، وينادى عند فتح
  /// التطبيق. لا يطلب أي إذن أبداً؛ إن لا فئة مفعلة يعيد null
  /// ولا يمس النظام بشيء.
  Future<NotificationsApplyResult?> refresh({
    required City city,
    CalculationMethod method = CalculationMethod.egyptian,
    int asrFactor = 1,
    bool ramadanManualTrial = false,
  }) async {
    final NotificationSettings settings = await loadSettings();
    if (!settings.anyEnabled) {
      return null;
    }
    final NotificationPermissionStatus status =
        await _platform.permissionStatus();
    return _reschedule(
      settings,
      city,
      method,
      asrFactor,
      status,
      ramadanManualTrial: ramadanManualTrial,
    );
  }

  /// حالة الإذنين الآن لعرضها في الإعدادات، بلا أي طلب.
  Future<NotificationPermissionStatus> permissionStatus() =>
      _platform.permissionStatus();

  /// يفتح شاشة منح المنبهات الدقيقة بعد موافقة المستخدم على
  /// العرض؛ false إن لا حاجة أو تعذر.
  Future<bool> openExactAlarmSettings() => _platform.openExactAlarmSettings();

  /// يفتح إعدادات إشعارات التطبيق في النظام.
  Future<bool> openNotificationSettings() =>
      _platform.openNotificationSettings();

  /// يطلب إذن الإشعارات إن لم يكن ممنوحاً، لزر تجربة ضغطه
  /// المستخدم بنفسه ليرى الإشعار الآن؛ هذه لحظة طلب صريحة
  /// كتفعيل فئة، ولا تستدعى عند فتح التطبيق أو التجديد.
  Future<bool> _ensurePermissionForTest() async {
    if ((await _platform.permissionStatus()).notificationsGranted) {
      return true;
    }
    await _platform.requestNotificationPermission();
    return (await _platform.permissionStatus()).notificationsGranted;
  }

  /// إشعار تجريبي فوري لفئة، لزر «تجربة» في الإعدادات،
  /// بالمحتوى الغني الحقيقي نفسه الذي سيصل مجدولاً: عنوانه
  /// ونصه الكامل وسطر بياناته وأزراره وقناته، فما يراه
  /// المستخدم في التجربة هو ما سيراه عند الظهور فعلاً.
  /// [cityNameAr] مدينة المواقيت المختارة لعينة المواقيت
  /// ورمضان. false بصدق إن رفض الإذن أو حظر النظام القناة
  /// فلم يعرض شيء.
  Future<bool> showTest(
    NotificationCategory category, {
    String? cityNameAr,
  }) async {
    if (!await _ensurePermissionForTest()) {
      return false;
    }
    final DateTime now = _clock();
    if (category == NotificationCategory.lectures) {
      return _platform.showNow(ScheduledNotificationItem(
        id: 900000 + category.index,
        category: category,
        title: 'فيديو جديد: تدبر سورة الكافرون',
        body: 'ولِيَ دينِ | تدبر سورة الكافرون',
        triggerAt: now,
        subText: 'أمجد سمير · جديد قناته الرسمية على يوتيوب',
        section: 'lectures',
        snoozeMinutes: 15,
      ));
    }
    if (category == NotificationCategory.appUpdate) {
      return _platform.showNow(ScheduledNotificationItem(
        id: 900000 + category.index,
        category: category,
        title: 'تحديث جديد لهامش المصحف',
        body: 'وصل إصدار أحدث من نسختك. اضغط الإشعار لتنزيل '
            'التحديث وتثبيته من داخل التطبيق مباشرة، '
            'بلا فتح أي موقع.',
        triggerAt: now,
        subText: 'تحديث التطبيق · ينزّل ويُثبّت من داخل التطبيق',
        section: 'update',
        snoozeMinutes: 15,
      ));
    }
    if (category == NotificationCategory.occasions) {
      final IslamicOccasion occasion = nextOccasion(now);
      return _platform.showNow(ScheduledNotificationItem(
        id: 900000 + category.index,
        category: category,
        title: occasion.nameAr,
        body: '${occasion.descriptionAr}\n'
            '${occasion.countdownAr(now)}، '
            '${occasion.hijriDate.formatAr()}',
        triggerAt: now,
        subText: 'المناسبات والتحديثات · '
            '${occasion.hijriDate.formatAr(withWeekday: false)}',
        snoozeMinutes: 15,
      ));
    }
    final ({
      DhikrForSlot dhikr,
      AyahForDay ayah,
      List<({String text, String source, int repeat})> pool
    }) rich = await _richContent(now);
    // عينة الغد بوقت الآن: خطة اليوم بوقت الآن يحذفها
    // المخطط كلها لأن وقتها فات أو ساوى الآن، فكانت التجربة
    // تعرض نصاً عاماً بلا بيانات ولا أزرار. أفق يومين يبقي
    // عينة الغد الغنية وحدها لتعرض الآن بمعرف التجربة.
    final List<ScheduledNotificationItem> sample = NotificationPlanner.plan(
      settings: NotificationSettings(
        prayerEnabled: category == NotificationCategory.prayer,
        adhkarEnabled: category == NotificationCategory.adhkar,
        wirdEnabled: category == NotificationCategory.wird,
        ramadanEnabled: category == NotificationCategory.ramadan,
        morningAdhkarTime: DayTime(now.hour, now.minute),
        eveningAdhkarTime: DayTime(now.hour, now.minute),
        wirdTime: DayTime(now.hour, now.minute),
      ),
      now: now,
      prayerInstantsForDay: (DateTime day) => <PrayerKind, DateTime>{
        for (final PrayerKind prayer in PrayerKind.values)
          prayer: DateTime(day.year, day.month, day.day, now.hour, now.minute),
      },
      ramadanDayForDay: (DateTime day) => 1,
      dhikrForSlot: rich.dhikr,
      ayahForDay: rich.ayah,
      cityNameAr: cityNameAr,
      horizonDays: 2,
    );
    // عينة ممثلة ثابتة لكل فئة، لا أول الخطة بترتيب قد
    // يتبدل عند تساوي الأوقات: فجر المواقيت، وأذكار
    // الصباح، و«حان الإفطار» عند المغرب لا تنبيه قبله.
    bool representative(ScheduledNotificationItem item) => switch (category) {
          NotificationCategory.prayer => item.title == 'حان وقت صلاة الفجر',
          NotificationCategory.adhkar => item.title == 'أذكار الصباح',
          NotificationCategory.ramadan => item.title == 'حان الإفطار',
          _ => true,
        };
    final ScheduledNotificationItem? chosen = sample.isEmpty
        ? null
        : sample.firstWhere(representative, orElse: () => sample.first);
    final ScheduledNotificationItem item = chosen == null
        ? ScheduledNotificationItem(
            id: 900000 + category.index,
            category: category,
            title: 'هامش المصحف',
            body: 'هكذا سيصلك تنبيه ${category.nameAr}',
            triggerAt: now,
            subText: category.nameAr,
            snoozeMinutes: 15,
          )
        : ScheduledNotificationItem(
            id: 900000 + category.index,
            category: category,
            title: chosen.title,
            body: chosen.body,
            triggerAt: now,
            subText: chosen.subText,
            section: chosen.section,
            listenSection: chosen.listenSection,
            snoozeMinutes: chosen.snoozeMinutes,
          );
    return _platform.showNow(item);
  }

  /// إشعار ذكر فوري الآن بمحتوى حقيقي من القرآن والسنة، بمعرف
  /// ثابت واحد: إعادته تعدّل المعروض نفسه ولا تكدّس نسخاً.
  /// false بصدق إن كان إذن الإشعارات مرفوضاً.
  Future<bool> showDhikrNow() async {
    if (!await _ensurePermissionForTest()) {
      return false;
    }
    final DateTime now = _clock();
    final ({
      DhikrForSlot dhikr,
      AyahForDay ayah,
      List<({String text, String source, int repeat})> pool
    }) rich = await _richContent(now);
    final ({String text, String source, int repeat})? dhikr =
        rich.dhikr(now, 'dailyDhikr');
    return _platform.showNow(ScheduledNotificationItem(
      id: 910001,
      category: NotificationCategory.adhkar,
      title: 'ذكر اليوم',
      body: dhikr == null
          ? 'ذكر من القرآن والسنة يرافق نهارك'
          : 'ذكر اليوم\n${dhikr.text}',
      triggerAt: now,
      subText: dhikr == null
          ? 'القرآن والسنة'
          : '${dhikr.source}'
              '${dhikr.repeat > 1 ? ' · يكرر ${arabicIndicDigits(dhikr.repeat)} مرات' : ''}',
      section: 'adhkar',
      listenSection: 'adhkar',
      snoozeMinutes: 15,
    ));
  }

  /// إشعار آية فوري الآن بآية كاملة من المصحف بسورةها ورقمها،
  /// بمعرف ثابت واحد يعدّل المعروض عند الإعادة.
  Future<bool> showAyahNow() async {
    if (!await _ensurePermissionForTest()) {
      return false;
    }
    final DateTime now = _clock();
    final ({
      DhikrForSlot dhikr,
      AyahForDay ayah,
      List<({String text, String source, int repeat})> pool
    }) rich = await _richContent(now);
    final ({String text, String surahNameAr, int ayahNo})? ayah =
        rich.ayah(now);
    return _platform.showNow(ScheduledNotificationItem(
      id: 910002,
      category: NotificationCategory.wird,
      title: 'آية اليوم',
      body: ayah == null
          ? 'آية من كتاب الله ترافق صباحك'
          : '${ayah.text} ﴿سورة ${ayah.surahNameAr}، '
              'الآية ${arabicIndicDigits(ayah.ayahNo)}﴾',
      triggerAt: now,
      subText: ayah == null
          ? 'المصحف'
          : 'سورة ${ayah.surahNameAr} · الآية ${arabicIndicDigits(ayah.ayahNo)}',
      section: 'mushaf',
      listenSection: 'reciters',
      snoozeMinutes: 15,
    ));
  }

  /// تشغيل «ذكر كل ٣ دقائق» أو إيقافه أو تغيير هدوئه
  /// الليلي فوراً من شاشة الأذكار، بلا حاجة لمدينة مواقيت
  /// ولا مساس ببقية الفئات. التشغيل يطلب إذن الإشعارات إن
  /// لم يكن ممنوحاً (فعل صريح من المستخدم) ويسلّح أول ذكر
  /// بعد ٣ دقائق، أو بعد نهاية الهدوء الليلي إن كنا فيه.
  /// الإيقاف يلغي منبهه وإشعاره المعروض فوراً فلا يأتي بعده
  /// شيء. يعيد الإعدادات المحفوظة وهل إذن الإشعارات ممنوح.
  Future<({NotificationSettings settings, bool notificationsGranted})>
      applyFrequentDhikr({
    required bool enabled,
    required bool quietNightEnabled,
  }) async {
    final NotificationSettings current = await loadSettings();
    final NotificationSettings next = current.copyWith(
      frequentDhikrEnabled: enabled,
      frequentDhikrQuietNightEnabled: quietNightEnabled,
    );
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(next.toJson()));
    if (!enabled) {
      await _platform.cancel(
        const <int>[NotificationPlanner.frequentDhikrId],
      );
      final NotificationPermissionStatus status =
          await _platform.permissionStatus();
      return (
        settings: next,
        notificationsGranted: status.notificationsGranted,
      );
    }
    bool granted = (await _platform.permissionStatus()).notificationsGranted;
    if (!granted) {
      await _platform.requestNotificationPermission();
      granted = (await _platform.permissionStatus()).notificationsGranted;
    }
    final DateTime now = _clock();
    final ({
      DhikrForSlot dhikr,
      AyahForDay ayah,
      List<({String text, String source, int repeat})> pool
    }) rich = await _richContent(now);
    final ScheduledNotificationItem? item =
        NotificationPlanner.frequentDhikrItem(
      settings: next,
      now: now,
      pool: rich.pool,
    );
    if (item != null) {
      await _platform.schedule(<ScheduledNotificationItem>[item]);
    }
    return (settings: next, notificationsGranted: granted);
  }

  /// تشغيل اهتزاز الإشعارات أو إيقافه وحده من الإعدادات:
  /// يحفظ الاختيار فقط، بلا إعادة جدولة ولا طلب إذن،
  /// ويقرؤه عارض الإشعارات الأصلي عند كل عرض تالٍ.
  Future<NotificationSettings> applyVibration(bool enabled) async {
    final NotificationSettings next =
        (await loadSettings()).copyWith(vibrationEnabled: enabled);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(next.toJson()));
    return next;
  }

  /// حذف إشعار مجدول بمعرفه فوراً؛ يعيد عدد الملغى.
  Future<int> cancelNotification(int id) => _platform.cancel(<int>[id]);

  /// حذف كل الإشعارات المجدولة فوراً؛ يعيد عدد الملغى.
  Future<int> cancelAllNotifications() => _platform.cancelAll();

  /// محتوى الإشعار الغني الحقيقي: ذكر كامل من القرآن والسنة
  /// يتناوب كل يوم، وآية كاملة من المصحف بسورةها ورقمها.
  /// أي تعذر في التحميل يعيد منتقيات فارغة فيستعمل المخطط
  /// نصه العام، ولا يكسر جدولة الإشعارات أبداً.
  Future<
      ({
        DhikrForSlot dhikr,
        AyahForDay ayah,
        List<({String text, String source, int repeat})> pool,
      })> _richContent(
    DateTime now,
  ) async {
    List<Dhikr> morning = const <Dhikr>[];
    List<Dhikr> evening = const <Dhikr>[];
    List<Dhikr> afterPrayer = const <Dhikr>[];
    List<({String text, String source, int repeat})> pool =
        const <({String text, String source, int repeat})>[];
    try {
      morning = await _adhkarRepository.byCategory(AdhkarCategory.morning);
      evening = await _adhkarRepository.byCategory(AdhkarCategory.evening);
      afterPrayer =
          await _adhkarRepository.byCategory(AdhkarCategory.afterPrayer);
      // مجموعة ذكر كل ٣ دقائق: الأذكار القصيرة المقروءة في
      // إشعار واحد من كل الفئات، بنصها ومصدرها وتكرارها.
      pool = <({String text, String source, int repeat})>[
        for (final Dhikr dhikr in await _adhkarRepository.loadAll())
          if (dhikr.text.length <= 220)
            (text: dhikr.text, source: dhikr.source, repeat: dhikr.repeat),
      ];
    } on Object {
      // بلا أذكار محملة يبقى النص العام؛ الجدولة لا تنكسر.
    }
    final Map<int, ({String text, String surahNameAr, int ayahNo})> ayahs =
        <int, ({String text, String surahNameAr, int ayahNo})>{};
    try {
      final List<Surah> surahs = await _quranRepository.surahs();
      final Map<int, String> surahNames = <int, String>{
        for (final Surah surah in surahs) surah.id: surah.nameAr,
      };
      for (int offset = 0;
          offset <= NotificationPlanner.defaultHorizonDays;
          offset++) {
        final DateTime day =
            DateTime(now.year, now.month, now.day).add(Duration(days: offset));
        final int seed = day.difference(DateTime(day.year)).inDays;
        for (int attempt = 0; attempt < 8; attempt++) {
          final int ayahId = (seed * 37 + attempt * 101) % kTotalAyahs + 1;
          final Ayah ayah = await _quranRepository.ayahById(ayahId);
          if (ayah.textUthmani.length <= 240) {
            ayahs[offset] = (
              text: ayah.textUthmani,
              surahNameAr: surahNames[ayah.surahId] ?? '',
              ayahNo: ayah.ayahNo,
            );
            break;
          }
        }
      }
    } on Object {
      // بلا آية محملة يبقى نص الورد العام؛ الجدولة لا تنكسر.
    }
    ({String text, String source, int repeat})? pick(
      List<Dhikr> list,
      DateTime day,
      int salt,
    ) {
      if (list.isEmpty) {
        return null;
      }
      final int seed = day.difference(DateTime(day.year)).inDays + salt;
      final Dhikr dhikr = list[seed % list.length];
      return (text: dhikr.text, source: dhikr.source, repeat: dhikr.repeat);
    }

    return (
      dhikr: (DateTime day, String slot) => switch (slot) {
            'morning' => pick(morning, day, 0),
            'evening' => pick(evening, day, 7),
            'dailyDhikr' => pick(
                afterPrayer.isEmpty ? morning : afterPrayer,
                day,
                13,
              ),
            _ => pick(
                afterPrayer,
                day,
                int.tryParse(slot.replaceAll('afterPrayer', '')) ?? 0,
              ),
          },
      ayah: (DateTime day) {
        final int offset =
            day.difference(DateTime(now.year, now.month, now.day)).inDays;
        return ayahs[offset] ?? ayahs[0];
      },
      pool: pool,
    );
  }

  Future<NotificationsApplyResult> _reschedule(
    NotificationSettings settings,
    City city,
    CalculationMethod method,
    int asrFactor,
    NotificationPermissionStatus status, {
    required bool ramadanManualTrial,
  }) async {
    for (final NotificationCategory category in NotificationCategory.values) {
      if (!settings.isEnabled(category)) {
        await _platform.cancelCategory(category);
      }
    }
    final DateTime now = _clock();
    final ({
      DhikrForSlot dhikr,
      AyahForDay ayah,
      List<({String text, String source, int repeat})> pool
    }) rich = await _richContent(now);
    final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
      settings: settings,
      now: now,
      dhikrForSlot: rich.dhikr,
      ayahForDay: rich.ayah,
      frequentDhikrPool: rich.pool,
      prayerInstantsForDay: prayerInstantsForDay(
        city: city,
        method: method,
        asrFactor: asrFactor,
      ),
      ramadanDayForDay: ramadanDayForDay(manualTrial: ramadanManualTrial),
      cityNameAr: city.nameAr,
    );
    // مزامنة فورية: كل مجدول قديم لم يعد في الخطة الجديدة
    // (فئة أغلقت، وقت تغير، أفق تقدم) يحذف الآن، وما بقي
    // بمعرفه نفسه يستبدل نصه ووقته عند الجدولة فلا تكرار
    // ولا بقايا من إعداد سابق. استثناء واحد: إشعار ضغط
    // المستخدم «ذكر لاحقاً» عليه وما زال ينتظر وقته المؤجل
    // يبقى كما هو، ولا يلغى ولا يستبدل بموعد الخطة الذي
    // يحمل معرفه نفسه، وإلا ضاع التأجيل عند فتح التطبيق.
    // إغلاق فئته أعلاه يلغيه معها كما ينتظر المستخدم.
    final List<ScheduledNotificationItem> oldItems =
        await _platform.scheduled();
    final Set<int> preservedIds = <int>{
      for (final ScheduledNotificationItem old in oldItems)
        if (old.snoozed && old.triggerAt.isAfter(now)) old.id,
      // سلسلة ذكر كل ٣ دقائق الجارية تبقى بموعدها التالي كما
      // هي عند تجديد الأفق، فلا يصفّر فتح التطبيق عدّها
      // الثلاثي ولا يستبدل ذكرها؛ تغيير مفتاحها أو هدوئها
      // صراحة يمر بـ[applyFrequentDhikr] فيعيد تسليحها فوراً.
      for (final ScheduledNotificationItem old in oldItems)
        if (old.id == NotificationPlanner.frequentDhikrId &&
            settings.frequentDhikrEnabled &&
            old.repeatEveryMinutes == settings.frequentDhikrIntervalMinutes &&
            old.quietNight == settings.frequentDhikrQuietNightEnabled &&
            old.quietStartMinutes ==
                settings.frequentDhikrQuietStart.hour * 60 +
                    settings.frequentDhikrQuietStart.minute &&
            old.quietEndMinutes ==
                settings.frequentDhikrQuietEnd.hour * 60 +
                    settings.frequentDhikrQuietEnd.minute &&
            old.triggerAt.isAfter(now))
          old.id,
    };
    final Set<int> planIds = <int>{
      for (final ScheduledNotificationItem item in plan) item.id,
    };
    final List<int> staleIds = <int>[
      for (final ScheduledNotificationItem old in oldItems)
        if (!planIds.contains(old.id) && !preservedIds.contains(old.id)) old.id,
    ];
    if (staleIds.isNotEmpty) {
      await _platform.cancel(staleIds);
    }
    final ScheduleResult result = await _platform.schedule(
      <ScheduledNotificationItem>[
        for (final ScheduledNotificationItem item in plan)
          if (!preservedIds.contains(item.id)) item,
      ],
    );
    return NotificationsApplyResult(
      settings: settings,
      permissionStatus: status,
      scheduleResult: result,
    );
  }

  /// يوم رمضان لكل يوم في الأفق من التقويم الهجري الحسابي
  /// الجدولي نفسه في وضع رمضان: ١..٣٠ داخل الشهر، وصفر في
  /// يوم تجربة يدوية خارجه، وفارغ فيما عدا ذلك فلا تنبيه
  /// إفطار ولا إمساك. الحساب قد يختلف عن رؤية الهلال أو
  /// إعلان البلد بيوم، وإعلانه هو المعتمد في الصيام.
  static RamadanDayForDay ramadanDayForDay({required bool manualTrial}) {
    return (DateTime day) {
      final HijriDate hijri = HijriDate.fromGregorian(day);
      if (hijri.month == 9) {
        return hijri.day;
      }
      return manualTrial ? 0 : null;
    };
  }

  /// مواقيت يوم واحد كلحظات إطلاق حقيقية من حاسبة المواقيت.
  ///
  /// PrayerCalculator يعيد أوقاتاً محلية حاملة ساعة المدينة
  /// المختارة. لحظة الإطلاق الصحيحة هي ساعة المدينة ناقص
  /// فارقها عن UTC، فنبنيها UTC صراحة؛ بذلك يصح التنبيه ولو
  /// اختلفت منطقة ساعة الجهاز عن مدينة المواقيت المختارة.
  static PrayerInstantsForDay prayerInstantsForDay({
    required City city,
    CalculationMethod method = CalculationMethod.egyptian,
    int asrFactor = 1,
  }) {
    return (DateTime day) {
      final PrayerTimes times = PrayerCalculator.compute(
        date: day,
        latitude: city.latitude,
        longitude: city.longitude,
        utcOffsetHours: city.utcOffsetHours,
        method: method,
        asrFactor: asrFactor,
      );
      DateTime instant(DateTime cityClock) => DateTime.utc(
            cityClock.year,
            cityClock.month,
            cityClock.day,
            cityClock.hour,
            cityClock.minute,
            cityClock.second,
          ).subtract(
            Duration(minutes: (city.utcOffsetHours * 60).round()),
          );
      return <PrayerKind, DateTime>{
        PrayerKind.fajr: instant(times.fajr),
        PrayerKind.dhuhr: instant(times.dhuhr),
        PrayerKind.asr: instant(times.asr),
        PrayerKind.maghrib: instant(times.maghrib),
        PrayerKind.isha: instant(times.isha),
      };
    };
  }
}
