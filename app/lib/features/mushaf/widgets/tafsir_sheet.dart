import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';

/// محتوى لوح تفسير الآية داخل لوح الميزة السفلي: يعرض
/// الآية، والتفسير نفسه يجهز عبر خادم التطبيق الخاص
/// التزاماً برد Quran Foundation في 2026-12-29: لا كتالوج
/// ولا تفسير مضمن ولا جلب مباشر من التطبيق، بل
/// Backend/server app في Developer Console وسر العميل على
/// الخادم وحده، وContent Sync لأي حفظ فوق أسبوع. حتى يجهز
/// الخادم يقول اللوح ذلك بصدق وبكلمات بسيطة، والمصحف يعمل
/// كاملاً دون هذا اللوح. وإن وثقت حلقة تدبر أمجد سمير
/// لهذه السورة في شريحة المحاضرات، فتحها زر مكتوب من هنا:
/// من سورة في المصحف إلى تفسيرها وحلقتها، ومن المحاضرات
/// عودة إلى السورة.
class TafsirSheet extends StatelessWidget {
  const TafsirSheet({super.key, required this.surah, required this.ayah});

  final Surah surah;
  final Ayah ayah;

  @override
  Widget build(BuildContext context) {
    final Lecture? amjadTafsir = amjadTafsirForSurah(surah.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الآية ${ayah.ayahNo} من سورة ${surah.nameAr}',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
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
        if (amjadTafsir != null) ...<Widget>[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => unawaited(
              showLectureSheet(
                context,
                lecture: amjadTafsir,
                sheikh: lectureSheikhById('amjad-samir'),
              ),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: AppColors.mosque,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'تدبر أمجد سمير لسورة ${surah.nameAr}: ${amjadTafsir.title}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.paper,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
