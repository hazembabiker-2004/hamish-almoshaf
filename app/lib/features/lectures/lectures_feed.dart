/// جلب حلقات البودكاست الرسمي حية من رابط RSS وتحليلها.
///
/// لا حلقات صوتية مخزنة بروابط قد تموت: عند فتح بودكاست
/// يجلب رابطه الرسمي الآن، وتقرأ عناوين حلقاته وروابط
/// صوتها المباشرة من الملف نفسه، فتشغّل بمشغل التطبيق
/// وتنزّل إلى الذاكرة العامة. التحليل نصي خفيف بلا
/// تبعية XML، يتحمل CDATA وكيانات XML الشائعة.
library;

import 'dart:convert';
import 'dart:io';

/// حلقة بودكاست واحدة من رابط RSS.
final class PodcastEpisode {
  const PodcastEpisode({
    required this.title,
    required this.audioUrl,
    this.durationLabel,
    this.publishedLabel,
  });

  final String title;

  /// رابط الصوت المباشر من عنصر enclosure في الرابط.
  final String audioUrl;

  /// مدة الحلقة كما أعلنها الرابط، إن أعلنها.
  final String? durationLabel;

  /// تاريخ نشرها كما أعلنه الرابط، إن أعلنه.
  final String? publishedLabel;
}

/// يجلب رابط البودكاست ويعيد حلقاته كلها الأحدث أولاً
/// كما هي فيه، فلا سقف يخفي حلقات قديمة من «كل
/// الحلقات». [limit] سقف أمان بعيد فقط. [titleContains]
/// يصفّي بودكاستاً مشتركاً إلى حلقات شيخ بعينه باسمه
/// في عنوان الحلقة. يرمي عند تعذر الجلب لتعرض الواجهة
/// رسالة صادقة وزر إعادة محاولة.
Future<List<PodcastEpisode>> fetchPodcastEpisodes(
  String feedUrl, {
  int limit = 1000,
  String? titleContains,
}) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  try {
    final HttpClientRequest request = await client.getUrl(Uri.parse(feedUrl));
    request.headers.set(HttpHeaders.userAgentHeader, 'HamishAlmushaf');
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('podcast feed ${response.statusCode}');
    }
    final String xml = await response.transform(utf8.decoder).join();
    return parsePodcastFeed(xml, limit: limit, titleContains: titleContains);
  } finally {
    client.close(force: true);
  }
}

/// يحلل XML رابط بودكاست إلى حلقاته ذات الصوت المباشر.
/// حلقة بلا enclosure صوتي تتجاوز، فلا زر تشغيل ميت.
List<PodcastEpisode> parsePodcastFeed(
  String xml, {
  int limit = 1000,
  String? titleContains,
}) {
  final List<PodcastEpisode> episodes = <PodcastEpisode>[];
  final Set<String> seenAudioUrls = <String>{};
  final RegExp itemPattern = RegExp(r'<item[\s>](.*?)</item>', dotAll: true);
  for (final RegExpMatch item in itemPattern.allMatches(xml)) {
    if (episodes.length >= limit) {
      break;
    }
    final String body = item.group(1) ?? '';
    final String? title = _tagText(body, 'title');
    final String? audioUrl = _enclosureUrl(body);
    if (title == null || title.isEmpty || audioUrl == null) {
      continue;
    }
    if (titleContains != null && !title.contains(titleContains)) {
      continue;
    }
    if (!seenAudioUrls.add(audioUrl)) {
      continue;
    }
    episodes.add(
      PodcastEpisode(
        title: title,
        audioUrl: audioUrl,
        durationLabel: _tagText(body, 'itunes:duration'),
        publishedLabel: _tagText(body, 'pubDate'),
      ),
    );
  }
  return episodes;
}

String? _tagText(String body, String tag) {
  final RegExp pattern = RegExp(
    '<${RegExp.escape(tag)}(?:\\s[^>]*)?>(.*?)</${RegExp.escape(tag)}>',
    dotAll: true,
  );
  final String? raw = pattern.firstMatch(body)?.group(1);
  if (raw == null) {
    return null;
  }
  final String text = _decodeXml(raw).trim();
  return text.isEmpty ? null : text;
}

String? _enclosureUrl(String body) {
  final RegExp pattern = RegExp(
    r'<enclosure[^>]*\burl="([^"]+)"',
    caseSensitive: false,
  );
  final String? raw = pattern.firstMatch(body)?.group(1);
  if (raw == null) {
    return null;
  }
  final String url = _decodeXml(raw).trim();
  return url.startsWith('https://') || url.startsWith('http://') ? url : null;
}

String _decodeXml(String raw) {
  String text = raw.trim();
  final RegExp cdata = RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true);
  text = text.replaceAllMapped(
    cdata,
    (Match match) => match.group(1) ?? '',
  );
  return text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&#39;', "'");
}
