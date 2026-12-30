/// لقطات ذهبية لليوم والقراء والإعدادات بمقاس هاتف.
///
/// التوليد (بعد دمج الشاشات والخطوط، ومراجعة بصرية قبل الاعتماد):
///   flutter test --update-goldens test/golden_screens_test.dart
/// ثم تُحفظ الصور في test/goldens/ وتقارن في كل تشغيل لاحق.
/// الخطوط الحقيقية تُحمَّل من assets إن توفرت؛ إن غابت، اللقطة
/// بخط الاختبار الافتراضي ويجب إعادة توليدها بعد وصول الخطوط.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/home/today_screen.dart';
import 'package:hamish_almushaf/features/reciters/reciters_screen.dart';
import 'package:hamish_almushaf/features/settings/settings_screen.dart';

import 'helpers/hamish_harness.dart';

void main() {
  setUpAll(() async {
    // صفر يعني الخطوط لم تصل بعد؛ اللقطات عندها مؤقتة وتُعاد بعد وصولها.
    await loadRealFontsFromAssets();
    // قناة أحداث المشغل الأصلية غير موجودة في الاختبار؛ بلا
    // معالج وهمي يرمي تفعيلها MissingPlugin في لقطة القراء.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('app.hamishalmushaf.quran/audio_events'),
      MockStreamHandler.inline(onListen: (Object? arguments, Object? sink) {}),
    );
  });

  const phone = Size(390, 844);

  Future<void> golden(
    WidgetTester tester,
    Widget screen,
    String fileName, {
    Size size = phone,
  }) async {
    await pumpScreen(
      tester,
      screen,
      size: size,
      disableAnimations: true,
    );
    await settleLoading(tester);
    // صور القراء المرخصة أصول حقيقية تحمل بزمن حقيقي لا وهمي،
    // فانتظرها قبل اللقطة وإلا ظهرت البطاقة فارغة.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 400)),
    );
    // لحظة ثابتة بعد Loading لتجميد Slide في صورته الأولى قدر الإمكان.
    await tester.pump(const Duration(milliseconds: 120));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/$fileName'),
    );
  }

  testWidgets('لقطة اليوم — هاتف', (tester) async {
    // إطار أقصر عمداً: بطاقة الصلاة القادمة أسفله تتغير كل
    // دقيقة (المتبقي) فلا تصلح في لقطة ذهبية ثابتة، وتختبر
    // نصياً في اختبارات اليوم والمواقيت.
    await golden(
      tester,
      TodayScreen(onOpenReciters: () {}, onOpenSettings: () {}),
      'today_phone.png',
      size: const Size(390, 740),
    );
  });

  testWidgets('لقطة القراء — هاتف', (tester) async {
    await golden(tester, const RecitersScreen(), 'reciters_phone.png');
  });

  testWidgets('لقطة الإعدادات — هاتف', (tester) async {
    await golden(
      tester,
      SettingsScreen(onBack: () {}),
      'settings_phone.png',
    );
  });
}
