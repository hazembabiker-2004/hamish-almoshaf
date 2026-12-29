/// بديل روابط archive.org عند تعذر أحد شكليها.
///
/// للملف نفسه على archive.org رابطان: القانوني
/// `archive.org/download/<item>/<file>` الذي يحوّل 302
/// إلى عقدة، والمباشر على خادم العنصر
/// `<server>.archive.org/<dir>/items/<item>/<file>` من
/// بيانات العنصر نفسها (`server` و`dir` في
/// `archive.org/metadata/<item>`). فحص 2026-12-29 على
/// عبد الحليم حسين: الشكلان يردان 206 audio/mpeg
/// وRange، والمباشر أسرع نحو ثلاث مرات في أول بايت
/// (0.84 مقابل 2.63 ثانية) لأنه بلا تحويل، وملفاته
/// أثقل ملفات المشايخ الثلاثة (وسم ID3 بصورة مضمنة
/// 1.565MB قبل أول صوت، ونحو 259kbps) فكان كثير
/// التعطل. إن تعذر شكل جرّب المحرك الآخر، وإن انتقل
/// العنصر لخادم آخر حلّت البيانات الحالية خادمه الجديد
/// فلا يموت رابط مباشر مثبت في الكتالوج بصمت. لا
/// مفاتيح ولا تعديل في التلاوة: الملف نفسه بايتاً ببايت
/// من مصدره، فلا مساس بترخيص آية بآية CC BY-NC-ND.
library;

import 'dart:convert';
import 'dart:io';

/// يجلب نص بيانات عنصر archive.org، قابلاً للاستبدال
/// في الاختبارات. الافتراضي [fetchArchiveMetadata].
typedef ArchiveMetadataFetcher = Future<String?> Function(String item);

/// أجزاء رابط ملف على archive.org بأي شكليه.
class ArchiveFileRef {
  const ArchiveFileRef({
    required this.item,
    required this.fileName,
    required this.isDirect,
  });

  /// معرّف العنصر كما في الرابط.
  final String item;

  /// اسم الملف مشفراً كما في الرابط، بلا فك ترميز يعيد
  /// تشكيله مختلفاً عن مصدره.
  final String fileName;

  /// هل الرابط على خادم العنصر المباشر لا القانوني؟
  final bool isDirect;

  /// الرابط القانوني عبر تحويل archive.org.
  String get canonicalUrl => 'https://archive.org/download/$item/$fileName';

  /// الرابط المباشر على [server] و[dir] من بيانات
  /// العنصر، أو `null` إن لم يكونا بصيغتهما المتوقعة.
  String? directUrl(String? server, String? dir) {
    if (server == null || dir == null) {
      return null;
    }
    final RegExp dirPattern = RegExp('^/[0-9]+/items/${RegExp.escape(item)}\$');
    if (!RegExp(r'^[a-z0-9]+(\.[a-z0-9]+)*\.archive\.org$').hasMatch(server) ||
        !dirPattern.hasMatch(dir)) {
      return null;
    }
    return 'https://$server$dir/$fileName';
  }
}

/// يحلل رابط ملف archive.org بأي شكليه، أو `null` لغيره
/// فلا بديل مدّعى لمصدر آخر.
ArchiveFileRef? parseArchiveFileUrl(String url) {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null || uri.scheme != 'https') {
    return null;
  }
  final List<String> segments = uri.pathSegments;
  if (uri.host == 'archive.org') {
    if (segments.length == 3 && segments[0] == 'download') {
      return ArchiveFileRef(
        item: segments[1],
        fileName: Uri.encodeComponent(segments[2]),
        isDirect: false,
      );
    }
    return null;
  }
  if (uri.host.endsWith('.archive.org')) {
    final int itemsAt = segments.indexOf('items');
    if (itemsAt >= 0 && segments.length == itemsAt + 3) {
      return ArchiveFileRef(
        item: segments[itemsAt + 1],
        fileName: Uri.encodeComponent(segments[itemsAt + 2]),
        isDirect: true,
      );
    }
  }
  return null;
}

/// يجلب بيانات عنصر archive.org نصاً، أو `null` عند أي
/// تعذر، بمهلة قصيرة فلا يعلق بديل التشغيل بانتظارها.
Future<String?> fetchArchiveMetadata(String item) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10);
  try {
    final HttpClientRequest request = await client
        .getUrl(Uri.parse('https://archive.org/metadata/$item'))
        .timeout(const Duration(seconds: 15));
    request.headers.set(HttpHeaders.userAgentHeader, 'HamishAlMushaf');
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 15));
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      return null;
    }
    return await response
        .transform(utf8.decoder)
        .join()
        .timeout(const Duration(seconds: 15));
  } on Object {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// رابط بديل للملف نفسه لم يجرب بعد: من المباشر إلى
/// القانوني فوراً، ومن القانوني إلى المباشر بخادم
/// البيانات الحالية، ومن مباشر ميت إلى مباشر البيانات
/// إن اختلف خادمه. [tried] الروابط المجربة في هذه
/// المحاولة فلا يعاد رابط بعينه. يعيد `null` إن لم يبق
/// بديل أو لم يكن الرابط من archive.org أصلاً.
Future<String?> alternateArchiveUrl(
  String url, {
  required Set<String> tried,
  ArchiveMetadataFetcher fetcher = fetchArchiveMetadata,
}) async {
  final ArchiveFileRef? ref = parseArchiveFileUrl(url);
  if (ref == null) {
    return null;
  }
  final String canonical = ref.canonicalUrl;
  if (ref.isDirect && !tried.contains(canonical)) {
    return canonical;
  }
  final String? metadata = await fetcher(ref.item);
  if (metadata == null) {
    return tried.contains(canonical) ? null : canonical;
  }
  try {
    final Object? decoded = jsonDecode(metadata);
    if (decoded is Map<String, dynamic>) {
      final String? direct = ref.directUrl(
        decoded['server'] as String?,
        decoded['dir'] as String?,
      );
      if (direct != null && !tried.contains(direct)) {
        return direct;
      }
    }
  } on Object {
    // بيانات فاسدة لا تخترع رابطاً؛ القانوني وحده بديل.
  }
  return tried.contains(canonical) ? null : canonical;
}
