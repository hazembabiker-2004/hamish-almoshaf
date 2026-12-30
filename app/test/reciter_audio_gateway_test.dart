/// محوّل بوابة القراء إلى محرك الصوت والتنزيل: تشغيل من المصدر
/// أو المنزّل، انتقال للسورة التالية المتاحة، تنزيل كل القراء
/// باسم عربي وبترويسات مصدرهم، وإدارة تنزيلات بفحص المنزّل
/// وإلغاء الجاري وحذف المنزّل.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<AudioTrack> loaded = <AudioTrack>[];

  @override
  Stream<EngineEvent> get events => controller.stream;

  void emit(PlaybackStatus status) {
    controller.add(
      EngineStateEvent(
        status: status,
        position: Duration.zero,
        duration: const Duration(minutes: 2),
      ),
    );
  }

  void complete() {
    controller.add(
      const EngineCompletedEvent(
        position: Duration(minutes: 2),
        duration: Duration(minutes: 2),
      ),
    );
  }

  @override
  Future<void> load(AudioTrack track) async => loaded.add(track);

  @override
  Future<void> play() async => emit(PlaybackStatus.playing);

  @override
  Future<void> pause() async => emit(PlaybackStatus.paused);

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
  final List<Map<String, String>> startedHeaders = <Map<String, String>>[];
  final List<String> deletedFileNames = <String>[];
  final List<String> cancelledIds = <String>[];
  final Map<String, DownloadedAudioFile> files =
      <String, DownloadedAudioFile>{};
  DownloadedAudioFile? findResult;
  bool hangDownloads = false;
  Completer<DownloadedAudioFile>? _hanging;

  @override
  Stream<DownloadProgress> get progress => controller.stream;

  @override
  Future<DownloadedAudioFile> start({
    required String downloadId,
    required Uri url,
    required String fileName,
    String? title,
    String? artist,
    Map<String, String> headers = const <String, String>{},
  }) async {
    startedFileNames.add(fileName);
    startedUrls.add(url);
    startedHeaders.add(headers);
    if (hangDownloads) {
      _hanging = Completer<DownloadedAudioFile>();
      return _hanging!.future;
    }
    final DownloadedAudioFile file = DownloadedAudioFile(
      fileName: fileName,
      uri: 'content://media/external/audio/media/1',
      sizeBytes: 1234,
      kind: AudioSourceKind.mediaStore,
    );
    files[fileName] = file;
    return file;
  }

  @override
  Future<bool> cancel(String downloadId) async {
    cancelledIds.add(downloadId);
    final Completer<DownloadedAudioFile>? hanging = _hanging;
    if (hanging != null && !hanging.isCompleted) {
      hanging.completeError(
        const AudioException('ألغي التنزيل.', code: 'cancelled'),
      );
      return true;
    }
    return false;
  }

  @override
  Future<DownloadedAudioFile?> find(String fileName) async =>
      files[fileName] ?? findResult;

  @override
  Future<bool> delete(String fileName) async {
    deletedFileNames.add(fileName);
    return files.remove(fileName) != null;
  }

  @override
  Future<bool> requestMediaAccess() async => true;

  Future<void> dispose() => controller.close();
}

Future<void> _tick() => Future<void>.delayed(Duration.zero);

