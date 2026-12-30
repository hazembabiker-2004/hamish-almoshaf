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
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';

void main() {
  group('كتالوج المحاضرات', () {
    test('ترتيب المشايخ كما هو في قائمة واحدة', () {
      expect(lectureSheikhs.length, 20);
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
        for (final LectureSheikh sheikh in lectureSheikhs) ...sheikh.lectures,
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
