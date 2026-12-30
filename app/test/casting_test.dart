import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/casting/casting_controller.dart';
import 'package:hamish_almushaf/core/casting/casting_models.dart';
import 'package:hamish_almushaf/core/casting/casting_server.dart';
import 'package:hamish_almushaf/core/casting/device_discovery.dart';
import 'package:hamish_almushaf/core/casting/headphones_platform.dart';
import 'package:hamish_almushaf/features/casting/casting_section.dart';

CastingLiveState _liveState() {
  return CastingLiveState.fromSnapshot(
    const PlayerSnapshot(
      status: PlaybackStatus.playing,
      track: AudioTrack.remote(
        id: 'alafasy-112',
        title: 'سورة الإخلاص',
        uri: 'https://example.invalid/112.mp3',
        reciterName: 'مشاري راشد العفاسي',
        surahNumber: 112,
        surahName: 'الإخلاص',
      ),
      position: Duration(seconds: 12),
      duration: Duration(seconds: 40),
      speed: 1,
      hasNext: true,
    ),
    now: DateTime.fromMillisecondsSinceEpoch(1700000000000),
  );
}

Future<(int, String)> _request(
  String method,
  Uri uri, {
  String? body,
}) async {
  final HttpClient client = HttpClient();
  try {
    final HttpClientRequest request = await client.openUrl(method, uri);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(body);
    }
    final HttpClientResponse response = await request.close();
    final String text = await utf8.decoder.bind(response).join();
    return (response.statusCode, text);
  } finally {
    client.close(force: true);
  }
}

