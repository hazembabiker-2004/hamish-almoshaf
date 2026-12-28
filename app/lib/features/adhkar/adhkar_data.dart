/// بيانات نموذج لهيكل الأذكار: نصوص أذكار مشهورة قصيرة بأهدافها،
/// والمراجعة الكاملة بالمصادر تدخل في موجة المحتوى.
class DhikrSample {
  const DhikrSample({
    required this.text,
    required this.target,
    required this.note,
  });

  final String text;
  final int target;
  final String note;
}

class AdhkarCategory {
  const AdhkarCategory({required this.name, required this.items});

  final String name;
  final List<DhikrSample> items;
}

const List<AdhkarCategory> kAdhkarCategoriesSample = [
  AdhkarCategory(
    name: 'أذكار الصباح',
    items: [
      DhikrSample(
        text:
            'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ',
        target: 1,
        note: 'مرة واحدة · نموذج',
      ),
      DhikrSample(
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        target: 100,
        note: 'مئة مرة · نموذج',
      ),
      DhikrSample(
        text:
            'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا',
        target: 3,
        note: 'ثلاث مرات · نموذج',
      ),
      DhikrSample(
        text:
            'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
        target: 3,
        note: 'ثلاث مرات · نموذج',
      ),
    ],
  ),
  AdhkarCategory(
    name: 'أذكار المساء',
    items: [
      DhikrSample(
        text:
            'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ',
        target: 1,
        note: 'مرة واحدة · نموذج',
      ),
      DhikrSample(
        text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
        target: 3,
        note: 'ثلاث مرات · نموذج',
      ),
      DhikrSample(
        text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
        target: 100,
        note: 'مئة مرة · نموذج',
      ),
    ],
  ),
  AdhkarCategory(
    name: 'بعد الصلاة',
    items: [
      DhikrSample(
        text: 'سُبْحَانَ اللَّهِ',
        target: 33,
        note: 'ثلاث وثلاثون · نموذج',
      ),
      DhikrSample(
        text: 'الْحَمْدُ لِلَّهِ',
        target: 33,
        note: 'ثلاث وثلاثون · نموذج',
      ),
      DhikrSample(
        text: 'اللَّهُ أَكْبَرُ',
        target: 33,
        note: 'ثلاث وثلاثون · نموذج',
      ),
      DhikrSample(
        text: 'أَسْتَغْفِرُ اللَّهَ',
        target: 3,
        note: 'ثلاث مرات · نموذج',
      ),
    ],
  ),
  AdhkarCategory(
    name: 'أذكار النوم',
    items: [
      DhikrSample(
        text: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
        target: 1,
        note: 'مرة واحدة · نموذج',
      ),
      DhikrSample(
        text: 'سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَاللَّهُ أَكْبَرُ',
        target: 33,
        note: 'ثلاث وثلاثون · نموذج',
      ),
    ],
  ),
  AdhkarCategory(
    name: 'أذكار عامة',
    items: [
      DhikrSample(
        text:
            'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
        target: 100,
        note: 'مئة مرة · نموذج',
      ),
      DhikrSample(
        text: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
        target: 100,
        note: 'مئة مرة · نموذج',
      ),
      DhikrSample(
        text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
        target: 100,
        note: 'مئة مرة · نموذج',
      ),
    ],
  ),
];

/// ذكر الوقت بحسب ساعة الجهاز: صباحاً أو مساءً أو بعد الصلاة نهاراً.
({String title, DhikrSample dhikr}) dhikrOfTheTime(DateTime now) {
  if (now.hour >= 4 && now.hour < 12) {
    return (
      title: 'ذكر الصباح',
      dhikr: kAdhkarCategoriesSample[0].items[1],
    );
  }
  if (now.hour >= 16 && now.hour < 22) {
    return (
      title: 'ذكر المساء',
      dhikr: kAdhkarCategoriesSample[1].items[1],
    );
  }
  return (
    title: 'ذكر الوقت',
    dhikr: kAdhkarCategoriesSample[4].items[1],
  );
}
