import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// لوح تفسير سفلي: يعرض الآية، والتفسير نفسه يجهز عبر خادم
/// التطبيق الخاص التزاماً برد Quran Foundation في 2026-12-29:
/// لا كتالوج ولا تفسير مضمن ولا جلب مباشر من التطبيق، بل
/// Backend/server app في Developer Console وسر العميل على
/// الخادم وحده، وContent Sync لأي حفظ فوق أسبوع. حتى يجهز
/// الخادم يقول اللوح ذلك بصدق وبكلمات بسيطة، والمصحف يعمل
/// كاملاً دون هذا اللوح.
class TafsirSheet extends StatelessWidget {
  const TafsirSheet({super.key, required this.surah, required this.ayah});

  final Surah surah;
  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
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
              Semantics(
                header: true,
                child: Text(
                  'تفسير الآية ${ayah.ayahNo} من سورة ${surah.nameAr}',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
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
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.9,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'التفسير يجهز الآن عبر خادم التطبيق الخاص، '
                'حتى يصلك من مصدره المرخص بنسبته الصحيحة. '
                'المصحف والتلاوة والأذكار تعمل كاملة في هذه الأثناء.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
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
                  child: const Text('إغلاق'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