void main() {
  group('حالة الواجهة الحية', () {
    test('تبنى من المشغل الواحد بلا روابط صوت في JSON', () {
      final CastingLiveState state = _liveState();
      expect(state.surahAyahLabel, 'سورة الإخلاص');
      expect(state.isPlaying, isTrue);
      expect(state.progress, closeTo(0.3, 0.001));
      final Map<String, Object?> json = state.toJson();
      expect(json['reciter'], 'مشاري راشد العفاسي');
      expect(json['playing'], isTrue);
      expect(json.toString(), isNot(contains('example.invalid')));
    });

    test('أمر تحكم مجهول من الشبكة لا ينفذ', () {
      expect(
        CastingAction.fromWireName('togglePlayPause'),
        CastingAction.togglePlayPause,
      );
      expect(CastingAction.fromWireName('deleteEverything'), isNull);
      expect(CastingAction.fromWireName(null), isNull);
    });
  });

  group('خادم الواجهة الحية المحلي', () {
    setUpAll(() {
      // اختبارات الخادم حقيقية على الحلقة المحلية؛ محاكاة
      // HttpClient في بيئة اختبار الودجت ترد 400 دائماً.
      HttpOverrides.global = null;
    });
    test('رمز الاقتران يحرس الصفحة والحالة والتحكم', () async {
      final List<CastingAction> actions = <CastingAction>[];
      final CastingServer server = CastingServer(
        onControl: (CastingAction action) async => actions.add(action),
      );
      addTearDown(server.stop);
      final List<String> urls = await server.start(
        address: InternetAddress.loopbackIPv4,
        port: 0,
      );
      expect(server.isRunning, isTrue);
      expect(server.token.length, 8);
      expect(urls.single, contains('127.0.0.1'));
      server.updateState(_liveState());
      final Uri base = Uri.parse('http://127.0.0.1:${server.port}');

      final (int gateStatus, String gateBody) = await _request('GET', base);
      expect(gateStatus, HttpStatus.ok);
      expect(gateBody, contains('رمز الاقتران'));
      expect(gateBody, isNot(contains('العفاسي')));

      final (int deniedStatus, String _) = await _request(
        'GET',
        base.replace(path: '/state.json'),
      );
      expect(deniedStatus, HttpStatus.forbidden);

      final (int pageStatus, String pageBody) = await _request(
        'GET',
        base.replace(queryParameters: <String, String>{'k': server.token}),
      );
      expect(pageStatus, HttpStatus.ok);
      expect(pageBody, contains('الواجهة الحية'));
      expect(pageBody, contains('EventSource'));

      final (int stateStatus, String stateBody) = await _request(
        'GET',
        base.replace(
          path: '/state.json',
          queryParameters: <String, String>{'k': server.token},
        ),
      );
      expect(stateStatus, HttpStatus.ok);
      final Object? decoded = jsonDecode(stateBody);
      expect(decoded, isA<Map<String, Object?>>());
      expect((decoded! as Map<String, Object?>)['title'], 'سورة الإخلاص');

      final (int controlStatus, String _) = await _request(
        'POST',
        base.replace(
          path: '/control',
          queryParameters: <String, String>{'k': server.token},
        ),
        body: jsonEncode(<String, String>{'action': 'next'}),
      );
      expect(controlStatus, HttpStatus.ok);
      expect(actions, <CastingAction>[CastingAction.next]);

      final (int badStatus, String _) = await _request(
        'POST',
        base.replace(
          path: '/control',
          queryParameters: <String, String>{'k': server.token},
        ),
        body: jsonEncode(<String, String>{'action': 'rm -rf'}),
      );
      expect(badStatus, HttpStatus.badRequest);
      expect(actions.length, 1);

      await server.stop();
      expect(server.isRunning, isFalse);
      expect(server.token, isEmpty);
    });

    test('بث الأحداث يدفع الحالة للمتصل فوراً وعند التحديث', () async {
      final CastingServer server = CastingServer(
        onControl: (CastingAction _) async {},
      );
      addTearDown(server.stop);
      await server.start(address: InternetAddress.loopbackIPv4, port: 0);
      server.updateState(_liveState());
      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/events?k=${server.token}',
        ),
      );
      final HttpClientResponse response = await request.close();
      expect(response.statusCode, HttpStatus.ok);
      expect(
        response.headers.contentType?.mimeType,
        'text/event-stream',
      );
      final Stream<String> lines =
          utf8.decoder.bind(response).transform(const LineSplitter());
      final String firstData = await lines
          .firstWhere((String line) => line.startsWith('data:'))
          .timeout(const Duration(seconds: 5));
      expect(firstData, contains('سورة الإخلاص'));
      expect(server.viewers, 1);
    });
  });

  group('اكتشاف أجهزة الشبكة', () {
    test('رد SSDP لتلفاز يقرأ باسمه وعنوانه وتصنيفه', () {
      final DiscoveredDevice? device = parseSsdpResponse(
        'HTTP/1.1 200 OK\r\n'
            'LOCATION: http://192.168.1.40:8060/description.xml\r\n'
            'ST: urn:schemas-upnp-org:device:MediaRenderer:1\r\n'
            'SERVER: Linux/5.4 UPnP/1.0 TV/1.0\r\n'
            'USN: uuid:tv-1::urn:schemas-upnp-org:device:MediaRenderer:1\r\n'
            '\r\n',
        '192.168.1.40',
      );
      expect(device, isNotNull);
      expect(device!.kind, DiscoveredDeviceKind.television);
      expect(device.address, '192.168.1.40');
      expect(device.port, 8060);
      expect(
        parseFriendlyName(
          '<root><device><friendlyName>تلفاز المجلس</friendlyName>'
          ' </device></root>',
        ),
        'تلفاز المجلس',
      );
      expect(parseSsdpResponse('NOTIFY * HTTP/1.1\r\n\r\n', '1.2.3.4'), isNull);
    });

    test('سؤال mDNS يطلب الرد الأحادي ورده يقرأ بضغط الأسماء', () {
      final Uint8List query = buildMdnsQuery(
        const <String>['_googlecast._tcp.local'],
      );
      expect(query.length, greaterThan(12));
      // آخر بايتين: صنف IN مع بت الرد الأحادي QU.
      expect(query[query.length - 2], 0x80);
      expect(query[query.length - 1], 0x01);

      final List<DiscoveredDevice> devices =
          parseMdnsResponse(_mdnsCastPacket(), '192.168.1.55');
      expect(devices.length, 1);
      expect(devices.single.name, 'تلفاز غرفة الجلوس');
      expect(devices.single.kind, DiscoveredDeviceKind.television);
      expect(devices.single.address, '192.168.1.55');
      expect(devices.single.port, 8009);
      expect(
        parseMdnsResponse(<int>[1, 2, 3], '192.168.1.1'),
        isEmpty,
      );
    });

    test('تصنيف الخدمات صادق من الخدمة المعلنة', () {
      expect(
        classifyService('_raop._tcp.local'),
        DiscoveredDeviceKind.speaker,
      );
      expect(
        classifyService('_http._tcp.local'),
        DiscoveredDeviceKind.webDevice,
      );
      expect(classifyService('شيء آخر'), DiscoveredDeviceKind.unknown);
    });
  });

  group('السماعات', () {
    test('رد القناة يقرأ بتسامح ولا يخمن بطارية غائبة', () {
      final HeadphoneStatus status =
          HeadphoneStatus.fromChannelMap(const <Object?, Object?>{
        'connected': true,
        'name': 'AirPods Pro',
        'kindLabel': 'سماعة بلوتوث',
        'volumeFraction': 0.6,
        'muted': false,
      });
      expect(status.bridgeAvailable, isTrue);
      expect(status.headline, 'AirPods Pro');
      expect(status.volumeFraction, 0.6);
      expect(status.batteryPercent, isNull);
    });

    test('غياب الجسر الأصلي يقال بصدق ولا يدعي تحكماً', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final MethodChannelHeadphonesPlatform platform =
          MethodChannelHeadphonesPlatform(
        channel: const MethodChannel('test/casting-missing'),
      );
      final HeadphoneStatus status = await platform.status();
      expect(status.bridgeAvailable, isFalse);
      expect(status.note, contains('غير مسجل'));
      expect(await platform.setVolume(0.5), isFalse);
      expect(await platform.openBluetoothSettings(), isFalse);
    });
  });

  group('متحكم وقسم الأجهزة', () {
    testWidgets('القسم يعرض البث والأجهزة والسماعات بحدودها',
        (WidgetTester tester) async {
      final List<CastingAction> actions = <CastingAction>[];
      final StreamController<PlayerSnapshot> states =
          StreamController<PlayerSnapshot>.broadcast();
      addTearDown(states.close);
      final CastingController controller = CastingController(
        server: _FakeCastingServer(),
        discovery: const _FakeDiscovery(),
        headphones: _FakeHeadphones(),
        playerStates: states.stream,
        playerSnapshot: () => const PlayerSnapshot(
          status: PlaybackStatus.playing,
          track: AudioTrack.remote(
            id: 'alafasy-112',
            title: 'سورة الإخلاص',
            uri: 'https://example.invalid/112.mp3',
            surahName: 'الإخلاص',
          ),
          position: Duration(seconds: 5),
          duration: Duration(seconds: 40),
          speed: 1,
        ),
        playerControl: (CastingAction action) async => actions.add(action),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CastingSection(controller: controller),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('الواجهة الحية على التلفاز وهاتف آخر'), findsOneWidget);
      expect(find.textContaining('ليست Chromecast'), findsOneWidget);
      expect(find.textContaining('AirPods Pro'), findsOneWidget);

      await tester.tap(find.text('شغل الواجهة الحية'));
      await tester.pump();
      expect(find.textContaining('رمز الاقتران: TESTCODE'), findsOneWidget);
      expect(
        find.textContaining('http://192.168.1.20:8765/?k=TESTCODE'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('ابحث عن أجهزة شبكتي'));
      await tester.tap(find.text('ابحث عن أجهزة شبكتي'));
      await tester.pump();
      expect(find.text('تلفاز المجلس'), findsOneWidget);

      await tester.ensureVisible(find.text('إيقاف مؤقت'));
      await tester.tap(find.text('إيقاف مؤقت'));
      await tester.pump();
      expect(actions, <CastingAction>[CastingAction.togglePlayPause]);
    });
  });
}

