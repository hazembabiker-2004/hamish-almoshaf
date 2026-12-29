import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/focus/focus_models.dart';
import 'package:hamish_almushaf/core/focus/focus_platform.dart';

/// تنفيذ [FocusPlatform] عبر MethodChannel الأصلي في أندرويد.
///
/// القناة: `app.hamishalmushaf.quran/focus` ومعالجها
/// FocusChannelHandler.kt. إن لم يسجل المعالج بعد (قبل دمج
/// المقتطف وسطر التسجيل) تعود PLATFORM_UNAVAILABLE بصدق،
/// ولا يدّعى حظر لم يحدث.
final class MethodChannelFocusPlatform implements FocusPlatform {
  MethodChannelFocusPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'app.hamishalmushaf.quran/focus';

  final MethodChannel _channel;

  @override
  Future<FocusPermissionStatus> permissionStatus() async {
    final map = await _invokeMap('getPermissionStatus');
    return FocusPermissionStatus.fromMap(map);
  }

  @override
  Future<bool> openPermissionSettings(FocusPermission permission) async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'openPermissionSettings',
        <String, Object?>{'permission': permission.id},
      );
      return opened ?? false;
    } on PlatformException catch (error) {
      throw _translate(error);
    } on MissingPluginException {
      throw _unavailable();
    }
  }

  @override
  Future<List<FocusAppInfo>> launchableApps() async {
    try {
      final raw = await _channel.invokeListMethod<Object?>(
        'listLaunchableApps',
      );
      return <FocusAppInfo>[
        for (final item in raw ?? const <Object?>[])
          if (item is Map) FocusAppInfo.fromMap(item.cast<Object?, Object?>()),
      ];
    } on PlatformException catch (error) {
      throw _translate(error);
    } on MissingPluginException {
      throw _unavailable();
    }
  }

  @override
  Future<FocusSessionStatus> startSession(FocusStartRequest request) async {
    final map = await _invokeMap(
      'startSession',
      <String, Object?>{
        'minutes': request.minutes,
        'blockedPackages': FocusNeverBlock.filterBlockable(
          request.blockedPackages,
        ),
        'enableDoNotDisturb': request.enableDoNotDisturb,
        'commitUntilEnd': true,
      },
    );
    return FocusSessionStatus.fromMap(map);
  }

  @override
  Future<FocusSessionStatus> stopSession() async {
    return FocusSessionStatus.fromMap(await _invokeMap('stopSession'));
  }

  @override
  Future<FocusSessionStatus> sessionStatus() async {
    return FocusSessionStatus.fromMap(await _invokeMap('getSessionStatus'));
  }

  Future<Map<Object?, Object?>> _invokeMap(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      final raw = await _channel.invokeMapMethod<Object?, Object?>(
        method,
        arguments,
      );
      return raw ?? const <Object?, Object?>{};
    } on PlatformException catch (error) {
      throw _translate(error);
    } on MissingPluginException {
      throw _unavailable();
    }
  }

  FocusException _translate(PlatformException error) {
    return FocusException(
      error.code,
      error.message ?? 'تعذر تنفيذ طلب التركيز على هذا الجهاز',
    );
  }

  FocusException _unavailable() {
    return const FocusException(
      'PLATFORM_UNAVAILABLE',
      'وضع التركيز الأصلي غير مسجل في هذا البناء بعد',
    );
  }
}
