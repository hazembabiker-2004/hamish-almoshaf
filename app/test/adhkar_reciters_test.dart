/// قراء الأذكار الحقيقيون وحصن المسلم دوائر: كتالوج
/// بمصدر وحقوق لكل قارئ، خريطة موثقة بلا ادعاء تغطية،
/// تشغيل وتنزيل حيث يسمح المصدر وحده، ودوائر أبواب حصن
/// المسلم بحثاً وفتحاً من الأسفل.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/data/adhkar/dhikr.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_picker.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_player.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciters.dart';
import 'package:hamish_almushaf/features/adhkar/hisn_al_muslim_sheet.dart';
import 'package:hamish_almushaf/features/lectures/hisn_al_muslim_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dhikr _dhikr(int id) => Dhikr(
      id: id,
      category: AdhkarCategory.morning,
      text: 'ذكر $id',
      repeat: 1,
      source: 'مصدر',
      grade: 'صحيح',
    );

final class _FakePlatform implements AdhkarReciterAudioPlatform {
  final StreamController<PlayerSnapshot> _states =
      StreamController<PlayerSnapshot>.broadcast();
  final List<AudioTrack> played = <AudioTrack>[];
  List<AudioTrack>? lastQueue;
  int stops = 0;

  @override
  Stream<PlayerSnapshot> get states => _states.stream;

  @override
  Future<void> play(AudioTrack track, {List<AudioTrack>? queue}) async {
    played.add(track);
    lastQueue = queue;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  Future<void> close() => _states.close();
}

final class _FakeStore extends AdhkarReciterStore {
  _FakeStore(this.dir) : super(directoryProvider: () async => dir);

  final Directory dir;
  final List<String> downloaded = <String>[];

  @override
  Future<File?> localFile(AdhkarReciter reciter, HisnDhikrRef ref) async =>
      null;

  @override
  Future<void> deleteAll(AdhkarReciter reciter) async {
    downloaded.removeWhere((String name) => name.startsWith(reciter.id));
  }

  @override
  Future<int> downloadedCount(AdhkarReciter reciter) async =>
      downloaded.where((String name) => name.startsWith(reciter.id)).length;

