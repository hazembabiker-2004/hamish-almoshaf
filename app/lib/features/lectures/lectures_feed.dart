/// مزامنة حية مع المصدر: بودكاست RSS وقنوات يوتيوب وقوائمها.
///
/// السبب الجذري لخطأ «جديد القناة» في أغلب الشيوخ
/// (مقاس حياً 2026-12-31): خدمة RSS يوتيوب
/// (`feeds/videos.xml`) ترد 503 لكل قناة وقائمة بلا
/// استثناء، فكان كل مدخل حي يموت عندها رغم سلامة
/// القنوات. العلاج جذري متعدد البدائل بلا مفتاح API:
/// صفحة قائمة «كل المحمّلات» الرسمية للقناة (UU) أولاً
/// وهي الأحدث أولاً وتشمل الشورتس، ثم RSS إن عاد، ثم
/// صفحة فيديوهات القناة، ثم بحث القناة الداخلي لحلقات
/// شيخ في قناة عامة (طيبة/فاهم) إن لم تظهر في أحدث
/// مئة. معرف القناة موثق في الكتالوج فلا حل مقبض من
/// صفحة ضخمة كل مرة. قوائم تشغيل القناة كلها من صفحة
/// قوائمها الرسمية، وفيديوهات أي قائمة من صفحتها
/// الرسمية، فكل قائمة وفيديو جديد يظهر تلقائياً.
///
/// الفشل رشيق: آخر جلب ناجح محفوظ دائماً على الجهاز
/// ويعرض فوراً ثم يحدث في الخلفية، وإن تعذر الجلب بقي
/// المعروض كما هو بلا رسالة خطأ، وإعادة المحاولة
/// بتراجع متدرج عند 429/5xx والمهلات. الجديد الفعلي
/// يحسب بمقارنة المعرفات بآخر ما شوهد، وأول جلب يبذر
/// الأساس صامتاً فلا إشعار عن قديم.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حلقة بودكاست واحدة من رابط RSS.
final class PodcastEpisode {
  const PodcastEpisode({
    required this.title,
    required this.audioUrl,
    this.durationLabel,
    this.publishedLabel,
    this.imageUrl,
    this.guid,
  });

  factory PodcastEpisode.fromJson(Map<String, Object?> json) {
    return PodcastEpisode(
      title: json['title'] as String? ?? '',
      audioUrl: json['audioUrl'] as String? ?? '',
      durationLabel: json['durationLabel'] as String?,
      publishedLabel: json['publishedLabel'] as String?,
      imageUrl: json['imageUrl'] as String?,
      guid: json['guid'] as String?,
    );
  }

  final String title;

  /// رابط الصوت المباشر من عنصر enclosure في الرابط.
  final String audioUrl;

  /// مدة الحلقة كما أعلنها الرابط، إن أعلنها.
  final String? durationLabel;

  /// تاريخ نشرها كما أعلنه الرابط، إن أعلنه.
  final String? publishedLabel;

  /// صورة الحلقة أو البودكاست كما أعلنها الرابط.
  final String? imageUrl;

  /// معرف الحلقة الثابت في الرابط إن أعلنه.
  final String? guid;

  /// مفتاح كشف الجديد: guid الثابت وإلا رابط الصوت.
  String get id => (guid != null && guid!.isNotEmpty) ? guid! : audioUrl;

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'audioUrl': audioUrl,
        'durationLabel': durationLabel,
        'publishedLabel': publishedLabel,
        'imageUrl': imageUrl,
        'guid': guid,
      };
}

/// فيديو واحد من قناة يوتيوب أو قائمة تشغيلها.
final class YoutubeEpisode {
  const YoutubeEpisode({
    required this.title,
    required this.videoId,
    this.publishedLabel,
    this.channelName,
    this.durationLabel,
  });

  factory YoutubeEpisode.fromJson(Map<String, Object?> json) {
    return YoutubeEpisode(
      title: json['title'] as String? ?? '',
      videoId: json['videoId'] as String? ?? '',
      publishedLabel: json['publishedLabel'] as String?,
      channelName: json['channelName'] as String?,
      durationLabel: json['durationLabel'] as String?,
    );
  }

  final String title;

  /// معرف الفيديو ليعرض بمشغل يوتيوب الرسمي مضمناً.
  final String videoId;

  /// تاريخ نشره أو «قبل كذا» كما أعلنته القناة.
  final String? publishedLabel;

  /// اسم القناة نسبةً لصاحبها إن أعلن.
  final String? channelName;

  /// مدته كما أعلنتها القناة إن أعلنت.
  final String? durationLabel;

  /// رابط المشاهدة عند المصدر.
  String get watchUrl => 'https://www.youtube.com/watch?v=$videoId';

