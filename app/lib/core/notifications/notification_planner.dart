/// مخطط الإشعارات: يحول الإعدادات ومواقيت محسوبة في Dart إلى
/// قائمة إشعارات جاهزة للجدولة. منطق نقي بلا منصة وبلا
/// تخزين، فيختبر على المضيف مباشرة.
///
/// لماذا أفق أيام؟ المنبهات المحلية لا تتجدد وحدها بعد نفاد
/// ما جدول، ولا خادم يوقظ التطبيق. نجدول [defaultHorizonDays]
/// أيام مقدماً، وكل فتح للتطبيق أو تغيير إعدادات يجدد الأفق،
/// وإعادة الإقلاع تسلّح ما بقي منه. إن لم يفتح التطبيق أسبوعاً
/// كاملاً توقفت الإشعارات حتى يفتح؛ هذا حد صادق للتصميم
/// المحلي الخالص، موثق للمستخدم في README.md.
library;

import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show arabicIndicDigits;
import 'package:hamish_almushaf/core/notifications/notification_models.dart';

/// مواقيت صلوات يوم واحد كلحظات إطلاق حقيقية، يحسبها
/// المستدعي من PrayerCalculator (انظر README.md لطريقة
/// التحويل من ساعة المدينة إلى لحظة epoch).
typedef PrayerInstantsForDay = Map<PrayerKind, DateTime> Function(
  DateTime day,
);

/// يوم رمضان ليوم ميلادي: ١..٣٠ داخل الشهر بالتقويم الهجري
/// الحسابي، وصفر في يوم تجربة يدوية لوضع رمضان خارج الشهر
/// (نشط بلا رقم يوم يدّعى)، وفارغ خارج رمضان فلا تنبيه إفطار
/// ولا إمساك. يحسبه المستدعي من HijriDate وحالة التجربة.
typedef RamadanDayForDay = int? Function(DateTime day);

/// ذكر كامل يختاره المستدعي من القرآن والسنة ليوم ووقت: نصه
/// ومصدره وعدد تكراره. يظهر كله في جسم الإشعار الغني،
/// والمصدر والتكرار في سطر بياناته. فارغ يعني نصاً عاماً.
typedef DhikrForSlot = ({String text, String source, int repeat})? Function(
  DateTime day,
  String slot,
);

/// آية كاملة يختارها المستدعي من المصحف ليوم الورد: نصها
/// واسم سورتها ورقمها، تظهر كلها في إشعار الورد الغني.
typedef AyahForDay = ({String text, String surahNameAr, int ayahNo})? Function(
  DateTime day,
);

abstract final class NotificationPlanner {
  /// أيام الجدولة المقدمة الافتراضية.
  static const int defaultHorizonDays = 7;

  /// نطاقات المعرفات الثابتة؛ لا تتداخل بين الفئات ولا بين
  /// أيام الأفق، وإعادة التخطيط تولد المعرفات نفسها فتستبدل
  /// الجدولة القديمة بدل مضاعفتها.
  static const int _prayerIdBase = 100000;
  static const int _adhkarIdBase = 200000;
  static const int _wirdIdBase = 300000;
  static const int _ramadanIdBase = 400000;

  /// معرفات منبهات الأذان المستقلة حين يكون تذكير الصلاة
  /// قبل وقتها أو تنبيهها مغلقاً والأذان مفعّلاً؛ الأذان
  /// عند الوقت نفسه دائماً لا قبل التذكير أبداً.
  static const int _adhanIdBase = 150000;

  /// معرف «ذكر كل ٣ دقائق» الواحد: منبه واحد يدور ذاتياً
  /// عند Android ويستبدل إشعاره المعروض نفسه كل مرة، فلا
  /// تكدس في الدرج ولا آلاف المنبهات المجدولة مقدماً.
  static const int frequentDhikrId = 210000;