  @override
  Future<void> download(
    AdhkarReciter reciter,
    HisnDhikrRef ref, {
    void Function(int bytes, int total)? onProgress,
    Future<void> Function()? waitWhilePaused,
    bool Function()? isCancelled,
  }) async {
    downloaded.add(reciter.fileName(ref));
    final File file = File('${dir.path}/adhkar_reciters/'
        '${reciter.fileName(ref)}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(List<int>.filled(5000, 0x49));
  }
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('كتالوج قراء الأذكار وحقوقهم', () {
    test('قارئان حقيقيان بمصدر ونسبة وحقوق صريحة', () {
      expect(kAdhkarReciters.length, 2);
      final AdhkarReciter jumah = kAdhkarReciters.first;
      expect(jumah.name, 'محمد جمعة');
      expect(jumah.attribution, 'Recitation by Muhammad Jumah for OpenDua.');
      expect(jumah.rightsNote, contains('CC BY 4.0'));
      expect(jumah.downloadAllowed, isTrue);
      final AdhkarReciter durayhim = kAdhkarReciters.last;
      expect(durayhim.name, 'حمد الدريهم');
      expect(durayhim.attribution, contains('hisnmuslim.com'));
      // لا ترخيص تنزيل منشور لمصدره فلا تنزيل ولا ادعاء.
      expect(durayhim.downloadAllowed, isFalse);
      expect(durayhim.rightsNote, contains('لا تنزيل'));
    });

    test('خريطة موثقة: تغطية صادقة وروابط من رقم حصن وحده', () {
      final AdhkarReciter jumah = kAdhkarReciters.first;
      final AdhkarReciter durayhim = kAdhkarReciters.last;
      expect(jumah.coveredCount, 79);
      expect(durayhim.coveredCount, 74);
      expect(jumah.distinctRefs.length, 56);
      // صيغة المساء عند جمعة ملف مستقل، وعند الدريهم لا
      // يشغل تسجيل الصباح على ذكر مسائي.
      expect(
        jumah.audioUri(kDhikrHisnRefs[25]!).toString(),
        'https://audio.opendua.org/hisn/v0.0.3/OD-077-2.mp3',
      );
      expect(durayhim.audioUri(kDhikrHisnRefs[25]!), isNull);
      expect(
        durayhim.audioUri(kDhikrHisnRefs[4]!).toString(),
        'https://www.hisnmuslim.com/audio/ar/77.mp3',
      );
      // ما لا مقابل له في حصن المسلم لا تسجيل مدعى له.
      for (final int id in <int>[46, 51, 67, 85, 86, 96]) {
        expect(kDhikrHisnRefs.containsKey(id), isFalse, reason: '$id');
        expect(jumah.coversDhikr(id), isFalse);
      }
      // المعوذات المنفردة تسجيلها مجمع ومعلن.
      expect(kDhikrHisnRefs[18]!.combinedMuawwidhat, isTrue);
      expect(kDhikrHisnRefs[93]!.number, 76);
    });
  });

  group('متحكم قراء الأذكار', () {
    late Directory tempDir;
    late _FakePlatform platform;
    late _FakeStore store;
    late AdhkarReciterController controller;
    int ttsStops = 0;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tempDir = await Directory.systemTemp.createTemp('adhkar_reciters');
      platform = _FakePlatform();
      store = _FakeStore(tempDir);
      ttsStops = 0;
      controller = AdhkarReciterController(
        platform: platform,
        store: store,
        onBeforePlay: () async => ttsStops++,
      );
    });

    tearDown(() async {
      controller.dispose();
      await platform.close();
      await tempDir.delete(recursive: true);
    });

    test('اختيار القارئ يحفظ ويعاين ويوقف نطق الهاتف', () async {
      await controller.selectReciter(kAdhkarReciters.first);
      expect(controller.selectedReciter?.id, 'muhammad-jumah');
      expect(platform.played.single.uri, contains('OD-091.mp3'));
      expect(controller.playingDhikrId, -2);
      expect(ttsStops, 1);
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(kAdhkarReciterPrefKey), 'muhammad-jumah');
      await controller.selectReciter(null);
      expect(controller.selectedReciter, isNull);
      expect(prefs.getString(kAdhkarReciterPrefKey), isNull);
    });

    test('تشغيل ذكر مغطى وإيقافه، وغير المغطى يعود لنطق الهاتف', () async {
      await controller.selectReciter(kAdhkarReciters.first);
      platform.played.clear();
      expect(await controller.toggleDhikr(_dhikr(1)), isTrue);
      expect(platform.played.single.uri, contains('OD-075.mp3'));
      expect(controller.playingDhikrId, 1);
      expect(await controller.toggleDhikr(_dhikr(1)), isTrue);
      expect(platform.stops, 1);
      expect(controller.playingDhikrId, isNull);
      // ذكر بلا مقابل في حصن المسلم: لا تشغيل مدعى.
      expect(await controller.toggleDhikr(_dhikr(85)), isFalse);
    });

    test('استماع مجموعة متتابعاً مع إعلان ما لا تسجيل له', () async {
      await controller.selectReciter(kAdhkarReciters.last);
      final int played = await controller.playCategory(
        <Dhikr>[_dhikr(1), _dhikr(85), _dhikr(7)],
      );
      expect(played, 2);
      expect(platform.lastQueue?.length, 2);
      expect(controller.playingCategory, isTrue);
      expect(controller.message, contains('2 من 3'));
      expect(await controller.playCategory(<Dhikr>[_dhikr(1)]), -1);
      expect(controller.playingCategory, isFalse);
    });

