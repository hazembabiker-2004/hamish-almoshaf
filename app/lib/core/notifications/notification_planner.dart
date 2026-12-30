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
    String? cityNameAr,
    int horizonDays = defaultHorizonDays,
  }) {
    assert(horizonDays >= 1 && horizonDays <= 30, 'الأفق 1..30 يوماً');
    final List<ScheduledNotificationItem> items = <ScheduledNotificationItem>[];
    final DateTime firstDay = DateTime(now.year, now.month, now.day);

    for (int dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final DateTime day = firstDay.add(Duration(days: dayOffset));

      final Map<PrayerKind, DateTime>? instants =
          (settings.prayerEnabled || settings.ramadanEnabled) &&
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
    final bool prayerAtTime =
        settings.prayerEnabled && settings.prayerReminderMinutesBefore == 0;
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

  /// ساعة عربية بأرقام مشرقية وصباحاً/مساءً على ساعة الجهاز.
  static String _clockAr(DateTime moment) {
    final DateTime local = moment.toLocal();
    final int hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final String minute = local.minute
        .toString()
        .padLeft(2, '0')
        .split('')
        .map(arabicIndicDigits)
        .join();
    final String suffix = local.hour < 12 ? 'صباحاً' : 'مساءً';
    return '${arabicIndicDigits(hour12)}:$minute $suffix';
  }

  static String _joinData(List<String> parts) =>
      parts.where((String part) => part.isNotEmpty).join(' · ');
}