  /// كل كم دقيقة يأتي ذكر جديد افتراضياً؛ يعدّله
  /// المستخدم من إعدادات إشعارات الذكر بسهولة.
  static const int frequentDhikrEveryMinutes = 3;

  /// بداية الهدوء الليلي ونهايته افتراضياً على ساعة
  /// الجهاز؛ وقتاهما يعدّلان من الإعدادات أيضاً.
  static const int quietNightStartHour = 23;
  static const int quietNightEndHour = 5;

  /// هل اللحظة داخل نافذة الهدوء؟ النافذة قد تعبر
  /// منتصف الليل (٢٣:٠٠–٠٥:٠٠) أو لا تعبره.
  static bool isQuietNight(
    DateTime moment, {
    int startMinutes = quietNightStartHour * 60,
    int endMinutes = quietNightEndHour * 60,
  }) {
    if (startMinutes == endMinutes) return false;
    final DateTime local = moment.toLocal();
    final int minute = local.hour * 60 + local.minute;
    return startMinutes < endMinutes
        ? minute >= startMinutes && minute < endMinutes
        : minute >= startMinutes || minute < endMinutes;
  }

  /// أول لحظة يجوز فيها ذكر متكرر عند [candidate] أو
  /// بعدها: داخل الهدوء تؤجل إلى نهايته، وخارجه كما هي.
  static DateTime nextFrequentTrigger(
    DateTime candidate, {
    required bool quietNight,
    int startMinutes = quietNightStartHour * 60,
    int endMinutes = quietNightEndHour * 60,
  }) {
    if (!quietNight ||
        !isQuietNight(
          candidate,
          startMinutes: startMinutes,
          endMinutes: endMinutes,
        )) {
      return candidate;
    }
    final DateTime local = candidate.toLocal();
    DateTime end = DateTime(
      local.year,
      local.month,
      local.day,
      endMinutes ~/ 60,
      endMinutes % 60,
    );
    if (!end.isAfter(local)) {
      end = end.add(const Duration(days: 1));
    }
    return end;
  }

  /// عنصر الذكر المتكرر الأول من [pool]، أو null إن
  /// أوقف أو خلت المجموعة. الفاصل ووقتا الهدوء من
  /// إعدادات المستخدم، وAndroid يكمل الدوران بذكر
  /// جديد كل مرة.
  static ScheduledNotificationItem? frequentDhikrItem({
    required NotificationSettings settings,
    required DateTime now,
    required List<({String text, String source, int repeat})> pool,
  }) {
    if (!settings.frequentDhikrEnabled || pool.isEmpty) {
      return null;
    }
    final int interval = settings.frequentDhikrIntervalMinutes.clamp(1, 120);
    final int quietStart = settings.frequentDhikrQuietStart.hour * 60 +
        settings.frequentDhikrQuietStart.minute;
    final int quietEnd = settings.frequentDhikrQuietEnd.hour * 60 +
        settings.frequentDhikrQuietEnd.minute;
    final int index =
        (now.millisecondsSinceEpoch ~/ (interval * 60000)) % pool.length;
    final ({String text, String source, int repeat}) dhikr = pool[index];
    return ScheduledNotificationItem(
      id: frequentDhikrId,
      category: NotificationCategory.adhkar,
      title: 'ذكر',
      body: dhikr.text,
      triggerAt: nextFrequentTrigger(
        now.add(Duration(minutes: interval)),
        quietNight: settings.frequentDhikrQuietNightEnabled,
        startMinutes: quietStart,
        endMinutes: quietEnd,
      ),
      subText: _joinData(<String>[
        dhikr.source,
        if (dhikr.repeat > 1) 'يكرر ${arabicIndicDigits(dhikr.repeat)} مرات',
      ]),
      section: 'adhkar',
      listenSection: 'adhkar',
      repeatEveryMinutes: interval,
      quietNight: settings.frequentDhikrQuietNightEnabled,
      quietStartMinutes: quietStart,
      quietEndMinutes: quietEnd,
      dhikrPool: pool,
      poolIndex: index,
    );
  }