void main() {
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

  test('تشغيل سورة من رابط mp3quran وانتقال تلقائي للتالية', () async {
    final Reciter nourin = reciterById('nourin-mohamed-siddig')!;
    await gateway.play(AudioTrackRequest.forReciter(nourin, 1));
    await _tick();
    expect(engine.loaded.single.uri,
        'https://cdn.mp3quran.net/audio/noreen-siddiq/r1/001.mp3');
    expect(gateway.playbackState.value.isPlaying, isTrue);
    expect(gateway.playbackState.value.request?.surahNumber, 1);

    engine.complete();
    await _tick();
    await _tick();
    expect(engine.loaded.last.uri, endsWith('/002.mp3'));
    expect(gateway.playbackState.value.request?.surahNumber, 2);
  });

  test('الانتقال يتخطى غياب المختارات عند همام', () async {
    final Reciter hammam = reciterById('hammam-taj-alsir')!;
    await gateway.play(AudioTrackRequest.forReciter(hammam, 28));
    await _tick();
    engine.complete();
    await _tick();
    await _tick();
    expect(engine.loaded.last.uri, endsWith('/031.mp3'));
    expect(gateway.playbackState.value.request?.surahNumber, 31);
  });

  test('وضاح يرسل ترويسة Referer من IslamWeb', () async {
    final Reciter waddah = reciterById('waddah-khidir-hussein')!;
    await gateway.play(AudioTrackRequest.forReciter(waddah, 37));
    await _tick();
    expect(engine.loaded.single.uri, endsWith('/037.mp3'));
    expect(
      engine.loaded.single.headers['Referer'],
      'https://audio.islamweb.net/',
    );
  });

  test('المنزّل في التخزين العام يشغّل قبل الرابط', () async {
    downloads.findResult = const DownloadedAudioFile(
      fileName: 'نورين محمد صديق - 001 الفاتحة.mp3',
      uri: 'content://media/external/audio/media/7',
      sizeBytes: 999,
      kind: AudioSourceKind.mediaStore,
    );
    final Reciter nourin = reciterById('nourin-mohamed-siddig')!;
    await gateway.play(AudioTrackRequest.forReciter(nourin, 1));
    await _tick();
    expect(engine.loaded.single.kind, AudioSourceKind.mediaStore);
    expect(
      gateway.downloadStates.value['nourin-mohamed-siddig:1']?.status,
      AudioDownloadStatus.downloaded,
    );
  });

  test('تنزيل المسموح باسم عربي إلى التخزين العام', () async {
    final Reciter alzain = reciterById('alzain-mohamed-ahmed')!;
    await gateway.download(AudioTrackRequest.forReciter(alzain, 36));
    expect(
      downloads.startedFileNames.single,
      'الزين محمد أحمد - 036 يس.mp3',
    );
    expect(
      downloads.startedUrls.single.toString(),
      'https://cdn.mp3quran.net/audio/zain-ahmad/r1/036.mp3',
    );
    expect(
      gateway.downloadStates.value['alzain-mohamed-ahmed:36']?.status,
      AudioDownloadStatus.downloaded,
    );
  });

  test('تنزيل من كان بثاً فقط مفتوح ككل القراء', () async {
    final Reciter saleh = reciterById('saleh-ahmed-saleh')!;
    await gateway.download(AudioTrackRequest.forReciter(saleh, 1));
    expect(
      downloads.startedFileNames.single,
      'صالح أحمد صالح - 001 الفاتحة.mp3',
    );
    final AudioDownloadState state =
        gateway.downloadStates.value['saleh-ahmed-saleh:1']!;
    expect(state.status, AudioDownloadStatus.downloaded);
    expect(state.sizeBytes, 1234);
  });

  test('تنزيل وضاح يرسل Referer فلا يحفظ صفحة مكان السورة', () async {
    final Reciter waddah = reciterById('waddah-khidir-hussein')!;
    await gateway.download(AudioTrackRequest.forReciter(waddah, 37));
    expect(downloads.startedUrls.single.toString(), endsWith('/037.mp3'));
    expect(
      downloads.startedHeaders.single['Referer'],
      'https://audio.islamweb.net/',
    );
    expect(
      gateway.downloadStates.value['waddah-khidir-hussein:37']?.status,
      AudioDownloadStatus.downloaded,
    );
  });

  test('فحص المنزّلة عند الفتح يظهرها بحجمها والغائبة غير منزّلة', () async {
    final Reciter hammam = reciterById('hammam-taj-alsir')!;
    downloads.files['همام تاج السر - 001 الفاتحة.mp3'] =
        const DownloadedAudioFile(
      fileName: 'همام تاج السر - 001 الفاتحة.mp3',
      uri: 'content://media/external/audio/media/9',
      sizeBytes: 5 * 1024 * 1024,
      kind: AudioSourceKind.mediaStore,
    );
    await gateway.refreshDownloadedStates(<AudioTrackRequest>[
      AudioTrackRequest.forReciter(hammam, 1),
      AudioTrackRequest.forReciter(hammam, 2),
    ]);
    final AudioDownloadState present =
        gateway.downloadStates.value['hammam-taj-alsir:1']!;
    expect(present.status, AudioDownloadStatus.downloaded);
    expect(present.sizeBytes, 5 * 1024 * 1024);
    expect(
      gateway.downloadStates.value['hammam-taj-alsir:2']?.status,
      AudioDownloadStatus.notDownloaded,
    );
    expect(formatDownloadSize(5 * 1024 * 1024), '5.0 ميغابايت');
    expect(formatDownloadSize(2048), '2.0 كيلوبايت');
  });

  test('حذف المنزّلة يرجع حالتها غير منزّلة', () async {
    final Reciter alzain = reciterById('alzain-mohamed-ahmed')!;
    final AudioTrackRequest request = AudioTrackRequest.forReciter(alzain, 36);
    await gateway.download(request);
    expect(
      gateway.downloadStates.value[request.key]?.isDownloaded,
      isTrue,
    );
    expect(await gateway.deleteDownload(request), isTrue);
    expect(
      downloads.deletedFileNames.single,
      'الزين محمد أحمد - 036 يس.mp3',
    );
    expect(
      gateway.downloadStates.value[request.key]?.status,
      AudioDownloadStatus.notDownloaded,
    );
  });

  test('إلغاء الجاري يرجعه غير منزّلة لا خطأ', () async {
    downloads.hangDownloads = true;
    final Reciter nourin = reciterById('nourin-mohamed-siddig')!;
    final AudioTrackRequest request = AudioTrackRequest.forReciter(nourin, 2);
    final Future<void> downloading = gateway.download(request);
    await _tick();
    await _tick();
    expect(
      gateway.downloadStates.value[request.key]?.status,
      AudioDownloadStatus.downloading,
    );
    expect(await gateway.cancelDownload(request), isTrue);
    await downloading;
    expect(
      gateway.downloadStates.value[request.key]?.status,
      AudioDownloadStatus.notDownloaded,
    );
  });

  test('آية بآية بلا مقطع حي يعلن بصدق ولا يشغّل شيئاً', () async {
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
    expect(gateway.playbackState.value.message, contains('مقطعاً حياً'));
  });
}
