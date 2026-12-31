/// عميل DLNA/UPnP AVTransport في «هامش المصحف»: دفع صوت
/// التلاوة أو المحاضرة إلى تلفاز أو سماعة تعلن الخدمة على
/// الشبكة المحلية، بلا أي حزمة أو حساب أو مفتاح.
///
/// الطريق المعلن في مواصفة UPnP نفسها: رابط تحكم
/// AVTransport يستخرج من ملف وصف الجهاز الذي يعلنه هو في
/// SSDP، ثم أوامر SOAP: SetAVTransportURI برابط بث الصوت
/// من خادم الهاتف المحلي وبيانات DIDL-Lite، وPlay وPause
/// وStop وSeek، وSetVolume عبر RenderingControl إن أعلن.
///
/// حدود صادقة: أجهزة كثيرة تعلن DLNA ولا تقبل كل صيغة أو
/// ترفض بثاً حياً بلا طول معروف، وبعضها يشغل الصوت وحده
/// بلا واجهة. الرفض يرجع برسالة عربية صادقة ولا يدعى نجاح
/// لم يرد به الجهاز. Chromecast وAirPlay ليسا DLNA ولا
/// يدعيان هنا.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hamish_almushaf/core/casting/casting_models.dart';

/// نتيجة أمر DLNA واحد كما رد الجهاز فعلاً.
final class DlnaResult {
  const DlnaResult({required this.ok, required this.message});

  final bool ok;

  /// رسالة عربية تعرض كما هي في قسم الأجهزة.
  final String message;
}

/// عميل أوامر DLNA؛ يستبدل بمحاكاة في الاختبارات عند الحاجة.
class DlnaClient {
  const DlnaClient();

  static const String defaultAvTransportType =
      'urn:schemas-upnp-org:service:AVTransport:1';
  static const String defaultRenderingType =
      'urn:schemas-upnp-org:service:RenderingControl:1';

  /// يدفع رابط بث الصوت إلى الجهاز ويبدأ تشغيله عنده.
  /// [mediaUrl] رابط خادم الهاتف المحلي برمز الاقتران،
  /// فيجلبه الجهاز من الهاتف مباشرة على الشبكة نفسها.
  Future<DlnaResult> pushAndPlay(
    DiscoveredDevice device, {
    required String mediaUrl,
    required String title,
    required String artist,
    required String mimeType,
    Duration startAt = Duration.zero,
  }) async {
    if (!device.supportsDlna) {
      return const DlnaResult(
        ok: false,
        message: 'هذا الجهاز لم يعلن خدمة DLNA لاستقبال الوسائط، '
            'فلا دفع إليه يدعى. افتح الواجهة الحية في متصفحه إن كان تلفازاً.',
      );
    }
    final String serviceType =
        device.avTransportServiceType ?? defaultAvTransportType;
    final DlnaResult setUri = await _soap(
      device.avTransportControlUrl!,
      serviceType,
      'SetAVTransportURI',
      <String, String>{
        'InstanceID': '0',
        'CurrentURI': mediaUrl,
        'CurrentURIMetaData': buildDidlMetadata(
          mediaUrl: mediaUrl,
          title: title,
          artist: artist,
          mimeType: mimeType,
        ),
      },
    );
    if (!setUri.ok) {
      return DlnaResult(
        ok: false,
        message: 'رفض ${device.name} استقبال الصوت عبر DLNA. '
            'قد لا يقبل صيغة البث أو يحتاج تفعيل استقبال الوسائط '
            'من إعداداته. الواجهة الحية في متصفحه تبقى تعمل.',
      );
    }
    if (startAt > const Duration(seconds: 2)) {
      // القفز لموضع الهاتف الحالي قبل التشغيل؛ رفضه لا
      // يلغي الدفع، فيشغل من أوله ويقال ذلك في النتيجة.
      final DlnaResult seek = await seekTo(device, startAt);
      if (!seek.ok) {
        final DlnaResult playResult = await play(device);
        return DlnaResult(
          ok: playResult.ok,
          message: playResult.ok
              ? 'يعمل الصوت الآن على ${device.name} من أوله؛ '
                  'لم يقبل الجهاز القفز لموضع الهاتف.'
              : playResult.message,
        );
      }
    }
    final DlnaResult playResult = await play(device);
    return DlnaResult(
      ok: playResult.ok,
      message: playResult.ok
          ? 'يعمل الصوت الآن على ${device.name} عبر DLNA. '
              'اخفض صوت الهاتف إن سمعته من الجهتين.'
          : playResult.message,
    );
  }

  Future<DlnaResult> play(DiscoveredDevice device) {
    return _avTransport(
        device,
        'Play',
        <String, String>{
          'InstanceID': '0',
          'Speed': '1',
        },
        'يعمل الصوت على ${device.name}.');
  }

  Future<DlnaResult> pause(DiscoveredDevice device) {
    return _avTransport(
        device,
        'Pause',
        <String, String>{
          'InstanceID': '0',
        },
        'توقف الصوت مؤقتاً على ${device.name}.');
  }

  Future<DlnaResult> stop(DiscoveredDevice device) {
    return _avTransport(
        device,
        'Stop',
        <String, String>{
          'InstanceID': '0',
        },
        'توقف الصوت على ${device.name}.');
  }

