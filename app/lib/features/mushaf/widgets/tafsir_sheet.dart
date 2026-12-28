import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// لوح تفسير سفلي ينزلق من الأسفل فوق الصفحة.
/// الآية المعروضة بنصها العثماني الحرفي من بيانات المصحف،
/// والشرح ما زال نموذجاً موسوماً حتى يدخل التفسير المراجع المعتمد.
class TafsirSheet extends StatelessWidget {
  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayah,
  });

  final Surah surah;
  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final tafsir =
        kTafsirSample['${surah.id}:${ayah.ayahNo}'] ?? kTafsirSampleFallback;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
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
                      'تفسير الآية ${ayah.ayahNo} من سورة ${surah.nameAr}',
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
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Text(
                  ayah.textUthmani,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.9,
                    color: AppColors.ink,
                  ),
                ),
              ),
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
                height: 56,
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
      ),
    );
  }
}
