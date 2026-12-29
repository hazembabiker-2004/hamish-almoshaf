import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';

/// لوح «كلمة كلمة» يظهر من الأسفل: كلمات الآية المختارة
/// نفسها بترتيبها، والمعاني نموذج لآية البسملة حتى تدخل
/// بيانات كلمة كلمة لكل آية، فلا تنسب لآيتك المختارة بعد
/// ويقال ذلك بصدق في اللوح نفسه.
class WordByWordSheet extends StatelessWidget {
  const WordByWordSheet({
    super.key,
    required this.surah,
    required this.ayah,
  });

  final Surah surah;
  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final List<String> words = ayahWords(ayah.textUthmani);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'الآية ${ayah.ayahNo} من سورة ${surah.nameAr} كلمة كلمة',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SampleTag(),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'كلمات آيتك المختارة بترتيبها، والمعاني المعروضة '
          'نموذج لآية البسملة حتى تدخل بيانات كلمة كلمة لكل '
          'آية، فلا تنسب لآيتك المختارة بعد.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.6,
            fontWeight: FontWeight.w600,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (int i = 0; i < words.length; i++)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.paperWarm,
                  border: Border.all(color: AppColors.gold),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      words[i],
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      i < kWordByWordSample.length &&
                              ayah.surahId == 1 &&
                              ayah.ayahNo == 1
                          ? kWordByWordSample[i].$2
                          : 'كلمة ${i + 1}',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
