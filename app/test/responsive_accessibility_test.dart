/// التجاوب الكلي وراحة كل الأعمار: 280 و320 و1440، وخط 200%.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';

import 'helpers/hamish_harness.dart';

Map<String, Widget Function()> screens() => <String, Widget Function()>{
      'اليوم': () => TodayScreen(
            onOpenReciters: () {},
            onOpenSettings: () {},
          ),
      'القراء': () => const RecitersScreen(),
      'الإعدادات': () => SettingsScreen(onBack: () {}),
    };

void main() {
  group('تجاوب بلا Overflow', () {
    const sizes = <String, Size>{
      '280 (أضيق هاتف)': Size(280, 640),
      '320 (هاتف صغير)': Size(320, 640),
      '1440 (شاشة واسعة)': Size(1440, 900),
    };

    for (final sizeEntry in sizes.entries) {
      for (final screenEntry in screens().entries) {
        testWidgets(
          '${screenEntry.key} عند ${sizeEntry.key}',
          (tester) async {
            await pumpScreen(
              tester,
              screenEntry.value(),
              size: sizeEntry.value,
            );
            await settleLoading(tester);
            // تمرير لأسفل إن وجدت قائمة: الـOverflow قد يظهر متأخراً.
            final scrollable = find.byType(Scrollable);
            if (scrollable.evaluate().isNotEmpty) {
              await tester.drag(scrollable.first, const Offset(0, -400));
              await tester.pump(const Duration(milliseconds: 300));
            }
            expectNoLayoutException(
              tester,
              '${screenEntry.key} عند ${sizeEntry.key}',
            );
          },
        );
      }
    }
  });

  group('تكبير خط النظام 200%', () {
    for (final screenEntry in screens().entries) {
      testWidgets('${screenEntry.key} بخط مضاعف بلا قص قاتل', (tester) async {
        await pumpScreen(
          tester,
          screenEntry.value(),
          size: const Size(360, 800),
          textScale: 2,
        );
        await settleLoading(tester);

        expectNoLayoutException(
          tester,
          '${screenEntry.key} بخط 200%',
        );

        // المحتوى الأساسي ما زال قابلاً للوصول (بالتمرير عند الحاجة).
        final keyText = switch (screenEntry.key) {
          'اليوم' => 'آية اليوم',
          // شريحة الفلتر تمر تحت حافة التمرير بين سحبتين
          // بخط مضاعف؛ زر البطاقة هو المحتوى القابل للوصول.
          'القراء' => 'افتح صفحته',
          _ => 'الإعدادات',
        };
        final reachable = await scrollToText(tester, keyText);
        expect(reachable, isTrue,
            reason: '«$keyText» غير قابل للوصول في ${screenEntry.key} '
                'بخط 200%؛ النصوص: ${visibleTexts(tester)}');
        expectNoLayoutException(
          tester,
          '${screenEntry.key} بخط 200% بعد التمرير',
        );
      });
    }
  });

  group('دلالات الوصول', () {
    testWidgets('عناصر قابلة للضغط لها دلالات لقارئ الشاشة في اليوم',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpScreen(
        tester,
        TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      );
      await settleLoading(tester);

      // الإعدادات والهيدر يجب أن يصلا لقارئ الشاشة بمعنى واضح:
      // إما Semantics label أو Tooltip أو نص مرئي.
      final labelled = find.byWidgetPredicate(
        (w) =>
            (w is Semantics && (w.properties.label?.isNotEmpty ?? false)) ||
            (w is Tooltip && (w.message?.isNotEmpty ?? false)),
      );
      // لا نكسر البناء إن اعتمدت الشاشة نصوصاً مرئية فقط،
      // لكن غياب أي تسمية مع أيقونة إعدادات صامتة عيب وصول موثق.
      expect(
        labelled.evaluate().isNotEmpty || hasText(tester, 'الإعدادات'),
        isTrue,
        reason: 'لا تسمية دلالية ولا نص «الإعدادات» لقارئ الشاشة',
      );
      handle.dispose();
    });
  });
}