  /// مصغرته الرسمية من يوتيوب نفسه.
  String get thumbnailUrl => 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'videoId': videoId,
        'publishedLabel': publishedLabel,
        'channelName': channelName,
        'durationLabel': durationLabel,
      };
}

/// قائمة تشغيل واحدة من صفحة قوائم القناة الرسمية.
final class YoutubePlaylist {
  const YoutubePlaylist({
    required this.playlistId,
    required this.title,
    this.videoCountLabel,
    this.thumbnailVideoId,
  });

  factory YoutubePlaylist.fromJson(Map<String, Object?> json) {
    return YoutubePlaylist(
      playlistId: json['playlistId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      videoCountLabel: json['videoCountLabel'] as String?,
      thumbnailVideoId: json['thumbnailVideoId'] as String?,
    );
  }

  final String playlistId;
  final String title;

  /// «13 فيديو» كما أعلنتها القناة إن أعلنت.
  final String? videoCountLabel;

  /// فيديو مصغرة القائمة إن أعلن.
  final String? thumbnailVideoId;

  String? get thumbnailUrl => thumbnailVideoId == null
      ? null
      : 'https://i.ytimg.com/vi/$thumbnailVideoId/hqdefault.jpg';

  Map<String, Object?> toJson() => <String, Object?>{
        'playlistId': playlistId,
        'title': title,
        'videoCountLabel': videoCountLabel,
        'thumbnailVideoId': thumbnailVideoId,
      };
}

/// نتيجة مزامنة واحدة: العناصر وهل هي من آخر ناجح
/// محفوظ، وما هو جديد فعلياً منذ آخر مشاهدة.
final class FeedSyncResult<T> {
  const FeedSyncResult({
    required this.items,
    required this.fromCache,
    this.newItems = const [],
    this.syncedAt,
  });

  final List<T> items;

  /// true إن عرض آخر جلب ناجح محفوظ ريثما يحدث أو
  /// لأن الجلب الجديد تعذر، فلا شاشة فارغة ولا خطأ.
  final bool fromCache;

  /// عناصر لم تشاهد من قبل؛ فارغة في أول جلب أبداً.
  final List<T> newItems;

  /// وقت آخر جلب ناجح لهذه العناصر.
  final DateTime? syncedAt;
}

/// قناة إبلاغ الأصلي بما شوهد حتى لا يكرر إشعاراً عن
/// جديد رآه المستخدم داخل التطبيق. تعذرها صامت.
const MethodChannel _syncChannel =
    MethodChannel('app.hamishalmushaf.quran/lectures_sync');

final Map<String, Future<Object?>> _inFlight = <String, Future<Object?>>{};

String _cacheKey(String sourceKey) =>
    'hamish_lectures_cache_v1_${_stableHash(sourceKey)}';
String _seenKey(String sourceKey) =>
    'hamish_lectures_seen_v1_${_stableHash(sourceKey)}';

/// بصمة ثابتة قصيرة لمفتاح مصدر، لا أمنية.
String _stableHash(String text) {
  int hash = 0x811c9dc5;
  for (final int unit in text.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

Future<({List<Map<String, Object?>> items, DateTime? at})?> _readCache(
  String sourceKey,
) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_cacheKey(sourceKey));
    if (raw == null) {
      return null;
    }
    final Object? decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) {
      return null;
    }
    final Object? items = decoded['items'];
    if (items is! List<Object?>) {
      return null;
    }
    return (
      items: <Map<String, Object?>>[
        for (final Object? item in items)
          if (item is Map<String, Object?>) item,
      ],
      at: DateTime.tryParse(decoded['at'] as String? ?? ''),
    );
  } on Object {
    return null;
  }
}

Future<void> _writeCache(
  String sourceKey,
  List<Map<String, Object?>> items,
) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey(sourceKey),
      jsonEncode(<String, Object?>{
        'at': DateTime.now().toIso8601String(),
        'items': items,
      }),
    );
  } on Object {
    // كاش تعذر لا يمنع العرض الحي أبداً.
  }
}

/// يحسب الجديد الفعلي ويبذر/يحدث مجموعة المشاهد.
/// أول مرة: لا جديد أبداً مهما كثرت العناصر.
Future<List<String>> _recordSeen(
  String sourceKey,
  List<String> ids,
) async {
  try {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String>? seen = prefs.getStringList(_seenKey(sourceKey));
    final List<String> fresh = seen == null
        ? const <String>[]
        : <String>[
            for (final String id in ids)
              if (!seen.contains(id)) id,
          ];
    // نحتفظ بآخر 400 معرف حتى لا ينمو المخزن بلا حد،
    // وهي أضعاف ما يعرضه أي مصدر في جلب واحد.
    final List<String> merged = <String>{...ids, ...?seen}.take(400).toList();
    await prefs.setStringList(_seenKey(sourceKey), merged);
    unawaited(
      _syncChannel.invokeMethod<bool>(
        'markSeen',
        <String, Object?>{'sourceId': sourceKey, 'ids': ids},
      ).catchError((Object _) => false),
    );
    return fresh;
  } on Object {
    return const <String>[];
  }
}

