/// اختبارات تحميل تفسير الآية: حالة تحميل إسلامية بهوية
/// التطبيق (نجمة الهامش واسم يكتب بالرقعة) سلسة أثناء
/// الجلب بلا تجميد الواجهة، ومهلة تنتهي برسالة عربية
/// بسيطة وزر إعادة محاولة، وكاش جلسة يعيد آخر تفسير وصل
/// عند فشل جلب لاحق، وبقاء زر تدبر أمجد سمير مربوطاً
/// بالسور الـ114 في كل الحالات.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_loading.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';

Surah _surah(int id, String name, int ayahCount) => Surah(
      id: id,
      ayahCount: ayahCount,
      startAyahId: 1,
      nameAr: name,
      nameTranslit: 'Surah $id',
      nameEn: 'Surah $id',
      revelationType: RevelationType.meccan,
      revelationOrder: id,
      rukuCount: 1,
    );

Ayah _ayah(int surahId) => Ayah(
      id: 1,
      surahId: surahId,
      ayahNo: 1,
      textUthmani: 'نص الآية الأولى',
      juz: 30,
      hizbQuarter: 240,
      manzil: 7,
      ruku: 1,
      page: 604,
      sajdahType: null,
    );

List<AyahTafsir> _result(
  int surahNumber,
  TafsirEdition edition,
  int count,
) =>
    <AyahTafsir>[
      for (int i = 1; i <= count; i++)
        AyahTafsir(
          surahNumber: surahNumber,
          ayahNumber: i,
          text: 'تفسير ${edition.name} لسورة $surahNumber آية $i',
          edition: edition,
        ),
    ];

Widget _host(Widget child, {bool reduceMotion = false}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    ),
  );
}