  /// يبني خطة الإشعارات من [now] لأفق [horizonDays] يوماً.
  ///
  /// [prayerInstantsForDay] مطلوب إن كانت المواقيت أو رمضان
  /// مفعلاً، ويستدعى لكل يوم في الأفق. [ramadanDayForDay]
  /// مطلوب إن كان رمضان مفعلاً ويقرر أيام الشهر أو التجربة.
  /// [cityNameAr] يذكر في نص الإشعار إن أعطي. ما فات وقته أو
  /// ساوى [now] يحذف من الخطة.
  static List<ScheduledNotificationItem> plan({
    required NotificationSettings settings,
    required DateTime now,
    PrayerInstantsForDay? prayerInstantsForDay,
    RamadanDayForDay? ramadanDayForDay,
    DhikrForSlot? dhikrForSlot,
    AyahForDay? ayahForDay,
    List<({String text, String source, int repeat})> frequentDhikrPool =
        const <({String text, String source, int repeat})>[],
    String? cityNameAr,
    int horizonDays = defaultHorizonDays,
  }) {
    assert(horizonDays >= 1 && horizonDays <= 30, 'الأفق 1..30 يوماً');
    final List<ScheduledNotificationItem> items = <ScheduledNotificationItem>[];
    final DateTime firstDay = DateTime(now.year, now.month, now.day);

    for (int dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final DateTime day = firstDay.add(Duration(days: dayOffset));

      final Map<PrayerKind, DateTime>? instants = (settings.prayerEnabled ||
                  settings.ramadanEnabled ||
                  settings.adhanActive) &&
              prayerInstantsForDay != null
          ? prayerInstantsForDay(day)
          : null;
      if (settings.prayerEnabled && instants != null) {
        for (final PrayerKind prayer in PrayerKind.values) {
          final DateTime? instant = instants[prayer];
          if (instant == null) {
            continue;
          }
          final int before = settings.prayerReminderMinutesBefore;
          final ({String text, String source, int repeat})? dhikr =
              dhikrForSlot?.call(day, 'afterPrayer${prayer.index}');
          items.add(ScheduledNotificationItem(
            id: _prayerIdBase + dayOffset * 10 + prayer.index,
            category: NotificationCategory.prayer,
            title: before == 0
                ? 'حان وقت صلاة ${prayer.nameAr}'
                : 'اقترب وقت صلاة ${prayer.nameAr}',
            body: _prayerBody(prayer, before, cityNameAr, instant, dhikr),
            triggerAt: instant.subtract(Duration(minutes: before)),
            subText: _joinData(<String>[
              'صلاة ${prayer.nameAr}',
              _clockAr(instant),
              if (cityNameAr != null && cityNameAr.isNotEmpty) cityNameAr,
              if (dhikr != null) dhikr.source,
            ]),
            section: 'prayer',
            snoozeMinutes: 15,
            // الأذان يلحق بتنبيه الوقت نفسه فقط؛ التذكير
            // المبكر لا يؤذن قبله أبداً وله منبه أذان مستقل.
            adhanFilePath: before == 0 && settings.adhanActive
                ? settings.adhanFilePath
                : '',
            adhanMuezzinNameAr: before == 0 && settings.adhanActive
                ? settings.adhanMuezzinNameAr
                : '',
          ));
        }
      }

      if (settings.adhanActive &&
          instants != null &&
          (!settings.prayerEnabled ||
              settings.prayerReminderMinutesBefore > 0)) {
        for (final PrayerKind prayer in PrayerKind.values) {
          final DateTime? instant = instants[prayer];
          if (instant == null) {
            continue;
          }
          items.add(ScheduledNotificationItem(
            id: _adhanIdBase + dayOffset * 10 + prayer.index,
            category: NotificationCategory.prayer,
            title: 'حان وقت صلاة ${prayer.nameAr}',
            body: 'دخل وقت صلاة ${prayer.nameAr}'
                '${cityNameAr == null || cityNameAr.isEmpty ? '' : ' في $cityNameAr'} '
                'الساعة ${_clockAr(instant)}، حي على الصلاة'
                '${settings.adhanMuezzinNameAr.isEmpty ? '' : '، بأذان ${settings.adhanMuezzinNameAr}'}',
            triggerAt: instant,
            subText: _joinData(<String>[
              'صلاة ${prayer.nameAr}',
              _clockAr(instant),
              if (cityNameAr != null && cityNameAr.isNotEmpty) cityNameAr,
              if (settings.adhanMuezzinNameAr.isNotEmpty)
                'أذان ${settings.adhanMuezzinNameAr}',
            ]),
            section: 'prayer',
            adhanFilePath: settings.adhanFilePath,
            adhanMuezzinNameAr: settings.adhanMuezzinNameAr,
          ));
        }
      }

      if (settings.ramadanEnabled && instants != null) {
        final int? ramadanDay = ramadanDayForDay?.call(day);
        if (ramadanDay != null) {
          items.addAll(_ramadanItems(
            settings: settings,
            instants: instants,
            ramadanDay: ramadanDay,
            dayOffset: dayOffset,
            cityNameAr: cityNameAr,
          ));
        }
      }

      if (settings.adhkarEnabled) {
        items.add(_adhkarItem(
          id: _adhkarIdBase + dayOffset * 10,
          title: 'أذكار الصباح',
          fallback: 'ابدأ يومك بأذكار الصباح من القرآن والسنة',
          dhikr: dhikrForSlot?.call(day, 'morning'),
          triggerAt: settings.morningAdhkarTime.onDay(day),
        ));
        items.add(_adhkarItem(
          id: _adhkarIdBase + dayOffset * 10 + 1,
          title: 'أذكار المساء',
          fallback: 'اختم نهارك بأذكار المساء من القرآن والسنة',
          dhikr: dhikrForSlot?.call(day, 'evening'),
          triggerAt: settings.eveningAdhkarTime.onDay(day),
        ));
      }

      if (settings.dailyDhikrEnabled) {
        items.add(_adhkarItem(
          id: _adhkarIdBase + dayOffset * 10 + 2,
          title: 'ذكر اليوم',
          fallback: 'ذكر من القرآن والسنة يرافق نهارك',
          dhikr: dhikrForSlot?.call(day, 'dailyDhikr'),
          triggerAt: settings.dailyDhikrTime.onDay(day),
        ));
      }

      if (settings.dailyAyahEnabled) {
        // آية مختلفة عن آية الورد المسائية: منتقي اليوم التالي
        // بذرة اختيار فقط، لا ادعاء تاريخ.
        final ({String text, String surahNameAr, int ayahNo})? ayah =
            ayahForDay?.call(day.add(const Duration(days: 1)));
        final DateTime triggerAt = settings.dailyAyahTime.onDay(day);
        items.add(ScheduledNotificationItem(
          id: _wirdIdBase + dayOffset * 10 + 1,
          category: NotificationCategory.wird,
          title: 'آية اليوم',
          body: ayah == null
              ? 'آية من كتاب الله ترافق صباحك'
              : '${ayah.text} ﴿سورة ${ayah.surahNameAr}، '
                  'الآية ${arabicIndicDigits(ayah.ayahNo)}﴾',
          triggerAt: triggerAt,
          subText: _joinData(<String>[
            if (ayah != null)
              'سورة ${ayah.surahNameAr} · الآية ${arabicIndicDigits(ayah.ayahNo)}',
            'آية اليوم',
            _clockAr(triggerAt),
          ]),
          section: 'mushaf',
          listenSection: 'reciters',
          snoozeMinutes: 15,
        ));
      }

      if (settings.wirdEnabled) {
        final ({String text, String surahNameAr, int ayahNo})? ayah =
            ayahForDay?.call(day);
        final DateTime triggerAt = settings.wirdTime.onDay(day);
        items.add(ScheduledNotificationItem(
          id: _wirdIdBase + dayOffset * 10,
          category: NotificationCategory.wird,
          title: 'وردك اليومي',
          body: ayah == null
              ? 'حان وقت وردك من القرآن، ولو آيات قليلة'
              : '${ayah.text} ﴿سورة ${ayah.surahNameAr}، '
                  'الآية ${arabicIndicDigits(ayah.ayahNo)}﴾\n'
                  'حان وقت وردك اليومي من القرآن',
          triggerAt: triggerAt,
          subText: _joinData(<String>[
            if (ayah != null)
              'سورة ${ayah.surahNameAr} · الآية ${arabicIndicDigits(ayah.ayahNo)}',
            'الورد اليومي',
            _clockAr(triggerAt),
          ]),
          section: 'mushaf',
          listenSection: 'reciters',
          snoozeMinutes: 15,
        ));
      }
    }

    final ScheduledNotificationItem? frequent = frequentDhikrItem(
      settings: settings,
      now: now,
      pool: frequentDhikrPool,
    );
    if (frequent != null) {
      items.add(frequent);
    }
    items.removeWhere(
      (ScheduledNotificationItem item) => !item.triggerAt.isAfter(now),
    );
    items.sort(
      (ScheduledNotificationItem a, ScheduledNotificationItem b) =>
          a.triggerAt.compareTo(b.triggerAt),
    );
    return List<ScheduledNotificationItem>.unmodifiable(items);
  }

