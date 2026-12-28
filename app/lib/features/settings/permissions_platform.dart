/// بوابة أذونات الإعدادات: حالة كل إذن كما هي فعلاً على الجهاز،
/// وفتح صفحته الصحيحة في إعدادات النظام بضغط المستخدم وحده.
///
/// لا إذن يطلب عند فتح التطبيق ولا عند فتح الإعدادات ولا عند
/// قراءة الحالة هنا؛ القراءة فحص فقط، والزر يفتح صفحة الإذن
/// في النظام ليقرر المستخدم هناك. لا أذونات حساسة أخرى في
/// هذا التطبيق أبداً، ولا موقع دقيق: التقريبي وحده اختيارياً
/// إن أعلن أصلاً.
///
/// مصادر الحالة الحقيقية اليوم:
/// - الإشعارات والمنبهات الدقيقة: قناة الإشعارات الأصلية
///   المسجلة (`MethodChannelNotificationsPlatform`)، وزراهما
///   صفحتا إشعارات التطبيق والمنبهات الدقيقة في النظام.
/// - أذونات التركيز الصارم الستة: قناة التركيز الأصلية
///   المسجلة (`MethodChannelFocusPlatform`)، ولكل واحد صفحته.
/// - الموقع التقريبي والتخزين العام وحساس الاتجاه: قناة
///   `app.hamishalmushaf.quran/permissions` بالعقد التالي،
///   يسجلها الأصلي في MainActivity:
///   * `getPermissionStatus` يعيد خريطة بمفاتيح
///     `coarseLocation` و`publicStorage` و`orientationSensor`،
///     قيمة كل واحد خريطة `{state, detail}` حيث state واحد من
///     granted/denied/notRequired/unavailable، وdetail شرح
///     عربي قصير اختياري، ومعها `sdkInt`.
///     الموقع: checkSelfPermission لـ ACCESS_COARSE_LOCATION
///     وحده (يعلن في المانيفست اختيارياً، ولا إذن موقع دقيق
///     أبداً). التخزين: من Android 10 كتابة Music/هامش المصحف
///     عبر MediaStore بلا إذن كتابة فالحالة notRequired للكتابة،
///     وقراءة ملفات تثبيت سابق بـ READ_MEDIA_AUDIO من 33 أو
///     READ_EXTERNAL_STORAGE حتى 32، وقبل 29 WRITE_EXTERNAL_
///     STORAGE؛ يعيد الأصلي الحالة الأصدق لنسخة الجهاز مع
///     شرحها في detail. الحساس: لا إذن تشغيل له في أندرويد؛
///     granted إن وجد TYPE_ROTATION_VECTOR أو مغناطيسي مع
///     تسارع، وunavailable إن غاب الحساس من الجهاز.
///   * `openPermissionSettings` بوسيط `{permission: id}` يفتح
///     صفحة التطبيق في الإعدادات (ACTION_APPLICATION_DETAILS_
///     SETTINGS) للموقع والتخزين والحساس، فهي الصفحة التي
///     تدار منها أذونات التطبيق، ويعيد هل فتحت.
///   هذه القناة مسجلة في MainActivity؛ وإن غابت في بناء آخر
///   تعرض الواجهة لهذه الثلاثة «تعذر قراءة الحالة من هذا
///   البناء» بصدق، ولا تدعي حالة.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/focus/focus_platform.dart';
import 'package:hamish_almushaf/core/focus/method_channel_focus_platform.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/core/notifications/notifications_platform.dart';

/// أذونات يعرضها قسم الأذونات، بمعرفات ثابتة في عقد القنوات.
enum AppPermission {
  /// موقع تقريبي اختياري لمدينة المواقيت والقبلة.
  coarseLocation,

  /// إشعارات المواقيت والأذكار والورد.
  notifications,

  /// منبهات دقيقة لتصل التنبيهات في وقتها.
  exactAlarms,

  /// تخزين عام لتنزيلات التلاوة في Music/هامش المصحف.
  publicStorage,

  /// حساس اتجاه لبوصلة القبلة؛ لا إذن تشغيل له.
  orientationSensor,

  /// تركيز صارم: الوصول إلى الاستعمال.
  focusUsageAccess,

  /// تركيز صارم: الظهور فوق التطبيقات.
  focusOverlay,

  /// تركيز صارم: مراقبة فتح التطبيقات المحجوبة.
  focusWindowGuard,

  /// تركيز صارم: عدم الإزعاج.
  focusDoNotDisturb,

