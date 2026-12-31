import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas.dart';

Future<String> _readAsset(String path) => File(path).readAsString();

String _fixtureJson = '';

Widget _app({double textScale = 1}) {
  return MaterialApp(
    builder: (BuildContext context, Widget? child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        ),
      );
    },
    home: Scaffold(
      body: NamesDuasScreen(
        repository: NamesDuasRepository(loader: (_) async => _fixtureJson),
      ),
    ),
  );
}

void main() {
  group('الأسماء والأدعية والرقية — الأصل المحلي', () {
    late NamesDuasContent content;

    setUpAll(() async {
      _fixtureJson = await _readAsset(NamesDuasRepository.assetPath);
      content = NamesDuasRepository.parseNamesDuas(_fixtureJson);
    });

    test('99 اسماً فريداً بترتيب متسلسل ومعنى ومصدر ودرجة لكل اسم', () {
      expect(content.names, hasLength(99));
      expect(
        content.names.map((DivineName name) => name.name).toSet(),
        hasLength(99),
      );
      for (int i = 0; i < content.names.length; i++) {
        final DivineName name = content.names[i];
        expect(name.id, i + 1);
        expect(name.meaning.trim(), isNotEmpty, reason: name.name);
        // سرد القائمة من رواية الترمذي المختلف في إسنادها،
        // فلا درجة مدّعاة لأي اسم.
        expect(name.source, contains('الترمذي'), reason: name.name);
        expect(name.grade, '—', reason: name.name);
      }
      expect(content.names.first.name, 'الله');
      expect(content.names[1].name, 'الرحمن');
      expect(content.names.last.name, 'الصبور');
    });

    test('أدعية قرآنية ونبوية ورقية بأعدادها ومصدر ودرجة لكل نص', () {
      expect(content.duasOf(NamesDuasCategory.quranic), hasLength(14));
      expect(content.duasOf(NamesDuasCategory.prophetic), hasLength(16));
      expect(content.duasOf(NamesDuasCategory.ruqyah), hasLength(15));
      expect(
        content.duas.map((DuaText dua) => dua.id).toSet(),
        hasLength(content.duas.length),
      );
      for (final DuaText dua in content.duas) {
        expect(dua.title.trim(), isNotEmpty, reason: 'دعاء ${dua.id}');
        expect(dua.text.trim(), isNotEmpty, reason: 'دعاء ${dua.id}');
        expect(dua.source.trim(), isNotEmpty, reason: 'دعاء ${dua.id}');
        expect(kNamesDuasGrades, contains(dua.grade), reason: 'دعاء ${dua.id}');
        expect(dua.repeat, greaterThanOrEqualTo(1));
        // صدق الدرجة: «صحيح» لما في الصحيحين أو أحدهما فقط،
        // و«حسن» لما في مصدره الترمذي، والقرآني درجته «—».
        if (dua.grade == 'صحيح') {
          expect(
            dua.source.contains('متفق عليه') ||
                dua.source.contains('البخاري') ||
                dua.source.contains('مسلم'),
            isTrue,
            reason: 'دعاء ${dua.id}: ${dua.source}',
          );
        }
        if (dua.grade == 'حسن') {
          expect(
            dua.source.contains('الترمذي') || dua.source.contains('أبو داود'),
            isTrue,
            reason: 'دعاء ${dua.id}: ${dua.source}',
          );
        }
        if (dua.category == NamesDuasCategory.quranic) {
          expect(dua.source, startsWith('القرآن الكريم'));
          expect(dua.grade, '—', reason: 'دعاء ${dua.id}');
        }
        // لا نسخ لترتيب «حصن المسلم» ولا اختياره: مصدر كل نص
        // هو القرآن أو كتاب السنة، والكتاب ينسب في النسبة فقط.
        expect(dua.source, isNot(contains('حصن المسلم')),
            reason: 'دعاء ${dua.id}');
      }
    });

    test('النسبة والترخيص وشرح وسم الدرجة موجودة في البيانات', () {
      expect(content.attribution, hasLength(greaterThanOrEqualTo(3)));
      final String all = content.attribution
          .map((AttributionNote note) => '${note.title} ${note.text}')
          .join('\n');
      expect(all, contains('الترمذي'));
      expect(all, contains('حصن المسلم'));
      expect(all, contains('القحطاني'));
      expect(content.note, contains('—'));
    });

    test('حجم الأصل صغير وداخل بند الميزانية مع أصل الأذكار', () {
      final int bytes = File(NamesDuasRepository.assetPath).lengthSync();
      final int adhkarBytes = File('assets/data/adhkar.json').lengthSync();
      expect(bytes, lessThan(60000));
      // بند «الأذكار والأدعية وأسماء الله والرقية» 0.4MB.
      expect(bytes + adhkarBytes, lessThan(400000));
    });

    test('التحليل يرفض أصلاً ناقص اسم أو بدرجة غير مسموحة', () async {
      final String raw = await _readAsset(NamesDuasRepository.assetPath);
      final Map<String, Object?> decoded =
          jsonDecode(raw) as Map<String, Object?>;
      final List<Object?> names = decoded['names']! as List<Object?>;
      final Map<String, Object?> missing = <String, Object?>{
        ...decoded,
        'names': names.sublist(0, 98),
      };
      expect(
        () => NamesDuasRepository.parseNamesDuas(jsonEncode(missing)),
        throwsFormatException,
      );
      final Map<String, Object?> badGrade = <String, Object?>{
        ...decoded,
        'names': <Object?>[
          <String, Object?>{
            ...(names.first! as Map<String, Object?>),
            'grade': 'ضعيف',
          },
          ...names.sublist(1),
        ],
      };
      expect(
        () => NamesDuasRepository.parseNamesDuas(jsonEncode(badGrade)),
        throwsFormatException,
      );
    });

    test('البحث المطبّع بلا تشكيل في الأسماء والمعاني والأدعية', () async {
      final NamesDuasRepository repository =
          NamesDuasRepository(loader: _readAsset);
      final List<DivineName> byName =
          await repository.searchNames('الرَّحْمَن');
      expect(byName.map((DivineName name) => name.name), contains('الرحمن'));
      final List<DivineName> byMeaning =
          await repository.searchNames('الرحمه الواسعه');
      expect(
        byMeaning.map((DivineName name) => name.name),
        contains('الرحمن'),
      );
      final List<DuaText> ruqyah = await repository.searchDuas(
        'يشفيك',
        category: NamesDuasCategory.ruqyah,
      );
      expect(ruqyah, isNotEmpty);
      expect(
        ruqyah.every(
          (DuaText dua) => dua.category == NamesDuasCategory.ruqyah,
        ),
        isTrue,
      );
      expect(await repository.searchNames(''), hasLength(99));
      expect(await repository.searchNames('كلمة لا توجد أبدا'), isEmpty);
    });
  });

  group('شاشة الأسماء والأدعية والرقية', () {
    setUpAll(() async {
      _fixtureJson = await _readAsset(NamesDuasRepository.assetPath);
    });

    testWidgets('دوائر كالقراء كلها مبنية، وضغط اسم يكتب رقعة مع شرح',
        (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('أسماء الله الحسنى والأدعية والرقية'), findsOneWidget);
      expect(find.text('أسماء الله الحسنى (99)'), findsOneWidget);
      expect(find.text('أدعية قرآنية (14)'), findsOneWidget);
      expect(find.text('أدعية نبوية (16)'), findsOneWidget);
      expect(find.text('الرقية الشرعية (15)'), findsOneWidget);
      expect(find.text('الله'), findsWidgets);
      // البناء كامل لا كسول: آخر اسم مبني من أول إطار رغم
      // بعده عن الشاشة، ودوائره كلها موجودة في الشجرة.
      expect(find.text('الصبور'), findsOneWidget);
      expect(find.text('99 من 99'), findsOneWidget);

      // ضغط دائرة الاسم يصعد لوحاً يكتب فيه بالرقعة ثم شرح.
      await tester.ensureVisible(find.text('الرحمن'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الرحمن'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final Finder ruqaa = find.byWidgetPredicate(
        (Widget w) => w is Text && w.style?.fontFamily == 'ArefRuqaa',
      );
      expect(ruqaa, findsWidgets);
      await tester.pumpAndSettle();
      expect(find.textContaining('الرحمة الواسعة'), findsWidgets);
      expect(find.text('المصدر: رواية الترمذي 3507'), findsOneWidget);
      expect(find.text('الدرجة: —'), findsOneWidget);
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();

      // كل شريحة فئة بارتفاع 56 على الأقل.
      for (final String label in <String>[
        'أسماء الله الحسنى (99)',
        'الرقية الشرعية (15)',
      ]) {
        final Finder chip = find.ancestor(
          of: find.text(label),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(chip).height, greaterThanOrEqualTo(56));
      }
    });

    testWidgets('البحث يصفّي، والفئات تبدّل، والنسبة تظهر أسفل الشاشة',
        (WidgetTester tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'الرحمن');
      await tester.pumpAndSettle();
      expect(find.textContaining('نتائج البحث'), findsOneWidget);
      expect(find.text('2 من 99'), findsOneWidget);
      expect(find.text('مسح البحث'), findsOneWidget);

      await tester.ensureVisible(find.text('مسح البحث'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('مسح البحث'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('الرقية الشرعية (15)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الرقية الشرعية (15)'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('الفاتحة رقية'));
      await tester.pumpAndSettle();
      expect(find.text('الفاتحة رقية'), findsOneWidget);
      // ضغط دائرة الدعاء يصعد لوح نصه بمصدره ودرجته.
      await tester.tap(find.text('الفاتحة رقية'));
      await tester.pumpAndSettle();
      expect(find.text('المصدر: متفق عليه'), findsOneWidget);
      expect(find.text('الدرجة: صحيح'), findsOneWidget);
      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('المصادر والنسبة والترخيص'));
      await tester.pumpAndSettle();
      expect(find.text('المصادر والنسبة والترخيص'), findsOneWidget);
      expect(find.textContaining('حصن المسلم'), findsWidgets);
    });

    testWidgets('الدوائر بجانب بعضها شبكة في كل عرض لا تحت بعضها',
        (WidgetTester tester) async {
      addTearDown(tester.view.reset);
      // عمودان على أضيق عرض، وثلاثة فأكثر من 320 إلى
      // الواسع: أول دائرتين دائماً في صف واحد، ومن 320
      // أول ثلاث في صف واحد بلا فيض في أي عرض.
      for (final double width in <double>[
        280,
        320,
        360,
        390,
        540,
        760,
        1024,
        1440,
      ]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(_app());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'عرض $width');
        final Offset first = tester.getCenter(find.text('1 من 99'));
        final Offset second = tester.getCenter(find.text('2 من 99'));
        final Offset third = tester.getCenter(find.text('3 من 99'));
        expect(second.dy, closeTo(first.dy, 1),
            reason: 'عرض $width: أول دائرتين ليستا بجانب بعضهما');
        expect(second.dx, isNot(closeTo(first.dx, 1)),
            reason: 'عرض $width: الدائرتان في عمود واحد');
        if (width >= 320) {
          expect(third.dy, closeTo(first.dy, 1),
              reason: 'عرض $width: ثالث دائرة نزلت تحت الصف الأول');
        } else {
          expect(third.dy, greaterThan(first.dy),
              reason: 'عرض $width: الصف الثاني لم يبدأ بعد عمودين');
        }
      }

      // الأدعية بالشبكة نفسها على هاتف معتاد: أول ثلاث
      // دوائر دعاء في صف واحد.
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('أدعية قرآنية (14)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أدعية قرآنية (14)'));
      await tester.pumpAndSettle();
      final NamesDuasContent content =
          NamesDuasRepository.parseNamesDuas(_fixtureJson);
      final List<DuaText> duas = content.duasOf(NamesDuasCategory.quranic);
      final Offset firstDua = tester.getCenter(find.text(duas[0].title));
      final Offset secondDua = tester.getCenter(find.text(duas[1].title));
      final Offset thirdDua = tester.getCenter(find.text(duas[2].title));
      expect(secondDua.dy, closeTo(firstDua.dy, 1));
      expect(thirdDua.dy, closeTo(firstDua.dy, 1));
      expect(tester.takeException(), isNull);

      // خط 200% على هاتف معتاد: عمودان بجانب بعضهما
      // بلا فيض، لا عمود واحد تحت بعضه.
      await tester.pumpWidget(_app(textScale: 2));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('أسماء الله الحسنى (99)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('أسماء الله الحسنى (99)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final Offset bigFirst = tester.getCenter(find.text('1 من 99'));
      final Offset bigSecond = tester.getCenter(find.text('2 من 99'));
      expect(bigSecond.dy, closeTo(bigFirst.dy, 1));
    });

    testWidgets('تجاوب 280 وخط 200% بلا فيض', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(textScale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.drag(
          find.byType(SingleChildScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
