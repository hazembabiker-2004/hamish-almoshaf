/// خدمة الإشعارات المحلية: تحفظ الإعدادات، وتحسب المواقيت في
/// Dart بـ PrayerCalculator، وتخطط أفق أيام، وتجدوله عند
/// Android. بلا Firebase وبلا Supabase وبلا أي خادم.
///
/// قاعدتا صدق تحكمانها:
/// - إذن الإشعارات يطلب عند تفعيل المستخدم فقط
///   ([applySettings] بفئة مفعلة)، ولا يطلب أبداً عند فتح
///   التطبيق أو تجديد الأفق ([refresh]).
/// - غياب إذن المنبهات الدقيقة لا يخفى: حصيلة الجدولة تقول
///   كم إشعاراً غير دقيق قد يتأخر، لتعرضه الواجهة للمستخدم.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart';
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
  })  : _platform = platform ?? MethodChannelNotificationsPlatform(),
        _clock = clock ?? DateTime.now;

  static const String _settingsKey = 'hamish_notifications_settings_v1';

  final NotificationsPlatform _platform;
  final DateTime Function() _clock;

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

  /// إشعار تجريبي فوري لفئة، لزر «تجربة» في الإعدادات؛
  /// false بصدق إن كان الإذن مرفوضاً فلم يعرض شيء.
  Future<bool> showTest(NotificationCategory category) {
    return _platform.showNow(ScheduledNotificationItem(
      id: 900000 + category.index,
      category: category,
      title: 'هامش المصحف',
      body: 'هكذا سيصلك تنبيه ${category.nameAr}',
      triggerAt: _clock(),
    ));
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
    final List<ScheduledNotificationItem> plan = NotificationPlanner.plan(
      settings: settings,
      now: _clock(),
      prayerInstantsForDay: prayerInstantsForDay(
        city: city,
        method: method,
        asrFactor: asrFactor,
      ),
      ramadanDayForDay: ramadanDayForDay(manualTrial: ramadanManualTrial),
      cityNameAr: city.nameAr,
    );
    final ScheduleResult result = await _platform.schedule(plan);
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
