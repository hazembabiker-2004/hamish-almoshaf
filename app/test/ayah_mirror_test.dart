/// بث آية بآية: ملف الآية المفرد من حزمة مصدرها أولاً
/// ومقطعها الحي من ملف السورة الكامل على archive.org
/// بتوقيتات المصدر v1.0 بديلاً تجلب مرة وتخزن وتتحقق
/// 114/6,236/112، وتنزيل الآية وآيات السورة آية آية إلى
/// ذاكرة الهاتف العامة بملف المصدر نفسه، والنسبة
/// والترخيص في الواجهة.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/ayah_zip_source.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';

import 'helpers/hamish_harness.dart';
import 'helpers/teacher_fake_repository.dart';

final class _FakeEngine implements AudioEnginePlatform {
  final StreamController<EngineEvent> controller =
      StreamController<EngineEvent>.broadcast();
  final List<AudioTrack> loaded = <AudioTrack>[];
  final List<Duration> seeks = <Duration>[];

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
  Future<void> seek(Duration position) async => seeks.add(position);

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async => controller.close();
}

final class _FakeDownloads
    implements DownloadPlatform, LocalFileDownloadPlatform {
  final StreamController<DownloadProgress> controller =
      StreamController<DownloadProgress>.broadcast();
  final List<String> startedFileNames = <String>[];
  final List<Uri> startedUrls = <Uri>[];
  final List<String?> startedTitles = <String?>[];
  final List<String> savedLocalFileNames = <String>[];
  final Map<String, DownloadedAudioFile> saved =
      <String, DownloadedAudioFile>{};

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
    Map<String, String> headers = const <String, String>{},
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
  Future<DownloadedAudioFile> saveLocalFile({
    required String downloadId,
    required String sourcePath,
    required String fileName,
    String? title,
    String? artist,
  }) async {
    savedLocalFileNames.add(fileName);
    final DownloadedAudioFile file = DownloadedAudioFile(
      fileName: fileName,
      uri: 'content://media/external/audio/media/$fileName',
      sizeBytes: File(sourcePath).lengthSync(),
      kind: AudioSourceKind.mediaStore,
    );
    saved[fileName] = file;
    return file;
  }

  @override
  Future<bool> cancel(String downloadId) async => true;

  @override
  Future<DownloadedAudioFile?> find(String fileName) async => saved[fileName];

  @override
  Future<bool> delete(String fileName) async => true;

  @override
  Future<bool> requestMediaAccess() async => true;

  Future<void> dispose() => controller.close();
}

/// مصدر ملف آية وهمي: متعذر افتراضياً فيرجع البث لمقطع
/// السورة الحي، ومتاح عند طلب اختبار التنزيل فيعيد ملفاً
/// محلياً حقيقياً على القرص المؤقت.
final class _FakeAyahZip extends AyahZipSource {
  bool available = false;
  final List<String> requested = <String>[];

  @override
  Future<File> ayahFile(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) async {
    requested.add('${teacher.mirrorId}/$surahNumber:$ayahNumber');
    if (!available) {
      throw const AyahZipException('متعذر في الاختبار');
    }
    final Directory dir =
        await Directory.systemTemp.createTemp('teacher_ayah_test');
    final File file = File('${dir.path}/ayah.mp3');
    await file.writeAsBytes(List<int>.filled(2048, 7), flush: true);
    return file;
  }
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

  final List<double> speeds = <double>[];

