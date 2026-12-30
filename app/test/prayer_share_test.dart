/// اختبارات «مشاركة المواقيت صورة»: بيانات البطاقة وتاريخاها
/// واسم ملفها ونص مشاركتها، وبطاقتا اليوم والصلاة الواحدة
/// بكل الخلفيات بلا فيض، ولوح الاختيار من كل المواقيت إلى
/// صلاة واحدة ثم التنزيل والمشاركة عبر منصة مشاركة الآية
/// نفسها بتنفيذ وهمي، وصورة PNG الملتقطة بعرض 1080 فعلاً.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer_share/prayer_share.dart';
import 'package:hamish_almushaf/features/share_ayah/share_ayah.dart';

final DateTime _date = DateTime(2026, 12, 30);

List<PrayerEntry> _entries() {
  PrayerEntry at(String name, int hour, int minute, {bool prayer = true}) {
    return PrayerEntry(
      name: name,
      at: DateTime(_date.year, _date.month, _date.day, hour, minute),
      isPrayer: prayer,
    );
  }

  return <PrayerEntry>[
    at('الفجر', 5, 12),
    at('الشروق', 6, 31, prayer: false),
    at('الظهر', 12, 8),
    at('العصر', 15, 29),
    at('المغرب', 17, 52),
    at('العشاء', 19, 14),
  ];
}

PrayerShareData _data() {
  return PrayerShareData(
    entries: _entries(),
    cityName: 'الخرطوم',
    countryName: 'السودان',
    date: _date,
    methodName: 'الهيئة المصرية العامة للمساحة',
    highlightName: 'المغرب',
  );
}

final class _FakePlatform implements ShareAyahPlatform {
  String? savedFileName;
  Uint8List? savedBytes;
  String? sharedFileName;
  Uint8List? sharedBytes;
  String? sharedTitle;
  String? sharedText;

  @override
  Future<ShareAyahSaveResult> saveImage({
    required String fileName,
    required Uint8List pngBytes,
  }) async {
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
    sharedFileName = fileName;
    sharedBytes = pngBytes;
    sharedTitle = chooserTitle;
    sharedText = text;
    return true;
  }
}

