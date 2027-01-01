/// اختبارات تحقق إصلاحات حازم من تجربة جهازه (BUILD_STATUS.md،
/// 2026-12-28) — مريم الوصول.
///
/// النطاق المكلَّف به هنا هو المجموعات المذكورة في التكليف:
/// 1 تعلّم التلاوة آيات وشيوخ، 2 لا جمل تقنية في الأذونات،
/// 4 رقعة كاملة، 5 أيقونات كبيرة، 6 مصحف يفتح بمميزاته،
/// 7 قراء دائريون ولوح أسفل، 8 Slide يتحرك، 9 أذكار وسبحة،
/// 10 إعدادات سريعة وعن المطور أخيراً، 14 ودجت داوم.
///
/// هذه الاختبارات تقيس المطلوب بعد الإصلاح، لا تصف الحال قبله:
/// ما لم يُصلح بعد يبقى أحمر عمداً، وما يعمل أصلاً يبقى حارساً
/// أخضر حتى لا يكسره الإصلاح. لا يعدّل هذا الملف كود التطبيق.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_screen.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_painter.dart';
import 'package:hamish_almushaf/features/home/hero_slide.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_sheet.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';
import 'package:hamish_almushaf/features/settings/permissions_platform.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';
import 'package:hamish_almushaf/features/settings/widgets/permissions_section.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';

import 'helpers/hamish_harness.dart';
import 'helpers/teacher_fake_repository.dart';
import 'mushaf/fake_repositories.dart';

// ---------------------------------------------------------------------------
// وهميات على عقود التطبيق الحالية
// ---------------------------------------------------------------------------

final class _FakeAudioGateway implements ReciterAudioGateway {
  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloads =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );

  final List<AudioTrackRequest> played = <AudioTrackRequest>[];
  final List<AudioTrackRequest> downloaded = <AudioTrackRequest>[];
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
    _downloads.value = <String, AudioDownloadState>{
      ..._downloads.value,
      request.key: const AudioDownloadState(
        status: AudioDownloadStatus.downloaded,
      ),
    };
  }
}

/// مستودع معلّم يفشل أول قراءة سور فقط، كما يحدث عند تعثر أول
/// تجهيز على الجهاز؛ المطلوب أن يتعافى اللوح وحده بلا ضغط إعادة.
final class _FlakyTeacherRepository implements QuranRepository {
  final TeacherFakeRepository _inner = TeacherFakeRepository();
  int _failuresLeft = 1;

  @override
  Future<List<Surah>> surahs() async {
    if (_failuresLeft > 0) {
      _failuresLeft--;
      throw StateError('first load failed');
    }
    return _inner.surahs();
  }

  @override
  Future<Surah> surah(int surahId) => _inner.surah(surahId);

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) => _inner.ayahsInSurah(surahId);

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) =>
      _inner.ayahsInDivision(kind, index);

  @override
  Future<Ayah> ayahById(int ayahId) => _inner.ayahById(ayahId);

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) =>
      _inner.ayahByRef(surahId, ayahNo);

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) =>
      _inner.ayahsRange(fromId, toId);

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) =>
      _inner.divisionStarts(kind);

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) =>
      _inner.search(query, limit: limit);

  @override
  Future<Map<String, String>> meta() => _inner.meta();

  @override
  Future<void> close() => _inner.close();
}

final class _FakePermissionsGateway implements PermissionsGateway {
  _FakePermissionsGateway(this._statuses);

  final Map<AppPermission, PermissionStatus> _statuses;
  final List<AppPermission> opened = <AppPermission>[];
  int statusReads = 0;

  @override
  Future<Map<AppPermission, PermissionStatus>> statuses() async {
    statusReads++;
    return _statuses;
  }

  @override
  Future<bool> openSettings(AppPermission permission) async {
    opened.add(permission);
    return true;
  }
}

Map<AppPermission, PermissionStatus> _allPermissionStatuses() {
  return const <AppPermission, PermissionStatus>{
    AppPermission.notifications: PermissionStatus.granted(),
    AppPermission.exactAlarms: PermissionStatus.denied(),
    // تفصيل تقني ترسله المنصة: المطلوب ألا يصل إلى عين المستخدم.
    AppPermission.publicStorage: PermissionStatus(
      PermissionState.notRequired,
      detailAr: 'الكتابة عبر مكتبة الوسائط MediaStore من Android 10',
    ),
    AppPermission.orientationSensor: PermissionStatus.granted(
      detailAr: 'حساس اتجاه متاح عبر API المنصة',
    ),
    AppPermission.focusUsageAccess: PermissionStatus.granted(),
    AppPermission.focusOverlay: PermissionStatus.denied(),
    AppPermission.focusDoNotDisturb: PermissionStatus.denied(),
    AppPermission.focusNotifications: PermissionStatus.granted(),
    AppPermission.focusExactAlarms: PermissionStatus.denied(),
    AppPermission.focusBoot: PermissionStatus.granted(),
  };
}

String _adhkarFixtureJson() {
  final List<Map<String, Object>> adhkar = <Map<String, Object>>[];
  var id = 1;
  for (final AdhkarCategory category in AdhkarCategory.values) {
    for (final String suffix in <String>['الأول', 'الثاني']) {
      adhkar.add(<String, Object>{
        'id': id++,
        'category': category.jsonValue,
        'text': 'ذكر ${category.nameAr} $suffix',
        'repeat': 3,
        'source': 'حصن المسلم',
        'grade': '—',
      });
    }
  }
  return jsonEncode(<String, Object>{'adhkar': adhkar});
}

AdhkarRepository _adhkarRepository() =>
    AdhkarRepository(loader: (_) async => _adhkarFixtureJson());

// ---------------------------------------------------------------------------
// مساعدات قياس
// ---------------------------------------------------------------------------

/// كل نصوص Text المبنية حالياً، ومنها ما هو أسفل التمرير.
List<String> _allTexts(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((Text t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .map((String s) => s.trim())
      .where((String s) => s.isNotEmpty)
      .toList();
}

Future<void> _tapText(
  WidgetTester tester,
  String text, {
  bool last = false,
}) async {
  final Finder finder = find.text(text);
  expect(finder, findsWidgets, reason: 'النص «$text» غير موجود للضغط');
  final Finder target = last ? finder.last : finder.first;
  await tester.ensureVisible(target);
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 350));
}

Future<void> _tapFinder(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets, reason: 'العنصر المطلوب للضغط غير موجود');
  await tester.ensureVisible(finder.first);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 350));
}

/// هل يحيط بالعنصر قصّ دائري فعلي (ClipOval أو نصف قطر نصف العرض
/// فأكثر أو زخرفة دائرية)؟ الصورة المستطيلة بزوايا خفيفة لا تنجح.
bool _hasCircularClip(WidgetTester tester, Finder finder) {
  final Size size = tester.getSize(finder.first);
  final double half = math.min(size.width, size.height) / 2 - 1;
  var circular = false;
  tester.element(finder.first).visitAncestorElements((Element ancestor) {
    final Widget widget = ancestor.widget;
    if (widget is ClipOval) {
      circular = true;
    } else if (widget is ClipRRect) {
      final BorderRadius radius =
          widget.borderRadius.resolve(TextDirection.rtl);
      if (radius.topLeft.x >= half &&
          radius.topRight.x >= half &&
          radius.bottomLeft.x >= half &&
          radius.bottomRight.x >= half) {
        circular = true;
      }
    } else if (widget is Container && widget.decoration is BoxDecoration) {
      final BoxDecoration decoration = widget.decoration! as BoxDecoration;
      if (decoration.shape == BoxShape.circle) {
        circular = true;
      }
      final BorderRadius? radius =
          decoration.borderRadius?.resolve(TextDirection.rtl);
      if (radius != null &&
          radius.topLeft.x >= half &&
          radius.bottomRight.x >= half) {
        circular = true;
      }
    } else if (widget is DecoratedBox && widget.decoration is BoxDecoration) {
      final BoxDecoration decoration = widget.decoration as BoxDecoration;
      if (decoration.shape == BoxShape.circle) {
        circular = true;
      }
    }
    return !circular;
  });
  return circular;
}

/// أكبر موضع عمودي لنص مطابق تماماً، لقياس ترتيب الأقسام.
double _maxTextTop(WidgetTester tester, String text) {
  final Finder finder = find.text(text);
  expect(finder, findsWidgets, reason: 'النص «$text» غير موجود للقياس');
  return finder
      .evaluate()
      .map((Element e) => tester.getTopLeft(find.byWidget(e.widget)).dy)
      .reduce(math.max);
}

