/// اختبارات ربط 0.2.8: «حصن المسلم» كاملاً في الأذكار
/// (مقدمة وأبوابه الـ132 بنصوصه ونسبته ووقف لله تعالى)،
/// ولوح تفسير المصحف بمصدر tafsir_source (جلب سورة،
/// اختيار طبعة من خمس، نسبة وحقوق، رسالة صادقة بلا
/// إنترنت وزر إعادة)، ومصادر الإعدادات المحدثة.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/features/adhkar/hisn_al_muslim_sheet.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';
import 'package:hamish_almushaf/features/settings/sources_screen.dart';

const Surah _ikhlas = Surah(
  id: 112,
  ayahCount: 4,
  startAyahId: 6222,
  nameAr: 'الإخلاص',
  nameTranslit: 'Al-Ikhlas',
  nameEn: 'The Sincerity',
  revelationType: RevelationType.meccan,
  revelationOrder: 22,
  rukuCount: 1,
);

const Ayah _ayah = Ayah(
  id: 6222,
  surahId: 112,
  ayahNo: 1,
  textUthmani: 'قُلْ هُوَ ٱللَّهُ أَحَدٌ',
  juz: 30,
  hizbQuarter: 240,
  manzil: 7,
  ruku: 1,
  page: 604,
  sajdahType: null,
);