  /// تنبيهات يوم رمضاني واحد: قبل الإمساك وعنده (فجر اليوم)
  /// وقبل الإفطار وعنده (مغرب اليوم)، بمعرفات
  /// 400000 + يوم×10 + خانة (0 قبل الإمساك، 1 عنده،
  /// 2 قبل الإفطار، 3 عنده). دقائق قبل صفر تعني بلا تنبيه
  /// قبل، وتنبيه «عنده» دائم. إن كانت مواقيت الصلاة مفعلة
  /// عند الوقت نفسه بلا دقائق قبل، لم يتكرر تنبيه «عنده» في
  /// اللحظة نفسها لأن تنبيه الفجر أو المغرب يقوم مقامه.
  static List<ScheduledNotificationItem> _ramadanItems({
    required NotificationSettings settings,
    required Map<PrayerKind, DateTime> instants,
    required int ramadanDay,
    required int dayOffset,
    required String? cityNameAr,
  }) {
    final List<ScheduledNotificationItem> items = <ScheduledNotificationItem>[];
    final String city =
        cityNameAr == null || cityNameAr.isEmpty ? '' : ' في $cityNameAr';
    final String dayLabel = ramadanDay >= 1
        ? 'اليوم ${arabicIndicDigits(ramadanDay)} من رمضان · '
        : '';
    // تنبيه «عنده» لا يكرر إن غطى اللحظة نفسها تنبيه صلاة
    // عند وقتها أو منبه أذان مستقل أو ملحق بها.
    final bool prayerAtTime =
        (settings.prayerEnabled && settings.prayerReminderMinutesBefore == 0) ||
            settings.adhanActive;
    void add(int slot, String title, String body, DateTime triggerAt) {
      items.add(ScheduledNotificationItem(
        id: _ramadanIdBase + dayOffset * 10 + slot,
        category: NotificationCategory.ramadan,
        title: title,
        body: body,
        triggerAt: triggerAt,
        subText: _joinData(<String>[
          if (ramadanDay >= 1)
            'اليوم ${arabicIndicDigits(ramadanDay)} من رمضان',
          _clockAr(triggerAt),
          if (cityNameAr != null && cityNameAr.isNotEmpty) cityNameAr,
        ]),
        section: 'ramadan',
        snoozeMinutes: 15,
      ));
    }

    final DateTime? fajr = instants[PrayerKind.fajr];
    if (fajr != null) {
      final int before = settings.imsakMinutesBefore;
      if (before > 0) {
        add(
          0,
          'اقترب الإمساك',
          '$dayLabelالإمساك بعد ${arabicIndicDigits(before)} دقيقة$city '
              'عند فجر ${_clockAr(fajr)}، آخر وقت للسحور قبل الفجر',
          fajr.subtract(Duration(minutes: before)),
        );
      }
      if (!prayerAtTime) {
        add(
          1,
          'حان الإمساك',
          '$dayLabelدخل وقت الفجر$city الساعة ${_clockAr(fajr)}، '
              'إمساكاً مقبولاً وصياماً مباركاً، '
              'اللهم أعنا على صيامه وقيامه',
          fajr,
        );
      }
    }
    final DateTime? maghrib = instants[PrayerKind.maghrib];
    if (maghrib != null) {
      final int before = settings.iftarMinutesBefore;
      if (before > 0) {
        add(
          2,
          'اقترب الإفطار',
          '$dayLabelالإفطار بعد ${arabicIndicDigits(before)} دقيقة عند '
              'مغرب$city الساعة ${_clockAr(maghrib)}، تقبل الله صيامك',
          maghrib.subtract(Duration(minutes: before)),
        );
      }
      if (!prayerAtTime) {
        add(
          3,
          'حان الإفطار',
          '$dayLabelدخل وقت المغرب$city الساعة ${_clockAr(maghrib)}، '
              'أفطر على خير وتقبل الله صيامك، '
              'اللهم لك الحمد على ما رزقتنا',
          maghrib,
        );
      }
    }
    return items;
  }

