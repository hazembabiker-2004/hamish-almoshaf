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

import 'package:hamish_almushaf/core/notifications/notification_models.dart';

/// مواقيت صلوات يوم واحد كلحظات إطلاق حقيقية، يحسبها
/// المستدعي من PrayerCalculator (انظر README.md لطريقة
/// التحويل من ساعة المدينة إلى لحظة epoch).
typedef PrayerInstantsForDay = Map<PrayerKind, DateTime> Function(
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

  /// يبني خطة الإشعارات من [now] لأفق [horizonDays] يوماً.
  ///
  /// [prayerInstantsForDay] مطلوب فقط إن كانت المواقيت مفعلة،
  /// ويستدعى لكل يوم في الأفق. [cityNameAr] يذكر في نص إشعار
  /// الصلاة إن أعطي. ما فات وقته أو ساوى [now] يحذف من الخطة.
  static List<ScheduledNotificationItem> plan({
    required NotificationSettings settings,
    required DateTime now,
    PrayerInstantsForDay? prayerInstantsForDay,
    String? cityNameAr,
    int horizonDays = defaultHorizonDays,
  }) {
    assert(horizonDays >= 1 && horizonDays <= 30, 'الأفق 1..30 يوماً');
    final List<ScheduledNotificationItem> items = <ScheduledNotificationItem>[];
    final DateTime firstDay = DateTime(now.year, now.month, now.day);

    for (int dayOffset = 0; dayOffset < horizonDays; dayOffset++) {
      final DateTime day = firstDay.add(Duration(days: dayOffset));

      if (settings.prayerEnabled && prayerInstantsForDay != null) {
        final Map<PrayerKind, DateTime> instants = prayerInstantsForDay(day);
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
