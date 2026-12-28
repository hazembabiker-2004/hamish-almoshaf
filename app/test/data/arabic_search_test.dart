import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/data.dart';

void main() {
  group('normalizeArabic — مطابقة خوارزمية المولّد', () {
    test('حذف التشكيل وتوحيد الألف', () {
      expect(normalizeArabic('إِيَّاكَ نَعْبُدُ'), 'اياك نعبد');
      expect(normalizeArabic('ٱلْحَمْدُ لِلَّهِ'), 'الحمد لله');
      expect(normalizeArabic('آيَةٌ'), 'ايه');
    });

    test('توحيد الهمزة والألف المقصورة والتاء المربوطة', () {
      expect(normalizeArabic('مُؤْمِن'), 'مومن');
      expect(normalizeArabic('سُئِلَ'), 'سيل');
      expect(normalizeArabic('مُوسَىٰ'), 'موسي');
      expect(normalizeArabic('الصَّلَاة'), 'الصلاه');
    });

    test('حذف التطويل وعلامات الوقف والترقيم وضغط المسافات', () {
      expect(normalizeArabic('الرحمـــن'), 'الرحمن');
      expect(normalizeArabic('نعبد ۖ واياك'), 'نعبد واياك');
      expect(
          normalizeArabic('ذلك الكتاب، لا ريب فيه.'), 'ذلك الكتاب لا ريب فيه');
      expect(normalizeArabic('  اياك   نعبد  '), 'اياك نعبد');
    });

    test('الصور المفككة تعطي نتيجة الموحدة نفسها', () {
      // ا مع همزة تحتها مركبة، وو مع همزة فوقها مركبة،
      // وا مع مدة مركبة — علامات التركيب داخل نطاق التشكيل المحذوف.
      expect(normalizeArabic('إياك'), 'اياك');
      expect(normalizeArabic('مؤمن'), 'مومن');
      expect(normalizeArabic('آية'), 'ايه');
    });

    test('الأرقام والشرطة السفلية تبقى كما في المولّد', () {
      expect(normalizeArabic('صفحة 604'), 'صفحه 604');
      expect(normalizeArabic('a_b'), 'a_b');
    });
  });

  group('ArabicSearchIndex', () {
    final ArabicSearchIndex index = ArabicSearchIndex.fromSearchTexts(
      const <({int ayahId, String searchText})>[
        (ayahId: 1, searchText: 'بسم الله الرحمن الرحيم'),
        (ayahId: 5, searchText: 'اياك نعبد واياك نستعين'),
        (ayahId: 8, searchText: 'الم ذلك الكتاب لا ريب فيه'),
      ],
    );

    test('بحث عبارة جزئية بلا تشكيل ولا همزة', () {
      final List<ArabicSearchMatch> matches = index.search('إِيَّاكَ نَعْبُد');
      expect(matches, hasLength(1));
      expect(matches.single.ayahId, 5);
      expect(matches.single.matchStart, 0);
      expect(matches.single.matchEnd, 'اياك نعبد'.length);
    });

    test('المطابقة داخل الكلمة الملتصقة', () {
      expect(index.search('الكتاب').single.ayahId, 8);
      expect(index.search('رحمن').single.ayahId, 1);
    });

    test('استعلام قصير أو فارغ يعيد قائمة فارغة', () {
      expect(index.search('ا'), isEmpty);
      expect(index.search('   '), isEmpty);
      expect(index.search('ً'), isEmpty);
    });

    test('الحد يقطع النتائج وترتيبها ترتيب المصحف', () {
      final ArabicSearchIndex many = ArabicSearchIndex.fromSearchTexts(
        List<({int ayahId, String searchText})>.generate(
          10,
          (int i) => (ayahId: i + 1, searchText: 'الرحمن الرحيم'),
        ),
      );
      expect(
        many.search('الرحمن', limit: 3).map((ArabicSearchMatch m) => m.ayahId),
        <int>[1, 2, 3],
      );
      expect(() => many.search('الرحمن', limit: 0), throwsArgumentError);
    });
  });
}
