/// متابعة حية كلمة وآية، ومشغل واحد في كل الشاشات، ومميزات
/// آية المصحف أسفل الصفحة تظهر من الأسفل، وآية تعلّم
/// التلاوة تكتمل كاملة قبل تكرارها.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';

import 'helpers/hamish_harness.dart';
import 'helpers/teacher_fake_repository.dart';
import 'mushaf/fake_repositories.dart';

class _FakeGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );
  final List<AudioTrackRequest> played = <AudioTrackRequest>[];
  final List<Duration> seeks = <Duration>[];
  int pauses = 0;
  int resumes = 0;
  int stops = 0;
  int nexts = 0;
  int previouses = 0;

  void emit(AudioPlaybackState state) => _playback.value = state;

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      _downloads;

  @override
  Future<void> play(AudioTrackRequest request) async {
    played.add(request);
    emit(
      AudioPlaybackState(
        status: AudioPlaybackStatus.playing,
        request: request,
        duration: const Duration(seconds: 10),
        hasNext: true,
        hasPrevious: true,
      ),
    );
  }

  @override
  Future<void> pause() async {
    pauses++;
    emit(
      AudioPlaybackState(
        status: AudioPlaybackStatus.paused,
        request: _playback.value.request,
        position: _playback.value.position,
        duration: _playback.value.duration,
      ),
    );
  }

  @override
  Future<void> resume() async {
    resumes++;
    emit(
      AudioPlaybackState(
        status: AudioPlaybackStatus.playing,
        request: _playback.value.request,
        position: _playback.value.position,
        duration: _playback.value.duration,
      ),
    );
  }

  @override
  Future<void> stop() async {
    stops++;
    emit(const AudioPlaybackState.idle());
  }

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Future<void> next() async => nexts++;

  @override
  Future<void> previous() async => previouses++;

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async => null;

  @override
  Future<void> download(AudioTrackRequest request) async {}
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

