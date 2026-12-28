/// نماذج الإشعارات المحلية في «هامش المصحف»: قنوات مواقيت
/// وأذكار وورد، وإعدادات أوقات قابلة للضبط، بلا Firebase
/// وبلا Supabase. العقد الكامل في README.md بجانب هذا الملف.
library;

import 'package:flutter/foundation.dart';

/// فئة الإشعار، وهي نفسها قناة Android التي يعرض عليها.
enum NotificationCategory {
  /// مواقيت الصلاة الخمس.
  prayer('hamish_prayer', 'مواقيت الصلاة'),

  /// أذكار الصباح والمساء.
  adhkar('hamish_adhkar', 'الأذكار'),

  /// الورد اليومي.
  wird('hamish_wird', 'الورد اليومي');

  const NotificationCategory(this.channelId, this.nameAr);

  /// معرف قناة Android حرفياً كما في NotificationChannels.kt.
  final String channelId;

  /// اسم الفئة كما يعرض في الإعدادات.
  final String nameAr;

  /// الفئة من معرف قناتها، أو null إن لم تعرف.
  static NotificationCategory? fromChannelId(String channelId) {
    for (final NotificationCategory category in values) {
      if (category.channelId == channelId) {
        return category;
      }
    }
    return null;
  }
}

/// الصلوات الخمس التي ينبه عند دخول وقتها؛ الشروق ليس صلاة
/// فلا إشعار له، وأذكار الصباح لها وقتها المضبوط وحدها.
enum PrayerKind {
  fajr('الفجر'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const PrayerKind(this.nameAr);

  /// اسم الصلاة كما يعرض في الإشعار.
  final String nameAr;
}

/// وقت من اليوم بساعة ودقيقة على ساعة الجهاز، لأذكار الصباح
/// والمساء والورد؛ قابل للضبط من الإعدادات.
@immutable
final class DayTime {
  const DayTime(this.hour, this.minute)
      : assert(hour >= 0 && hour <= 23, 'الساعة 0..23'),
        assert(minute >= 0 && minute <= 59, 'الدقيقة 0..59');

  factory DayTime.fromJson(Map<String, Object?> json) {
    final Object? hour = json['hour'];
    final Object? minute = json['minute'];
    if (hour is! int || minute is! int) {
      throw FormatException('وقت ناقص الحقول: $json');
    }
    return DayTime(hour, minute);
  }

  final int hour;
  final int minute;

  /// هذا الوقت في يوم [day] على ساعة الجهاز المحلية.
  DateTime onDay(DateTime day) =>
      DateTime(day.year, day.month, day.day, hour, minute);

  Map<String, Object?> toJson() =>
      <String, Object?>{'hour': hour, 'minute': minute};

  @override
  bool operator ==(Object other) =>
      other is DayTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

/// إعدادات الإشعارات كما يضبطها المستخدم؛ كل فئة مغلقة
/// افتراضياً فلا إشعار ولا طلب إذن حتى يفعّل هو بنفسه.
@immutable
final class NotificationSettings {
  const NotificationSettings({
    this.prayerEnabled = false,
    this.adhkarEnabled = false,
    this.wirdEnabled = false,
    this.prayerReminderMinutesBefore = 0,
    this.morningAdhkarTime = const DayTime(6, 0),
    this.eveningAdhkarTime = const DayTime(17, 0),
    this.wirdTime = const DayTime(20, 0),
  }) : assert(
          prayerReminderMinutesBefore >= 0 && prayerReminderMinutesBefore <= 60,
          'التذكير قبل الصلاة 0..60 دقيقة',
        );

  factory NotificationSettings.fromJson(Map<String, Object?> json) {
    DayTime time(String key, DayTime fallback) {
      final Object? raw = json[key];
      return raw is Map<String, Object?> ? DayTime.fromJson(raw) : fallback;
    }

    const NotificationSettings defaults = NotificationSettings();
    final Object? reminder = json['prayerReminderMinutesBefore'];
    return NotificationSettings(
      prayerEnabled: json['prayerEnabled'] == true,
      adhkarEnabled: json['adhkarEnabled'] == true,
      wirdEnabled: json['wirdEnabled'] == true,
      prayerReminderMinutesBefore: reminder is int ? reminder.clamp(0, 60) : 0,
      morningAdhkarTime: time('morningAdhkarTime', defaults.morningAdhkarTime),
      eveningAdhkarTime: time('eveningAdhkarTime', defaults.eveningAdhkarTime),
      wirdTime: time('wirdTime', defaults.wirdTime),
    );
  }

  /// تنبيه عند دخول وقت كل صلاة.
  final bool prayerEnabled;

  /// تنبيه أذكار الصباح والمساء.
  final bool adhkarEnabled;

  /// تنبيه الورد اليومي.
  final bool wirdEnabled;

  /// دقائق التذكير قبل وقت الصلاة؛ صفر يعني عند الوقت نفسه.
  final int prayerReminderMinutesBefore;

  /// وقت أذكار الصباح على ساعة الجهاز.
  final DayTime morningAdhkarTime;

  /// وقت أذكار المساء على ساعة الجهاز.
  final DayTime eveningAdhkarTime;

