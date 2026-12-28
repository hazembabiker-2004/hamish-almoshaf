/// ربط سبحة مريم بشاشة الأذكار: العدّ يحدّث بطاقة الذكر،
/// والإتمام ينقل السبحة إلى الذكر التالي في فئته.
library;

import 'dart:convert';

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

void main() {
  testWidgets('عدّ السبحة يحدّث البطاقة وإتمامها ينقل للذكر التالي',
      (tester) async {
    final AdhkarRepository repository =
        AdhkarRepository(loader: (_) async => _fixtureJson());
    await pumpScreen(tester, AdhkarScreen(repository: repository));
    await tester.pump(const Duration(milliseconds: 300));

    final Finder countButton = find.text('عدّ مرة واحدة');
    await tester.ensureVisible(countButton);
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(countButton);
    await tester.pump(const Duration(milliseconds: 400));
    // بطاقة الذكر الأول في السبحة تعكس العدة نفسها.
    expect(find.textContaining('عددك 1 من 2'), findsWidgets);

    await tester.tap(countButton);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('أتممت هذا الذكر: 2 من 2'), findsWidgets);

    // مهلة الإتمام في السبحة ثم الانتقال للذكر الثاني في الفئة.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('الثاني'), findsWidgets);
    // عدد البطاقة المكتملة لا يمحوه تصفير السبحة بعد الانتقال.
    expect(find.textContaining('أتممت هذا الذكر: 2 من 2'), findsWidgets);
    expectNoLayoutException(tester, 'ربط السبحة');
  });
}
