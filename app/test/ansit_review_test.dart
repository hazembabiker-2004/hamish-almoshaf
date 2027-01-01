/// مراجعة نبيل الهامش بمرجع أنصت Ansit (بنية وتدفق وتجربة، بهوية
/// هامش المصحف الأصلية): أدوات الآية في متناول اليد أعلى الصفحة،
/// تنقل آية آية بذاكرة، حالات مكتوبة، أهداف لمس 56، وودجتات
/// النموذج المعتمد التسعة بمقاساتها الثلاثة وخطوة إضافة صادقة.
///
/// اللقطات قبل/بعد في `../../ansit-review/`:
///   flutter test --update-goldens --dart-define=ANSIT_PHASE=before \
///     --plain-name 'لقطة' test/ansit_review_test.dart
/// وبلا التعريف تكتب لقطات `after_` وتقارن في كل تشغيل.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';

import 'helpers/hamish_harness.dart';
import 'mushaf/fake_repositories.dart';

const String _phase = String.fromEnvironment(
  'ANSIT_PHASE',
  defaultValue: 'after',
);

Future<void> _golden(WidgetTester tester, String name) async {
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../../ansit-review/${_phase}_$name.png'),
  );
}

Widget _mushaf() => MushafScreen(
      repository: FakeQuranRepository(),
      userRepository: FakeUserRepository(),
    );

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  testWidgets('لقطة المصحف — هاتف', (tester) async {
    await pumpScreen(tester, _mushaf(), disableAnimations: true);
    await tester.pump(const Duration(milliseconds: 300));
    await _golden(tester, 'mushaf_phone');
  });

  testWidgets('لقطة المصحف — شاشة صغيرة 280', (tester) async {
    await pumpScreen(
      tester,
      _mushaf(),
      size: const Size(280, 640),
      disableAnimations: true,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await _golden(tester, 'mushaf_280');
  });

  testWidgets('لقطة الودجتات — إعدادات هاتف', (tester) async {
    // قسم الودجتات نفسه مباشرة: تمرير الإعدادات الطويلة كان
    // يلتقط الأذونات والإشعارات لا الودجتات، فاللقطة الآن
    // لعناصر الشاشة الرئيسية وأول ودجت بكل أحجامه فعلاً،
    // والتصاميم الخمسة داخل لوح ضغط المعاينة لا في المتن.
    await pumpScreen(
      tester,
      const SingleChildScrollView(child: WidgetsSection()),
      disableAnimations: true,
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('عناصر الشاشة الرئيسية'), findsOneWidget);
    expect(
      find.textContaining('اضغط معاينة أي ودجت'),
      findsOneWidget,
    );
    expect(find.text('زجاجي داكن'), findsNothing);
    await _golden(tester, 'widgets_phone');
  });

  testWidgets('لقطة الأبواب السفلية — 280', (tester) async {
    await pumpScreen(
      tester,
      Align(
        alignment: Alignment.bottomCenter,
        child: BottomDoors(selectedIndex: 1, onSelect: (_) {}),
      ),
      size: const Size(280, 360),
      disableAnimations: true,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await _golden(tester, 'doors_280');
  });

  testWidgets('أدوات الآية أعلى الصفحة وتنقل آية آية بذاكرة الاختيار',
      (tester) async {
    await pumpScreen(tester, _mushaf(), disableAnimations: true);
    await tester.pump(const Duration(milliseconds: 300));
    // الأدوات والتنقل يظهران دون تمرير إلى آخر السورة.
    for (final label in ['تفسير', 'كلمة كلمة', 'علامة', 'مشاركة']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('الآية المختارة: 1'), findsWidgets);
    await tester.tap(find.text('الآية التالية'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('الآية المختارة: 2'), findsWidgets);
    await tester.tap(find.text('الآية السابقة'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('الآية المختارة: 1'), findsWidgets);
    // عند أول آية: السابق معطّل ومكتوب سببه.
    expect(find.textContaining('أنت عند أول آية'), findsOneWidget);
  });

  testWidgets('أهداف لمس أدوات المصحف لا تقل عن 56', (tester) async {
    await pumpScreen(tester, _mushaf(), disableAnimations: true);
    await tester.pump(const Duration(milliseconds: 300));
    for (final label in [
      'تفسير',
      'الآية التالية',
      'الصفحة',
      'فهرس السور والبحث'
    ]) {
      final size = tester.getSize(
        find.ancestor(of: find.text(label), matching: find.byType(InkWell)),
      );
      expect(size.height, greaterThanOrEqualTo(56), reason: label);
    }
  });

  testWidgets('صفحة بلا آيات: حالة فارغة مكتوبة لا فراغ صامت', (tester) async {
    final surah = fakeSurah(
      id: 1,
      nameAr: 'الفاتحة',
      ayahCount: 7,
      startAyahId: 1,
    );
    await pumpScreen(
      tester,
      SingleChildScrollView(
        child: AyahPage(
          surah: surah,
          ayahs: const <Ayah>[],
          basmalaText: FakeQuranRepository.basmala,
          selectedAyahId: 1,
          bookmarkedAyahIds: const <int>{},
          onSelectAyah: (_) {},
          onTafsir: () {},
          onWordByWord: () {},
          onListen: () {},
          onToggleBookmark: () {},
          onShare: () {},
        ),
      ),
      disableAnimations: true,
    );
    expect(find.textContaining('لا آيات معروضة'), findsOneWidget);
  });

  testWidgets('فهرس السور: عدّ مكتوب ومسح بحث يعيد الكل', (tester) async {
    final surahs = <Surah>[
      fakeSurah(id: 1, nameAr: 'الفاتحة', ayahCount: 7, startAyahId: 1),
      fakeSurah(id: 112, nameAr: 'الإخلاص', ayahCount: 4, startAyahId: 6222),
    ];
    await pumpScreen(
      tester,
      SingleChildScrollView(
        child: SurahIndex(surahs: surahs, selectedId: 1, onSelect: (_) {}),
      ),
      disableAnimations: true,
    );
    expect(find.textContaining('سورتان'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ززز');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('لا سورة بهذا الاسم'), findsOneWidget);
    await tester.tap(find.text('امسح البحث وأظهر كل السور'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('الإخلاص'), findsOneWidget);
  });

  testWidgets('الودجتات الأحد عشر المعتمدة بمقاساتها وخطوة إضافة صادقة',
      (tester) async {
    await pumpScreen(
      tester,
      const SingleChildScrollView(child: WidgetsSection()),
      size: const Size(390, 1200),
      disableAnimations: true,
    );
    for (final name in [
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
      expect(find.text(name), findsWidgets, reason: name);
    }
    // مقاسات النموذج الثلاثة مكتوبة لكل ودجت.
    expect(find.text('٢×٢'), findsNWidgets(11));
    expect(find.text('٤×٢'), findsNWidgets(11));
    expect(find.text('٤×٤'), findsNWidgets(11));
    // تبديل المقاس يبدّل محتوى المعاينة المكتوب.
    await tester.ensureVisible(find.text('٤×٤').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('٤×٤').first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('الصلوات الخمس'), findsWidgets);
    // زر إضافة مباشر، وبلا قناة هاتف في الاختبار تظهر
    // خطوات الإضافة اليدوية البسيطة احتياطاً.
    await tester.ensureVisible(find.text('أضف إلى شاشتي').first);
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .ancestor(
            of: find.text('أضف إلى شاشتي').first,
            matching: find.byType(FilledButton),
          )
          .first,
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.textContaining('اضغط مطولاً'), findsOneWidget);
    expect(find.textContaining('تتحدث الودجتات'), findsWidgets);
  });

  testWidgets('لا كلمات محظورة في حدود المراجعة', (tester) async {
    await pumpScreen(
      tester,
      SettingsScreen(onBack: () {}),
      disableAnimations: true,
    );
    for (final banned in ['تخطي', 'الوضع المبسط', 'وضع مبسط']) {
      expect(find.textContaining(banned), findsNothing, reason: banned);
    }
  });
}
