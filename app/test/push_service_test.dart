import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/push/push_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('بلا google-services.json الحالة غير مهيأة والتفعيل صادق', () async {
    const MethodChannel channel =
        MethodChannel('app.hamishalmushaf.quran/push');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      return call.method == 'state' ? 'notConfigured' : false;
    });
    final PushService service = PushService(channel: channel);
    expect(await service.state(), PushState.notConfigured);
    expect(await service.enable(), isFalse);
    expect(PushTopics.all, <String>['hamish_occasions', 'hamish_updates']);
  });
}
