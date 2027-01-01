/// اختبارات ربط شاشة المصحف والبحث والمصادر ببيانات Tanzil
/// عبر عقد TANZIL_SLICE.md §9، بمستودعات وهمية على العقد نفسه.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';

import '../helpers/hamish_harness.dart';
import 'fake_repositories.dart';

void main() {
  group('فصل البسملة للعرض', () {
    test('الربط يعيد النص الأصلي حرفاً حرفاً', () {
      const basmala = 'بسم الله';
      const original = 'بسم الله أول الآية';
      final split = splitBasmalaForDisplay(original, basmala);
      expect(split.heading, basmala);
      expect('${split.heading} ${split.rest}', original);
    });

    test('صورة مختلفة للبسملة لا تفصل وتبقى الآية كاملة', () {
      const original = 'بِّسْمِ أول الآية';
      final split = splitBasmalaForDisplay(original, 'بِسْمِ');
      expect(split.heading, isNull);
      expect(split.rest, original);
    });
  });

  group('شاشة المصحف', () {
    testWidgets('تعرض آيات السورة بالنص العثماني الحرفي', (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      expect(find.textContaining('سورة الفاتحة'), findsWidgets);
      expect(
        find.textContaining(
          'إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.textContaining('7 آية · مكية'), findsOneWidget);
    });

    testWidgets('فهرس السور كامل من البيانات واختيار سورة يفتحها',
        (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      await tester.tap(find.textContaining('فهرس السور').first);
      await tester.pump();
      expect(find.text('البقرة'), findsOneWidget);
      expect(find.textContaining('286 آية · مدنية'), findsOneWidget);
      await tester.tap(find.text('الإخلاص'));
      await tester.pump();
      await tester.pump();
      // البسملة عنوان عرض، وباقي الآية الأولى برقمها.
      expect(find.text(FakeQuranRepository.basmala), findsOneWidget);
      // في الصفحة وفي بطاقة الآية ومميزاتها أسفلها.
      expect(
        find.textContaining('قُلْ هُوَ ٱللَّهُ أَحَدٌ', findRichText: true),
        findsWidgets,
      );
      expect(find.textContaining('صفحة 604'), findsWidgets);
    });

    testWidgets('بحث بلا تشكيل يعيد الموضع ويفتحه', (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump();
      await tester.tap(find.textContaining('فهرس السور').first);
      await tester.pump();
      await tester.tap(find.text('بحث في الآيات'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'اياك نعبد');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(
        find.textContaining('سورة الفاتحة، الآية 5، صفحة 1، الجزء 1'),
        findsOneWidget,
      );
      expect(
        find.textContaining('إِيَّاكَ نَعْبُدُ وَإِيَّاكَ نَسْتَعِينُ'),
        findsOneWidget,
      );
      await tester.tap(
        find.textContaining('سورة الفاتحة، الآية 5، صفحة 1، الجزء 1'),
      );
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('الآية المختارة: 5'), findsOneWidget);
    });

    testWidgets('العلامة تحفظ عند الآية المختارة وتزال', (tester) async {
      final user = FakeUserRepository();
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: user,
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('علامة'));
      await tester.tap(find.text('علامة'));
      await tester.pump();
      expect(user.bookmarkedIds, contains(1));
      expect(find.text('العلامة محفوظة'), findsOneWidget);
      await tester.tap(find.text('العلامة محفوظة'));
      await tester.pump();
      expect(user.bookmarkedIds, isEmpty);
    });

    testWidgets('آخر موضع يسترجع عند الفتح ويحفظ عند الاختيار', (tester) async {
      final user = FakeUserRepository(
        initialLastPosition: LastPosition(
          ayahId: 5,
          page: 1,
          updatedAt: DateTime.utc(2026),
        ),
      );
      await pumpScreen(
        tester,
        MushafScreen(
          repository: FakeQuranRepository(),
          userRepository: user,
        ),
      );
      await tester.pump();
      expect(
        find.textContaining('فتحنا لك آخر موضع: سورة الفاتحة، الآية 5'),
        findsOneWidget,
      );
      expect(find.textContaining('الآية المختارة: 5'), findsOneWidget);
      final ayahTwo =
          find.textContaining('ٱلْحَمْدُ لِلَّهِ', findRichText: true);
      await tester.ensureVisible(ayahTwo);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(ayahTwo);
      await tester.pump(const Duration(milliseconds: 700));
      expect(user.savedAyahId, 2);
      expect(user.savedPage, 1);
    });

    testWidgets('فشل التحميل يعرض إعادة محاولة ثم ينجح', (tester) async {
      await pumpScreen(
        tester,
        MushafScreen(
          // ثلاث هفوات تستنفد التعافي التلقائي، ثم تظهر
          // إعادة المحاولة اليدوية وتنجح.
          repository: FakeQuranRepository(failSurahsTimes: 3),
          userRepository: FakeUserRepository(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('سورة الفاتحة'), findsWidgets);
    });

    testWidgets('بلا مستودع تظهر حالة تجهيز صادقة لا بيانات نموذج',
        (tester) async {
      await pumpScreen(tester, const MushafScreen());
      await tester.pump();
      expect(find.textContaining('جارٍ تجهيز المصحف'), findsOneWidget);
      expect(find.textContaining('نموذج'), findsNothing);
    });
  });

  group('صفحة المصادر', () {
    testWidgets('من الإعدادات تعرض نسبة Tanzil وإشعارها من meta',
        (tester) async {
      await pumpScreen(
        tester,
        SettingsScreen(onBack: () {}, repository: FakeQuranRepository()),
      );
      await tester.pump();
      // المصادر داخل قسم «عن التطبيق والمطور» آخر الإعدادات،
      // وزر فهرسه الحالي «عن التطبيق والمصادر والحقوق» يفتح
      // القسم المطوي ويقفز إليه، ثم يمرر إلى مدخل المصادر
      // والحقوق الكامل داخل بطاقة عن التطبيق.
      await tester.ensureVisible(
        find.text('عن التطبيق والمصادر والحقوق'),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('عن التطبيق والمصادر والحقوق'));
      await tester.pump(const Duration(milliseconds: 700));
      // القسم المطوي انفتح من الفهرس؛ مدخل المصادر أسفل
      // بطاقة عن التطبيق الطويلة فيمرر إليه حتى يظهر فعلياً
      // داخل الشاشة قبل لمسه، كما يفعل المستخدم.
      for (int i = 0; i < 6; i++) {
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -700),
        );
        await tester.pump(const Duration(milliseconds: 400));
        final Finder entry = find.text('المصادر والحقوق والتفاصيل');
        if (entry.evaluate().isEmpty) continue;
        final Offset center = tester.getCenter(entry);
        if (center.dy > 0 && center.dy < 800) break;
      }
      await tester.tap(find.text('المصادر والحقوق والتفاصيل'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.textContaining('مشروع Tanzil'), findsWidgets);
      expect(find.text('https://tanzil.net'), findsWidgets);
      expect(
        find.textContaining('Creative Commons Attribution 3.0'),
        findsWidgets,
      );
      await tester.ensureVisible(
        find.text('إشعار حقوق النص العثماني كاملاً'),
      );
      await tester.tap(find.text('إشعار حقوق النص العثماني كاملاً'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.textContaining('PLEASE DO NOT REMOVE OR CHANGE'),
        findsWidgets,
      );
    });
  });
}