  static ScheduledNotificationItem _adhkarItem({
    required int id,
    required String title,
    required String fallback,
    required ({String text, String source, int repeat})? dhikr,
    required DateTime triggerAt,
  }) {
    return ScheduledNotificationItem(
      id: id,
      category: NotificationCategory.adhkar,
      title: title,
      body: dhikr == null ? fallback : '$title\n${dhikr.text}',
      triggerAt: triggerAt,
      subText: _joinData(<String>[
        if (dhikr != null) dhikr.source,
        if (dhikr != null && dhikr.repeat > 1)
          'يكرر ${arabicIndicDigits(dhikr.repeat)} مرات',
        _clockAr(triggerAt),
      ]),
      section: 'adhkar',
      listenSection: 'adhkar',
      snoozeMinutes: 15,
    );
  }

  static String _prayerBody(
    PrayerKind prayer,
    int minutesBefore,
    String? cityNameAr,
    DateTime instant,
    ({String text, String source, int repeat})? dhikr,
  ) {
    final String city =
        cityNameAr == null || cityNameAr.isEmpty ? '' : ' في $cityNameAr';
    final String head = minutesBefore == 0
        ? 'دخل وقت صلاة ${prayer.nameAr}$city الساعة '
            '${_clockAr(instant)}، حي على الصلاة'
        : 'صلاة ${prayer.nameAr}$city بعد '
            '${arabicIndicDigits(minutesBefore)} دقيقة، '
            'وقتها ${_clockAr(instant)}';
    if (dhikr == null) {
      return head;
    }
    final String repeat =
        dhikr.repeat > 1 ? ' (${arabicIndicDigits(dhikr.repeat)} مرات)' : '';
    return '$head\nمن أذكار بعد الصلاة: ${dhikr.text}$repeat';
  }

  /// ساعة عربية بأرقام مشرقية والساعة فقط على ساعة الجهاز.
  static String _clockAr(DateTime moment) {
    final DateTime local = moment.toLocal();
    final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String minute = local.minute
        .toString()
        .padLeft(2, '0')
        .split('')
        .map(arabicIndicDigits)
        .join();
    return '${arabicIndicDigits(hour12)}:$minute';
  }

  static String _joinData(List<String> parts) =>
      parts.where((String part) => part.isNotEmpty).join(' · ');
}
