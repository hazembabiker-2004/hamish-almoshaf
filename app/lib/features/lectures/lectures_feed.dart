/// مزامنة حية مع المصدر: بودكاست RSS وقنوات يوتيوب.
///
/// لا حلقات مخزنة بروابط قد تموت ولا فيديوهات مجمدة في
/// الكتالوج: عند فتح بودكاست يجلب رابطه الرسمي الآن،
/// وعند فتح «جديد القناة» يحل مقبض القناة الرسمي إلى
/// معرفها ثم يجلب RSS القناة الرسمي من يوتيوب نفسه،
/// فكل حلقة وفيديو جديد ينشره صاحبه يظهر تلقائياً في
/// الفتح التالي بلا تحديث للتطبيق. زر «مزامنة الآن»
/// يعيد الجلب فوراً متجاوزاً ذاكرة الجلسة.
///
/// إصلاح عدم ظهور البودكاست: المحلل القديم كان يشترط
/// `enclosure` بعلامات اقتباس مزدوجة وترتيب خصائص
/// بعينه، ويفشل صامتاً مع روابط `media:content` أو
/// اقتباس مفرد أو Atom، وتصفية الضيف كانت حرفية فلا
/// تطابق «أحمد» مع «احمد» أو عنواناً مشكلاً، والمهلة
/// القصيرة تقطع الروابط الكبيرة على اتصال بطيء. الآن:
/// كل صور الرابط الصوتي تقبل، والمطابقة عربية متسامحة،
/// والمهلة أرحب مع إعادة محاولة واحدة وترويسات متصفح،
/// وذاكرة جلسة تعرض آخر جلب ناجح فوراً عند إعادة الفتح
/// ثم تحدث في الخلفية عند طلب المزامنة.
library;

import 'dart:async';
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

/// فيديو واحد من RSS قناة يوتيوب الرسمي.
final class YoutubeEpisode {
  const YoutubeEpisode({
    required this.title,
    required this.videoId,
    this.publishedLabel,
    this.channelName,
  });

  final String title;

  /// معرف الفيديو ليعرض بمشغل يوتيوب الرسمي مضمناً.
  final String videoId;

  /// تاريخ نشره كما أعلنه RSS القناة، إن أعلنه.
  final String? publishedLabel;

  /// اسم القناة كما أعلنه RSS، نسبةً لصاحبها.
  final String? channelName;

  /// رابط المشاهدة عند المصدر.
  String get watchUrl => 'https://www.youtube.com/watch?v=$videoId';
}

/// ذاكرة جلسة: آخر جلب ناجح لكل رابط، فإعادة الفتح
/// تعرض فوراً، و«مزامنة الآن» تجلب جديد المصدر.
final Map<String, List<PodcastEpisode>> _podcastCache =
    <String, List<PodcastEpisode>>{};
final Map<String, List<YoutubeEpisode>> _youtubeCache =
    <String, List<YoutubeEpisode>>{};
final Map<String, String> _channelIdCache = <String, String>{};

/// يجلب رابط البودكاست ويعيد حلقاته كلها الأحدث أولاً
/// كما هي فيه، فلا سقف يخفي حلقات قديمة من «كل
/// الحلقات». [limit] سقف أمان بعيد فقط. [titleContains]
/// يصفّي بودكاستاً مشتركاً إلى حلقات شيخ بعينه باسمه
/// في عنوان الحلقة بمطابقة عربية متسامحة. يرمي عند
/// تعذر الجلب لتعرض الواجهة رسالة صادقة وزر إعادة.
Future<List<PodcastEpisode>> fetchPodcastEpisodes(
  String feedUrl, {
  int limit = 1000,
  String? titleContains,
  bool forceRefresh = false,
}) async {
  final String cacheKey = '$feedUrl|${titleContains ?? ''}';
  final List<PodcastEpisode>? cached = _podcastCache[cacheKey];
  if (!forceRefresh && cached != null) {
    return cached;
  }
  final String xml = await _fetchText(feedUrl);
  final List<PodcastEpisode> episodes =
      parsePodcastFeed(xml, limit: limit, titleContains: titleContains);
  if (episodes.isEmpty) {
    throw const FormatException('podcast feed has no playable episodes');
  }
  _podcastCache[cacheKey] = episodes;
  return episodes;
}