  /// تركيز صارم: إشعار الجلسة وانتهائها.
  focusNotifications,

  /// تركيز صارم: منبه رفع الحظر الدقيق.
  focusExactAlarms,

  /// تركيز صارم: الاستئناف بعد إعادة التشغيل.
  focusBoot,
}

/// معرف الإذن الثابت كما يعبر MethodChannel.
extension AppPermissionId on AppPermission {
  String get id => switch (this) {
        AppPermission.coarseLocation => 'coarseLocation',
        AppPermission.notifications => 'notifications',
        AppPermission.exactAlarms => 'exactAlarms',
        AppPermission.publicStorage => 'publicStorage',
        AppPermission.orientationSensor => 'orientationSensor',
        AppPermission.focusUsageAccess => FocusPermission.usageAccess.id,
        AppPermission.focusOverlay => FocusPermission.overlay.id,
        AppPermission.focusWindowGuard => FocusPermission.windowGuard.id,
        AppPermission.focusDoNotDisturb => FocusPermission.doNotDisturb.id,
        AppPermission.focusNotifications => FocusPermission.notifications.id,
        AppPermission.focusExactAlarms => FocusPermission.exactAlarms.id,
        AppPermission.focusBoot => FocusPermission.boot.id,
      };

  /// إذن التركيز المقابل إن كان هذا من أذونات التركيز الستة.
  FocusPermission? get focusPermission => switch (this) {
        AppPermission.focusUsageAccess => FocusPermission.usageAccess,
        AppPermission.focusOverlay => FocusPermission.overlay,
        AppPermission.focusWindowGuard => FocusPermission.windowGuard,
        AppPermission.focusDoNotDisturb => FocusPermission.doNotDisturb,
        AppPermission.focusNotifications => FocusPermission.notifications,
        AppPermission.focusExactAlarms => FocusPermission.exactAlarms,
        AppPermission.focusBoot => FocusPermission.boot,
        _ => null,
      };
}

/// حالة إذن واحدة كما أبلغتها المنصة فعلاً.
enum PermissionState {
  /// ممنوح الآن.
  granted,

  /// غير ممنوح الآن.
  denied,

  /// لا يحتاج إذناً على نسخة الجهاز هذه.
  notRequired,

  /// غير موجود على الجهاز أو في هذا البناء.
  unavailable,

  /// تعذرت قراءة الحالة؛ لا ادعاء.
  unknown,
}

/// حالة إذن مع شرح المنصة القصير إن أرسلته.
final class PermissionStatus {
  const PermissionStatus(this.state, {this.detailAr});

  const PermissionStatus.granted({String? detailAr})
      : this(PermissionState.granted, detailAr: detailAr);

  const PermissionStatus.denied({String? detailAr})
      : this(PermissionState.denied, detailAr: detailAr);

  static const PermissionStatus unknown =
      PermissionStatus(PermissionState.unknown);

  final PermissionState state;

  /// شرح عربي قصير من المنصة، مثل سبب عدم الحاجة لإذن.
  final String? detailAr;

  /// وصف الحالة مكتوباً كما يعرض، لا لون وحده.
  String get labelAr => switch (state) {
        PermissionState.granted => 'الحالة: ممنوح الآن',
        PermissionState.denied => 'الحالة: غير ممنوح الآن',
        PermissionState.notRequired => 'الحالة: لا يحتاج إذناً على هاتفك',
        PermissionState.unavailable => 'الحالة: غير متاح على هذا الهاتف',
        PermissionState.unknown => 'الحالة: تعذر قراءتها الآن',
      };
}

/// ما يحتاجه قسم الأذونات من المنصة؛ تنفيذ وهمي في الاختبارات.
abstract interface class PermissionsGateway {
  /// حالة كل إذن الآن، بفحص فقط وبلا طلب أي إذن.
  Future<Map<AppPermission, PermissionStatus>> statuses();

  /// يفتح صفحة الإذن الصحيحة في إعدادات النظام؛ لا يستدعى
  /// إلا بضغط المستخدم على زر الإذن. يعيد هل فتحت الصفحة.
  Future<bool> openSettings(AppPermission permission);
}

/// اسم قناة الموقع والتخزين والحساس حرفياً كما في العقد أعلاه.
abstract final class PermissionsChannel {
  static const String name = 'app.hamishalmushaf.quran/permissions';
}