/// حزمة رد mDNS لجهاز Chromecast واحد: PTR وSRV وTXT وA
/// مع مؤشر ضغط لاسم الخدمة كما ترسله الأجهزة فعلاً.
Uint8List _mdnsCastPacket() {
  final BytesBuilder builder = BytesBuilder();
  void write16(int value) {
    builder
      ..addByte((value >> 8) & 0xFF)
      ..addByte(value & 0xFF);
  }

  void writeName(String name) {
    for (final String label in name.split('.')) {
      final List<int> bytes = utf8.encode(label);
      builder
        ..addByte(bytes.length)
        ..add(bytes);
    }
    builder.addByte(0);
  }

  void writeRecordHeader(int type, int rdataLength) {
    write16(type);
    write16(1); // IN
    builder.add(<int>[0, 0, 0, 120]); // TTL
    write16(rdataLength);
  }

  const String service = '_googlecast._tcp.local';
  const String instance = 'Chromecast-abc._googlecast._tcp.local';
  const String host = 'chromecast-abc.local';
  // ترويسة: بلا أسئلة، و٤ سجلات إجابة.
  write16(0);
  write16(0x8400);
  write16(0);
  write16(4);
  write16(0);
  write16(0);
  // PTR: الخدمة عند الموضع ١٢، والنسخة تشير إليها بضغط.
  writeName(service);
  final BytesBuilder ptrRdata = BytesBuilder()
    ..addByte('Chromecast-abc'.length)
    ..add(utf8.encode('Chromecast-abc'))
    ..add(<int>[0xC0, 12]);
  writeRecordHeader(12, ptrRdata.length);
  builder.add(ptrRdata.toBytes());
  // SRV للنسخة: أولوية ووزن ومنفذ ٨٠٠٩ ومضيف.
  writeName(instance);
  final BytesBuilder srvRdata = BytesBuilder();
  void srv16(int value) {
    srvRdata
      ..addByte((value >> 8) & 0xFF)
      ..addByte(value & 0xFF);
  }

  srv16(0);
  srv16(0);
  srv16(8009);
  for (final String label in host.split('.')) {
    final List<int> bytes = utf8.encode(label);
    srvRdata
      ..addByte(bytes.length)
      ..add(bytes);
  }
  srvRdata.addByte(0);
  writeRecordHeader(33, srvRdata.length);
  builder.add(srvRdata.toBytes());
  // TXT للنسخة فيه الاسم الودود fn.
  writeName(instance);
  final List<int> txtEntry = utf8.encode('fn=تلفاز غرفة الجلوس');
  writeRecordHeader(16, txtEntry.length + 1);
  builder
    ..addByte(txtEntry.length)
    ..add(txtEntry);
  // A للمضيف.
  writeName(host);
  writeRecordHeader(1, 4);
  builder.add(<int>[192, 168, 1, 55]);
  return builder.toBytes();
}

