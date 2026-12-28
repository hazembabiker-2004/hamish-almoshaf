/// اختبار اسم «هامش المصحف» بخط الرقعة (Aref Ruqaa) في مواضعه الأربعة:
/// الإنترو، هيدر «اليوم»، بطاقة «عن التطبيق»، وLoading الصفحة.
///
/// سبب القص المشخَّص: مقاييس الخط الطبيعية (hhea/OS2) صعود 1.221em
/// ونزول 0.244em وفجوة سطر 0.098em، أي ارتفاع سطر طبيعي 1.563em،
/// وذيول الميم والحاء في الاسم تنزل نحو 0.35em تحت خط الأساس بينما
/// نقاط الشين والفاء وألف اللام تصعد فوقه. الارتفاعات القديمة
/// (1.4–1.55) أصغر من الطبيعي فتضغط صندوق السطر، فيقصّ ClipRect
/// الإنترو الذيل، وتتداخل الذيول مع السطر التالي في بقية المواضع،
/// وبلا FittedBox يلتف الاسم سطرين أو يُحذف بنقاط حذف عند العرض
/// الضيق أو خط نظام 200%.
///
/// وضع الالتقاط (لقطات قبل/بعد في ../ruqaa-fix):
///   flutter test --dart-define=RUQAA_PHASE=before test/ruqaa_name_test.dart
///   flutter test --dart-define=RUQAA_PHASE=after  test/ruqaa_name_test.dart
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/intro/intro_screen.dart';
import 'package:hamish_almushaf/features/settings/widgets/about_card.dart';

import 'helpers/hamish_harness.dart';

const String _phase = String.fromEnvironment('RUQAA_PHASE');
const String _name = 'هامش المصحف';
const List<double> _widths = <double>[280, 360, 412, 768];
const List<double> _scales = <double>[1, 2];

Widget _screenFor(String place) {
  switch (place) {
    case 'intro':
      return IntroScreen(full: true, onFinished: () {});
    case 'today':
      return TodayScreen(onOpenReciters: () {}, onOpenSettings: () {});
    case 'about':
      return const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: AboutCard(),
      );
    case 'loading':
      return const PageLoading(pageName: 'المصحف');
    default:
      throw ArgumentError(place);
  }
}

const List<String> _places = <String>['intro', 'today', 'about', 'loading'];

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final RenderRepaintBoundary boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final ByteData? bytes = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    final Directory dir = Directory('../ruqaa-fix/$_phase');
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
  });

  test('مقاييس سطر الرقعة: العرض والصعود والنزول عند ارتفاعات المواضع', () {
    for (final double height in <double>[1.4, 1.5, 1.55, 1.9]) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: _name,
          style: TextStyle(
            fontFamily: 'ArefRuqaa',
            fontSize: 40,
            height: height,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.rtl,
        maxLines: 1,
      )..layout();
      final LineMetrics line = painter.computeLineMetrics().single;
      // ignore: avoid_print
      print(
        'RUQAA height=$height width=${painter.width.toStringAsFixed(1)} '
        'emWidth=${(painter.width / 40).toStringAsFixed(2)} '
        'boxH=${painter.height.toStringAsFixed(1)} '
        'ascent=${line.ascent.toStringAsFixed(1)} '
        'descent=${line.descent.toStringAsFixed(1)} '
        'baseline=${line.baseline.toStringAsFixed(1)} '
        'belowBaseline=${(painter.height - line.baseline).toStringAsFixed(1)}',
      );
      painter.dispose();
    }
  });

  for (final String place in _places) {
    for (final double width in _widths) {
      for (final double scale in _scales) {
        testWidgets(
          'الاسم كامل: $place عرض $width خط ${scale}x',
          (WidgetTester tester) async {
            final GlobalKey boundaryKey = GlobalKey();
            await pumpScreen(
              tester,
              RepaintBoundary(
                key: boundaryKey,
                child: ColoredBox(
                  color: const Color(0xFFFFF8E6),
                  child: _screenFor(place),
                ),
              ),
              size: Size(width, width >= 768 ? 900 : 720),
              textScale: scale,
              disableAnimations: true,
            );
            await tester.pump(const Duration(milliseconds: 120));

            final Finder nameFinder = find.text(_name);
            expect(nameFinder, findsWidgets, reason: 'الاسم غائب في $place');
            final Element element = nameFinder.evaluate().first;
            final Text text = element.widget as Text;
            final Rect rect = tester.getRect(nameFinder.first);
            final Object? exception = tester.takeException();
            // ignore: avoid_print
            print(
              'RUQAA $place w=$width s=$scale rect=$rect '
              'fontSize=${text.style?.fontSize} height=${text.style?.height} '
              'overflow=${text.overflow} maxLines=${text.maxLines} '
              'exception=$exception',
            );

            if (_phase.isNotEmpty) {
              await _capture(
                tester,
                boundaryKey,
                '$place-${width.toInt()}-s${scale.toInt()}.png',
              );
              return;
            }

            expect(exception, isNull, reason: 'استثناء تخطيط في $place');
            // بلا حذف بنقاط أبداً. الإنترو سطر واحد كما اعتمد،
            // وبقية المواضع تلتف عند خط النظام المكبر بدل تصغير
            // قسري يلغي التكبير (مراجعة الوصول ع-9).
            if (place == 'intro') {
              expect(text.maxLines, 1,
                  reason: 'الاسم ليس سطراً واحداً في $place');
              expect(text.softWrap, isFalse, reason: 'الاسم قد يلتف في $place');
            }
            expect(
              text.overflow,
              isNot(TextOverflow.ellipsis),
              reason: 'الاسم معرّض للحذف بنقاط في $place',
            );
            // صندوق السطر لا يقل عن الارتفاع الطبيعي للخط (1.563em)
            // بهامش أمان لذيول الميم والحاء ونقاط الشين والفاء.
            expect(
              text.style?.height,
              greaterThanOrEqualTo(1.9),
              reason: 'ارتفاع سطر الرقعة يضغط الذيول في $place',
            );
            expect(
              text.strutStyle?.forceStrutHeight,
              isTrue,
              reason: 'لا strut قسري يحفظ ارتفاع السطر في $place',
            );
            // الإنترو وحده FittedBox كما اعتمد؛ بقية المواضع بلا
            // تصغير قسري، وحشوة حول الاسم تحمي حواف الحروف.
            expect(
              find.ancestor(
                  of: nameFinder.first, matching: find.byType(FittedBox)),
              place == 'intro' ? findsWidgets : findsNothing,
              reason: 'FittedBox على الاسم في $place',
            );
            expect(
              find.ancestor(
                  of: nameFinder.first, matching: find.byType(Padding)),
              findsWidgets,
              reason: 'لا حشوة أمان حول الاسم في $place',
            );
            // الاسم داخل حدود الشاشة أفقياً بالكامل.
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
            expect(rect.top, greaterThanOrEqualTo(0));
          },
        );
      }
    }
  }
}
