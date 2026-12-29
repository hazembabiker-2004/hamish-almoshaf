/// التقاط لقطات متجر Google Play الثماني من واجهة التطبيق الفعلية.
///
/// لا يدخل مجموعة الاختبارات المعتادة (ليس ‎*_test.dart‎) لأن
/// محتوى الشاشات يعتمد على التاريخ والعد التنازلي، فلا يصلح
/// بوابة ذهبية تقارن في كل تشغيل؛ يشغَّل صراحة عند إنتاج اللقطات:
///   flutter test test/store_screenshots_capture.dart
/// وتكتب اللقطات في ‎../play/screenshots/‎ بمقاس 1080×1920
/// (سطح منطقي 360×640 × نسبة بكسل 3، نسبة Play ‏9:16) بخطوط
/// التطبيق الحقيقية، وبالأبواب السفلية كما في هيكل التطبيق،
/// وبيانات حقيقية: بذرة Tanzil للمصحف ولوح تعلّم التلاوة،
/// وأصول الأذكار والمدن، ومدينة الخرطوم لرمضان. لا بيانات
/// شخصية ولا شريط حالة ولا واجهة مرسومة خارج التطبيق.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CalculationMethod, City, SavedPrayerChoice;
import 'package:hamish_almushaf/core/data/wird_repository.dart'
    show InMemoryWirdRepository;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/prayer/prayer_screen.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart'
    show InMemoryRamadanRepository;
import 'package:hamish_almushaf/features/ramadan/ramadan_screen.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/hamish_harness.dart';

/// سطح هاتف منطقي بنسبه Play ‏9:16؛ ×3 يعطي 1080×1920 بالضبط.
const Size _phone = Size(360, 640);

/// اختيار مواقيت رمضان الثابت: الخرطوم والطريقة المصرية كما
/// يبدأ التطبيق، حتى لا تعتمد اللقطة على حالة محفوظة.
const SavedPrayerChoice _khartoum = (
  city: City(
    nameAr: 'الخرطوم',
    countryAr: 'السودان',
    latitude: 15.5007,
    longitude: 32.5599,
    utcOffsetHours: 2,
  ),
  method: CalculationMethod.egyptian,
  asrFactor: 1,
);

late Directory _supportDir;

