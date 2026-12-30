/// اكتشاف أجهزة الشبكة المحلية حول الهاتف في «هامش المصحف»:
/// تلفاز وسماعات وهواتف على واي فاي البيت نفسه.
///
/// طريقتان حقيقيتان بلا أي حزمة خارجية:
/// SSDP (UPnP) بسؤال بث متعدد عن MediaRenderer وDIAL، وهي
/// لغة أغلب التلفازات الذكية، مع جلب اسم الجهاز الودود من
/// ملف وصفه الذي يعلنه هو. وmDNS (Bonjour) بسؤال عن خدمات
/// Chromecast وAirPlay وRAOP وصفحات الويب المحلية، بطلب رد
/// أحادي (QU) حتى يصل الرد إلى الهاتف مباشرة.
///
/// بصدق: الاكتشاف يرى ما تعلنه الأجهزة على الشبكة نفسها
/// فقط؛ راوتر يعزل العملاء عن بعضهم أو شبكة ضيوف أو جهاز
/// نائم قد يخفي أجهزة موجودة فعلاً، وغياب جهاز من القائمة
/// لا يعني أنه غير موجود. والاكتشاف وحده لا يبث إلى الجهاز:
/// فتح الواجهة الحية على التلفاز يكون من متصفحه بالرابط
/// ورمز الاقتران، لأن البث الأصلي Chromecast وAirPlay
/// يحتاج حزم أصحابها ولا يدعى هنا.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hamish_almushaf/core/casting/casting_models.dart';

/// مكتشف أجهزة الشبكة المحلية؛ جولة واحدة عند طلب المستخدم
/// وحده، فلا مسح خلفي ولا استنزاف بطارية.
class DeviceDiscovery {
  const DeviceDiscovery();

  /// خدمات mDNS المسؤول عنها: تلفاز وسماعات وصفحات محلية.
  static const List<String> mdnsServices = <String>[
    '_googlecast._tcp.local',
    '_airplay._tcp.local',
    '_raop._tcp.local',
    '_http._tcp.local',
  ];

  /// أهداف SSDP المسؤول عنها: عرض الوسائط وبروتوكول DIAL
  /// الذي تعلنه تلفازات كثيرة لفتح تطبيقاتها.
  static const List<String> ssdpTargets = <String>[
    'urn:schemas-upnp-org:device:MediaRenderer:1',
    'urn:dial-multiscreen-org:service:dial:1',
    'urn:schemas-upnp-org:service:RenderingControl:1',
  ];

  /// جولة اكتشاف كاملة: SSDP وmDNS معاً حتى [timeout]،
  /// ثم إزالة التكرار والترتيب وملاحظة صادقة بالنتيجة.
  Future<DiscoveryResult> discover({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final List<DiscoveredDevice> found = <DiscoveredDevice>[];
    bool ssdpFailed = false;
    bool mdnsFailed = false;
    await Future.wait<void>(<Future<void>>[
      _discoverSsdp(timeout).then(found.addAll).catchError((Object _) {
        ssdpFailed = true;
      }),
      _discoverMdns(timeout).then(found.addAll).catchError((Object _) {
        mdnsFailed = true;
      }),
    ]);
    final Map<String, DiscoveredDevice> byKey = <String, DiscoveredDevice>{};
    for (final DiscoveredDevice device in found) {
      byKey.putIfAbsent(device.dedupeKey, () => device);
    }
    final List<DiscoveredDevice> devices = byKey.values.toList()
      ..sort((DiscoveredDevice a, DiscoveredDevice b) {
        final int kindOrder = a.kind.index.compareTo(b.kind.index);
        return kindOrder != 0
            ? kindOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return DiscoveryResult(
      devices: devices,
      note: _noteFor(devices.length, ssdpFailed && mdnsFailed),
    );
  }

  String _noteFor(int count, bool bothFailed) {
    if (bothFailed) {
      return 'تعذر سؤال الشبكة المحلية الآن. تأكد أن الهاتف على '
          'واي فاي البيت نفسه الذي عليه أجهزتك، ثم حاول ثانية.';
    }
    if (count == 0) {
      return 'لم يعلن أي جهاز عن نفسه على هذه الشبكة الآن. قد '
          'تكون الأجهزة نائمة، أو على شبكة أخرى، أو يعزل '
          'الراوتر أجهزة الواي فاي عن بعضها. الواجهة الحية '
          'تعمل رغم ذلك: افتح رابطها في متصفح التلفاز أو '
          'هاتف آخر على الشبكة نفسها.';
    }
    return 'وجدنا $count من الأجهزة المعلنة على شبكتك. لعرض '
        'التلاوة على تلفاز، افتح رابط الواجهة الحية في '
        'متصفحه واكتب رمز الاقتران؛ الاكتشاف هنا يعرفك '
        'بأجهزتك ولا يبث إليها وحده.';
  }

  Future<List<DiscoveredDevice>> _discoverSsdp(Duration timeout) async {
    final RawDatagramSocket socket =
        await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    final Map<String, DiscoveredDevice> found = <String, DiscoveredDevice>{};
    final StreamSubscription<RawSocketEvent> subscription =
        socket.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) {
        return;
      }
      Datagram? datagram = socket.receive();
      while (datagram != null) {
        final DiscoveredDevice? device = parseSsdpResponse(
          utf8.decode(datagram.data, allowMalformed: true),
          datagram.address.address,
        );
        if (device != null) {
          found[device.dedupeKey] = device;
        }
        datagram = socket.receive();
      }
    });
    try {
      final InternetAddress group = InternetAddress('239.255.255.250');
      for (int round = 0; round < 2; round++) {
        for (final String target in ssdpTargets) {
          socket.send(
            utf8.encode(buildSsdpSearch(target)),
            group,
            1900,
          );
        }
        if (round == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
        }
      }
      await Future<void>.delayed(timeout);
    } finally {
      await subscription.cancel();
      socket.close();
    }
    // اسم الجهاز الودود من ملف وصفه الذي أعلنه هو؛ إن تعذر
    // جلبه بقي الاسم المستخرج من رد SSDP كما هو بلا تخمين.
    final List<DiscoveredDevice> devices = <DiscoveredDevice>[];
    for (final DiscoveredDevice device in found.values) {
      devices.add(await _withFriendlyName(device));
    }
    return devices;
  }

