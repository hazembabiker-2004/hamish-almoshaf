/// اختبارات السبحة ثلاثية الأبعاد — مريم الوصول.
///
/// اللقطة الذهبية تُحفظ في `~/workspace/quran-app/tasbih-preview.png`
/// وتُقارن في كل تشغيل؛ لإعادة توليدها بعد تغيير مقصود:
///   flutter test --update-goldens test/tasbih_test.dart
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_painter.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/hamish_harness.dart';

Widget _tasbih({
  String dhikrText = 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
  int initialTarget = 33,
  int initialCount = 0,
  VoidCallback? onCompleted,
  ValueChanged<int>? onCountChanged,
}) {
  return SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: TasbihCounter(
      dhikrText: dhikrText,
      initialTarget: initialTarget,
      initialCount: initialCount,
      onCompleted: onCompleted,
      onCountChanged: onCountChanged,
    ),
  );
}

Finder _stagePaint() => find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is TasbihPainter,
    );

void main() {
  setUpAll(() async {
    await loadRealFontsFromAssets();
  });

  testWidgets('النقر على السبحة وزر العدّ المكتوب يعدّان معاً', (tester) async {
    final counts = <int>[];
    await pumpScreen(tester, _tasbih(onCountChanged: counts.add));
    expect(find.text('٠'), findsOneWidget);
    expect(find.textContaining('من ٣٣ · بقي'), findsOneWidget);

    await tester.tap(_stagePaint());
    await tester.pump();
    expect(find.text('١'), findsOneWidget);

    await tester.ensureVisible(find.text('عدّ مرة'));
    await tester.tap(find.text('عدّ مرة'));
    await tester.pump();
    expect(find.text('٢'), findsOneWidget);
    expect(counts, [1, 2]);
    expectNoLayoutException(tester, 'عدّ السبحة');
  });

  testWidgets('السحب يدير السبحة ويعدّ الخرز المتجاوز', (tester) async {
    await pumpScreen(tester, _tasbih());
    await tester.drag(_stagePaint(), const Offset(220, 0));
    await tester.pump();
    // سحب ٢٢٠ بكسل يتجاوز خرزات عدة، فالعدد أكبر من واحد قطعاً.
    expect(find.text('٠'), findsNothing);
    expect(find.text('١'), findsNothing);
    final painter =
        tester.widget<CustomPaint>(_stagePaint()).painter! as TasbihPainter;
    expect(painter.offset.abs(), greaterThan(TasbihPainter.stepAngle * 3));
  });

  testWidgets('أهداف ٣٣ و١٠٠ وحر تبدل الهدف وتصفّر العدّ', (tester) async {
    await pumpScreen(tester, _tasbih(initialTarget: 3));
    expect(find.text('هدف الذكر ٣ مرة'), findsOneWidget);
    expect(find.textContaining('من ٣ · بقي'), findsOneWidget);

    await tester.ensureVisible(find.text('الهدف ١٠٠ مرة'));
    await tester.tap(find.text('الهدف ١٠٠ مرة'));
    await tester.pump();
    expect(find.textContaining('من ١٠٠ · بقي'), findsOneWidget);
    expect(find.text('٠'), findsOneWidget);

    await tester.tap(find.text('حر بلا حد'));
    await tester.pump();
    expect(find.text('سبحة حرة — بلا حد'), findsOneWidget);
    expect(
        find.text('سبحة حرة — عدّ كما تشاء، بلا حد ولا قفل'), findsOneWidget);

    await tester.tap(find.text('الهدف ٣٣ مرة'));
    await tester.pump();
    expect(find.textContaining('من ٣٣ · بقي'), findsOneWidget);
  });

  testWidgets('ألوان الخرز مكتوبة الأسماء وتتبدل بالنقر', (tester) async {
    await pumpScreen(tester, _tasbih());
    for (final label in ['أخضر مسجدي', 'ذهبي مطفي', 'عاجي']) {
      expect(find.text(label), findsOneWidget);
    }

    // المعاينة الحية على السبحة نفسها: أثناء الذوبان (420ms)
    // يحمل المسرح اللونين القديم والجديد معاً، وبعد اكتماله
    // يبقى رسّام واحد باللون الجديد وحده.
    List<TasbihBeadColor> stageColors() => tester
        .widgetList<CustomPaint>(_stagePaint())
        .map((CustomPaint paint) => (paint.painter! as TasbihPainter).beadColor)
        .toList();

    await tester.ensureVisible(find.text('ذهبي مطفي'));
    await tester.tap(find.text('ذهبي مطفي'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      stageColors(),
      containsAll(<TasbihBeadColor>[
        TasbihBeadColor.green,
        TasbihBeadColor.gold,
      ]),
      reason: 'لون الخرز لا يذوب حياً على السبحة نفسها',
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(stageColors(), <TasbihBeadColor>[TasbihBeadColor.gold]);

    await tester.ensureVisible(find.text('عاجي'));
    await tester.tap(find.text('عاجي'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      stageColors(),
      containsAll(<TasbihBeadColor>[
        TasbihBeadColor.gold,
        TasbihBeadColor.ivory,
      ]),
      reason: 'لون الخرز لا يذوب حياً على السبحة نفسها',
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(stageColors(), <TasbihBeadColor>[TasbihBeadColor.ivory]);
  });

  testWidgets('الإتمام يقفل العدّ ثم ينتقل تلقائياً للذكر التالي',
      (tester) async {
    var completed = 0;
    await pumpScreen(
      tester,
      _tasbih(initialTarget: 3, onCompleted: () => completed++),
    );
    await tester.ensureVisible(find.text('عدّ مرة'));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('عدّ مرة'));
      await tester.pump();
    }
    expect(find.text('أتممت الذكر — تقبل الله'), findsWidgets);
    expect(completed, 0);
    // العدّ مقفل أثناء مهلة الإتمام فلا يتجاوز الهدف.
    await tester.tap(_stagePaint(), warnIfMissed: false);
    await tester.pump();
    expect(find.text('٣'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    expect(completed, 1);
    expect(find.text('٠'), findsOneWidget);
  });

  testWidgets('بلا انتقال تلقائي تبقى حالة الإتمام وزر البدء من جديد',
      (tester) async {
    await pumpScreen(tester, _tasbih(initialTarget: 2));
    await tester.ensureVisible(find.text('عدّ مرة'));
    await tester.tap(find.text('عدّ مرة'));
    await tester.pump();
    await tester.tap(find.text('عدّ مرة'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('٢'), findsOneWidget);
    await tester.ensureVisible(find.text('أتممت الذكر — ابدأ العدّ من جديد'));
    await tester.tap(find.text('أتممت الذكر — ابدأ العدّ من جديد'));
    await tester.pump();
    expect(find.text('٠'), findsOneWidget);
  });

  testWidgets('التصفير يطلب تأكيداً قبل فقدان العدد', (tester) async {
    await pumpScreen(tester, _tasbih(initialCount: 5));
    expect(find.text('٥'), findsOneWidget);
    // زر التصفير في صف الأفعال الثلاثة اسمه «تصفير»،
    // والتأكيد وحده يحمل السؤال الكامل قبل فقدان العدد.
    await tester.ensureVisible(find.text('تصفير'));
    await tester.tap(find.text('تصفير'));
    await tester.pumpAndSettle();
    expect(find.text('تصفير العدّاد؟'), findsOneWidget);
    expect(
      find.text('عددك الآن ٥، وسيعود إلى صفر. هل أنت متأكد؟'),
      findsOneWidget,
    );
    expect(find.text('٥'), findsWidgets,
        reason: 'العدد فُقد قبل تأكيد التصفير');
    await tester.tap(find.text('إبقاء العدد'));
    await tester.pumpAndSettle();
    expect(find.text('٥'), findsOneWidget);

    await tester.ensureVisible(find.text('تصفير'));
    await tester.tap(find.text('تصفير'));
    await tester.pumpAndSettle();
    expect(find.text('تصفير العدّاد؟'), findsOneWidget);
    await tester.tap(find.text('نعم، صفّر'));
    await tester.pumpAndSettle();
    expect(find.text('٠'), findsOneWidget);
  });

  testWidgets('تقليل الحركة يجعل الدوران قفزة ثابتة فورية', (tester) async {
    await pumpScreen(tester, _tasbih(), disableAnimations: true);
    await tester.tap(_stagePaint());
    await tester.pump();
    final painter =
        tester.widget<CustomPaint>(_stagePaint()).painter! as TasbihPainter;
    expect(painter.offset, closeTo(TasbihPainter.stepAngle, 0.0001));
    expect(painter.sway, 0);
  });

  testWidgets('تجاوب ٢٨٠ و٣٩٠ و١٤٤٠ وخط ٢٠٠٪ بلا فيض', (tester) async {
    for (final size in [
      const Size(280, 640),
      const Size(390, 844),
      const Size(1440, 900),
    ]) {
      await pumpScreen(tester, _tasbih(), size: size);
      await tester.pump();
      expectNoLayoutException(tester, 'سبحة بعرض ${size.width}');
      expect(find.text('عدّ مرة'), findsOneWidget);
    }
    await pumpScreen(
      tester,
      _tasbih(),
      size: const Size(360, 800),
      textScale: 2,
    );
    await tester.pump();
    expectNoLayoutException(tester, 'سبحة بخط ٢٠٠٪');
    expect(find.textContaining('من ٣٣ · بقي'), findsOneWidget);
  });

  testWidgets('نص ذكر طويل كامل فوق السبحة بحجمها الكامل', (tester) async {
    await pumpScreen(tester, _tasbih());
    await tester.pump();
    final Size shortStageSize = tester.getSize(_stagePaint());

    final String longDhikr = List<String>.filled(
      12,
      'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ لَا تَأْخُذُهُ '
      'سِنَةٌ وَلَا نَوْمٌ',
    ).join(' ');
    await pumpScreen(tester, _tasbih(dhikrText: longDhikr));
    await tester.pump();
    // النص كاملاً في حوضه: لا قص ولا تمرير داخل صندوق ضيق،
    // والصفحة نفسها تتمّرر والسبحة تحته بحجمها الكامل نفسه.
    expect(find.text(longDhikr), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TasbihCounter),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
    expect(tester.getSize(_stagePaint()), shortStageSize);
    expectNoLayoutException(tester, 'سبحة بذكر طويل');
  });

  testWidgets('ثماني وضعيات منها قلبية ولانهائية وشاهد جانبي وتحفظ',
      (tester) async {
    expect(TasbihPosture.values, hasLength(8));
    expect(
      TasbihPosture.values.map((TasbihPosture p) => p.label).toSet(),
      hasLength(8),
    );
    await pumpScreen(tester, _tasbih());
    await tester.ensureVisible(find.text('وضعية السبحة وشكلها واتجاهها'));
    await tester.tap(find.text('وضعية السبحة وشكلها واتجاهها'));
    await tester.pump(const Duration(milliseconds: 600));

    for (final String label in <String>[
      'متدلّية',
      'دائرية',
      'أفقية واسعة',
      'معلّقة من الأعلى',
      'مائلة',
      'قلبية',
      'لانهائية',
      'شاهد جانبي',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'وضعية $label غائبة');
    }
    // لا ميلان جهاز بعد اليوم: لا مفتاح ولا ذكر له في الواجهة.
    expect(find.text('التفاعل مع ميلان الجهاز'), findsNothing);
    expect(find.textContaining('ميّل هاتفك'), findsNothing);

    Future<void> choose(String label, TasbihPosture posture) async {
      await tester.ensureVisible(find.text(label));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(label));
      // إطارات صغيرة كالجهاز حتى يستقر تموّج الوضعية كاملاً.
      for (var i = 0; i < 75; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final TasbihPainter painter =
          tester.widget<CustomPaint>(_stagePaint()).painter! as TasbihPainter;
      expect(painter.posture, posture, reason: 'وضعية $label لم تطبق');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('tasbih.style.posture'), posture.name,
          reason: 'وضعية $label لم تحفظ');
      expectNoLayoutException(tester, 'وضعية $label');
    }

    await choose('قلبية', TasbihPosture.heart);
    await choose('لانهائية', TasbihPosture.infinity);
    await choose('شاهد جانبي', TasbihPosture.sideShahid);
  });

  testWidgets('لقطة السبحة الذهبية للمعاينة', (tester) async {
    await pumpScreen(
      tester,
      ColoredBox(
        color: AppColors.paperWarm,
        child: const Padding(
          padding: const EdgeInsets.all(16),
          child: const TasbihCounter(
            dhikrText: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
            initialTarget: 33,
            initialCount: 7,
          ),
        ),
      ),
      // منطقة نص الذكر صارت ثابتة الارتفاع (ثلاثة أسطر) فلا
      // يحرك طوله السبحة؛ الإطار ارتفع لتظهر كاملة بلا قص.
      size: const Size(430, 1300),
      disableAnimations: true,
    );
    // إطارات حتى يستقر تحميل النمط المحفوظ وذوبان لون
    // الخرز على المسرح، فتلتقط اللقطة السبحة كاملة لا
    // إطاراً وسيطاً منها.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(_stagePaint(), findsOneWidget);
    // المسرح بحجم السبحة الكامل فعلاً: رسّام بحجم صفر
    // يعني خرزاً غائباً عن الشاشة، ولا تُعتمد لقطة بلا سبحة.
    final Size stageSize = tester.getSize(_stagePaint());
    expect(stageSize.width, greaterThan(300),
        reason: 'مسرح السبحة بلا عرض: $stageSize');
    expect(stageSize.height, greaterThan(300),
        reason: 'مسرح السبحة بلا ارتفاع: $stageSize');
    expectNoLayoutException(tester, 'لقطة السبحة');
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../tasbih-preview.png'),
    );
  });
}
