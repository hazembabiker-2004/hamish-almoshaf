/// استقلال تمرير كل صفحة: تمرير صفحة لأسفل (القراء
/// مثلاً) لا ينزل بقية الصفحات، وكل صفحة تحتفظ بموضعها
/// وحدها عند العودة إليها، بمتحكم أساسي ودلو PageStorage
/// مستقلين لكل صفحة داخل الهيكل، وبلا مفتاح تخزين على
/// النطاق حتى لا تتشارك تمريرات الصفحة معرّفاً واحداً
/// فتتبادل المواضع عند إعادة بنائها.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/shell/page_scroll_scope.dart';

Widget _page(String label) {
  return ListView.builder(
    // المفتاح نفسه في الصفحتين عمداً: الاستقلال من دلو
    // كل صفحة ومتحكمها، لا من اختلاف اسم المفتاح.
    key: const PageStorageKey<String>('page-list'),
    itemExtent: 100,
    itemCount: 50,
    itemBuilder: (BuildContext context, int index) => Text('$label $index'),
  );
}

void main() {
  testWidgets('تمرير صفحة لأسفل لا ينزل الأخرى وموضعها يبقى لها',
      (WidgetTester tester) async {
    int shown = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Scaffold(
              body: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: Offstage(
                      offstage: shown != 0,
                      child: HamishPageScrollScope(
                        key: const ValueKey<String>('scroll-reciters'),
                        pageId: 'reciters',
                        child: _page('قارئ'),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Offstage(
                      offstage: shown != 1,
                      child: HamishPageScrollScope(
                        key: const ValueKey<String>('scroll-prayer'),
                        pageId: 'prayer',
                        child: _page('مواقيت'),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: Row(
                children: <Widget>[
                  TextButton(
                    onPressed: () => setState(() => shown = 0),
                    child: const Text('القراء'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => shown = 1),
                    child: const Text('المواقيت'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // متحكم ودلو مختلفان لكل صفحة رغم تشابه مفتاح القائمة.
    // سياق القائمة نفسها لا عناصرها: القائمة تضع نطاق
    // تمرير أساسي فارغاً فوق عناصرها.
    final BuildContext recitersContext =
        tester.element(find.byType(ListView).first);
    final BuildContext prayerContext = tester.element(
      find.byType(ListView, skipOffstage: false).last,
    );
    expect(
      PrimaryScrollController.of(recitersContext),
      isNot(same(PrimaryScrollController.of(prayerContext))),
    );
    expect(
      PageStorage.of(recitersContext),
      isNot(same(PageStorage.of(prayerContext))),
    );

    // مرّر القراء لأسفل كثيراً.
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final ScrollableState recitersScrollable =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    final double recitersOffset = recitersScrollable.position.pixels;
    expect(recitersOffset, greaterThan(300));

    // المواقيت تفتح من أولها، لا من موضع القراء.
    await tester.tap(find.text('المواقيت'));
    await tester.pumpAndSettle();
    final ScrollableState prayerScrollable =
        tester.state<ScrollableState>(find.byType(Scrollable).last);
    expect(prayerScrollable.position.pixels, 0);
    expect(find.text('مواقيت 0'), findsOneWidget);

    // والعودة إلى القراء تجد موضعها كما تركته وحده.
    await tester.tap(find.text('القراء'));
    await tester.pumpAndSettle();
    final ScrollableState recitersAgain =
        tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(recitersAgain.position.pixels, closeTo(recitersOffset, 1));
  });
}
