/// درس تعلّم التلاوة مكتمل المميزات: تكرار مقطع بلا
/// انتقال قبل اكتمال الآية، حفظ موضع وهدف وتقدم لكل
/// شيخ، انتقال سريع برقم الآية، ونسخ الآية بنسبتها
/// للمشاركة.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';
import 'helpers/teacher_fake_repository.dart';

/// بوابة درس وهمية: تسجل التشغيل وتصدر اكتمال الآية
/// بطلب الاختبار وحده، فلا انتقال قبل الاكتمال الفعلي.
class _LessonGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );
  final List<AudioTrackRequest> played = <AudioTrackRequest>[];
  final List<double> speeds = <double>[];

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
      duration: const Duration(seconds: 10),
    );
  }

  /// اكتمال الآية الجارية فعلاً كما يبلغه المشغل الحقيقي.
  void completeCurrent() {
    final AudioTrackRequest? request = _playback.value.request;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.paused,
      request: request,
      completed: true,
      position: const Duration(seconds: 10),
      duration: const Duration(seconds: 10),
    );
  }

  @override
  Future<void> pause() async {
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.paused,
      request: _playback.value.request,
      duration: const Duration(seconds: 10),
    );
  }

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {
    _playback.value = const AudioPlaybackState.idle();
  }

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
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState(
        status: AudioDownloadStatus.downloaded,
        sizeBytes: 2048,
      ),
    };
  }
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pump(const Duration(milliseconds: 200));
  await tester.tap(find.text(text).first);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('تكرار المقطع: لا انتقال قبل اكتمال الآية ثم آية آية',
      (tester) async {
    final _LessonGateway gateway = _LessonGateway();
    await pumpScreen(
      tester,
      TeacherSheet(
        teacher: kTeachers.first,
        audioGateway: gateway,
        repository: TeacherFakeRepository(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await _tapText(tester, 'مقطع من آية إلى آية');
    expect(find.textContaining('المقطع من الآية 1 إلى الآية 5'), findsWidgets);
    await _tapText(tester, '1 مرات');
    await _tapText(tester, 'شغّل وردد مع الشيخ');
    // آية واحدة فقط بدأت، ولا انتقال بلا اكتمال فعلي.
    expect(gateway.played.map((r) => r.ayahNumber), <int>[1]);
    await tester.pump(const Duration(seconds: 2));
    expect(gateway.played, hasLength(1));

    for (int ayah = 1; ayah <= 5; ayah++) {
      gateway.completeCurrent();
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(
      gateway.played.map((r) => r.ayahNumber),
      <int>[1, 2, 3, 4, 5],
    );
    // اكتمل المقطع مرة واحدة فوقف عند آخره بلا إعادة.
    await tester.pump(const Duration(milliseconds: 500));
    expect(gateway.played, hasLength(5));
    expect(find.textContaining('التكرار 1 من 1'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('يستعيد الموضع والهدف والتقدم المحفوظة للشيخ', (tester) async {
    final String id = kTeachers[1].id;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'teacher_lesson_v1_${id}_surah': 112,
      'teacher_lesson_v1_${id}_ayah': 3,
      'teacher_lesson_v1_${id}_repeat': 5,
      'teacher_lesson_v1_${id}_speed': 'بطيئة',
      'teacher_lesson_v1_${id}_mastered': <String>['112:3', '112:1'],
      'teacher_lesson_v1_${id}_goal': 10,
      'teacher_lesson_v1_${id}_goal_done': 2,
      'teacher_lesson_v1_${id}_goal_date':
          '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}',
    });
    mockHamishAudioChannels();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: TeacherSheet(
              teacher: kTeachers[1],
              audioGateway: _LessonGateway(),
              repository: TeacherFakeRepository(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('سورة الإخلاص، الآية 3 من 4'), findsWidgets);
    expect(find.textContaining('التكرار 0 من 5'), findsWidgets);
    expect(find.textContaining('أتقنت 2 آية'), findsWidgets);
    expect(find.textContaining('هدف اليوم 2 من 10'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('هدف اليوم يتقدم بالإتقان ويحفظ، وانتقال سريع برقم الآية',
      (tester) async {
    final _LessonGateway gateway = _LessonGateway();
    await pumpScreen(
      tester,
      TeacherSheet(
        teacher: kTeachers.first,
        audioGateway: gateway,
        repository: TeacherFakeRepository(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('هدف اليوم 0 من 5'), findsWidgets);

    await _tapText(tester, 'أتقنت هذه الآية؟ علّمها');
    expect(find.textContaining('هدف اليوم 1 من 5'), findsWidgets);
    expect(find.textContaining('أتقنت 1 آية'), findsWidgets);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getStringList(
        'teacher_lesson_v1_${kTeachers.first.id}_mastered',
      ),
      contains('1:1'),
    );

    await tester.ensureVisible(
      find.widgetWithText(TextField, 'انتقال سريع لآية برقمها'),
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'انتقال سريع لآية برقمها'),
      '5',
    );
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('الآية 5 من 7'), findsWidgets);
    expect(
      prefs.getInt('teacher_lesson_v1_${kTeachers.first.id}_ayah'),
      5,
    );

    // رقم خارج السورة رسالة عربية صادقة بلا انتقال.
    await tester.enterText(
      find.widgetWithText(TextField, 'انتقال سريع لآية برقمها'),
      '99',
    );
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('اكتب رقم آية بين 1 و7'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('نسخ الآية للمشاركة بنسبتها وترخيصها', (tester) async {
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform,
            (MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await pumpScreen(
      tester,
      TeacherSheet(
        teacher: kTeachers[2],
        audioGateway: _LessonGateway(),
        repository: TeacherFakeRepository(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('مشاركة الآية صورة'), findsOneWidget);
    await _tapText(tester, 'نسخ الآية بنسبتها');
    expect(copied, isNotNull);
    expect(copied, contains('عبد الحليم حسين'));
    expect(copied, contains('CC BY-NC-ND 4.0'));
    expect(copied, contains('مشروع تلاوات سودانية آية بآية'));
    expect(find.textContaining('نسخت الآية بنسبتها'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
