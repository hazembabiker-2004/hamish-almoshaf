/// اختبارات شريحة المحاضرات الدينية: ترتيب الدوائر كما هو
/// بلا تقسيم في الواجهة، سلامة الكتالوج الموثق ومصادره
/// وحقوقه، ربط أمجد سمير بالسور ذهاباً وعودة، تحليل
/// بودكاست RSS، وواجهة الدوائر واللوح السفلي.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';
import 'package:hamish_almushaf/features/lectures/lectures_feed.dart';
import 'package:hamish_almushaf/features/lectures/lectures_sync.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';

void main() {
  group('كتالوج المحاضرات', () {
    test('ترتيب المشايخ كما هو في قائمة واحدة', () {
      expect(lectureSheikhs.length, 22);
      expect(
        lectureSheikhs
            .take(9)
            .map((LectureSheikh sheikh) => sheikh.name)
            .toList(),
        <String>[
          'محمد سيد حاج',
          'محمد الأمين إسماعيل',
          'عبد الحي يوسف',
          'قسم الله عبد الغفار',
          'آدم إبراهيم الشين',
          'عصام الدين البشير',
          'مهران ماهر عثمان',
          'مصطفى عبد القادر',
          'مزمل فقيري',
        ],
      );
      expect(
        lectureSheikhs.take(9).every((LectureSheikh sheikh) => sheikh.sudanese),
        isTrue,
      );
      expect(
        lectureSheikhs
            .skip(9)
            .map((LectureSheikh sheikh) => sheikh.name)
            .toList(),
        <String>[
          'أمجد سمير',
          'العريفي',
          'عمر عبد الكافي',
          'المقدم',
          'محمد الغليظ',
          'أمير منير',
          'ياسر ممدوح',
          'علاء حامد',
          'سمير مصطفى',
          'أحمد العربي',
          'هشام عصمت',
          'سواعد الإخاء',
          'فاهم بودكاست',
        ],
      );
      expect(
        lectureSheikhs
            .skip(9)
            .every((LectureSheikh sheikh) => !sheikh.sudanese),
        isTrue,
      );
    });

    test('الحلقتان المختارتان بمعرفيهما المطلوبين', () {
      expect(featuredLectures.length, 2);
      expect(featuredLectures[0].youtubeId, 'I_zD5qxhk-I');
      expect(featuredLectures[1].youtubeId, 'Sszx7GLkWcg');
      expect(featuredLectures[1].surahNumber, 109);
    });

    test('كل محاضرة بمصدر وحقوق ورابط صالح لنوعها', () {
      final RegExp videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');
      final RegExp playlistId = RegExp(r'^[A-Za-z0-9_-]{10,64}$');
      final Set<String> ids = <String>{};
      final List<Lecture> all = <Lecture>[
        for (final LectureSheikh sheikh in lectureSheikhs)
          ...orderedLecturesForSheikh(sheikh),
        ...featuredLectures,
      ];
      for (final LectureSheikh sheikh in lectureSheikhs) {
        expect(sheikh.lectures, isNotEmpty, reason: sheikh.name);
        expect(sheikh.sourceUrl, startsWith('https://'), reason: sheikh.name);
        expect(sheikh.sourceLabel, isNotEmpty, reason: sheikh.name);
      }
      for (final Lecture lecture in all) {
        expect(ids.add(lecture.id), isTrue, reason: 'معرف مكرر ${lecture.id}');
        expect(lecture.title, isNotEmpty, reason: lecture.id);
        expect(lecture.sourceLabel, isNotEmpty, reason: lecture.id);
        expect(lecture.rightsNote, isNotEmpty, reason: lecture.id);
        switch (lecture.kind) {
          case LectureKind.audio:
          case LectureKind.podcastFeed:
          case LectureKind.youtubeFeed:
          case LectureKind.sourcePage:
            expect(lecture.url, startsWith('https://'), reason: lecture.id);
          case LectureKind.video:
            expect(
              videoId.hasMatch(lecture.youtubeId ?? ''),
              isTrue,
              reason: lecture.id,
            );
          case LectureKind.playlist:
            expect(
              playlistId.hasMatch(lecture.playlistId ?? ''),
              isTrue,
              reason: lecture.id,
            );
        }
        // التنزيل للصوت والبودكاست المنشور للاستماع
        // الشخصي وحده بإذن حازم الموثق؛ يوتيوب حياً أو
        // مضمناً وصفحة المصدر لا تنزّل أبداً.
        if (lecture.kind == LectureKind.audio ||
            lecture.kind == LectureKind.podcastFeed) {
          expect(lecture.downloadAllowed, isTrue, reason: lecture.id);
        } else {
          expect(lecture.downloadAllowed, isFalse, reason: lecture.id);
        }
        if (lecture.surahNumber != null) {
          expect(lecture.surahNumber, inInclusiveRange(1, 114));
        }
      }
    });

    test('تدبر أمجد سمير مربوط بالسور الـ114 كلها', () {
      for (int surah = 1; surah <= 114; surah++) {
        expect(amjadTafsirForSurah(surah), isNotNull, reason: 'سورة $surah');
        expect(amjadTafsirForSurah(surah)!.surahNumber, surah);
      }
      expect(amjadTafsirForSurah(0), isNull);
      expect(amjadTafsirForSurah(115), isNull);
      expect(amjadTafsirForSurah(1)?.playlistId, 'PLfXwNzxm6Q0U');
      expect(
        amjadTafsirForSurah(49)?.playlistId,
        'PLIi5nfiD0RbOzy1OGXFlFjjrSr7k_0ToG',
      );
      expect(amjadTafsirForSurah(85)?.youtubeId, 'hIok9sT3Zck');
      expect(amjadTafsirForSurah(109)?.youtubeId, 'Sszx7GLkWcg');
      // سورة بلا حلقة موثقة بعد: بودكاسته الرسمي كله بعنوان صادق.
      expect(amjadTafsirForSurah(3)?.id, 'amjad-surah-3-podcast');
      expect(
        amjadTafsirForSurah(3)?.title,
        contains('لا حلقة تدبر موثقة'),
      );
      expect(
        lecturesForSurah(109).map((Lecture lecture) => lecture.id),
        contains('amjad-kafirun'),
      );
    });

    test('ترتيب كل شيخ: بودكاست ثم برامج ثم محاضرات ورابط القناة أخيراً', () {
      int rank(LectureKind kind) => switch (kind) {
            LectureKind.podcastFeed => 0,
            LectureKind.playlist => 1,
            LectureKind.audio || LectureKind.video => 2,
            LectureKind.youtubeFeed => 3,
            LectureKind.sourcePage => 4,
          };
      int liveTotal = 0;
      for (final LectureSheikh sheikh in lectureSheikhs) {
        final List<Lecture> ordered = orderedLecturesForSheikh(sheikh);
        expect(
          ordered.length,
          sheikh.lectures.length +
              (liveChannelFeedsBySheikhId[sheikh.id]?.length ?? 0),
          reason: sheikh.name,
        );
        for (int i = 1; i < ordered.length; i++) {
          expect(
            rank(ordered[i].kind),
            greaterThanOrEqualTo(rank(ordered[i - 1].kind)),
            reason: '${sheikh.name}: ${ordered[i].id}',
          );
        }
        expect(ordered.last.kind, LectureKind.sourcePage, reason: sheikh.name);
        liveTotal += ordered
            .where((Lecture l) => l.kind == LectureKind.youtubeFeed)
            .length;
      }
      expect(liveTotal, 28);
      expect(liveChannelFeedsBySheikhId.length, 22);
      // لكل شيخ مدخل حي بمعرف قناة موثق، مصطفى وقسم الله
      // والعريفي منهم، فلا شيخ بلا جديد يزامن.
      for (final LectureSheikh sheikh in lectureSheikhs) {
        final List<Lecture> live =
            liveChannelFeedsBySheikhId[sheikh.id] ?? const <Lecture>[];
        expect(live, isNotEmpty, reason: sheikh.name);
        for (final Lecture lecture in live) {
          expect(
            lecture.channelId,
            matches(RegExp(r'^UC[A-Za-z0-9_-]{22}$')),
            reason: lecture.id,
          );
          expect(lecture.uploadsPlaylistId, startsWith('UU'));
        }
      }
      expect(
        liveChannelFeedsBySheikhId['ahmed-alaraby']!.first.url,
        'https://www.youtube.com/@Drahmedelarabyofficial',
      );
      for (final String host in <String>[
        'mohamed-elghaleez',
        'amir-mounir',
        'yasser-mamdouh',
      ]) {
        expect(
          liveChannelFeedsBySheikhId[host]!
              .any((Lecture l) => l.url!.contains('@eh_el_moshkla')),
          isTrue,
          reason: host,
        );
      }
    });

    test('سواعد الإخاء وفاهم برنامجان كاملان بمزامنة وإشعارات', () {
      final LectureSheikh sawaed = lectureSheikhById('sawaed-alikhaa')!;
      final LectureSheikh fahem = lectureSheikhById('fahem-podcast')!;
      // سواعد: مواسم موثقة، بلا بودكاست مخترع، وقناته أخيراً.
      expect(
        sawaed.lectures
            .where((Lecture l) => l.kind == LectureKind.playlist)
            .map((Lecture l) => l.playlistId),
        containsAll(<String>[
          'PLzcVlbOZYy6q-Wpt63cKrNEvpUnXNyGSb',
          'PLzcVlbOZYy6qA9dJiDBUJ3SAiYGRsoSfk',
          'PLzcVlbOZYy6q0Yl-xR3TJ_NLMwTeL9F6A',
        ]),
      );
      expect(
        sawaed.lectures.any((Lecture l) => l.kind == LectureKind.podcastFeed),
        isFalse,
      );
      expect(
        orderedLecturesForSheikh(sawaed).last.url,
        'https://www.youtube.com/@SawaedAlIkhaa',
      );
      expect(
        liveChannelFeedsBySheikhId['sawaed-alikhaa']!.single.channelId,
        'UCp8jgoVFF1IlDFa58Kwc8Tw',
      );
      // فاهم: بودكاست كامل بلا تصفية يسمع وينزّل، وقوائمه،
      // وقناته أخيراً بعد Apple Podcasts.
      final Lecture fahemPodcast = orderedLecturesForSheikh(fahem).first;
      expect(fahemPodcast.id, 'fahem-podcast-all');
      expect(fahemPodcast.url, 'https://feeds.simplecast.com/flyig0Ev');
      expect(fahemPodcast.episodeFilter, isNull);
      expect(fahemPodcast.downloadAllowed, isTrue);
      expect(fahemPodcast.rightsNote, contains('© هلال السيد'));
      expect(
        fahem.lectures
            .where((Lecture l) => l.kind == LectureKind.playlist)
            .map((Lecture l) => l.playlistId),
        containsAll(<String>[
          'PLSFJcWy6euuCVCCDoku7xlV3BbzujmZQx',
          'PLSFJcWy6euuDj6XSqBM-MmKhCyrXK_ywv',
          'PLSFJcWy6euuAZPTasEUJRSrKEp85h6HPY',
        ]),
      );
      expect(
        orderedLecturesForSheikh(fahem).last.url,
        'https://www.youtube.com/@Fahem.Podcast',
      );
      expect(
        liveChannelFeedsBySheikhId['fahem-podcast']!.single.channelId,
        'UCuIayeub56xP83u7u-_d-SQ',
      );
      // المزامنة والإشعارات القائمة تشملهما تلقائياً.
      final Set<String> syncIds =
          lectureSyncSources().map((LectureSyncSource s) => s.id).toSet();
      expect(
        syncIds,
        containsAll(<String>[
          'sawaed-live-channel',
          'sawaed-season-14',
          'fahem-podcast-all',
          'fahem-live-channel',
          'fahem-all-episodes-playlist',
        ]),
      );
    });
  });

  group('تحليل بودكاست RSS', () {
    test('حلقات بصوت مباشر وحدها، مع CDATA وكيانات', () {
      const String xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<rss><channel>
<item>
  <title><![CDATA[ولِيَ دينِ | تدبر سورة الكافرون]]></title>
  <enclosure url="https://example.com/kafirun.mp3" type="audio/mpeg"/>
  <itunes:duration>42:10</itunes:duration>
  <pubDate>Fri, 25 Dec 2026 00:00:00 GMT</pubDate>
</item>
<item>
  <title>حلقة بلا صوت</title>
</item>
<item>
  <title>الفاتحة &amp; التدبر</title>
  <enclosure url="https://example.com/fatiha.mp3?a=1&amp;b=2"
    type="audio/mpeg"/>
</item>
</channel></rss>
''';
      final List<PodcastEpisode> episodes = parsePodcastFeed(xml);
      expect(episodes.length, 2);
      expect(episodes[0].title, 'ولِيَ دينِ | تدبر سورة الكافرون');
      expect(episodes[0].audioUrl, 'https://example.com/kafirun.mp3');
      expect(episodes[0].durationLabel, '42:10');
      expect(episodes[1].title, 'الفاتحة & التدبر');
      expect(episodes[1].audioUrl, 'https://example.com/fatiha.mp3?a=1&b=2');
    });

    test('صور الرابط الحقيقية: اقتباس مفرد وmedia:content وAtom وكيانات', () {
      const String q = "'";
      const String xml = '<rss><channel>'
          ' <item><title>حلقة &#1571;ولى</title>'
          ' <enclosure type="audio/mpeg" '
          'url="https://example.com/a.mp3"/></item>'
          ' <item><title>حلقة ثانية</title>'
          ' <media:content url=${q}https://example.com/b.m4a$q '
          'type="audio/mp4"/></item>'
          ' <entry><title>حلقة ثالثة</title>'
          ' <link rel="enclosure" href="https://example.com/c.mp3"/></entry>'
          ' </channel></rss>';
      final List<PodcastEpisode> episodes = parsePodcastFeed(xml);
      expect(episodes.length, 3);
      expect(episodes[0].title, 'حلقة أولى');
      expect(episodes[0].audioUrl, 'https://example.com/a.mp3');
      expect(episodes[1].audioUrl, 'https://example.com/b.m4a');
      expect(episodes[2].audioUrl, 'https://example.com/c.mp3');
    });

    test('تصفية الضيف عربية متسامحة مع الهمزة والتشكيل', () {
      const String xml = '<rss><channel>'
          ' <item><title>رحلة الخلود مع احمد العربى</title>'
          ' <enclosure url="https://example.com/1.mp3"/></item>'
          ' <item><title>حلقة أخرى لضيف آخر</title>'
          ' <enclosure url="https://example.com/2.mp3"/></item>'
          ' </channel></rss>';
      final List<PodcastEpisode> episodes =
          parsePodcastFeed(xml, titleContains: 'أحمد العربي');
      expect(episodes.length, 1);
      expect(episodes.single.audioUrl, 'https://example.com/1.mp3');
      expect(normalizeArabicForMatch('أَحْمَد العربى'), 'احمد العربي');
    });

    test('RSS قناة يوتيوب: فيديوهات بمعرفاتها وتواريخها وقناتها', () {
      const String xml = '<feed><author><name>قناة الشيخ</name></author>'
          ' <entry><yt:videoId>Sszx7GLkWcg</yt:videoId>'
          ' <title>ولِيَ دينِ | تدبر سورة الكافرون</title>'
          ' <published>2026-12-25T14:07:51+00:00</published>'
          ' <author><name>قناة الشيخ</name></author></entry>'
          ' <entry><yt:videoId>I_zD5qxhk-I</yt:videoId>'
          ' <title>حلقة قسم الله عبد الغفار</title>'
          ' <published>2026-12-20T00:00:00+00:00</published></entry>'
          ' </feed>';
      final List<YoutubeEpisode> episodes = parseYoutubeFeed(xml);
      expect(episodes.length, 2);
      expect(episodes[0].videoId, 'Sszx7GLkWcg');
      expect(episodes[0].channelName, 'قناة الشيخ');
      expect(
          episodes[0].watchUrl, 'https://www.youtube.com/watch?v=Sszx7GLkWcg');
      expect(
        parseYoutubeFeed(xml, titleContains: 'قسم الله').single.videoId,
        'I_zD5qxhk-I',
      );
    });

    test('استخراج معرف القناة من صفحة مقبضها الرسمية', () {
      // og:url وحده أولاً، فلا يلتقط معرف قناة مقترحة
      // من جسم الصفحة فيجلب جديد قناة غيرها.
      expect(
        extractYoutubeChannelId(
          '<meta property="og:url" '
          'content="https://www.youtube.com/channel/UCH1kx2NJqOWbUzDNka1QCQA">'
          '{"channelId":"UCcPOmOzl-Nl2roXwX4CQEUQ"}',
        ),
        'UCH1kx2NJqOWbUzDNka1QCQA',
      );
      expect(
        extractYoutubeChannelId('{"channelId":"UCH1kx2NJqOWbUzDNka1QCQA"}'),
        isNull,
      );
      expect(
        extractYoutubeChannelId(
            '<link rel="canonical" href="https://www.youtube.com/channel/UCcPOmOzl-Nl2roXwX4CQEUQ">'),
        'UCcPOmOzl-Nl2roXwX4CQEUQ',
      );
      expect(extractYoutubeChannelId('<html>لا قناة هنا</html>'), isNull);
    });
  });

  group('صفحة يوتيوب الرسمية وقوائمها', () {
    const String page =
        '''<html><script>var ytInitialData = {"contents":[{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_VIDEO","contentId":"Sszx7GLkWcg","metadata":{"lockupMetadataViewModel":{"title":{"content":"ولِيَ دينِ } | تدبر الكافرون"},"metadata":{"contentMetadataViewModel":{"metadataRows":[{"metadataParts":[{"text":{"content":"أمجد سمير"}},{"text":{"content":"279 ألف"}},{"text":{"content":"قبل 5 أيام"}}]}]}}}},"contentImage":{"thumbnailViewModel":{"overlays":[{"thumbnailBottomOverlayViewModel":{"badges":[{"thumbnailBadgeViewModel":{"text":"42:10"}}]}}]}}}},{"shortsLockupViewModel":{"accessibilityText":"مقطع قصير, 752 مشاهدة","onTap":{"innertubeCommand":{"reelWatchEndpoint":{"videoId":"rwxis5V5H0k"}}}}},{"videoRenderer":{"videoId":"YiX8BUfQD94","title":{"runs":[{"text":"حلقة قسم الله"}]},"ownerText":{"runs":[{"text":"قناة طيبة الفضائية"}]},"publishedTimeText":{"simpleText":"قبل 5 سنوات"},"lengthText":{"simpleText":"58:01"}}}]};</script></html>''';

    test('فيديو وشورت وبحث بعناوينها بلا قطع عند قوس في عنوان', () {
      final List<YoutubeEpisode> episodes = parseYoutubePage(page);
      expect(episodes.length, 3);
      expect(episodes[0].videoId, 'Sszx7GLkWcg');
      expect(episodes[0].title, contains('تدبر الكافرون'));
      expect(episodes[0].channelName, 'أمجد سمير');
      expect(episodes[0].publishedLabel, 'قبل 5 أيام');
      expect(episodes[0].durationLabel, '42:10');
      expect(episodes[1].videoId, 'rwxis5V5H0k');
      expect(episodes[1].title, 'مقطع قصير');
      expect(episodes[2].channelName, 'قناة طيبة الفضائية');
    });

    test('قوائم القناة كلها بعناوينها وعدد فيديوهاتها', () {
      const String playlistsPage =
          '''<script>var ytInitialData = {"contents":[{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_PLAYLIST","contentId":"PLfXwNzxm6Q0U","metadata":{"lockupMetadataViewModel":{"title":{"content":"اهدنا | تدبر سورة الفاتحة"}}},"contentImage":{"collectionThumbnailViewModel":{"primaryThumbnail":{"thumbnailViewModel":{"image":{"sources":[{"url":"https://i.ytimg.com/vi/KB9__WJkSwY/hqdefault.jpg"}]},"overlays":[{"thumbnailOverlayBadgeViewModel":{"thumbnailBadges":[{"thumbnailBadgeViewModel":{"text":"6 فيديوهات"}}]}}]}}}}}},{"lockupViewModel":{"contentType":"LOCKUP_CONTENT_TYPE_PODCAST","contentId":"PLIi5nfiD0RbOzy1OGXFlFjjrSr7k_0ToG","metadata":{"lockupMetadataViewModel":{"title":{"content":"تأملات في سورة الحجرات"}}}}}]};</script>''';
      final List<YoutubePlaylist> playlists =
          parseYoutubePlaylistsPage(playlistsPage);
      expect(playlists.length, 2);
      expect(playlists[0].playlistId, 'PLfXwNzxm6Q0U');
      expect(playlists[0].videoCountLabel, '6 فيديوهات');
      expect(playlists[0].thumbnailVideoId, 'KB9__WJkSwY');
      expect(playlists[1].title, 'تأملات في سورة الحجرات');
      expect(parseYoutubePlaylistsPage('<html></html>'), isEmpty);
      expect(parseYoutubePage('<html></html>'), isEmpty);
    });

    test('مصادر الفحص الخلفي: بودكاست وقنوات وقوائم بلا تكرار', () {
      final List<LectureSyncSource> sources = lectureSyncSources();
      int count(String kind) =>
          sources.where((LectureSyncSource s) => s.kind == kind).length;
      expect(count('podcast'), 8);
      expect(count('youtube'), 28);
      // قوائم فريدة بعد تكرار قائمة إيه المشكلة عند
      // مقدميها الثلاثة وقائمة تذوق العبادات عند أحمد
      // العربي وفاهم.
      expect(count('playlist'), 69);
      expect(sources.length, 105);
      for (final LectureSyncSource source in sources) {
        expect(source.sheikhName, isNotEmpty, reason: source.id);
        if (source.kind == 'youtube') {
          expect(source.channelId, startsWith('UC'), reason: source.id);
        }
      }
    });
  });

  group('واجهة المحاضرات', () {
    Future<void> pumpLectures(
      WidgetTester tester, {
      ValueChanged<int>? onOpenSurah,
      Size size = const Size(900, 4200),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: LecturesScreen(onOpenSurah: onOpenSurah)),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('الدوائر والحلقتان ظاهرتان بلا تقسيم والترتيب كما هو', (
      WidgetTester tester,
    ) async {
      await pumpLectures(tester);
      // العنوان «المحاضرات» فقط، بلا عناوين أقسام زائدة.
      expect(find.text('المحاضرات'), findsOneWidget);
      expect(find.text('المحاضرات الدينية'), findsNothing);
      expect(find.text('حلقتان مختارتان'), findsNothing);
      expect(find.textContaining('زينب بنت محمد'), findsOneWidget);
      expect(find.text('مشايخ السودان'), findsNothing);
      expect(find.textContaining('السودانيون أولاً'), findsNothing);
      expect(find.text('محمد سيد حاج'), findsOneWidget);
      expect(find.text('مزمل فقيري'), findsOneWidget);
      expect(find.text('مشايخ ودعاة آخرون'), findsNothing);
      expect(find.text('أمجد سمير'), findsOneWidget);
      expect(find.text('محمد الغليظ'), findsOneWidget);
      expect(find.text('أمير منير'), findsOneWidget);
      expect(find.text('ياسر ممدوح'), findsOneWidget);
      expect(find.text('علاء حامد'), findsOneWidget);
      expect(find.text('سمير مصطفى'), findsOneWidget);
      // الترتيب كما هو: أول شيخ قبل آخر شيخ في القائمة الواحدة.
      final double firstTop = tester.getTopLeft(find.text('محمد سيد حاج')).dy;
      final double lastTop = tester.getTopLeft(find.text('سمير مصطفى')).dy;
      expect(firstTop, lessThan(lastTop));
    });

    testWidgets('دوائر المشايخ شبكة ثلاثة أعمدة في الهاتف لا صفاً أفقياً', (
      WidgetTester tester,
    ) async {
      await pumpLectures(tester, size: const Size(360, 900));
      await tester.pumpAndSettle();
      // شبكة عمودية التمرير وحدها، بلا أي تمرير أفقي.
      expect(find.byType(SliverGrid), findsOneWidget);
      for (final ScrollableState scrollable
          in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
        expect(scrollable.axisDirection, AxisDirection.down);
      }
      // أول ثلاثة مشايخ جنب بعضهم في صف واحد (يميناً لليسار)،
      // والرابع في الصف الذي تحته.
      final Offset first = tester.getCenter(find.text('محمد سيد حاج'));
      final Offset second = tester.getCenter(find.text('محمد الأمين إسماعيل'));
      final Offset third = tester.getCenter(find.text('عبد الحي يوسف'));
      final Offset fourth = tester.getCenter(find.text('قسم الله عبد الغفار'));
      expect(second.dy, closeTo(first.dy, 1));
      expect(third.dy, closeTo(first.dy, 1));
      expect(first.dx, greaterThan(second.dx));
      expect(second.dx, greaterThan(third.dx));
      expect(fourth.dy, greaterThan(first.dy + 40));
      expect(fourth.dx, closeTo(first.dx, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('شبكة الدوائر تزيد أعمدتها مع اتساع الشاشة', (
      WidgetTester tester,
    ) async {
      await pumpLectures(tester, size: const Size(900, 1200));
      await tester.pumpAndSettle();
      // خمسة أعمدة عند هذا العرض: الخامس مع الأول في صف،
      // والسادس تحته.
      final Offset first = tester.getCenter(find.text('محمد سيد حاج'));
      final Offset fifth = tester.getCenter(find.text('آدم إبراهيم الشين'));
      final Offset sixth = tester.getCenter(find.text('عصام الدين البشير'));
      expect(fifth.dy, closeTo(first.dy, 1));
      expect(sixth.dy, greaterThan(first.dy + 40));
      expect(sixth.dx, closeTo(first.dx, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('ضغط شيخ يفتح محاضراته من الأسفل بمصدره', (
      WidgetTester tester,
    ) async {
      await pumpLectures(tester);
      await tester.tap(find.text('محمد سيد حاج'));
      await tester.pumpAndSettle();
      expect(find.text('مدارج السالكين: مقدمة'), findsOneWidget);
      expect(find.text('مدارج السالكين: مراتب الإيمان'), findsOneWidget);
      expect(find.textContaining('المصدر الرسمي'), findsOneWidget);
    });

    testWidgets('لوح أحمد العربي: بودكاسته أولاً ورابط قناته أخيراً', (
      WidgetTester tester,
    ) async {
      await pumpLectures(tester);
      await tester.tap(find.text('أحمد العربي'));
      await tester.pumpAndSettle();
      expect(
        find.text('بودكاست د. أحمد العربي: كل حلقاته صوتاً'),
        findsOneWidget,
      );
      expect(
        find.text('جديد قناته الرسمية على يوتيوب يظهر تلقائياً'),
        findsOneWidget,
      );
      final double podcastTop = tester
          .getTopLeft(find.text('بودكاست د. أحمد العربي: كل حلقاته صوتاً'))
          .dy;
      final double liveTop = tester
          .getTopLeft(find.text('جديد قناته الرسمية على يوتيوب يظهر تلقائياً'))
          .dy;
      final double channelTop = tester
          .getTopLeft(find.text('كل محاضراته في قناته الرسمية على يوتيوب'))
          .dy;
      expect(podcastTop, lessThan(liveTop));
      expect(liveTop, lessThan(channelTop));
    });

    testWidgets('من محاضرة سورة عودة إلى سورتها في المصحف', (
      WidgetTester tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      int? openedSurah;
      await pumpLectures(
        tester,
        onOpenSurah: (int surahNumber) => openedSurah = surahNumber,
      );
      await tester.tap(find.textContaining('ولِيَ دينِ'));
      await tester.pumpAndSettle();
      expect(
          find.textContaining('افتح سورة الكافرون في المصحف'), findsOneWidget);
      await tester.tap(find.textContaining('افتح سورة الكافرون في المصحف'));
      await tester.pumpAndSettle();
      expect(openedSurah, 109);
    });

    testWidgets('لوح التفسير يعرض زر تدبر أمجد لسورة موثقة وحدها', (
      WidgetTester tester,
    ) async {
      const Surah kafirun = Surah(
        id: 109,
        ayahCount: 6,
        startAyahId: 6202,
        nameAr: 'الكافرون',
        nameTranslit: 'Al-Kafirun',
        nameEn: 'The Disbelievers',
        revelationType: RevelationType.meccan,
        revelationOrder: 18,
        rukuCount: 1,
      );
      const Ayah ayah = Ayah(
        id: 6202,
        surahId: 109,
        ayahNo: 1,
        textUthmani: 'قُلْ يَٰٓأَيُّهَا ٱلْكَٰفِرُونَ',
        juz: 30,
        hizbQuarter: 239,
        manzil: 7,
        ruku: 1,
        page: 603,
        sajdahType: null,
      );
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SingleChildScrollView(
                child: TafsirSheet(surah: kafirun, ayah: ayah),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('تدبر أمجد سمير لسورة الكافرون'),
        findsOneWidget,
      );
    });
  });
}
