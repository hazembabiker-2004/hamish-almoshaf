/// إشعارات Firebase Cloud Messaging — مهيأة بقرار حازم، وتعمل
/// عند وصول google-services.json وإعادة البناء به. بدونه يبقى
/// التطبيق كاملاً بالإشعارات المحلية وحدها، ولا مفتاح في Git.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/notifications/notifications_platform.dart';

/// مواضيع الدفع: المناسبات الإسلامية وتحديثات التطبيق.
///
/// إعلان تحديث على موضوع التحديثات رسالة بيانات وحدها:
/// `{type: app_update, version: 0.3.5, kind: minor|major,
/// featureAr: اسم الميزة, playUploaded: true|false}`
/// فيوقظ الأصلي فحصاً فورياً يحسم من بيانات الإصدار
/// الرسمية: البسيط يعلن وينزّل وحده داخل التطبيق بلا
/// إغلاقه ثم يثبت بإذن النظام، والكبير جداً يطلب من
/// Google Play إن رفع إليه وإلا من داخل التطبيق،
/// وبمنع تكرار واحد مع الفحص الدوري الخلفي.
abstract final class PushTopics {
  static const String occasions = 'hamish_occasions';
  static const String updates = 'hamish_updates';
  static const List<String> all = <String>[occasions, updates];
}

/// حالة تهيئة الدفع كما يعلنها الأصلي بصدق.
enum PushState { notConfigured, ready, unavailable }

final class PushService {
  PushService({MethodChannel? channel, NotificationsPlatform? notifications})
      : _channel =
            channel ?? const MethodChannel('app.hamishalmushaf.quran/push'),
        _notifications = notifications ?? MethodChannelNotificationsPlatform();

  final MethodChannel _channel;
  final NotificationsPlatform _notifications;

  /// هل Firebase مهيأ في هذا البناء؟ بلا ملف حازم: لا.
  Future<PushState> state() async {
    try {
      final String? raw = await _channel.invokeMethod<String>('state');
      return switch (raw) {
        'ready' => PushState.ready,
        'notConfigured' => PushState.notConfigured,
        _ => PushState.unavailable,
      };
    } on MissingPluginException {
      return PushState.unavailable;
    } on PlatformException {
      return PushState.unavailable;
    }
  }

  /// تفعيل الدفع: إذن الإشعارات يطلب الآن فقط عند التفعيل،
  /// ثم اشتراك مواضيع المناسبات والتحديثات. بلا تهيئة يعيد
  /// false بصدق ولا يكسر شيئاً محلياً.
  Future<bool> enable() async {
    if (await state() != PushState.ready) return false;
    if (!await _notifications.requestNotificationPermission()) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'subscribe',
            <String, Object?>{'topics': PushTopics.all},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> disable() async {
    try {
      return await _channel.invokeMethod<bool>(
            'unsubscribe',
            <String, Object?>{'topics': PushTopics.all},
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
