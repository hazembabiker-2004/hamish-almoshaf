import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/prayer/precise_location.dart';

/// محاكاة المعالج الأصلي كما هو على الجهاز: مستمع واحد
/// ومصب حدث واحد؛ `onCancel` يوقف الحساس ويمسح المصب
/// بلا تمييز بين مستمع قديم وجديد، فأي إلغاء متأخر بعد
/// استماع جديد يقتل البوصلة صامتاً إن لم يرتب Dart
/// الإلغاء والاستماع ترتيباً صارماً.
class _NativeHeadingMock {
  final List<String> calls = <String>[];
  MockStreamHandlerEventSink? sink;
  int listens = 0;

  MockStreamHandler get handler => MockStreamHandler.inline(
        onListen: (Object? arguments, MockStreamHandlerEventSink eventSink) {
          calls.add('listen');
          listens++;
          sink = eventSink;
        },
        onCancel: (Object? arguments) {
          calls.add('cancel');
          sink = null;
        },
      );

  void send(double heading, {int accuracy = 3, double? tiltDegrees}) {
    sink?.success(<String, Object?>{
      'heading': heading,
      'accuracy': accuracy,
      'tiltDegrees': tiltDegrees,
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const EventChannel channel = EventChannel('app.hamishalmushaf.quran/heading');
  late _NativeHeadingMock native;

  setUp(() {
    native = _NativeHeadingMock();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(channel, native.handler);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(channel, null);
  });

  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('إلغاء وإعادة استماع في اللحظة نفسها لا يقتل البوصلة', () async {
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService();
    final List<double> first = <double>[];
    final StreamSubscription<HeadingReading> sub1 = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((HeadingReading r) => first.add(r.degrees));
    await settle();
    native.send(10);
    await settle();
    expect(first, <double>[10]);

    // كما تفعل شاشة المواقيت عند كل تغير تبعيات/ظهور:
    // إلغاء الاشتراك القديم والاشتراك فوراً في اللحظة نفسها.
    unawaited(sub1.cancel());
    final List<double> second = <double>[];
    final StreamSubscription<HeadingReading> sub2 = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((HeadingReading r) => second.add(r.degrees));
    await settle();
    native.send(42);
    await settle();
    expect(second, contains(42),
        reason: 'ترتيب القناة الأصلية: ${native.calls}');
    await sub2.cancel();
  });

  test('تغير إحداثيات المدينة يعيد الاستماع ولا يقتل البوصلة', () async {
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService();
    final List<double> seen = <double>[];
    final StreamSubscription<HeadingReading> sub = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((HeadingReading r) => seen.add(r.degrees));
    await settle();
    native.send(10);
    await settle();
    // موقع دقيق جديد: إحداثيات مختلفة والمستمع نفسه حاضر.
    service.headingStream(latitude: 15.6, longitude: 32.6);
    await settle();
    native.send(77);
    await settle();
    expect(seen, contains(77), reason: 'ترتيب القناة الأصلية: ${native.calls}');
    await sub.cancel();
  });

  test('فشل تفعيل صامت يعاد الاستماع حتى أول قراءة', () async {
    // الاستماع الأول يقبل ولا يصل حدث ولا خطأ أبداً، كما
    // يحدث عند سباق تسجيل القناة بعد أول إطار؛ الدورة
    // تعيد الاستماع وحدها حتى تصل قراءة حقيقية.
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService(
      headingRetryInterval: const Duration(milliseconds: 50),
      headingWatchdogTimeout: const Duration(seconds: 5),
    );
    final List<double> seen = <double>[];
    final StreamSubscription<HeadingReading> sub = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((HeadingReading r) => seen.add(r.degrees));
    await Future<void>.delayed(const Duration(milliseconds: 180));
    expect(native.listens, greaterThan(1),
        reason: 'ترتيب القناة الأصلية: ${native.calls}');
    for (var i = 0; i < 40 && !seen.contains(33); i++) {
      native.send(33);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    expect(seen, contains(33));
    await sub.cancel();
  });

  test('صمت الحساس بعد قراءة يعيد التشغيل وحده', () async {
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService(
      headingRetryInterval: const Duration(milliseconds: 50),
      headingWatchdogTimeout: const Duration(milliseconds: 150),
    );
    final List<double> seen = <double>[];
    final StreamSubscription<HeadingReading> sub = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((HeadingReading r) => seen.add(r.degrees));
    for (var i = 0; i < 40 && !seen.contains(10); i++) {
      native.send(10);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    expect(seen, contains(10));
    final int listensBeforeSilence = native.listens;
    // نبضة الأصلي كل ثانية على الأقل؛ صمت أطول من مهلة
    // المراقب يعني بثاً ميتاً فيعاد الاستماع بلا تدخل.
    await Future<void>.delayed(const Duration(milliseconds: 260));
    expect(native.listens, greaterThan(listensBeforeSilence),
        reason: 'ترتيب القناة الأصلية: ${native.calls}');
    // الأصلي الحقيقي يرسل فور قبول الاستماع الجديد؛
    // المحاكاة ترسل حتى تصل، فلا يهزم الاختبار سباق توقيت.
    for (var i = 0; i < 40 && !seen.contains(55); i++) {
      native.send(55);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
    expect(seen, contains(55));
    await sub.cancel();
  });

  test('قيام الهاتف يصل مع الاتجاه لتتفاعل الكعبة مع ميله', () async {
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService();
    final List<HeadingReading> seen = <HeadingReading>[];
    final StreamSubscription<HeadingReading> sub =
        service.headingStream(latitude: 15.5, longitude: 32.5).listen(seen.add);
    await settle();
    native.send(48, tiltDegrees: 82);
    await settle();
    expect(seen, hasLength(1));
    expect(seen.single.degrees, 48);
    expect(seen.single.tiltDegrees, 82);
    await sub.cancel();
  });

  test('غياب الحساس الصريح يصل فوراً بلا إعادة دوران', () async {
    final PlatformPreciseLocationService service =
        PlatformPreciseLocationService(
      headingRetryInterval: const Duration(milliseconds: 50),
      headingWatchdogTimeout: const Duration(seconds: 5),
    );
    final List<Object> errors = <Object>[];
    final StreamSubscription<HeadingReading> sub = service
        .headingStream(latitude: 15.5, longitude: 32.5)
        .listen((_) {}, onError: errors.add);
    await settle();
    native.sink?.error(code: 'unavailable', message: 'لا حساس اتجاه');
    await settle();
    expect(errors, hasLength(1));
    final int listensAtError = native.listens;
    await Future<void>.delayed(const Duration(milliseconds: 180));
    expect(native.listens, listensAtError);
    await sub.cancel();
  });
}