final class _FakeCastingServer extends CastingServer {
  _FakeCastingServer() : super(onControl: (CastingAction _) async {});

  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  String get token => _running ? 'TESTCODE' : '';

  @override
  Future<List<String>> start({InternetAddress? address, int? port}) async {
    _running = true;
    return const <String>['http://192.168.1.20:8765/?k=TESTCODE'];
  }

  @override
  Future<void> stop() async {
    _running = false;
  }

  @override
  void updateState(CastingLiveState state) {}
}

final class _FakeDiscovery extends DeviceDiscovery {
  const _FakeDiscovery();

  @override
  Future<DiscoveryResult> discover({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    return const DiscoveryResult(
      devices: <DiscoveredDevice>[
        DiscoveredDevice(
          name: 'تلفاز المجلس',
          address: '192.168.1.40',
          kind: DiscoveredDeviceKind.television,
          service: '_googlecast._tcp.local',
          port: 8009,
        ),
      ],
      note: 'وجدنا 1 من الأجهزة المعلنة على شبكتك.',
    );
  }
}

final class _FakeHeadphones implements HeadphonesPlatform {
  @override
  Future<HeadphoneStatus> status() async {
    return HeadphoneStatus.fromChannelMap(const <Object?, Object?>{
      'connected': true,
      'name': 'AirPods Pro',
      'kindLabel': 'سماعة بلوتوث',
      'volumeFraction': 0.5,
      'muted': false,
      'note': 'بطارية إيربودز لا تعلن لتطبيقات أندرويد عادة.',
    });
  }

  @override
  Future<bool> setVolume(double fraction) async => true;

  @override
  Future<bool> adjustVolume(int steps) async => true;

  @override
  Future<bool> openBluetoothSettings() async => true;
}
