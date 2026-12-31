import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';

Future<void> _tick() => Future<void>.delayed(Duration.zero);

const AudioTrack _trackA = AudioTrack.remote(
  id: 'alafasy-112',
  title: 'سورة الإخلاص',
  uri: 'https://cdn.example.test/112.mp3',
  reciterName: 'مشاري راشد العفاسي',
  surahNumber: 112,
);

/// مقطع آية حية داخل ملف سورة: 7.74–13.00 ثانية كما توقيت
/// حاج علي للفاتحة 1:1 في MIRROR_UPLOAD.md.
const AudioTrack _clipTrack = AudioTrack.remote(
  id: 'teacher-hajali-1-1',
  title: 'سورة الفاتحة · الآية 1',
  uri: 'https://archive.org/download/z250926_1526xxxs/001.mp3',
  reciterName: 'محمد عثمان حاج علي',
  surahNumber: 1,
  ayahNumber: 1,
  clipStart: Duration(milliseconds: 7740),
  clipEnd: Duration(milliseconds: 13000),
);

const AudioTrack _trackB = AudioTrack.remote(
  id: 'alafasy-113',
  title: 'سورة الفلق',
  uri: 'https://cdn.example.test/113.mp3',
  reciterName: 'مشاري راشد العفاسي',
  surahNumber: 113,
);

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<String> calls = <String>[];
  final List<AudioTrack> loadedTracks = <AudioTrack>[];
  final List<double> speeds = <double>[];
  final List<Duration> seeks = <Duration>[];
  Exception? loadError;

  @override
  Stream<EngineEvent> get events => controller.stream;

  void emitState(
    PlaybackStatus status, {
    Duration position = Duration.zero,
    Duration duration = const Duration(minutes: 2),
  }) {
    controller.add(
      EngineStateEvent(status: status, position: position, duration: duration),
    );
  }

  void emitCompleted() {
    controller.add(
      const EngineCompletedEvent(
        position: Duration(minutes: 2),
        duration: Duration(minutes: 2),
      ),
    );
  }

  @override
  Future<void> load(AudioTrack track) async {
    calls.add('load');
    loadedTracks.add(track);
    final Exception? error = loadError;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> play() async {
    calls.add('play');
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek');
    seeks.add(position);
  }

  @override
  Future<void> setSpeed(double speed) async {
    calls.add('setSpeed');
    speeds.add(speed);
  }

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    await controller.close();
  }
}

