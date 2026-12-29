/// تدقيق وصول «هامش المصحف» — مريم الوصول (2026-12-28).
///
/// هذه الاختبارات تقيس قانون كل الأعمار كما هو معتمد، لا كما هو
/// منفذ اليوم: هدف لمس لا يقل عن 56×56، تباين نص عادي 4.5:1
/// وكبير/عنصر واجهة 3:1 (WCAG 2.2 AA)، خط نظام 200% بلا قص ولا
/// Overflow، كل عنصر قابل للضغط له اسم دلالي وفعل ضغط يصل إليه
/// قارئ الشاشة، ولا محتوى يتبدل وحده تحت تركيز قارئ الشاشة.
///
/// اختبار يفشل هنا عيب موثق في ACCESSIBILITY_REVIEW.md برقمه،
/// ويبقى فاشلاً حتى يصلحه المنسق ونبيل، ثم يصير حارساً دائماً.
/// لا تخفف عتبة ولا يحذف اختبار لإسكات فشل.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_screen.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/prayer/prayer_screen.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';
import 'package:hamish_almushaf/features/shell/bottom_doors.dart';
import 'package:hamish_almushaf/features/wird/wird_screen.dart';

import 'helpers/hamish_harness.dart';
import 'mushaf/fake_repositories.dart';

