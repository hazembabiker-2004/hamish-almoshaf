/// إصلاح عبد الحليم حسين الجذري (حازم 2026-12-30): آية
/// تعلّم التلاوة ملف مفرد نحو 64kbps يجلب بنطاقه وحده من
/// حزمة إصدار المصدر v1.0 ويخزن محلياً ويجهز تاليه مسبقاً،
/// وبديله بث المقطع الحي، وسورته في القراء تتجاوز وسم ID3
/// الضخم قبل أول صوت مع بديل بلا تجاوز.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/ayah_zip_source.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

/// حزمة zip مصنوعة بصيغة حزمة المصدر الحقيقية: 6,348 ملف
/// آية مخزناً بلا ضغط بأسماء `halim/SSSAAA.mp3`.
Uint8List _syntheticZip() {
  final BytesBuilder body = BytesBuilder(copy: false);
  final BytesBuilder central = BytesBuilder(copy: false);
  int offset = 0;
  void addEntry(String key) {
    final Uint8List name = utf8.encode('halim/$key.mp3');
    final Uint8List data = Uint8List.fromList(
      List<int>.generate(2048, (int i) => (i * 7 + key.length) & 0xff),
    );
    data[0] = 0xff;
    data[1] = 0xf3;
    final int crc = ayahCrc32(data);
    final ByteData local = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, data.length, Endian.little)
      ..setUint32(22, data.length, Endian.little)
      ..setUint16(26, name.length, Endian.little);
    body
      ..add(local.buffer.asUint8List())
      ..add(name)
      ..add(data);
    final ByteData entry = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, data.length, Endian.little)
      ..setUint32(24, data.length, Endian.little)
      ..setUint16(28, name.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    central
      ..add(entry.buffer.asUint8List())
      ..add(name);
    offset += 30 + name.length + data.length;
  }

  for (int surah = 1; surah <= 114; surah++) {
    if (AyahAudioMirror.hasBasmala(surah)) {
      addEntry(AyahZipSource.ayahKey(surah, 0));
    }
    for (int ayah = 1; ayah <= kSurahAyahCounts[surah - 1]; ayah++) {
      addEntry(AyahZipSource.ayahKey(surah, ayah));
    }
  }
  final Uint8List cd = central.takeBytes();
  final ByteData eocd = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, AyahAudioMirror.filesPerTeacher, Endian.little)
    ..setUint16(10, AyahAudioMirror.filesPerTeacher, Endian.little)
    ..setUint32(12, cd.length, Endian.little)
    ..setUint32(16, offset, Endian.little);
  body
    ..add(cd)
    ..add(eocd.buffer.asUint8List());
  return body.takeBytes();
}

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<AudioTrack> loaded = <AudioTrack>[];
  int playCalls = 0;

  @override
  Stream<EngineEvent> get events => controller.stream;

  @override
  Future<void> load(AudioTrack track) async => loaded.add(track);

  @override
  Future<void> play() async {
    playCalls++;
    controller.add(
      const EngineStateEvent(
        status: PlaybackStatus.playing,
        position: Duration.zero,
        duration: Duration(seconds: 6),
      ),
    );
  }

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
  }) async =>
      DownloadedAudioFile(
        fileName: fileName,
        uri: '/music/$fileName',
        sizeBytes: 1,
        kind: AudioSourceKind.localFile,
      );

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

final class _MemoryTimingsStore implements AyahTimingsStore {
  final Map<AyahTeacher, String> stored = <AyahTeacher, String>{};

  @override
  Future<String?> read(AyahTeacher teacher) async => stored[teacher];

  @override
  Future<void> write(AyahTeacher teacher, String jsonText) async {
    stored[teacher] = jsonText;
  }
}

String _timingsJson(AyahTeacher teacher) {
  String padded(int surah) => surah.toString().padLeft(3, '0');
  return jsonEncode(<String, dynamic>{
    'id': teacher.mirrorId,
    'unit': 'seconds',
    'source': <String, dynamic>{
      'archive_org_item': teacher.archiveItem,
      'file_md5': <String, String>{
        for (int surah = 1; surah <= 114; surah++) padded(surah): 'a' * 32,
      },
    },
    'suras': <String, dynamic>{
      for (int surah = 1; surah <= 114; surah++)
        padded(surah): <String, dynamic>{
          if (AyahAudioMirror.hasBasmala(surah)) 'basmala': <double>[0, 4],
          'ayat': <String, List<double>>{
            for (int ayah = 1; ayah <= kSurahAyahCounts[surah - 1]; ayah++)
              '$ayah': <double>[
                (AyahAudioMirror.hasBasmala(surah) ? 4 : 0) + (ayah - 1) * 10,
                (AyahAudioMirror.hasBasmala(surah) ? 4 : 0) + ayah * 10,
              ],
          },
        },
    },
  });
}

