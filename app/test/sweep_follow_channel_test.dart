/// مسح التظليل داخل الكلمة والحرف، ونجاة قناة أحداث
/// المشغل من سباق تسجيلها المؤجل بعد الإقلاع (سبب تعطل
/// المشغل الداخلي وعدم اتساقه)، ومتابعة المصحف التلقائية
/// لأي تلاوة جارية بتقدير متناسب صادق عند غياب التوقيتات.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_platform.dart';
import 'package:hamish_almushaf/core/audio/method_channel_audio_platform.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';

import 'helpers/hamish_harness.dart';
import 'mushaf/fake_repositories.dart';

class _FakeGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );

  void emit(AudioPlaybackState state) => _playback.value = state;

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      _downloads;

  @override
  Future<void> play(AudioTrackRequest request) async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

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
  group('مسح التظليل حرفاً حرفاً', () {
    test('الكلمة الجارية وكسرها من بداية الآية إلى نهايتها', () {
      final List<String> words = ayahWords('إِيَّاكَ نَعْبُدُ وَإِيَّاكَ');
      expect(wordSweepAt(words, 0), (wordIndex: 0, wordFraction: 0));
      final ({int wordIndex, double wordFraction}) mid =
          wordSweepAt(words, 0.5);
      expect(mid.wordIndex, 2);
      expect(mid.wordFraction, greaterThan(0));
      expect(mid.wordFraction, lessThan(1));
      expect(wordSweepAt(words, 1), (wordIndex: 2, wordFraction: 1));
      expect(wordSweepAt(words, 2), (wordIndex: 2, wordFraction: 1));
      // المسح متصل لا يقفز: كسر الكلمة يزيد بزيادة كسر الآية.
      double previous = -1;
      for (double f = 0; f <= 1; f += 0.01) {
        final ({int wordIndex, double wordFraction}) sweep =
            wordSweepAt(words, f);
        final double absolute = sweep.wordIndex + sweep.wordFraction;
        expect(absolute, greaterThanOrEqualTo(previous));
        previous = absolute;
      }
    });

    test('الحرف الجاري يمسح جزئياً لا يضاء كاملاً قبل نطقه', () {
      final List<String> clusters = letterClusters('نَعْبُدُ');
      expect(clusters, hasLength(4));
      expect(letterSweep('نَعْبُدُ', 0), <double>[0, 0, 0, 0]);
      final List<double> sweep = letterSweep('نَعْبُدُ', 0.375);
      expect(sweep[0], 1);
      expect(sweep[1], 0.5);
      expect(sweep[2], 0);
      expect(letterSweep('نَعْبُدُ', 1), <double>[1, 1, 1, 1]);
    });

    test('تقدير الآية داخل سورة بلا توقيتات متناسب بوزنها', () {
      const List<int> weights = <int>[10, 30, 60];
      expect(estimateAyahAt(weights, 0).index, 0);
      expect(estimateAyahAt(weights, 0.2).index, 1);
      expect(estimateAyahAt(weights, 0.2).ayahFraction, closeTo(0.33, 0.01));
      expect(estimateAyahAt(weights, 1), (index: 2, ayahFraction: 1));
    });

    test('الموضع لا يرتد للخلف ويقف بوقوف القارئ وينقل بالنقل', () {
      final SmoothPosition smooth = SmoothPosition();
      final DateTime at = DateTime.utc(2026);
      smooth.report(
        position: const Duration(seconds: 2),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: true,
        at: at,
      );
      // الاستكمال خلف آخر موضع مبلغ بهامش المعايرة
      // وسقفه تحته، فلا يسبق التظليل الصوت أبداً.
      expect(
        smooth.estimate(at: at.add(const Duration(milliseconds: 500))),
        const Duration(milliseconds: 1980),
      );
      // موضع مبلغ متأخر قليلاً لا يرد التظليل للخلف.
      smooth.report(
        position: const Duration(milliseconds: 2300),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: true,
        at: at.add(const Duration(milliseconds: 500)),
      );
      expect(
        smooth.estimate(at: at.add(const Duration(milliseconds: 500))),
        const Duration(milliseconds: 1980),
      );
      // وقف القارئ: التظليل يستقر خلف موضع وقوفه
      // بهامش المعايرة ولا يجري بعده.
      smooth.report(
        position: const Duration(milliseconds: 2600),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: false,
        at: at.add(const Duration(seconds: 1)),
      );
      expect(
        smooth.estimate(at: at.add(const Duration(seconds: 9))),
        const Duration(milliseconds: 2280),
      );
      // نقل للخلف أو مقطع جديد: يبدأ من موضعه لا من قبله.
      smooth.report(
        position: Duration.zero,
        duration: const Duration(seconds: 4),
        speed: 1,
        playing: true,
        at: at.add(const Duration(seconds: 2)),
      );
      expect(
        smooth.estimate(at: at.add(const Duration(seconds: 2))),
        Duration.zero,
      );
    });
  });

  group('قناة المشغل وسباق تسجيلها المؤجل', () {
    test('الأحداث تصل ولو استمع قبل تسجيل القناة الأصلية', () async {
      // محاكاة الجهاز صدقاً: لا معالج مسجل أصلاً أولاً،
      // ففشل تفعيل EventChannel يبتلع في FlutterError ولا
      // يصل خطأً في البث (sink.error محاكاة كاذبة كانت
      // تمرّ والجهاز يفشل). التسجيل يأتي متأخراً كما في
      // MainActivity بعد الإقلاع، وإعادة الاستماع الدورية
      // وحدها تلتقطه.
      const EventChannel eventsChannel = EventChannel('test/audio_events');
      final FlutterExceptionHandler? oldOnError = FlutterError.onError;
      FlutterError.onError = (_) {};
      addTearDown(() => FlutterError.onError = oldOnError);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventsChannel, null);
      int listens = 0;
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockStreamHandler(
          eventsChannel,
          MockStreamHandler.inline(
            onListen: (Object? arguments, MockStreamHandlerEventSink sink) {
              listens++;
              sink.success(<String, Object?>{
                'type': 'state',
                'status': 'playing',
                'positionMs': 3000,
                'durationMs': 10000,
                'speed': 1.0,
                'hasNext': true,
                'hasPrevious': false,
                'queueIndex': 0,
                'queueLength': 3,
                'bufferedPositionMs': 5000,
                'buffering': false,
                'trackId': 'r:1',
                'track': <String, Object?>{
                  'id': 'r:1',
                  'kind': 'remote',
                  'uri': 'https://example.invalid/001.mp3',
                  'title': 'الفاتحة',
                },
              });
            },
          ),
        );
      });
      final MethodChannelAudioEnginePlatform platform =
          MethodChannelAudioEnginePlatform(
        methodChannel: const MethodChannel('test/audio'),
        eventChannel: eventsChannel,
      );
      final EngineEvent received =
          await platform.events.first.timeout(const Duration(seconds: 5));
      expect(listens, greaterThanOrEqualTo(1));
      final EngineStateEvent event = received as EngineStateEvent;
      expect(event.status, PlaybackStatus.playing);
      expect(event.position, const Duration(seconds: 3));
      expect(event.track?.id, 'r:1');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventsChannel, null);
    });

    test('استطلاع الحالة يحمل الموضع إن ماتت قناة الأحداث', () async {
      // قناة أحداث بلا معالج أبداً، وقناة أوامر حية ترد
      // getState: الحالة والموضع يصلان بالاستطلاع وحده،
      // فلا تجمد الشاشات والتتبع والصوت يعمل.
      const MethodChannel methods = MethodChannel('test/audio_poll');
      const EventChannel eventsChannel = EventChannel('test/audio_events_poll');
      final FlutterExceptionHandler? oldOnError = FlutterError.onError;
      FlutterError.onError = (_) {};
      addTearDown(() => FlutterError.onError = oldOnError);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(eventsChannel, null);
      int positionMs = 1000;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methods, (MethodCall call) async {
        if (call.method == 'getState') {
          positionMs += 250;
          return <String, Object?>{
            'type': 'state',
            'status': 'playing',
            'positionMs': positionMs,
            'durationMs': 10000,
            'speed': 1.0,
            'hasNext': false,
            'hasPrevious': false,
            'queueIndex': 0,
            'queueLength': 1,
            'bufferedPositionMs': 9000,
            'buffering': false,
            'trackId': 'r:1',
            'track': <String, Object?>{
              'id': 'r:1',
              'kind': 'remote',
              'uri': 'https://example.invalid/001.mp3',
              'title': 'الفاتحة',
            },
          };
        }
        return null;
      });
      final MethodChannelAudioEnginePlatform platform =
          MethodChannelAudioEnginePlatform(
        methodChannel: methods,
        eventChannel: eventsChannel,
      );
      final Future<List<EngineEvent>> eventsFuture =
          platform.events.take(2).toList();
      await platform.play();
      final List<EngineEvent> events =
          await eventsFuture.timeout(const Duration(seconds: 5));
      expect(events, hasLength(2));
      final EngineStateEvent first = events.first as EngineStateEvent;
      final EngineStateEvent second = events.last as EngineStateEvent;
      expect(first.status, PlaybackStatus.playing);
      expect(second.position, greaterThan(first.position));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methods, null);
    });

    test('أمر قبل تسجيل القناة يعاد فيعمل لا يخطئ', () async {
      const MethodChannel methods = MethodChannel('test/audio_methods');
      int calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methods, (MethodCall call) async {
        calls++;
        if (calls <= 2) {
          throw MissingPluginException('not registered yet');
        }
        return null;
      });
      final MethodChannelAudioEnginePlatform platform =
          MethodChannelAudioEnginePlatform(
        methodChannel: methods,
        eventChannel: const EventChannel('test/audio_events_2'),
      );
      await platform.play().timeout(const Duration(seconds: 5));
      expect(calls, 3);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methods, null);
    });
  });

  group('مسح الكلمة في صفحة المصحف ومتابعتها التلقائية', () {
    testWidgets('تدرج المسح يقطع الكلمة بنسبة تقدمها ويتحرك بسلاسة',
        (WidgetTester tester) async {
      final ValueNotifier<double> fraction = ValueNotifier<double>(0.5);
      await pumpScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: AyahPage(
              surah: fakeSurah(
                  id: 1, nameAr: 'الفاتحة', ayahCount: 7, startAyahId: 1),
              ayahs: <Ayah>[
                fakeAyah(
                  id: 2,
                  surahId: 1,
                  ayahNo: 2,
                  textUthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَـٰلَمِينَ',
                ),
              ],
              basmalaText: FakeQuranRepository.basmala,
              selectedAyahId: 2,
              bookmarkedAyahIds: const <int>{},
              onSelectAyah: (_) {},
              onTafsir: () {},
              onWordByWord: () {},
              onToggleBookmark: () {},
              onShare: () {},
              onListen: () {},
              followAyahId: 2,
              followFractionListenable: fraction,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ShaderMask), findsOneWidget);
      double stopOf() =>
          tester.widget<SweepWord>(find.byType(SweepWord)).fraction;

      final double first = stopOf();
      expect(first, greaterThan(0));
      expect(first, lessThan(1));
      fraction.value = 0.52;
      await tester.pump();
      final double second = stopOf();
      expect(second, greaterThan(first));
      expect(second - first, lessThan(0.2));
      fraction.dispose();
    });

    testWidgets('سورة كاملة لقارئ بلا توقيتات تتابع تلقائياً وتقف بوقوفه',
        (WidgetTester tester) async {
      final _FakeGateway gateway = _FakeGateway();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
          audioGateway: gateway,
        ),
      );
      await tester.pump();
      final bool loaded = await pumpUntil(
        tester,
        () => find.textContaining('الآية المختارة:').evaluate().isNotEmpty,
      );
      expect(loaded, isTrue);
      const AudioTrackRequest request = AudioTrackRequest(
        reciterId: 'some-reciter',
        reciterName: 'قارئ',
        surahNumber: 1,
        surahName: 'الفاتحة',
        audioUrl: 'https://example.invalid/001.mp3',
      );
      gateway.emit(
        const AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: request,
          position: Duration(seconds: 5),
          duration: Duration(seconds: 10),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
          find.textContaining('تُتلى الآن', findRichText: true), findsWidgets);
      expect(find.byType(ShaderMask), findsOneWidget);
      double stopOf() =>
          tester.widget<SweepWord>(find.byType(SweepWord)).fraction;

      // وقف القارئ: المسح يقف حيث وقف ولا يجري وحده.
      gateway.emit(
        const AudioPlaybackState(
          status: AudioPlaybackStatus.paused,
          request: request,
          position: Duration(seconds: 5),
          duration: Duration(seconds: 10),
        ),
      );
      await tester.pump();
      final double pausedStop = stopOf();
      await tester.pump(const Duration(seconds: 2));
      expect(stopOf(), pausedStop);
    });

    testWidgets('تلاوة جارية في سورة غير المفتوحة تفتحها وتتابعها',
        (WidgetTester tester) async {
      final _FakeGateway gateway = _FakeGateway();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
          audioGateway: gateway,
        ),
      );
      await tester.pump();
      final bool loaded = await pumpUntil(
        tester,
        () => find.textContaining('الآية المختارة:').evaluate().isNotEmpty,
      );
      expect(loaded, isTrue);
      // المصحف عند الفاتحة والقارئ في الإخلاص: المتابعة
      // تفتح سورة القارئ وتظلل آيتها، لا تقف عند اختلاف
      // السورة المفتوحة.
      gateway.emit(
        const AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: AudioTrackRequest(
            reciterId: 'some-reciter',
            reciterName: 'قارئ',
            surahNumber: 112,
            surahName: 'الإخلاص',
            audioUrl: 'https://example.invalid/112.mp3',
          ),
          position: Duration(seconds: 5),
          duration: Duration(seconds: 10),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.textContaining('سورة الإخلاص'), findsWidgets);
      expect(
          find.textContaining('تُتلى الآن', findRichText: true), findsWidgets);
      expect(find.byType(ShaderMask), findsOneWidget);
    });

    testWidgets('شريط المشغل الداخلي صغير سطراً واحداً',
        (WidgetTester tester) async {
      final _FakeGateway gateway = _FakeGateway();
      gateway.emit(
        const AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: AudioTrackRequest(
            reciterId: 'some-reciter',
            reciterName: 'قارئ',
            surahNumber: 1,
            surahName: 'الفاتحة',
            audioUrl: 'https://example.invalid/001.mp3',
          ),
          position: Duration(seconds: 5),
          duration: Duration(seconds: 60),
        ),
      );
      await pumpScreen(
        tester,
        Scaffold(
          bottomNavigationBar: GlobalPlayerBar(gateway: gateway),
          body: const SizedBox.expand(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final Size size =
          tester.getSize(find.byKey(const ValueKey<String>('player-bar')));
      // تقدم رفيع وسطر واحد ٤٨ وحواشٍ صغيرة: لا شريط ضخم.
      expect(size.height, lessThanOrEqualTo(66));
      expect(
          find.byKey(const ValueKey<String>('player-toggle')), findsOneWidget);
    });
  });
}