  Future<DiscoveredDevice> _withFriendlyName(DiscoveredDevice device) async {
    final String? location = device.location;
    if (location == null || location.isEmpty) {
      return device;
    }
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 2);
    try {
      final HttpClientRequest request =
          await client.getUrl(Uri.parse(location));
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 2));
      final String body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 2));
      final String? friendly = parseFriendlyName(body);
      if (friendly == null || friendly.isEmpty) {
        return device;
      }
      return DiscoveredDevice(
        name: friendly,
        address: device.address,
        kind: device.kind,
        service: device.service,
        port: device.port,
        location: device.location,
      );
    } on Object {
      return device;
    } finally {
      client.close(force: true);
    }
  }

  Future<List<DiscoveredDevice>> _discoverMdns(Duration timeout) async {
    final RawDatagramSocket socket =
        await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    final Map<String, DiscoveredDevice> found = <String, DiscoveredDevice>{};
    final StreamSubscription<RawSocketEvent> subscription =
        socket.listen((RawSocketEvent event) {
      if (event != RawSocketEvent.read) {
        return;
      }
      Datagram? datagram = socket.receive();
      while (datagram != null) {
        for (final DiscoveredDevice device in parseMdnsResponse(
          datagram.data,
          datagram.address.address,
        )) {
          found[device.dedupeKey] = device;
        }
        datagram = socket.receive();
      }
    });
    try {
      final InternetAddress group = InternetAddress('224.0.0.251');
      final Uint8List query = buildMdnsQuery(mdnsServices);
      socket.send(query, group, 5353);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      socket.send(query, group, 5353);
      await Future<void>.delayed(timeout);
    } finally {
      await subscription.cancel();
      socket.close();
    }
    return found.values.toList();
  }
}

/// نص سؤال SSDP واحد عن [target]، بصيغة UPnP المعلنة.
String buildSsdpSearch(String target) {
  return 'M-SEARCH * HTTP/1.1\r\n'
      'HOST: 239.255.255.250:1900\r\n'
      'MAN: "ssdp:discover"\r\n'
      'MX: 2\r\n'
      'ST: $target\r\n'
      '\r\n';
}

/// يقرأ رد SSDP واحداً إلى جهاز، أو `null` لرد ليس رد بحث
/// أو بلا خدمة معلنة. الاسم الأولي من خادم الجهاز المعلن،
/// ويستبدل باسمه الودود من ملف وصفه إن جلب.
DiscoveredDevice? parseSsdpResponse(String text, String sourceAddress) {
  final List<String> lines = text.split(RegExp(r'\r?\n'));
  if (lines.isEmpty || !lines.first.toUpperCase().contains('200')) {
    return null;
  }
  final Map<String, String> headers = <String, String>{};
  for (final String line in lines.skip(1)) {
    final int colon = line.indexOf(':');
    if (colon <= 0) {
      continue;
    }
    headers[line.substring(0, colon).trim().toUpperCase()] =
        line.substring(colon + 1).trim();
  }
  final String service = headers['ST'] ?? headers['NT'] ?? '';
  if (service.isEmpty) {
    return null;
  }
  final String location = headers['LOCATION'] ?? '';
  String address = sourceAddress;
  int? port;
  final Uri? locationUri = Uri.tryParse(location);
  if (locationUri != null && locationUri.host.isNotEmpty) {
    address = locationUri.host;
    port = locationUri.hasPort ? locationUri.port : null;
  }
  final String server = headers['SERVER'] ?? '';
  final String name =
      server.isNotEmpty ? server : (headers['USN'] ?? 'جهاز على الشبكة');
  return DiscoveredDevice(
    name: name,
    address: address,
    kind: classifyService(service),
    service: service,
    port: port,
    location: location.isEmpty ? null : location,
  );
}