final class _FakeDownloads
    implements DownloadPlatform, LocalFileDownloadPlatform {
  final StreamController<DownloadProgress> controller =
      StreamController<DownloadProgress>.broadcast();
  final Map<String, Completer<DownloadedAudioFile>> pending =
      <String, Completer<DownloadedAudioFile>>{};
  final List<String> startedIds = <String>[];
  final List<String> savedLocalPaths = <String>[];
  final List<String> cancelledIds = <String>[];
  final List<String> foundNames = <String>[];
  final List<String> deletedNames = <String>[];
  DownloadedAudioFile? findResult;
  bool deleteResult = true;
  bool mediaAccessResult = true;

  @override
  Stream<DownloadProgress> get progress => controller.stream;

  void emitProgress(String downloadId, int received, int? total) {
    controller.add(
      DownloadProgress(
        downloadId: downloadId,
        fileName: downloadId,
        receivedBytes: received,
        totalBytes: total,
        status: DownloadStatus.downloading,
      ),
    );
  }

  void completeDownload(String downloadId, DownloadedAudioFile file) {
    pending.remove(downloadId)?.complete(file);
  }

  void failDownload(String downloadId, Object error) {
    pending.remove(downloadId)?.completeError(error);
  }

  @override
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
  }) {
    startedIds.add(downloadId);
    final Completer<DownloadedAudioFile> completer =
        Completer<DownloadedAudioFile>();
    pending[downloadId] = completer;
    return completer.future;
  }

  @override
  Future<DownloadedAudioFile> saveLocalFile({
    required String downloadId,
    required String sourcePath,
    required String fileName,
    String? title,
    String? artist,
  }) {
    savedLocalPaths.add(sourcePath);
    final Completer<DownloadedAudioFile> completer =
        Completer<DownloadedAudioFile>();
    pending[downloadId] = completer;
    return completer.future;
  }

  @override
  Future<bool> cancel(String downloadId) async {
    cancelledIds.add(downloadId);
    failDownload(
      downloadId,
      const AudioException('ألغي التنزيل.', code: 'cancelled'),
    );
    return true;
  }

  @override
  Future<DownloadedAudioFile?> find(String fileName) async {
    foundNames.add(fileName);
    return findResult;
  }

  @override
  Future<bool> delete(String fileName) async {
    deletedNames.add(fileName);
    return deleteResult;
  }

  @override
  Future<bool> requestMediaAccess() async => mediaAccessResult;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('خدمة المشغل الواحد', () {
    late _FakeEngine engine;
    late AudioPlayerService player;

    setUp(() {
      engine = _FakeEngine();
      player = AudioPlayerService.withPlatform(engine);
    });

    tearDown(() async {
      await player.dispose();
    });

    test('النسخة الوحيدة هي نفسها دائماً', () async {
      final AudioPlayerService first = AudioPlayerService.instance;
      final AudioPlayerService second = AudioPlayerService.instance;
      expect(identical(first, second), isTrue);
      await first.dispose();
    });

    test('تشغيل رابط: تحميل ثم صوت وموضع ومدة عبر البث', () async {
      final List<PlayerSnapshot> states = <PlayerSnapshot>[];
      final StreamSubscription<PlayerSnapshot> subscription =
          player.stateStream.listen(states.add);
      addTearDown(subscription.cancel);

      await player.playTrack(_trackA);
      expect(player.snapshot.status, PlaybackStatus.loading);
      expect(engine.calls, <String>['load', 'play']);
      expect(engine.loadedTracks.single.kind, AudioSourceKind.remote);

      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 30),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);
      expect(player.snapshot.position, const Duration(seconds: 30));
      expect(player.snapshot.duration, const Duration(minutes: 2));
      expect(player.snapshot.progress, 0.25);
      expect(states.first.status, PlaybackStatus.idle);
      expect(
        states.map((PlayerSnapshot s) => s.status),
        containsAllInOrder(<PlaybackStatus>[
          PlaybackStatus.loading,
          PlaybackStatus.playing,
        ]),
      );
    });

    test('تشغيل ملف محلي يمرر نوع مصدره كما هو', () async {
      const AudioTrack local = AudioTrack.mediaStore(
        id: 'alafasy-112-local',
        title: 'سورة الإخلاص',
        uri: 'content://media/external/audio/media/42',
        surahNumber: 112,
      );
      await player.playTrack(local);
      expect(engine.loadedTracks.single.kind, AudioSourceKind.mediaStore);
    });

    test('إيقاف مؤقت واستئناف وإيقاف يعيد لأول المقطع', () async {
      await player.playTrack(_trackA);
      engine.emitState(PlaybackStatus.playing);
      await _tick();

      await player.pause();
      engine.emitState(PlaybackStatus.paused);
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.paused);

      await player.resume();
      engine.emitState(PlaybackStatus.playing);
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);

      await player.stop();
      expect(player.snapshot.status, PlaybackStatus.idle);
      expect(player.snapshot.position, Duration.zero);
      expect(player.currentTrack, _trackA);
      expect(engine.calls, containsAll(<String>['pause', 'stop']));
    });

    test('الانتهاء ينتقل تلقائياً عبر رد النداء حتى آخر مقطع', () async {
      final List<String> finishedIds = <String>[];
      Future<AudioTrack?> next(AudioTrack finished) async {
        finishedIds.add(finished.id);
        return finished.id == _trackA.id ? _trackB : null;
      }

      await player.playTrack(_trackA, nextTrackProvider: next);
      engine.emitState(PlaybackStatus.playing);
      await _tick();

      engine.emitCompleted();
      await _tick();
      await _tick();
      expect(finishedIds, <String>[_trackA.id]);
      expect(player.currentTrack, _trackB);
      expect(
        engine.loadedTracks.map((AudioTrack t) => t.id),
        <String>[_trackA.id, _trackB.id],
      );

      engine.emitState(PlaybackStatus.playing);
      await _tick();
      engine.emitCompleted();
      await _tick();
      await _tick();
      expect(finishedIds, <String>[_trackA.id, _trackB.id]);
      expect(player.snapshot.status, PlaybackStatus.completed);
      expect(player.snapshot.position, player.snapshot.duration);
    });

    test('انتهاء بلا تالٍ ثم استئناف يعيد من الأول', () async {
      await player.playTrack(_trackA);
      engine.emitState(PlaybackStatus.playing);
      await _tick();
      engine.emitCompleted();
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.completed);

      await player.resume();
      expect(engine.seeks, <Duration>[Duration.zero]);
      expect(engine.calls.last, 'play');
    });

    test('حدث انتهاء متأخر بعد إيقاف صريح يتجاهل', () async {
      bool providerCalled = false;
      await player.playTrack(
        _trackA,
        nextTrackProvider: (AudioTrack finished) {
          providerCalled = true;
          return _trackB;
        },
      );
      engine.emitState(PlaybackStatus.playing);
      await _tick();
      await player.stop();
      engine.emitCompleted();
      await _tick();
      await _tick();
      expect(providerCalled, isFalse);
      expect(player.snapshot.status, PlaybackStatus.idle);
    });

    test('السرعة تقيّد وتطبق على المقطع التالي', () async {
      await expectLater(player.setSpeed(0.25), throwsArgumentError);
      await expectLater(player.setSpeed(2.5), throwsArgumentError);

      await player.setSpeed(1.5);
      expect(engine.speeds, isEmpty);
      await player.playTrack(_trackA);
      expect(engine.calls, <String>['load', 'setSpeed', 'play']);
      expect(engine.speeds, <double>[1.5]);
      expect(player.snapshot.speed, 1.5);

      await player.setSpeed(0.75);
      expect(engine.speeds, <double>[1.5, 0.75]);
    });

    test('النقل داخل المقطع يقيّد بحدود المدة', () async {
      await player.playTrack(_trackA);
      engine.emitState(PlaybackStatus.playing);
      await _tick();

      await player.seek(const Duration(minutes: 5));
      expect(engine.seeks.last, const Duration(minutes: 2));
      await player.seek(const Duration(seconds: -3));
      expect(engine.seeks.last, Duration.zero);
    });

    test('خطأ التحميل يرمي ويظهر في الحالة', () async {
      engine.loadError = const AudioException(
        'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
        code: 'playback_failed',
      );
      await expectLater(
          player.playTrack(_trackA), throwsA(isA<AudioException>()));
      expect(player.snapshot.status, PlaybackStatus.error);
      expect(player.snapshot.errorMessage, isNotEmpty);
    });

    test('حدث خطأ من المشغل الأصلي يظهر في الحالة', () async {
      await player.playTrack(_trackA);
      engine.controller.add(
        const EngineErrorEvent(
          message: 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
          code: 'playback_failed',
        ),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.error);
    });

    test('بثا الموضع والمدة يصلان بقيم مميزة', () async {
      final List<Duration> positions = <Duration>[];
      final List<Duration> durations = <Duration>[];
      final StreamSubscription<Duration> positionSubscription =
          player.positionStream.listen(positions.add);
      final StreamSubscription<Duration> durationSubscription =
          player.durationStream.listen(durations.add);
      addTearDown(positionSubscription.cancel);
      addTearDown(durationSubscription.cancel);

      await player.playTrack(_trackA);
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 10),
      );
      await _tick();
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 10),
      );
      await _tick();
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 20),
      );
      await _tick();

      expect(positions, contains(const Duration(seconds: 20)));
      expect(
        positions
            .where((Duration d) => d == const Duration(seconds: 10))
            .length,
        1,
      );
      expect(durations, contains(const Duration(minutes: 2)));
    });

    test('مقطع مقصوص: موضع ومدة داخل الآية وحدها', () async {
      await player.playTrack(_clipTrack);
      expect(player.snapshot.duration, const Duration(milliseconds: 5260));
      expect(player.snapshot.position, Duration.zero);
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 60),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);
      expect(player.snapshot.position, const Duration(milliseconds: 2260));
      expect(player.snapshot.duration, const Duration(milliseconds: 5260));
      expect(player.snapshot.progress, closeTo(2260 / 5260, 0.001));
    });

    test('بلوغ نهاية القص يوقف ويكمل مرة واحدة بلا تسرب', () async {
      int nextCalls = 0;
      await player.playTrack(
        _clipTrack,
        nextTrackProvider: (AudioTrack finished) {
          nextCalls++;
          return null;
        },
      );
      // عند حد القص وحده لا يقطع ذيل الآية؛ هامش 150ms
      // يخرجه من مخزن الإخراج ثم يكمل مرة واحدة.
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(milliseconds: 13000),
        duration: const Duration(seconds: 60),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);
      expect(nextCalls, 0);
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(milliseconds: 13150),
        duration: const Duration(seconds: 60),
      );
      await _tick();
      await _tick();
      expect(engine.calls, contains('pause'));
      expect(player.snapshot.status, PlaybackStatus.completed);
      expect(player.snapshot.position, const Duration(milliseconds: 5260));
      expect(nextCalls, 1);
      // حدث انتهاء متأخر من المنصة لا يعيد المعالجة.
      engine.controller.add(
        const EngineCompletedEvent(
          position: Duration(milliseconds: 13150),
          duration: Duration(seconds: 60),
        ),
      );
      await _tick();
      expect(nextCalls, 1);
    });

    test('نقل المقطع المقصوص يترجم لموضع مطلق داخل السورة', () async {
      await player.playTrack(_clipTrack);
      engine.emitState(
        PlaybackStatus.playing,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 60),
      );
      await _tick();
      await player.seek(const Duration(seconds: 2));
      expect(engine.seeks.last, const Duration(milliseconds: 9740));
      expect(player.snapshot.position, const Duration(seconds: 2));
      await player.seek(const Duration(minutes: 5));
      expect(engine.seeks.last, const Duration(milliseconds: 13000));
      await player.seek(Duration.zero);
      expect(engine.seeks.last, const Duration(milliseconds: 7740));
    });

    test('استئناف بعد انتهاء القص يعيد من بداية الآية', () async {
      await player.playTrack(_clipTrack);
      engine.controller.add(
        const EngineCompletedEvent(
          position: Duration(milliseconds: 13000),
          duration: Duration(seconds: 60),
        ),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.completed);
      await player.resume();
      expect(engine.seeks.last, const Duration(milliseconds: 7740));
      expect(engine.calls.last, 'play');
      expect(player.snapshot.position, Duration.zero);
    });

    test('قص ناقص أو معكوس يرفض قبل أي تحميل', () async {
      const AudioTrack halfClip = AudioTrack.remote(
        id: 'half',
        title: 'نصف قص',
        uri: 'https://example.test/001.mp3',
        clipStart: Duration(seconds: 5),
      );
      const AudioTrack reversedClip = AudioTrack.remote(
        id: 'reversed',
        title: 'قص معكوس',
        uri: 'https://example.test/001.mp3',
        clipStart: Duration(seconds: 13),
        clipEnd: Duration(seconds: 7),
      );
      await expectLater(player.playTrack(halfClip), throwsArgumentError);
      await expectLater(player.playTrack(reversedClip), throwsArgumentError);
      expect(engine.loadedTracks, isEmpty);
    });
  });

  group('خدمة التنزيل', () {
    late _FakeDownloads platform;
    late DownloadService downloads;

    setUp(() {
      platform = _FakeDownloads();
      downloads = DownloadService.withPlatform(platform);
    });

    tearDown(() async {
      await downloads.dispose();
      await platform.controller.close();
    });

    test('تنظيف اسم الملف يضمن اسماً واحداً بامتداد mp3', () {
      expect(
        DownloadService.sanitizeFileName('العفاسي/112: الإخلاص'),
        'العفاسي-112- الإخلاص.mp3',
      );
      expect(DownloadService.sanitizeFileName('  سورة   الفلق.wav '),
          'سورة الفلق.mp3');
      expect(DownloadService.sanitizeFileName('الفلق.MP3'), 'الفلق.mp3');
      expect(
        () => DownloadService.sanitizeFileName('///'),
        throwsArgumentError,
      );
      expect(
          () => DownloadService.sanitizeFileName('   '), throwsArgumentError);
    });

    test('تقدم التنزيل يبث حتى الاكتمال مع الملف المحفوظ', () async {
      const DownloadedAudioFile file = DownloadedAudioFile(
        fileName: 'العفاسي - 112 الإخلاص.mp3',
        uri: 'content://media/external/audio/media/7',
        sizeBytes: 1000,
        kind: AudioSourceKind.mediaStore,
      );
      final Future<DownloadedAudioFile> future = downloads.downloadToFile(
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'العفاسي - 112 الإخلاص',
        title: 'سورة الإخلاص',
        artist: 'مشاري راشد العفاسي',
      );
      await _tick();
      expect(platform.startedIds, <String>['العفاسي - 112 الإخلاص.mp3']);
      expect(downloads.isDownloading('العفاسي - 112 الإخلاص'), isTrue);

      platform.emitProgress('العفاسي - 112 الإخلاص.mp3', 250, 1000);
      await _tick();
      platform.completeDownload('العفاسي - 112 الإخلاص.mp3', file);

      expect(await future, file);
      expect(downloads.isDownloading('العفاسي - 112 الإخلاص'), isFalse);
    });

    test('حفظ ملف آية محلي إلى التخزين العام يبث حتى الاكتمال', () async {
      const DownloadedAudioFile file = DownloadedAudioFile(
        fileName: 'عبد الحليم حسين - 112001 الإخلاص الآية 1.mp3',
        uri: 'content://media/external/audio/media/9',
        sizeBytes: 2048,
        kind: AudioSourceKind.mediaStore,
      );
      final List<DownloadProgress> events = <DownloadProgress>[];
      final Future<void> collected = downloads
          .saveLocalFile(
            sourcePath: '/cache/ayah_zip/halim/112001.mp3',
            fileName: 'عبد الحليم حسين - 112001 الإخلاص الآية 1',
            title: 'سورة الإخلاص · الآية 1',
            artist: 'عبد الحليم حسين',
          )
          .forEach(events.add);
      await _tick();
      expect(platform.savedLocalPaths,
          <String>['/cache/ayah_zip/halim/112001.mp3']);
      expect(
        downloads.isDownloading('عبد الحليم حسين - 112001 الإخلاص الآية 1'),
        isTrue,
      );
      platform.completeDownload(file.fileName, file);
      await collected;
      expect(events.single.status, DownloadStatus.completed);
      expect(events.single.file, file);
      expect(events.single.fraction, 1);
    });

    test('بث التقدم ينتهي بحالة مكتمل ونسبة كاملة', () async {
      final List<DownloadProgress> events = <DownloadProgress>[];
      final Stream<DownloadProgress> stream = downloads.download(
        url: Uri.parse('https://cdn.example.test/113.mp3'),
        fileName: 'الفلق',
      );
      final Future<void> collected = stream.forEach(events.add);
      await _tick();
      platform.emitProgress('الفلق.mp3', 50, null);
      await _tick();
      platform.completeDownload(
        'الفلق.mp3',
        const DownloadedAudioFile(
          fileName: 'الفلق.mp3',
          uri: '/storage/emulated/0/Music/هامش المصحف/الفلق.mp3',
          sizeBytes: 100,
          kind: AudioSourceKind.localFile,
        ),
      );
      await collected;

      expect(events.first.status, DownloadStatus.downloading);
      expect(events.first.fraction, isNull);
      expect(events.last.status, DownloadStatus.completed);
      expect(events.last.fraction, 1);
      expect(events.last.file?.kind, AudioSourceKind.localFile);
    });

    test('طلب تنزيل الملف نفسه أثناء جريانه لا يكرر التنزيل', () async {
      final Stream<DownloadProgress> first = downloads.download(
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'الإخلاص',
      );
      final Stream<DownloadProgress> second = downloads.download(
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'الإخلاص.mp3',
      );
      expect(identical(first, second), isTrue);
      await _tick();
      expect(platform.startedIds, <String>['الإخلاص.mp3']);
      platform.completeDownload(
        'الإخلاص.mp3',
        const DownloadedAudioFile(
          fileName: 'الإخلاص.mp3',
          uri: 'content://media/external/audio/media/8',
          sizeBytes: 10,
          kind: AudioSourceKind.mediaStore,
        ),
      );
      await first.toList();
    });

    test('الإلغاء ينهي البث بحالة ملغي ويرمي في downloadToFile', () async {
      final Future<DownloadedAudioFile> future = downloads.downloadToFile(
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'الإخلاص',
      );
      await _tick();
      expect(await downloads.cancel('الإخلاص'), isTrue);
      await expectLater(
        future,
        throwsA(
          isA<AudioException>().having(
            (AudioException e) => e.code,
            'code',
            'cancelled',
          ),
        ),
      );
      expect(platform.cancelledIds, <String>['الإخلاص.mp3']);
      expect(await downloads.cancel('الإخلاص'), isFalse);
    });

    test('خطأ التنزيل يظهر برسالة عربية في الحالة النهائية', () async {
      final List<DownloadProgress> events = <DownloadProgress>[];
      final Future<void> collected = downloads
          .download(
            url: Uri.parse('https://cdn.example.test/112.mp3'),
            fileName: 'الإخلاص',
          )
          .forEach(events.add);
      await _tick();
      platform.failDownload(
        'الإخلاص.mp3',
        const AudioException(
          'تعذّر إكمال التنزيل، حاول مرة أخرى.',
          code: 'download_failed',
        ),
      );
      await collected;
      expect(events.last.status, DownloadStatus.error);
      expect(events.last.errorMessage, isNotEmpty);
      expect(events.last.isFinished, isTrue);
    });

    test('فحص الوجود والحذف وإذن القراءة تمر بأسماء منظفة', () async {
      platform.findResult = const DownloadedAudioFile(
        fileName: 'الإخلاص.mp3',
        uri: 'content://media/external/audio/media/9',
        sizeBytes: 123,
        kind: AudioSourceKind.mediaStore,
      );
      expect(await downloads.findDownloaded('الإخلاص'), platform.findResult);
      expect(platform.foundNames, <String>['الإخلاص.mp3']);

      expect(await downloads.deleteDownloaded('الإخلاص'), isTrue);
      expect(platform.deletedNames, <String>['الإخلاص.mp3']);

      platform.mediaAccessResult = false;
      expect(await downloads.requestMediaAccess(), isFalse);
    });

    test('حذف ملف أثناء تنزيله يرفض حتى يلغى', () async {
      final Stream<DownloadProgress> stream = downloads.download(
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'الإخلاص',
      );
      final Future<List<DownloadProgress>> collected = stream.toList();
      await _tick();
      await expectLater(
        downloads.deleteDownloaded('الإخلاص'),
        throwsStateError,
      );
      await downloads.cancel('الإخلاص');
      final List<DownloadProgress> events = await collected;
      expect(events.last.status, DownloadStatus.cancelled);
    });

    test('بث التقدم العام يرى كل التنزيلات', () async {
      final List<DownloadProgress> events = <DownloadProgress>[];
      final StreamSubscription<DownloadProgress> subscription =
          downloads.progressStream.listen(events.add);
      addTearDown(subscription.cancel);

      final Stream<DownloadProgress> stream = downloads.download(
        url: Uri.parse('https://cdn.example.test/113.mp3'),
        fileName: 'الفلق',
      );
      final Future<List<DownloadProgress>> collected = stream.toList();
      await _tick();
      platform.emitProgress('الفلق.mp3', 10, 100);
      await _tick();
      platform.completeDownload(
        'الفلق.mp3',
        const DownloadedAudioFile(
          fileName: 'الفلق.mp3',
          uri: 'content://media/external/audio/media/10',
          sizeBytes: 100,
          kind: AudioSourceKind.mediaStore,
        ),
      );
      await collected;
      await _tick();
      expect(
        events.map((DownloadProgress e) => e.status),
        containsAllInOrder(<DownloadStatus>[
          DownloadStatus.downloading,
          DownloadStatus.completed,
        ]),
      );
    });
  });

  group('طبقة القنوات', () {
    final TestDefaultBinaryMessenger messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel(AudioChannels.player),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel(AudioChannels.downloads),
        null,
      );
      messenger.setMockStreamHandler(
        const EventChannel(AudioChannels.playerEvents),
        null,
      );
      messenger.setMockStreamHandler(
        const EventChannel(AudioChannels.downloadEvents),
        null,
      );
    });

    test('أوامر المشغل وأحداثه تمر بالقناة وتفسر', () async {
      final List<MethodCall> calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(
        const MethodChannel(AudioChannels.player),
        (MethodCall call) async {
          calls.add(call);
          return null;
        },
      );
      late MockStreamHandlerEventSink sink;
      messenger.setMockStreamHandler(
        const EventChannel(AudioChannels.playerEvents),
        MockStreamHandler.inline(
          onListen: (Object? arguments, MockStreamHandlerEventSink events) {
            sink = events;
          },
        ),
      );

      final MethodChannelAudioEnginePlatform platform =
          MethodChannelAudioEnginePlatform();
      final List<EngineEvent> events = <EngineEvent>[];
      final StreamSubscription<EngineEvent> subscription =
          platform.events.listen(events.add);
      addTearDown(subscription.cancel);
      await _tick();

      await platform.load(_trackA);
      await platform.play();
      await platform.seek(const Duration(seconds: 5));
      await platform.setSpeed(1.25);
      expect(
        calls.map((MethodCall c) => c.method),
        <String>['load', 'play', 'seek', 'setSpeed'],
      );
      final Map<Object?, Object?> loadArgs =
          calls.first.arguments as Map<Object?, Object?>;
      expect(loadArgs['kind'], 'remote');
      expect(loadArgs['uri'], _trackA.uri);
      expect(loadArgs['clipStartMs'], isNull);
      expect(loadArgs['clipEndMs'], isNull);

      await platform.load(_clipTrack);
      final Map<Object?, Object?> clipArgs =
          calls.last.arguments as Map<Object?, Object?>;
      expect(clipArgs['clipStartMs'], 7740);
      expect(clipArgs['clipEndMs'], 13000);

      sink.success(<String, Object?>{
        'type': 'state',
        'status': 'playing',
        'positionMs': 5000,
        'durationMs': 120000,
      });
      sink.success(<String, Object?>{
        'type': 'completed',
        'positionMs': 120000,
        'durationMs': 120000,
      });
      sink.success(<String, Object?>{
        'type': 'error',
        'code': 'playback_failed',
      });
      await _tick();

      expect(events[0], isA<EngineStateEvent>());
      expect(
        (events[0] as EngineStateEvent).position,
        const Duration(seconds: 5),
      );
      expect(events[1], isA<EngineCompletedEvent>());
      expect(events[2], isA<EngineErrorEvent>());
    });

    test('التنزيل بالقناة: بدء وتقدم وفحص وإلغاء مفسر', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel(AudioChannels.downloads),
        (MethodCall call) async {
          switch (call.method) {
            case 'startDownload':
              return <String, Object?>{
                'fileName': 'الإخلاص.mp3',
                'uri': 'content://media/external/audio/media/11',
                'sizeBytes': 2048,
                'kind': 'mediaStore',
              };
            case 'saveLocalFile':
              final Map<Object?, Object?> args =
                  call.arguments as Map<Object?, Object?>;
              expect(args['sourcePath'], '/cache/112001.mp3');
              return <String, Object?>{
                'fileName': 'الإخلاص الآية 1.mp3',
                'uri': 'content://media/external/audio/media/12',
                'sizeBytes': 2048,
                'kind': 'mediaStore',
              };
            case 'findDownload':
              return null;
            case 'cancelDownload':
              return true;
            case 'deleteDownload':
              return false;
            case 'requestMediaAccess':
              return true;
            default:
              return null;
          }
        },
      );
      late MockStreamHandlerEventSink sink;
      messenger.setMockStreamHandler(
        const EventChannel(AudioChannels.downloadEvents),
        MockStreamHandler.inline(
          onListen: (Object? arguments, MockStreamHandlerEventSink events) {
            sink = events;
          },
        ),
      );

      final MethodChannelDownloadPlatform platform =
          MethodChannelDownloadPlatform();
      final List<DownloadProgress> progress = <DownloadProgress>[];
      final StreamSubscription<DownloadProgress> subscription =
          platform.progress.listen(progress.add);
      addTearDown(subscription.cancel);
      await _tick();

      final DownloadedAudioFile file = await platform.start(
        downloadId: 'الإخلاص.mp3',
        url: Uri.parse('https://cdn.example.test/112.mp3'),
        fileName: 'الإخلاص.mp3',
        title: 'سورة الإخلاص',
        artist: 'مشاري راشد العفاسي',
      );
      expect(file.sizeBytes, 2048);
      expect(file.kind, AudioSourceKind.mediaStore);
      final DownloadedAudioFile saved = await platform.saveLocalFile(
        downloadId: 'الإخلاص الآية 1.mp3',
        sourcePath: '/cache/112001.mp3',
        fileName: 'الإخلاص الآية 1.mp3',
        title: 'سورة الإخلاص · الآية 1',
        artist: 'عبد الحليم حسين',
      );
      expect(saved.sizeBytes, 2048);
      expect(saved.kind, AudioSourceKind.mediaStore);
      expect(await platform.find('غير موجود.mp3'), isNull);
      expect(await platform.cancel('الإخلاص.mp3'), isTrue);
      expect(await platform.delete('الإخلاص.mp3'), isFalse);
      expect(await platform.requestMediaAccess(), isTrue);

      sink.success(<String, Object?>{
        'type': 'progress',
        'downloadId': 'الإخلاص.mp3',
        'fileName': 'الإخلاص.mp3',
        'receivedBytes': 512,
        'totalBytes': -1,
        'status': 'downloading',
      });
      await _tick();
      expect(progress.single.receivedBytes, 512);
      expect(progress.single.totalBytes, isNull);
      expect(progress.single.fraction, isNull);
    });

    test('خطأ القناة يتحول لرسالة عربية برمز ثابت', () async {
      messenger.setMockMethodCallHandler(
        const MethodChannel(AudioChannels.downloads),
        (MethodCall call) async {
          throw PlatformException(code: 'cancelled');
        },
      );
      final MethodChannelDownloadPlatform platform =
          MethodChannelDownloadPlatform();
      await expectLater(
        platform.start(
          downloadId: 'الإخلاص.mp3',
          url: Uri.parse('https://cdn.example.test/112.mp3'),
          fileName: 'الإخلاص.mp3',
        ),
        throwsA(
          isA<AudioException>()
              .having((AudioException e) => e.code, 'code', 'cancelled')
              .having(
                (AudioException e) => e.message,
                'message',
                'ألغي التنزيل.',
              ),
        ),
      );
    });
  });
}