/// مزامنة عامة: كاش فوري مع تحديث خلفي، أو جلب مباشر
/// عند الفرض/غياب الكاش، وآخر ناجح بديلاً عند الفشل.
Future<FeedSyncResult<T>> _sync<T>({
  required String sourceKey,
  required bool forceRefresh,
  required Future<List<T>> Function() fetch,
  required Map<String, Object?> Function(T item) toJson,
  required T Function(Map<String, Object?> json) fromJson,
  required String Function(T item) idOf,
  bool allowEmpty = false,
}) async {
  final ({List<Map<String, Object?>> items, DateTime? at})? cached =
      await _readCache(sourceKey);
  final List<T>? cachedItems =
      cached?.items.map(fromJson).toList(growable: false);

  Future<FeedSyncResult<T>> refresh() async {
    final List<T> items = await fetch();
    if (items.isEmpty && !allowEmpty) {
      throw const FormatException('feed has no items');
    }
    await _writeCache(sourceKey, items.map(toJson).toList());
    final List<String> freshIds =
        await _recordSeen(sourceKey, items.map(idOf).toList());
    return FeedSyncResult<T>(
      items: items,
      fromCache: false,
      newItems: <T>[
        for (final T item in items)
          if (freshIds.contains(idOf(item))) item,
      ],
      syncedAt: DateTime.now(),
    );
  }

  if (!forceRefresh && cachedItems != null) {
    // عرض فوري لآخر ناجح وتحديث صامت في الخلفية؛
    // الفتح التالي يرى الأحدث، و«مزامنة الآن» تفرضه.
    if (!_inFlight.containsKey(sourceKey)) {
      final Future<Object?> job = refresh()
          .then<Object?>((FeedSyncResult<T> r) => r)
          .catchError((Object _) => null)
          .whenComplete(() => _inFlight.remove(sourceKey));
      _inFlight[sourceKey] = job;
      unawaited(job);
    }
    return FeedSyncResult<T>(
      items: cachedItems,
      fromCache: true,
      syncedAt: cached?.at,
    );
  }
  try {
    return await refresh();
  } on Object {
    if (cachedItems != null) {
      return FeedSyncResult<T>(
        items: cachedItems,
        fromCache: true,
        syncedAt: cached?.at,
      );
    }
    rethrow;
  }
}

/// يجلب رابط البودكاست وحلقاته كلها الأحدث أولاً كما
/// هي فيه. [titleContains] يصفّي بودكاستاً مشتركاً إلى
/// حلقات شيخ بعينه بمطابقة عربية متسامحة.
Future<FeedSyncResult<PodcastEpisode>> fetchPodcastFeedResult(
  String feedUrl, {
  String? sourceId,
  int limit = 1000,
  String? titleContains,
  bool forceRefresh = false,
}) {
  return _sync<PodcastEpisode>(
    sourceKey: sourceId ?? 'podcast|$feedUrl|${titleContains ?? ''}',
    forceRefresh: forceRefresh,
    fetch: () async {
      final String xml = await _fetchText(feedUrl);
      return parsePodcastFeed(xml, limit: limit, titleContains: titleContains);
    },
    toJson: (PodcastEpisode e) => e.toJson(),
    fromJson: PodcastEpisode.fromJson,
    idOf: (PodcastEpisode e) => e.id,
  );
}

Future<List<PodcastEpisode>> fetchPodcastEpisodes(
  String feedUrl, {
  String? sourceId,
  int limit = 1000,
  String? titleContains,
  bool forceRefresh = false,
}) async {
  final FeedSyncResult<PodcastEpisode> result = await fetchPodcastFeedResult(
    feedUrl,
    sourceId: sourceId,
    limit: limit,
    titleContains: titleContains,
    forceRefresh: forceRefresh,
  );
  return result.items;
}

/// يجلب أحدث فيديوهات قناة يوتيوب ببدائل متتابعة حتى
/// ينجح واحد: قائمة كل المحمّلات UU الرسمية، ثم RSS
/// القناة، ثم صفحة فيديوهاتها، وبحثها الداخلي عند
/// تصفية شيخ في قناة عامة. [channelId] الموثق في
/// الكتالوج يغني عن حل المقبض.
Future<FeedSyncResult<YoutubeEpisode>> fetchYoutubeFeedResult(
  String channelUrl, {
  String? sourceId,
  String? channelId,
  String? titleContains,
  bool forceRefresh = false,
}) {
  return _sync<YoutubeEpisode>(
    sourceKey: sourceId ?? 'youtube|$channelUrl|${titleContains ?? ''}',
    forceRefresh: forceRefresh,
    fetch: () => _fetchYoutubeEpisodesLive(
      channelUrl,
      channelId: channelId,
      titleContains: titleContains,
    ),
    toJson: (YoutubeEpisode e) => e.toJson(),
    fromJson: YoutubeEpisode.fromJson,
    idOf: (YoutubeEpisode e) => e.videoId,
  );
}