/// يستخرج الاسم الودود من ملف وصف جهاز UPnP إن وجد.
String? parseFriendlyName(String deviceDescriptionXml) {
  final RegExpMatch? match = RegExp(
    r'<friendlyName>\s*([^<]+?)\s*</friendlyName>',
    caseSensitive: false,
  ).firstMatch(deviceDescriptionXml);
  return match?.group(1)?.trim();
}

/// يصنف خدمة معلنة إلى نوع جهاز، من الخدمة وحدها.
DiscoveredDeviceKind classifyService(String service) {
  final String lower = service.toLowerCase();
  if (lower.contains('googlecast') ||
      lower.contains('mediarenderer') ||
      lower.contains('dial') ||
      lower.contains('airplay')) {
    return DiscoveredDeviceKind.television;
  }
  if (lower.contains('raop') ||
      lower.contains('renderingcontrol') ||
      lower.contains('avtransport')) {
    return DiscoveredDeviceKind.speaker;
  }
  if (lower.contains('_http')) {
    return DiscoveredDeviceKind.webDevice;
  }
  return DiscoveredDeviceKind.unknown;
}

/// يبني سؤال mDNS عن خدمات PTR، بطلب رد أحادي (QU) حتى
/// يرد الجهاز على الهاتف مباشرة ولو حجب الراوتر البث.
Uint8List buildMdnsQuery(List<String> services) {
  final BytesBuilder builder = BytesBuilder();
  void write16(int value) {
    builder
      ..addByte((value >> 8) & 0xFF)
      ..addByte(value & 0xFF);
  }

  write16(0); // معرف السؤال صفر كما في mDNS.
  write16(0); // أعلام: سؤال عادي.
  write16(services.length);
  write16(0);
  write16(0);
  write16(0);
  for (final String service in services) {
    for (final String label in service.split('.')) {
      if (label.isEmpty) {
        continue;
      }
      final List<int> bytes = utf8.encode(label);
      builder
        ..addByte(bytes.length)
        ..add(bytes);
    }
    builder.addByte(0);
    write16(12); // PTR
    write16(0x8001); // IN مع بت الرد الأحادي QU.
  }
  return builder.toBytes();
}

/// سجل DNS واحد مقروء من رد mDNS.
final class _DnsRecord {
  const _DnsRecord({
    required this.name,
    required this.type,
    required this.rdataOffset,
    required this.rdataLength,
  });

  final String name;
  final int type;
  final int rdataOffset;
  final int rdataLength;
}

