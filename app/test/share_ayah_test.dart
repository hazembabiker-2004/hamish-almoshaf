/// اختبارات «مشاركة الآية صورة» — يوسف التفاعل.
///
/// تغطي بطاقة الآية بمقاساتها وخلفياتها وتباينها وحساب خطها
/// الأميري، والتقاطها PNG بعرض 1080، ولوح الاختيار بأزراره
/// المكتوبة بارتفاع 56 على الأقل، وعقد MethodChannel للحفظ في
/// ذاكرة الهاتف العامة والمشاركة الأصلية بتنفيذ وهمي وبقناة
/// محقونة، وصدق الرسائل عند غياب التنفيذ الأصلي بعد.
///
/// لقطات معاينة البطاقة (تكتب في ../share-ayah-preview):
///   flutter test --dart-define=SHARE_AYAH_PREVIEW=1 \
///     test/share_ayah_test.dart
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah.dart';

import 'helpers/hamish_harness.dart';

const bool _writePreview = String.fromEnvironment('SHARE_AYAH_PREVIEW') == '1';

const Surah _ikhlas = Surah(
  id: 112,
  ayahCount: 4,
  startAyahId: 6222,
  nameAr: 'الإخلاص',
  nameTranslit: 'Al-Ikhlaas',
  nameEn: 'The Sincerity',
  revelationType: RevelationType.meccan,
  revelationOrder: 22,
  rukuCount: 1,
);

const Ayah _ikhlasOne = Ayah(
  id: 6222,
  surahId: 112,
  ayahNo: 1,
  textUthmani: 'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
  juz: 30,
  hizbQuarter: 240,
  manzil: 7,
  ruku: 556,
  page: 604,
  sajdahType: null,
);

/// نص أطول من أطول آية لاختبار حد الاتساع وحده، لا يعرض على
/// أنه آية: لا يتسع للمربع ولا للطولي بخط مقروء ويتسع للقصصي.
final String _longText = 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ ' * 90;

Ayah _ayahWithText(String text) {
  return Ayah(
    id: 1,
    surahId: 112,
    ayahNo: 1,
    textUthmani: text,
    juz: 30,
    hizbQuarter: 240,
    manzil: 7,
    ruku: 556,
    page: 604,
    sajdahType: null,
  );
}