  Future<DlnaResult> seekTo(DiscoveredDevice device, Duration position) {
    return _avTransport(
        device,
        'Seek',
        <String, String>{
          'InstanceID': '0',
          'Unit': 'REL_TIME',
          'Target': formatDlnaTime(position),
        },
        'انتقل الصوت على ${device.name} إلى موضع الهاتف.');
  }

  /// ضبط حجم صوت جهاز DLNA عبر RenderingControl إن أعلنه.
  Future<DlnaResult> setVolume(DiscoveredDevice device, double fraction) {
    final String? url = device.renderingControlUrl;
    if (url == null || url.isEmpty) {
      return Future<DlnaResult>.value(
        const DlnaResult(
          ok: false,
          message: 'هذا الجهاز لم يعلن تحكماً بحجم صوته عبر DLNA؛ '
              'اضبطه من ريموته.',
        ),
      );
    }
    final int volume = (fraction.clamp(0, 1) * 100).round();
    return _soap(
      url,
      device.renderingServiceType ?? defaultRenderingType,
      'SetVolume',
      <String, String>{
        'InstanceID': '0',
        'Channel': 'Master',
        'DesiredVolume': '$volume',
      },
    ).then(
      (DlnaResult result) => DlnaResult(
        ok: result.ok,
        message: result.ok
            ? 'حجم صوت ${device.name} الآن $volume٪.'
            : 'رفض ${device.name} ضبط حجم صوته عبر DLNA؛ اضبطه من ريموته.',
      ),
    );
  }

  Future<DlnaResult> _avTransport(
    DiscoveredDevice device,
    String action,
    Map<String, String> args,
    String successMessage,
  ) async {
    if (!device.supportsDlna) {
      return const DlnaResult(
        ok: false,
        message: 'هذا الجهاز لم يعلن خدمة DLNA لاستقبال الوسائط.',
      );
    }
    final DlnaResult result = await _soap(
      device.avTransportControlUrl!,
      device.avTransportServiceType ?? defaultAvTransportType,
      action,
      args,
    );
    return DlnaResult(
      ok: result.ok,
      message: result.ok
          ? successMessage
          : 'لم يستجب ${device.name} لأمر DLNA الآن. تأكد أنه '
              'يعمل وعلى الشبكة نفسها، ثم حاول ثانية.',
    );
  }

  Future<DlnaResult> _soap(
    String controlUrl,
    String serviceType,
    String action,
    Map<String, String> args,
  ) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5);
    try {
      final HttpClientRequest request =
          await client.postUrl(Uri.parse(controlUrl));
      final List<int> body = utf8.encode(
        buildSoapEnvelope(serviceType, action, args),
      );
      request.headers
        ..contentType = ContentType('text', 'xml', charset: 'utf-8')
        ..set('SOAPACTION', '"$serviceType#$action"')
        ..contentLength = body.length;
      request.add(body);
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 8));
      final String text = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 8));
      final bool fault = text.contains('Fault') ||
          text.contains('UPnPError') ||
          text.contains('errorCode');
      return DlnaResult(
        ok: response.statusCode >= 200 && response.statusCode < 300 && !fault,
        message: '',
      );
    } on Object {
      return const DlnaResult(ok: false, message: '');
    } finally {
      client.close(force: true);
    }
  }
}

/// مغلف SOAP واحد لأمر UPnP، بقيم مهربة XML.
String buildSoapEnvelope(
  String serviceType,
  String action,
  Map<String, String> args,
) {
  final StringBuffer buffer = StringBuffer()
    ..write('<?xml version="1.0" encoding="utf-8"?>')
    ..write('<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" ')
    ..write('s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">')
    ..write('<s:Body>')
    ..write('<u:$action xmlns:u="${xmlEscape(serviceType)}">');
  args.forEach((String key, String value) {
    buffer.write('<$key>${xmlEscape(value)}</$key>');
  });
  buffer
    ..write('</u:$action>')
    ..write('</s:Body></s:Envelope>');
  return buffer.toString();
}

/// بيانات DIDL-Lite التي يعرضها جهاز DLNA بجانب الصوت.
String buildDidlMetadata({
  required String mediaUrl,
  required String title,
  required String artist,
  required String mimeType,
}) {
  final String safeTitle = xmlEscape(title);
  final String safeArtist = xmlEscape(artist);
  final String safeMime = xmlEscape(mimeType);
  final String safeUrl = xmlEscape(mediaUrl);
  return '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" '
      'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/"> '
      '<item id="hamish-current" parentID="0" restricted="1"> '
      '<dc:title>$safeTitle</dc:title> '
      '<dc:creator>$safeArtist</dc:creator> '
      '<upnp:artist>$safeArtist</upnp:artist> '
      '<upnp:class>object.item.audioItem.musicTrack</upnp:class> '
      '<res protocolInfo="http-get:*:$safeMime:*">$safeUrl</res> '
      '</item></DIDL-Lite>';
}

/// تهريب نص XML، فعنوان مقطع لا يكسر المغلف أبداً.
String xmlEscape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

/// موضع بصيغة DLNA الزمنية H:MM:SS.
String formatDlnaTime(Duration position) {
  final int total = position.inSeconds < 0 ? 0 : position.inSeconds;
  final int hours = total ~/ 3600;
  final int minutes = (total % 3600) ~/ 60;
  final int seconds = total % 60;
  return '$hours:${minutes.toString().padLeft(2, '0')}:'
      '${seconds.toString().padLeft(2, '0')}';
}