/// تنفيذ البوابة فوق قنوات المنصة الحقيقية المسجلة، وقناة
/// الموقع والتخزين والحساس بالعقد الموثق في رأس الملف. كل
/// مصدر يفحص وحده: غياب قناة لا يحجب حالات بقية الأذونات.
final class PlatformPermissionsGateway implements PermissionsGateway {
  PlatformPermissionsGateway({
    NotificationsPlatform? notificationsPlatform,
    FocusPlatform? focusPlatform,
    MethodChannel? permissionsChannel,
  })  : _notifications =
            notificationsPlatform ?? MethodChannelNotificationsPlatform(),
        _focus = focusPlatform ?? MethodChannelFocusPlatform(),
        _channel =
            permissionsChannel ?? const MethodChannel(PermissionsChannel.name);

  final NotificationsPlatform _notifications;
  final FocusPlatform _focus;
  final MethodChannel _channel;

  @override
  Future<Map<AppPermission, PermissionStatus>> statuses() async {
    final Map<AppPermission, PermissionStatus> result =
        <AppPermission, PermissionStatus>{
      for (final AppPermission permission in AppPermission.values)
        permission: PermissionStatus.unknown,
    };
    await Future.wait<void>(<Future<void>>[
      _readNotifications(result),
      _readFocus(result),
      _readDevicePermissions(result),
    ]);
    return Map<AppPermission, PermissionStatus>.unmodifiable(result);
  }

  Future<void> _readNotifications(
    Map<AppPermission, PermissionStatus> result,
  ) async {
    try {
      final NotificationPermissionStatus status =
          await _notifications.permissionStatus();
      result[AppPermission.notifications] = status.notificationsGranted
          ? const PermissionStatus.granted()
          : const PermissionStatus.denied();
      result[AppPermission.exactAlarms] = status.exactAlarmsAllowed
          ? const PermissionStatus.granted()
          : const PermissionStatus.denied();
    } on Object {
      // القناة غير مسجلة في هذا البناء: تبقى الحالة مجهولة بصدق.
    }
  }

  Future<void> _readFocus(
    Map<AppPermission, PermissionStatus> result,
  ) async {
    try {
      final FocusPermissionStatus status = await _focus.permissionStatus();
      for (final AppPermission permission in AppPermission.values) {
        final FocusPermission? focus = permission.focusPermission;
        if (focus != null) {
          result[permission] = status.isGranted(focus)
              ? const PermissionStatus.granted()
              : const PermissionStatus.denied();
        }
      }
    } on Object {
      // القناة غير مسجلة في هذا البناء: تبقى الحالة مجهولة بصدق.
    }
  }

  Future<void> _readDevicePermissions(
    Map<AppPermission, PermissionStatus> result,
  ) async {
    try {
      final Map<Object?, Object?>? raw =
          await _channel.invokeMapMethod<Object?, Object?>(
        'getPermissionStatus',
      );
      if (raw == null) {
        return;
      }
      for (final AppPermission permission in const <AppPermission>[
        AppPermission.coarseLocation,
        AppPermission.publicStorage,
        AppPermission.orientationSensor,
      ]) {
        final PermissionStatus? parsed = _parseStatus(raw[permission.id]);
        if (parsed != null) {
          result[permission] = parsed;
        }
      }
    } on Object {
      // القناة غائبة في هذا البناء: «تعذر قراءتها» لا ادعاء.
    }
  }

  PermissionStatus? _parseStatus(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Object? detail = raw['detail'];
    final String? detailAr =
        detail is String && detail.trim().isNotEmpty ? detail : null;
    return switch (raw['state']) {
      'granted' => PermissionStatus.granted(detailAr: detailAr),
      'denied' => PermissionStatus.denied(detailAr: detailAr),
      'notRequired' =>
        PermissionStatus(PermissionState.notRequired, detailAr: detailAr),
      'unavailable' =>
        PermissionStatus(PermissionState.unavailable, detailAr: detailAr),
      _ => null,
    };
  }

  @override
  Future<bool> openSettings(AppPermission permission) async {
    try {
      return switch (permission) {
        AppPermission.notifications =>
          await _notifications.openNotificationSettings(),
        AppPermission.exactAlarms =>
          await _notifications.openExactAlarmSettings(),
        AppPermission.coarseLocation ||
        AppPermission.publicStorage ||
        AppPermission.orientationSensor =>
          await _channel.invokeMethod<bool>(
                'openPermissionSettings',
                <String, Object?>{'permission': permission.id},
              ) ??
              false,
        _ => await _focus.openPermissionSettings(permission.focusPermission!),
      };
    } on Object {
      return false;
    }
  }
}
