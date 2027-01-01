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
import 'package:hamish_almushaf/core/casting/dlna_client.dart';
import 'package:hamish_almushaf/core/casting/headphones_platform.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/features/casting/casting_section.dart';
import 'package:hamish_almushaf/features/casting/live_content.dart';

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
      final List<CastingCommand> actions = <CastingCommand>[];
      final CastingServer server = CastingServer(
        onControl: (CastingCommand command) async => actions.add(command),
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
      expect(actions.single.action, CastingAction.next);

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
        onControl: (CastingCommand _) async {},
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

  test('خطوط الهوية تصل الشاشة برمز الاقتران وحده', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final CastingServer server = CastingServer(
      onControl: (CastingCommand _) async {},
    );
    addTearDown(server.stop);
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    final Uri base = Uri.parse('http://127.0.0.1:${server.port}');
    final HttpClient client = HttpClient();
    addTearDown(() => client.close(force: true));
    final HttpClientResponse fontResponse = await (await client.getUrl(
      base.replace(
        path: '/fonts/ruqaa.ttf',
        queryParameters: <String, String>{'k': server.token},
      ),
    ))
        .close();
    final List<int> bytes = await fontResponse.fold<List<int>>(
      <int>[],
      (List<int> all, List<int> chunk) => all..addAll(chunk),
    );
    expect(fontResponse.statusCode, HttpStatus.ok);
    expect(fontResponse.headers.contentType?.mimeType, 'font/ttf');
    expect(bytes.length, greaterThan(10000));
    final (int deniedStatus, String _) = await _request(
      'GET',
      base.replace(path: '/fonts/ruqaa.ttf'),
    );
    expect(deniedStatus, HttpStatus.forbidden);
    final (int unknownStatus, String _) = await _request(
      'GET',
      base.replace(
        path: '/fonts/unknown.ttf',
        queryParameters: <String, String>{'k': server.token},
      ),
    );
    expect(unknownStatus, HttpStatus.notFound);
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

  group('أوامر راجعة ومحتوى كامل', () {
    test('أمر الشبكة يحقق حدوده كلها قبل التنفيذ', () {
      final CastingCommand? ok = CastingCommand.fromJson(
        <String, Object?>{
          'action': 'playRecitation',
          'reciterId': 'mishari-rashid-alafasy',
          'surah': 112,
        },
      );
      expect(ok?.action, CastingAction.playRecitation);
      expect(ok?.surahNumber, 112);
      expect(
        CastingCommand.fromJson(<String, Object?>{
          'action': 'openSurah',
          'surah': 999,
        }),
        isNull,
      );
      expect(
        CastingCommand.fromJson(<String, Object?>{
          'action': 'openSection',
          'section': 'calendar',
        }),
        isNull,
      );
      for (final String section in <String>[
        'names',
        'wird',
        'settings',
      ]) {
        expect(
          CastingCommand.fromJson(<String, Object?>{
            'action': 'openSection',
            'section': section,
          })?.section?.name,
          section,
        );
      }
      expect(
        CastingCommand.fromJson(<String, Object?>{
          'action': 'openHisn',
          'index': 2,
        })?.action,
        CastingAction.openHisn,
      );
      expect(
        CastingCommand.fromJson(<String, Object?>{
          'action': 'openNames',
          'category': 'ruqyah',
        })?.category,
        'ruqyah',
      );
      expect(
        CastingCommand.fromJson(<String, Object?>{
          'action': 'seekTo',
          'value': 'الآن',
        }),
        isNull,
      );
    });

    testWidgets('محتوى الصفحات التسع من مصادر التطبيق الحقيقية',
        (WidgetTester tester) async {
      final DateTime today = DateTime.now();
      final CastingLiveContent content = CastingLiveContent(
        quranRepository: _FakeQuranRepository(),
        wirdRepository: InMemoryWirdRepository(
          WirdState(
            daily: const DailyWird(goalAyahs: 20),
            days: <String, WirdDayRecord>{
              wirdDayKey(today): const WirdDayRecord(wirdAyahs: 7),
            },
            khatma: KhatmaPlan(
              totalDays: 30,
              startDayKey: wirdDayKey(today),
              positionAyahId: 100,
            ),
          ),
        ),
      );
      // أصول الأذكار والمدن وتفضيلات المواقيت حقيقية؛
      // runAsync يخرجها من زمن الودجت المحاكى.
      final Map<String, Object?> data = await tester.runAsync(
            () => content.build(
              const CastingSharedState(surahNumber: 112),
            ),
          ) ??
          const <String, Object?>{};
      expect(
          data.keys,
          containsAll(<String>[
            'today',
            'mushaf',
            'recitation',
            'lectures',
            'adhkar',
            'prayer',
            'names',
            'wird',
            'settings',
          ]));
      final Map<String, Object?> mushaf =
          data['mushaf']! as Map<String, Object?>;
      final Map<String, Object?> selected =
          mushaf['selected']! as Map<String, Object?>;
      expect(selected['name'], 'الإخلاص');
      expect((selected['ayahs']! as List<Object?>).length, 4);
      final Map<String, Object?> recitation =
          data['recitation']! as Map<String, Object?>;
      expect(
        (recitation['reciters']! as List<Object?>).length,
        greaterThan(50),
      );
      final Map<String, Object?> lectures =
          data['lectures']! as Map<String, Object?>;
      expect((lectures['sheikhs']! as List<Object?>).length, greaterThan(5));
      final Map<String, Object?> adhkar =
          data['adhkar']! as Map<String, Object?>;
      expect((adhkar['items']! as List<Object?>).length, greaterThan(5));
      final Map<String, Object?> prayer =
          data['prayer']! as Map<String, Object?>;
      expect((prayer['entries']! as List<Object?>).length, 6);
      expect(prayer['qiblaDegrees'], isA<double>());
      expect(
        (adhkar['hisnChapters']! as List<Object?>).length,
        133,
        reason: 'المقدمة وأبواب حصن المسلم الـ132',
      );
      expect(adhkar['hisnAttribution'], contains('وقف لله تعالى'));
      final Map<String, Object?> names = data['names']! as Map<String, Object?>;
      expect((names['names']! as List<Object?>).length, 99);
      expect((names['categories']! as List<Object?>).length, 4);
      final Map<String, Object?> wird = data['wird']! as Map<String, Object?>;
      expect(wird['done'], 7);
      expect(wird['goal'], 20);
      expect(wird['khatmaStarted'], isTrue);
      expect((wird['presence']! as List<Object?>).length, 28);
      final Map<String, Object?> settings =
          data['settings']! as Map<String, Object?>;
      expect(
        (settings['rows']! as List<Object?>).toString(),
        contains('إصدار التطبيق'),
      );
      expect(settings['note'], contains('من الهاتف وحده'));
      expect(data.toString(), isNot(contains('latitude')));
      expect(data.toString(), isNot(contains('.mp3')));
      // باب حصن مختار وفئة رقية يصلان بنصوصهما كاملة.
      final Map<String, Object?> second = await tester.runAsync(
            () => content.build(
              const CastingSharedState(
                surahNumber: 112,
                hisnChapter: 1,
                namesCategory: 'ruqyah',
              ),
            ),
          ) ??
          const <String, Object?>{};
      final Map<String, Object?> secondAdhkar =
          second['adhkar']! as Map<String, Object?>;
      final Map<String, Object?> hisnSelected =
          secondAdhkar['hisnSelected']! as Map<String, Object?>;
      expect(hisnSelected['number'], 1);
      expect(
        (hisnSelected['paragraphs']! as List<Object?>).length,
        greaterThan(0),
      );
      final Map<String, Object?> secondNames =
          second['names']! as Map<String, Object?>;
      expect(secondNames['category'], 'ruqyah');
      expect((secondNames['duas']! as List<Object?>).length, greaterThan(0));
    });

    test('المحتوى والحالة المشتركة يصلان الشاشة برمز الاقتران', () async {
      final CastingServer server = CastingServer(
        onControl: (CastingCommand _) async {},
      );
      addTearDown(server.stop);
      await server.start(address: InternetAddress.loopbackIPv4, port: 0);
      server.updateShared(
        const CastingSharedState(
          section: CastingSectionKind.adhkar,
          adhkarCount: 33,
        ),
      );
      server.updateContent(<String, Object?>{
        'today': <String, Object?>{'weekdayLabel': 'الخميس'},
      });
      final Uri base = Uri.parse('http://127.0.0.1:${server.port}');
      final (int contentStatus, String contentBody) = await _request(
        'GET',
        base.replace(
          path: '/content.json',
          queryParameters: <String, String>{'k': server.token},
        ),
      );
      expect(contentStatus, HttpStatus.ok);
      expect(contentBody, contains('الخميس'));
      final (int deniedStatus, String _) = await _request(
        'GET',
        base.replace(path: '/content.json'),
      );
      expect(deniedStatus, HttpStatus.forbidden);
      final (int stateStatus, String stateBody) = await _request(
        'GET',
        base.replace(
          path: '/state.json',
          queryParameters: <String, String>{'k': server.token},
        ),
      );
      expect(stateStatus, HttpStatus.ok);
      final Map<String, Object?> state =
          jsonDecode(stateBody) as Map<String, Object?>;
      expect(state['contentVersion'], 1);
      final Map<String, Object?> shared =
          state['shared']! as Map<String, Object?>;
      expect(shared['section'], 'adhkar');
      expect(shared['adhkarCount'], 33);

      final (int pageStatus, String pageBody) = await _request(
        'GET',
        base.replace(queryParameters: <String, String>{'k': server.token}),
      );
      expect(pageStatus, HttpStatus.ok);
      for (final String label in <String>[
        'اليوم',
        'المصحف',
        'القراء',
        'المحاضرات',
        'الأذكار',
        'حصن المسلم كاملاً',
        'المواقيت والقبلة',
        'أسماء الله',
        'الورد والختمة',
        'الإعدادات',
        'الصوت على هذه الشاشة',
        '/media',
        '/fonts/',
        'HamishRuqaa',
      ]) {
        expect(pageBody, contains(label), reason: label);
      }
    });
  });

  group('بث الصوت إلى الشاشة وDLNA', () {
    setUpAll(() {
      HttpOverrides.global = null;
    });

    test('ملف محلي يبث نطاقياً وبرمز الاقتران وحده', () async {
      final Directory dir =
          await Directory.systemTemp.createTemp('hamish-casting-');
      addTearDown(() => dir.delete(recursive: true));
      final File file = File('${dir.path}/112.mp3');
      await file.writeAsBytes(List<int>.generate(1000, (int i) => i % 251));
      final CastingServer server = CastingServer(
        onControl: (CastingCommand _) async {},
      );
      addTearDown(server.stop);
      await server.start(address: InternetAddress.loopbackIPv4, port: 0);
      server.updateState(
        _liveState(),
        track: AudioTrack.localFile(
          id: 'test-112',
          title: 'سورة الإخلاص',
          uri: file.path,
        ),
      );
      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/media'
          '?k=${server.token}&track=test-112',
        ),
      );
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=100-199');
      final HttpClientResponse response = await request.close();
      expect(response.statusCode, HttpStatus.partialContent);
      expect(
        response.headers.value(HttpHeaders.contentRangeHeader),
        'bytes 100-199/1000',
      );
      final List<int> bytes = await response.fold<List<int>>(
        <int>[],
        (List<int> all, List<int> chunk) => all..addAll(chunk),
      );
      expect(bytes.length, 100);
      expect(bytes.first, 100);

      final (int deniedStatus, String _) = await _request(
        'GET',
        Uri.parse(
          'http://127.0.0.1:${server.port}/media?track=test-112',
        ),
      );
      expect(deniedStatus, HttpStatus.forbidden);
      expect(
        CastingServer.parseRange('bytes=-10', 100),
        (start: 90, end: 99),
      );
    });

    test('رابط بعيد يوكّل بترويسات مصدره ونطاقه', () async {
      String? seenReferer;
      String? seenRange;
      final HttpServer upstream =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => upstream.close(force: true));
      upstream.listen((HttpRequest request) async {
        seenReferer = request.headers.value('referer');
        seenRange = request.headers.value(HttpHeaders.rangeHeader);
        request.response
          ..statusCode = HttpStatus.partialContent
          ..headers.contentType = ContentType('audio', 'mpeg')
          ..headers.set(HttpHeaders.contentRangeHeader, 'bytes 0-3/4')
          ..headers.contentLength = 4
          ..add(<int>[1, 2, 3, 4]);
        await request.response.close();
      });
      final CastingServer server = CastingServer(
        onControl: (CastingCommand _) async {},
      );
      addTearDown(server.stop);
      await server.start(address: InternetAddress.loopbackIPv4, port: 0);
      server.updateState(
        _liveState(),
        track: AudioTrack.remote(
          id: 'remote-1',
          title: 'محاضرة',
          uri: 'http://127.0.0.1:${upstream.port}/lecture.mp3',
          headers: const <String, String>{
            'Referer': 'https://audio.islamweb.net/',
          },
        ),
      );
      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/media'
          '?k=${server.token}&track=remote-1',
        ),
      );
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-3');
      final HttpClientResponse response = await request.close();
      expect(response.statusCode, HttpStatus.partialContent);
      final List<int> bytes = await response.fold<List<int>>(
        <int>[],
        (List<int> all, List<int> chunk) => all..addAll(chunk),
      );
      expect(bytes, <int>[1, 2, 3, 4]);
      expect(seenReferer, 'https://audio.islamweb.net/');
      expect(seenRange, 'bytes=0-3');
    });

    test('ملف MediaStore يبث بقطع الجسر الأصلي', () async {
      final List<int> data = List<int>.generate(500, (int i) => i % 256);
      final CastingServer server = CastingServer(
        onControl: (CastingCommand _) async {},
        mediaStoreInfo: (String uri) async =>
            (sizeBytes: data.length, mimeType: 'audio/mpeg'),
        mediaStoreChunk: (
          String uri, {
          required int offset,
          required int length,
        }) async =>
            Uint8List.fromList(data.sublist(offset, offset + length)),
      );
      addTearDown(server.stop);
      await server.start(address: InternetAddress.loopbackIPv4, port: 0);
      server.updateState(
        _liveState(),
        track: const AudioTrack.mediaStore(
          id: 'stored-1',
          title: 'سورة الإخلاص',
          uri: 'content://media/external/audio/media/1',
        ),
      );
      final HttpClient client = HttpClient();
      addTearDown(() => client.close(force: true));
      final HttpClientRequest request = await client.getUrl(
        Uri.parse(
          'http://127.0.0.1:${server.port}/media'
          '?k=${server.token}&track=stored-1',
        ),
      );
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=10-19');
      final HttpClientResponse response = await request.close();
      final List<int> bytes = await response.fold<List<int>>(
        <int>[],
        (List<int> all, List<int> chunk) => all..addAll(chunk),
      );
      expect(bytes, List<int>.generate(10, (int i) => i + 10));
    });

    test('وصف DLNA يستخرج روابط التحكم ودفع SOAP يعمل', () async {
      const String description = '<root><device>  '
          '<friendlyName>تلفاز المجلس</friendlyName> '
          '<serviceList> '
          '<service> '
          '<serviceType>urn:schemas-upnp-org:service:AVTransport:1 '
          '</serviceType> '
          '<controlURL>/upnp/control/avtransport</controlURL> '
          '</service> '
          '<service> '
          '<serviceType>urn:schemas-upnp-org:service:RenderingControl:1 '
          '</serviceType> '
          '<controlURL>/upnp/control/rendering</controlURL> '
          '</service> '
          '</serviceList></device></root>';
      final DiscoveredDevice parsed = parseDeviceDescription(
        description,
        'http://192.168.1.40:8060/description.xml',
        const DiscoveredDevice(
          name: 'TV',
          address: '192.168.1.40',
          kind: DiscoveredDeviceKind.television,
          service: 'urn:schemas-upnp-org:device:MediaRenderer:1',
        ),
      );
      expect(parsed.name, 'تلفاز المجلس');
      expect(parsed.supportsDlna, isTrue);
      expect(
        parsed.avTransportControlUrl,
        'http://192.168.1.40:8060/upnp/control/avtransport',
      );
      expect(parsed.renderingControlUrl, contains('/upnp/control/rendering'));

      final List<String> soapActions = <String>[];
      final List<String> soapBodies = <String>[];
      final HttpServer renderer =
          await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => renderer.close(force: true));
      renderer.listen((HttpRequest request) async {
        soapActions.add(request.headers.value('soapaction') ?? '');
        soapBodies.add(await utf8.decoder.bind(request).join());
        request.response
          ..statusCode = HttpStatus.ok
          ..write('<s:Envelope><s:Body/></s:Envelope>');
        await request.response.close();
      });
      final DiscoveredDevice device = DiscoveredDevice(
        name: 'تلفاز المجلس',
        address: '127.0.0.1',
        kind: DiscoveredDeviceKind.television,
        service: 'urn:schemas-upnp-org:service:AVTransport:1',
        avTransportControlUrl:
            'http://127.0.0.1:${renderer.port}/upnp/control/avtransport',
        avTransportServiceType: 'urn:schemas-upnp-org:service:AVTransport:1',
        renderingControlUrl:
            'http://127.0.0.1:${renderer.port}/upnp/control/rendering',
        renderingServiceType: 'urn:schemas-upnp-org:service:RenderingControl:1',
      );
      const DlnaClient client = DlnaClient();
      final DlnaResult pushed = await client.pushAndPlay(
        device,
        mediaUrl: 'http://192.168.1.20:8765/media?k=TEST&track=1',
        title: 'سورة الإخلاص',
        artist: 'مشاري راشد العفاسي',
        mimeType: 'audio/mpeg',
        startAt: const Duration(seconds: 65),
      );
      expect(pushed.ok, isTrue);
      expect(soapActions.join(), contains('SetAVTransportURI'));
      expect(soapActions.join(), contains('Seek'));
      expect(soapActions.join(), contains('Play'));
      expect(soapBodies.join(), contains('DIDL-Lite'));
      expect(soapBodies.join(), contains('0:01:05'));
      final DlnaResult volume = await client.setVolume(device, 0.4);
      expect(volume.ok, isTrue);
      expect(soapBodies.last, contains('<DesiredVolume>40</DesiredVolume>'));
      expect(formatDlnaTime(const Duration(hours: 1, seconds: 5)), '1:00:05');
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
      expect(find.text('الواجهة الحية الكاملة على التلفاز وهاتف آخر'),
          findsOneWidget);
      expect(find.textContaining('ليست Chromecast'), findsOneWidget);
      expect(find.textContaining('AirPods Pro'), findsOneWidget);

      await tester.tap(find.text('شغل الواجهة الحية'));
      await tester.pump();
      // رمز الاقتران بطل وحده باسم بسيط، والرابط بعنوانه لا
      // يعرض افتراضياً بقرار حازم: زر نسخ بلا عرض رابط.
      expect(find.text('شاشة هامش المصحف في بيتك'), findsOneWidget);
      expect(find.text('TESTCODE'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^رمز الاقتران TESTCODE')),
        findsOneWidget,
      );
      expect(find.textContaining('رمز الاقتران:'), findsNothing);
      expect(
        find.textContaining('http://192.168.1.20:8765/?k=TESTCODE'),
        findsNothing,
      );
      expect(find.text('انسخ رابط الفتح'), findsOneWidget);

      // النسخ يوصل الرابط كاملاً للحافظة دون عرضه.
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            copied =
                (call.arguments as Map<Object?, Object?>)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });
      await tester.ensureVisible(find.text('انسخ رابط الفتح'));
      await tester.tap(find.text('انسخ رابط الفتح'));
      await tester.pump();
      expect(copied, 'http://192.168.1.20:8765/?k=TESTCODE');
      expect(find.text('نسخ رابط الواجهة الحية'), findsOneWidget);
      expect(
        find.textContaining('http://192.168.1.20:8765/?k=TESTCODE'),
        findsNothing,
      );
      await tester.pump(const Duration(seconds: 5));

      // الرابط يظهر فقط إن طلب المستخدم كتابته بنفسه،
      // ويختفي بضغطة أخرى.
      await tester.ensureVisible(
        find.text('أحتاج كتابة الرابط على التلفاز بنفسي'),
      );
      await tester.tap(find.text('أحتاج كتابة الرابط على التلفاز بنفسي'));
      await tester.pump();
      expect(
        find.textContaining('http://192.168.1.20:8765/?k=TESTCODE'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('أخف رابط الفتح'));
      await tester.tap(find.text('أخف رابط الفتح'));
      await tester.pump();
      expect(
        find.textContaining('http://192.168.1.20:8765/?k=TESTCODE'),
        findsNothing,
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

    test('تنقل الصفحات الجديدة يتزامن في الحالة المشتركة', () async {
      final CastingController controller = CastingController(
        server: _FakeCastingServer(),
        playerStates: const Stream<PlayerSnapshot>.empty(),
        playerSnapshot: () => const PlayerSnapshot(
          status: PlaybackStatus.idle,
          track: null,
          position: Duration.zero,
          duration: Duration.zero,
          speed: 1,
        ),
        playerControl: (CastingAction _) async {},
      );
      addTearDown(controller.dispose);
      await controller.handleCommand(
        const CastingCommand(
          CastingAction.openSection,
          section: CastingSectionKind.settings,
        ),
      );
      expect(controller.sharedState.section, CastingSectionKind.settings);
      await controller.handleCommand(
        const CastingCommand(CastingAction.openHisn, index: 2),
      );
      expect(controller.sharedState.section, CastingSectionKind.adhkar);
      expect(controller.sharedState.hisnChapter, 1);
      await controller.handleCommand(
        const CastingCommand(CastingAction.openHisn, index: 0),
      );
      expect(controller.sharedState.hisnChapter, -1);
      await controller.handleCommand(
        const CastingCommand(CastingAction.openNames, category: 'ruqyah'),
      );
      expect(controller.sharedState.section, CastingSectionKind.names);
      expect(controller.sharedState.namesCategory, 'ruqyah');
      await controller.handleCommand(
        const CastingCommand(
          CastingAction.openSection,
          section: CastingSectionKind.wird,
        ),
      );
      expect(controller.sharedState.section, CastingSectionKind.wird);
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
  _FakeCastingServer() : super(onControl: (CastingCommand _) async {});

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
  void updateState(CastingLiveState state, {AudioTrack? track}) {}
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

  @override
  Future<bool> acquireMulticastLock() async => true;

  @override
  Future<bool> releaseMulticastLock() async => true;

  @override
  Future<({int sizeBytes, String mimeType})?> mediaStoreInfo(
    String uri,
  ) async =>
      null;

  @override
  Future<Uint8List?> readMediaStoreChunk(
    String uri, {
    required int offset,
    required int length,
  }) async =>
      null;
}

/// مستودع مصحف محاكاة بمحتوى الإخلاص الحقيقي لاختبار
/// بناء محتوى الواجهة الحية بلا قاعدة بذرة.
final class _FakeQuranRepository implements QuranRepository {
  static const Surah _ikhlas = Surah(
    id: 112,
    ayahCount: 4,
    startAyahId: 6222,
    nameAr: 'الإخلاص',
    nameTranslit: 'Al-Ikhlas',
    nameEn: 'The Sincerity',
    revelationType: RevelationType.meccan,
    revelationOrder: 22,
    rukuCount: 1,
  );

  static const List<String> _texts = <String>[
    'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
    'ٱللَّهُ ٱلصَّمَدُ',
    'لَمْ يَلِدْ وَلَمْ يُولَدْ',
    'وَلَمْ يَكُن لَّهُۥ كُفُوًا أَحَدٌۢ',
  ];

  Ayah _ayah(int surahId, int ayahNo) {
    return Ayah(
      id: 6221 + ayahNo,
      surahId: surahId,
      ayahNo: ayahNo,
      textUthmani: _texts[(ayahNo - 1) % _texts.length],
      juz: 30,
      hizbQuarter: 240,
      manzil: 7,
      ruku: 556,
      page: 604,
      sajdahType: null,
    );
  }

  @override
  Future<List<Surah>> surahs() async => const <Surah>[_ikhlas];

  @override
  Future<Surah> surah(int surahId) async => _ikhlas;

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async =>
      <Ayah>[for (int i = 1; i <= 4; i++) _ayah(surahId, i)];

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) async =>
      ayahsInSurah(112);

  @override
  Future<Ayah> ayahById(int ayahId) async => _ayah(112, 1);

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async =>
      _ayah(surahId, ayahNo);

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) async =>
      ayahsInSurah(112);

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) async => const <int>[1];

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async =>
      const <SearchHit>[];

  @override
  Future<Map<String, String>> meta() async => const <String, String>{};

  @override
  Future<void> close() async {}
}