void main() {
  group('منطق المتابعة الحية', () {
    test('كلمة الآية بوزن حروفها ولا تخرج عن حدودها', () {
      final List<String> words = ayahWords('إِيَّاكَ نَعْبُدُ وَإِيَّاكَ');
      expect(words, hasLength(3));
      expect(wordIndexAt(words, 0), 0);
      expect(wordIndexAt(words, 0.4), 1);
      expect(wordIndexAt(words, 1), 2);
      expect(wordIndexAt(words, 2), 2);
      expect(wordIndexAt(words, -1), 0);
      final List<(double, double)> spans = wordSpans(words);
      // وقف قبل أول كلمة وبعد آخرها داخل مدة الآية،
      // فلا يبدأ التظليل ولا ينتهي قبل النطق الفعلي.
      expect(spans.first.$1, greaterThan(0));
      expect(spans.last.$2, lessThan(1));
    });

    test('الموضع يستكمل خلف المبلغ بهامش ولا يسبقه أبداً', () {
      final SmoothPosition smooth = SmoothPosition();
      final DateTime at = DateTime.utc(2026);
      smooth.report(
        position: const Duration(seconds: 2),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: true,
        at: at,
      );
      expect(
        smooth.estimate(at: at.add(const Duration(milliseconds: 200))),
        const Duration(milliseconds: 1880),
      );
      // توقفت تحديثات المشغل: الاستكمال يقف تحت آخر
      // موضع مبلغ بهامش الأمان فلا يسبق التظليل الصوت
      // ولا يجري لنهاية الآية وحده.
      expect(
        smooth.estimate(at: at.add(const Duration(minutes: 1))),
        const Duration(milliseconds: 1980),
      );
      smooth.report(
        position: const Duration(seconds: 4),
        duration: const Duration(seconds: 10),
        speed: 1,
        playing: false,
        at: at,
      );
      // وقف القارئ عند ٤ ثوانٍ: التظليل يستقر خلفها
      // بهامش المعايرة ولا يجري بعدها.
      expect(
        smooth.estimate(at: at.add(const Duration(seconds: 5))),
        const Duration(milliseconds: 3680),
      );
    });

    test('آية التوقيتات عند موضع داخل سورة كاملة والبسملة صفر', () {
      final AyahTimings timings = AyahTimings.parse(
          AyahTeacher.hajali, _timingsJson(AyahTeacher.hajali));
      expect(timings.ayahAt(2, const Duration(seconds: 1)).ayahNumber, 0);
      expect(timings.ayahAt(2, const Duration(seconds: 3)).ayahNumber, 1);
      expect(timings.ayahAt(2, const Duration(seconds: 5)).ayahNumber, 2);
      expect(timings.ayahAt(1, const Duration(seconds: 3)).ayahNumber, 2);
      expect(timings.segmentsOf(9).first.ayahNumber, 1);
    });
  });

  group('شريط المشغل في كل الشاشات ولوحه', () {
    testWidgets('بيانات كاملة وتقدم وتحكم ولوح من الأسفل', (tester) async {
      final _FakeGateway gateway = _FakeGateway();
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 1, 5);
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: request,
          position: const Duration(seconds: 5),
          duration: const Duration(seconds: 10),
          hasNext: true,
          hasPrevious: true,
        ),
      );
      int? openedSurah;
      int? openedAyah;
      await pumpScreen(
        tester,
        Column(
          children: [
            const Expanded(child: Center(child: Text('أي شاشة'))),
            GlobalPlayerBar(
              gateway: gateway,
              onOpenMushaf: (int surah, int? ayah) {
                openedSurah = surah;
                openedAyah = ayah;
              },
            ),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('محمد عثمان حاج علي'), findsOneWidget);
      expect(find.textContaining('سورة الفاتحة · الآية 5'), findsOneWidget);
      expect(find.textContaining('يُشغَّل الآن'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('player-toggle')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.pauses, 1);

      await tester.tap(find.text('محمد عثمان حاج علي'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('المشغل'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('سرعة التلاوة'), findsOneWidget);
      expect(
        find.text('افتح المصحف عند الآية 5 من الفاتحة'),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.text('افتح المصحف عند الآية 5 من الفاتحة'),
      );
      // تمرير اللوح السفلي إلى الزر يستغرق حركته كاملة؛
      // اللمس قبل وصوله داخل الشاشة يضيع خارجها.
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('افتح المصحف عند الآية 5 من الفاتحة'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(openedSurah, 1);
      expect(openedAyah, 5);
      expectNoLayoutException(tester, 'شريط ولوح المشغل');
    });

    testWidgets('شريط المشغل بلا فيض على شاشة ضيقة وخط كبير', (tester) async {
      final _FakeGateway gateway = _FakeGateway();
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: AudioTrackRequest.forTeacherAyah(kTeachers[2], 2, 255),
          position: const Duration(minutes: 1),
          duration: const Duration(minutes: 3),
        ),
      );
      await pumpScreen(
        tester,
        Column(
          children: [
            const Expanded(child: Center(child: Text('شاشة'))),
            GlobalPlayerBar(gateway: gateway),
          ],
        ),
        size: const Size(280, 640),
        textScale: 2,
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('سورة البقرة · الآية 255'), findsOneWidget);
      expectNoLayoutException(tester, 'شريط المشغل الضيق');
    });

    testWidgets('يختفي عند الخمول التام', (tester) async {
      final _FakeGateway gateway = _FakeGateway();
      await pumpScreen(
        tester,
        Column(
          children: [
            const Expanded(child: Center(child: Text('شاشة'))),
            GlobalPlayerBar(gateway: gateway),
          ],
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey<String>('player-bar')), findsNothing);
    });
  });

  group('مميزات آية المصحف أسفل الصفحة', () {
    testWidgets('ألواح من الأسفل ومتابعة تتقدم بعد اكتمال الآية فقط',
        (tester) async {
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
      // المميزات أسفل نص الصفحة لا أعلاها.
      final Finder features = find.textContaining('الآية المختارة: 1');
      await tester.ensureVisible(features);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('استمع وتابع'), findsOneWidget);
      expect(find.text('تفسير'), findsOneWidget);
      expect(find.text('كلمة كلمة'), findsOneWidget);
      expect(find.text('مشاركة'), findsOneWidget);

      await tester.tap(find.text('تفسير'));
      await tester.pumpAndSettle();
      expect(find.text('تفسير الآية'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('كلمة كلمة'));
      await tester.tap(find.text('كلمة كلمة'));
      await tester.pumpAndSettle();
      expect(find.textContaining('كلمة كلمة'), findsWidgets);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('مشاركة'));
      await tester.tap(find.text('مشاركة'));
      await tester.pumpAndSettle();
      expect(find.text('مشاركة الآية صورة'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(find.text('إغلاق').last);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('استمع وتابع'));
      await tester.tap(find.text('استمع وتابع'));
      await tester.pumpAndSettle();
      expect(find.text('محمد عثمان حاج علي'), findsOneWidget);
      expect(find.text('أحمد محمد طاهر'), findsOneWidget);
      expect(find.text('عبد الحليم حسين'), findsOneWidget);
      await tester.tap(find.text('محمد عثمان حاج علي'));
      await tester.pump(const Duration(milliseconds: 700));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.ayahNumber, 1);
      expect(find.text('إيقاف المتابعة'), findsOneWidget);

      // موضع منتصف الآية: تظليل حي بلا تقدم لآية تالية.
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: gateway.played.single,
          position: const Duration(seconds: 5),
          duration: const Duration(seconds: 10),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
          find.textContaining('تُتلى الآن', findRichText: true), findsWidgets);
      expect(gateway.played, hasLength(1));

      // اكتمال الآية كاملة وحده يقدم للتي بعدها.
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.paused,
          request: gateway.played.single,
          position: const Duration(seconds: 10),
          duration: const Duration(seconds: 10),
          completed: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(gateway.played, hasLength(2));
      expect(gateway.played.last.ayahNumber, 2);
      expectNoLayoutException(tester, 'مميزات المصحف والمتابعة');
    });
  });

  group('تعلّم التلاوة آية تكتمل', () {
    testWidgets('لا تكرار قبل الاكتمال والتكرار بعده وحده', (tester) async {
      final _FakeGateway gateway = _FakeGateway();
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: gateway,
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('شغّل وردد مع الشيخ'));
      await tester.tap(find.text('شغّل وردد مع الشيخ'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.ayahNumber, 1);

      // منتصف الآية وتغيير السرعة: لا قطع ولا إعادة.
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.playing,
          request: gateway.played.single,
          position: const Duration(seconds: 5),
          duration: const Duration(seconds: 10),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      await tester.ensureVisible(find.textContaining('بطيئة'));
      await tester.tap(find.textContaining('بطيئة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.stops, 0);

      // الاكتمال الفعلي وحده يعيد الآية للترديد.
      gateway.emit(
        AudioPlaybackState(
          status: AudioPlaybackStatus.paused,
          request: gateway.played.single,
          position: const Duration(seconds: 10),
          duration: const Duration(seconds: 10),
          completed: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(gateway.played, hasLength(2));
      expect(gateway.played.last.ayahNumber, 1);
      expectNoLayoutException(tester, 'لوح المعلم');
    });
  });
}
