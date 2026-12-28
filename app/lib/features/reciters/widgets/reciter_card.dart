import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// بطاقة قارئ مضغوطة: صورة دائرية صغيرة لا تأخذ مساحة، الاسم
/// مكتوباً بجانبها، وزر مكتوب واضح، ونجمة مفضل باسمها. الضغط
/// يفتح لوحاً من الأسفل صورته كبيرة.
class ReciterCard extends StatelessWidget {
  const ReciterCard({
    super.key,
    required this.reciter,
    required this.favorite,
    required this.actionLabel,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  final Reciter reciter;
  final bool favorite;
  final String actionLabel;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold, width: 1.2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final Widget portrait = ExcludeSemantics(
                child: InkWell(
                  onTap: onOpen,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.gold, width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: DrawnPortrait(
                      seed: reciter.portraitSeed,
                      photoAsset: reciter.photoAsset,
                      height: 76,
                    ),
                  ),
                ),
              );
              final Widget nameNote = Column(
                crossAxisAlignment: constraints.maxWidth < 230
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  Text(
                    reciter.name,
                    textAlign: constraints.maxWidth < 230
                        ? TextAlign.center
                        : TextAlign.start,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 19,
                      height: 1.4,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reciter.note,
                    textAlign: constraints.maxWidth < 230
                        ? TextAlign.center
                        : TextAlign.start,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.goldDark,
                    ),
                  ),
                ],
              );
              // في عمودين ضيقين الصورة فوق الاسم فلا يتكسر
              // الاسم كلمة في كل سطر؛ وفي العريض بجانبه.
              if (constraints.maxWidth < 230) {
                return Column(
                  children: [
                    portrait,
                    const SizedBox(height: 10),
                    nameNote,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  portrait,
                  const SizedBox(width: 12),
                  Expanded(child: nameNote),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: FilledButton(
                  onPressed: onOpen,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const HamishIconView(
                        icon: HamishIcon.play,
                        size: 28,
                        color: AppColors.paper,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          actionLabel,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                selected: favorite,
                label: favorite
                    ? 'إزالة ${reciter.name} من المفضلين'
                    : 'جعل ${reciter.name} مفضلاً',
                onTap: onToggleFavorite,
                child: ExcludeSemantics(
                  child: InkWell(
                    onTap: onToggleFavorite,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 72,
                        minHeight: 56,
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: favorite ? AppColors.mist : AppColors.paperWarm,
                        border: Border.all(color: AppColors.goldDark),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          HamishIconView(
                            icon: HamishIcon.star,
                            size: 28,
                            color: favorite
                                ? AppColors.goldDark
                                : AppColors.mosque,
                          ),
                          Text(
                            favorite ? 'مفضل' : 'فضّله',
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