  @override
  Future<void> setSpeed(double speed) async {
    speeds.add(speed);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async => null;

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

/// تخزين توقيتات وهمي في الذاكرة.
final class _FakeTimingsStore implements AyahTimingsStore {
  final Map<AyahTeacher, String> stored = <AyahTeacher, String>{};

  @override
  Future<String?> read(AyahTeacher teacher) async => stored[teacher];

  @override
  Future<void> write(AyahTeacher teacher, String jsonText) async {
    stored[teacher] = jsonText;
  }
}

/// توقيتات كاملة مصنوعة بصيغة المصدر الحقيقية: بسملة 0–4 حيث
/// توجد، وكل آية عشر ثوانٍ متسلسلة بعدها، وبصمات 114 بصيغتها.
Map<String, dynamic> _timingsMap(AyahTeacher teacher) {
  String padded(int surah) => surah.toString().padLeft(3, '0');
  return <String, dynamic>{
    'id': teacher.mirrorId,
    'reciter_ar': teacher.name,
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
  };
}

String _timingsJson(AyahTeacher teacher) => jsonEncode(_timingsMap(teacher));

void main() {
  group('عقد البث الحي: archive.org والتوقيتات', () {
    test('عنصر كل شيخ واسم ملف سورته ورابطه، و84 عند حاج علي', () {
      expect(
        AyahTeacher.values.map((t) => t.archiveItem),
        <String>[
          'z250926_1526xxxs',
          'z_201904zzzzzzzzzzzzzzz15',
          'Abdualhaleem-Hussain',
        ],
      );
      expect(surahFileName(AyahTeacher.hajali, 1), '001 - الفاتحة.mp3');
      expect(surahFileName(AyahTeacher.hajali, 84), '084 - الإنشقاق.mp3');
      expect(surahFileName(AyahTeacher.hajali, 114), '114 - الناس.mp3');
      expect(surahFileName(AyahTeacher.taher, 84), '084.mp3');
      expect(surahFileName(AyahTeacher.halim, 2), '002.mp3');
      expect(
        surahFileUrl(AyahTeacher.taher, 2),
        'https://archive.org/download/z_201904zzzzzzzzzzzzzzz15/002.mp3',
      );
      // عبد الحليم على خادم عنصره المباشر المفحوص لثقل
      // ملفاته، وبديله القانوني محفوظ لمحرك الصوت.
      expect(
        surahFileUrl(AyahTeacher.halim, 114),
        'https://ia801506.us.archive.org/3/items/'
        'Abdualhaleem-Hussain/114.mp3',
      );
      expect(
        canonicalSurahFileUrl(AyahTeacher.halim, 114),
        'https://archive.org/download/Abdualhaleem-Hussain/114.mp3',
      );
      final String hajali84 = surahFileUrl(AyahTeacher.hajali, 84);
      expect(
        hajali84,
        startsWith('https://archive.org/download/z250926_1526xxxs/'),
      );
      expect(
        Uri.decodeComponent(hajali84.split('/').last),
        '084 - الإنشقاق.mp3',
      );
      // أسماء ملفات حاج علي 114 فريدة، وتختلف عن أسماء العرض
      // في 84 وحدها فلا تنحرف القائمتان بصمت.
      expect(kAyahSurahFileNames, hasLength(114));
      expect(
        <String>{
          for (int surah = 1; surah <= 114; surah++)
            surahFileName(AyahTeacher.hajali, surah),
        },
        hasLength(114),
      );
      expect(
        <int>[
          for (int i = 0; i < 114; i++)
            if (kAyahSurahFileNames[i] != kSurahNames[i]) i + 1,
        ],
        <int>[84],
      );
      expect(() => surahFileName(AyahTeacher.hajali, 115), throwsArgumentError);
      expect(() => surahFileUrl(AyahTeacher.taher, 0), throwsArgumentError);
    });

    test('رابطا التوقيتات على وسم v1.0: raw أساسي وjsDelivr بديل', () {
      expect(timingsUrls(AyahTeacher.hajali), <String>[
        'https://raw.githubusercontent.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah/v1.0/timings/hajali.json',
        'https://cdn.jsdelivr.net/gh/Dafa-Alla/sudanese-reciters-ayah-by-ayah@v1.0/timings/hajali.json',
      ]);
      for (final AyahTeacher teacher in AyahTeacher.values) {
        expect(timingsUrls(teacher), hasLength(2));
        expect(
          timingsUrls(teacher).every(
            (url) =>
                url.endsWith('/timings/${teacher.mirrorId}.json') ||
                url.endsWith('timings/${teacher.mirrorId}.json'),
          ),
          isTrue,
        );
        expect(
          timingsUrls(teacher).any((url) => url.contains('/main/')),
          isFalse,
        );
      }
    });

    test('النسبة كاملة ونص تنزيل الآية بترخيصه مكتوب بصدق', () {
      expect(AyahMirrorAttribution.licenseName, 'CC BY-NC-ND 4.0');
      expect(AyahMirrorAttribution.notice, contains('وقف لوجه الله'));
      expect(AyahMirrorAttribution.notice, contains('ذكر القارئ والمصدر'));
      expect(AyahMirrorAttribution.notice, contains('بلا أي تعديل'));
      expect(AyahMirrorAttribution.notice, contains('archive.org'));
      expect(AyahMirrorAttribution.notice, contains('إصدار v1.0'));
      expect(
        AyahMirrorAttribution.ayahDownloadNotice,
        contains('Music/هامش المصحف'),
      );
      expect(
        AyahMirrorAttribution.ayahDownloadNotice,
        contains('بلا قص ولا تعديل'),
      );
      expect(
        AyahMirrorAttribution.ayahDownloadNotice,
        contains('CC BY-NC-ND 4.0'),
      );
      expect(
        AyahMirrorAttribution.ayahDownloadNotice,
        contains('بلا إنترنت'),
      );
    });

    test('تحليل التوقيتات الكاملة: 114 و6236 و112 ومقاطع صحيحة', () {
      for (final AyahTeacher teacher in AyahTeacher.values) {
        final AyahTimings timings =
            AyahTimings.parse(teacher, _timingsJson(teacher));
        expect(timings.surahCount, 114, reason: teacher.mirrorId);
        expect(timings.ayahCount, 6236, reason: teacher.mirrorId);
        expect(timings.basmalaCount, 112, reason: teacher.mirrorId);
        final AyahSegment first = timings.segment(1, 1);
        expect(first.start, Duration.zero);
        expect(first.end, const Duration(seconds: 10));
        expect(first.surahUrl, surahFileUrl(teacher, 1));
        final AyahSegment basmala = timings.segment(112, 0);
        expect(basmala.start, Duration.zero);
        expect(basmala.end, const Duration(seconds: 4));
        expect(basmala.duration, const Duration(seconds: 4));
        final AyahSegment last = timings.segment(114, 6);
        expect(last.start, const Duration(seconds: 54));
        expect(last.end, const Duration(seconds: 64));
        expect(() => timings.segment(1, 0), throwsArgumentError);
        expect(() => timings.segment(9, 0), throwsArgumentError);
        expect(() => timings.segment(2, 287), throwsArgumentError);
      }
    });

    test('تحليل التوقيتات يرفض كل خلل قبل أي بث', () {
      void expectRejected(
        void Function(Map<String, dynamic> map) mutate,
        String reason,
      ) {
        final Map<String, dynamic> map = _timingsMap(AyahTeacher.hajali);
        mutate(map);
        expect(
          () => AyahTimings.parse(AyahTeacher.hajali, jsonEncode(map)),
          throwsFormatException,
          reason: reason,
        );
      }

      expectRejected((map) => map['id'] = 'taher', 'معرّف شيخ آخر');
      expectRejected((map) => map['unit'] = 'ms', 'وحدة غير الثواني');
      expectRejected(
        (map) => (map['source'] as Map<String, dynamic>)['archive_org_item'] =
            'عنصر-آخر',
        'عنصر archive.org آخر',
      );
      expectRejected(
        (map) => ((map['source'] as Map<String, dynamic>)['file_md5']
                as Map<String, String>)
            .remove('114'),
        'بصمة ناقصة',
      );
      expectRejected(
        (map) => (map['suras'] as Map<String, dynamic>).remove('114'),
        'سورة غائبة',
      );
      expectRejected(
        (map) => (((map['suras'] as Map<String, dynamic>)['002']
                as Map<String, dynamic>)['ayat'] as Map<String, List<double>>)
            .remove('286'),
        'آية غائبة',
      );
      expectRejected(
        (map) => ((map['suras'] as Map<String, dynamic>)['001']
            as Map<String, dynamic>)['basmala'] = <double>[0, 1],
        'بسملة زائدة للفاتحة',
      );
      expectRejected(
        (map) => ((map['suras'] as Map<String, dynamic>)['002']
                as Map<String, dynamic>)
            .remove('basmala'),
        'بسملة غائبة',
      );
      expectRejected(
        (map) => (((map['suras'] as Map<String, dynamic>)['001']
                as Map<String, dynamic>)['ayat']
            as Map<String, List<double>>)['1'] = <double>[10, 10],
        'نهاية ليست بعد بداية',
      );
      expectRejected(
        (map) => (((map['suras'] as Map<String, dynamic>)['001']
                as Map<String, dynamic>)['ayat']
            as Map<String, List<double>>)['2'] = <double>[5, 15],
        'رجوع للخلف',
      );
      expect(
        () => AyahTimings.parse(AyahTeacher.hajali, 'ليس JSON'),
        throwsFormatException,
      );
    });
  });

  group('مرآة الملفات المفردة عقد مستقبلي', () {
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

  group('بوابة الصوت تبث مقطع الآية الحي', () {
    late _FakeEngine engine;
    late _FakeDownloads downloads;
    late AudioPlayerService player;
    late DownloadService downloadService;
    late _FakeTimingsStore timingsStore;
    late List<Uri> fetchedUrls;
    late Set<String> failingTimingsUrls;
    late CoreReciterAudioGateway gateway;
    late _FakeAyahZip ayahZip;

    AyahTimingsRepository repository() => AyahTimingsRepository(
          store: timingsStore,
          fetcher: (Uri url) async {
            fetchedUrls.add(url);
            if (failingTimingsUrls.contains(url.toString())) {
              throw const AudioException(
                'تعذر الجلب',
                code: 'fetch_failed',
              );
            }
            final AyahTeacher teacher = AyahTeacher.values.firstWhere(
              (t) => url.path.endsWith('${t.mirrorId}.json'),
            );
            return _timingsJson(teacher);
          },
        );

    setUp(() {
      engine = _FakeEngine();
      downloads = _FakeDownloads();
      player = AudioPlayerService.withPlatform(engine);
      downloadService = DownloadService.withPlatform(downloads);
      timingsStore = _FakeTimingsStore();
      fetchedUrls = <Uri>[];
      failingTimingsUrls = <String>{};
      ayahZip = _FakeAyahZip();
      gateway = CoreReciterAudioGateway(
        player: player,
        downloads: downloadService,
        timings: repository(),
        ayahZip: ayahZip,
      );
    });

    tearDown(() async {
      gateway.dispose();
      await player.dispose();
      await downloadService.dispose();
      await downloads.dispose();
    });

    test('طلب الشيخ: ملف السورة الحي وتنزيل آية مسموح بترخيصه', () {
      final AudioTrackRequest request = AudioTrackRequest.forTeacherAyah(
        kTeachers.first,
        112,
        0,
      );
      expect(request.audioUrl, surahFileUrl(AyahTeacher.hajali, 112));
      expect(request.fallbackAudioUrl, isNull);
      expect(request.ayahTeacher, AyahTeacher.hajali);
      expect(request.downloadAllowed, isTrue);
      expect(request.downloadBlockReason, isNull);
      expect(request.downloadFileName, contains('112000'));
      expect(request.isBasmala, isTrue);
      expect(request.label, contains('البسملة'));
      expect(
        () => AudioTrackRequest.forTeacherAyah(kAllReciters.first, 1, 1),
        throwsArgumentError,
      );
      expect(
        () => AudioTrackRequest.forTeacherAyah(kTeachers.first, 9, 0),
        throwsArgumentError,
      );
    });

    test('بث مقطع الآية بقصه داخل السورة لا السورة كاملة', () async {
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[1], 36, 58),
      );
      await _tick();
      expect(engine.loaded.single.uri, surahFileUrl(AyahTeacher.taher, 36));
      expect(engine.loaded.single.clipStart, const Duration(seconds: 574));
      expect(engine.loaded.single.clipEnd, const Duration(seconds: 584));
      expect(engine.loaded.single.ayahNumber, 58);
      expect(engine.loaded.single.title, 'سورة يس · الآية 58');
      expect(gateway.playbackState.value.isPlaying, isTrue);
      expect(gateway.playbackState.value.request?.ayahNumber, 58);
      // التوقيتات جلبت من الأساسي مرة وخزنت محلياً.
      expect(fetchedUrls.map((u) => u.toString()), <String>[
        timingsUrls(AyahTeacher.taher).first,
      ]);
      expect(timingsStore.stored[AyahTeacher.taher], isNotNull);
    });

    test('التوقيتات تجلب مرة واحدة ثم من الذاكرة والتخزين', () async {
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 1, 1),
      );
      await gateway.stop();
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 114, 6),
      );
      await _tick();
      expect(fetchedUrls, hasLength(1));
      expect(engine.loaded.last.clipStart, const Duration(seconds: 54));
      expect(engine.loaded.last.clipEnd, const Duration(seconds: 64));

      // بوابة جديدة بمخزن نفسه وجالب يفشل دائماً: البث من
      // التخزين المحلي بلا جلب.
      final _FakeEngine engine2 = _FakeEngine();
      final AudioPlayerService player2 =
          AudioPlayerService.withPlatform(engine2);
      final CoreReciterAudioGateway gateway2 = CoreReciterAudioGateway(
        player: player2,
        downloads: downloadService,
        timings: AyahTimingsRepository(
          store: timingsStore,
          fetcher: (Uri url) async =>
              throw const AudioException('لا جلب', code: 'fetch_failed'),
        ),
      );
      addTearDown(() async {
        gateway2.dispose();
        await player2.dispose();
      });
      await gateway2.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 112, 1),
      );
      await _tick();
      expect(engine2.loaded.single.clipStart, const Duration(seconds: 4));
      expect(gateway2.playbackState.value.isPlaying, isTrue);
    });

    test('تعذر توقيتات raw يجرب بديل jsDelivr للبايتات نفسها', () async {
      failingTimingsUrls.add(timingsUrls(AyahTeacher.halim).first);
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[2], 1, 1),
      );
      await _tick();
      expect(
        fetchedUrls.map((u) => u.toString()),
        timingsUrls(AyahTeacher.halim),
      );
      expect(engine.loaded.single.uri, surahFileUrl(AyahTeacher.halim, 1));
      expect(gateway.playbackState.value.isPlaying, isTrue);
    });

    test('تعذر التوقيتات كلها خطأ صادق ولا يشغّل شيئاً', () async {
      failingTimingsUrls.addAll(timingsUrls(AyahTeacher.hajali));
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers.first, 1, 1),
      );
      await _tick();
      expect(engine.loaded, isEmpty);
      expect(gateway.playbackState.value.status, AudioPlaybackStatus.error);
      expect(
        gateway.playbackState.value.message,
        contains('توقيتات الآية'),
      );
      expect(timingsStore.stored, isEmpty);
    });

    test('مخزن توقيتات فاسد لا يستعمل ويستبدل بجلب متحقق', () async {
      timingsStore.stored[AyahTeacher.taher] = '{"id":"taher"}';
      await gateway.play(
        AudioTrackRequest.forTeacherAyah(kTeachers[1], 1, 2),
      );
      await _tick();
      expect(fetchedUrls, hasLength(1));
      expect(engine.loaded.single.clipStart, const Duration(seconds: 10));
      expect(
        AyahTimings.parse(
          AyahTeacher.taher,
          timingsStore.stored[AyahTeacher.taher]!,
        ).ayahCount,
        6236,
      );
    });

    test('تكرار الآية نفسها قفز لبدايتها بلا إعادة تحميل', () async {
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 2, 255);
      await gateway.play(request);
      await _tick();
      expect(gateway.playbackState.value.isPlaying, isTrue);
      await gateway.play(request);
      await _tick();
      expect(engine.loaded, hasLength(1));
      expect(engine.seeks, <Duration>[const Duration(seconds: 2544)]);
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

    test('تنزيل الآية يحفظ ملف مصدرها في التخزين العام ويظهر منزّلاً',
        () async {
      ayahZip.available = true;
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 1, 2);
      await gateway.download(request);
      expect(ayahZip.requested, <String>['hajali/1:2']);
      expect(downloads.startedUrls, isEmpty);
      expect(
        downloads.savedLocalFileNames,
        <String>[request.downloadFileName],
      );
      final AudioDownloadState? state =
          gateway.downloadStates.value[request.key];
      expect(state?.status, AudioDownloadStatus.downloaded);
      expect(state?.sizeBytes, 2048);
      // تنزيلها مرة أخرى لا يعيد جلبها ولا حفظها.
      await gateway.download(request);
      expect(ayahZip.requested, hasLength(1));
      expect(downloads.savedLocalFileNames, hasLength(1));
      // وتشغّل من المنزّل في التخزين العام بلا شبكة ولا قص.
      await gateway.play(request);
      await _tick();
      expect(engine.loaded.single.kind, AudioSourceKind.mediaStore);
      expect(engine.loaded.single.clipStart, isNull);
      expect(gateway.playbackState.value.isPlaying, isTrue);
    });

    test('تنزيل آيات سورة آية آية ببسملتها، كل آية ملفها وحده', () async {
      ayahZip.available = true;
      for (int ayah = 0; ayah <= 4; ayah++) {
        await gateway.download(
          AudioTrackRequest.forTeacherAyah(kTeachers[2], 112, ayah),
        );
      }
      expect(downloads.startedUrls, isEmpty);
      expect(downloads.savedLocalFileNames, hasLength(5));
      expect(
        gateway.downloadStates.value.values.every(
          (state) => state.status == AudioDownloadStatus.downloaded,
        ),
        isTrue,
      );
      // فحص المنزّلة عند الفتح يظهر آيات السورة منزّلة.
      final CoreReciterAudioGateway gateway2 = CoreReciterAudioGateway(
        player: player,
        downloads: downloadService,
        timings: repository(),
        ayahZip: ayahZip,
      );
      addTearDown(gateway2.dispose);
      await gateway2.refreshDownloadedStates(<AudioTrackRequest>[
        for (int ayah = 0; ayah <= 4; ayah++)
          AudioTrackRequest.forTeacherAyah(kTeachers[2], 112, ayah),
      ]);
      expect(
        gateway2.downloadStates.value.values.every(
          (state) => state.isDownloaded && state.sizeBytes == 2048,
        ),
        isTrue,
      );
    });

    test('تعذر جلب ملف الآية خطأ صادق ولا يحفظ شيئاً', () async {
      final AudioTrackRequest request =
          AudioTrackRequest.forTeacherAyah(kTeachers.first, 1, 2);
      await gateway.download(request);
      expect(downloads.savedLocalFileNames, isEmpty);
      final AudioDownloadState? state =
          gateway.downloadStates.value[request.key];
      expect(state?.status, AudioDownloadStatus.error);
      expect(state?.message, contains('تعذّر تنزيل الآية'));
    });
  });

  group('لوح المعلّم مربوط بالبث الحي', () {
    testWidgets('يشغّل مقطع الآية الحي ويعرض النسبة والترخيص', (tester) async {
      final _RecordingGateway gateway = _RecordingGateway();
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: gateway,
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await tester.ensureVisible(find.text('شغّل وردد مع الشيخ'));
      await tester.tap(find.text('شغّل وردد مع الشيخ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.ayahNumber, 1);
      expect(
        gateway.played.single.audioUrl,
        surahFileUrl(AyahTeacher.hajali, 1),
      );
      expect(gateway.played.single.fallbackAudioUrl, isNull);
      expect(gateway.played.single.downloadAllowed, isTrue);
      expect(find.text('إيقاف الترديد'), findsOneWidget);

      // تنزيل الآية والسورة آية آية يعملان باسمهما الصريح،
      // ونص الترخيص مكتوب، والضغط ينزّل فعلاً عبر البوابة.
      await tester.ensureVisible(find.text('تنزيل هذه الآية'));
      expect(
        find.textContaining('تنزيل آيات السورة آية آية'),
        findsOneWidget,
      );
      expect(
        find.text(AyahMirrorAttribution.ayahDownloadNotice),
        findsOneWidget,
      );
      await tester.tap(find.text('تنزيل هذه الآية'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.downloaded, hasLength(1));
      expect(gateway.downloaded.single.ayahNumber, 1);
      expect(find.textContaining('الآية منزّلة على هاتفك'), findsWidgets);
      await tester.ensureVisible(
        find.textContaining('تنزيل آيات السورة آية آية'),
      );
      await tester.tap(
        find.textContaining('تنزيل آيات السورة آية آية'),
      );
      await tester.pump(const Duration(milliseconds: 500));
      // الفاتحة سبع آيات بلا بسملة مفردة، كلها نزلت آية آية.
      expect(gateway.downloaded.length, greaterThanOrEqualTo(7));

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