/// يجلب أحدث فيديوهات قناة يوتيوب من RSS القناة الرسمي
/// (`feeds/videos.xml`)، فكل فيديو جديد يظهر تلقائياً.
/// [channelUrl] رابط القناة بمقبض `@...` أو
/// `/channel/UC...` كما وثق في الكتالوج؛ المقبض يحل
/// أولاً إلى معرف القناة من صفحتها الرسمية نفسها.
/// [titleContains] يصفّي قناة عامة (طيبة مثلاً) إلى
/// حلقات الشيخ وحده. يعيد يوتيوب أحدث 15 فيديو في RSS
/// القناة، وكلها تعرض؛ الأقدم كله في رابط القناة أخيراً.
Future<List<YoutubeEpisode>> fetchYoutubeEpisodes(
  String channelUrl, {
  String? titleContains,
  bool forceRefresh = false,
}) async {
  final String cacheKey = '$channelUrl|${titleContains ?? ''}';
  final List<YoutubeEpisode>? cached = _youtubeCache[cacheKey];
  if (!forceRefresh && cached != null) {
    return cached;
  }
  final String channelId = await _resolveChannelId(channelUrl);
  final String xml = await _fetchText(
    'https://www.youtube.com/feeds/videos.xml?channel_id=$channelId',
  );
  final List<YoutubeEpisode> episodes =
      parseYoutubeFeed(xml, titleContains: titleContains);
  if (episodes.isEmpty) {
    throw const FormatException('youtube feed has no videos');
  }
  _youtubeCache[cacheKey] = episodes;
  return episodes;
}

Future<String> _resolveChannelId(String channelUrl) async {
  final String? cached = _channelIdCache[channelUrl];
  if (cached != null) {
    return cached;
  }
  final RegExpMatch? direct =
      RegExp('/channel/(UC[A-Za-z0-9_-]{22})').firstMatch(channelUrl);
  final String? id =
      direct?.group(1) ?? extractYoutubeChannelId(await _fetchText(channelUrl));
  if (id == null) {
    throw const FormatException('youtube channel id not found');
  }
  _channelIdCache[channelUrl] = id;
  return id;
}

/// يستخرج معرف قناة يوتيوب `UC...` من HTML صفحتها
/// الرسمية، بأنماطها المعلنة (`channelId` و`externalId`
/// والرابط القانوني)، أو `null` إن لم يثبت.
String? extractYoutubeChannelId(String html) {
  for (final RegExp pattern in <RegExp>[
    RegExp(r'"channelId"\s*:\s*"(UC[A-Za-z0-9_-]{22})"'),
    RegExp(r'"externalId"\s*:\s*"(UC[A-Za-z0-9_-]{22})"'),
    RegExp(r'youtube\.com/channel/(UC[A-Za-z0-9_-]{22})'),
    RegExp(r'"browseId"\s*:\s*"(UC[A-Za-z0-9_-]{22})"'),
  ]) {
    final String? id = pattern.firstMatch(html)?.group(1);
    if (id != null) {
      return id;
    }
  }
  return null;
}

/// جلب نصي واحد بترويسات متصفح ومهلة رحبة وإعادة
/// محاولة واحدة، فلا يموت رابط كبير على اتصال بطيء
/// ولا يرد خادمٌ وكيلَ تطبيق غريباً.
Future<String> _fetchText(String url) async {
  Object? lastError;
  for (int attempt = 0; attempt < 2; attempt++) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..autoUncompress = true;
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url));
      request.followRedirects = true;
      request.maxRedirects = 8;
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36 '
        'HamishAlmushaf',
      );
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/rss+xml, application/atom+xml, '
        'application/xml, text/xml, text/html, */*',
      );
      request.headers.set(HttpHeaders.acceptLanguageHeader, 'ar,en');
      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 45));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('feed ${response.statusCode}', uri: Uri.parse(url));
      }
      return await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(const Duration(seconds: 60));
    } on Object catch (error) {
      lastError = error;
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
      }
    } finally {
      client.close(force: true);
    }
  }
  throw HttpException('feed fetch failed: $lastError');
}

/// يحلل XML رابط بودكاست إلى حلقاته ذات الصوت المباشر.
/// يقبل RSS وAtom، و`enclosure` بأي ترتيب خصائص واقتباس
/// مفرد أو مزدوج، و`media:content`، ورابط حلقة صوتياً
/// صريحاً. حلقة بلا صوت مباشر تتجاوز، فلا زر ميت.
List<PodcastEpisode> parsePodcastFeed(
  String xml, {
  int limit = 1000,
  String? titleContains,
}) {
  final List<PodcastEpisode> episodes = <PodcastEpisode>[];
  final Set<String> seenAudioUrls = <String>{};
  final RegExp itemPattern = RegExp(
    r'<(item|entry)[\s>](.*?)</\1>',
    dotAll: true,
  );
  for (final RegExpMatch item in itemPattern.allMatches(xml)) {
    if (episodes.length >= limit) {
      break;
    }
    final String body = item.group(2) ?? '';
    final String? title =
        _tagText(body, 'title') ?? _tagText(body, 'itunes:title');
    final String? audioUrl = _audioUrl(body);
    if (title == null || title.isEmpty || audioUrl == null) {
      continue;
    }
    if (titleContains != null &&
        !normalizeArabicForMatch(title)
            .contains(normalizeArabicForMatch(titleContains))) {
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
        publishedLabel:
            _tagText(body, 'pubDate') ?? _tagText(body, 'published'),
      ),
    );
  }
  return episodes;
}

