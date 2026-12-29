import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart';

Future<void> _loadFont(String family, String path) async {
  final FontLoader loader = FontLoader(family)
    ..addFont(
      File(path).readAsBytes().then(
            (List<int> bytes) =>
                ByteData.view(Uint8List.fromList(bytes).buffer),
          ),
    );
  await loader.load();
}

void main() {
  testWidgets('صورة بوصلة القبلة بالكعبة ثلاثية الأبعاد', (tester) async {
    await tester.runAsync(() async {
      await _loadFont(
        'IBMPlexSansArabic',
        'assets/fonts/IBMPlexSansArabic-Bold.ttf',
      );
      await _loadFont('Amiri', 'assets/fonts/Amiri-Bold.ttf');
    });
    tester.view.physicalSize = const Size(1170, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget labelled(String label, double? heading) => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            QiblaCompass(
              degrees: 48,
              directionName: 'شمال شرقي',
              headingDegrees: heading,
              size: 330,
            ),
            const SizedBox(height: 14),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ],
        );
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.paper,
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  labelled('القبلة يمينك ٤٠ درجة', 8),
                  labelled('تستقبل القبلة الآن', 48),
                  labelled('القبلة يسارك ٤٠ درجة', 88),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    // دع حركة الدخول وتنعيم الإبرة يستقران قبل الصورة.
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 1600));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/qibla_kaaba_3d.png'),
    );
  });
}