Widget _host(Widget child) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  group('بيانات بطاقة المواقيت', () {
    test('المدينة والتاريخان وعنوان الصلاة الواحدة', () {
      final PrayerShareData data = _data();
      expect(data.cityLabel, 'الخرطوم، السودان');
      expect(data.hijriLabel, contains('هـ'));
      expect(data.gregorianLabel, contains('ديسمبر'));
      expect(data.gregorianLabel, contains('٢٠٢٦م'));
      expect(data.titleFor(data.entries[4]), 'صلاة المغرب');
      expect(data.titleFor(data.entries[1]), 'الشروق');
    });

    test('اسم الملف لاتيني ثابت لليوم ولكل صلاة', () {
      final PrayerShareData data = _data();
      expect(
        data.fileNameFor(paletteId: 'paper'),
        'hamish-prayer-2026-12-30-day-paper.png',
      );
      expect(
        data.fileNameFor(entry: data.entries[4], paletteId: 'mosque'),
        'hamish-prayer-2026-12-30-maghrib-mosque.png',
      );
      expect(
        data.fileNameFor(entry: data.entries[1], paletteId: 'ink'),
        'hamish-prayer-2026-12-30-sunrise-ink.png',
      );
    });

    test('نص المشاركة فيه المواقيت والمدينة والتاريخان والطريقة', () {
      final PrayerShareData data = _data();
      final String day = data.shareTextFor();
      expect(day, contains('مواقيت الصلاة في الخرطوم، السودان'));
      expect(day, contains('الفجر: ٥:١٢ صباحاً'));
      expect(day, contains('العشاء: ٧:١٤ مساءً'));
      expect(day, contains(data.hijriLabel));
      expect(day, contains('طريقة الحساب: الهيئة المصرية العامة للمساحة'));

      final String single = data.shareTextFor(entry: data.entries[4]);
      expect(single, contains('صلاة المغرب في الخرطوم، السودان: ٥:٥٢ مساءً'));
      expect(single, isNot(contains('الفجر')));
    });
  });

  group('بطاقتا الصورة', () {
    testWidgets('بطاقة اليوم فيها كل المواعيد والمدينة والتاريخان',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          FittedBox(
            child: PrayerDayImageCard(
              data: _data(),
              palette: AyahCardPalette.paper,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('مواقيت الصلاة'), findsOneWidget);
      expect(find.text('في الخرطوم، السودان'), findsOneWidget);
      for (final PrayerEntry entry in _entries()) {
        expect(find.text(entry.name), findsOneWidget);
        expect(find.text(entry.clockLabel), findsOneWidget);
      }
      expect(find.text('القادمة'), findsOneWidget);
      expect(find.text('هامش المصحف'), findsOneWidget);
    });

    testWidgets('بطاقة الصلاة الواحدة بكل الخلفيات بلا فيض',
        (WidgetTester tester) async {
      for (final AyahCardPalette palette in AyahCardPalette.values) {
        await tester.pumpWidget(
          _host(
            FittedBox(
              child: PrayerSingleImageCard(
                data: _data(),
                entry: _entries()[4],
                palette: palette,
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: palette.id);
        expect(find.text('صلاة المغرب'), findsOneWidget);
        expect(find.text('٥:٥٢ مساءً'), findsOneWidget);
        expect(find.text('في الخرطوم، السودان'), findsOneWidget);
        expect(find.text(_data().hijriLabel), findsOneWidget);
        expect(find.text(_data().gregorianLabel), findsOneWidget);
      }
    });

    test('مقاسا التصميم بعرض 540 والالتقاط بنسبة 2', () {
      expect(PrayerCardLayout.designWidth, 540);
      expect(PrayerCardLayout.capturePixelRatio, 2);
      expect(PrayerCardLayout.singleDesignSize, const Size(540, 540));
      final Size day = PrayerCardLayout.dayDesignSize(_data());
      expect(day.width, 540);
      expect(day.height, greaterThan(540));
    });
  });

  group('لوح مشاركة المواقيت', () {
    Future<void> openSheet(
      WidgetTester tester,
      _FakePlatform platform, {
      PrayerEntry? initialEntry,
    }) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (BuildContext context) => Center(
                  child: FilledButton(
                    onPressed: () => showPrayerShareSheet(
                      context,
                      entries: _entries(),
                      cityName: 'الخرطوم',
                      countryName: 'السودان',
                      date: _date,
                      methodName: 'الهيئة المصرية العامة للمساحة',
                      highlightName: 'المغرب',
                      initialEntry: initialEntry,
                      platform: platform,
                    ),
                    child: const Text('فتح'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();
    }

    testWidgets('يفتح على كل المواقيت وينزل صورة PNG بعرض 1080',
        (WidgetTester tester) async {
      final _FakePlatform platform = _FakePlatform();
      await openSheet(tester, platform);
      expect(find.text('مشاركة المواقيت صورة'), findsOneWidget);
      expect(find.text('كل المواقيت'), findsOneWidget);
      expect(find.text('صلاة واحدة'), findsOneWidget);
      expect(find.byType(PrayerDayImageCard), findsOneWidget);

      await tester.ensureVisible(find.text('تنزيل في ذاكرة الهاتف'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('تنزيل في ذاكرة الهاتف'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      expect(platform.savedFileName, 'hamish-prayer-2026-12-30-day-paper.png');
      expect(platform.savedBytes, isNotNull);
      expect(
        platform.savedBytes!.sublist(0, 4),
        <int>[0x89, 0x50, 0x4E, 0x47],
      );
      final ui.Codec codec = await tester.runAsync(
            () => ui.instantiateImageCodec(platform.savedBytes!),
          ) ??
          (throw StateError('تعذر فك الصورة'));
      final ui.FrameInfo frame = await tester.runAsync(codec.getNextFrame) ??
          (throw StateError('تعذر فك الصورة'));
      expect(frame.image.width, 1080);
      frame.image.dispose();
      codec.dispose();
      expect(find.textContaining('نزلت الصورة في'), findsOneWidget);
    });

    testWidgets('يبدل لصلاة واحدة ويشارك بطاقتها بنصها',
        (WidgetTester tester) async {
      final _FakePlatform platform = _FakePlatform();
      await openSheet(tester, platform);

      await tester.tap(find.text('صلاة واحدة'));
      await tester.pumpAndSettle();
      expect(find.byType(PrayerSingleImageCard), findsOneWidget);
      // القادمة (المغرب) هي المختارة أولاً.
      expect(find.text('صلاة المغرب'), findsOneWidget);

      await tester.ensureVisible(find.text('الفجر'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الفجر').first);
      await tester.pumpAndSettle();
      expect(find.text('صلاة الفجر'), findsOneWidget);

      await tester.ensureVisible(find.text('مشاركة الصورة'));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.text('مشاركة الصورة'));
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await tester.pumpAndSettle();

      expect(
        platform.sharedFileName,
        'hamish-prayer-2026-12-30-fajr-paper.png',
      );
      expect(platform.sharedTitle, 'مشاركة صلاة الفجر صورة');
      expect(platform.sharedText, contains('صلاة الفجر في الخرطوم'));
      expect(platform.sharedBytes, isNotEmpty);
      expect(find.textContaining('فتحت مشاركة الصورة'), findsOneWidget);
    });

    testWidgets('initialEntry يفتح على بطاقة تلك الصلاة لوحدها',
        (WidgetTester tester) async {
      final _FakePlatform platform = _FakePlatform();
      await openSheet(tester, platform, initialEntry: _entries()[3]);
      expect(find.byType(PrayerSingleImageCard), findsOneWidget);
      expect(find.text('صلاة العصر'), findsOneWidget);
      expect(find.text('٣:٢٩ مساءً'), findsWidgets);
    });
  });
}