Future<List<YoutubeEpisode>> fetchYoutubeEpisodes(
  String channelUrl, {
  String? sourceId,
  String? channelId,
  String? titleContains,
  bool forceRefresh = false,
}) async {
  final FeedSyncResult<YoutubeEpisode> result = await fetchYoutubeFeedResult(
    channelUrl,
    sourceId: sourceId,
    channelId: channelId,
    titleContains: titleContains,
    forceRefresh: forceRefresh,
  );
  return result.items;
}

Future<List<YoutubeEpisode>> _fetchYoutubeEpisodesLive(
  String channelUrl, {
  String? channelId,
  String? titleContains,
}) async {
  final String id = channelId ?? await _resolveChannelId(channelUrl);
  Object? lastError;
  List<YoutubeEpisode> filtered(List<YoutubeEpisode> all) {
    if (titleContains == null) {
      return all;
    }
    final String needle = normalizeArabicForMatch(titleContains);
    return <YoutubeEpisode>[
      for (final YoutubeEpisode e in all)
        if (normalizeArabicForMatch(e.title).contains(needle)) e,
    ];
  }

  // 1) قائمة كل المحمّلات الرسمية: الأحدث أولاً حتى
  // مئة فيديو في الصفحة، وكل جديد يدخلها تلقائياً.
  try {
    final String html = await _fetchText(
      'https://www.youtube.com/playlist?list=UU${id.substring(2)}',
      youtubePage: true,
    );
    final List<YoutubeEpisode> all = parseYoutubePage(html);
    final List<YoutubeEpisode> result = filtered(all);
    if (result.isNotEmpty && (titleContains == null || result.length >= 10)) {
      return result;
    }
    if (result.isNotEmpty) {
      // حلقات شيخ قليلة في أحدث مئة (أمجد في فاهم):
      // نكملها من بحث القناة الداخلي باسمه.
      final List<YoutubeEpisode> searched =
          await _searchChannel(channelUrl, id, titleContains!);
      final Set<String> seen = result.map((e) => e.videoId).toSet();
      return <YoutubeEpisode>[
        ...result,
        for (final YoutubeEpisode e in searched)
          if (seen.add(e.videoId)) e,
      ];
    }
    if (all.isNotEmpty && titleContains != null) {
      final List<YoutubeEpisode> searched =
          await _searchChannel(channelUrl, id, titleContains);
      if (searched.isNotEmpty) {
        return searched;
      }
    }
  } on Object catch (error) {
    lastError = error;
  }
  // 2) RSS القناة الرسمي إن عادت خدمته (503 في
  // 2026-12-31 لكل القنوات، وهو أصل الخطأ).
  try {
    final String xml = await _fetchText(
      'https://www.youtube.com/feeds/videos.xml?channel_id=$id',
      attempts: 1,
    );
    final List<YoutubeEpisode> result =
        parseYoutubeFeed(xml, titleContains: titleContains);
    if (result.isNotEmpty) {
      return result;
    }
  } on Object catch (error) {
    lastError = error;
  }
  // 3) صفحة فيديوهات القناة الرسمية.
  try {
    final String html = await _fetchText(
      'https://www.youtube.com/channel/$id/videos',
      youtubePage: true,
    );
    final List<YoutubeEpisode> result = filtered(parseYoutubePage(html));
    if (result.isNotEmpty) {
      return result;
    }
  } on Object catch (error) {
    lastError = error;
  }
  // 4) بحث القناة الداخلي أخيراً عند التصفية.
  if (titleContains != null) {
    final List<YoutubeEpisode> searched =
        await _searchChannel(channelUrl, id, titleContains);
    if (searched.isNotEmpty) {
      return searched;
    }
  }
  throw FormatException('youtube channel has no videos: $lastError');
}

/// بحث داخل القناة نفسها باسم الشيخ من صفحتها الرسمية.
Future<List<YoutubeEpisode>> _searchChannel(
  String channelUrl,
  String channelId,
  String query,
) async {
  final String base = channelUrl.contains('/@')
      ? channelUrl
      : 'https://www.youtube.com/channel/$channelId';
  try {
    final String html = await _fetchText(
      '$base/search?query=${Uri.encodeQueryComponent(query)}',
      youtubePage: true,
    );
    final List<YoutubeEpisode> all = parseYoutubePage(html);
    final String needle = normalizeArabicForMatch(query);
    final List<YoutubeEpisode> matching = <YoutubeEpisode>[
      for (final YoutubeEpisode e in all)
        if (normalizeArabicForMatch(e.title).contains(needle)) e,
    ];
    // نتائج بحث القناة كلها مطابقة لاستعلامها ولو في
    // الوصف، فإن خلت العناوين من الاسم عرضت كما هي.
    return matching.isNotEmpty ? matching : all;
  } on Object {
    return const <YoutubeEpisode>[];
  }
}

