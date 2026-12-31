/// أدوات اختبار مشتركة لـ«هامش المصحف» — مريم الوصول (QA وراحة كل الأعمار).
///
/// الافتراضات الموثقة (الشاشات كانت قيد البناء بالتوازي عند كتابة الاختبارات):
/// 1. مسارات ملفات الشاشات على النمط المتعارف عليه داخل مجلدات العقد:
///    features/intro/intro_screen.dart، features/home/today_screen.dart،
///    features/shell/hamish_shell.dart، features/reciters/reciters_screen.dart،
///    features/settings/settings_screen.dart.
///    إن اختلف اسم ملف عند الدمج، تُعدَّل الاستيرادات فقط؛ منطق الاختبارات
///    مبني على بنّائي العقد في BUILD_STATUS.md ونصوص عربية مستقرة.
/// 2. الإنترو ينتهي تلقائياً (بلا زر تخطي) خلال 12 ثانية على الأكثر،
///    وLoading الصفحة ينتهي خلال 4 ثوانٍ على الأكثر.
/// 3. هيدر Slide في «اليوم» منطقة قابلة للضغط في النصف العلوي من الشاشة
///    وتعرض اسم الشيخ كنص بارز؛ زر الإعدادات أيقونة HamishIcon.settings
///    في الأعلى، وزر الرجوع في الإعدادات أيقونة chevron أو نص «رجوع».
/// 4. خيار «تعلّم التلاوة» في شاشة القراء يكشف المشايخ الثلاثة بأسمائهم
///    الكاملة (قد يحتاج تمريراً، والاختبار يمرّر بحثاً عنهم).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/audio/download_service.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أسماء المشايخ الثلاثة في «القرآن المعلم» كما اعتمدت في العقد.
const List<String> kTeacherSheikhs = <String>[
  'محمد عثمان حاج علي',
  'أحمد محمد طاهر',
  'عبد الحليم حسين',
];

/// أبواب التنقل الخمسة الثابتة.
const List<String> kDoors = <String>[
  'اليوم',
  'المصحف',
  'القراء',
  'الأذكار',
  'المواقيت',
];

/// محاكاة قناتي أحداث المشغل والتنزيل كما الأصلي على
/// الجهاز: قناة المشغل ترسل حالتها فور قبول الاستماع،
/// فتقف إعادة الاستماع الدورية ولا مؤقت معلقاً بعد
/// الاختبار. حدث التنزيل بمعرف مجهول تتجاهله الخدمة.
void mockHamishAudioChannels() {
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockStreamHandler(
    const EventChannel('app.hamishalmushaf.quran/audio_events'),
    MockStreamHandler.inline(
      onListen: (Object? arguments, MockStreamHandlerEventSink sink) {
        sink.success(<String, Object?>{
          'type': 'state',
          'status': 'idle',
          'positionMs': 0,
          'durationMs': 0,
        });
      },
    ),
  );
  messenger.setMockStreamHandler(
    const EventChannel('app.hamishalmushaf.quran/download_events'),
    MockStreamHandler.inline(
      onListen: (Object? arguments, MockStreamHandlerEventSink sink) {
        sink.success(<String, Object?>{
          'downloadId': '',
          'fileName': '',
          'receivedBytes': 0,
          'totalBytes': 0,
          'status': 'downloading',
        });
      },
    ),
  );
}

/// يضبط حجم سطح الاختبار ونسبة البكسل وتكبير الخط، ثم يبني الشاشة
/// داخل MaterialApp عربي RTL كما يعمل التطبيق فعلياً.
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool disableAnimations = false,
}) async {
  // قيم وهمية حتى لا تعلق قراءة حالة الإنترو على قناة نظام غائبة.
  SharedPreferences.setMockInitialValues(<String, Object>{});
  mockHamishAudioChannels();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // المشغل الواحد ينشأ مع شاشات القراء والمصحف ويعيش بمؤقتات
  // إعادة استماع قناته؛ يصفّر بعد كل اختبار فلا مؤقت معلقاً.
  addTearDown(AudioPlayerService.resetForTesting);
  addTearDown(DownloadService.resetForTesting);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          // الشاشات تعيش داخل Scaffold الهيكل في التطبيق الفعلي؛
          // بدونه تنقصها Material التي تحتاجها InkWell وSwitch.
          child: Scaffold(body: screen),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// يقدّم الزمن الوهمي بخطوات صغيرة حتى يتحقق الشرط أو تنفد المهلة.
/// لا نستعمل pumpAndSettle لأن Slide التلقائي والتحريك المستمر
/// قد لا يستقران أبداً، وهذا مقصود في التصميم.
Future<bool> pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 12),
  Duration step = const Duration(milliseconds: 100),
}) async {
  var elapsed = Duration.zero;
  while (elapsed <= timeout) {
    if (condition()) return true;
    await tester.pump(step);
    elapsed += step;
  }
  return condition();
}

/// يقدّم الزمن حتى تنتهي شاشة Loading الأساسية (مهلة 4 ثوانٍ).
Future<void> settleLoading(WidgetTester tester) async {
  await pumpUntil(
    tester,
    () => !isLoadingVisible(tester),
    timeout: const Duration(seconds: 4),
    step: const Duration(milliseconds: 50),
  );
  // إطار أخير لاكتمال انتقال الدخول.
  await tester.pump(const Duration(milliseconds: 350));
}

