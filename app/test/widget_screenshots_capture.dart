/// التقاط صور الودجتات الأحد عشر كبيرة منفصلة من معاينة
/// الإعدادات الحقيقية بصورها المرخصة وخطوطها الحقيقية،
/// بلا شريط DEBUG وبلا خلفية حول الودجت.
/// لا يدخل البوابات المعتادة؛ يشغَّل صراحة:
///   flutter test test/widget_screenshots_capture.dart --update-goldens
/// ويكتب في ../play/widget-0.4.1/NN-<key>.png
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/settings/widgets/widgets_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

const List<(String, String)> _widgets = <(String, String)>[
  ('01', 'prayer'),
  ('02', 'prayer_card'),
  ('03', 'nabawi'),
  ('04', 'prayer_glass'),
  ('05', 'date'),
  ('06', 'wird'),
  ('07', 'dhikr'),
  ('08', 'recitation'),
  ('09', 'ayah'),
  ('10', 'qibla'),
  ('11', 'ramadan'),
];

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });
  testWidgets('صور الودجتات الأحد عشر كبيرة منفصلة',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: const Scaffold(
          body: SingleChildScrollView(child: WidgetsSection()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final Finder previews = find.byWidgetPredicate(
      (Widget w) => w.runtimeType.toString() == '_WidgetPreview',
    );
    expect(previews, findsNWidgets(11));
    for (int i = 0; i < _widgets.length; i++) {
      final RenderBox box =
          tester.element(previews.at(i)).renderObject! as RenderBox;
      final ScrollableState scrollable =
          Scrollable.of(tester.element(previews.at(i)));
      final double target =
          scrollable.position.pixels + box.localToGlobal(Offset.zero).dy - 40;
      scrollable.position.jumpTo(
        target.clamp(0, scrollable.position.maxScrollExtent),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await expectLater(
        previews.at(i),
        matchesGoldenFile(
          '../../play/widget-0.4.1/${_widgets[i].$1}-${_widgets[i].$2}.png',
        ),
      );
    }
  });
}
