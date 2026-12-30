/// كتالوج القراء الحقيقي وربط واجهته ببوابة الصوت المجردة.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/reciters/widgets/player_bar.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/hamish_harness.dart';

/// بوابة وهمية للاختبار تنفذ العقد وتسجل الطلبات.
class _FakeAudioGateway implements ReciterAudioGateway, ReciterDownloadManager {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );

  final List<AudioTrackRequest> played = <AudioTrackRequest>[];
  final List<AudioTrackRequest> downloaded = <AudioTrackRequest>[];
  final List<AudioTrackRequest> deletedDownloads = <AudioTrackRequest>[];
  final List<AudioTrackRequest> cancelledDownloads = <AudioTrackRequest>[];

  /// مفاتيح سور موجودة على الهاتف قبل فتح الصفحة، بحجمها.
  final Map<String, int> seededDownloaded = <String, int>{};
  int pauses = 0;
  int resumes = 0;
  int stops = 0;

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
  Future<void> pause() async {
    pauses++;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.paused,
      request: _playback.value.request,
    );
  }

  @override
  Future<void> resume() async {
    resumes++;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.playing,
      request: _playback.value.request,
    );
  }

  @override
  Future<void> stop() async {
    stops++;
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
    seededDownloaded[request.key] = 2048;
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState(
        status: AudioDownloadStatus.downloaded,
        sizeBytes: 2048,
      ),
    };
  }

  @override
  Future<void> refreshDownloadedStates(
    Iterable<AudioTrackRequest> requests,
  ) async {
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      for (final AudioTrackRequest request in requests)
        request.key: seededDownloaded.containsKey(request.key)
            ? AudioDownloadState(
                status: AudioDownloadStatus.downloaded,
                sizeBytes: seededDownloaded[request.key],
              )
            : const AudioDownloadState.notDownloaded(),
    };
  }

  @override
  Future<bool> cancelDownload(AudioTrackRequest request) async {
    cancelledDownloads.add(request);
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState.notDownloaded(),
    };
    return true;
  }

  @override
  Future<bool> deleteDownload(AudioTrackRequest request) async {
    deletedDownloads.add(request);
    seededDownloaded.remove(request.key);
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState.notDownloaded(),
    };
    return true;
  }
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
}

