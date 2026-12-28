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
          items.add(ScheduledNotificationItem(
            id: _prayerIdBase + dayOffset * 10 + prayer.index,
            category: NotificationCategory.prayer,
            title: before == 0
                ? 'حان وقت صلاة ${prayer.nameAr}'
                : 'اقترب وقت صلاة ${prayer.nameAr}',
            body: _prayerBody(prayer, before, cityNameAr),
            triggerAt: instant.subtract(Duration(minutes: before)),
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
        items.add(ScheduledNotificationItem(
          id: _adhkarIdBase + dayOffset * 10,
          category: NotificationCategory.adhkar,
          title: 'أذكار الصباح',
          body: 'ابدأ يومك بأذكار الصباح من حصن المسلم',
          triggerAt: settings.morningAdhkarTime.onDay(day),
        ));
        items.add(ScheduledNotificationItem(
          id: _adhkarIdBase + dayOffset * 10 + 1,
          category: NotificationCategory.adhkar,
          title: 'أذكار المساء',
          body: 'اختم نهارك بأذكار المساء من حصن المسلم',
          triggerAt: settings.eveningAdhkarTime.onDay(day),
        ));
      }

      if (settings.wirdEnabled) {
        items.add(ScheduledNotificationItem(
          id: _wirdIdBase + dayOffset * 10,
          category: NotificationCategory.wird,
          title: 'وردك اليومي',
          body: 'حان وقت وردك من القرآن، ولو آيات قليلة',
          triggerAt: settings.wirdTime.onDay(day),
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
      ));
    }

    final DateTime? fajr = instants[PrayerKind.fajr];
    if (fajr != null) {
      final int before = settings.imsakMinutesBefore;
      if (before > 0) {
        add(
          0,
          'اقترب الإمساك',
          '$dayLabelالإمساك بعد ${arabicIndicDigits(before)} دقيقة$city، '
              'آخر وقت للسحور قبل الفجر',
          fajr.subtract(Duration(minutes: before)),
        );
      }
      if (!prayerAtTime) {
        add(
          1,
          'حان الإمساك',
          '$dayLabelدخل وقت الفجر$city، '
              'إمساكاً مقبولاً وصياماً مباركاً',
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
          '$dayLabelالإفطار بعد ${arabicIndicDigits(before)} دقيقة عند مغرب$city، '
              'تقبل الله صيامك',
          maghrib.subtract(Duration(minutes: before)),
        );
      }
      if (!prayerAtTime) {
        add(
          3,
          'حان الإفطار',
          '$dayLabelدخل وقت المغرب$city، '
              'أفطر على خير وتقبل الله صيامك',
          maghrib,
        );
      }
    }
    return items;
  }

  static String _prayerBody(
    PrayerKind prayer,
    int minutesBefore,
    String? cityNameAr,
  ) {
    final String city =
        cityNameAr == null || cityNameAr.isEmpty ? '' : ' في $cityNameAr';
    if (minutesBefore == 0) {
      return 'دخل وقت صلاة ${prayer.nameAr}$city، حي على الصلاة';
    }
    return 'صلاة ${prayer.nameAr}$city بعد $minutesBefore دقيقة';
  }
}