void main() {
  late Uint8List zip;
  late Directory cacheDir;
  late List<({int start, int end})> ranges;

  AyahZipSource zipSource({bool fail = false}) => AyahZipSource(
        rangeFetcher: (Uri url, int start, int end) async {
          if (fail) {
            throw const AyahZipException('تعذر مصنع');
          }
          ranges.add((start: start, end: end));
          return Uint8List.sublistView(zip, start, end + 1);
        },
        sizeFetcher: (Uri url) async {
          if (fail) {
            throw const AyahZipException('تعذر مصنع');
          }
          return zip.length;
        },
        cacheDirProvider: () async => cacheDir,
      );

  setUp(() async {
    zip = _syntheticZip();
    ranges = <({int start, int end})>[];
    cacheDir = await Directory.systemTemp.createTemp('ayah_zip_test');
  });

  tearDown(() async {
    await cacheDir.delete(recursive: true);
  });

  test('فهرس الحزمة: 6,348 مدخلاً من ذيلها وآية بنطاقها وحده', () async {
    final AyahZipSource source = zipSource();
    final File file = await source.ayahFile(AyahTeacher.halim, 1, 1);
    expect(file.path, endsWith('001001.mp3'));
    expect(file.lengthSync(), 2048);
    // ذيل الفهرس مرة ثم نطاق الآية وحده، لا الحزمة كلها.
    expect(ranges, hasLength(2));
    expect(ranges.last.end - ranges.last.start, lessThan(4096));
    // الثانية من الذاكرة المؤقتة بلا أي طلب.
    ranges.clear();
    final File again = await source.ayahFile(AyahTeacher.halim, 1, 1);
    expect(again.path, file.path);
    expect(ranges, isEmpty);
    // فهرس مخزن: مصدر جديد يجلب الآية بلا ذيل فهرس.
    final AyahZipSource fresh = zipSource();
    await fresh.ayahFile(AyahTeacher.halim, 114, 6);
    expect(ranges, hasLength(1));
  });

  test('بايتات فاسدة لا تحفظ ولا تشغّل: بصمة الحزمة تحسم', () async {
    final AyahZipSource corrupt = AyahZipSource(
      rangeFetcher: (Uri url, int start, int end) async {
        final Uint8List slice =
            Uint8List.fromList(Uint8List.sublistView(zip, start, end + 1));
        if (end - start < 4096) {
          slice[100] ^= 0xff;
        }
        return slice;
      },
      sizeFetcher: (Uri url) async => zip.length,
      cacheDirProvider: () async => cacheDir,
    );
    await expectLater(
      corrupt.ayahFile(AyahTeacher.halim, 1, 1),
      throwsA(isA<AyahZipException>()),
    );
    expect(
      File('${cacheDir.path}/ayah_zip/halim/001001.mp3').existsSync(),
      isFalse,
    );
  });

  group('بوابة المعلّم والقراء', () {
    late _FakeEngine engine;
    late _FakeDownloads downloads;
    late AudioPlayerService player;
    late DownloadService downloadService;

    CoreReciterAudioGateway gateway({bool zipFails = false}) =>
        CoreReciterAudioGateway(
          player: player,
          downloads: downloadService,
          timings: AyahTimingsRepository(
            store: _MemoryTimingsStore(),
            fetcher: (Uri url) async {
              final AyahTeacher teacher = AyahTeacher.values.singleWhere(
                (AyahTeacher t) => url.path.endsWith('${t.mirrorId}.json'),
              );
              return _timingsJson(teacher);
            },
          ),
          ayahZip: zipSource(fail: zipFails),
        );

    setUp(() {
      engine = _FakeEngine();
      downloads = _FakeDownloads();
      player = AudioPlayerService.withPlatform(engine);
      downloadService = DownloadService.withPlatform(downloads);
    });

    tearDown(() async {
      await player.dispose();
      await downloadService.dispose();
      await downloads.dispose();
    });

    test('آية عبد الحليم ملف محلي مفرد بلا قص، والتالية تجهز مسبقاً', () async {
      final CoreReciterAudioGateway gate = gateway();
      addTearDown(gate.dispose);
      await gate.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 1, 1),
      );
      await Future<void>.delayed(Duration.zero);
      expect(engine.loaded.single.kind, AudioSourceKind.localFile);
      expect(engine.loaded.single.uri, endsWith('001001.mp3'));
      expect(engine.loaded.single.hasClip, isFalse);
      expect(engine.loaded.single.ayahNumber, 1);
      // الآية التالية جهزت في الذاكرة أثناء تشغيل الحالية.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        File('${cacheDir.path}/ayah_zip/halim/001002.mp3').existsSync(),
        isTrue,
      );
    });

    test('تعذر ملف الآية يرجع لمقطع السورة الحي بتوقيتاته', () async {
      final CoreReciterAudioGateway gate = gateway(zipFails: true);
      addTearDown(gate.dispose);
      await gate.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 1, 1),
      );
      await Future<void>.delayed(Duration.zero);
      expect(engine.loaded.single.uri, surahFileUrl(AyahTeacher.halim, 1));
      expect(engine.loaded.single.clipStart, Duration.zero);
      expect(engine.loaded.single.clipEnd, const Duration(seconds: 10));
      expect(engine.loaded.single.skipId3, isTrue);
    });

    test('سورة عبد الحليم في القراء تتجاوز وسم ID3، وغيره لا', () async {
      final CoreReciterAudioGateway gate = gateway();
      addTearDown(gate.dispose);
      final Reciter halim = kSudaneseReciters.singleWhere(
        (Reciter r) => r.id == 'abdul-halim-hussein',
      );
      await gate.play(AudioTrackRequest.forReciter(halim, 36));
      await Future<void>.delayed(Duration.zero);
      expect(engine.loaded.single.skipId3, isTrue);
      expect(
        engine.loaded.single.uri,
        'https://ia801506.us.archive.org/3/items/'
        'Abdualhaleem-Hussain/036.mp3',
      );
      await gate.play(
        AudioTrackRequest.forReciter(kSudaneseReciters.first, 36),
      );
      await Future<void>.delayed(Duration.zero);
      expect(engine.loaded.last.skipId3, isFalse);
    });
  });

  group('إكمال الآية كاملة بلا قطع للثلاثة', () {
    test('انتهاء مبكر لا يكمل ولا ينتقل، والنهاية الحقيقية تكمل مرة', () async {
      for (final AyahTeacher teacher in AyahTeacher.values) {
        final _FakeEngine engine = _FakeEngine();
        final AudioPlayerService service =
            AudioPlayerService.withPlatform(engine);
        int nextCalls = 0;
        final AudioTrack track = AudioTrack.localFile(
          id: '${teacher.reciterId}:1:1',
          title: 'سورة الفاتحة · الآية 1',
          uri: '/cache/${teacher.mirrorId}/001001.mp3',
          ayahNumber: 1,
        );
        await service.playTrack(
          track,
          nextTrackProvider: (AudioTrack finished) {
            nextCalls++;
            return null;
          },
        );
        await Future<void>.delayed(Duration.zero);
        expect(service.snapshot.status, PlaybackStatus.playing);
        final int playsBefore = engine.playCalls;
        // انتهاء مبكر عند ثانيتين من ست: لا إكمال ولا
        // انتقال، والصوت يستأنف من موضعه.
        engine.controller.add(
          const EngineCompletedEvent(
            position: Duration(seconds: 2),
            duration: Duration(seconds: 6),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(
          service.snapshot.status,
          PlaybackStatus.playing,
          reason: teacher.mirrorId,
        );
        expect(nextCalls, 0, reason: teacher.mirrorId);
        expect(engine.playCalls, greaterThan(playsBefore));
        // حالة اكتمال مبكرة أيضاً لا تكمل الآية.
        engine.controller.add(
          const EngineStateEvent(
            status: PlaybackStatus.completed,
            position: Duration(seconds: 4),
            duration: Duration(seconds: 6),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(service.snapshot.status, PlaybackStatus.playing);
        expect(nextCalls, 0, reason: teacher.mirrorId);
        // النهاية الحقيقية تكمل مرة واحدة وتنقل.
        engine.controller.add(
          const EngineCompletedEvent(
            position: Duration(seconds: 6),
            duration: Duration(seconds: 6),
          ),
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(service.snapshot.status, PlaybackStatus.completed);
        expect(nextCalls, 1, reason: teacher.mirrorId);
        await service.dispose();
      }
    });
  });
}