/// يبني الشاشة كما يعيشها المستخدم: Material عربي RTL بثيم
/// التطبيق، وأبواب سفلية خمسة عند تمرير [doorIndex] (‏-1 فوق
/// الأبواب كالإعدادات ورمضان في الهيكل)، وليلي عند [dark].
Future<GlobalKey> _pumpStore(
  WidgetTester tester,
  Widget screen, {
  int doorIndex = -1,
  bool dark = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final GlobalKey boundaryKey = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (BuildContext context, Widget? child) {
          AppColors.night = Theme.of(context).brightness == Brightness.dark;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              size: _phone,
              disableAnimations: true,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
          );
        },
        home: Scaffold(
          backgroundColor: AppColors.paper,
          body: SafeArea(bottom: false, child: screen),
          bottomNavigationBar: BottomDoors(
            selectedIndex: doorIndex,
            onSelect: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return boundaryKey;
}

/// ينتظر ظهور نص مع تحميل أصول وقواعد حقيقي بزمن فعلي.
Future<void> _waitText(WidgetTester tester, String needle) async {
  for (int attempt = 0; attempt < 60; attempt++) {
    if (hasText(tester, needle)) return;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(hasText(tester, needle), isTrue,
      reason: 'لم يظهر «$needle»؛ النصوص: ${visibleTexts(tester)}');
}

/// يلتقط الحدود بمقاس المتجر ويؤكد أبعاد الصورة قبل الكتابة.
Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  // صور القراء المرخصة أصول حقيقية تحمل بزمن فعلي لا وهمي.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 500)),
  );
  await tester.pump(const Duration(milliseconds: 120));
  expectNoLayoutException(tester, 'لقطة $fileName');
  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    expect(image.width, 1080, reason: fileName);
    expect(image.height, 1920, reason: fileName);
    final ByteData? bytes =
        await image.toByteData(format: ui.ImageByteFormat.png);
    final Directory dir = Directory('../play/screenshots');
    await dir.create(recursive: true);
    await File('${dir.path}/$fileName')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final int loaded = await loadRealFontsFromAssets();
    expect(loaded, greaterThan(0), reason: 'الخطوط الحقيقية غير محملة');
    // بذرة Tanzil الحقيقية على المضيف كما في اختبار لوح المعلّم.
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    _supportDir = Directory.systemTemp.createTempSync('hamish_store_shots_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => _supportDir.path,
    );
  });

  tearDownAll(() {
    AppColors.night = false;
    if (_supportDir.existsSync()) {
      _supportDir.deleteSync(recursive: true);
    }
  });

  testWidgets('٠١ اليوم', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      doorIndex: 0,
    );
    // بطاقة آية اليوم تحت الطية عند 640، فالانتظار على الترويسة.
    await _waitText(tester, 'هامش المصحف');
    await _capture(tester, key, '01-today.png');
  });

  testWidgets('٠٢ المصحف ببذرة Tanzil الحقيقية', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      MushafScreen(
        repository: SqliteQuranRepository.app(),
        userRepository: SqliteUserRepository.app(),
      ),
      doorIndex: 1,
    );
    await _waitText(tester, 'سورة الفاتحة');
    // تمرير حقيقي حتى تظهر صفحة السورة وآياتها لا أدواتها فقط.
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -640),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, key, '02-mushaf.png');
  });

  testWidgets('٠٣ القراء', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      const RecitersScreen(),
      doorIndex: 2,
    );
    await _waitText(tester, 'تعلّم التلاوة');
    // تمرير حقيقي حتى تظهر دوائر القراء وأسماؤهم.
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, -380),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _capture(tester, key, '03-reciters.png');
  });

  testWidgets('٠٤ تعلّم التلاوة — لوح الآيات من الأسفل', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      const RecitersScreen(),
      doorIndex: 2,
    );
    await _waitText(tester, 'تعلّم التلاوة');
    await tester.tap(find.text('تعلّم التلاوة').first);
    await tester.pump(const Duration(milliseconds: 400));
    await _waitText(tester, 'محمد عثمان حاج علي');
    final Finder learnWith = find.byType(ReciterCard).first;
    await tester.ensureVisible(learnWith);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(learnWith);
    await tester.pump(const Duration(milliseconds: 400));
    await _waitText(tester, 'شغّل وردد مع الشيخ');
    // لا لقطة وحالة تحميل الآية ظاهرة؛ انتظر نص الآية نفسه.
    for (int attempt = 0;
        attempt < 60 && find.textContaining('جارٍ تحميل').evaluate().isNotEmpty;
        attempt++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('جارٍ تحميل'), findsNothing);
    await _capture(tester, key, '04-learn-recitation.png');
  });

  testWidgets('٠٥ المواقيت والقبلة', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      const PrayerScreen(),
      doorIndex: 4,
    );
    await _waitText(tester, 'الفجر');
    await _capture(tester, key, '05-prayer.png');
  });

  testWidgets('٠٦ رمضان بالوضع الليلي', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      RamadanScreen(
        // ١٠ رمضان ١٤٤٨ بالتقويم الحسابي (ramadan_test).
        clock: () => DateTime(2027, 2, 17, 12),
        repository: InMemoryRamadanRepository(),
        wirdRepository: InMemoryWirdRepository(),
        fixedPrayerChoice: _khartoum,
        onBack: () {},
      ),
      dark: true,
    );
    await _waitText(tester, 'رمضان مبارك');
    await _capture(tester, key, '06-ramadan-night.png');
  });

  testWidgets('٠٧ الودجتات من الإعدادات', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      SettingsScreen(onBack: () {}),
    );
    await _waitText(tester, 'الإعدادات');
    // تمرير متدرج حتى عنوان القسم المطوي نفسه، ثم فتحه وتمرير
    // حتى عنوان معاينات الودجتات داخل الشاشة فعلاً.
    Future<void> dragUntil(String needle) async {
      for (int i = 0; i < 30 && !hasText(tester, needle); i++) {
        await tester.drag(
          find.byType(Scrollable).first,
          const Offset(0, -320),
        );
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(hasText(tester, needle), isTrue, reason: needle);
    }

    await dragUntil('الودجتات على شاشتك');
    await tester.tap(find.text('الودجتات على شاشتك'));
    await tester.pump(const Duration(milliseconds: 400));
    await dragUntil('الـWidgets على شاشتك الرئيسية');
    await _capture(tester, key, '07-widgets-focus.png');
  });

  testWidgets('٠٨ الإعدادات', (tester) async {
    final GlobalKey key = await _pumpStore(
      tester,
      SettingsScreen(onBack: () {}),
    );
    await _waitText(tester, 'الإعدادات');
    await _capture(tester, key, '08-settings.png');
  });
}