    test('تنزيل كامل حيث يسمح المصدر، وممنوع حيث لا يسمح', () async {
      await controller.selectReciter(kAdhkarReciters.first);
      await controller.downloadAll();
      expect(store.downloaded.length, 56);
      expect(controller.downloadedCount, 56);
      expect(controller.message, contains('بلا إنترنت'));
      await controller.deleteDownloads();
      expect(controller.downloadedCount, 0);
      // الدريهم: لا تنزيل أصلاً، والمخزن يرفض صراحة.
      await controller.selectReciter(kAdhkarReciters.last);
      await controller.downloadAll();
      expect(store.downloaded, isEmpty);
      await expectLater(
        AdhkarReciterStore()
            .download(kAdhkarReciters.last, const HisnDhikrRef(75)),
        throwsStateError,
      );
    });
  });

  group('منتقي القراء وحصن المسلم دوائر', () {
    testWidgets('دوائر القراء بجانب نطق الهاتف ونسبة عربية قصيرة',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final _FakePlatform platform = _FakePlatform();
      final Directory tempDir =
          Directory.systemTemp.createTempSync('adhkar_picker');
      addTearDown(() => tempDir.deleteSync(recursive: true));
      final AdhkarReciterController controller = AdhkarReciterController(
        platform: platform,
        store: _FakeStore(tempDir),
      );
      addTearDown(controller.dispose);
      addTearDown(platform.close);
      await tester.pumpWidget(
        _host(AdhkarReciterPicker(controller: controller)),
      );
      await tester.pumpAndSettle();
      expect(find.text('من يقرأ لك الأذكار؟'), findsOneWidget);
      expect(find.text('نطق الهاتف'), findsOneWidget);
      expect(find.text('محمد جمعة'), findsOneWidget);
      expect(find.text('حمد الدريهم'), findsOneWidget);
      expect(find.text('يقرأ ٧٩ من ٩٦ ذكراً'), findsOneWidget);
      await tester.tap(find.text('محمد جمعة'));
      // دائرة الصوت الناطق تنبض بحركة متكررة فلا استقرار كاملاً.
      await tester.pump(const Duration(milliseconds: 700));
      // سطر نسبة عربي قصير فقط؛ نص الرخصة الإنجليزي بقي في
      // الكتالوج (مختبَر أعلاه) وخرج من الصفحة.
      expect(
        find.textContaining('تسجيلات محمد جمعة من OpenDua'),
        findsOneWidget,
      );
      expect(find.textContaining('Recitation by'), findsNothing);
      expect(find.textContaining('CC BY 4.0'), findsNothing);
      expect(find.textContaining('نزّل تسجيلات محمد جمعة'), findsOneWidget);
      await tester.tap(find.text('حمد الدريهم'));
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find.textContaining('قراءة حمد الدريهم من موقع حصن المسلم'),
        findsOneWidget,
      );
      expect(find.textContaining('hisnmuslim.com'), findsNothing);
      expect(
        find.text('استماع داخل التطبيق فقط، بلا تنزيل'),
        findsOneWidget,
      );
      // لا زر تنزيل لمن لا يسمح مصدره.
      expect(find.textContaining('نزّل تسجيلات'), findsNothing);
    });

    testWidgets('أبواب حصن المسلم دوائر شبكية وبحث وفتح باب',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(const HisnAlMuslimSheet()));
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
      expect(find.text('وقف لله تعالى'), findsOneWidget);
      expect(find.text(hisnAlMuslimChapters[1].title), findsOneWidget);
      // بحث بلا تشكيل يجد الباب المشكول عنوانه.
      await tester.enterText(find.byType(TextField), 'اذكار الصباح');
      await tester.pumpAndSettle();
      final Finder morning = find.textContaining('الصَّبَاحِ');
      expect(morning, findsWidgets);
      await tester.tap(morning.first);
      await tester.pumpAndSettle();
      expect(find.text('وقف لله تعالى'), findsWidgets);
      expect(find.text('رجوع إلى أبواب حصن المسلم'), findsOneWidget);
    });
  });
}