Widget _host(Widget child) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  group('حصن المسلم كاملاً', () {
    test('مقدمة وأبواب 1..132 كلها بنصوص غير فارغة', () {
      expect(hisnAlMuslimChapters.length, 133);
      expect(hisnAlMuslimChapters.first.number, 0);
      expect(hisnAlMuslimChapters.last.number, 132);
      for (int i = 0; i < hisnAlMuslimChapters.length; i++) {
        final HisnChapter chapter = hisnAlMuslimChapters[i];
        expect(chapter.number, i);
        expect(chapter.title.trim(), isNotEmpty);
        expect(chapter.paragraphs, isNotEmpty, reason: chapter.title);
        for (final String paragraph in chapter.paragraphs) {
          expect(paragraph.trim(), isNotEmpty, reason: chapter.title);
        }
      }
      expect(hisnAttribution, contains('وقف لله تعالى'));
      expect(hisnAttribution, contains('سعيد بن علي بن وهف القحطاني'));
    });

    testWidgets('اللوح يعرض الوقف والنسبة ويفتح باباً بنصوصه',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(const HisnAlMuslimSheet()));
      await tester.pumpAndSettle();
      expect(find.text('حصن المسلم كاملاً'), findsOneWidget);
      expect(find.text('وقف لله تعالى'), findsOneWidget);
      expect(find.textContaining('أبوابه الـ132'), findsWidgets);
      expect(find.textContaining('القحطاني'), findsWidgets);
      final Finder firstChapter =
          find.text(hisnAlMuslimChapters[1].title).first;
      await tester.ensureVisible(firstChapter);
      await tester.tap(firstChapter);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(hisnAlMuslimChapters[1].paragraphs.first),
        findsOneWidget,
      );
      expect(find.text('وقف لله تعالى'), findsWidgets);
    });
  });

  group('لوح التفسير بمصدره الحي', () {
    test('خمس طبعات كاملة والافتراضي الجلالين', () {
      expect(tafsirEditions.length, 5);
      expect(defaultTafsirEdition.identifier, 'ar.jalalayn');
      expect(
        tafsirEditions.map((TafsirEdition e) => e.identifier).toSet().length,
        5,
      );
      for (final TafsirEdition edition in tafsirEditions) {
        expect(edition.author, isNotEmpty);
        expect(edition.rightsNote, isNotEmpty);
        expect(edition.surahUrl(112), contains('/surah/112/'));
      }
    });

    testWidgets('يجلب السورة ويعرض آية واختيار طبعة ونسبة وحقوق',
        (WidgetTester tester) async {
      final List<String> fetched = <String>[];
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) async {
        fetched.add('${edition.identifier}:$surahNumber');
        expect(expectedAyahCount, 4);
        return <AyahTafsir>[
          for (int i = 1; i <= expectedAyahCount; i++)
            AyahTafsir(
              surahNumber: surahNumber,
              ayahNumber: i,
              text: 'تفسير ${edition.name} للآية $i',
              edition: edition,
            ),
        ];
      }

      await tester.pumpWidget(
        _host(
          SingleChildScrollView(
            child: TafsirSheet(
              surah: _ikhlas,
              ayah: _ayah,
              fetcher: fetcher,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fetched, <String>['ar.jalalayn:112']);
      expect(find.text('تفسير تفسير الجلالين للآية 1'), findsOneWidget);
      expect(find.textContaining('AlQuran Cloud'), findsWidgets);
      expect(find.textContaining('بلا تجميع'), findsWidgets);
      await tester.tap(find.text('التفسير الميسر').first);
      await tester.pumpAndSettle();
      expect(fetched.last, 'ar.muyassar:112');
      expect(find.text('تفسير التفسير الميسر للآية 1'), findsOneWidget);
      expect(find.textContaining('إذن المجمع المكتوب'), findsWidgets);
      await tester.ensureVisible(find.textContaining('كاملة آية آية'));
      await tester.tap(find.textContaining('كاملة آية آية'));
      await tester.pumpAndSettle();
      expect(find.text('تفسير التفسير الميسر للآية 4'), findsOneWidget);
    });

    testWidgets('بلا إنترنت رسالة صادقة وزر إعادة يعمل',
        (WidgetTester tester) async {
      int attempts = 0;
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) async {
        attempts++;
        if (attempts == 1) {
          throw Exception('offline');
        }
        return <AyahTafsir>[
          for (int i = 1; i <= expectedAyahCount; i++)
            AyahTafsir(
              surahNumber: surahNumber,
              ayahNumber: i,
              text: 'تفسير الآية $i بعد الإعادة',
              edition: edition,
            ),
        ];
      }

      // سورة مختلفة عن اختبار النجاح حتى لا تصيب ذاكرة الجلسة.
      const Surah falaq = Surah(
        id: 113,
        ayahCount: 5,
        startAyahId: 6226,
        nameAr: 'الفلق',
        nameTranslit: 'Al-Falaq',
        nameEn: 'The Daybreak',
        revelationType: RevelationType.meccan,
        revelationOrder: 20,
        rukuCount: 1,
      );
      const Ayah falaqAyah = Ayah(
        id: 6226,
        surahId: 113,
        ayahNo: 1,
        textUthmani: 'قُلْ أَعُوذُ بِرَبِّ ٱلْفَلَقِ',
        juz: 30,
        hizbQuarter: 240,
        manzil: 7,
        ruku: 1,
        page: 604,
        sajdahType: null,
      );
      await tester.pumpWidget(
        _host(
          SingleChildScrollView(
            child: TafsirSheet(
              surah: falaq,
              ayah: falaqAyah,
              fetcher: fetcher,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('تعذر جلب التفسير الآن'), findsOneWidget);
      expect(find.textContaining('بلا إنترنت'), findsWidgets);
      await tester.tap(find.text('إعادة محاولة جلب التفسير'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('تفسير الآية 1 بعد الإعادة'), findsOneWidget);
    });
  });

  testWidgets('مصادر الإعدادات: حصن وتفسير وأذان وإذن حازم بلا خادم',
      (WidgetTester tester) async {
    await tester.pumpWidget(_host(SourcesScreen(onBack: () {})));
    await tester.pumpAndSettle();
    expect(find.textContaining('حصن المسلم كاملاً'), findsWidgets);
    expect(find.textContaining('وقف لله تعالى'), findsWidgets);
    expect(find.textContaining('طبعات التفسير الخمس'), findsOneWidget);
    expect(find.textContaining('١٤ مؤذناً، مكة والمدينة والقدس أولاً'),
        findsWidgets);
    expect(find.textContaining('إذن حازم بابكر في 2026-12-30'), findsOneWidget);
    expect(find.textContaining('خادم التطبيق'), findsNothing);
  });
}
