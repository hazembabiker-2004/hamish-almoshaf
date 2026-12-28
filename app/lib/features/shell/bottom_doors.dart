import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// باب من أبواب التطبيق الخمسة الثابتة.
class HamishDoor {
  const HamishDoor(this.label, this.loadingName, this.icon);

  /// اسم الباب الظاهر تحت الأيقونة.
  final String label;

  /// اسم الصفحة كما يظهر في Loading عند فتحها.
  final String loadingName;

  final HamishIcon icon;
}

const List<HamishDoor> hamishDoors = <HamishDoor>[
  HamishDoor('اليوم', 'اليوم', HamishIcon.today),
  HamishDoor('المصحف', 'المصحف', HamishIcon.mushaf),
  HamishDoor('القراء', 'القراء والتلاوة', HamishIcon.reciter),
  HamishDoor('الأذكار', 'الأذكار', HamishIcon.tasbih),
  HamishDoor('المواقيت', 'الصلوات والقبلة', HamishIcon.minaret),
];

/// الأبواب السفلية الخمسة الثابتة بأيقونات إسلامية رسمية.
///
/// أيقونة الباب المفتوح تكبر 1.35 مرة بهالة ذهبية، وحركة التكبير سلسة
/// وتقف مع تقليل الحركة. هدف لمس كل باب لا يقل عن 56.
class BottomDoors extends StatelessWidget {
  const BottomDoors({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border(
          top: BorderSide(
            color: AppColors.gold.withValues(alpha: 0.55),
            width: 1.5,
          ),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Row(
              children: <Widget>[
                for (int i = 0; i < hamishDoors.length; i++)
                  Expanded(
                    child: _doorButton(context, i, reduceMotion),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _doorButton(BuildContext context, int index, bool reduceMotion) {
    final HamishDoor door = hamishDoors[index];
    final bool selected = index == selectedIndex;
    return Semantics(
      button: true,
      selected: selected,
      label: door.label,
      child: InkWell(
        onTap: () => onSelect(index),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: selected ? AppColors.gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: 52,
                height: 38,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    AnimatedOpacity(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      opacity: selected ? 1 : 0,
                      child: Container(
                        width: 48,
                        height: 38,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: RadialGradient(
                            colors: <Color>[
                              AppColors.gold.withValues(alpha: 0.42),
                              AppColors.gold.withValues(alpha: 0.08),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // الحجم نفسه يكبر 1.35 مرة، لا تحجيم بصري فقط،
                    // حتى يكون التكبير حقيقياً في البنية والقياس.
                    TweenAnimationBuilder<double>(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      tween: Tween<double>(
                        begin: 1,
                        end: selected ? 1.35 : 1,
                      ),
                      builder:
                          (BuildContext context, double factor, Widget? _) {
                        return HamishIconView(
                          icon: door.icon,
                          size: 25 * factor,
                          color: selected
                              ? AppColors.goldDark
                              : AppColors.ink.withValues(alpha: 0.72),
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                door.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? AppColors.mosqueDark
                      : AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