/// نسبة تباين WCAG بين لون أمامي (قد يحمل شفافية) وخلفية معتمة.
double contrastRatio(Color foreground, Color background) {
  final Color blended = Color.alphaBlend(foreground, background);
  final double l1 = blended.computeLuminance();
  final double l2 = background.computeLuminance();
  final double hi = math.max(l1, l2);
  final double lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

class _Node {
  _Node(this.label, this.rect, this.hasTap, this.isHeader, this.isLiveRegion,
      this.isHidden);

  final String label;
  final Rect rect;
  final bool hasTap;
  final bool isHeader;
  final bool isLiveRegion;
  final bool isHidden;
}

/// كل عقد الدلالات الحالية بمواضعها العالمية.
List<_Node> semanticsNodes(WidgetTester tester) {
  final SemanticsNode? root =
      tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  final List<_Node> out = <_Node>[];
  if (root == null) {
    return out;
  }
  void visit(SemanticsNode node) {
    final SemanticsData data = node.getSemanticsData();
    // الحجم المحلي يكفي لقياس هدف اللمس؛ الموضع العالمي لا يلزم.
    final Rect rect = node.rect;
    out.add(
      _Node(
        data.label,
        rect,
        data.hasAction(SemanticsAction.tap),
        data.hasFlag(SemanticsFlag.isHeader),
        data.hasFlag(SemanticsFlag.isLiveRegion),
        data.hasFlag(SemanticsFlag.isHidden),
      ),
    );
    node.visitChildren((SemanticsNode child) {
      visit(child);
      return true;
    });
  }

  visit(root);
  return out;
}

/// أهداف اللمس القابلة للضغط دلالياً وأصغر من قانون 56×56.
List<String> smallTargets(WidgetTester tester) {
  return <String>[
    for (final _Node node in semanticsNodes(tester))
      if (node.hasTap &&
          !node.isHidden &&
          node.rect.width > 0 &&
          node.rect.height > 0 &&
          (node.rect.width < 55.5 || node.rect.height < 55.5))
        '«${node.label}» ${node.rect.width.toStringAsFixed(0)}×${node.rect.height.toStringAsFixed(0)}',
  ];
}

void expectTargets56(WidgetTester tester, String screen) {
  final List<String> small = smallTargets(tester);
  expect(
    small,
    isEmpty,
    reason: 'أهداف لمس أصغر من 56 في $screen:\n${small.join('\n')}',
  );
}

/// قياس أهداف اللمس مع تمرير: هدف مقصوص عند حافة الشاشة
/// يقاس أصغر من حجمه الحقيقي (شريحة تصنيف اليوم ٤٤ من ٥٦)،
/// فيمرر قليلاً ويعاد القياس؛ لا يفشل إلا ما بقي صغيراً في
/// الموضعين معاً فهو صغير فعلاً لا مقصوصاً.
Future<void> expectTargets56Scrolled(
  WidgetTester tester,
  String screen,
) async {
  String labelOf(String entry) => entry.split('»').first;
  final List<String> first = smallTargets(tester);
  if (first.isEmpty) {
    return;
  }
  final Finder scrollable = find.byType(Scrollable);
  if (scrollable.evaluate().isEmpty) {
    expectTargets56(tester, screen);
    return;
  }
  await tester.drag(scrollable.first, const Offset(0, -320));
  await tester.pump(const Duration(milliseconds: 400));
  final Set<String> secondLabels = smallTargets(tester).map(labelOf).toSet();
  final List<String> reallySmall = <String>[
    for (final String entry in first)
      if (secondLabels.contains(labelOf(entry))) entry,
  ];
  expect(
    reallySmall,
    isEmpty,
    reason: 'أهداف لمس أصغر من 56 في $screen:\n${reallySmall.join('\n')}',
  );
}

void expectAllActionableLabelled(WidgetTester tester, String screen) {
  final List<String> unlabelled = <String>[
    for (final _Node node in semanticsNodes(tester))
      if (node.hasTap && !node.isHidden && node.label.trim().isEmpty)
        'عقدة بلا اسم عند ${node.rect}',
  ];
  expect(
    unlabelled,
    isEmpty,
    reason: 'عناصر قابلة للضغط بلا اسم لقارئ الشاشة في $screen: '
        '$unlabelled',
  );
}

String _adhkarFixture() {
  final List<Map<String, Object>> adhkar = <Map<String, Object>>[];
  var id = 1;
  for (final AdhkarCategory category in AdhkarCategory.values) {
    for (final String suffix in <String>['الأول', 'الثاني']) {
      adhkar.add(<String, Object>{
        'id': id++,
        'category': category.jsonValue,
        'text': 'ذكر ${category.nameAr} $suffix',
        'repeat': 2,
        'source': 'حصن المسلم',
        'grade': '—',
      });
    }
  }
  return jsonEncode(<String, Object>{'adhkar': adhkar});
}

Map<String, Widget Function()> auditScreens() => <String, Widget Function()>{
      'اليوم': () => TodayScreen(
            onOpenReciters: () {},
            onOpenSettings: () {},
            onOpenWird: () {},
          ),
      'المصحف': () => MushafScreen(
            repository: FakeQuranRepository(),
            userRepository: FakeUserRepository(),
          ),
      'القراء': () => const RecitersScreen(),
      'الأذكار': () => AdhkarScreen(
            repository: AdhkarRepository(loader: (_) async => _adhkarFixture()),
          ),
      'المواقيت': () => const PrayerScreen(),
      'الورد': () => WirdScreen(
            onBack: () {},
            clock: () => DateTime(2026, 12, 28),
          ),
      'الإعدادات': () => SettingsScreen(onBack: () {}),
    };

void main() {
  group('التباين المحسوب من ألوان التطبيق نفسها', () {
    // (الوصف، الأمامي، الخلفي، الحد الأدنى) — أزواج مستعملة فعلاً.
    final List<(String, Color, Color, double)> pairs =
        <(String, Color, Color, double)>[
      ('حبر على ورق دافئ (نص أساسي)', AppColors.ink, AppColors.paperWarm, 4.5),
      ('حبر على ورق (بطاقات)', AppColors.ink, AppColors.paper, 4.5),
      (
        'مسجدي على ورق دافئ (عناوين/أزرار)',
        AppColors.mosque,
        AppColors.paperWarm,
        4.5
      ),
      ('ورق على مسجدي (زر رئيسي)', AppColors.paper, AppColors.mosque, 4.5),
      ('ورق على مسجدي عميق', AppColors.paper, AppColors.mosqueDark, 4.5),
      (
        'ذهبي غامق على ورق دافئ (نص ثانوي)',
        AppColors.goldDark,
        AppColors.paperWarm,
        4.5
      ),
      (
        'ذهبي غامق على ضباب (نص على المختار)',
        AppColors.goldDark,
        AppColors.mist,
        4.5
      ),
      ('طيني على ورق (تحذير)', AppColors.clay, AppColors.paper, 4.5),
      ('ورق على طيني (زر تصفير السبحة)', AppColors.paper, AppColors.clay, 4.5),
      // حبر مخفف بالشفافية كما يستعمل في النصوص الثانوية.
      (
        'حبر 72% على ورق دافئ (نص باهت الورد)',
        AppColors.ink.withValues(alpha: 0.72),
        AppColors.paperWarm,
        4.5
      ),
      (
        'حبر 72% على ورق دافئ (تاريخ اليوم/بطاقات)',
        AppColors.ink.withValues(alpha: 0.72),
        AppColors.paperWarm,
        4.5
      ),
      // أصلحت الاستعمالات إلى 72% وخط 14، فالأزواج تقيسها كما هي.
      (
        'حبر 72% على ورق دافئ (رواية قارئ 14 في سكة اليوم)',
        AppColors.ink.withValues(alpha: 0.72),
        AppColors.paperWarm,
        4.5
      ),
      (
        'حبر 72% على ضباب (أرقام شبكة الحضور 14)',
        AppColors.ink.withValues(alpha: 0.72),
        AppColors.mist,
        4.5
      ),
      (
        'حبر 72% على ورق دافئ (اسم تطبيق لا يحجب في التركيز)',
        AppColors.ink.withValues(alpha: 0.72),
        AppColors.paperWarm,
        4.5
      ),
      // حدود وعناصر واجهة: حدها 3:1 لا 4.5.
      (
        'حد ذهبي على ورق (إطار بطاقة/حقل)',
        AppColors.gold,
        AppColors.paper,
        3.0
      ),
      (
        'حد ذهبي على ورق دافئ (إطار بطاقة الثيم)',
        AppColors.gold,
        AppColors.paperWarm,
        3.0
      ),
      (
        'مسجدي عميق على ذهبي (زر إتمام السبحة، نص كبير)',
        AppColors.mosqueDark,
        AppColors.gold,
        3.0
      ),
    ];

    for (final (String name, Color fg, Color bg, double min) in pairs) {
      test(name, () {
        final double ratio = contrastRatio(fg, bg);
        expect(
          ratio,
          greaterThanOrEqualTo(min),
          reason: '$name: التباين ${ratio.toStringAsFixed(2)}:1 '
              'أقل من $min:1',
        );
      });
    }
  });

  group('أهداف لمس 56 واسم دلالي لكل قابل للضغط', () {
    for (final MapEntry<String, Widget Function()> entry
        in auditScreens().entries) {
      testWidgets(entry.key, (WidgetTester tester) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await pumpScreen(tester, entry.value());
        await tester.pump(const Duration(milliseconds: 600));
        expectAllActionableLabelled(tester, entry.key);
        await expectTargets56Scrolled(tester, entry.key);
        handle.dispose();
      });
    }

    testWidgets('الأبواب السفلية عند 280', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        BottomDoors(selectedIndex: 0, onSelect: (_) {}),
        size: const Size(280, 640),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expectAllActionableLabelled(tester, 'الأبواب');
      expectTargets56(tester, 'الأبواب عند 280');
      handle.dispose();
    });

    testWidgets('السبحة', (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        const SingleChildScrollView(
          child: TasbihCounter(dhikrText: 'سبحان الله', initialTarget: 33),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expectAllActionableLabelled(tester, 'السبحة');
      expectTargets56(tester, 'السبحة');
      handle.dispose();
    });
  });

  group('خط نظام 200% بلا Overflow', () {
    for (final MapEntry<String, Widget Function()> entry
        in auditScreens().entries) {
      for (final Size size in const <Size>[Size(360, 800), Size(280, 640)]) {
        testWidgets(
          '${entry.key} عند ${size.width.toInt()} وخط 200%',
          (WidgetTester tester) async {
            await pumpScreen(
              tester,
              entry.value(),
              size: size,
              textScale: 2,
            );
            await tester.pump(const Duration(milliseconds: 600));
            final ScrollableState? scrollable = tester
                .stateList<ScrollableState>(find.byType(Scrollable))
                .firstOrNull;
            if (scrollable != null) {
              scrollable.position.jumpTo(
                scrollable.position.maxScrollExtent,
              );
              await tester.pump(const Duration(milliseconds: 300));
            }
            expectNoLayoutException(
              tester,
              '${entry.key} عند ${size.width} وخط 200%',
            );
          },
        );
      }
    }
  });

  group('قارئ الشاشة والدلالات', () {
    testWidgets('نص الآية نفسه يصل لقارئ الشاشة لا رقمها وحده',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final List<String> labels = <String>[
        for (final _Node node in semanticsNodes(tester)) node.label,
      ];
      expect(
        labels.any((String label) => label.contains('لْحَمْدُ')),
        isTrue,
        reason: 'لا عقدة دلالية تحمل نص الآية؛ العقد: $labels',
      );
      handle.dispose();
    });

    testWidgets('عناوين الأقسام عناوين دلالية يتنقل بها قارئ الشاشة',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        const SectionTitle(title: 'فئات الأذكار', subtitle: 'اختر فئة'),
      );
      await tester.pump();
      expect(
        semanticsNodes(tester).any((_Node node) => node.isHeader),
        isTrue,
        reason: 'SectionTitle بلا Semantics(header: true)',
      );
      handle.dispose();
    });

    // ملحوظة التدقيق: ينجح اليوم لأن مؤقت السلايد لا يبدأ أصلاً
    // (didChangeDependencies لا يستدعي _restartTimer أول مرة).
    // حين يصلح المؤقت يجب أن يقف أيضاً مع accessibleNavigation،
    // وهذا الاختبار حارسه.
    testWidgets('هيدر اليوم لا يتبدل وحده مع قارئ الشاشة',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        MediaQuery(
          data: const MediaQueryData(accessibleNavigation: true),
          child: TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      String heroLabel() =>
          semanticsNodes(tester).map((_Node node) => node.label).firstWhere(
                (String label) =>
                    label.contains('اضغط لفتح القراء') &&
                    label.split('،').length == 2,
                orElse: () => '',
              );
      final String before = heroLabel();
      expect(before, isNotEmpty, reason: 'هيدر القراء بلا اسم دلالي');
      // تسع ثوانٍ: تبديلان تلقائيان على الأقل بلا لمس.
      await tester.pump(const Duration(seconds: 9));
      expect(
        heroLabel(),
        before,
        reason: 'اسم الشيخ تبدل وحده تحت قارئ الشاشة؛ '
            'يجب وقف التبديل مع accessibleNavigation أيضاً',
      );
      handle.dispose();
    });

    testWidgets('اسم باب سفلي يكبر فعلاً مع خط 200% لا يصغر قسراً',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        BottomDoors(selectedIndex: 0, onSelect: (_) {}),
        size: const Size(280, 640),
        textScale: 2,
      );
      await tester.pump(const Duration(milliseconds: 400));
      final Size labelSize = tester.getSize(find.text('المصحف').last);
      // 13.5 × 200% × ارتفاع سطر 1.5 = نحو 40.5؛ FittedBox يعيده
      // اليوم إلى نحو 20 فيلغي تكبير خط النظام عن أهم اسم تنقل.
      expect(
        labelSize.height,
        greaterThan(36),
        reason: 'ارتفاع اسم الباب ${labelSize.height} عند خط 200%؛ '
            'FittedBox scaleDown يلغي التكبير',
      );
    });

    testWidgets('زر الإعدادات مكتوب الاسم على هاتف ضيق',
        (WidgetTester tester) async {
      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
        size: const Size(360, 800),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text('الإعدادات'),
        findsWidgets,
        reason: 'على عرض أقل من 400 الزر أيقونة فقط بلا اسم مكتوب',
      );
    });
  });
}