List<double> _hamishIconSizes(WidgetTester tester, {Finder? within}) {
  final Finder finder = within == null
      ? find.byType(HamishIconView)
      : find.descendant(of: within, matching: find.byType(HamishIconView));
  return tester
      .widgetList<HamishIconView>(finder)
      .map((HamishIconView icon) => icon.size)
      .toList();
}

void main() {
  // =========================================================================
  group('إصلاح 1 — تعلّم التلاوة: شيوخ وآيات تعمل', () {
    testWidgets('شريحة تعلّم التلاوة تظهر المشايخ الثلاثة فقط بأزرارهم',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        RecitersScreen(
          audioGateway: _FakeAudioGateway(),
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _tapText(tester, 'تعلّم التلاوة');

      for (final String sheikh in kTeacherSheikhs) {
        expect(
          await scrollToText(tester, sheikh),
          isTrue,
          reason: 'الشيخ «$sheikh» لا يظهر في تعلّم التلاوة',
        );
      }
      expect(find.bySemanticsLabel(RegExp('تعلّم معه:')), findsNWidgets(3),
          reason: 'لكل شيخ من الثلاثة دائرة تعلّم واحدة واضحة');
      expectNoLayoutException(tester, 'مشايخ تعلّم التلاوة');
    });

    testWidgets('اختيار شيخ يفتح لوحاً من الأسفل بآياته ويشغّل الآية',
        (WidgetTester tester) async {
      final _FakeAudioGateway gateway = _FakeAudioGateway();
      await pumpScreen(
        tester,
        RecitersScreen(
          audioGateway: gateway,
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _tapText(tester, 'تعلّم التلاوة');
      await _tapFinder(tester, find.byType(ReciterCard));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(TeacherSheet), findsOneWidget,
          reason: 'ضغط الشيخ لم يفتح لوح تعلّم التلاوة');
      final Rect sheet = tester.getRect(find.byType(TeacherSheet));
      expect(sheet.bottom, greaterThanOrEqualTo(844 - 2),
          reason: 'لوح المعلّم ليس ملتصقاً بأسفل الشاشة: $sheet');
      expect(find.textContaining('114 سورة'), findsWidgets);
      expect(find.text('اختر السورة وآية البداية'), findsWidgets);
      expect(
        find.textContaining('بِسْمِ', findRichText: true),
        findsWidgets,
        reason: 'آية البداية لا تظهر في لوح المعلّم',
      );

      await _tapText(tester, 'شغّل وردد مع الشيخ');
      expect(gateway.played, hasLength(1),
          reason: 'زر تشغيل الآية لم يطلب صوتاً من البوابة');
      expect(gateway.played.single.reciterName, kTeacherSheikhs.first);
      expect(gateway.played.single.surahNumber, 1);
      expect(gateway.played.single.ayahNumber, 1);
      expect(gateway.played.single.audioUrl, isNotNull,
          reason: 'طلب آية الشيخ بلا رابط صوت يعمل');
      expectNoLayoutException(tester, 'لوح المعلّم');
    });

    test('كل شيخ من الثلاثة له طلب آية أولى وأخيرة برابط صوت', () {
      expect(kTeachers, hasLength(3));
      for (final Reciter teacher in kTeachers) {
        final AudioTrackRequest first =
            AudioTrackRequest.forTeacherAyah(teacher, 1, 1);
        final AudioTrackRequest last =
            AudioTrackRequest.forTeacherAyah(teacher, 114, 6);
        expect(first.audioUrl, isNotNull, reason: teacher.name);
        expect(last.audioUrl, isNotNull, reason: teacher.name);
        expect(first.ayahNumber, 1, reason: teacher.name);
        expect(last.surahNumber, 114, reason: teacher.name);
        expect(last.ayahNumber, 6, reason: teacher.name);
      }
    });

    testWidgets('اختيار سورة وآية والتالي والسابق والإخفاء والإتقان تعمل',
        (WidgetTester tester) async {
      final TeacherFakeRepository repository = TeacherFakeRepository();
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: _FakeAudioGateway(),
          repository: repository,
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      await tester.enterText(
        find.widgetWithText(TextField, 'بحث في المصحف'),
        'الإخلاص',
      );
      await tester.pump(const Duration(milliseconds: 500));
      tester.testTextInput.hide();
      await tester.pump(const Duration(milliseconds: 300));
      await _tapText(tester, '112 الإخلاص');
      expect(repository.ayahsInSurahCalls, contains(112));
      await _tapText(tester, 'آية 3');
      expect(find.textContaining('الآية 3 من 4'), findsWidgets);

      // لوح المعلّم أطول الآن بمميزاته؛ يمرر لأعلى الدرس
      // كما يفعل الطالب قبل أزرار السابق والتالي.
      await tester.scrollUntilVisible(
        find.text('التالي'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 500));
      await _tapText(tester, 'التالي');
      expect(find.textContaining('الآية 4 من 4'), findsWidgets);
      await _tapText(tester, 'السابق');
      expect(find.textContaining('الآية 3 من 4'), findsWidgets);

      await _tapText(tester, 'إخفاء الآية');
      expect(find.text('اكشف الآية'), findsOneWidget);
      await _tapText(tester, 'اكشف الآية');

      await _tapFinder(
        tester,
        find.textContaining('أتقنت هذه الآية'),
      );
      expect(find.textContaining('أتقنت 1 آية'), findsWidgets,
          reason: 'تعليم الإتقان لم ينعكس في تقدم الدرس');
      expectNoLayoutException(tester, 'أدوات درس التلاوة');
    });

    testWidgets('تعثر أول تحميل للآيات يتعافى وحده بلا ضغط إعادة',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: _FakeAudioGateway(),
          repository: _FlakyTeacherRepository(),
        ),
      );
      final bool recovered = await pumpUntil(
        tester,
        () =>
            find.textContaining('114 سورة').evaluate().isNotEmpty &&
            find
                .textContaining('بِسْمِ', findRichText: true)
                .evaluate()
                .isNotEmpty,
        timeout: const Duration(seconds: 3),
        step: const Duration(milliseconds: 100),
      );
      expect(recovered, isTrue,
          reason: 'لوح المعلّم وقف عند أول تعثر ولم تظهر الآيات وحده؛ '
              'النصوص: ${_allTexts(tester)}');
    });
  });

  // =========================================================================
  group('إصلاح 2 — الأذونات بكلام بسيط فقط', () {
    Future<void> pumpPermissions(WidgetTester tester) async {
      await pumpScreen(
        tester,
        SingleChildScrollView(
          child: PermissionsSection(
            gateway: _FakePermissionsGateway(_allPermissionStatuses()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('لا مصطلحات تقنية ولا تفاصيل منصة ظاهرة', (tester) async {
      await pumpPermissions(tester);
      final String joined = _allTexts(tester).join('\n');
      const List<String> technical = <String>[
        'Music/',
        'MediaStore',
        'Android',
        'SDK',
        'API',
        'مكتبة الوسائط',
        'حساس الاتجاه',
        'حساس اتجاه',
        'إلزامي للحظر',
        'الوصول إلى الاستعمال',
        'قناة المنصة',
        'من هذا البناء',
        'حالة كل إذن كما هي فعلاً',
        'فتح هذا القسم لا يطلب إذناً',
      ];
      final List<String> found =
          technical.where((String term) => joined.contains(term)).toList();
      expect(found, isEmpty,
          reason: 'جمل تقنية ما زالت ظاهرة في الأذونات: $found');
    });

    testWidgets('كل شرح إذن جملة قصيرة بسيطة لا فقرة تقنية', (tester) async {
      await pumpPermissions(tester);
      final List<String> longTexts =
          _allTexts(tester).where((String text) => text.length > 90).toList();
      expect(longTexts, isEmpty,
          reason: 'شروح أطول من 90 حرفاً في الأذونات: $longTexts');
    });

    testWidgets('الحالة والزر البسيطان باقيان لكل إذن', (tester) async {
      final _FakePermissionsGateway gateway =
          _FakePermissionsGateway(_allPermissionStatuses());
      await pumpScreen(
        tester,
        SingleChildScrollView(child: PermissionsSection(gateway: gateway)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(gateway.statusReads, 1,
          reason: 'فتح الأذونات يجب أن يفحص الحالة مرة بلا طلب إذن');
      expect(gateway.opened, isEmpty);
      expect(find.textContaining('ممنوح'), findsWidgets);
      expect(find.textContaining('غير ممنوح'), findsWidgets);
      final int settingsButtons = _allTexts(tester)
          .where((String text) => text.contains('الإعدادات'))
          .length;
      expect(settingsButtons, greaterThanOrEqualTo(5),
          reason: 'أزرار فتح إعدادات كل إذن ناقصة: $settingsButtons');
      expect(find.byType(Switch), findsNothing,
          reason: 'لا مفاتيح تبديل وهمية للأذونات');
    });
  });

  // =========================================================================
  group('إصلاح 4 — اسم «هامش المصحف» بالرقعة كاملاً', () {
    Future<void> expectRuqaaComplete(
      WidgetTester tester,
      String place, {
      required double width,
    }) async {
      final Finder name = find.text('هامش المصحف');
      expect(name, findsWidgets, reason: 'الاسم غائب في $place');
      final Text text = tester.widget<Text>(name.first);
      final Rect rect = tester.getRect(name.first);
      expect(text.style?.fontFamily, 'ArefRuqaa',
          reason: 'الاسم ليس بالرقعة في $place');
      expect(text.style?.height, greaterThanOrEqualTo(1.75),
          reason: 'ارتفاع سطر الرقعة يضغط النقاط والذيول في $place: '
              '${text.style?.height}');
      expect(text.strutStyle?.forceStrutHeight, isTrue,
          reason: 'لا strut قسري يحفظ سطر الرقعة في $place');
      expect(text.overflow, isNot(TextOverflow.ellipsis),
          reason: 'الاسم معرّض للحذف بنقاط في $place');
      expect(rect.left, greaterThanOrEqualTo(0),
          reason: 'الاسم مقصوص من الطرف في $place: $rect');
      expect(rect.right, lessThanOrEqualTo(width),
          reason: 'الاسم خارج الشاشة في $place: $rect');
      expectNoLayoutException(tester, 'رقعة $place');
    }

    testWidgets('الإنترو واليوم وعن التطبيق وLoading عند 280 وخط 200%',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        IntroScreen(full: true, onFinished: () {}),
        size: const Size(280, 720),
        textScale: 2,
        disableAnimations: true,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await expectRuqaaComplete(tester, 'الإنترو', width: 280);

      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
        size: const Size(280, 720),
        textScale: 2,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await expectRuqaaComplete(tester, 'هيدر اليوم', width: 280);

      await pumpScreen(
        tester,
        const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: AboutCard(),
        ),
        size: const Size(280, 720),
        textScale: 2,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await expectRuqaaComplete(tester, 'عن التطبيق', width: 280);

      await pumpScreen(
        tester,
        const PageLoading(pageName: 'المصحف'),
        size: const Size(280, 720),
        textScale: 2,
      );
      await tester.pump(const Duration(milliseconds: 200));
      await expectRuqaaComplete(tester, 'Loading', width: 280);
    });

    testWidgets('معاينة الودجت تحمل الاسم بالرقعة الآمنة نفسها',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        const SingleChildScrollView(child: WidgetsSection()),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final List<Text> names =
          tester.widgetList<Text>(find.text('هامش المصحف')).toList();
      expect(names, isNotEmpty, reason: 'اسم التطبيق غائب من معاينة الودجت');
      for (final Text name in names) {
        expect(name.style?.fontFamily, 'ArefRuqaa');
        expect(name.style?.height, greaterThanOrEqualTo(1.75),
            reason: 'رقعة معاينة الودجت بلا ارتفاع سطر آمن');
        expect(name.strutStyle?.forceStrutHeight, isTrue,
            reason: 'رقعة معاينة الودجت بلا strut قسري');
        expect(name.maxLines, 1, reason: 'اسم الودجت قد يلتف ويتقطع');
        expect(name.softWrap, isFalse);
        expect(name.overflow, isNot(TextOverflow.ellipsis));
      }
    });

    test('تخطيطات الودجت الأصلية: رقعة وحشوة خط وبلا حذف', () {
      final Directory layouts = Directory('android/app/src/main/res/layout');
      final List<File> widgetLayouts = layouts
          .listSync()
          .whereType<File>()
          .where((File f) =>
              f.uri.pathSegments.last.startsWith('widget_') &&
              f.path.endsWith('.xml'))
          .toList();
      // عشرة ودجتات بثلاثة مقاسات بثلاث عائلات خط
      // (plex أساساً وamiri وruqaa نسختين) = 90 تخطيطاً
      // كاملاً، والاحتياطية المستقلة widget_fallback.xml
      // تخطيط أخير بسيط عمداً (LinearLayout وTextView فقط
      // بلا خط ولا رسم) فلا يظهر Can't load أبداً،
      // وتستثنى من شروط الرقعة والأيقونة وتؤكد وحدها.
      // الخمسة الكلاسيكية (45) تحمل اسم التطبيق بالرقعة؛
      // الخمسة ثابتة التصميم من صور حازم (45: داكنة
      // وبطاقة مسجد ودائرية زجاجية وتاريخ وذكر) بلا اسم
      // تطبيق عمداً، وتؤكد وحدها بمعرّفي البطل والثانوي.
      expect(widgetLayouts, hasLength(152),
          reason: '150 تخطيطاً كاملاً واحتياطية مستقلة واحدة');
      bool dedicated(File f) =>
          <String>[
            'widget_prayer_card_',
            'widget_prayer_glass_',
            'widget_date_',
            'widget_dhikr_',
          ].any(f.path.contains) ||
          RegExp('widget_prayer_(small|medium|large)').hasMatch(f.path);
      final List<File> fullLayouts = widgetLayouts
          .where((File f) =>
              !f.path.endsWith('widget_fallback.xml') &&
              !f.path.endsWith('widget_bitmap.xml') &&
              !f.path.contains('widget_preview_') &&
              !dedicated(f))
          .toList();
      expect(fullLayouts, hasLength(75));
      final List<File> dedicatedLayouts =
          widgetLayouts.where(dedicated).toList();
      expect(dedicatedLayouts, hasLength(75));
      for (final File file in dedicatedLayouts) {
        final String xml = file.readAsStringSync();
        expect(xml, contains('@+id/widget_primary'), reason: file.path);
        expect(xml, contains('@+id/widget_secondary'), reason: file.path);
      }
      expect(
        widgetLayouts.any((File f) => f.path.endsWith('widget_fallback.xml')),
        isTrue,
        reason: 'الاحتياطية المستقلة غائبة',
      );
      final List<String> broken = <String>[];
      for (final File file in fullLayouts) {
        final String xml = file.readAsStringSync();
        final int nameAt = xml.indexOf('@+id/widget_app_name');
        if (nameAt < 0) {
          broken.add('${file.path}: بلا اسم تطبيق');
          continue;
        }
        final int end = xml.indexOf('/>', nameAt);
        final String block = xml.substring(nameAt, end < 0 ? xml.length : end);
        if (!block.contains('fontFamily') ||
            !block.toLowerCase().contains('ruqaa')) {
          broken.add('${file.path}: الاسم ليس بخط رقعة أصلي');
        }
        if (block.contains('android:ellipsize="end"')) {
          broken.add('${file.path}: الاسم يحذف بنقاط عند الضيق');
        }
        if (!block.contains('includeFontPadding="true"') &&
            !block.contains('lineSpacingMultiplier')) {
          broken.add('${file.path}: لا حشوة/تباعد يحمي نقاط الرقعة وذيولها');
        }
      }
      expect(broken, isEmpty, reason: broken.join('\n'));
    });
  });

  // =========================================================================
  group('إصلاح 5 — أيقونات كبيرة واضحة', () {
    testWidgets('أبواب الأسفل: العادي 30 فأكثر والمفتوح 40 فأكثر',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        Align(
          alignment: Alignment.bottomCenter,
          child: BottomDoors(selectedIndex: 0, onSelect: (_) {}),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      final List<double> sizes = _hamishIconSizes(
        tester,
        within: find.byType(BottomDoors),
      );
      expect(sizes, hasLength(5), reason: 'أيقونات الأبواب الخمسة: $sizes');
      final double biggest = sizes.reduce(math.max);
      final double smallest = sizes.reduce(math.min);
      expect(smallest, greaterThanOrEqualTo(30),
          reason: 'أيقونة باب عادية صغيرة: $sizes');
      expect(biggest, greaterThanOrEqualTo(40),
          reason: 'أيقونة الباب المفتوح ليست كبيرة بما يكفي: $sizes');
      expect(biggest, greaterThanOrEqualTo(smallest * 1.25),
          reason: 'المفتوح لا يكبر بوضوح عن بقية الأبواب: $sizes');
    });

    testWidgets('أيقونة إعدادات اليوم 32 فأكثر', (WidgetTester tester) async {
      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final Finder settings = find.byWidgetPredicate(
        (Widget w) => w is HamishIconView && w.icon == HamishIcon.settings,
      );
      expect(settings, findsWidgets);
      final double size = tester.widget<HamishIconView>(settings.first).size;
      expect(size, greaterThanOrEqualTo(32),
          reason: 'أيقونة الإعدادات صغيرة: $size');
    });

    testWidgets('عنصر القارئ دائرة واسم فقط بلا أيقونات',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        SingleChildScrollView(
          child: ReciterCard(
            reciter: kSudaneseReciters.first,
            favorite: false,
            actionLabel: 'افتح صفحته',
            onOpen: () {},
            onToggleFavorite: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final List<double> sizes = _hamishIconSizes(
        tester,
        within: find.byType(ReciterCard),
      );
      expect(sizes, isEmpty, reason: 'أيقونات زائدة في عنصر القارئ: $sizes');
      expect(find.text(kSudaneseReciters.first.name), findsOneWidget);
    });

    test('أيقونات الودجت الأصلية 34dp فأكثر', () {
      final Directory layouts = Directory('android/app/src/main/res/layout');
      final List<File> widgetLayouts = layouts
          .listSync()
          .whereType<File>()
          .where((File f) =>
              f.uri.pathSegments.last.startsWith('widget_') &&
              f.path.endsWith('.xml'))
          .toList();
      final RegExp iconBlock = RegExp(
        r'<ImageView[^>]*android:layout_width="(\d+)dp"[^>]*'
        r'android:layout_height="(\d+)dp"',
        dotAll: true,
      );
      final List<String> small = <String>[];
      // الاحتياطية المستقلة بلا أيقونة عمداً: أبسط ما يدعمه
      // RemoteViews فلا تنكسر أبداً، وشروط الأيقونة للكاملة.
      // بطاقتا 0.3.3 المخصصتان بلا أيقونة مقاسة عمداً:
      // المسجد صورة تملأ البطاقة match_parent، والزجاجي
      // نص شفاف وحده؛ تؤكدان في اختبار RemoteViews.
      for (final File file in widgetLayouts.where((File f) =>
          !f.path.endsWith('widget_fallback.xml') &&
          !f.path.endsWith('widget_bitmap.xml') &&
          !f.path.contains('widget_preview_') &&
          !f.path.contains('widget_prayer_card_') &&
          !f.path.contains('widget_prayer_glass_') &&
          !f.path.contains('widget_date_') &&
          !f.path.contains('widget_dhikr_') &&
          !RegExp('widget_prayer_(small|medium|large)').hasMatch(f.path))) {
        final String xml = file.readAsStringSync();
        // الأيقونة الرئيسة هي أكبر ImageView مقاسة؛ النجوم
        // الزخرفية 13dp والفواصل 1dp تسبقها في التخطيط وليست
        // أيقونة الودجت المقصودة بشرط الوضوح.
        final List<RegExpMatch> matches = iconBlock.allMatches(xml).toList();
        if (matches.isEmpty) {
          small.add('${file.path}: بلا أيقونة مقاسة');
          continue;
        }
        int width = 0;
        int height = 0;
        for (final RegExpMatch match in matches) {
          final int w = int.parse(match.group(1)!);
          final int h = int.parse(match.group(2)!);
          if (w > width && h > height) {
            width = w;
            height = h;
          }
        }
        if (width < 34 || height < 34) {
          small.add('${file.path}: ${width}x$height dp');
        }
      }
      expect(small, isEmpty,
          reason: 'أيقونات ودجت صغيرة:\n${small.join('\n')}');
    });
  });

  // =========================================================================
  group('إصلاح 6 — المصحف يفتح بمميزاته', () {
    Future<void> pumpMushaf(
      WidgetTester tester, {
      FakeQuranRepository? repository,
      FakeUserRepository? userRepository,
      Size size = const Size(390, 844),
      double textScale = 1,
    }) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: repository ?? FakeQuranRepository(),
          userRepository: userRepository ?? FakeUserRepository(),
        ),
        size: size,
        textScale: textScale,
      );
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('يفتح على الآيات وأدواتها مكتوبة كلها', (tester) async {
      await pumpMushaf(tester);
      expect(find.textContaining('سورة الفاتحة'), findsWidgets);
      expect(
        find.textContaining('إِيَّاكَ نَعْبُدُ', findRichText: true),
        findsWidgets,
        reason: 'نص الآية لا يظهر عند فتح المصحف',
      );
      for (final String tool in <String>[
        'الآية السابقة',
        'الآية التالية',
        'تفسير',
        'كلمة كلمة',
        'علامة',
        'مشاركة',
        'فهرس السور والبحث',
      ]) {
        expect(find.text(tool), findsWidgets,
            reason: 'أداة المصحف «$tool» غائبة');
      }
      expect(find.textContaining('تعذر فتح المصحف'), findsNothing);
      expectNoLayoutException(tester, 'فتح المصحف');
    });

    testWidgets('الفهرس والبحث يفتحان السورة والآية المطلوبة', (tester) async {
      await pumpMushaf(tester);
      await _tapText(tester, 'فهرس السور والبحث');
      await _tapText(tester, 'بحث في الآيات');
      await tester.enterText(find.byType(TextField), 'اياك نعبد');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('سورة الفاتحة، الآية 5'), findsWidgets,
          reason: 'بحث الآيات لم يعيد موضع الآية');
      await _tapFinder(
        tester,
        find.textContaining('سورة الفاتحة، الآية 5'),
      );
      expect(find.textContaining('الآية المختارة: 5'), findsWidgets);

      await _tapText(tester, 'فهرس السور والبحث');
      await _tapText(tester, 'فهرس السور');
      await _tapText(tester, 'الإخلاص');
      expect(find.textContaining('قُلْ هُوَ', findRichText: true), findsWidgets,
          reason: 'اختيار سورة من الفهرس لم يفتح آياتها');
    });

    testWidgets('علامة وكلمة كلمة وتفسير ومشاركة والتالية تعمل',
        (tester) async {
      final FakeUserRepository user = FakeUserRepository();
      await pumpMushaf(tester, userRepository: user);

      await _tapText(tester, 'علامة');
      expect(user.bookmarkedIds, isNotEmpty,
          reason: 'العلامة لم تحفظ عند الآية');
      expect(find.text('العلامة محفوظة'), findsWidgets);

      await _tapText(tester, 'كلمة كلمة');
      await tester.pumpAndSettle();
      expect(find.textContaining('كلمة كلمة'), findsWidgets,
          reason: 'لوح كلمة كلمة لم يظهر من الأسفل');
      await _tapText(tester, 'إغلاق');
      await tester.pumpAndSettle();

      await _tapText(tester, 'الآية التالية');
      expect(find.textContaining('الآية المختارة: 2'), findsWidgets,
          reason: 'زر الآية التالية لم يتحرك');

      await _tapText(tester, 'تفسير');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('تفسير الآية'), findsWidgets,
          reason: 'لوح التفسير لم يفتح من الأسفل');
      await _tapText(tester, 'إغلاق');
      await tester.pump(const Duration(milliseconds: 500));

      await _tapText(tester, 'مشاركة');
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('مشاركة الآية صورة'), findsWidgets,
          reason: 'مشاركة الآية لا تعرض خيار الصورة');
      expect(find.text('انسخ الآية نصاً'), findsWidgets);
      await _tapText(tester, 'إغلاق');
    });

    testWidgets('تعثر أول تحميل للمصحف يتعافى وحده بلا ضغط إعادة',
        (tester) async {
      await pumpMushaf(
        tester,
        repository: FakeQuranRepository(failSurahsTimes: 1),
      );
      final bool recovered = await pumpUntil(
        tester,
        () => find
            .textContaining('إِيَّاكَ نَعْبُدُ', findRichText: true)
            .evaluate()
            .isNotEmpty,
        timeout: const Duration(seconds: 3),
        step: const Duration(milliseconds: 100),
      );
      expect(recovered, isTrue,
          reason: 'المصحف وقف عند أول تعثر ولم يفتح وحده؛ '
              'النصوص: ${_allTexts(tester)}');
    });

    testWidgets('عند 280 وخط 200% يفتح بلا فيض وأدواته تصل', (tester) async {
      await pumpMushaf(
        tester,
        size: const Size(280, 720),
        textScale: 2,
      );
      expect(find.textContaining('سورة الفاتحة'), findsWidgets);
      expectNoLayoutException(tester, 'المصحف الضيق بخط مكبر');
      await tester.ensureVisible(find.text('مشاركة'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('مشاركة'), findsWidgets);
      expectNoLayoutException(tester, 'أدوات المصحف الضيق');
    });
  });

  // =========================================================================
  group('إصلاح 7 — قراء دائريون صغار ولوح أسفل بصورة كبيرة', () {
    testWidgets('صورة القارئ في البطاقة دائرية صغيرة مربعة', (tester) async {
      await pumpScreen(
        tester,
        SingleChildScrollView(
          child: ReciterCard(
            reciter: kSudaneseReciters.first,
            favorite: false,
            actionLabel: 'افتح صفحته',
            onOpen: () {},
            onToggleFavorite: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final Finder portrait = find.descendant(
        of: find.byType(ReciterCard),
        matching: find.byType(DrawnPortrait),
      );
      expect(portrait, findsWidgets, reason: 'لا صورة قارئ في البطاقة');
      final Size size = tester.getSize(portrait.first);
      expect((size.width - size.height).abs(), lessThanOrEqualTo(2),
          reason: 'صورة البطاقة ليست مربعة للدائرة: $size');
      expect(size.width, inInclusiveRange(56, 112),
          reason: 'صورة البطاقة ليست صغيرة دائرية: $size');
      expect(_hasCircularClip(tester, portrait), isTrue,
          reason: 'صورة البطاقة ليست مقصوصة دائرة فعلاً: $size');
    });

    testWidgets('ضغط القارئ يفتح لوحاً من الأسفل بدائرة كبيرة', (tester) async {
      final _FakeAudioGateway gateway = _FakeAudioGateway();
      await pumpScreen(
        tester,
        RecitersScreen(
          audioGateway: gateway,
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await _tapFinder(tester, find.byType(ReciterCard));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(ReciterSheet), findsOneWidget,
          reason: 'ضغط القارئ لم يفتح لوحه');
      final Rect sheet = tester.getRect(find.byType(ReciterSheet));
      expect(sheet.bottom, greaterThanOrEqualTo(844 - 2),
          reason: 'لوح القارئ ليس من الأسفل: $sheet');
      final Finder portrait = find.descendant(
        of: find.byType(ReciterSheet),
        matching: find.byType(DrawnPortrait),
      );
      expect(portrait, findsWidgets);
      final Size portraitSize = tester.getSize(portrait.first);
      expect(portraitSize.height, inInclusiveRange(150, 175),
          reason: 'دائرة لوح القارئ ليست كبيرة: $portraitSize');
      expect((portraitSize.width - portraitSize.height).abs(),
          lessThanOrEqualTo(2),
          reason: 'صورة لوح القارئ ليست دائرة: $portraitSize داخل $sheet');
      expectNoLayoutException(tester, 'لوح القارئ');
    });

    testWidgets('صورة شيخ تعلّم التلاوة في لوحه دائرية واضحة', (tester) async {
      await pumpScreen(
        tester,
        TeacherSheet(
          teacher: kTeachers.first,
          audioGateway: _FakeAudioGateway(),
          repository: TeacherFakeRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      final Finder portrait = find.descendant(
        of: find.byType(TeacherSheet),
        matching: find.byType(DrawnPortrait),
      );
      expect(portrait, findsWidgets);
      final Size size = tester.getSize(portrait.first);
      expect((size.width - size.height).abs(), lessThanOrEqualTo(2),
          reason: 'صورة الشيخ ليست مربعة للدائرة: $size');
      expect(size.width, greaterThanOrEqualTo(80),
          reason: 'صورة الشيخ صغيرة: $size');
      expect(_hasCircularClip(tester, portrait), isTrue,
          reason: 'صورة الشيخ ليست دائرية فعلاً: $size');
    });

    testWidgets('لوح القارئ يشغّل سورة وينزّلها من البوابة', (tester) async {
      final _FakeAudioGateway gateway = _FakeAudioGateway();
      final Reciter reciter = kGeneralReciters.first;
      await pumpScreen(
        tester,
        ReciterSheet(reciter: reciter, audioGateway: gateway),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(reciter.name), findsWidgets);
      await _tapFinder(tester, find.text('شغّل'));
      expect(gateway.played, hasLength(1),
          reason: 'ضغط سورة في لوح القارئ لم يشغّلها');
      expect(gateway.played.single.surahNumber, 1);
      await _tapFinder(tester, find.text('نزّل'));
      expect(gateway.downloaded, hasLength(1),
          reason: 'زر تنزيل السورة لم يطلب التنزيل');
      expect(gateway.downloaded.single.surahNumber, 1);
    });
  });

  // =========================================================================
  group('إصلاح 8 — Slide يتحرك تلقائياً بتلاشٍ', () {
    String heroName(WidgetTester tester) {
      final List<String> names = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(HeroSlide),
              matching: find.byType(Text),
            ),
          )
          .map((Text t) => t.data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      expect(names, isNotEmpty, reason: 'لا اسم شيخ في Slide');
      return names.first;
    }

    testWidgets('يتبدل الشيخ وحده بتلاشٍ متداخل 1150ms',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        HeroSlide(reciters: todayReciters, onOpenReciters: () {}),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final String first = heroName(tester);

      var sawCrossfade = false;
      var changed = false;
      for (var i = 0; i < 100 && !changed; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final List<String> names = tester
            .widgetList<Text>(
              find.descendant(
                of: find.byType(HeroSlide),
                matching: find.byType(Text),
              ),
            )
            .map((Text t) => t.data ?? '')
            .where((String s) => s.trim().isNotEmpty)
            .toList();
        if (names.toSet().length > 1) {
          sawCrossfade = true;
        }
        changed = names.any((String name) => name != first);
      }
      expect(changed, isTrue,
          reason: 'Slide متوقف: بقي «$first» خمس ثوانٍ كاملة');
      expect(sawCrossfade, isTrue,
          reason: 'تبدل Slide قفزاً بلا تلاشٍ متداخل بين شيخين');
      // التلاشي صار أبطأ (1150ms): الاسم القديم يبقى أولاً
      // حتى يكتمل الذوبان، فنتقدم بما يكفي لاكتماله فعلاً
      // ثم يجب أن يبقى الشيخ الجديد وحده.
      await tester.pump(const Duration(milliseconds: 1400));
      expect(heroName(tester), isNot(first));
    });

    testWidgets('في Slide صورة واسم وضباب فقط بلا أيقونات أو جمل',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        HeroSlide(reciters: todayReciters, onOpenReciters: () {}),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final Finder hero = find.byType(HeroSlide);
      expect(
        find.descendant(of: hero, matching: find.byType(HamishIconView)),
        findsNothing,
        reason: 'أيقونة داخل Slide وهي ممنوعة في التصميم المعتمد',
      );
      expect(
        find.descendant(of: hero, matching: find.byType(Icon)),
        findsNothing,
      );
      final List<String> texts = tester
          .widgetList<Text>(
            find.descendant(of: hero, matching: find.byType(Text)),
          )
          .map((Text t) => t.data ?? '')
          .where((String s) => s.trim().isNotEmpty)
          .toList();
      expect(texts, hasLength(1), reason: 'في Slide نص غير اسم الشيخ: $texts');
      expect(todayReciters.map((TodayReciter r) => r.name),
          contains(texts.single));
      // الضباب الأبيض تدرجات بيضاء فوق الصورة وتحت الاسم.
      final bool hasWhiteMist = tester
          .widgetList<DecoratedBox>(
        find.descendant(of: hero, matching: find.byType(DecoratedBox)),
      )
          .any((DecoratedBox box) {
        final Decoration decoration = box.decoration;
        if (decoration is! BoxDecoration) {
          return false;
        }
        final Gradient? gradient = decoration.gradient;
        return gradient != null &&
            gradient.colors.any(
              (Color color) => color.r > 0.95 && color.g > 0.95,
            );
      });
      expect(hasWhiteMist, isTrue, reason: 'ضباب Slide الأبيض غائب');
    });

    testWidgets('السحب يبدّل الشيخ ثم يستأنف التلقائي', (tester) async {
      await pumpScreen(
        tester,
        HeroSlide(reciters: todayReciters, onOpenReciters: () {}),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final String first = heroName(tester);
      await tester.timedDrag(
        find.byType(HeroSlide),
        const Offset(-300, 0),
        const Duration(milliseconds: 300),
      );
      // تلاشي 1150ms كاملاً قبل قراءة الاسم المستقر.
      await tester.pump(const Duration(milliseconds: 1400));
      final String afterDrag = heroName(tester);
      expect(afterDrag, isNot(first), reason: 'سحب Slide لم يبدّل الشيخ');

      final bool resumed = await pumpUntil(
        tester,
        () => heroName(tester) != afterDrag,
        timeout: const Duration(seconds: 6),
        step: const Duration(milliseconds: 100),
      );
      expect(resumed, isTrue,
          reason: 'Slide لم يستأنف حركته التلقائية بعد السحب');
      await tester.pump(const Duration(seconds: 1));
    });
  });

  // =========================================================================
  group('إصلاح 9 — أذكار بتصميم القراء وسبحة أسلس بعدة طرق', () {
    Future<void> pumpAdhkar(WidgetTester tester) async {
      await pumpScreen(
        tester,
        AdhkarScreen(repository: _adhkarRepository()),
      );
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('بطاقات الأذكار بمدالية دائرية كبيرة كصور القراء',
        (WidgetTester tester) async {
      await pumpAdhkar(tester);
      expect(find.text('اختر مجموعة أو ابحث عن ذكر'), findsWidgets);
      // مداليات دائرية: حاويات دائرية 56 فأكثر تحمل أيقونة كبيرة.
      var medallions = 0;
      for (final Element element in find.byType(Container).evaluate()) {
        final Container container = element.widget as Container;
        final Decoration? decoration = container.decoration;
        if (decoration is! BoxDecoration ||
            decoration.shape != BoxShape.circle) {
          continue;
        }
        final Size size = tester.getSize(find.byWidget(element.widget));
        if (size.width < 56 || size.height < 56) {
          continue;
        }
        // عيّنات ألوان السبحة دوائر أيضاً؛ مدالية الذكر تحمل
        // أيقونة إسلامية كبيرة داخلها، فلا تحسب العيّنة نجاحاً.
        var hasLargeIcon = false;
        void visit(Element child) {
          if (child.widget is HamishIconView &&
              (child.widget as HamishIconView).size >= 32) {
            hasLargeIcon = true;
          }
          child.visitChildElements(visit);
        }

        element.visitChildElements(visit);
        if (hasLargeIcon) {
          medallions++;
        }
      }
      expect(medallions, greaterThanOrEqualTo(3),
          reason: 'الأذكار بلا مداليات دائرية كبيرة كتصميم القراء الجديد: '
              '$medallions');
      final List<double> iconSizes = _hamishIconSizes(tester);
      expect(iconSizes.where((double s) => s >= 32).length,
          greaterThanOrEqualTo(3),
          reason: 'أيقونات الأذكار الكبيرة ناقصة: $iconSizes');
    });

    testWidgets('ضغط مجموعة ثم ذكرها يفتح لوحاً من الأسفل بذكره كبيراً',
        (WidgetTester tester) async {
      await pumpAdhkar(tester);
      // الأذكار مخفية في الصفحة: لا ذكر ظاهراً قبل اختيار
      // مجموعته، والمجموعات وحدها دوائر كالقراء.
      expect(find.bySemanticsLabel(RegExp('افتح الذكر كبيراً')), findsNothing);
      await _tapFinder(
        tester,
        find.bySemanticsLabel(RegExp('افتح فئة أذكار الصباح من الأسفل')),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'ضغط دائرة المجموعة لم يفتح لوحها من الأسفل');
      final Finder dhikrText =
          find.bySemanticsLabel(RegExp('افتح الذكر كبيراً'));
      expect(dhikrText, findsWidgets);
      await tester.ensureVisible(dhikrText.first);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(dhikrText.first);
      // إطارات صغيرة حتى يخرج لوح المجموعة ويستقر لوح الذكر وحده.
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final Finder sheet = find.byType(BottomSheet);
      expect(sheet, findsWidgets,
          reason: 'ضغط بطاقة الذكر لم يفتح لوحاً من الأسفل كالقراء');
      final Rect rect = tester.getRect(sheet.first);
      expect(rect.bottom, greaterThanOrEqualTo(844 - 2),
          reason: 'لوح الذكر ليس من الأسفل: $rect');
      final List<Text> sheetTexts = tester
          .widgetList<Text>(
            find.descendant(of: sheet.first, matching: find.byType(Text)),
          )
          .toList();
      final double biggestFont = sheetTexts
          .map((Text t) => t.style?.fontSize ?? 0)
          .fold<double>(0, math.max);
      expect(biggestFont, greaterThanOrEqualTo(28),
          reason: 'ذكر اللوح السفلي ليس كبيراً: $biggestFont');
    });

    testWidgets('الفئات والعدّ والتراجع وإرسال الذكر للسبحة تعمل',
        (WidgetTester tester) async {
      await pumpAdhkar(tester);
      // التصميم الجديد كالقراء: ضغط دائرة المجموعة يصعد لوحها
      // من الأسفل فيه أذكارها وعدّاد لكل ذكر وتقدمها.
      await _tapFinder(
        tester,
        find.bySemanticsLabel(
          RegExp('افتح فئة أذكار المساء من الأسفل'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'ضغط دائرة الفئة لم يفتح لوحها من الأسفل');
      expect(find.textContaining('تقدم أذكار المساء'), findsWidgets,
          reason: 'تبديل فئة الأذكار لم يعرض أذكارها');

      // ضغط رأس ذكر هدفه ٣ داخل لوح المجموعة يصعد لوح الذكر
      // بعدّاده كاملاً.
      final Finder dhikrCircle = find.descendant(
        of: find.byType(BottomSheet).first,
        matching: find.bySemanticsLabel(RegExp('عددك ٠ من ٣')),
      );
      expect(dhikrCircle, findsWidgets,
          reason: 'لا ذكر بهدف ٣ في لوح أذكار المساء');
      // آخرها لا أولها: أول ذكر بهدف ٣ هو ذكر السبحة الحالي
      // فزرّه «في السبحة الآن» لا «إلى السبحة».
      await _tapFinder(tester, dhikrCircle.last);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'ضغط دائرة الذكر لم يفتح لوحه من الأسفل');

      final Finder countButtons = find.descendant(
        of: find.byType(BottomSheet).last,
        matching: find.text('عدّ مرة'),
      );
      expect(countButtons, findsWidgets);
      await _tapFinder(tester, countButtons);
      expect(find.textContaining('عددك ١ من ٣'), findsWidgets,
          reason: 'عدّ الذكر في لوحه لم يتحدث');
      await _tapFinder(tester, find.text('تراجع مرة'));
      expect(find.textContaining('عددك ٠ من ٣'), findsWidgets,
          reason: 'تراجع عدّ الذكر لم يعمل');

      await _tapFinder(tester, find.text('إلى السبحة'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(TasbihCounter), findsOneWidget);
      expect(find.text('عدّ مرة'), findsWidgets,
          reason: 'السبحة لا تعرض زر عدّها المكتوب بعد الإرسال إليها');
      expectNoLayoutException(tester, 'أذكار وسبحة');
    });

    testWidgets('السبحة تعدّ بالنقر والزر والسحب ولوحة المفاتيح',
        (WidgetTester tester) async {
      var count = -1;
      await pumpScreen(
        tester,
        SingleChildScrollView(
          child: TasbihCounter(
            dhikrText: 'سبحان الله وبحمده',
            initialTarget: 33,
            onCountChanged: (int value) => count = value,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      await _tapText(tester, 'عدّ مرة');
      expect(count, 1, reason: 'زر العدّ المكتوب لا يعدّ');

      // تسمية المسرح الجديدة بوضعيتها: «سبحة متدلّية — المس
      // للعدّ أو اسحب بأي اتجاه واقذفها لتدويرها…».
      final Finder stage = find.bySemanticsLabel(
        RegExp('سبحة .+ — المس للعدّ'),
      );
      expect(stage, findsWidgets, reason: 'مسرح السبحة بلا تسمية وصول');
      await tester.ensureVisible(stage.first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(stage.first);
      await tester.pump(const Duration(milliseconds: 400));
      expect(count, 2, reason: 'نقر السبحة نفسها لا يعدّ');

      final int beforeDrag = count;
      await tester.drag(stage.first, const Offset(220, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(count, greaterThan(beforeDrag),
          reason: 'سحب السبحة لا يديرها ويعدّ خرزها');

      final int beforeKeys = count;
      await tester.tap(stage.first);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(const Duration(milliseconds: 400));
      expect(count, greaterThan(beforeKeys),
          reason: 'لوحة المفاتيح لا تعدّ في السبحة');
    });

    testWidgets('دوران السبحة سلس: خطوات وسيطة كثيرة بلا قفزة',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        const SingleChildScrollView(
          child: TasbihCounter(
            dhikrText: 'سبحان الله وبحمده',
            initialTarget: 33,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      double painterOffset() {
        final List<CustomPaint> paints = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .where((CustomPaint p) => p.painter is TasbihPainter)
            .toList();
        expect(paints, isNotEmpty, reason: 'رسّام السبحة غائب');
        return (paints.first.painter! as TasbihPainter).offset;
      }

      final double start = painterOffset();
      await _tapText(tester, 'عدّ مرة');
      final List<double> offsets = <double>[start];
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        offsets.add(painterOffset());
      }
      const double step = TasbihPainter.stepAngle;
      final double end = offsets.last;
      expect((end - start).abs(), closeTo(step, step * 0.05),
          reason: 'السبحة لم تدر خرزة كاملة: $start إلى $end');
      final int intermediate = offsets
          .where((double o) =>
              (o - start).abs() > step * 0.03 && (o - end).abs() > step * 0.03)
          .length;
      expect(intermediate, greaterThanOrEqualTo(6),
          reason: 'دوران السبحة قفزة لا انسياب: $offsets');
      var biggestJump = 0.0;
      for (var i = 1; i < offsets.length; i++) {
        biggestJump =
            math.max(biggestJump, (offsets[i] - offsets[i - 1]).abs());
      }
      expect(biggestJump, lessThanOrEqualTo(step * 0.4),
          reason: 'قفزة دوران خشنة في السبحة: $biggestJump من خطوة $step');
      // أهداف وألوان مكتوبة تبقى عدة طرق ظاهرة لا إيماءة خفية وحدها.
      for (final String label in <String>[
        'الهدف ٣٣ مرة',
        'الهدف ١٠٠ مرة',
        'حر بلا حد',
        'أخضر مسجدي',
        'ذهبي مطفي',
        'عاجي',
      ]) {
        expect(find.text(label), findsWidgets,
            reason: 'خيار السبحة «$label» غائب');
      }
    });
  });

  // =========================================================================
  group('إصلاح 10 — إعدادات سريعة وعن المطور أخيراً', () {
    Future<void> pumpSettings(WidgetTester tester) async {
      await pumpScreen(
        tester,
        SettingsScreen(
          onBack: () {},
          permissionsGateway: _FakePermissionsGateway(_allPermissionStatuses()),
        ),
      );
    }

    testWidgets('تظهر فوراً وفهرسها يقفز لقسمه خلال 600ms', (tester) async {
      await pumpSettings(tester);
      // أول إطار: العنوان والفهرس قابلان للاستعمال بلا انتظار.
      expect(find.text('الإعدادات'), findsWidgets);
      expect(find.text('فهرس أقسام الإعدادات'), findsWidgets);
      expect(find.text('الودجتات'), findsWidgets);

      await tester.tap(find.text('الودجتات').first);
      var elapsed = Duration.zero;
      var arrived = false;
      while (elapsed <= const Duration(milliseconds: 600)) {
        await tester.pump(const Duration(milliseconds: 50));
        elapsed += const Duration(milliseconds: 50);
        final Finder title = find.text('الودجتات على شاشتك');
        if (title.evaluate().isNotEmpty) {
          final double dy = tester.getTopLeft(title.first).dy;
          if (dy >= -20 && dy < 844) {
            arrived = true;
            break;
          }
        }
      }
      expect(arrived, isTrue,
          reason: 'قفزة فهرس الإعدادات إلى الودجتات بطيئة أو لا تصل');
      expectNoLayoutException(tester, 'قفزة إعدادات سريعة');
    });

    testWidgets('عن المطور بعد كل الأقسام وقبل زر الرجوع فقط', (tester) async {
      await pumpSettings(tester);
      await tester.pump(const Duration(milliseconds: 400));
      // البنية الحالية: زر الفهرس «عن التطبيق والمصادر
      // والحقوق» يقفز لقسمه المطوي «عن التطبيق والمطور»
      // آخر الأقسام ويفتحه، وداخله عن التطبيق ثم المصادر
      // والحقوق ثم «عن المطور» أخيراً قبل زر الرجوع.
      final Finder indexButton = find.text('عن التطبيق والمصادر والحقوق');
      expect(indexButton, findsOneWidget,
          reason: 'زر فهرس «عن التطبيق والمصادر والحقوق» غائب');
      await tester.ensureVisible(indexButton);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(indexButton);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('عن التطبيق والمطور'), findsOneWidget,
          reason: 'قسم «عن التطبيق والمطور» المطوي غائب');
      expect(find.text('المصادر والحقوق والتفاصيل'), findsOneWidget,
          reason: 'مدخل صفحة المصادر والحقوق داخل القسم غائب');
      final double developer = _maxTextTop(tester, 'عن المطور');
      for (final String section in <String>[
        'تنزيل السور',
        'الأذونات',
        'الإشعارات',
        'الودجتات على شاشتك',
        'الأجهزة والمزامنة',
        'التركيز وحجب التطبيقات',
        'المظهر ولون التطبيق',
        'عن التطبيق والمطور',
        'عن التطبيق',
        'المصادر والحقوق',
        'المصادر والحقوق والتفاصيل',
      ]) {
        expect(developer, greaterThan(_maxTextTop(tester, section)),
            reason: '«عن المطور» ليس أخيراً: قبله قسم «$section» بعده');
      }
      expect(developer, lessThan(_maxTextTop(tester, 'حازم بابكر')),
          reason: 'بطاقة المطور ليست تحت عنوان «عن المطور»');
      expect(_maxTextTop(tester, 'حازم بابكر'),
          lessThan(_maxTextTop(tester, 'رجوع إلى اليوم')),
          reason: 'عن المطور يجب أن يسبق زر الرجوع الختامي وحده');
    });

    testWidgets('كل أقسام الإعدادات موجودة بأسمائها المكتوبة', (tester) async {
      await pumpSettings(tester);
      await tester.pump(const Duration(milliseconds: 400));
      // كل الأقسام مطوية بنفس الطريقة: قسم عن التطبيق يفتح
      // من زر فهرسه «عن التطبيق والمصادر والحقوق» فيظهر
      // «عن المطور» داخله أخيراً.
      final Finder indexButton = find.text('عن التطبيق والمصادر والحقوق');
      expect(indexButton, findsOneWidget,
          reason: 'زر فهرس «عن التطبيق والمصادر والحقوق» غائب');
      await tester.ensureVisible(indexButton);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(indexButton);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      final List<String> texts = _allTexts(tester);
      for (final String section in <String>[
        'عن التطبيق والمصادر والحقوق',
        'عن التطبيق والمطور',
        'عن التطبيق',
        'المصادر والحقوق',
        'المصادر والحقوق والتفاصيل',
        'الأذونات',
        'الإشعارات',
        'الودجتات',
        'التركيز',
        'عن المطور',
      ]) {
        expect(texts.any((String t) => t.contains(section)), isTrue,
            reason: 'قسم الإعدادات «$section» غائب');
      }
      expectNoLayoutException(tester, 'أقسام الإعدادات');
    });
  });

  // =========================================================================
  group('إصلاح 14 — ودجت مثل داوم', () {
    Future<void> pumpWidgets(WidgetTester tester) async {
      await pumpScreen(
        tester,
        const SingleChildScrollView(child: WidgetsSection()),
      );
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('أحد عشر ودجتاً بمقاسات داوم الثلاثة وباب كل واحد مكتوب',
        (WidgetTester tester) async {
      await pumpWidgets(tester);
      for (final String name in <String>[
        'مواقيت الصلاة',
        'الصلاة القادمة: بطاقة مسجد',
        'المسجد النبوي: الصلاة القادمة',
        'اليوم والصلاة: دائرية زجاجية',
        'التاريخ واليوم',
        'ورد وحضور',
        'ذكر اليوم',
        'تلاوة سريعة',
        'آية اليوم',
        'قبلة وموعد',
        'رمضان: الإفطار والإمساك',
      ]) {
        expect(find.text(name), findsWidgets,
            reason: 'الودجت «$name» غائب من قسم الودجتات');
      }
      for (final String size in <String>['٢×٢', '٤×٢', '٤×٤']) {
        expect(find.text(size), findsNWidgets(11),
            reason: 'مقاس داوم «$size» ليس لكل ودجت من الأحد عشر');
      }
      final List<String> texts = _allTexts(tester);
      expect(
        texts.where((String t) => t.startsWith('يفتح')).length,
        greaterThanOrEqualTo(11),
        reason: 'باب فتح كل ودجت عند لمسه غير مكتوب',
      );
    });

    testWidgets('معاينة كل مقاس بنسبته الحقيقية 2x2 و4x2 و4x4',
        (WidgetTester tester) async {
      await pumpWidgets(tester);
      // البنية الحالية: معاينة البطاقة نفسها زر تعديل
      // الودجت في نفسه، وضغطها يفتح لوح التعديل من الأسفل
      // بمعاينة حية بدلالتها الكاملة.
      final Finder previewButton = find.bySemanticsLabel(
        RegExp('عدّل مظهر ودجت مواقيت الصلاة'),
      );
      expect(previewButton, findsOneWidget,
          reason: 'زر تعديل معاينة ودجت المواقيت غائب');
      final Finder preview = find.descendant(
        of: previewButton,
        matching: find.byType(AspectRatio),
      );
      expect(preview, findsOneWidget, reason: 'معاينة ودجت المواقيت غائبة');

      Future<Size> selectSize(String label) async {
        await _tapFinder(
          tester,
          find.bySemanticsLabel(
            RegExp('مقاس $label لودجت مواقيت الصلاة'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.bySemanticsLabel(
            RegExp('مقاس $label لودجت مواقيت الصلاة، مختار'),
          ),
          findsOneWidget,
          reason: 'مقاس $label لم يوسم مختاراً لودجت المواقيت',
        );
        return tester.getSize(preview.first);
      }

      final Size small = await selectSize('٢×٢');
      expect(small.width / small.height, inInclusiveRange(0.85, 1.18),
          reason: 'معاينة ٢×٢ ليست مربعة تقريباً: $small');
      final Size medium = await selectSize('٤×٢');
      expect(medium.width / medium.height, greaterThanOrEqualTo(1.7),
          reason: 'معاينة ٤×٢ ليست عريضة بضعف ارتفاعها: $medium');
      final Size large = await selectSize('٤×٤');
      expect(large.width / large.height, inInclusiveRange(0.85, 1.18),
          reason: 'معاينة ٤×٤ ليست مربعة تقريباً: $large');
      expect(large.height, greaterThan(small.height * 1.35),
          reason: 'معاينة ٤×٤ ليست أكبر بوضوح من ٢×٢: $large مقابل $small');

      // ضغط المعاينة يفتح تعديل الودجت نفسه من الأسفل:
      // معاينته الحية بمقاسها المختار وتصاميمه ومنها
      // المسجد النبوي.
      await _tapFinder(tester, previewButton);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(BottomSheet), findsWidgets,
          reason: 'ضغط معاينة الودجت لم يفتح لوح تعديله من الأسفل');
      expect(find.text('تعديل ودجت مواقيت الصلاة'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp('معاينة ودجت مواقيت الصلاة بمقاس ٤×٤'),
        ),
        findsOneWidget,
        reason: 'المعاينة الحية في لوح التعديل بلا دلالة مقاسها',
      );
      expect(
        find.bySemanticsLabel(RegExp('تصميم المسجد النبوي')),
        findsWidgets,
        reason: 'تصميم المسجد النبوي غائب من لوح تعديل الودجت',
      );
    });

    testWidgets('زر إضافة مباشر وكلام بسيط بلا صدق حدود تقني',
        (WidgetTester tester) async {
      await pumpWidgets(tester);
      final List<String> texts = _allTexts(tester);
      expect(
        texts.any((String t) => t.startsWith('أضف') && t.contains('شاشت')),
        isTrue,
        reason: 'لا زر إضافة ودجت مباشر؛ الموجود شرح خطوات فقط: '
            '${texts.where((String t) => t.contains('أضيف') || t.contains('إضافة')).toList()}',
      );
      final String joined = texts.join('\n');
      for (final String technical in <String>[
        'صدق حدود أندرويد',
        'مشغّل هاتفك',
        'شاشة القفل',
        'عدّ ثوانٍ حيّ',
      ]) {
        expect(joined.contains(technical), isFalse,
            reason: 'كلام تقني ظاهر في قسم الودجتات: «$technical»');
      }
    });

    testWidgets('محتوى المعاينة يكبر مع المقاس لا يبقى نفسه', (tester) async {
      await pumpWidgets(tester);
      await _tapFinder(tester, find.text('٢×٢'));
      expect(find.textContaining('في هذا المقاس'), findsWidgets);
      final String smallContent = _allTexts(tester)
          .firstWhere((String t) => t.startsWith('في هذا المقاس'));
      await _tapFinder(tester, find.text('٤×٤'));
      final String largeContent = _allTexts(tester)
          .firstWhere((String t) => t.startsWith('في هذا المقاس'));
      expect(largeContent, isNot(smallContent),
          reason: 'محتوى الودجت لا يتغير بين ٢×٢ و٤×٤');
    });

    test('مقدمو الودجت الأصليون: أحد عشر قابلاً للتحجيم بمعاينة ومقاس هدف', () {
      final Directory xmlDir = Directory('android/app/src/main/res/xml');
      final List<File> infos = xmlDir
          .listSync()
          .whereType<File>()
          .where((File f) =>
              f.uri.pathSegments.last.startsWith('widget_') &&
              f.path.endsWith('_info.xml'))
          .toList();
      expect(infos, hasLength(11), reason: 'مقدمو الودجت الأحد عشر ناقصون');
      // الحادي عشر هو المسجد النبوي باسمه ووصفه المكتوبين.
      expect(
        infos.map((File f) => f.uri.pathSegments.last),
        contains('widget_nabawi_info.xml'),
        reason: 'مقدم ودجت المسجد النبوي غائب',
      );
      final String widgetStrings =
          File('android/app/src/main/res/values/widget_strings.xml')
              .readAsStringSync();
      expect(widgetStrings, contains('المسجد النبوي: الصلاة القادمة'),
          reason: 'اسم ودجت المسجد النبوي غير مكتوب');
      for (final File file in infos) {
        final String xml = file.readAsStringSync();
        expect(xml, contains('android:resizeMode="horizontal|vertical"'),
            reason: '${file.path}: الودجت لا يتحجم بين مقاسات داوم');
        expect(xml, contains('android:previewLayout='),
            reason: '${file.path}: بلا معاينة في منتقي الودجتات');
        expect(xml, contains('android:initialLayout='),
            reason: '${file.path}: بلا تخطيط ابتدائي');
        expect(xml, contains('android:targetCellWidth='),
            reason: '${file.path}: بلا عرض خلية هدف');
        expect(xml, contains('android:targetCellHeight='),
            reason: '${file.path}: بلا ارتفاع خلية هدف');
        expect(xml, contains('android:minWidth='),
            reason: '${file.path}: بلا حد أدنى للعرض');
        expect(xml, contains('android:minHeight='),
            reason: '${file.path}: بلا حد أدنى للارتفاع');
      }
      final String manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(
        RegExp(r'android\.appwidget\.action\.APPWIDGET_UPDATE')
            .allMatches(manifest)
            .length,
        11,
        reason: 'مستقبلات الودجت الأحد عشر غير مسجلة في المانيفست',
      );
      expect(manifest, contains('@string/widget_nabawi_name'),
          reason: 'ودجت المسجد النبوي غير مسجل باسمه في المانيفست');
    });
  });
}