/// يقرأ رد mDNS واحداً إلى أجهزة معلنة فيه: PTR يعطي نسخة
/// الجهاز وخدمته، وSRV منفذه ومضيفه، وTXT اسمه الودود إن
/// أعلنه (fn في Chromecast)، وA عنوان مضيفه. رد ناقص أو
/// مشوه يعيد ما فهم منه فقط، ولا يخترع جهازاً.
List<DiscoveredDevice> parseMdnsResponse(
  List<int> packet,
  String sourceAddress,
) {
  if (packet.length < 12) {
    return const <DiscoveredDevice>[];
  }
  int read16(int offset) => (packet[offset] << 8) | packet[offset + 1];
  final int questionCount = read16(4);
  final int answerCount = read16(6);
  final int authorityCount = read16(8);
  final int additionalCount = read16(10);
  int offset = 12;
  for (int i = 0; i < questionCount; i++) {
    final (String, int)? question = _readDnsName(packet, offset);
    if (question == null) {
      return const <DiscoveredDevice>[];
    }
    offset = question.$2 + 4;
    if (offset > packet.length) {
      return const <DiscoveredDevice>[];
    }
  }
  final List<_DnsRecord> records = <_DnsRecord>[];
  final int recordCount = answerCount + authorityCount + additionalCount;
  for (int i = 0; i < recordCount; i++) {
    final (String, int)? owner = _readDnsName(packet, offset);
    if (owner == null || owner.$2 + 10 > packet.length) {
      break;
    }
    final int type = read16(owner.$2);
    final int rdataLength = read16(owner.$2 + 8);
    final int rdataOffset = owner.$2 + 10;
    if (rdataOffset + rdataLength > packet.length) {
      break;
    }
    records.add(
      _DnsRecord(
        name: owner.$1,
        type: type,
        rdataOffset: rdataOffset,
        rdataLength: rdataLength,
      ),
    );
    offset = rdataOffset + rdataLength;
  }

  final Map<String, int> srvPorts = <String, int>{};
  final Map<String, String> srvTargets = <String, String>{};
  final Map<String, String> friendlyNames = <String, String>{};
  final Map<String, String> hostAddresses = <String, String>{};
  for (final _DnsRecord record in records) {
    switch (record.type) {
      case 33: // SRV
        if (record.rdataLength >= 7) {
          srvPorts[record.name.toLowerCase()] = read16(record.rdataOffset + 4);
          final (String, int)? target =
              _readDnsName(packet, record.rdataOffset + 6);
          if (target != null) {
            srvTargets[record.name.toLowerCase()] = target.$1.toLowerCase();
          }
        }
      case 16: // TXT
        final String? friendly = _friendlyNameFromTxt(packet, record);
        if (friendly != null && friendly.isNotEmpty) {
          friendlyNames[record.name.toLowerCase()] = friendly;
        }
      case 1: // A
        if (record.rdataLength == 4) {
          hostAddresses[record.name.toLowerCase()] = packet
              .sublist(record.rdataOffset, record.rdataOffset + 4)
              .join('.');
        }
    }
  }

  final List<DiscoveredDevice> devices = <DiscoveredDevice>[];
  for (final _DnsRecord record in records) {
    if (record.type != 12) {
      continue; // PTR وحده يعلن نسخة جهاز.
    }
    final (String, int)? instance = _readDnsName(packet, record.rdataOffset);
    if (instance == null) {
      continue;
    }
    final String instanceName = instance.$1;
    final String service = record.name;
    final String key = instanceName.toLowerCase();
    final String? target = srvTargets[key];
    final String address =
        (target == null ? null : hostAddresses[target]) ?? sourceAddress;
    final String friendly =
        friendlyNames[key] ?? _instanceLabel(instanceName, service);
    devices.add(
      DiscoveredDevice(
        name: friendly.isEmpty ? 'جهاز على الشبكة' : friendly,
        address: address,
        kind: classifyService(service),
        service: service,
        port: srvPorts[key],
      ),
    );
  }
  return devices;
}

/// يقرأ اسم DNS عند [offset] مع فك مؤشرات الضغط، ويعيد
/// الاسم والموضع الذي بعده في الحزمة، أو `null` لاسم مشوه.
(String, int)? _readDnsName(List<int> packet, int offset) {
  final List<String> labels = <String>[];
  int cursor = offset;
  int nextOffset = -1;
  int jumps = 0;
  while (cursor < packet.length) {
    final int length = packet[cursor];
    if (length == 0) {
      if (nextOffset < 0) {
        nextOffset = cursor + 1;
      }
      return (labels.join('.'), nextOffset);
    }
    if (length & 0xC0 == 0xC0) {
      if (cursor + 1 >= packet.length || jumps > 16) {
        return null;
      }
      if (nextOffset < 0) {
        nextOffset = cursor + 2;
      }
      cursor = ((length & 0x3F) << 8) | packet[cursor + 1];
      jumps++;
      continue;
    }
    if (length & 0xC0 != 0 || cursor + 1 + length > packet.length) {
      return null;
    }
    labels.add(
      utf8.decode(
        packet.sublist(cursor + 1, cursor + 1 + length),
        allowMalformed: true,
      ),
    );
    cursor += 1 + length;
  }
  return null;
}

/// الاسم الودود من سجل TXT: مفتاح fn في Chromecast، أو
/// name في خدمات أخرى؛ غيرهما لا يخمن اسماً.
String? _friendlyNameFromTxt(List<int> packet, _DnsRecord record) {
  int cursor = record.rdataOffset;
  final int end = record.rdataOffset + record.rdataLength;
  while (cursor < end) {
    final int length = packet[cursor];
    cursor++;
    if (cursor + length > end) {
      return null;
    }
    final String entry = utf8.decode(
      packet.sublist(cursor, cursor + length),
      allowMalformed: true,
    );
    cursor += length;
    final int equals = entry.indexOf('=');
    if (equals <= 0) {
      continue;
    }
    final String key = entry.substring(0, equals).toLowerCase();
    if (key == 'fn' || key == 'name') {
      return entry.substring(equals + 1).trim();
    }
  }
  return null;
}

/// اسم نسخة الجهاز وحده بلا لاحقة خدمته، مع فك هروب
/// النقاط والمسافات كما تعلنها أجهزة mDNS.
String _instanceLabel(String instanceName, String service) {
  String label = instanceName;
  final String suffix = '.$service';
  if (label.toLowerCase().endsWith(suffix.toLowerCase())) {
    label = label.substring(0, label.length - suffix.length);
  }
  return label.replaceAll(r'\.', '.').replaceAll(r'\032', ' ').trim();
}
