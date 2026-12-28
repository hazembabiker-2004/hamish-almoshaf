import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// بطاقة قارئ: صورة القارئ هي العنصر الأبرز، ثم الاسم مكتوباً كبيراً،
/// وزر مكتوب واضح، ونجمة مفضل باسمها المكتوب.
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
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold, width: 1.2),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onOpen,
            child: DrawnPortrait(
              seed: reciter.portraitSeed,
              photoAsset: reciter.photoAsset,
              height: 158,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  reciter.name,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  reciter.note,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final Widget action = SizedBox(
                      height: 52,
                      child: FilledButton.icon(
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
                        icon: const HamishIconView(
                          icon: HamishIcon.play,
                          size: 22,
                          color: AppColors.paper,
                        ),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(actionLabel),
                        ),
                      ),
                    );
                    final Widget favoriteButton = Semantics(
                      button: true,
                      selected: favorite,
                      label: favorite
                          ? 'إزالة ${reciter.name} من المفضلين'
                          : 'جعل ${reciter.name} مفضلاً',
                      child: InkWell(
                        onTap: onToggleFavorite,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 64,
                            minHeight: 52,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color:
                                favorite ? AppColors.mist : AppColors.paperWarm,
                            border: Border.all(color: AppColors.goldDark),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              HamishIconView(
                                icon: HamishIcon.star,
                                size: 22,
                                color: favorite
                                    ? AppColors.goldDark
                                    : AppColors.mosque,
                              ),
                              Text(
                                favorite ? 'مفضل' : 'فضّل',
                                style: const TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                    // في بطاقة العمودين الضيقة يتكدس الزرّان حتى لا ينقصّ
                    // اسم الزر ولا يصغر هدف اللمس.
                    if (constraints.maxWidth < 230) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          action,
                          const SizedBox(height: 8),
                          favoriteButton,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: action),
                        const SizedBox(width: 10),
                        favoriteButton,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