/// يحلل Atom RSS قناة يوتيوب إلى فيديوهاتها الأحدث
/// أولاً كما أعلنها يوتيوب، بمعرف كل فيديو وتاريخه
/// واسم قناته. [titleContains] تصفية عربية متسامحة.
List<YoutubeEpisode> parseYoutubeFeed(
  String xml, {
  String? titleContains,
}) {
  final List<YoutubeEpisode> episodes = <YoutubeEpisode>[];
  final Set<String> seenVideoIds = <String>{};
  final String? channelName = _authorName(xml);
  final RegExp entryPattern = RegExp(r'<entry[\s>](.*?)</entry>', dotAll: true);
  for (final RegExpMatch entry in entryPattern.allMatches(xml)) {
    final String body = entry.group(1) ?? '';
    final String? videoId = _tagText(body, 'yt:videoId') ??
        RegExp(r'watch\?v=([A-Za-z0-9_-]{11})').firstMatch(body)?.group(1);
    final String? title = _tagText(body, 'title');
    if (videoId == null || title == null || title.isEmpty) {
      continue;
    }
    if (titleContains != null &&
        !normalizeArabicForMatch(title)
            .contains(normalizeArabicForMatch(titleContains))) {
      continue;
    }
    if (!seenVideoIds.add(videoId)) {
      continue;
    }
    episodes.add(
      YoutubeEpisode(
        title: title,
        videoId: videoId,
        publishedLabel:
            _tagText(body, 'published') ?? _tagText(body, 'updated'),
        channelName: _authorName(body) ?? channelName,
      ),
    );
  }
  return episodes;
}

String? _authorName(String xml) {
  final String? author =
      RegExp('<author>(.*?)</author>', dotAll: true).firstMatch(xml)?.group(1);
  return author == null ? null : _tagText(author, 'name');
}

/// تطبيع عربي للمطابقة وحدها لا للعرض: يحذف التشكيل
/// والتطويل ويوحد الهمزات والألف المقصورة والتاء
/// المربوطة، فتطابق «أحمد العربي» عنواناً كتب «احمد
/// العربى» أو مشكلاً، وهو سبب خفاء حلقات ضيف سابقاً.
String normalizeArabicForMatch(String text) {
  return text
      .replaceAll(RegExp('[ً-ٰٟـ]'), '')
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase();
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

/// رابط الصوت المباشر من حلقة، بكل صوره المنشورة:
/// `enclosure` ثم `media:content` ثم رابط Atom بصفة
/// enclosure ثم `<link>` صوتي صريح الامتداد.
String? _audioUrl(String body) {
  for (final RegExp pattern in <RegExp>[
    RegExp(
      r'''<enclosure[^>]*\burl\s*=\s*(?:"([^"]+)"|'([^']+)')''',
      caseSensitive: false,
    ),
    RegExp(
      r'''<media:content[^>]*\burl\s*=\s*(?:"([^"]+)"|'([^']+)')''',
      caseSensitive: false,
    ),
    RegExp(
      r'''<link[^>]*\brel\s*=\s*["']enclosure["'][^>]*\bhref\s*=\s*(?:"([^"]+)"|'([^']+)')''',
      caseSensitive: false,
    ),
    RegExp(
      r'''<link[^>]*\bhref\s*=\s*(?:"([^"]+\.(?:mp3|m4a|aac|ogg|opus)(?:\?[^"]*)?)"|'([^']+\.(?:mp3|m4a|aac|ogg|opus)(?:\?[^']*)?)')''',
      caseSensitive: false,
    ),
  ]) {
    final RegExpMatch? match = pattern.firstMatch(body);
    final String? raw = match?.group(1) ?? match?.group(2);
    if (raw != null) {
      final String url = _decodeXml(raw).trim();
      if (url.startsWith('https://') || url.startsWith('http://')) {
        return url;
      }
    }
  }
  final String? link = _tagText(body, 'link');
  if (link != null &&
      RegExp(r'\.(mp3|m4a|aac|ogg|opus)(\?|$)', caseSensitive: false)
          .hasMatch(link)) {
    return link;
  }
  return null;
}

String _decodeXml(String raw) {
  String text = raw.trim();
  final RegExp cdata = RegExp(r'<!\[CDATA\[(.*?)\]\]>', dotAll: true);
  text = text.replaceAllMapped(
    cdata,
    (Match match) => match.group(1) ?? '',
  );
  text = text.replaceAllMapped(
    RegExp('&#x([0-9a-fA-F]+);'),
    (Match match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)),
  );
  text = text.replaceAllMapped(
    RegExp(r'&#(\d+);'),
    (Match match) => String.fromCharCode(int.parse(match.group(1)!)),
  );
  return text
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&apos;', "'")
      .replaceAll('&nbsp;', ' ');
}