/// هل يظهر مؤشر Loading الآن؟ يقبل المؤشرات القياسية وأي ودجت
/// يحمل اسمه Loading/Shimmer/Skeleton ونص اسم التطبيق أثناء الانتقال.
bool isLoadingVisible(WidgetTester tester) {
  if (find.byType(CircularProgressIndicator).evaluate().isNotEmpty) {
    return true;
  }
  if (find.byType(LinearProgressIndicator).evaluate().isNotEmpty) {
    return true;
  }
  final loadingWidget = find.byWidgetPredicate((widget) {
    final name = widget.runtimeType.toString();
    return name.contains('Loading') ||
        name.contains('Shimmer') ||
        name.contains('Skeleton');
  });
  if (loadingWidget.evaluate().isNotEmpty) return true;
  return false;
}

/// كل النصوص المرئية حالياً في الشجرة.
List<String> visibleTexts(WidgetTester tester) {
  return tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .where((s) => s.trim().isNotEmpty)
      .toList();
}

/// هل يوجد نص مرئي فعلاً يحوي [needle]؟
///
/// واعٍ بـIndexedStack وOffstage وVisibility وحدود الشاشة:
/// نص في صفحة مخفية داخل الهيكل لا يحسب مرئياً، وإلا نجحت
/// اختبارات التنقل كذباً قبل أن يتبدل الباب أصلاً.
bool hasText(WidgetTester tester, String needle) {
  final viewSize = tester.view.physicalSize;
  for (final element in find.textContaining(needle).evaluate()) {
    if (!_isActuallyVisible(element)) continue;
    final center = tester.getCenter(find.byWidget(element.widget));
    if (center.dx < 0 ||
        center.dy < 0 ||
        center.dx > viewSize.width ||
        center.dy > viewSize.height) {
      continue;
    }
    return true;
  }
  return false;
}

bool _isActuallyVisible(Element element) {
  var visible = true;
  Element? childOnPath = element;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Offstage && widget.offstage) visible = false;
    if (widget is Visibility && !widget.visible) visible = false;
    if (widget is IndexedStack && childOnPath != null) {
      final index = widget.children.indexWhere(
        (c) => identical(c, childOnPath!.widget),
      );
      if (index >= 0 && index != (widget.index ?? 0)) visible = false;
    }
    childOnPath = ancestor;
    return visible;
  });
  return visible;
}

/// يضغط أدنى ظهور لنص (باب سفلي) لا أول ظهور (قد يكون عنوان شاشة).
Future<void> tapBottomLabel(WidgetTester tester, String label) async {
  final finder = find.text(label);
  expect(finder, findsWidgets, reason: 'الباب «$label» غير موجود');
  Element? bottomMost;
  var maxDy = -1.0;
  for (final element in finder.evaluate()) {
    final dy = tester.getCenter(find.byWidget(element.widget)).dy;
    if (dy > maxDy) {
      maxDy = dy;
      bottomMost = element;
    }
  }
  await tester.tap(find.byWidget(bottomMost!.widget));
  await tester.pump();
}

/// يمرّر أول قائمة قابلة للتمرير بحثاً عن نص حتى يظهر أو تنفد المحاولات.
Future<bool> scrollToText(
  WidgetTester tester,
  String needle, {
  int maxDrags = 12,
}) async {
  for (var i = 0; i < maxDrags; i++) {
    if (hasText(tester, needle)) return true;
    final scrollable = find.byType(Scrollable);
    if (scrollable.evaluate().isEmpty) return hasText(tester, needle);
    await tester.drag(scrollable.first, const Offset(0, -320));
    await tester.pump(const Duration(milliseconds: 250));
  }
  return hasText(tester, needle);
}

/// يؤكد غياب أي استثناء تخطيط (Overflow وغيره) بعد البناء.
void expectNoLayoutException(WidgetTester tester, String context) {
  final exception = tester.takeException();
  expect(
    exception,
    isNull,
    reason: 'استثناء تخطيط في $context: $exception',
  );
}

/// يحمّل الخطوط الحقيقية من assets إن وُجدت (لقطات ذهبية صادقة).
///
/// يمسح مجلد assets بحثاً عن ملفات ttf/otf ويربطها بعائلات العقد
/// الثلاث بحسب اسم الملف. إن لم تتوفر بعد، يمرّ بهدوء وتستعمل
/// اللقطات خط الاختبار الافتراضي — ويجب إعادة توليدها بعد وصول الخطوط.
Future<int> loadRealFontsFromAssets() async {
  final assetsDir = Directory('assets');
  if (!assetsDir.existsSync()) return 0;

  var loaded = 0;
  final fontFiles =
      assetsDir.listSync(recursive: true).whereType<File>().where((f) {
    final p = f.path.toLowerCase();
    return p.endsWith('.ttf') || p.endsWith('.otf');
  }).toList();

  for (final file in fontFiles) {
    final name = file.uri.pathSegments.last.toLowerCase();
    final String family;
    if (name.contains('amiri')) {
      family = 'Amiri';
    } else if (name.contains('plex')) {
      family = 'IBMPlexSansArabic';
    } else if (name.contains('ruqaa')) {
      family = 'ArefRuqaa';
    } else if (name.contains('almarai')) {
      family = 'Almarai';
    } else if (name.contains('katibeh')) {
      family = 'Katibeh';
    } else if (name.contains('poppins')) {
      family = 'Poppins';
    } else if (name.contains('oswald')) {
      family = 'Oswald';
    } else if (name.contains('cairo')) {
      family = 'Cairo';
    } else if (name.contains('tajawal')) {
      family = 'Tajawal';
    } else {
      continue;
    }
    final bytes = await file.readAsBytes();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
    loaded++;
  }
  return loaded;
}
