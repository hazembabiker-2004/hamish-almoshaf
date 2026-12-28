import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// عن التطبيق والمطور: الاسم بالرقعة، الإصدار، الإهداء الوقور حرفياً،
/// وتخصص المطور فقط بلا بيانات شخصية ولا عناوين تواصل في هذه الشريحة.
class AboutCard extends StatelessWidget {
  const AboutCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarginFrame(
          marginLabel: 'عن التطبيق',
          child: Column(
            children: [
              const HamishIconView(
                icon: HamishIcon.mushaf,
                size: 52,
                color: AppColors.mosque,
              ),
              const SizedBox(height: 8),
              // FittedBox يبقي الاسم سطراً واحداً كاملاً داخل الإطار
              // عند 280 وخط نظام 200%، بدل التفافه سطرين.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: AppFonts.ruqaaNamePadding(44),
                  child: Text(
                    'هامش المصحف',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: AppFonts.ruqaaNameStyle(fontSize: 44),
                    strutStyle: AppFonts.ruqaaNameStrut(44),
                  ),
                ),
              ),
              const Text(
                'كل ما يعينك في كتاب الله في هامش واحد',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'الإصدار 1.0.0',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'مصحف وتلاوة وتعلّم وأذكار ومواقيت وقبلة، '
                'كلها محفوظة على هاتفك وتعمل بهدوء في أي مكان.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.7,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const MarginFrame(
          marginLabel: 'إهداء',
          child: Column(
            children: [
              HamishIconView(
                icon: HamishIcon.star,
                size: 34,
                color: AppColors.goldDark,
              ),
              SizedBox(height: 10),
              Text(
                'صدقة جارية لروح شهداء الجزيرة إسلانج',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 28,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'تقبلهم الله في الشهداء وجعل هذا العمل نوراً لهم',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  height: 1.8,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
        ),
        const SectionTitle(title: 'عن المطور'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.gold),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HamishIconView(
                icon: HamishIcon.settings,
                size: 30,
                color: AppColors.mosque,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'تخصص المطور',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'تطوير تطبيقات الهاتف والويب، وبناء منتجات عربية '
                      'مريحة لكل الأعمار تخدم الناس في السودان وخارجه.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        height: 1.7,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