void main() {
  group('كتالوج القراء', () {
    test('قراء السودان الخمسة عشر العاملون أولاً وبترتيب القائمة المعتمدة', () {
      expect(kSudaneseReciters, hasLength(15));
      expect(kSudaneseReciters.first.name, 'نورين محمد صديق');
      expect(kSudaneseReciters.last.name, 'حسام عبد الباقي');
      expect(
        kSudaneseReciters.every((r) => r.country == 'السودان'),
        isTrue,
      );
      expect(
        kSudaneseReciters.map((r) => r.id).toSet(),
        hasLength(15),
      );
      expect(kAllReciters, hasLength(327));
      expect(kAllReciters.every((r) => r.hasPlayableAudio), isTrue);
    });

    test('الأساسيون ثمانية وعفيف محمد تاج تحت إثيوبيا لا السودان', () {
      // ثمانية أساسيون وعفيف ثم كتالوج العالم 303 مصاحف.
      expect(kGeneralReciters, hasLength(9 + 303));
      expect(kWorldReciters, hasLength(303));
      final afif = kGeneralReciters[8];
      expect(afif.name, 'عفيف محمد تاج');
      expect(afif.country, 'إثيوبيا');
      expect(afif.note, contains('إثيوبيا'));
      expect(
        kSudaneseReciters.any((r) => r.name == 'عفيف محمد تاج'),
        isFalse,
      );
      expect(
        kGeneralReciters.take(8).map((r) => r.name),
        containsAll(<String>[
          'مشاري راشد العفاسي',
          'محمود خليل الحصري',
          'محمد صديق المنشاوي',
          'عبد الباسط عبد الصمد',
          'عبد الرحمن السديس',
          'سعود الشريم',
          'ماهر المعيقلي',
          'أبو بكر الشاطري',
        ]),
      );
    });

    test('مشايخ تعلّم التلاوة ثلاثة فقط بأسمائهم المعتمدة', () {
      expect(
        kTeachers.map((r) => r.name),
        <String>[
          'محمد عثمان حاج علي',
          'أحمد محمد طاهر',
          'عبد الحليم حسين',
        ],
      );
      expect(kTeachers.every((r) => r.completeMushaf), isTrue);
    });

    test('السور 114 وأنماط الروابط المتحقق منها في الكتالوج', () {
      expect(kSurahNames, hasLength(114));
      expect(kSurahNames.first, 'الفاتحة');
      expect(kSurahNames.last, 'الناس');
      expect(kArchiveSurahFileNames, hasLength(114));
      // الأساسيون من mp3quran CDN بأنماطها الدقيقة، والمرتل
      // لعبد الباسط r3 لا r1.
      expect(
        kGeneralReciters.first.surahAudioUrl(36),
        'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/036.mp3',
      );
      expect(
        reciterById('abdul-basit-abdul-samad')!.surahAudioUrl(1),
        'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/001.mp3',
      );
      expect(
        kSudaneseReciters.first.surahAudioUrl(1),
        'https://cdn.mp3quran.net/audio/noreen-siddiq/r1/001.mp3',
      );
      expect(kSudaneseReciters.first.surahAudioUrl(115), isNull);
      // حاج علي بأسماء ملفات عربية من جدول archive.org حرفياً.
      final hajAli = reciterById('mohamed-othman-haj-ali')!;
      expect(
        hajAli.surahAudioUrl(1),
        'https://archive.org/download/z250926_1526xxxs/'
        '${Uri.encodeComponent('001 - الفاتحة.mp3')}',
      );
      expect(
        hajAli.surahAudioUrl(84),
        contains(Uri.encodeComponent('084 - الإنشقاق.mp3')),
      );
      // مشايخ آية بآية بلا رابط آية مباشر حتى تفعّل حزمهم.
      expect(kTeachers.first.surahAudioUrl(1), isNull);
    });

    test('المختارات موسومة بعددها الفعلي والأربعة الناقصون وحسام حاضرون', () {
      final hammam = reciterById('hammam-taj-alsir')!;
      expect(hammam.playableSurahs, hasLength(58));
      expect(hammam.completeMushaf, isFalse);
      expect(hammam.surahAudioUrl(29), isNull);
      expect(hammam.nextSurahAfter(28), 31);
      final afif = reciterById('afif-mohamed-taj')!;
      expect(afif.playableSurahs, hasLength(22));
      expect(afif.completeMushaf, isFalse);
      expect(afif.note, contains('مختارة'));
      final waddah = reciterById('waddah-khidir-hussein')!;
      expect(waddah.playableSurahs, <int>[37, 45, 53, 70, 77, 88]);
      expect(waddah.needsReferer, isTrue);
      // الأربعة الناقصون وحسام دخلوا بسورهم العاملة المفحوصة
      // موسومين «تلاوات مختارة» وبثاً فقط، فلا قارئ بلا صوت.
      final hamdoun = reciterById('siddig-ahmed-hamdoun')!;
      expect(hamdoun.playableSurahs, <int>[12, 13, 36]);
      expect(hamdoun.completeMushaf, isFalse);
      final mohamedNour = reciterById('mohamed-nour-alislam')!;
      expect(mohamedNour.playableSurahs, hasLength(114));
      expect(mohamedNour.completeMushaf, isFalse);
      expect(mohamedNour.note, contains('مختارة'));
      final kamel = reciterById('kamel-albaili')!;
      expect(kamel.playableSurahs, hasLength(114));
      // الملك 404 عند طريق القرآن في فحص 2026-12-30 الليلي،
      // فرابطها الصريح من الأرشيف وبقية سوره من مصدره.
      expect(
        kamel.surahAudioUrl(67),
        'https://archive.org/download/kamel-al-baili/067.mp3',
      );
      expect(
        kamel.surahAudioUrl(66),
        'https://media.way2quran.com/kaml-al-byly/hafs-an-asim/066.mp3',
      );
      expect(kamel.completeMushaf, isFalse);
      expect(kamel.note, contains('مختارة'));
      final ahmedNour = reciterById('ahmed-nour-alislam')!;
      expect(ahmedNour.playableSurahs, hasLength(70));
      expect(ahmedNour.completeMushaf, isFalse);
      final husam = reciterById('husam-abdul-baqi')!;
      expect(husam.playableSurahs, <int>[1, 17, 24]);
      expect(husam.completeMushaf, isFalse);
      for (final reciter in <Reciter>[
        hamdoun,
        mohamedNour,
        kamel,
        ahmedNour,
        husam,
      ]) {
        expect(reciter.country, 'السودان', reason: reciter.id);
        expect(reciter.downloadAllowed, isTrue, reason: reciter.id);
        expect(reciter.hasPlayableAudio, isTrue, reason: reciter.id);
      }
    });

    test('تنزيل كل القراء مفتوح كاملاً بأمر حازم ونصه صادق', () {
      // 327 مصحفاً كلها قابلة للتنزيل إلى هاتف المستخدم:
      // 15 سودانية و9 أساسية بعفيف و303 عالم.
      expect(kAllReciters, hasLength(327));
      for (final reciter in kAllReciters) {
        expect(reciter.downloadAllowed, isTrue, reason: reciter.id);
        expect(reciter.hasPlayableAudio, isTrue, reason: reciter.id);
        expect(reciter.rightsNote.trim(), isNotEmpty, reason: reciter.id);
        expect(
          reciter.rightsNote,
          contains('التنزيل'),
          reason: reciter.id,
        );
        expect(
          reciter.rightsNote,
          isNot(contains('بث فقط')),
          reason: reciter.id,
        );
      }
      // السودانيون الخمسة عشر كلهم، بمن كانوا بثاً فقط.
      expect(kSudaneseReciters, hasLength(15));
      expect(
        kSudaneseReciters.every((r) => r.downloadAllowed),
        isTrue,
      );
      // من لا ترخيص إعادة نشر عند مصدره نصه يفرق بين
      // التنزيل الشخصي المفتوح وإعادة الرفع أو البيع.
      final saleh = reciterById('saleh-ahmed-saleh')!;
      expect(saleh.rightsNote, contains('للاستماع الشخصي'));
      expect(saleh.rightsNote, contains('لا لإعادة رفعه أو بيعه'));
    });

    test('كتالوج العالم كامل بلا تكرار وبسور موثقة وتنزيل مرخص', () {
      // 215 مصحفاً كاملاً و88 مختارات بسورها المعدودة في الفهرس.
      expect(kWorldReciters.where((r) => r.completeMushaf), hasLength(215));
      expect(
        kWorldReciters.where((r) => !r.completeMushaf),
        hasLength(88),
      );
      for (final reciter in kWorldReciters) {
        expect(reciter.source, ReciterAudioSource.mp3Quran, reason: reciter.id);
        expect(reciter.downloadAllowed, isTrue, reason: reciter.id);
        expect(reciter.hasPlayableAudio, isTrue, reason: reciter.id);
        expect(reciter.photoAsset, isNull, reason: reciter.id);
        expect(
          reciter.surahAudioUrl(reciter.playableSurahs.first),
          startsWith('https://cdn.mp3quran.net/audio/'),
          reason: reciter.id,
        );
        if (!reciter.completeMushaf) {
          expect(reciter.note, contains('مختارة'), reason: reciter.id);
          expect(
            reciter.playableSurahs.length,
            lessThan(114),
            reason: reciter.id,
          );
        }
      }
      // لا معرف مكرر في الكتالوج كله، ولا خادم مصحف مكرر.
      expect(
        kAllReciters.map((r) => r.id).toSet(),
        hasLength(kAllReciters.length),
      );
      final servers = <String>[
        for (final r in kAllReciters)
          if (r.audioBaseUrl != null) r.audioBaseUrl!,
      ];
      expect(servers.toSet(), hasLength(servers.length));
    });

    test('الصور المرخصة سبع فقط والهيدر يشارك الكتالوج', () {
      final withPhoto =
          kAllReciters.where((r) => r.photoAsset != null).toList();
      expect(withPhoto, hasLength(7));
      expect(kReciterPhotoCredits, hasLength(7));
      for (final reciter in withPhoto) {
        expect(reciter.photoAsset, 'assets/reciters/${reciter.id}.webp');
      }
      // لا صورة لعبد الباسط والشاطري وعفيف وبقية السودانيين.
      for (final id in <String>[
        'abdul-basit-abdul-samad',
        'abu-bakr-alshatri',
        'afif-mohamed-taj',
        'nourin-mohamed-siddig',
      ]) {
        expect(reciterById(id)!.photoAsset, isNull, reason: id);
      }
      expect(kTeachers.every((r) => r.photoAsset == null), isTrue);
      final catalogIds = <String>{
        for (final r in kSudaneseReciters) r.id,
        for (final r in kGeneralReciters) r.id,
      };
      expect(
        todayReciters.every((r) => catalogIds.contains(r.id)),
        isTrue,
      );
    });

    test('المصاحف الـ327 تجمع في 261 شيخاً بلا تكرار', () {
      expect(kAllSheikhs, hasLength(261));
      expect(kSudaneseSheikhs, hasLength(15));
      expect(kGeneralSheikhs, hasLength(246));
      // كل مصحف في شيخ واحد بعينه، ولا مصحف ضائع أو مكرر.
      final List<String> groupedIds = <String>[
        for (final ReciterSheikh sheikh in kAllSheikhs)
          for (final Reciter mushaf in sheikh.mushafs) mushaf.id,
      ];
      expect(groupedIds, hasLength(327));
      expect(groupedIds.toSet(), hasLength(327));
      expect(
        groupedIds.toSet(),
        kAllReciters.map((Reciter r) => r.id).toSet(),
      );
      // لا اسمان لشيخ واحد بعد توحيد المسافات والهمزات.
      expect(
        kAllSheikhs.map((ReciterSheikh s) => reciterSheikhKey(s.name)).toSet(),
        hasLength(261),
      );
      // السودانيون أولاً، ولكل شيخ رواياته بوسوم مميزة.
      expect(kAllSheikhs.take(15), kSudaneseSheikhs);
      expect(
        kAllSheikhs.where((ReciterSheikh s) => s.hasMultipleMushafs),
        hasLength(24),
      );
      for (final ReciterSheikh sheikh in kAllSheikhs) {
        expect(
          sheikh.riwayaLabels.toSet(),
          hasLength(sheikh.mushafs.length),
          reason: sheikh.name,
        );
      }
    });

    test('متعددو الروايات شيخ واحد برواياتهم كلها', () {
      ReciterSheikh sheikhNamed(String name) => kAllSheikhs.singleWhere(
            (ReciterSheikh s) =>
                reciterSheikhKey(s.name) == reciterSheikhKey(name),
          );
      // الأكثر روايات: أحمد ديبان 13 وصابر عبدالحكم 10.
      expect(sheikhNamed('أحمد ديبان').mushafs, hasLength(13));
      expect(sheikhNamed('صابر عبدالحكم').mushafs, hasLength(10));
      expect(sheikhNamed('مفتاح السلطني').mushafs, hasLength(8));
      expect(sheikhNamed('عبدالرشيد صوفي').mushafs, hasLength(7));
      // الأساسيون يضمون مصاحف العالم فلا يتكررون.
      expect(sheikhNamed('محمود خليل الحصري').mushafs, hasLength(6));
      expect(sheikhNamed('محمد صديق المنشاوي').mushafs, hasLength(4));
      expect(sheikhNamed('ماهر المعيقلي').mushafs, hasLength(3));
      // اختلاف المسافات لا يصنع شيخين.
      final ReciterSheikh abdulBasit = sheikhNamed('عبد الباسط عبد الصمد');
      expect(abdulBasit.mushafs, hasLength(3));
      expect(abdulBasit.representative.id, 'abdul-basit-abdul-samad');
      // السوداني محمد عبد الكريم يضم ورش العالم ويبقى سودانياً أولاً.
      final ReciterSheikh abdulKarim = sheikhNamed('محمد عبد الكريم');
      expect(abdulKarim.group, ReciterGroup.sudanese);
      expect(abdulKarim.mushafs, hasLength(2));
      expect(
        abdulKarim.mushafs.map((Reciter m) => m.riwayaLabel),
        contains(contains('ورش عن نافع')),
      );
      expect(
        kGeneralSheikhs.any(
          (ReciterSheikh s) =>
              reciterSheikhKey(s.name) == reciterSheikhKey('محمد عبدالكريم'),
        ),
        isFalse,
      );
      // صورة الشيخ المرخصة تظهر ولو في مصحفه الممثّل وحده.
      expect(
        sheikhNamed('محمود خليل الحصري').photoAsset,
        'assets/reciters/mahmoud-khalil-alhusary.webp',
      );
    });
  });

  group('شاشة القراء مربوطة بالبوابة', () {
    testWidgets('بلا وسم نموذج والسودان أولاً وعفيف يظهر بالبحث',
        (tester) async {
      await pumpScreen(
        tester,
        RecitersScreen(audioGateway: _FakeAudioGateway()),
      );
      await settleLoading(tester);

      expect(find.textContaining('نموذج'), findsNothing);
      expect(find.text('قراء السودان'), findsWidgets);
      expect(find.text('نورين محمد صديق'), findsOneWidget);
      expectNoLayoutException(tester, 'القراء');

      await tester.enterText(find.byType(TextField), 'عفيف');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('عفيف محمد تاج'), findsOneWidget);
      expect(find.textContaining('إثيوبيا'), findsNothing);
    });

    testWidgets('كل قارئ دائرة صورة واسم فقط بلا مربع ولا نصوص زائدة',
        (tester) async {
      await pumpScreen(
        tester,
        RecitersScreen(audioGateway: _FakeAudioGateway()),
      );
      await settleLoading(tester);

      final Finder firstCard = find.byType(ReciterCard).first;
      final Reciter first = kSudaneseReciters.first;
      expect(
        find.descendant(of: firstCard, matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: firstCard, matching: find.text(first.name)),
        findsOneWidget,
      );
      expect(find.text(first.note), findsNothing);
      expect(find.text(first.riwaya), findsNothing);
      expect(find.text('افتح صفحته'), findsNothing);
      expect(find.text('فضّله'), findsNothing);
      expect(
        find.descendant(of: firstCard, matching: find.text('مصحف كامل')),
        findsNothing,
      );
      expectNoLayoutException(tester, 'دائرة واسم فقط');
    });

    testWidgets('فلتر تعلّم التلاوة يعرض المشايخ الثلاثة وحدهم',
        (tester) async {
      await pumpScreen(
        tester,
        RecitersScreen(audioGateway: _FakeAudioGateway()),
      );
      await settleLoading(tester);

      await tester.tap(find.text('تعلّم التلاوة').first);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('تعلّم التلاوة آية آية'), findsWidgets);
      for (final teacher in kTeachers) {
        expect(find.text(teacher.name), findsWidgets,
            reason: 'الشيخ المعلم ${teacher.name} غائب عن فلتره');
      }
      expect(find.bySemanticsLabel(RegExp('تعلّم معه:')), findsNWidgets(3));
      expect(find.text('نورين محمد صديق'), findsNothing);
      expectNoLayoutException(tester, 'فلتر المعلمين');
    });

    testWidgets('تشغيل وتنزيل من لوح القارئ وشريط مشغل واحد ظاهر',
        (tester) async {
      final gateway = _FakeAudioGateway();
      // شريط المشغل يركّبه الهيكل فوق الأبواب في كل
      // الشاشات؛ هنا كما يركّبه الهيكل فوق شاشة القراء.
      await pumpScreen(
        tester,
        Column(
          children: [
            Expanded(child: RecitersScreen(audioGateway: gateway)),
            GlobalPlayerBar(gateway: gateway),
          ],
        ),
      );
      await settleLoading(tester);

      await _tapVisible(tester, find.byType(ReciterCard).first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('سورة الفاتحة'), findsOneWidget);
      expect(find.textContaining('نموذج'), findsNothing);

      await _tapVisible(tester, find.bySemanticsLabel('تشغيل سورة الفاتحة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.reciterName, 'نورين محمد صديق');
      expect(gateway.played.single.surahNumber, 1);
      expect(gateway.played.single.audioUrl, endsWith('/001.mp3'));
      expect(find.textContaining('يُشغَّل الآن'), findsWidgets);

      await _tapVisible(
        tester,
        find.bySemanticsLabel(RegExp('تنزيل سورة الفاتحة')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.downloaded, hasLength(1));
      expect(find.textContaining('منزّلة على الهاتف'), findsWidgets);

      await _tapVisible(
          tester, find.bySemanticsLabel('إيقاف سورة الفاتحة مؤقتاً'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.pauses, 1);
      expect(find.textContaining('متوقف مؤقتاً'), findsWidgets);

      // إغلاق اللوح يبقي شريط المشغل الواحد ظاهراً فوق الشاشة.
      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 600));
      // شريط المشغل الشامل: الاسم في سطر وسورته وحالته
      // وتقدمه في سطر تحته، بلا زحمة.
      expect(find.text('نورين محمد صديق'), findsWidgets);
      expect(find.textContaining('سورة الفاتحة ·'), findsWidgets);
      // الشريط الداخلي الأصغر: الإيقاف الكامل زر أيقوني
      // بدلالته الصريحة لا زر نصي عريض يزحم الشريط.
      expect(
        find.byKey(const ValueKey<String>('player-stop')),
        findsOneWidget,
      );

      await _tapVisible(
          tester, find.byKey(const ValueKey<String>('player-toggle')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.resumes, 1);
      expect(find.textContaining('يُشغَّل الآن'), findsWidgets);

      await tester.tap(
        find.byKey(const ValueKey<String>('player-stop')),
      );
      // الشريط ينسحب بأنيميشن سلس بعد الإيقاف الكامل.
      await tester.pumpAndSettle();
      expect(gateway.stops, 1);
      expect(
        find.byKey(const ValueKey<String>('player-stop')),
        findsNothing,
      );
      expectNoLayoutException(tester, 'شريط المشغل');
    });

    testWidgets('تعلّم التلاوة يفتح لوح الآيات ويشغل الآية عبر البوابة',
        (tester) async {
      // لوح المعلّم يقرأ نص المصحف كاملاً من بذرة Tanzil
      // الحقيقية: SQLite على المضيف ومجلد دعم مؤقت للأصل.
      sqfliteFfiInit();
      sqflite.databaseFactory = databaseFactoryFfi;
      final Directory supportDir =
          Directory.systemTemp.createTempSync('hamish_teacher_test_');
      addTearDown(() => supportDir.deleteSync(recursive: true));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall call) async => supportDir.path,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        ),
      );
      final gateway = _FakeAudioGateway();
      await pumpScreen(tester, RecitersScreen(audioGateway: gateway));
      await settleLoading(tester);

      await tester.tap(find.text('تعلّم التلاوة').first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('محمد عثمان حاج علي'), findsOneWidget);
      expect(find.text('أحمد محمد طاهر'), findsOneWidget);
      expect(find.text('عبد الحليم حسين'), findsOneWidget);
      expect(find.text('نورين محمد صديق'), findsNothing);

      await _tapVisible(tester, find.byType(ReciterCard).first);
      // تحميل البذرة الحقيقية عمل ملفات فعلي خارج الزمن الوهمي.
      for (int attempt = 0;
          attempt < 50 && find.textContaining('6236 آية').evaluate().isEmpty;
          attempt++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('114 سورة'), findsWidgets);
      expect(find.textContaining('6236 آية'), findsWidgets);
      expect(find.textContaining('نموذج'), findsNothing);
      expect(find.text('شغّل وردد مع الشيخ'), findsOneWidget);

      await _tapVisible(tester, find.text('شغّل وردد مع الشيخ'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.reciterId, 'teacher-mohamed-othman-haj-ali');
      expect(gateway.played.single.surahNumber, 1);
      expect(gateway.played.single.ayahNumber, 1);
      expect(find.text('إيقاف الترديد'), findsOneWidget);

      await _tapVisible(tester, find.text('إيقاف الترديد'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.pauses, 1);
      expectNoLayoutException(tester, 'لوح تعلّم التلاوة');
    });

    testWidgets('بلا بوابة ممررة المحوّل الحقيقي يعلن تعذر المحرك بصدق',
        (tester) async {
      // محرك أصلي غائب: قناة الصوت ترمي كما على جهاز بلا تنفيذ.
      const MethodChannel audioChannel =
          MethodChannel('app.hamishalmushaf.quran/audio');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        audioChannel,
        (call) async => throw PlatformException(code: 'playback_failed'),
      );
      for (final String name in <String>[
        'app.hamishalmushaf.quran/audio_events',
        'app.hamishalmushaf.quran/download_events',
      ]) {
        tester.binding.defaultBinaryMessenger.setMockStreamHandler(
          EventChannel(name),
          MockStreamHandler.inline(onListen: (args, sink) {}),
        );
      }
      const MethodChannel downloadsChannel =
          MethodChannel('app.hamishalmushaf.quran/downloads');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        downloadsChannel,
        (call) async => null,
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(audioChannel, null);
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(downloadsChannel, null);
      });
      await pumpScreen(tester, const RecitersScreen());
      await settleLoading(tester);

      await _tapVisible(tester, find.byType(ReciterCard).first);
      await tester.pump(const Duration(milliseconds: 600));
      await _tapVisible(tester, find.bySemanticsLabel('تشغيل سورة الفاتحة'));
      // رسائل قناة المنصة حقيقية لا تحركها ساعة الاختبار الوهمية.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      // في بيئة الاختبار لا محرك أصلي، فيظهر الخطأ ولا يدعى صوت.
      expect(
        find.textContaining(RegExp('غير متاح|تعذّر')),
        findsWidgets,
      );
      expect(find.textContaining('يُشغَّل الآن'), findsNothing);
    });

    testWidgets('الشيخ متعدد الروايات مرة واحدة ورواياته تختار من صفحته',
        (tester) async {
      final gateway = _FakeAudioGateway();
      await pumpScreen(tester, RecitersScreen(audioGateway: gateway));
      await settleLoading(tester);

      // أحمد ديبان له 13 مصحفاً ويظهر دائرة واحدة باسم واحد.
      await tester.enterText(find.byType(TextField), 'أحمد ديبان');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ReciterCard), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ReciterCard),
          matching: find.text('أحمد ديبان'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('وجدنا 1 قارئاً'), findsOneWidget);

      await _tapVisible(tester, find.byType(ReciterCard).first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('رواياته (13)'), findsOneWidget);

      // اختيار حفص يبدل التشغيل والتنزيل إلى مصحفها بعينه.
      await _tapVisible(
        tester,
        find.textContaining('حفص عن عاصم - مرتل'),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _tapVisible(tester, find.bySemanticsLabel('تشغيل سورة الفاتحة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.played, hasLength(1));
      expect(gateway.played.single.reciterId, 'mp3quran-265-265');
      await _tapVisible(
        tester,
        find.bySemanticsLabel(RegExp('تنزيل سورة الفاتحة')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.downloaded, hasLength(1));
      expect(gateway.downloaded.single.reciterId, 'mp3quran-265-265');
      expectNoLayoutException(tester, 'اختيار الرواية');
    });

    testWidgets('البحث برواية يجد شيخها مرة واحدة', (tester) async {
      await pumpScreen(
        tester,
        RecitersScreen(audioGateway: _FakeAudioGateway()),
      );
      await settleLoading(tester);

      // محمد عبد الكريم سوداني بروايتي حفص وورش، ويظهر مرة.
      await tester.enterText(find.byType(TextField), 'محمد عبد الكريم');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ReciterCard), findsOneWidget);
      await _tapVisible(tester, find.byType(ReciterCard).first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('رواياته (2)'), findsOneWidget);
      expect(find.textContaining('ورش عن نافع'), findsWidgets);
      expectNoLayoutException(tester, 'بحث الرواية');
    });

    testWidgets('تنزيل صالح مفتوح والمنزّلة تظهر بحجمها وتحذف من إدارتها',
        (tester) async {
      final gateway = _FakeAudioGateway()
        ..seededDownloaded['saleh-ahmed-saleh:1'] = 3 * 1024 * 1024;
      await pumpScreen(tester, RecitersScreen(audioGateway: gateway));
      await settleLoading(tester);

      await tester.enterText(find.byType(TextField), 'صالح أحمد');
      await tester.pump(const Duration(milliseconds: 300));
      await _tapVisible(tester, find.byType(ReciterCard).first);
      await tester.pump(const Duration(milliseconds: 600));
      // إطار إضافي بعد فحص المنزّلة عند فتح الصفحة.
      await tester.pump();
      // الفاتحة منزّلة من جلسة سابقة: تظهر منزّلة بحجمها
      // في ملخص الإدارة وصفها، وزرها حذف لا تنزيل.
      expect(
          find.textContaining('المنزّلة على هاتفك: 1 من 114'), findsOneWidget);
      expect(find.textContaining('منزّلة على الهاتف · 3.0 ميغابايت'),
          findsWidgets);
      expect(find.text('حذف سوره المنزّلة كلها (1)'), findsOneWidget);
      expect(find.textContaining('التنزيل مفتوح كاملاً'), findsWidgets);
      // حذفها من صفها بتأكيد.
      await _tapVisible(
        tester,
        find.bySemanticsLabel(RegExp('منزّلة على الهاتف، حذفها')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('حذف سورة الفاتحة المنزّلة؟'), findsOneWidget);
      await tester.tap(find.text('حذف'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(gateway.deletedDownloads, hasLength(1));
      expect(
          find.textContaining('لا سورة منزّلة على هاتفك بعد'), findsOneWidget);
      // وتنزيلها من جديد مفتوح ككل القراء.
      await _tapVisible(
        tester,
        find.bySemanticsLabel(RegExp('تنزيل سورة الفاتحة إلى')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(gateway.downloaded, hasLength(1));
      expect(gateway.downloaded.single.reciterId, 'saleh-ahmed-saleh');

      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.enterText(find.byType(TextField), 'حمدون');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ReciterCard), findsWidgets);
      expect(find.textContaining('صديق أحمد حمدون'), findsWidgets);
      expectNoLayoutException(tester, 'حمدون يظهر بمختاراته');
    });
  });
}
