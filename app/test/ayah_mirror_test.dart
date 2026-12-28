/// مرآة آية بآية: عقد الروابط لكل المشايخ والآيات والبسملات،
/// وربط بوابة الصوت ولوح المعلّم ببث ملف الآية المفردة
/// وتنزيلها اختيارياً، والنسبة والترخيص في الواجهة.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';

import 'helpers/hamish_harness.dart';

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<AudioTrack> loaded = <AudioTrack>[];

  /// روابط يفشل تحميلها، لمحاكاة تعذر الأساسي ونجاح البديل.
  final Set<String> failingUris = <String>{};

  @override
  Stream<EngineEvent> get events => controller.stream;

  @override
  Future<void> load(AudioTrack track) async {
    loaded.add(track);
    if (failingUris.contains(track.uri)) {
      throw const AudioException('تعذر الرابط', code: 'load_failed');
    }
  }

  @override
  Future<void> play() async => controller.add(
        const EngineStateEvent(
          status: PlaybackStatus.playing,
          position: Duration.zero,
          duration: Duration(seconds: 10),
        ),
      );

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async => controller.close();
}

final class _FakeDownloads implements DownloadPlatform {
  final StreamController<DownloadProgress> controller =
      StreamController<DownloadProgress>.broadcast();
  final List<String> startedFileNames = <String>[];
  final List<Uri> startedUrls = <Uri>[];
  final List<String?> startedTitles = <String?>[];

  /// روابط يفشل تنزيلها، لمحاكاة بديل jsDelivr.
  final Set<String> failingUrls = <String>{};

  @override
  Stream<DownloadProgress> get progress => controller.stream;

  @override
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
  }) async {
    startedFileNames.add(fileName);
    startedUrls.add(url);
    startedTitles.add(title);
    if (failingUrls.contains(url.toString())) {
      throw const AudioException('تعذر التنزيل', code: 'download_failed');
    }
    return DownloadedAudioFile(
      fileName: fileName,
      uri: 'content://media/external/audio/media/1',
      sizeBytes: 1234,
      kind: AudioSourceKind.mediaStore,
    );
  }

  @override
  Future<bool> cancel(String downloadId) async => true;

  @override
  Future<DownloadedAudioFile?> find(String fileName) async => null;

  @override
  Future<bool> delete(String fileName) async => true;

  @override
  Future<bool> requestMediaAccess() async => true;

  Future<void> dispose() => controller.close();
}

/// بوابة وهمية للوح المعلّم تسجل طلبات البث والتنزيل.
class _RecordingGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );
  final List<AudioTrackRequest> played = <AudioTrackRequest>[];
  final List<AudioTrackRequest> downloaded = <AudioTrackRequest>[];

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      _downloads;

  @override
  Future<void> play(AudioTrackRequest request) async {
    played.add(request);
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.playing,
      request: request,
    );
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {
    _playback.value = const AudioPlaybackState.idle();
  }

  @override
  Future<void> download(AudioTrackRequest request) async {
    downloaded.add(request);
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState(
        status: AudioDownloadStatus.downloaded,
      ),
    };
  }
}

Future<void> _tick() => Future<void>.delayed(Duration.zero);

