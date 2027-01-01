/// ربط شاشة الأذكار بالسبحة بالتصميم الجديد: المجموعات وحدها
/// دوائر في الصفحة والأذكار مخفية، وضغط مجموعة يصعد لوحها من
/// الأسفل فيه أذكارها وعدّاد لكل ذكر، وعدّ السبحة وإتمامها
/// وانتقالها للذكر التالي متزامن مع عدّادات اللوح.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_screen.dart';

import 'helpers/hamish_harness.dart';

String _fixtureJson() {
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

/// إظهار العنصر في منتصف الشاشة لا عند حافتها فيضيع الضغط.
Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).last,
    maxScrolls: 40,
  );
  await tester.pump(const Duration(milliseconds: 300));
  if (tester.getCenter(finder).dy < 100) {
    await tester.drag(
      find.byType(Scrollable).first,
      const Offset(0, 250),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets(
      'الأذكار مخفية خلف مجموعاتها ولوح المجموعة بعدّاداته '
      'متزامن مع السبحة', (tester) async {
    final AdhkarRepository repository =
        AdhkarRepository(loader: (_) async => _fixtureJson());
    await pumpScreen(tester, AdhkarScreen(repository: repository));
    await tester.pump(const Duration(milliseconds: 300));

    // الصفحة خطوات مرقمة والمجموعات دوائر كالقراء، ولا شبكة
    // أذكار ظاهرة: لا ذكر ثانٍ ولا رأس ذكر قابل للفتح قبل
    // اختيار مجموعة.
    expect(find.text('اختر مجموعة أو ابحث عن ذكر'), findsWidgets);
    expect(find.text('عدّ بالسبحة'), findsWidgets);
    expect(find.text('اختر صوت الذكر'), findsWidgets);
    expect(
      find.bySemanticsLabel(RegExp('افتح فئة أذكار الصباح من الأسفل')),
      findsWidgets,
    );
    expect(find.textContaining('الثاني'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('افتح الذكر كبيراً')), findsNothing);
    expect(find.byType(BottomSheet), findsNothing);

    // عدّ السبحة وإتمامها ينقلها إلى الذكر التالي في مجموعته.
    final Finder countButton = find.text('عدّ مرة');
    await _reveal(tester, countButton);
    await tester.tap(countButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('أنجزت ١ من ٢'), findsWidgets);

    await tester.tap(countButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('أتممت الذكر — تقبل الله'), findsWidgets);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('الثاني'), findsWidgets);

    // ضغط دائرة المجموعة المختارة يصعد لوحها من الأسفل فيه
    // أذكارها وعدّاداتها: الأول متم بعدده، والثاني عند صفره.
    final Finder groupCircle =
        find.bySemanticsLabel(RegExp('وهي المختارة الآن'));
    await _reveal(tester, groupCircle);
    await tester.tap(groupCircle);
    await tester.pump(const Duration(milliseconds: 700));

    final Finder sheet = find.byType(BottomSheet);
    expect(sheet, findsWidgets, reason: 'ضغط المجموعة لم يفتح لوحها من الأسفل');
    final Rect sheetRect = tester.getRect(sheet.first);
    expect(sheetRect.bottom, greaterThanOrEqualTo(844 - 2),
        reason: 'لوح المجموعة ليس من الأسفل: $sheetRect');
    expect(find.textContaining('تقدم '), findsWidgets);
    expect(find.textContaining('أتممت ١ من ٢'), findsWidgets);
    // عدد البطاقة المكتملة لا يمحوه تصفير السبحة بعد الانتقال.
    expect(find.textContaining('عددك ٢ من ٢'), findsWidgets);
    expect(find.textContaining('عددك ٠ من ٢'), findsWidgets);

    // عدّاد الذكر الثاني يعمل داخل اللوح نفسه، وتراجعه يعمل.
    final Finder inlineCount = find.descendant(
      of: sheet.first,
      matching: find.text('عدّ مرة'),
    );
    expect(inlineCount, findsOneWidget);
    await _reveal(tester, inlineCount);
    await tester.tap(inlineCount);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('عددك ١ من ٢'), findsWidgets);
    expect(find.textContaining('تقدم '), findsWidgets);

    // إغلاق اللوح: السبحة اعتمدت عدد اللوح لذكرها الحالي.
    await _reveal(tester, find.text('إغلاق'));
    await tester.tap(find.text('إغلاق'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100),
        EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('أنجزت ١ من ٢'), findsWidgets,
        reason: 'عدّ اللوح لم يتزامن مع السبحة');
    expectNoLayoutException(tester, 'ربط الأذكار والسبحة');
  });
}