/// نسبة تباين لونين بمعادلة WCAG.
double _contrast(Color a, Color b) {
  double luminance(Color color) {
    double channel(double value) {
      return value <= 0.03928
          ? value / 12.92
          : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  final double la = luminance(a);
  final double lb = luminance(b);
  final double lighter = math.max(la, lb);
  final double darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

/// أبعاد PNG من ترويسة IHDR.
Size _pngSize(Uint8List bytes) {
  final ByteData data = ByteData.sublistView(bytes);
  return Size(
    data.getUint32(16).toDouble(),
    data.getUint32(20).toDouble(),
  );
}

bool _isPng(Uint8List bytes) {
  const List<int> signature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
  if (bytes.length < signature.length) {
    return false;
  }
  for (int i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) {
      return false;
    }
  }
  return true;
}

/// تنفيذ وهمي لمنصة الحفظ والمشاركة يسجل ما وصله.
final class _FakePlatform implements ShareAyahPlatform {
  String? savedFileName;
  Uint8List? savedBytes;
  String? sharedFileName;
  Uint8List? sharedBytes;
  String? sharedTitle;
  String? sharedText;
  ShareAyahException? failure;

  @override
  Future<ShareAyahSaveResult> saveImage({
    required String fileName,
    required Uint8List pngBytes,
  }) async {
    final ShareAyahException? error = failure;
    if (error != null) {
      throw error;
    }
    savedFileName = fileName;
    savedBytes = pngBytes;
    return ShareAyahSaveResult(
      uri: 'content://media/external/images/media/1',
      displayPath: 'Pictures/هامش المصحف',
      sizeBytes: pngBytes.length,
    );
  }

  @override
  Future<bool> shareImage({
    required String fileName,
    required Uint8List pngBytes,
    required String chooserTitle,
    required String text,
  }) async {
    final ShareAyahException? error = failure;
    if (error != null) {
      throw error;
    }
    sharedFileName = fileName;
    sharedBytes = pngBytes;
    sharedTitle = chooserTitle;
    sharedText = text;
    return true;
  }
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required AyahImageFormat format,
  required AyahCardPalette palette,
  Ayah ayah = _ikhlasOne,
  GlobalKey? boundaryKey,
}) async {
  await pumpScreen(
    tester,
    Center(
      child: FittedBox(
        fit: BoxFit.contain,
        child: RepaintBoundary(
          key: boundaryKey,
          child: AyahImageCard(
            surah: _ikhlas,
            ayah: ayah,
            format: format,
            palette: palette,
          ),
        ),
      ),
    ),
    size: const Size(390, 844),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    final int loaded = await loadRealFontsFromAssets();
    expect(loaded, greaterThan(0), reason: 'الخطوط الحقيقية غير محملة');
  });

  group('مقاسات البطاقة وخلفياتها', () {
    test('ثلاثة مقاسات بعرض صورة 1080', () {
      expect(AyahImageFormat.square.imageSize, const Size(1080, 1080));
      expect(AyahImageFormat.portrait.imageSize, const Size(1080, 1350));
      expect(AyahImageFormat.story.imageSize, const Size(1080, 1920));
    });

    test('خلفيتان فاتحتان وداكنتان بتباين قوي', () {
      final List<AyahCardPalette> light = AyahCardPalette.values
          .where((AyahCardPalette p) => !p.isDark)
          .toList();
      final List<AyahCardPalette> dark = AyahCardPalette.values
          .where((AyahCardPalette p) => p.isDark)
          .toList();
      expect(light.length, 2);
      expect(dark.length, 2);
      for (final AyahCardPalette palette in AyahCardPalette.values) {
        expect(
          _contrast(palette.text, palette.inner),
          greaterThanOrEqualTo(7),
          reason: 'تباين نص الآية في ${palette.label}',
        );
        expect(
          _contrast(palette.secondary, palette.inner),
          greaterThanOrEqualTo(4.5),
          reason: 'تباين النسبة في ${palette.label}',
        );
      }
    });
  });

  group('حساب خط الآية الأميري', () {
    test('الآية القصيرة بخط كبير والطويلة بخط أصغر', () {
      final AyahCardFit short =
          AyahCardLayout.fit(_ikhlasOne.textUthmani, AyahImageFormat.square);
      final AyahCardFit medium = AyahCardLayout.fit(
        _ikhlasOne.textUthmani * 12,
        AyahImageFormat.square,
      );
      expect(short.fits, isTrue);
      expect(short.fontSize, AyahImageFormat.square.maxFontSize);
      expect(medium.fits, isTrue);
      expect(medium.fontSize, lessThan(short.fontSize));
      expect(
        medium.fontSize,
        greaterThanOrEqualTo(AyahCardLayout.minFontSize),
      );
    });

    test('النص الأطول من أطول آية لا يتسع للمربع ويتسع للقصصي', () {
      expect(
        AyahCardLayout.fit(_longText, AyahImageFormat.square).fits,
        isFalse,
      );
      expect(
        AyahCardLayout.fit(_longText, AyahImageFormat.portrait).fits,
        isFalse,
      );
      final AyahCardFit story =
          AyahCardLayout.fit(_longText, AyahImageFormat.story);
      expect(story.fits, isTrue);
      expect(story.fontSize, greaterThanOrEqualTo(AyahCardLayout.minFontSize));
    });
  });

  group('بطاقة الآية', () {
    for (final AyahImageFormat format in AyahImageFormat.values) {
      testWidgets('ترسم كاملة بمقاس ${format.label}', (tester) async {
        await _pumpCard(
          tester,
          format: format,
          palette: AyahCardPalette.paper,
        );
        expectNoLayoutException(tester, 'بطاقة ${format.label}');
        expect(find.text(_ikhlasOne.textUthmani), findsOneWidget);
        expect(find.text('سورة الإخلاص'), findsOneWidget);
        expect(find.text('سورة الإخلاص · الآية 1'), findsOneWidget);
        expect(find.text('نص القرآن الكريم: مشروع تنزيل'), findsOneWidget);
        expect(find.text('هامش المصحف'), findsOneWidget);
        final Size cardSize = tester.getSize(find.byType(AyahImageCard));
        expect(cardSize, format.designSize);
      });
    }

    testWidgets('الآية بالأميري واسم التطبيق بالرقعة كاملاً', (tester) async {
      await _pumpCard(
        tester,
        format: AyahImageFormat.square,
        palette: AyahCardPalette.mosque,
      );
      final Text ayahText =
          tester.widget<Text>(find.text(_ikhlasOne.textUthmani));
      expect(ayahText.style?.fontFamily, 'Amiri');
      final Text appName = tester.widget<Text>(find.text('هامش المصحف'));
      expect(appName.style?.fontFamily, 'ArefRuqaa');
      expect(appName.style?.height, greaterThanOrEqualTo(1.75));
      expect(appName.maxLines, 1);
      expect(appName.softWrap, isFalse);
      expect(appName.overflow, isNot(TextOverflow.ellipsis));
      final Size nameSize = tester.getSize(find.text('هامش المصحف'));
      expect(nameSize.width, lessThan(AyahImageFormat.designWidth));
    });

    testWidgets('التقاط PNG بأبعاد الصورة النهائية في كل مقاس', (tester) async {
      for (final AyahImageFormat format in AyahImageFormat.values) {
        final GlobalKey boundaryKey = GlobalKey();
        await _pumpCard(
          tester,
          format: format,
          palette: AyahCardPalette.ink,
          boundaryKey: boundaryKey,
        );
        final Uint8List png = await tester.runAsync(
              () => captureShareAyahPng(boundaryKey),
            ) ??
            Uint8List(0);
        expect(_isPng(png), isTrue, reason: 'توقيع PNG في ${format.label}');
        expect(_pngSize(png), format.imageSize);
        expect(png.length, greaterThan(10000));
      }
    });

    testWidgets('لقطات معاينة البطاقة عند طلبها', (tester) async {
      if (!_writePreview) {
        return;
      }
      const List<(AyahImageFormat, AyahCardPalette, String)> previews =
          <(AyahImageFormat, AyahCardPalette, String)>[
        (AyahImageFormat.square, AyahCardPalette.paper, 'square-paper.png'),
        (
          AyahImageFormat.portrait,
          AyahCardPalette.mosque,
          'portrait-mosque.png'
        ),
        (AyahImageFormat.story, AyahCardPalette.ink, 'story-ink.png'),
        (AyahImageFormat.square, AyahCardPalette.mist, 'square-mist.png'),
      ];
      for (final (AyahImageFormat format, AyahCardPalette palette, String name)
          in previews) {
        final GlobalKey boundaryKey = GlobalKey();
        await _pumpCard(
          tester,
          format: format,
          palette: palette,
          boundaryKey: boundaryKey,
        );
        final Uint8List png = await tester.runAsync(
              () => captureShareAyahPng(boundaryKey),
            ) ??
            Uint8List(0);
        await tester.runAsync(() async {
          final Directory dir = Directory('../share-ayah-preview');
          await dir.create(recursive: true);
          await File('${dir.path}/$name').writeAsBytes(png);
        });
        expect(_pngSize(png), format.imageSize);
      }
    });
  });

  group('لوح مشاركة الآية صورة', () {
    testWidgets('أزرار مكتوبة بارتفاع 56 واختيار معلن', (tester) async {
      await pumpScreen(
        tester,
        ShareAyahSheet(
          surah: _ikhlas,
          ayah: _ikhlasOne,
          platform: _FakePlatform(),
        ),
      );
      await tester.pump();
      expectNoLayoutException(tester, 'لوح المشاركة');
      expect(find.text('مشاركة الآية صورة'), findsOneWidget);
      expect(find.text('المقاس'), findsOneWidget);
      expect(find.text('الخلفية'), findsOneWidget);
      for (final String label in <String>[
        'مربعة',
        'طولية',
        'قصصية طولية',
        'ورق المصحف',
        'ضباب ذهبي',
        'أخضر مسجدي',
        'حبر ليلي',
        'حفظ في ذاكرة الهاتف',
        'مشاركة الصورة',
        'إغلاق',
      ]) {
        expect(find.text(label), findsOneWidget, reason: 'زر $label');
      }
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(56),
      );
      expect(
        tester.getSize(find.byType(OutlinedButton)).height,
        greaterThanOrEqualTo(56),
      );
      expect(
        tester
            .getSize(find.bySemanticsLabel('مربعة، 1080×1080، المختارة'))
            .height,
        greaterThanOrEqualTo(56),
      );
      expect(
        tester
            .getSize(find.bySemanticsLabel('ورق المصحف، فاتحة، المختارة'))
            .height,
        greaterThanOrEqualTo(56),
      );
    });

    testWidgets('تغيير المقاس والخلفية يحدث المعاينة والاختيار',
        (tester) async {
      await pumpScreen(
        tester,
        ShareAyahSheet(
          surah: _ikhlas,
          ayah: _ikhlasOne,
          platform: _FakePlatform(),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('طولية'));
      await tester.pump();
      expect(
        find.bySemanticsLabel('طولية، 1080×1350، المختارة'),
        findsOneWidget,
      );
      AyahImageCard card =
          tester.widget<AyahImageCard>(find.byType(AyahImageCard));
      expect(card.format, AyahImageFormat.portrait);
      await tester.ensureVisible(find.text('أخضر مسجدي'));
      await tester.pump();
      await tester.tap(find.text('أخضر مسجدي'));
      await tester.pump();
      card = tester.widget<AyahImageCard>(find.byType(AyahImageCard));
      expect(card.palette, AyahCardPalette.mosque);
      expectNoLayoutException(tester, 'بعد تغيير المقاس والخلفية');
    });

    testWidgets('الحفظ يرسل PNG واسم ملف ويعلن موضعه', (tester) async {
      final _FakePlatform platform = _FakePlatform();
      await pumpScreen(
        tester,
        ShareAyahSheet(surah: _ikhlas, ayah: _ikhlasOne, platform: platform),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('حفظ في ذاكرة الهاتف'));
      await tester.pump();
      await tester.tap(find.text('حفظ في ذاكرة الهاتف'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      expect(platform.savedFileName, 'hamish-ayah-112-1-square-paper.png');
      expect(platform.savedBytes, isNotNull);
      expect(_isPng(platform.savedBytes!), isTrue);
      expect(_pngSize(platform.savedBytes!), const Size(1080, 1080));
      expect(
        find.textContaining('حفظت الصورة في Pictures/هامش المصحف'),
        findsOneWidget,
      );
    });

    testWidgets('المشاركة ترسل PNG ونص النسبة وتعلن فتحها', (tester) async {
      final _FakePlatform platform = _FakePlatform();
      await pumpScreen(
        tester,
        ShareAyahSheet(surah: _ikhlas, ayah: _ikhlasOne, platform: platform),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('مشاركة الصورة'));
      await tester.pump();
      await tester.tap(find.text('مشاركة الصورة'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      expect(platform.sharedFileName, 'hamish-ayah-112-1-square-paper.png');
      expect(_isPng(platform.sharedBytes!), isTrue);
      expect(platform.sharedTitle, 'مشاركة الآية صورة');
      expect(platform.sharedText, contains(_ikhlasOne.textUthmani));
      expect(platform.sharedText, contains('سورة الإخلاص، الآية 1'));
      expect(platform.sharedText, contains('مشروع تنزيل، https://tanzil.net'));
      expect(find.textContaining('فتحت مشاركة الصورة'), findsOneWidget);
    });

    testWidgets('خطأ المنصة يعرض رسالته الصادقة', (tester) async {
      final _FakePlatform platform = _FakePlatform()
        ..failure = const ShareAyahException(
          'لم يمنح الإذن اللازم لحفظ الصورة في ذاكرة الهاتف.',
          code: 'permission_denied',
        );
      await pumpScreen(
        tester,
        ShareAyahSheet(surah: _ikhlas, ayah: _ikhlasOne, platform: platform),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('حفظ في ذاكرة الهاتف'));
      await tester.pump();
      await tester.tap(find.text('حفظ في ذاكرة الهاتف'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump();
      expect(
        find.text('لم يمنح الإذن اللازم لحفظ الصورة في ذاكرة الهاتف.'),
        findsOneWidget,
      );
      expect(find.textContaining('حفظت الصورة'), findsNothing);
    });

    testWidgets('الآية الطويلة تحذر وتعطل الحفظ حتى المقاس القصصي',
        (tester) async {
      await pumpScreen(
        tester,
        ShareAyahSheet(
          surah: _ikhlas,
          ayah: _ayahWithText(_longText),
          platform: _FakePlatform(),
        ),
      );
      await tester.pump();
      expect(find.textContaining('اختر المقاس القصصي الطولي'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      await tester.ensureVisible(find.text('قصصية طولية'));
      await tester.pump();
      await tester.tap(find.text('قصصية طولية'));
      await tester.pump();
      expect(find.textContaining('اختر المقاس القصصي الطولي'), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
      expectNoLayoutException(tester, 'آية طويلة بالمقاس القصصي');
    });

    testWidgets('لوح ضيق 280 وخط 200% بلا فيض', (tester) async {
      await pumpScreen(
        tester,
        ShareAyahSheet(
          surah: _ikhlas,
          ayah: _ikhlasOne,
          platform: _FakePlatform(),
        ),
        size: const Size(280, 700),
        textScale: 2,
      );
      await tester.pump();
      expectNoLayoutException(tester, 'لوح ضيق بخط كبير');
      expect(find.text('مشاركة الآية صورة'), findsOneWidget);
    });
  });

  group('عقد MethodChannel', () {
    test('الحفظ والمشاركة يعبران القناة بوسائطهما الدقيقة', () async {
      const MethodChannel channel = MethodChannel(ShareAyahChannel.name);
      final List<MethodCall> calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        if (call.method == ShareAyahChannel.saveImage) {
          return <String, Object?>{
            'uri': 'content://media/external/images/media/7',
            'displayPath': 'Pictures/هامش المصحف',
            'sizeBytes': 12345,
          };
        }
        return true;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final MethodChannelShareAyahPlatform platform =
          MethodChannelShareAyahPlatform(channel: channel);
      final Uint8List png = Uint8List.fromList(<int>[137, 80, 78, 71]);
      final ShareAyahSaveResult result = await platform.saveImage(
        fileName: 'hamish-ayah-112-1-square-paper.png',
        pngBytes: png,
      );
      expect(result.uri, 'content://media/external/images/media/7');
      expect(result.displayPath, 'Pictures/هامش المصحف');
      expect(result.sizeBytes, 12345);

      final bool opened = await platform.shareImage(
        fileName: 'hamish-ayah-112-1-square-paper.png',
        pngBytes: png,
        chooserTitle: 'مشاركة الآية صورة',
        text: 'نص النسبة',
      );
      expect(opened, isTrue);

      expect(calls.length, 2);
      final Map<Object?, Object?> saveArgs =
          calls[0].arguments as Map<Object?, Object?>;
      expect(calls[0].method, 'saveImage');
      expect(saveArgs['fileName'], 'hamish-ayah-112-1-square-paper.png');
      expect(saveArgs['mimeType'], 'image/png');
      expect(saveArgs['pngBytes'], png);
      final Map<Object?, Object?> shareArgs =
          calls[1].arguments as Map<Object?, Object?>;
      expect(calls[1].method, 'shareImage');
      expect(shareArgs['chooserTitle'], 'مشاركة الآية صورة');
      expect(shareArgs['text'], 'نص النسبة');
      expect(shareArgs['mimeType'], 'image/png');
    });

    test('غياب التنفيذ الأصلي رسالة صادقة لا نجاح مدعى', () async {
      final MethodChannelShareAyahPlatform platform =
          MethodChannelShareAyahPlatform(
        channel: const MethodChannel('app.hamishalmushaf.quran/absent'),
      );
      await expectLater(
        platform.saveImage(
          fileName: 'x.png',
          pngBytes: Uint8List.fromList(<int>[1]),
        ),
        throwsA(
          isA<ShareAyahException>()
              .having(
                (ShareAyahException e) => e.code,
                'code',
                'missing_plugin',
              )
              .having(
                (ShareAyahException e) => e.message,
                'message',
                contains('غير متاحين بعد'),
              ),
        ),
      );
    });

    test('رمز خطأ المنصة يترجم لرسالة عربية', () async {
      const MethodChannel channel =
          MethodChannel('app.hamishalmushaf.quran/share_ayah_test');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        throw PlatformException(code: 'permission_denied');
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      final MethodChannelShareAyahPlatform platform =
          MethodChannelShareAyahPlatform(channel: channel);
      await expectLater(
        platform.saveImage(
          fileName: 'x.png',
          pngBytes: Uint8List.fromList(<int>[1]),
        ),
        throwsA(
          isA<ShareAyahException>().having(
            (ShareAyahException e) => e.message,
            'message',
            contains('لم يمنح الإذن'),
          ),
        ),
      );
    });

    test('وسائط فارغة ترفض قبل القناة', () async {
      final MethodChannelShareAyahPlatform platform =
          MethodChannelShareAyahPlatform();
      expect(
        () => platform.saveImage(fileName: '', pngBytes: Uint8List(0)),
        throwsA(isA<ShareAyahException>()),
      );
    });
  });

  test('لا أيقونة حالة ولا وضع بديل في كود الميزة', () {
    final Directory dir = Directory('lib/features/share_ayah');
    final StringBuffer source = StringBuffer();
    for (final FileSystemEntity entity in dir.listSync()) {
      if (entity is File && entity.path.endsWith('.dart')) {
        source.write(entity.readAsStringSync());
      }
    }
    final String code = source.toString().toLowerCase();
    for (final String forbidden in <String>[
      'مبسط',
      'اتصال',
      'متصل',
      'online',
      'offline',
      'wifi',
    ]) {
      expect(code.contains(forbidden), isFalse, reason: 'وجدت: $forbidden');
    }
  });
}
