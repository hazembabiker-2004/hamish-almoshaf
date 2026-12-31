/// عقد منصة الإشعارات المحلية وتنفيذه بـ MethodChannel أصلي،
/// بلا أي حزمة خارجية وبلا Firebase وبلا Supabase، حماية
/// لسقف حجم التطبيق وبناء APK اليدوي. يقابل هذا الملف كود
/// Kotlin في android/.../quran/notifications/.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart';

/// اسم قناة MethodChannel حرفياً كما في Kotlin.
abstract final class NotificationsChannel {
  static const String name = 'app.hamishalmushaf.quran/notifications';
}

/// ما تحتاجه الخدمة من نظام Android؛ تنفيذ وهمي في الاختبارات.
abstract interface class NotificationsPlatform {
  /// حالة إذني الإشعارات والمنبهات الدقيقة الآن، بلا طلب.
  Future<NotificationPermissionStatus> permissionStatus();

  /// يطلب إذن الإشعارات من المستخدم؛ يستدعى عند تفعيله
  /// للإشعارات، وفي تدفق أذونات أول فتح الذي أمر به صاحب
  /// التطبيق واحداً واحداً. يعيد المنح.
  Future<bool> requestNotificationPermission();

  /// يفتح شاشة منح المنبهات الدقيقة إن لزمت؛ false إن لا
  /// حاجة أو تعذر الفتح. يعرض على المستخدم أولاً ولا يفتح
  /// تلقائياً.
  Future<bool> openExactAlarmSettings();

  /// يفتح إعدادات إشعارات التطبيق في النظام.
  Future<bool> openNotificationSettings();

  /// يجدول دفعة إشعارات جاهزة؛ الماضي منها يرفض ويعدّ.
  Future<ScheduleResult> schedule(List<ScheduledNotificationItem> items);

  /// يلغي إشعارات بمعرفاتها؛ يعيد عدد الملغى.
  Future<int> cancel(List<int> ids);

  /// يلغي كل إشعارات فئة واحدة؛ يعيد عدد الملغى.
  Future<int> cancelCategory(NotificationCategory category);

  /// يلغي كل الإشعارات المجدولة؛ يعيد عدد الملغى.
  Future<int> cancelAll();

  /// ما هو مجدول فعلاً عند النظام الآن، للتحقق والعرض الصادق.
  Future<List<ScheduledNotificationItem>> scheduled();

  /// يعرض إشعاراً فوراً لتجربة الإعدادات؛ false إن كان إذن
  /// الإشعارات مرفوضاً فلم يعرض النظام شيئاً.
  Future<bool> showNow(ScheduledNotificationItem item);
}