void main() {
  group('حالة تحميل التفسير بهوية التطبيق', () {
    testWidgets('نجمة ورقعة ورسالة أثناء الجلب والواجهة حية',
        (WidgetTester tester) async {
      final Map<String, Completer<List<AyahTafsir>>> pending =
          <String, Completer<List<AyahTafsir>>>{};
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) {
        final Completer<List<AyahTafsir>> completer =
            Completer<List<AyahTafsir>>();
        pending[edition.identifier] = completer;
        return completer.future;
      }

      // سورة 114 لم تستعمل في اختبار آخر حتى لا تصيب كاش الجلسة.
      await tester.pumpWidget(
        _host(
          TafsirSheet(
            surah: _surah(114, 'الناس', 6),
            ayah: _ayah(114),
            fetcher: fetcher,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(TafsirLoading), findsOneWidget);
      expect(find.byType(HamishStar), findsOneWidget);
      expect(find.byType(DivineNameRuqaaWriting), findsOneWidget);
      // الاسم بالرقعة: ظل خافت ونص يكشف فوقه.
      expect(find.text('هامش المصحف'), findsNWidgets(2));
      expect(
        find.textContaining('جارٍ جلب تفسير الجلالين لسورة الناس'),
        findsOneWidget,
      );
      // زر أمجد ظاهر أثناء التحميل نفسه.
      expect(find.textContaining('تدبر أمجد سمير لسورة الناس'), findsOneWidget);

      // الحركة تتقدم بلا تجميد: إطارات متتابعة بلا خطأ،
      // واختيار طبعة أخرى أثناء الجلب يعمل فوراً.
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(TafsirLoading), findsOneWidget);
      await tester.tap(find.text('التفسير الميسر').first);
      await tester.pump();
      expect(pending.keys, contains('ar.muyassar'));
      expect(
        find.textContaining('جارٍ جلب التفسير الميسر لسورة الناس'),
        findsOneWidget,
      );

      pending['ar.muyassar']!.complete(
        _result(114, tafsirEditions[1], 6),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TafsirLoading), findsNothing);
      expect(
        find.text('تفسير التفسير الميسر لسورة 114 آية 1'),
        findsOneWidget,
      );
      // رد الطلب القديم المتأخر لا يطغى على المعروض.
      pending['ar.jalalayn']!.complete(
        _result(114, tafsirEditions[0], 6),
      );
      await tester.pump();
      expect(
        find.text('تفسير التفسير الميسر لسورة 114 آية 1'),
        findsOneWidget,
      );
    });

    testWidgets('تقليل الحركة: المشهد مكتمل ثابت بلا تحريك',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _host(
          const TafsirLoading(
            editionName: 'تفسير الجلالين',
            surahName: 'الإخلاص',
          ),
          reduceMotion: true,
        ),
      );
      // يستقر فوراً: لا مؤقتات ولا إطارات معلقة.
      await tester.pumpAndSettle();
      expect(find.byType(HamishStar), findsOneWidget);
      expect(find.text('هامش المصحف'), findsNWidgets(2));
      final DivineNameRuqaaWriting writing =
          tester.widget(find.byType(DivineNameRuqaaWriting));
      expect(writing.progress, 1);
    });
  });

  group('المهلة وإعادة المحاولة وكاش آخر تفسير', () {
    testWidgets('انقضاء المهلة رسالة بسيطة وإعادة تنجح',
        (WidgetTester tester) async {
      int attempts = 0;
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) {
        attempts++;
        if (attempts == 1) {
          // جلب لا يرد أبداً: المهلة وحدها تنهي الانتظار.
          return Completer<List<AyahTafsir>>().future;
        }
        return Future<List<AyahTafsir>>.value(
          _result(surahNumber, edition, expectedAyahCount),
        );
      }

      await tester.pumpWidget(
        _host(
          TafsirSheet(
            surah: _surah(111, 'المسد', 5),
            ayah: _ayah(111),
            fetcher: fetcher,
            fetchTimeout: const Duration(milliseconds: 300),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(TafsirLoading), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TafsirLoading), findsNothing);
      expect(find.textContaining('طال الانتظار'), findsOneWidget);
      expect(find.textContaining('تعذر جلب التفسير الآن'), findsOneWidget);

      await tester.tap(find.text('إعادة محاولة جلب التفسير'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(attempts, 2);
      expect(
        find.text('تفسير تفسير الجلالين لسورة 111 آية 1'),
        findsOneWidget,
      );
    });

    testWidgets('فشل طبعة لاحقة يبقي آخر تفسير وصل باسمه وطبعتة',
        (WidgetTester tester) async {
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) async {
        if (edition.identifier == 'ar.muyassar') {
          throw Exception('offline');
        }
        return _result(surahNumber, edition, expectedAyahCount);
      }

      await tester.pumpWidget(
        _host(
          TafsirSheet(
            surah: _surah(110, 'النصر', 3),
            ayah: _ayah(110),
            fetcher: fetcher,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.text('تفسير تفسير الجلالين لسورة 110 آية 1'),
        findsOneWidget,
      );

      await tester.tap(find.text('التفسير الميسر').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // الرسالة وإعادة المحاولة، وآخر تفسير باقٍ منسوباً
      // للجلالين لا للميسر الذي تعذر جلبه.
      expect(find.textContaining('تعذر جلب التفسير الآن'), findsOneWidget);
      expect(find.text('إعادة محاولة جلب التفسير'), findsOneWidget);
      expect(find.textContaining('آخر تفسير وصل إليك'), findsOneWidget);
      expect(
        find.text('تفسير تفسير الجلالين لسورة 110 آية 1'),
        findsOneWidget,
      );
      expect(find.textContaining('تفسير الجلالين — الآية 1'), findsOneWidget);
      expect(find.textContaining('تدبر أمجد سمير لسورة النصر'), findsOneWidget);
    });

    testWidgets('إعادة فتح سورة مجلوبة من كاش الجلسة بلا جلب جديد',
        (WidgetTester tester) async {
      int calls = 0;
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) async {
        calls++;
        return _result(surahNumber, edition, expectedAyahCount);
      }

      // سورة 110 بالجلالين جلبت في الاختبار السابق.
      await tester.pumpWidget(
        _host(
          TafsirSheet(
            surah: _surah(110, 'النصر', 3),
            ayah: _ayah(110),
            fetcher: fetcher,
          ),
        ),
      );
      await tester.pump();
      expect(calls, 0);
      expect(find.byType(TafsirLoading), findsNothing);
      expect(
        find.text('تفسير تفسير الجلالين لسورة 110 آية 1'),
        findsOneWidget,
      );
    });
  });

  group('تفسير أمجد مربوط بالسور يبقى', () {
    test('لكل سورة من الـ114 مدخل أمجد برقمها', () {
      for (int surah = 1; surah <= 114; surah++) {
        final Lecture? amjad = amjadTafsirForSurah(surah);
        expect(amjad, isNotNull, reason: 'سورة $surah');
        expect(amjad!.surahNumber, surah, reason: 'سورة $surah');
      }
      expect(amjadTafsirForSurah(0), isNull);
      expect(amjadTafsirForSurah(115), isNull);
      // الموثقة حلقتها نفسها، وغير الموثقة مدخل صادق
      // لبودكاسته لا حلقة مخترعة.
      expect(amjadDocumentedTafsirForSurah(112), isNotNull);
      expect(amjadDocumentedTafsirForSurah(4), isNull);
      expect(
        amjadTafsirForSurah(4)!.title,
        contains('لا حلقة تدبر موثقة'),
      );
    });

    testWidgets('زر أمجد ظاهر أثناء تحميل سورة بلا حلقة موثقة',
        (WidgetTester tester) async {
      Future<List<AyahTafsir>> fetcher(
        int surahNumber, {
        required TafsirEdition edition,
        required int expectedAyahCount,
      }) =>
          Completer<List<AyahTafsir>>().future;

      await tester.pumpWidget(
        _host(
          TafsirSheet(
            surah: _surah(4, 'النساء', 176),
            ayah: _ayah(4),
            fetcher: fetcher,
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(TafsirLoading), findsOneWidget);
      await tester.ensureVisible(
        find.textContaining('تدبر أمجد سمير لسورة النساء'),
      );
      expect(
        find.textContaining('تدبر أمجد سمير لسورة النساء'),
        findsOneWidget,
      );
      expect(find.textContaining('لا حلقة تدبر موثقة'), findsOneWidget);
      // إغلاق اللوح يوقف حركة التحميل نظيفاً.
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