/// فيديوهات قائمة تشغيل واحدة من صفحتها الرسمية،
/// فكل فيديو يضاف إليها يظهر تلقائياً، وكلها تشغل
/// مضمنة واحداً واحداً أو تباعاً بمشغل القائمة.
Future<FeedSyncResult<YoutubeEpisode>> fetchPlaylistEpisodesResult(
  String playlistId, {
  bool forceRefresh = false,
}) {
  return _sync<YoutubeEpisode>(
    sourceKey: 'playlist|$playlistId',
    forceRefresh: forceRefresh,
    fetch: () async {
      try {
        final String html = await _fetchText(
          'https://www.youtube.com/playlist?list=$playlistId',
          youtubePage: true,
        );
        final List<YoutubeEpisode> episodes = parseYoutubePage(html);
        if (episodes.isNotEmpty) {
          return episodes;
        }
      } on Object {
        // RSS القائمة بديل أخير.
      }
      final String xml = await _fetchText(
        'https://www.youtube.com/feeds/videos.xml?playlist_id=$playlistId',
        attempts: 1,
      );
      return parseYoutubeFeed(xml);
    },
    toJson: (YoutubeEpisode e) => e.toJson(),
    fromJson: YoutubeEpisode.fromJson,
    idOf: (YoutubeEpisode e) => e.videoId,
  );
}

Future<List<YoutubeEpisode>> fetchPlaylistEpisodes(
  String playlistId, {
  bool forceRefresh = false,
}) async {
  final FeedSyncResult<YoutubeEpisode> result =
      await fetchPlaylistEpisodesResult(
    playlistId,
    forceRefresh: forceRefresh,
  );
  return result.items;
}

/// كل قوائم تشغيل القناة من صفحة قوائمها الرسمية،
/// فأي قائمة جديدة تنشأ تظهر تلقائياً. قناة بلا قوائم
/// تعيد فارغاً بصدق لا خطأ.
Future<FeedSyncResult<YoutubePlaylist>> fetchChannelPlaylistsResult(
  String channelUrl, {
  String? sourceId,
  String? channelId,
  bool forceRefresh = false,
}) {
  return _sync<YoutubePlaylist>(
    sourceKey: 'playlists|${sourceId ?? channelUrl}',
    forceRefresh: forceRefresh,
    allowEmpty: true,
    fetch: () async {
      final String id = channelId ?? await _resolveChannelId(channelUrl);
      final String html = await _fetchText(
        'https://www.youtube.com/channel/$id/playlists',
        youtubePage: true,
      );
      return parseYoutubePlaylistsPage(html);
    },
    toJson: (YoutubePlaylist p) => p.toJson(),
    fromJson: YoutubePlaylist.fromJson,
    idOf: (YoutubePlaylist p) => p.playlistId,
  );
}

Future<List<YoutubePlaylist>> fetchChannelPlaylists(
  String channelUrl, {
  String? sourceId,
  String? channelId,
  bool forceRefresh = false,
}) async {
  final FeedSyncResult<YoutubePlaylist> result =
      await fetchChannelPlaylistsResult(
    channelUrl,
    sourceId: sourceId,
    channelId: channelId,
    forceRefresh: forceRefresh,
  );
  return result.items;
}

final Map<String, String> _channelIdCache = <String, String>{};

Future<String> _resolveChannelId(String channelUrl) async {
  final String? cached = _channelIdCache[channelUrl];
  if (cached != null) {
    return cached;
  }
  final RegExpMatch? direct =
      RegExp('/channel/(UC[A-Za-z0-9_-]{22})').firstMatch(channelUrl);
  final String? id = direct?.group(1) ??
      extractYoutubeChannelId(
        await _fetchText(channelUrl, youtubePage: true),
      );
  if (id == null) {
    throw const FormatException('youtube channel id not found');
  }
  _channelIdCache[channelUrl] = id;
  return id;
}

/// يستخرج معرف القناة من صفحتها الرسمية بترتيب ثقة:
/// og:url ثم الرابط القانوني ثم browseId. لا نمط
/// `channelId` العام فقد يلتقط قناة مقترحة في الصفحة
/// فيجلب جديد قناة غيرها، وهو خطأ صامت خطير.
String? extractYoutubeChannelId(String html) {
  for (final RegExp pattern in <RegExp>[
    RegExp(
      r'property="og:url"\s+content="https://www\.youtube\.com/channel/(UC[A-Za-z0-9_-]{22})"',
    ),
    RegExp(
      r'<link rel="canonical" href="https://www\.youtube\.com/channel/(UC[A-Za-z0-9_-]{22})"',
    ),
    RegExp(r'"browseId"\s*:\s*"(UC[A-Za-z0-9_-]{22})"'),
    RegExp(r'"externalId"\s*:\s*"(UC[A-Za-z0-9_-]{22})"'),
  ]) {
    final String? id = pattern.firstMatch(html)?.group(1);
    if (id != null) {
      return id;
    }
  }
  return null;
}

