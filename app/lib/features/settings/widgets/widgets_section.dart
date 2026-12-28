import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// قسم الـWidgets: معاينة مكتوبة لكل Widget وحجمه وزر إضافة نموذج،
/// بنفس ورق الهامش وحبره حتى تبدو على الشاشة الرئيسية من التطبيق نفسه.
class WidgetsSection extends StatelessWidget {
  const WidgetsSection({super.key});

  static const List<(HamishIcon, String, String, String)> _widgets = [
    (
      HamishIcon.star,
      'آية اليوم',
      'آية مختارة كل صباح بخط أميري',
      'حجم متوسط',
    ),
    (
      HamishIcon.minaret,
      'الصلاة القادمة',
      'اسم الصلاة ووقتها والمتبقي عليها',
      'حجم صغير',
    ),
    (
      HamishIcon.mushaf,
      'ورد اليوم',
      'تقدم وردك اليومي وموضع وقوفك',
      'حجم متوسط',
    ),
    (
      HamishIcon.tasbih,
      'السبحة',
      'عدّاد ذكر سريع من الشاشة الرئيسية',
      'حجم صغير',
    ),
    (
      HamishIcon.kaaba,
      'القبلة',
      'درجة القبلة وسهمها في لمحة',
      'حجم صغير',
    ),
    (
      HamishIcon.reciter,
      'تعلّم التلاوة',
      'أكمل درسك مع شيخك من حيث وقفت',
      'حجم كبير',
    ),
  ];

  void _addSample(BuildContext context, String name) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'هيكل نموذج: إضافة Widget «$name» تدخل مع ربط شاشة هاتفك الرئيسية.',
          style: const TextStyle(fontFamily: 'IBMPlexSansArabic'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'الـWidgets على شاشتك الرئيسية',
          subtitle:
              'بنفس ورق الهامش وحبره، مقروءة في الشمس وعلى الهواتف الضعيفة.',
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 560
                    ? 2
                    : 1;
            const gap = 14.0;
            final cardWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (icon, name, description, size) in _widgets)
                  SizedBox(
                    width: cardWidth,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paperWarm,
                        border: Border.all(color: AppColors.gold),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              HamishIconView(
                                icon: icon,
                                size: 32,
                                color: AppColors.mosque,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  name,
                                  style: const TextStyle(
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
                          const SizedBox(height: 8),
                          Text(
                            description,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            size,
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: () => _addSample(context, name),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.mosque,
                                foregroundColor: AppColors.paper,
                                textStyle: const TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: const Text('أضفه إلى شاشتي'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
