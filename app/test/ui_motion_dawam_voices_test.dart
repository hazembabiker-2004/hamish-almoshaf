/// شريحة UI/UX فوق 0.2.8: حركة دخول متدرجة وضغط مرن
/// لكل الشاشات، مشغل تفاعلي بموجات حية، ورد داوم
/// بسلسلة وأسبوع، ومتحدثو أذكار بملفات صوتية.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_tts.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_voice_picker.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

final class _FakeTts implements AdhkarTtsPlatform {
  final List<({String text, AdhkarVoice voice})> spoken =
      <({String text, AdhkarVoice voice})>[];

  @override
  Future<AdhkarTtsResult> speak(
    String text, {
    AdhkarVoice voice = AdhkarVoice.calm,
  }) async {
    spoken.add((text: text, voice: voice));
    return AdhkarTtsResult.spoken;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<bool> openTtsSettings() async => true;
}

final class _FakeGateway extends Fake implements ReciterAudioGateway {
  _FakeGateway(this._state);

  final ValueNotifier<AudioPlaybackState> _state;

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _state;
}

void main() {
  group('حركة الهامش', () {
    test('منحنيات الدخول والخروج بلا تجاوز للهدف', () {
      for (final Curve curve in <Curve>[
        HamishMotion.enterCurve,
        HamishMotion.exitCurve,
        HamishMotion.curve,
      ]) {
        expect(curve.transform(0), 0);
        expect(curve.transform(1), 1);
        for (double t = 0; t <= 1; t += 0.05) {
          expect(curve.transform(t), inInclusiveRange(0, 1));
        }
      }
    });

    testWidgets('الدخول المتدرج يكتمل ويظهر المحتوى', (tester) async {
      await pumpScreen(
        tester,
        const Scaffold(
          body: Column(
            children: <Widget>[
              HamishEntrance(index: 0, child: Text('الأول')),
              HamishEntrance(index: 2, child: Text('الثالث')),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.text('الأول'), findsOneWidget);
      expect(find.text('الثالث'), findsOneWidget);
      // عند الاكتمال تزول طبقة الشفافية كلها فلا كلفة رسم.
      expect(
        find.ancestor(
          of: find.text('الثالث'),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
    });

    testWidgets('تقليل الحركة يظهر الدخول فوراً', (tester) async {
      await pumpScreen(
        tester,
        const Scaffold(
          body: HamishEntrance(index: 5, child: Text('فوري')),
        ),
        disableAnimations: true,
      );
      expect(find.text('فوري'), findsOneWidget);
      expect(find.byType(Opacity), findsNothing);
    });

    testWidgets('الضغط المرن لا يستهلك نقر الزر', (tester) async {
      int taps = 0;
      await pumpScreen(
        tester,
        Scaffold(
          body: HamishPressable(
            child: FilledButton(
              onPressed: () => taps++,
              child: const Text('اضغط'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('اضغط'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(taps, 1);
    });
  });

  group('ورد داوم', () {
    test('السلسلة تنتهي اليوم أو أمس ولا تنكسر قبل حضور اليوم', () {
      expect(wirdCurrentStreak(const <bool>[]), 0);
      expect(wirdCurrentStreak(const <bool>[false, false]), 0);
      expect(wirdCurrentStreak(const <bool>[true, true, true]), 3);
      // اليوم لم يحضر بعد: سلسلة أمس باقية.
      expect(wirdCurrentStreak(const <bool>[true, true, false]), 2);
      expect(wirdCurrentStreak(const <bool>[true, false, true]), 1);
      expect(wirdCurrentStreak(const <bool>[false, true, false, false]), 0);
    });

    testWidgets('بطاقة داوم تعرض السلسلة والأسبوع والتقدم', (tester) async {
      final List<bool> presence = List<bool>.filled(28, false);
      for (int i = 23; i < 28; i++) {
        presence[i] = true;
      }
      await pumpScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: WirdDawamHero(
              presence: presence,
              today: DateTime(2026, 12, 30),
              done: 10,
              goal: 20,
              unitLabel: 'آية',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 1200));
      expect(find.text('داوم على وردك'), findsOneWidget);
      expect(find.text('٥ أيام على التوالي'), findsOneWidget);
      expect(find.text('اليوم'), findsOneWidget);
      // حلقة المحراب الكبيرة حلّت محل الشريط الخطي في إعادة التصميم.
      expect(find.byType(WirdMihrabHero), findsOneWidget);
      expect(find.byType(WirdProgressRing), findsOneWidget);
      expect(find.text('٥٠٪'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('متحدثو الأذكار', () {
    test('خمسة متحدثين بدرجة وسرعة مميزة وحدود آمنة', () {
      expect(AdhkarVoice.values.length, 5);
      final Set<String> profiles = AdhkarVoice.values
          .map((AdhkarVoice v) => '${v.pitch}/${v.rate}')
          .toSet();
      expect(profiles.length, 5);
      for (final AdhkarVoice voice in AdhkarVoice.values) {
        expect(voice.pitch, inInclusiveRange(0.6, 1.5));
        expect(voice.rate, inInclusiveRange(0.6, 1.4));
        expect(AdhkarVoice.byId(voice.id), voice);
      }
      expect(AdhkarVoice.byId('مجهول'), AdhkarVoice.calm);
      expect(AdhkarVoice.byId(null), AdhkarVoice.calm);
    });

    test('المعاينة تنطق بالمتحدث المختار ويسري على الذكر', () async {
      final _FakeTts platform = _FakeTts();
      final AdhkarTtsController controller =
          AdhkarTtsController(platform: platform);
      addTearDown(controller.dispose);
      await controller.previewVoice(AdhkarVoice.solemn);
      expect(controller.voice, AdhkarVoice.solemn);
      expect(platform.spoken.single.voice, AdhkarVoice.solemn);
      expect(controller.isSpeaking, isFalse);
    });

    testWidgets('المنتقي يعرض المتحدثين ويحفظ الاختيار', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _FakeTts platform = _FakeTts();
      final AdhkarTtsController controller =
          AdhkarTtsController(platform: platform);
      addTearDown(controller.dispose);
      await pumpScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: AdhkarVoicePicker(controller: controller),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('متحدثو نطق هاتفك'), findsOneWidget);
      for (final AdhkarVoice voice in AdhkarVoice.values) {
        expect(find.text(voice.name), findsWidgets);
      }
      await tester.tap(find.text('الوقور').first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(controller.voice, AdhkarVoice.solemn);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kAdhkarVoicePrefKey), 'solemn');
    });
  });

  group('المشغل التفاعلي', () {
    testWidgets('لوح المشغل بموجات حية ومقبض نقل وسرعات', (tester) async {
      const AudioTrackRequest request = AudioTrackRequest(
        reciterId: 'test',
        reciterName: 'قارئ الاختبار',
        surahNumber: 36,
        surahName: 'يس',
      );
      final _FakeGateway gateway = _FakeGateway(
        ValueNotifier<AudioPlaybackState>(
          const AudioPlaybackState(
            status: AudioPlaybackStatus.playing,
            request: request,
            position: Duration(seconds: 30),
            duration: Duration(minutes: 3),
            hasNext: true,
            hasPrevious: true,
          ),
        ),
      );
      await pumpScreen(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PlayerPanel(
              gateway: gateway,
              liveAyahOf: (AudioPlaybackState state) => 5,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('قارئ الاختبار'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('سرعة التلاوة'), findsOneWidget);
      // أعمدة الموجات الحية موجودة أثناء التشغيل.
      expect(find.byType(AnimatedContainer), findsWidgets);
      expect(tester.takeException(), isNull);
      // أوقف نبض الموجات قبل نهاية الاختبار.
      gateway._state.value = const AudioPlaybackState(
        status: AudioPlaybackStatus.paused,
        request: request,
        position: Duration(seconds: 30),
        duration: Duration(minutes: 3),
      );
      await tester.pump(const Duration(milliseconds: 500));
    });
  });
}