  /// وقت الورد اليومي على ساعة الجهاز.
  final DayTime wirdTime;

  /// هل أي فئة مفعلة؟
  bool get anyEnabled => prayerEnabled || adhkarEnabled || wirdEnabled;

  /// هل الفئة مفعلة في هذه الإعدادات؟
  bool isEnabled(NotificationCategory category) => switch (category) {
        NotificationCategory.prayer => prayerEnabled,
        NotificationCategory.adhkar => adhkarEnabled,
        NotificationCategory.wird => wirdEnabled,
      };

  NotificationSettings copyWith({
    bool? prayerEnabled,
    bool? adhkarEnabled,
    bool? wirdEnabled,
    int? prayerReminderMinutesBefore,
    DayTime? morningAdhkarTime,
    DayTime? eveningAdhkarTime,
    DayTime? wirdTime,
  }) {
    return NotificationSettings(
      prayerEnabled: prayerEnabled ?? this.prayerEnabled,
      adhkarEnabled: adhkarEnabled ?? this.adhkarEnabled,
      wirdEnabled: wirdEnabled ?? this.wirdEnabled,
      prayerReminderMinutesBefore:
          prayerReminderMinutesBefore ?? this.prayerReminderMinutesBefore,
      morningAdhkarTime: morningAdhkarTime ?? this.morningAdhkarTime,
      eveningAdhkarTime: eveningAdhkarTime ?? this.eveningAdhkarTime,
      wirdTime: wirdTime ?? this.wirdTime,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'prayerEnabled': prayerEnabled,
        'adhkarEnabled': adhkarEnabled,
        'wirdEnabled': wirdEnabled,
        'prayerReminderMinutesBefore': prayerReminderMinutesBefore,
        'morningAdhkarTime': morningAdhkarTime.toJson(),
        'eveningAdhkarTime': eveningAdhkarTime.toJson(),
        'wirdTime': wirdTime.toJson(),
      };

  @override
  bool operator ==(Object other) =>
      other is NotificationSettings &&
      other.prayerEnabled == prayerEnabled &&
      other.adhkarEnabled == adhkarEnabled &&
      other.wirdEnabled == wirdEnabled &&
      other.prayerReminderMinutesBefore == prayerReminderMinutesBefore &&
      other.morningAdhkarTime == morningAdhkarTime &&
      other.eveningAdhkarTime == eveningAdhkarTime &&
      other.wirdTime == wirdTime;

  @override
  int get hashCode => Object.hash(
        prayerEnabled,
        adhkarEnabled,
        wirdEnabled,
        prayerReminderMinutesBefore,
        morningAdhkarTime,
        eveningAdhkarTime,
        wirdTime,
      );
}

/// إشعار واحد جاهز للجدولة: معرف ثابت وفئة ونص ووقت إطلاق.
/// يحسب في Dart كاملاً ويمرر إلى Android كما هو.
@immutable
final class ScheduledNotificationItem {
  const ScheduledNotificationItem({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.triggerAt,
  });

  /// معرف ثابت؛ إعادة جدولة المعرف نفسه تستبدل القديم.
  /// النطاقات موثقة في README.md.
  final int id;

  final NotificationCategory category;
  final String title;
  final String body;

  /// لحظة الإطلاق؛ تمرر إلى Android بمللي ثانية من epoch.
  final DateTime triggerAt;

  /// صورة العقد كما تعبر MethodChannel.
  Map<String, Object?> toChannelMap() => <String, Object?>{
        'id': id,
        'channel': category.channelId,
        'title': title,
        'body': body,
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      };

  @override
  bool operator ==(Object other) =>
      other is ScheduledNotificationItem &&
      other.id == id &&
      other.category == category &&
      other.title == title &&
      other.body == body &&
      other.triggerAt == triggerAt;

  @override
  int get hashCode => Object.hash(id, category, title, body, triggerAt);
}

/// حالة إذني النظام كما هي فعلاً، لعرضها بصدق في الإعدادات.
@immutable
final class NotificationPermissionStatus {
  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmsAllowed,
    required this.sdkInt,
  });

  /// إذن عرض الإشعارات؛ قبل Android 13 ممنوح دائماً.
  final bool notificationsGranted;

  /// إذن المنبهات الدقيقة؛ قبل Android 12 مسموح دائماً.
  /// غيابه لا يلغي الإشعارات لكنها قد تتأخر عن وقتها.
  final bool exactAlarmsAllowed;

  /// مستوى Android على الجهاز.
  final int sdkInt;
}

/// حصيلة جدولة دفعة واحدة كما أبلغها Android بصدق.
@immutable
final class ScheduleResult {
  const ScheduleResult({
    required this.scheduled,
    required this.exact,
    required this.inexact,
    required this.skippedPast,
  });

  /// كم إشعاراً جدول فعلاً.
  final int scheduled;

  /// كم منها بمنبه دقيق يصل في وقته.
  final int exact;

  /// كم منها بمنبه غير دقيق قد يؤخره النظام.
  final int inexact;

  /// كم رفض لأن وقته فات؛ لا يعرض متأخراً.
  final int skippedPast;
}
