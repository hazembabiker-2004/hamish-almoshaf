/// تزامن المشغل الواحد والمتابعة: أحداث مقطع سابق لا تفسد
/// مقطعاً جديداً، إيقاف أثناء التحميل أو التجهيز لا يبدأ بعده
/// صوت، زر التالي صادق، التجهيز يوقف المتابعة، والاستئناف
/// بعد خطأ أو إيقاف كامل يعيد التحميل فعلاً.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';

Future<void> _tick([int times = 3]) async {
  for (int i = 0; i < times; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

const AudioTrack _trackA = AudioTrack.remote(
  id: 'reciter-x:112',
  title: 'سورة الإخلاص',
  uri: 'https://cdn.example.test/112.mp3',
  reciterName: 'قارئ',
  surahNumber: 112,
);
const AudioTrack _trackB = AudioTrack.remote(
  id: 'reciter-x:113',
  title: 'سورة الفلق',
  uri: 'https://cdn.example.test/113.mp3',
  reciterName: 'قارئ',
  surahNumber: 113,
);
const AudioTrack _trackC = AudioTrack.remote(
  id: 'reciter-x:114',
  title: 'سورة الناس',
  uri: 'https://cdn.example.test/114.mp3',
  reciterName: 'قارئ',
  surahNumber: 114,
);

final class _FakeQueueEngine implements QueueAudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<String> calls = <String>[];
  final List<AudioTrack> loadedTracks = <AudioTrack>[];
  final List<({String currentId, AudioTrack? previous, AudioTrack? next})>
      contexts =
      <({String currentId, AudioTrack? previous, AudioTrack? next})>[];
  Completer<void>? loadGate;

  @override
  Stream<EngineEvent> get events => controller.stream;

  void emitState(
    PlaybackStatus status,
    AudioTrack track, {
    Duration position = Duration.zero,
    Duration duration = const Duration(minutes: 2),
    bool buffering = false,
    bool hasNext = false,
    bool hasPrevious = false,
  }) {
    controller.add(
      EngineStateEvent(
        status: status,
        position: position,
        duration: duration,
        trackId: track.id,
        track: track,
        buffering: buffering,
        hasNext: hasNext,
        hasPrevious: hasPrevious,
      ),
    );
  }

  @override
  Future<void> load(AudioTrack track) async {
    calls.add('load');
    loadedTracks.add(track);
    await loadGate?.future;
  }

  @override
  Future<void> setQueue(
    List<AudioTrack> tracks,
    int index, {
    bool autoplay = true,
  }) async {
    calls.add('setQueue');
  }

  @override
  Future<void> setQueueContext({
    required String currentId,
    AudioTrack? previous,
    AudioTrack? next,
  }) async {
    calls.add('setQueueContext');
    contexts.add((currentId: currentId, previous: previous, next: next));
  }

  @override
  Future<void> next() async => calls.add('next');

  @override
  Future<void> previous() async => calls.add('previous');

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> seek(Duration position) async => calls.add('seek');

  @override
  Future<void> setSpeed(double speed) async => calls.add('setSpeed');

  @override
  Future<void> dispose() async {
    calls.add('dispose');
    await controller.close();
  }
}

final class _FakeTimingsStore implements AyahTimingsStore {
  @override
  Future<String?> read(AyahTeacher teacher) async => null;

  @override
  Future<void> write(AyahTeacher teacher, String jsonText) async {}
}

String _timingsJson(AyahTeacher teacher) {
  final Map<String, Object?> suras = <String, Object?>{};
  for (int surah = 1; surah <= 114; surah++) {
    double at = 0;
    List<double> segment() {
      final List<double> value = <double>[at, at + 2];
      at += 2;
      return value;
    }

    suras[surah.toString().padLeft(3, '0')] = <String, Object?>{
      if (AyahAudioMirror.hasBasmala(surah)) 'basmala': segment(),
      'ayat': <String, Object?>{
        for (int ayah = 1; ayah <= kSurahAyahCounts[surah - 1]; ayah++)
          '$ayah': segment(),
      },
    };
  }
  return jsonEncode(<String, Object?>{
    'id': teacher.mirrorId,
    'unit': 'seconds',
    'source': <String, Object?>{
      'archive_org_item': teacher.archiveItem,
      'file_md5': <String, Object?>{
        for (int surah = 1; surah <= 114; surah++)
          surah.toString().padLeft(3, '0'): '0' * 32,
      },
    },
    'suras': suras,
  });
}

final class _FakeGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  int pauses = 0;
  int resumes = 0;

  void emit(AudioPlaybackState state) => _playback.value = state;

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      ValueNotifier<Map<String, AudioDownloadState>>(
        const <String, AudioDownloadState>{},
      );

  @override
  Future<void> play(AudioTrackRequest request) async {}

  @override
  Future<void> pause() async => pauses++;

  @override
  Future<void> resume() async => resumes++;

  @override
  Future<void> stop() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async => null;

  @override
  Future<void> download(AudioTrackRequest request) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('تزامن خدمة المشغل الواحد', () {
    late _FakeQueueEngine engine;
    late AudioPlayerService player;

    setUp(() {
      engine = _FakeQueueEngine();
      player = AudioPlayerService.withPlatform(engine);
    });

    tearDown(() async {
      await player.dispose();
    });

    test('أحداث مقطع سابق متأخرة لا تفسد مقطعاً جديداً يحمّل', () async {
      await player.playTrack(_trackA);
      engine.emitState(PlaybackStatus.playing, _trackA);
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);

      engine.loadGate = Completer<void>();
      final Future<void> playingB = player.playTrack(_trackB);
      // نبض السابق وانتهاؤه وخطؤه وصلوا بعد طلب الجديد.
      engine.emitState(PlaybackStatus.playing, _trackA);
      engine.controller.add(
        const EngineCompletedEvent(
          position: Duration(minutes: 2),
          duration: Duration(minutes: 2),
          trackId: 'reciter-x:112',
        ),
      );
      engine.controller.add(
        const EngineErrorEvent(message: 'خطأ سابق', trackId: 'reciter-x:112'),
      );
      await _tick();
      expect(player.currentTrack, _trackB);
      expect(player.snapshot.status, PlaybackStatus.loading);

      engine.loadGate!.complete();
      engine.loadGate = null;
      await playingB;
      engine.emitState(PlaybackStatus.playing, _trackB);
      await _tick();
      expect(player.currentTrack, _trackB);
      expect(player.snapshot.status, PlaybackStatus.playing);
    });

    test('إيقاف مؤقت أثناء التحميل يمنع بدء الصوت عند جاهزيته', () async {
      engine.loadGate = Completer<void>();
      final Future<void> playing = player.playTrack(_trackA);
      await player.pause();
      engine.loadGate!.complete();
      engine.loadGate = null;
      await playing;
      await _tick();
      expect(engine.calls, contains('pause'));
      expect(engine.calls, isNot(contains('play')));
      expect(player.snapshot.status, PlaybackStatus.paused);
    });

    test('زر التالي صادق بعد حل الجارين: آية بلا تالٍ لا تفعّله', () async {
      await player.playTrack(
        _trackB,
        nextTrackProvider: (AudioTrack finished) async => null,
        previousTrackProvider: (AudioTrack current) async => _trackA,
      );
      await _tick();
      expect(player.snapshot.hasNext, isFalse);
      expect(player.snapshot.hasPrevious, isTrue);
      expect(engine.contexts.last.currentId, _trackB.id);
      expect(engine.contexts.last.next, isNull);
      expect(engine.contexts.last.previous, _trackA);
    });

    test('تجهيز البيانات حالة تشغيل بموضع واقف للمتابعة', () async {
      await player.playTrack(_trackA);
      engine.emitState(
        PlaybackStatus.playing,
        _trackA,
        position: const Duration(seconds: 30),
        buffering: true,
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);
      expect(player.snapshot.buffering, isTrue);
      expect(player.snapshot.position, const Duration(seconds: 30));
    });

    test('استئناف بعد خطأ وبعد إيقاف كامل يعيد تحميل المقطع', () async {
      await player.playTrack(_trackA);
      engine.emitState(PlaybackStatus.playing, _trackA);
      await _tick();
      engine.controller.add(
        const EngineErrorEvent(message: 'تعذر', trackId: 'reciter-x:112'),
      );
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.error);

      await player.resume();
      expect(engine.loadedTracks, hasLength(2));
      engine.emitState(PlaybackStatus.playing, _trackA);
      await _tick();
      expect(player.snapshot.status, PlaybackStatus.playing);

      await player.stop();
      expect(player.snapshot.status, PlaybackStatus.idle);
      expect(player.snapshot.hasNext, isFalse);
      await player.resume();
      expect(engine.loadedTracks, hasLength(3));
      expect(engine.calls.last, 'play');
    });

    test('مقطع مستعاد يربط ردّي النداء بلا مقاطعة وتاليه يعمل', () async {
      // حالة الأصلي عند فتح التطبيق: مقطع يعمل بلا ردّي نداء
      // في هذه الجلسة، وقائمته تعرف تالياً.
      engine.emitState(PlaybackStatus.playing, _trackB, hasNext: true);
      await _tick();
      expect(player.currentTrack, _trackB);
      expect(engine.contexts, isEmpty);

      await player.next();
      expect(engine.calls, contains('next'));

      player.attachTrackProviders(
        nextTrackProvider: (AudioTrack finished) async => _trackC,
        previousTrackProvider: (AudioTrack current) async => _trackA,
      );
      await _tick();
      expect(engine.contexts.last.currentId, _trackB.id);
      expect(engine.contexts.last.next, _trackC);
      expect(player.snapshot.hasNext, isTrue);
    });
  });

  group('بوابة الصوت والمتابعة', () {
    late _FakeQueueEngine engine;
    late AudioPlayerService player;

    setUp(() {
      engine = _FakeQueueEngine();
      player = AudioPlayerService.withPlatform(engine);
    });

    tearDown(() async {
      await player.dispose();
    });

    test('إيقاف أثناء جلب توقيتات الآية يلغي بدءها واستئنافها يشغلها',
        () async {
      final Completer<String> fetched = Completer<String>();
      final CoreReciterAudioGateway gateway = CoreReciterAudioGateway(
        player: player,
        timings: AyahTimingsRepository(
          fetcher: (Uri url) => fetched.future,
          store: _FakeTimingsStore(),
        ),
      );
      final Reciter teacher = reciterById(AyahTeacher.hajali.reciterId)!;
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(teacher, 1, 1);

      final Future<void> playing = gateway.play(request);
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.loading);
      await gateway.pause();
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.paused);
      expect(gateway.playbackState.value.request?.key, request.key);

      fetched.complete(_timingsJson(AyahTeacher.hajali));
      await playing;
      await _tick();
      expect(engine.loadedTracks, isEmpty);
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.paused);

      await gateway.resume();
      expect(engine.loadedTracks, hasLength(1));
      expect(engine.loadedTracks.single.hasClip, isTrue);
      engine.emitState(PlaybackStatus.playing, engine.loadedTracks.single);
      await _tick();
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.playing);
      expect(gateway.playbackState.value.request?.ayahNumber, 1);
      gateway.dispose();
    });

    test('نبض مقطع سابق لا يرجع الشاشات إليه فوق طلب جديد', () async {
      final CoreReciterAudioGateway gateway =
          CoreReciterAudioGateway(player: player);
      const AudioTrackRequest requestA = AudioTrackRequest(
        reciterId: 'reciter-x',
        reciterName: 'قارئ',
        surahNumber: 112,
        surahName: 'الإخلاص',
        audioUrl: 'https://cdn.example.test/112.mp3',
      );
      const AudioTrackRequest requestB = AudioTrackRequest(
        reciterId: 'reciter-x',
        reciterName: 'قارئ',
        surahNumber: 113,
        surahName: 'الفلق',
        audioUrl: 'https://cdn.example.test/113.mp3',
      );
      await gateway.play(requestA);
      engine.emitState(PlaybackStatus.playing, _trackA);
      await _tick();
      expect(gateway.playbackState.value.request?.key, requestA.key);

      await gateway.play(requestB);
      // صوت السابق أوقف فور طلب الجديد فلا يعمل خلف تحميله.
      expect(engine.calls, contains('pause'));
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.loading);
      engine.emitState(
        PlaybackStatus.playing,
        _trackA,
        position: const Duration(seconds: 40),
      );
      await _tick();
      expect(gateway.playbackState.value.request?.key, requestB.key);
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.loading);

      engine.emitState(PlaybackStatus.playing, _trackB);
      await _tick();
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.playing);
      expect(gateway.playbackState.value.request?.key, requestB.key);
      gateway.dispose();
    });

    test('متابعة آية وكلمة من توقيتات موثقة وموضع فعلي', () {
      final AyahTimings timings = AyahTimings.parse(
        AyahTeacher.hajali,
        _timingsJson(AyahTeacher.hajali),
      );
      // سورة البقرة: بسملة 0-2، آية1: 2-4، آية2: 4-6 ثوانٍ.
      final AyahSegment segment =
          timings.ayahAt(2, const Duration(milliseconds: 4800));
      expect(segment.ayahNumber, 2);
      final double fraction = progressFraction(
        const Duration(milliseconds: 4800) - segment.start,
        segment.duration,
      );
      expect(fraction, 0.4);
      final List<String> words = ayahWords('ذَٰلِكَ الْكِتَابُ لَا رَيْبَ');
      expect(wordIndexAt(words, 0), 0);
      expect(wordIndexAt(words, fraction), 1);
      expect(wordIndexAt(words, 0.99), words.length - 1);

      // استكمال واقف تحت آخر موضع مبلغ بهامش المعايرة،
      // فلا يسبق الصوت ولا يبلغ نهاية المقطع وحده إن
      // انقطعت التحديثات.
      final SmoothPosition smooth = SmoothPosition();
      final DateTime at = DateTime.utc(2026);
      smooth.report(
        position: const Duration(milliseconds: 9500),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: true,
        at: at,
      );
      expect(
        smooth.estimate(at: at.add(const Duration(minutes: 1))),
        const Duration(milliseconds: 9480),
      );
    });
  });

  testWidgets('شريط المشغل زرّه يعمل أثناء التجهيز وبعد الخطأ',
      (WidgetTester tester) async {
    final _FakeGateway gateway = _FakeGateway();
    const AudioTrackRequest request = AudioTrackRequest(
      reciterId: 'reciter-x',
      reciterName: 'قارئ',
      surahNumber: 112,
      surahName: 'الإخلاص',
      audioUrl: 'https://cdn.example.test/112.mp3',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: GlobalPlayerBar(gateway: gateway),
          ),
        ),
      ),
    );
    gateway.emit(
      const AudioPlaybackState(
        status: AudioPlaybackStatus.loading,
        request: request,
        duration: Duration(minutes: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('player-toggle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('player-toggle')));
    await tester.pump();
    expect(gateway.pauses, 1);

    gateway.emit(
      const AudioPlaybackState(
        status: AudioPlaybackStatus.error,
        request: request,
        message: 'تعذر التشغيل',
        duration: Duration(minutes: 2),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('player-toggle')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('player-toggle')));
    await tester.pump();
    expect(gateway.resumes, 1);
  });
}