/// جلب نصي بترويسات متصفح ومهلات رحبة وإعادة محاولة
/// بتراجع عند 429/5xx وأعطال الشبكة، وفك ترميز بحسب
/// ترويسة الخادم، وسقف حجم يحمي الذاكرة.
Future<String> _fetchText(
  String url, {
  bool youtubePage = false,
  int attempts = 3,
}) async {
  Object? lastError;
  for (int attempt = 0; attempt < attempts; attempt++) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..autoUncompress = true;
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url));
      request.followRedirects = true;
      request.maxRedirects = 8;
      request.headers.set(
        HttpHeaders.userAgentHeader,
        youtubePage
            ? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                'AppleWebKit/537.36 (KHTML, like Gecko) '
                'Chrome/126.0 Safari/537.36'
            : 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 '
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
        final bool retryable =
            response.statusCode == 429 || response.statusCode >= 500;
        await response.drain<void>().catchError((Object _) {});
        throw _FetchException(response.statusCode, retryable: retryable);
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk
          in response.timeout(const Duration(seconds: 60))) {
        bytes.addAll(chunk);
        if (bytes.length > 10 * 1024 * 1024) {
          throw const FormatException('feed too large');
        }
      }
      final String? charset = response.headers.contentType?.charset;
      if (charset != null &&
          (charset.toLowerCase().contains('8859') ||
              charset.toLowerCase().contains('windows'))) {
        return latin1.decode(bytes);
      }
      return utf8.decode(bytes, allowMalformed: true);
    } on Object catch (error) {
      lastError = error;
      final bool retryable = error is! _FetchException || error.retryable;
      if (!retryable || attempt == attempts - 1) {
        break;
      }
      await Future<void>.delayed(
        Duration(milliseconds: attempt == 0 ? 700 : 2200),
      );
    } finally {
      client.close(force: true);
    }
  }
  throw HttpException('feed fetch failed: $lastError', uri: Uri.parse(url));
}

final class _FetchException implements Exception {
  const _FetchException(this.statusCode, {required this.retryable});
  final int statusCode;
  final bool retryable;
  @override
  String toString() => 'HTTP $statusCode';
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
  final String? feedImage = _imageUrl(xml.split('<item').first);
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
        imageUrl: _imageUrl(body) ?? feedImage,
        guid: _tagText(body, 'guid') ?? _tagText(body, 'id'),
      ),
    );
  }
  return episodes;
}

String? _imageUrl(String body) {
  for (final RegExp pattern in <RegExp>[
    RegExp(
      r'''<itunes:image[^>]*\bhref\s*=\s*(?:"([^"]+)"|'([^']+)')''',
      caseSensitive: false,
    ),
    RegExp(
      r'''<media:thumbnail[^>]*\burl\s*=\s*(?:"([^"]+)"|'([^']+)')''',
      caseSensitive: false,
    ),
  ]) {
    final RegExpMatch? match = pattern.firstMatch(body);
    final String? raw = match?.group(1) ?? match?.group(2);
    if (raw != null && raw.startsWith('http')) {
      return _decodeXml(raw).trim();
    }
  }
  return null;
}

/// يحلل Atom RSS قناة/قائمة يوتيوب إلى فيديوهاتها.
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

