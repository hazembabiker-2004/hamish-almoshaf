/// إصلاح عبد الحليم حسين ومعايرة تتبع القارئ (حازم
/// 2026-12-29): روابطه المباشرة المفحوصة وبديلها عند
/// التعذر بثاً وتنزيلاً، وتظليل لا يسبق الصوت أبداً.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

Future<void> _tick() => Future<void>.delayed(Duration.zero);

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<AudioTrack> loaded = <AudioTrack>[];
  final List<Duration> seeks = <Duration>[];

  @override
  Stream<EngineEvent> get events => controller.stream;

  @override
  Future<void> load(AudioTrack track) async => loaded.add(track);

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async => controller.close();
}

final class _FakeDownloads implements DownloadPlatform {
  // بث وهمي لعمر الاختبار وحده، يموت معه فلا إغلاق له.
  // ignore: close_sinks
  final StreamController<DownloadProgress> controller =
      StreamController<DownloadProgress>.broadcast();
  final List<Uri> startedUrls = <Uri>[];
  int failuresLeft = 0;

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
    startedUrls.add(url);
    if (failuresLeft > 0) {
      failuresLeft--;
      throw const AudioException('تعذر', code: 'download_failed');
    }
    return DownloadedAudioFile(
      fileName: fileName,
      uri: '/music/$fileName',
      sizeBytes: 123,
      kind: AudioSourceKind.localFile,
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
}

void main() {
  group('عبد الحليم حسين: رابط مباشر مفحوص وبديل موثق', () {
    test('معلماً وسورة على الخادم المباشر، والقانوني بديله', () {
      expect(
        surahFileUrl(AyahTeacher.halim, 2),
        'https://ia801506.us.archive.org/3/items/'
        'Abdualhaleem-Hussain/002.mp3',
      );
      final Reciter halim = kSudaneseReciters.singleWhere(
        (Reciter r) => r.id == 'abdul-halim-hussein',
      );
      expect(
        halim.surahAudioUrl(36),
        'https://ia801506.us.archive.org/3/items/'
        'Abdualhaleem-Hussain/036.mp3',
      );
      // تنزيله مفتوح ككل القراء بأمر حازم 2026-12-30،
      // ونصه يفرق بين الاستماع الشخصي وإعادة النشر.
      expect(halim.downloadAllowed, isTrue);
      // حاج علي وطاهر على القانوني كما كانا يعملان.
      expect(
        surahFileUrl(AyahTeacher.taher, 2),
        'https://archive.org/download/z_201904zzzzzzzzzzzzzzz15/002.mp3',
      );
    });

    test('حدود آيات الثلاثة الموثقة لسورة كاملة أيضاً', () {
      expect(
        AyahTeacher.byReciterId('abdul-halim-hussein'),
        AyahTeacher.halim,
      );
      expect(
        AyahTeacher.byReciterId('mohamed-othman-haj-ali'),
        AyahTeacher.hajali,
      );
      expect(
        AyahTeacher.byReciterId('ahmed-mohamed-taher'),
        AyahTeacher.taher,
      );
      expect(
        AyahTeacher.byReciterId('teacher-abdul-halim-hussein'),
        AyahTeacher.halim,
      );
      expect(AyahTeacher.byReciterId('nourin-mohamed-siddig'), isNull);
    });

    test('بديل الرابط: مباشر إلى قانوني وقانوني إلى خادم البيانات', () async {
      const String direct = 'https://ia801506.us.archive.org/3/items/'
          'Abdualhaleem-Hussain/002.mp3';
      const String canonical =
          'https://archive.org/download/Abdualhaleem-Hussain/002.mp3';
      expect(
        await alternateArchiveUrl(direct, tried: <String>{direct}),
        canonical,
      );
      expect(
        await alternateArchiveUrl(
          canonical,
          tried: <String>{canonical},
          fetcher: (String item) async =>
              '{"server":"ia801506.us.archive.org","dir":"/3/items/Abdualhaleem-Hussain"}',
        ),
        direct,
      );
      // مباشر ميت وخادم البيانات انتقل: الجديد لا القديم.
      expect(
        await alternateArchiveUrl(
          canonical,
          tried: <String>{canonical, direct},
          fetcher: (String item) async =>
              '{"server":"ia999999.us.archive.org","dir":"/7/items/Abdualhaleem-Hussain"}',
        ),
        'https://ia999999.us.archive.org/7/items/'
        'Abdualhaleem-Hussain/002.mp3',
      );
      // غير archive.org لا بديل مدّعى له.
      expect(
        await alternateArchiveUrl(
          'https://cdn.mp3quran.net/audio/x/r1/002.mp3',
          tried: const <String>{},
        ),
        isNull,
      );
      // اسم عربي مشفر يبقى كما هو في البديلين.
      final ArchiveFileRef? ref = parseArchiveFileUrl(
        'https://archive.org/download/z250926_1526xxxs/'
        '084%20-%20%D8%A7%D9%84%D8%A5%D9%86%D8%B4%D9%82%D8%A7%D9%82.mp3',
      );
      expect(ref?.item, 'z250926_1526xxxs');
      expect(
        ref?.directUrl('ia800800.us.archive.org', '/14/items/z250926_1526xxxs'),
        startsWith('https://ia800800.us.archive.org/14/items/'),
      );
    });

    test('خطأ المشغل يعيد التشغيل بالبديل من موضعه لا خطأً فورياً', () async {
      final _FakeEngine engine = _FakeEngine();
      final AudioPlayerService player = AudioPlayerService.withPlatform(
        engine,
        archiveFetcher: (String item) async => null,
        archiveRetryDelay: Duration.zero,
      );
      addTearDown(player.dispose);
      const AudioTrack track = AudioTrack.remote(
        id: 'abdul-halim-hussein:2',
        title: 'سورة البقرة',
        uri: 'https://ia801506.us.archive.org/3/items/'
            'Abdualhaleem-Hussain/002.mp3',
        reciterId: 'abdul-halim-hussein',
        surahNumber: 2,
      );
      await player.playTrack(track);
      engine.controller.add(
        const EngineStateEvent(
          status: PlaybackStatus.playing,
          position: Duration(seconds: 90),
          duration: Duration(hours: 2),
        ),
      );
      await _tick();
      engine.controller.add(
        const EngineErrorEvent(
          message: 'تعذر',
          trackId: 'abdul-halim-hussein:2',
        ),
      );
      for (int i = 0; i < 10; i++) {
        await _tick();
      }
      expect(player.snapshot.status, isNot(PlaybackStatus.error));
      expect(engine.loaded, hasLength(2));
      expect(
        engine.loaded.last.uri,
        'https://archive.org/download/Abdualhaleem-Hussain/002.mp3',
      );
      expect(engine.seeks.last, const Duration(seconds: 90));
    });

    test('تنزيل archive.org الفاشل يجرب شكله الآخر مرة', () async {
      final _FakeDownloads downloads = _FakeDownloads()..failuresLeft = 1;
      final DownloadService service = DownloadService.withPlatform(
        downloads,
        archiveFetcher: (String item) async => null,
      );
      addTearDown(service.dispose);
      final DownloadedAudioFile file = await service.downloadToFile(
        url: Uri.parse(
          'https://ia801506.us.archive.org/3/items/'
          'Abdualhaleem-Hussain/112.mp3',
        ),
        fileName: 'عبد الحليم حسين - 112 الإخلاص.mp3',
      );
      expect(file.sizeBytes, 123);
      expect(downloads.startedUrls, hasLength(2));
      expect(
        downloads.startedUrls.last.toString(),
        'https://archive.org/download/Abdualhaleem-Hussain/112.mp3',
      );
    });
  });

  group('معايرة التتبع: لا يسبق الصوت أبداً', () {
    test('محاكاة نبض ١٠٠ms: التقدير خلف المبلغ دائماً ولا يرتد', () {
      final SmoothPosition smooth = SmoothPosition();
      final DateTime start = DateTime.utc(2026);
      const Duration previous = Duration.zero;
      // قارئ يمشي ثانية بثانية، بلاغ كل ١٠٠ms، وتقدير
      // كل ١٦ms كما إطار الشاشة، بسرعات الدرس الثلاث.
      for (final double speed in <double>[0.5, 1, 1.5, 2]) {
        final SmoothPosition atSpeed = SmoothPosition();
        Duration floor = Duration.zero;
        for (int tick = 0; tick <= 200; tick++) {
          final DateTime at = start.add(Duration(milliseconds: tick * 100));
          final Duration reported =
              Duration(milliseconds: (tick * 100 * speed).round());
          atSpeed.report(
            position: reported,
            duration: const Duration(minutes: 5),
            speed: speed,
            playing: true,
            at: at,
          );
          for (int frame = 0; frame < 100; frame += 16) {
            final Duration estimate =
                atSpeed.estimate(at: at.add(Duration(milliseconds: frame)));
            // لا يسبق آخر موضع حقيقي مبلغ أبداً.
            expect(estimate, lessThanOrEqualTo(reported));
            expect(estimate, greaterThanOrEqualTo(floor));
            floor = estimate;
          }
        }
      }
      // انقطاع البلاغات: يقف تحت المبلغ ولا يجري للنهاية.
      smooth.report(
        position: const Duration(seconds: 30),
        duration: const Duration(minutes: 5),
        speed: 1,
        playing: true,
        at: start,
      );
      final Duration stalled =
          smooth.estimate(at: start.add(const Duration(minutes: 2)));
      expect(stalled, lessThan(const Duration(seconds: 30)));
      expect(stalled, greaterThan(previous));
    });

    test('يقف بوقوف القارئ ويستأنف معه من وقفته', () {
      final SmoothPosition smooth = SmoothPosition();
      final DateTime at = DateTime.utc(2026);
      smooth.report(
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 1),
        speed: 1,
        playing: true,
        at: at,
      );
      smooth.estimate(at: at.add(const Duration(milliseconds: 100)));
      smooth.report(
        position: const Duration(milliseconds: 10100),
        duration: const Duration(minutes: 1),
        speed: 1,
        playing: false,
        at: at.add(const Duration(milliseconds: 100)),
      );
      final Duration stopped =
          smooth.estimate(at: at.add(const Duration(seconds: 30)));
      // خلف موضع الوقوف بالهامش، ثابت مهما طال الوقوف.
      expect(stopped, const Duration(milliseconds: 9780));
      smooth.report(
        position: const Duration(milliseconds: 10100),
        duration: const Duration(minutes: 1),
        speed: 1,
        playing: true,
        at: at.add(const Duration(seconds: 30)),
      );
      expect(
        smooth.estimate(at: at.add(const Duration(seconds: 30))),
        stopped,
      );
      expect(
        smooth.estimate(
          at: at.add(const Duration(milliseconds: 30200)),
        ),
        const Duration(milliseconds: 9980),
      );
    });

    test('أوزان المد والشدة ووقفا الآية تبطئ التقدم', () {
      // كلمة ممدودة مشددة أثقل من قصيرة بحروفها نفسها.
      expect(wordWeight('إِيَّاكَ'), greaterThan(wordWeight('عبد')));
      expect(wordWeight('قَالَ'), greaterThan(wordWeight('قل')));
      final List<String> words = ayahWords('إِيَّاكَ نَعْبُدُ وَإِيَّاكَ');
      final List<(double, double)> spans = wordSpans(words);
      // وقف قبل الأولى وبعد الأخيرة داخل مدة الآية.
      expect(spans.first.$1, greaterThan(0.05));
      expect(spans.last.$2, lessThan(0.95));
      // عند نصف مدة الآية دخل التظليل آخر كلمة لتوه
      // ولم يقترب من إنهائها، لوقف ما بعدها وإطالتها.
      expect(wordSweepAt(words, 0.5).wordFraction, lessThan(0.2));
      // المسح متصل متزايد ولا يقفز فوق كلمة.
      double previous = -1;
      for (double f = 0; f <= 1; f += 0.005) {
        final ({int wordIndex, double wordFraction}) sweep =
            wordSweepAt(words, f);
        final double absolute = sweep.wordIndex + sweep.wordFraction;
        expect(absolute, greaterThanOrEqualTo(previous));
        previous = absolute;
      }
      expect(wordSweepAt(words, 1), (wordIndex: 2, wordFraction: 1));
    });
  });
}
