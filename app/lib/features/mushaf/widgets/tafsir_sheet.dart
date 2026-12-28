import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// لوح تفسير سفلي ينزلق من الأسفل فوق الصفحة.
class TafsirSheet extends StatelessWidget {
  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayahNumber,
  });

  final SurahSample surah;
  final int ayahNumber;

  @override
  Widget build(BuildContext context) {
    final ayahs = kAyahsSample[surah.number];
    final ayahText = (ayahs != null && ayahNumber <= ayahs.length)
        ? ayahs[ayahNumber - 1]
        : null;
    final tafsir =
        kTafsirSample['${surah.number}:$ayahNumber'] ?? kTafsirSampleFallback;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'تفسير الآية $ayahNumber من سورة ${surah.name}',
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                const SampleTag(),
              ],
            ),
            if (ayahText != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Text(
                  ayahText,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.9,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              tafsir,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                height: 1.8,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'شرح نموذج للهيكل، ويستبدل بالتفسير المراجع المعتمد في موجة المحتوى.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('إغلاق التفسير'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