void main() {
  group('عقد روابط المرآة', () {
    const AyahAudioMirror mirror = AyahAudioMirror();

    test('ثلاثة مشايخ بمعرّفات المصدر وأسمائهم ونسبتهم', () {
      expect(
        AyahTeacher.values.map((t) => t.mirrorId),
        <String>['hajali', 'taher', 'halim'],
      );
      expect(
        AyahTeacher.values.map((t) => t.name),
        <String>['محمد عثمان حاج علي', 'أحمد محمد طاهر', 'عبد الحليم حسين'],
      );
      expect(
        kTeachers.map((r) => r.ayahTeacher),
        AyahTeacher.values,
      );
      expect(kTeachers.every((r) => r.hasAyahAudio), isTrue);
      expect(kTeachers.every((r) => r.downloadAllowed), isTrue);
      expect(AyahMirrorAttribution.licenseName, 'CC BY-NC-ND 4.0');
      expect(AyahMirrorAttribution.notice, contains('وقف لوجه الله'));
      expect(AyahMirrorAttribution.notice, contains('بلا أي تعديل'));
      expect(
        AyahMirrorAttribution.sourceUrl,
        'https://github.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah',
      );
    });

    test('روابط كل الآيات والبسملات لكل شيخ: 6348 ملفاً', () {
      expect(kSurahAyahCounts, hasLength(114));
      expect(
        kSurahAyahCounts.fold<int>(0, (sum, count) => sum + count),
        6236,
      );
      for (final AyahTeacher teacher in AyahTeacher.values) {
        final Set<String> urls = <String>{};
        int basmalas = 0;
        for (int surah = 1; surah <= 114; surah++) {
          if (AyahAudioMirror.hasBasmala(surah)) {
            basmalas++;
            urls.add(mirror.ayahUrl(teacher, surah, 0));
          }
          for (int ayah = 1; ayah <= kSurahAyahCounts[surah - 1]; ayah++) {
            urls.add(mirror.ayahUrl(teacher, surah, ayah));
          }
        }
        expect(basmalas, 112, reason: teacher.mirrorId);
        expect(urls, hasLength(6348), reason: teacher.mirrorId);
        expect(
          urls.every(
            (url) => url.startsWith(
              'https://raw.githubusercontent.com/hazembabiker-2004/'
              'hamish-almoshaf/main/audio/ayah/${teacher.mirrorId}/',
            ),
          ),
          isTrue,
        );
      }
      expect(
        mirror.ayahUrl(AyahTeacher.hajali, 1, 1),
        'https://raw.githubusercontent.com/hazembabiker-2004/'
        'hamish-almoshaf/main/audio/ayah/hajali/001001.mp3',
      );
      expect(
        mirror.ayahUrl(AyahTeacher.taher, 2, 0),
        endsWith('/taher/002000.mp3'),
      );
      expect(
        mirror.ayahUrl(AyahTeacher.halim, 114, 6),
        endsWith('/halim/114006.mp3'),
      );
      expect(
        mirror.fallbackAyahUrl(AyahTeacher.hajali, 36, 58),
        'https://cdn.jsdelivr.net/gh/hazembabiker-2004/'
        'hamish-almoshaf@main/audio/ayah/hajali/036058.mp3',
      );
      expect(mirror.ayahUrls(AyahTeacher.hajali, 36, 58), hasLength(2));
    });

    test('لا رابط لآية أو بسملة غير موجودة', () {
      expect(
          () => mirror.ayahUrl(AyahTeacher.hajali, 1, 0), throwsArgumentError);
      expect(
          () => mirror.ayahUrl(AyahTeacher.hajali, 9, 0), throwsArgumentError);
      expect(
          () => mirror.ayahUrl(AyahTeacher.hajali, 1, 8), throwsArgumentError);
      expect(() => mirror.ayahUrl(AyahTeacher.hajali, 2, 287),
          throwsArgumentError);
      expect(() => mirror.ayahUrl(AyahTeacher.hajali, 115, 1),
          throwsArgumentError);
      expect(
          () => mirror.ayahUrl(AyahTeacher.hajali, 0, 1), throwsArgumentError);
    });

    test('قاعدة قابلة للضبط وبديل يعطّل، وروابط سورة كاملة', () {
      const AyahAudioMirror custom = AyahAudioMirror(
        baseUrl: 'https://example.org/ayah/',
        fallbackBaseUrl: '',
      );
      expect(
        custom.ayahUrl(AyahTeacher.taher, 112, 0),
        'https://example.org/ayah/taher/112000.mp3',
      );
      expect(custom.fallbackAyahUrl(AyahTeacher.taher, 112, 1), isNull);
      expect(custom.ayahUrls(AyahTeacher.taher, 112, 1), hasLength(1));
      // الإخلاص: بسملة + 4 آيات؛ الفاتحة 7 بلا بسملة مفردة؛
      // التوبة 129 بلا بسملة؛ البقرة بسملة + 286.
      expect(mirror.surahAyahUrls(AyahTeacher.halim, 112), hasLength(5));
      expect(mirror.surahAyahUrls(AyahTeacher.halim, 1), hasLength(7));
      expect(mirror.surahAyahUrls(AyahTeacher.halim, 9), hasLength(129));
      expect(mirror.surahAyahUrls(AyahTeacher.halim, 2), hasLength(287));
      expect(
        mirror.surahAyahUrls(AyahTeacher.halim, 112, includeBasmala: false),
        hasLength(4),
      );
    });
  });

  group('بوابة الصوت تبث الآية المفردة وتنزّلها', () {
    late _FakeEngine engine;
    late _FakeDownloads downloads;
    late AudioPlayerService player;
    late DownloadService downloadService;
    late CoreReciterAudioGateway gateway;

    setUp(() {
      engine = _FakeEngine();
      downloads = _FakeDownloads();
      player = AudioPlayerService.withPlatform(engine);
      downloadService = DownloadService.withPlatform(downloads);
      gateway = CoreReciterAudioGateway(
        player: player,
        downloads: downloadService,
      );
    });

    tearDown(() async {
      gateway.dispose();
      await player.dispose();
      await downloadService.dispose();
      await downloads.dispose();
    });

    test('طلب الشيخ يحمل رابط الآية وبديله وحقوق تنزيله', () {
      final AudioTrackRequest request = AudioTrackRequest.forTeacherAyah(
        kTeachers.first,
        112,
        0,
      );
      expect(request.audioUrl, endsWith('/hajali/112000.mp3'));
      expect(request.fallbackAudioUrl, contains('cdn.jsdelivr.net'));
      expect(request.downloadAllowed, isTrue);
      expect(request.isBasmala, isTrue);
      expect(request.label, contains('البسملة'));
      expect(
        request.downloadFileName,
        'محمد عثمان حاج علي - 112000 الإخلاص البسملة.mp3',
      );
      expect(
        () => AudioTrackRequest.forTeacherAyah(kAllReciters.first, 1, 1),
        throwsArgumentError,
      );
    });

    test('بث ملف الآية المفردة لا السورة، وحالة المشغل واحدة', () async {
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[1], 36, 58),
      );
      await _tick();
      expect(engine.loaded.single.uri, endsWith('/taher/036058.mp3'));
      expect(engine.loaded.single.title, 'سورة يس · الآية 58');
      expect(gateway.playbackState.value.isPlaying, isTrue);
      expect(gateway.playbackState.value.request?.ayahNumber, 58);
    });

    test('تعذر الأساسي يجرب بديل jsDelivr للملف نفسه', () async {
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers[2], 1, 1);
      engine.failingUris.add(request.audioUrl!);
      await gateway.play(request);
      await _tick();
      expect(engine.loaded, hasLength(2));
      expect(engine.loaded.last.uri, request.fallbackAudioUrl);
      expect(gateway.playbackState.value.isPlaying, isTrue);
    });

    test('طلب آية بلا رابط يعلن بصدق ولا يشغّل شيئاً', () async {
      await gateway.play(
        const AudioTrackRequest(
          reciterId: 'teacher-mohamed-othman-haj-ali',
          reciterName: 'محمد عثمان حاج علي',
          surahNumber: 1,
          surahName: 'الفاتحة',
          ayahNumber: 1,
        ),
      );
      expect(engine.loaded, isEmpty);
      expect(
        gateway.playbackState.value.status,
        AudioPlaybackStatus.unavailable,
      );
    });

    test('تنزيل آية إلى التخزين العام باسمها وعنوانها', () async {
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 1, 2);
      await gateway.download(request);
      expect(
        downloads.startedFileNames.single,
        'محمد عثمان حاج علي - 001002 الفاتحة الآية 2.mp3',
      );
      expect(
        downloads.startedUrls.single.toString(),
        endsWith('/hajali/001002.mp3'),
      );
      expect(downloads.startedTitles.single, 'سورة الفاتحة · الآية 2');
      expect(
        gateway.downloadStates.value[request.key]?.status,
        AudioDownloadStatus.downloaded,
      );
    });

    test('تنزيل آيات سورة آية آية مع بسملتها عبر البوابة', () async {
      for (int ayah = 0; ayah <= 4; ayah++) {
        await gateway.download(
          AudioTrackRequest.forTeacherAyah(kTeachers[2], 112, ayah),
        );
      }
      expect(downloads.startedUrls, hasLength(5));
      expect(
        downloads.startedUrls.first.toString(),
        endsWith('/halim/112000.mp3'),
      );
      expect(
        downloads.startedUrls.last.toString(),
        endsWith('/halim/112004.mp3'),
      );
    });

    test('تعذر تنزيل الأساسي يجرب البديل قبل إعلان الخطأ', () async {
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 114, 6);
      downloads.failingUrls.add(request.audioUrl!);
      await gateway.download(request);
      expect(downloads.startedUrls, hasLength(2));
      expect(
        downloads.startedUrls.last.toString(),
        request.fallbackAudioUrl,
      );
      expect(
        gateway.downloadStates.value[request.key]?.status,
        AudioDownloadStatus.downloaded,
      );
    });
  });

  group('لوح المعلّم مربوط بالمرآة', () {
    testWidgets('يشغّل ملف الآية وينزّلها ويعرض النسبة والترخيص',
        (tester) async {
      final _RecordingGateway gateway = _RecordingGateway();
      await pumpScreen(
        tester,
        TeacherSheet(teacher: kTeachers.first, audioGateway: gateway),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.ensureVisible(find.text('شغّل وردد مع الشيخ'));
      await tester.tap(find.text('شغّل وردد مع الشيخ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.ayahNumber, 1);
      expect(gateway.played.single.audioUrl, endsWith('/hajali/001001.mp3'));
      expect(
        gateway.played.single.fallbackAudioUrl,
        contains('cdn.jsdelivr.net'),
      );
      expect(find.text('إيقاف الترديد'), findsOneWidget);

      await tester.ensureVisible(find.text('نزّل هذه الآية'));
      await tester.tap(find.text('نزّل هذه الآية'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.downloaded, hasLength(1));
      expect(
          gateway.downloaded.single.audioUrl, endsWith('/hajali/001001.mp3'));

      await tester.ensureVisible(find.text('نزّل آيات السورة'));
      await tester.tap(find.text('نزّل آيات السورة'));
      await tester.pump(const Duration(milliseconds: 300));
      // الفاتحة 7 آيات بلا بسملة مفردة، فوق الآية المنزلة قبلها.
      expect(gateway.downloaded, hasLength(1 + 7));
      expect(
        find.textContaining('آيات السورة كلها على هاتفك'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.textContaining('CC BY-NC-ND 4.0').first,
      );
      expect(
          find.textContaining('مشروع تلاوات سودانية آية بآية'), findsWidgets);
      expect(find.textContaining('وقف لوجه الله'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