/// يحلل صفحة يوتيوب الرسمية (قناة/قائمة/بحث) من
/// بياناتها المدمجة المعلنة `ytInitialData` وحدها:
/// فيديوهات وشورتس بعناوينها ومعرفاتها بترتيب الصفحة
/// نفسه، بلا واجهة داخلية وبلا مفتاح.
List<YoutubeEpisode> parseYoutubePage(String html) {
  final Object? data = _ytInitialData(html);
  if (data == null) {
    return const <YoutubeEpisode>[];
  }
  final List<YoutubeEpisode> episodes = <YoutubeEpisode>[];
  final Set<String> seen = <String>{};
  void add(YoutubeEpisode? episode) {
    if (episode != null &&
        episode.title.isNotEmpty &&
        seen.add(episode.videoId)) {
      episodes.add(episode);
    }
  }

  void walk(Object? node) {
    if (node is Map<String, Object?>) {
      final Object? lockup = node['lockupViewModel'];
      if (lockup is Map<String, Object?>) {
        final String? type = lockup['contentType'] as String?;
        if (type == 'LOCKUP_CONTENT_TYPE_VIDEO' ||
            type == 'LOCKUP_CONTENT_TYPE_SHORT') {
          add(_episodeFromLockup(lockup));
        }
      }
      final Object? shorts = node['shortsLockupViewModel'];
      if (shorts is Map<String, Object?>) {
        add(_episodeFromShorts(shorts));
      }
      for (final String key in <String>[
        'videoRenderer',
        'playlistVideoRenderer',
        'gridVideoRenderer',
      ]) {
        final Object? renderer = node[key];
        if (renderer is Map<String, Object?>) {
          add(_episodeFromRenderer(renderer));
        }
      }
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(data);
  return episodes;
}

/// كل قوائم تشغيل القناة من صفحة قوائمها الرسمية.
List<YoutubePlaylist> parseYoutubePlaylistsPage(String html) {
  final Object? data = _ytInitialData(html);
  if (data == null) {
    return const <YoutubePlaylist>[];
  }
  final List<YoutubePlaylist> playlists = <YoutubePlaylist>[];
  final Set<String> seen = <String>{};
  void walk(Object? node) {
    if (node is Map<String, Object?>) {
      final Object? lockup = node['lockupViewModel'];
      if (lockup is Map<String, Object?>) {
        final String? type = lockup['contentType'] as String?;
        final String? playlistId = lockup['contentId'] as String?;
        if ((type == 'LOCKUP_CONTENT_TYPE_PLAYLIST' ||
                type == 'LOCKUP_CONTENT_TYPE_PODCAST') &&
            playlistId != null &&
            RegExp(r'^[A-Za-z0-9_-]{10,64}$').hasMatch(playlistId) &&
            seen.add(playlistId)) {
          final String title = _lockupTitle(lockup);
          if (title.isNotEmpty) {
            playlists.add(
              YoutubePlaylist(
                playlistId: playlistId,
                title: title,
                videoCountLabel: _badgeText(lockup, contains: 'فيديو'),
                thumbnailVideoId: _thumbnailVideoId(lockup),
              ),
            );
          }
        }
      }
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(data);
  return playlists;
}

/// يستخرج كائن ytInitialData متوازن الأقواس مع احترام
/// النصوص، فلا يقطع عند أول `};` داخل عنوان.
Object? _ytInitialData(String html) {
  final int marker = html.indexOf('var ytInitialData = ');
  if (marker < 0) {
    return null;
  }
  final int start = html.indexOf('{', marker);
  if (start < 0) {
    return null;
  }
  int depth = 0;
  bool inString = false;
  bool escaped = false;
  for (int i = start; i < html.length; i++) {
    final String ch = html[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (ch == r'\') {
        escaped = true;
      } else if (ch == '"') {
        inString = false;
      }
      continue;
    }
    if (ch == '"') {
      inString = true;
    } else if (ch == '{') {
      depth++;
    } else if (ch == '}') {
      depth--;
      if (depth == 0) {
        try {
          return jsonDecode(html.substring(start, i + 1));
        } on Object {
          return null;
        }
      }
    }
  }
  return null;
}

String _cleanTitle(String title) => title
    .replaceAll(RegExp('[\u202A-\u202E\u2066-\u2069]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _lockupTitle(Map<String, Object?> lockup) {
  final Object? metadata = lockup['metadata'];
  if (metadata is Map<String, Object?>) {
    final Object? viewModel = metadata['lockupMetadataViewModel'];
    if (viewModel is Map<String, Object?>) {
      final Object? title = viewModel['title'];
      if (title is Map<String, Object?>) {
        return _cleanTitle(title['content'] as String? ?? '');
      }
    }
  }
  return '';
}

List<String> _lockupMetadataParts(Map<String, Object?> lockup) {
  final List<String> parts = <String>[];
  void walk(Object? node) {
    if (node is Map<String, Object?>) {
      final Object? rows = node['metadataRows'];
      if (rows is List<Object?>) {
        for (final Object? row in rows) {
          if (row is Map<String, Object?>) {
            final Object? metadataParts = row['metadataParts'];
            if (metadataParts is List<Object?>) {
              for (final Object? part in metadataParts) {
                if (part is Map<String, Object?>) {
                  final Object? text = part['text'];
                  if (text is Map<String, Object?>) {
                    final String? content = text['content'] as String?;
                    if (content != null && content.trim().isNotEmpty) {
                      parts.add(content.trim());
                    }
                  }
                }
              }
            }
          }
        }
        return;
      }
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(lockup['metadata']);
  return parts;
}

String? _badgeText(Map<String, Object?> lockup, {String? contains}) {
  String? found;
  void walk(Object? node) {
    if (found != null) {
      return;
    }
    if (node is Map<String, Object?>) {
      final Object? badge = node['thumbnailBadgeViewModel'];
      if (badge is Map<String, Object?>) {
        final String? text = badge['text'] as String?;
        if (text != null &&
            (contains == null
                ? RegExp(r'^\d+:\d{2}(:\d{2})?$').hasMatch(text.trim())
                : text.contains(contains))) {
          found = text.trim();
          return;
        }
      }
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(lockup['contentImage']);
  return found;
}

String? _thumbnailVideoId(Map<String, Object?> lockup) {
  String? found;
  void walk(Object? node) {
    if (found != null) {
      return;
    }
    if (node is String) {
      found = RegExp(r'i\.ytimg\.com/vi/([A-Za-z0-9_-]{11})/')
          .firstMatch(node)
          ?.group(1);
      return;
    }
    if (node is Map<String, Object?>) {
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(lockup['contentImage']);
  return found;
}

bool _looksLikePublished(String part) =>
    part.contains('قبل') ||
    part.contains('خلال') ||
    part.contains('منذ') ||
    part.contains('تم البث') ||
    part.contains('ago');

bool _looksLikeViews(String part) =>
    RegExp(r'^[\d.,٠-٩]+\s*(ألف|مليون|مشاهدة|views?)?$').hasMatch(part) ||
    part.contains('مشاهدة');

YoutubeEpisode? _episodeFromLockup(Map<String, Object?> lockup) {
  final String? videoId = lockup['contentId'] as String?;
  if (videoId == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) {
    return null;
  }
  final List<String> parts = _lockupMetadataParts(lockup);
  String? published;
  String? channel;
  for (final String part in parts) {
    if (_looksLikePublished(part)) {
      published ??= part;
    } else if (!_looksLikeViews(part) &&
        part != 'قائمة تشغيل' &&
        !part.contains('عرض قائمة')) {
      channel ??= part;
    }
  }
  return YoutubeEpisode(
    title: _lockupTitle(lockup),
    videoId: videoId,
    publishedLabel: published,
    channelName: channel,
    durationLabel: _badgeText(lockup),
  );
}

YoutubeEpisode? _episodeFromShorts(Map<String, Object?> shorts) {
  String? videoId;
  void walk(Object? node) {
    if (videoId != null) {
      return;
    }
    if (node is Map<String, Object?>) {
      final Object? endpoint = node['reelWatchEndpoint'];
      if (endpoint is Map<String, Object?>) {
        videoId = endpoint['videoId'] as String?;
        if (videoId != null) {
          return;
        }
      }
      for (final Object? value in node.values) {
        walk(value);
      }
    } else if (node is List<Object?>) {
      for (final Object? value in node) {
        walk(value);
      }
    }
  }

  walk(shorts['onTap']);
  if (videoId == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId!)) {
    return null;
  }
  String title = '';
  final Object? overlay = shorts['overlayMetadata'];
  if (overlay is Map<String, Object?>) {
    final Object? primary = overlay['primaryText'];
    if (primary is Map<String, Object?>) {
      title = primary['content'] as String? ?? '';
    }
  }
  if (title.isEmpty) {
    final String accessibility = shorts['accessibilityText'] as String? ?? '';
    title = accessibility.split(RegExp(r',\s*\d')).first;
  }
  return YoutubeEpisode(title: _cleanTitle(title), videoId: videoId!);
}

String _rendererText(Object? node) {
  if (node is Map<String, Object?>) {
    final String? simple = node['simpleText'] as String?;
    if (simple != null) {
      return simple;
    }
    final Object? runs = node['runs'];
    if (runs is List<Object?>) {
      return runs
          .map(
            (Object? run) =>
                run is Map<String, Object?> ? run['text'] as String? ?? '' : '',
          )
          .join();
    }
  }
  return '';
}

YoutubeEpisode? _episodeFromRenderer(Map<String, Object?> renderer) {
  final String? videoId = renderer['videoId'] as String?;
  if (videoId == null || !RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(videoId)) {
    return null;
  }
  final String channel = _rendererText(
    renderer['ownerText'] ?? renderer['shortBylineText'],
  );
  return YoutubeEpisode(
    title: _cleanTitle(_rendererText(renderer['title'])),
    videoId: videoId,
    publishedLabel: _rendererText(renderer['publishedTimeText']).isEmpty
        ? null
        : _rendererText(renderer['publishedTimeText']),
    channelName: channel.isEmpty ? null : channel,
    durationLabel: _rendererText(renderer['lengthText']).isEmpty
        ? null
        : _rendererText(renderer['lengthText']),
  );
}

/// تطبيع عربي للمطابقة وحدها لا للعرض: يحذف التشكيل
/// والتطويل ويوحد الهمزات والألف المقصورة والتاء
/// المربوطة، فتطابق «أحمد العربي» عنواناً كتب «احمد
/// العربى» أو مشكلاً.
String normalizeArabicForMatch(String text) {
  return text
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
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

/// رابط الصوت المباشر من حلقة، بكل صوره المنشورة.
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
