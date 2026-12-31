/// اختبارات إشعار محاضرة جديدة يفتح مكان المحاضرة
/// بعينها داخل التطبيق: تحليل الهدف، وتسجيل المصادر
/// بشيخها، وفتح حلقة بودكاست وفيديو يوتيوب مباشرة من
/// شاشة المحاضرات بلا بحث وبلا فتح خارجي.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/home_widgets/app_section.dart';
import 'package:hamish_almushaf/features/lectures/lectures_data.dart';
import 'package:hamish_almushaf/features/lectures/lectures_models.dart';
import 'package:hamish_almushaf/features/lectures/lectures_screen.dart';
import 'package:hamish_almushaf/features/lectures/lectures_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

({LectureSheikh sheikh, Lecture lecture}) _firstOfKind(LectureKind kind) {
  for (final LectureSheikh sheikh in lectureSheikhs) {
    for (final Lecture lecture in orderedLecturesForSheikh(sheikh)) {
      if (lecture.kind == kind) {
        return (sheikh: sheikh, lecture: lecture);
      }
    }
  }
  throw StateError('لا مصدر من نوع $kind في الكتالوج');
}

Future<void> _pumpLectures(
  WidgetTester tester,
  LectureNotificationTarget target,
) async {
  // قناتا أحداث الصوت محاكاتان داخل الاختبار نفسه حتى
  // يصل أول حدث فتقف مؤقتات إعادة الاستماع.
  mockHamishAudioChannels();
  addTearDown(AudioPlayerService.resetForTesting);
  addTearDown(DownloadService.resetForTesting);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: LecturesScreen(initialTarget: target, targetToken: 1),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('هدف إشعار المحاضرة', () {
    test('يحلل خريطة الأصلي ويرفض بلا مصدر', () {
      final LectureNotificationTarget? target =
          LectureNotificationTarget.fromMap(<String, Object?>{
        'sourceId': 'src-1',
        'sheikhId': 'sheikh-1',
        'kind': 'podcast',
        'episodeId': 'ep-1',
        'episodeTitle': 'حلقة جديدة',
        'audioUrl': 'https://example.com/ep.mp3',
        'videoId': '',
      });
      expect(target, isNotNull);
      expect(target!.isPodcastEpisode, isTrue);
      expect(target.isYoutubeEpisode, isFalse);
      expect(
        LectureNotificationTarget.fromMap(<String, Object?>{'kind': 'x'}),
        isNull,
      );
      expect(LectureNotificationTarget.fromMap(null), isNull);
    });

    test('كل مصدر مسجل للفحص الخلفي يحمل شيخه ومصدره', () {
      final List<LectureSyncSource> sources = lectureSyncSources();
      expect(sources, isNotEmpty);
      for (final LectureSyncSource source in sources) {
        expect(source.id, isNotEmpty);
        expect(source.sheikhId, isNotEmpty,
            reason: 'مصدر ${source.id} بلا شيخ فلا فتح دقيقاً');
        expect(source.toChannelMap()['sheikhId'], source.sheikhId);
      }
    });
  });

  testWidgets('إشعار فيديو جديد يفتح الفيديو نفسه داخل التطبيق', (
    WidgetTester tester,
  ) async {
    final ({LectureSheikh sheikh, Lecture lecture}) found =
        _firstOfKind(LectureKind.youtubeFeed);
    await _pumpLectures(
      tester,
      LectureNotificationTarget(
        sourceId: found.lecture.id,
        sheikhId: found.sheikh.id,
        kind: 'youtube',
        episodeId: 'dQw4w9WgXcQ',
        episodeTitle: 'فيديو جديد للاختبار',
        videoId: 'dQw4w9WgXcQ',
      ),
    );
    // لوح الفيديو نفسه مفتوح بعنوانه ومصدره، لا قائمة
    // المحاضرات وحدها.
    expect(find.text('فيديو جديد للاختبار'), findsWidgets);
    expect(
      find.textContaining(found.lecture.sourceLabel),
      findsWidgets,
    );
  });

  testWidgets('إشعار حلقة بودكاست يفتح الحلقة نفسها بمشغل التطبيق', (
    WidgetTester tester,
  ) async {
    final ({LectureSheikh sheikh, Lecture lecture}) found =
        _firstOfKind(LectureKind.podcastFeed);
    await _pumpLectures(
      tester,
      LectureNotificationTarget(
        sourceId: found.lecture.id,
        sheikhId: found.sheikh.id,
        kind: 'podcast',
        episodeId: 'episode-1',
        episodeTitle: 'حلقة بودكاست جديدة للاختبار',
        audioUrl: 'https://example.com/episode-1.mp3',
      ),
    );
    expect(find.text('حلقة بودكاست جديدة للاختبار'), findsWidgets);
    expect(
      find.textContaining(found.lecture.sourceLabel),
      findsWidgets,
    );
    // إغلاق لوح المشغل حتى لا يبقى مؤقت استطلاعه معلقاً
    // بعد تخلص الاختبار من الشجرة.
    await tester.tap(find.text('إغلاق').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('هدف بلا حلقة يفتح لوح مصدره لا يضيع', (
    WidgetTester tester,
  ) async {
    final ({LectureSheikh sheikh, Lecture lecture}) found =
        _firstOfKind(LectureKind.youtubeFeed);
    await _pumpLectures(
      tester,
      LectureNotificationTarget(
        sourceId: found.lecture.id,
        sheikhId: found.sheikh.id,
        kind: 'youtube',
      ),
    );
    expect(find.text(found.lecture.title), findsWidgets);
  });
}