/// تنفيذ العقد عبر MethodChannel الأصلي.
final class MethodChannelNotificationsPlatform
    implements NotificationsPlatform {
  MethodChannelNotificationsPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(NotificationsChannel.name);

  final MethodChannel _channel;

  @override
  Future<NotificationPermissionStatus> permissionStatus() async {
    final Map<String, Object?> map =
        _asMap(await _channel.invokeMethod<Object?>('getPermissionStatus'));
    return NotificationPermissionStatus(
      notificationsGranted: map['notificationsGranted'] == true,
      exactAlarmsAllowed: map['exactAlarmsAllowed'] == true,
      sdkInt: _asInt(map['sdkInt']),
    );
  }

  @override
  Future<bool> requestNotificationPermission() async {
    return await _channel.invokeMethod<bool>(
          'requestNotificationPermission',
        ) ??
        false;
  }

  @override
  Future<bool> openExactAlarmSettings() async {
    return await _channel.invokeMethod<bool>('openExactAlarmSettings') ?? false;
  }

  @override
  Future<bool> openNotificationSettings() async {
    return await _channel.invokeMethod<bool>('openNotificationSettings') ??
        false;
  }

  @override
  Future<ScheduleResult> schedule(
    List<ScheduledNotificationItem> items,
  ) async {
    final Map<String, Object?> map = _asMap(
      await _channel.invokeMethod<Object?>(
        'schedule',
        <String, Object?>{
          'items': <Map<String, Object?>>[
            for (final ScheduledNotificationItem item in items)
              item.toChannelMap(),
          ],
        },
      ),
    );
    return ScheduleResult(
      scheduled: _asInt(map['scheduled']),
      exact: _asInt(map['exact']),
      inexact: _asInt(map['inexact']),
      skippedPast: _asInt(map['skippedPast']),
    );
  }

  @override
  Future<int> cancel(List<int> ids) async {
    return await _channel.invokeMethod<int>(
          'cancel',
          <String, Object?>{'ids': ids},
        ) ??
        0;
  }

  @override
  Future<int> cancelCategory(NotificationCategory category) async {
    return await _channel.invokeMethod<int>(
          'cancelChannel',
          <String, Object?>{'channel': category.channelId},
        ) ??
        0;
  }

  @override
  Future<int> cancelAll() async {
    return await _channel.invokeMethod<int>('cancelAll') ?? 0;
  }

  @override
  Future<List<ScheduledNotificationItem>> scheduled() async {
    final Object? raw = await _channel.invokeMethod<Object?>('getScheduled');
    if (raw is! List<Object?>) {
      return const <ScheduledNotificationItem>[];
    }
    final List<ScheduledNotificationItem> items = <ScheduledNotificationItem>[];
    for (final Object? entry in raw) {
      final Map<String, Object?> map = _asMap(entry);
      final NotificationCategory? category =
          NotificationCategory.fromChannelId(_asString(map['channel']));
      if (category == null) {
        continue;
      }
      items.add(ScheduledNotificationItem(
        id: _asInt(map['id']),
        category: category,
        title: _asString(map['title']),
        body: _asString(map['body']),
        triggerAt: DateTime.fromMillisecondsSinceEpoch(
          _asInt(map['triggerAtMillis']),
        ),
        subText: _asString(map['subText']),
        section: _asString(map['section']),
        listenSection: _asString(map['listenSection']),
        snoozeMinutes: _asInt(map['snoozeMinutes']),
        snoozed: map['snoozed'] == true,
        repeatEveryMinutes: _asInt(map['repeatEveryMinutes']),
        quietNight: map['quietNight'] == true,
        quietStartMinutes: _asInt(map['quietStartMinutes'], fallback: 23 * 60),
        quietEndMinutes: _asInt(map['quietEndMinutes'], fallback: 5 * 60),
        poolIndex: _asInt(map['poolIndex']),
        adhanFilePath: _asString(map['adhanFilePath']),
        adhanMuezzinNameAr: _asString(map['adhanMuezzinNameAr']),
        dhikrPool: _asDhikrPool(map['dhikrPool']),
      ));
    }
    return List<ScheduledNotificationItem>.unmodifiable(items);
  }

  @override
  Future<bool> showNow(ScheduledNotificationItem item) async {
    return await _channel.invokeMethod<bool>(
          'showNow',
          item.toChannelMap(),
        ) ??
        false;
  }
}

Map<String, Object?> _asMap(Object? value) {
  if (value is Map<Object?, Object?>) {
    return value.map(
      (Object? key, Object? entry) =>
          MapEntry<String, Object?>(key.toString(), entry),
    );
  }
  return const <String, Object?>{};
}

int _asInt(Object? value, {int fallback = 0}) =>
    value is num ? value.toInt() : fallback;

String _asString(Object? value) => value is String ? value : '';

List<({String text, String source, int repeat})> _asDhikrPool(Object? raw) {
  if (raw is! List<Object?>) {
    return const <({String text, String source, int repeat})>[];
  }
  return <({String text, String source, int repeat})>[
    for (final Object? entry in raw)
      if (entry is Map<Object?, Object?>)
        (
          text: _asString(entry['text']),
          source: _asString(entry['source']),
          repeat: _asInt(entry['repeat']),
        ),
  ];
}
