/// اختبارات لوح المصحف الكامل: فتحه من الأسفل من شاشة
/// المصحف، صفحاته المطبوعة بترقيمها وتقليبها صفحات وسوراً،
/// مميزات الآية من الأسفل داخله، متابعة القارئ تنتقل
/// لصفحتها الجارية وتكبحها يد القارئ، وبناؤه الكسول فلا
/// تجلب إلا الصفحة الظاهرة وجارتها مهما كبر المصحف.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/full_mushaf_sheet.dart';

import '../helpers/hamish_harness.dart';
import 'fake_repositories.dart';

class _CountingRepository extends FakeQuranRepository {
  final List<int> loadedPages = <int>[];

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) {
    if (kind == DivisionKind.page) {
      loadedPages.add(index);
    }
    return super.ayahsInDivision(kind, index);
  }
}

Future<void> _openFullMushaf(WidgetTester tester) async {
  await tester.tap(find.text('المصحف كاملاً'));
  await tester.pumpAndSettle();
}

void main() {
  group('لوح المصحف الكامل', () {
    testWidgets('يفتح من الأسفل عند صفحة الآية المختارة ويقلب صفحات وسوراً',
        (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      await _openFullMushaf(tester);

      // الصفحة الأولى بترقيمها ولافتة سورتها وآياتها.
      expect(find.text('المصحف كاملاً'), findsWidgets);
      expect(find.bySemanticsLabel('صفحة 1 من 604'), findsWidgets);
      // في اللوح وفي صفحة المصحف تحته.
      expect(
        find.textContaining('ٱلْحَمْدُ لِلَّهِ', findRichText: true),
        findsWidgets,
      );
      // حد أول المصحف مكتوب السبب لا صامت.
      expect(
        find.bySemanticsLabel('الصفحة السابقة، غير متاحة عند أول المصحف'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('السورة السابقة، غير متاحة عند أول المصحف'),
        findsOneWidget,
      );

      // الصفحة التالية: أول البقرة ببسملتها عنواناً.
      await tester.tap(find.text('الصفحة التالية'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 2 من 604'), findsWidgets);
      expect(find.text(FakeQuranRepository.basmala), findsOneWidget);
      expect(
        find.textContaining('الٓمٓ', findRichText: true),
        findsOneWidget,
      );

      // السورة التالية تقفز لأولها في صفحتها المطبوعة.
      await tester.tap(find.text('السورة التالية'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 604 من 604'), findsWidgets);
      expect(
        find.textContaining('قُلْ هُوَ ٱللَّهُ أَحَدٌ', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('الصفحة التالية، غير متاحة عند آخر المصحف'),
        findsOneWidget,
      );

      // السورة السابقة تعود، والعودة تغلق اللوح للمصحف.
      await tester.tap(find.text('السورة السابقة'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 2 من 604'), findsWidgets);
      await tester.tap(find.text('عودة'));
      await tester.pumpAndSettle();
      expect(find.text('الصفحة التالية'), findsNothing);
      expect(find.text('المصحف كاملاً'), findsOneWidget);
    });

    testWidgets('ضغط آية يفتح مميزاتها من الأسفل والعلامة تحفظ',
        (tester) async {
      final FakeUserRepository userRepository = FakeUserRepository();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: userRepository,
        ),
      );
      await tester.pump();
      await _openFullMushaf(tester);

      await tester.tap(
        find.textContaining('ٱلْحَمْدُ لِلَّهِ', findRichText: true).last,
      );
      await tester.pumpAndSettle();
      expect(find.text('مميزات الآية'), findsWidgets);
      expect(
        find.textContaining('الآية 2 من سورة الفاتحة · صفحة 1'),
        findsOneWidget,
      );
      for (final String label in <String>[
        'الآية السابقة',
        'الآية التالية',
        'استمع وتابع',
        'تفسير',
        'كلمة كلمة',
        'علامة',
        'مشاركة',
      ]) {
        // في لوح المميزات وفي شريط صفحة المصحف تحته.
        expect(find.text(label), findsWidgets, reason: label);
      }

      await tester.tap(find.text('علامة').last);
      await tester.pumpAndSettle();
      expect(userRepository.bookmarkedIds, contains(2));
      expect(find.text('العلامة محفوظة'), findsWidgets);

      // السابقة تنتقل بالآية داخل اللوح نفسه لأول المصحف.
      await tester.tap(find.text('الآية السابقة').last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('الآية 1 من سورة الفاتحة · صفحة 1'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp('الآية السابقة، غير متاحة عند أول المصحف'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('العودة تقف بالمصحف عند آخر آية اختيرت داخل اللوح',
        (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      await _openFullMushaf(tester);
      await tester.tap(find.text('الصفحة التالية'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('الٓمٓ', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('مميزات الآية'), findsWidgets);
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عودة'));
      await tester.pumpAndSettle();
      // صفحة المصحف تحت اللوح صارت عند البقرة وآيتها.
      expect(
        find.textContaining('الٓمٓ', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('الآية المختارة: 1'), findsOneWidget);
    });

    testWidgets('متابعة القارئ تنتقل لصفحتها ويد القارئ تكبحها وتعود',
        (tester) async {
      final FakeQuranRepository repository = FakeQuranRepository();
      final List<Surah> surahs = await repository.surahs();
      final Ayah initial = await repository.ayahById(2);
      final ValueNotifier<MushafFollowState> followState =
          ValueNotifier<MushafFollowState>(
        (ayahId: null, isListening: false),
      );
      final ValueNotifier<double> followFraction = ValueNotifier<double>(0);
      addTearDown(followState.dispose);
      addTearDown(followFraction.dispose);
      await pumpScreen(
        tester,
        FullMushafSheet(
          repository: repository,
          surahs: surahs,
          basmalaText: FakeQuranRepository.basmala,
          initialAyah: initial,
          bookmarkedAyahIds: const <int>{},
          followState: followState,
          followFraction: followFraction,
          onToggleBookmark: (_) async => true,
          onListen: (Surah surah, Ayah ayah) {},
          onTafsir: (Surah surah, Ayah ayah) {},
          onWordByWord: (Surah surah, Ayah ayah) {},
          onShare: (Surah surah, Ayah ayah) {},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 1 من 604'), findsWidgets);

      // القارئ انتقل لآخر المصحف: اللوح يلحق بصفحته
      // وآيته الجارية مظللة بمسح كلمتها.
      followFraction.value = 0.5;
      followState.value = (ayahId: 6222, isListening: true);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 604 من 604'), findsWidgets);
      expect(
        find.textContaining('تُتلى الآن', findRichText: true),
        findsOneWidget,
      );
      expect(find.byType(SweepWord), findsOneWidget);

      // تصفح يدوي بعيداً عن صفحة القارئ لا تصارعه
      // المتابعة، وزر العودة لصفحته يظهر ويعمل.
      await tester.tap(find.text('الصفحة السابقة'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 603 من 604'), findsWidgets);
      expect(find.text('العودة إلى صفحة القارئ'), findsOneWidget);
      await tester.tap(find.text('العودة إلى صفحة القارئ'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 604 من 604'), findsWidgets);
      expect(find.text('العودة إلى صفحة القارئ'), findsNothing);

      // تقدم القارئ لسورة أخرى ينقل اللوح لصفحتها وحده.
      followState.value = (ayahId: 8, isListening: true);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 2 من 604'), findsWidgets);
      expect(
        find.textContaining('تُتلى الآن', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('شاشة ضيقة وخط نظام 200% بلا فيض', (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
        size: const Size(280, 700),
        textScale: 2,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('المصحف كاملاً'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('صفحة 1 من 604'), findsWidgets);
      expect(find.text('الصفحة التالية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('بناء كسول: لا تجلب إلا الصفحة الظاهرة وجارتها وتخزن',
        (tester) async {
      final _CountingRepository repository = _CountingRepository();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: repository,
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      await _openFullMushaf(tester);
      // الصفحة الأولى وجارتها التالية استعداداً للتقليب،
      // لا صفحات المصحف الستمائة.
      expect(repository.loadedPages.toSet(), <int>{1, 2});

      await tester.tap(find.text('الصفحة التالية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الصفحة التالية'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الصفحة السابقة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الصفحة السابقة'));
      await tester.pumpAndSettle();
      // كل صفحة جلبت مرة واحدة؛ الرجوع من المخزن فوري.
      expect(
        repository.loadedPages.where((int page) => page == 1),
        hasLength(1),
      );
      expect(
        repository.loadedPages.where((int page) => page == 2),
        hasLength(1),
      );
      expect(repository.loadedPages.length, lessThanOrEqualTo(5));
    });
  });
}
