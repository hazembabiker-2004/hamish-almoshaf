import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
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
/// أيقونة الباب المفتوح تكبر 1.35 مرة بهالة ذهبية هادئة جداً، وحركة التكبير سلسة
/// وتقف مع تقليل الحركة. هدف لمس كل باب لا يقل عن 56، وحالة تركيز
/// واضحة بحلقة مسجدية للتنقل بلوحة المفاتيح كما تبرز حالات التركيز
/// في مرجع أنصت، واسم كل باب مكتوب كاملاً دائماً لا لون وحده،
/// يلتف ولا يقص بنقاط مهما كبر خط النظام.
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
                    child: _DoorButton(
                      door: hamishDoors[i],
                      selected: i == selectedIndex,
                      reduceMotion: reduceMotion,
                      onTap: () => onSelect(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DoorButton extends StatefulWidget {
  const _DoorButton({
    required this.door,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
  });

  final HamishDoor door;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  State<_DoorButton> createState() => _DoorButtonState();
}

class _DoorButtonState extends State<_DoorButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final HamishDoor door = widget.door;
    final bool selected = widget.selected;
    final bool reduceMotion = widget.reduceMotion;
    return Semantics(
      button: true,
      selected: selected,
      label: door.label,
      hint: selected
          ? 'الباب المفتوح الآن، اضغط للعودة لأعلى الصفحة'
          : 'يفتح صفحة ${door.loadingName}',
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (focused) => setState(() => _focused = focused),
        focusColor: AppColors.mist.withValues(alpha: 0.65),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          padding: const EdgeInsets.only(top: 3, bottom: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _focused ? AppColors.mosque : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AnimatedContainer(
                duration: reduceMotion ? Duration.zero : HamishMotion.small,
                curve: HamishMotion.curve,
                width: 34,
                height: 4,
                decoration: BoxDecoration(
                  color: selected ? AppColors.gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                width: 60,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    AnimatedOpacity(
                      duration:
                          reduceMotion ? Duration.zero : HamishMotion.small,
                      curve: HamishMotion.curve,
                      opacity: selected ? 1 : 0,
                      child: Container(
                        width: 56,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: RadialGradient(
                            colors: <Color>[
                              AppColors.gold.withValues(alpha: 0.22),
                              AppColors.gold.withValues(alpha: 0.04),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // الحجم نفسه يكبر 1.35 مرة، لا تحجيم بصري فقط،
                    // حتى يكون التكبير حقيقياً في البنية والقياس.
                    TweenAnimationBuilder<double>(
                      duration:
                          reduceMotion ? Duration.zero : HamishMotion.small,
                      // بلا ارتداد: تكبير هادئ بمنحنى الهامش وحده.
                      curve: HamishMotion.curve,
                      tween: Tween<double>(
                        begin: 1,
                        end: selected ? 1.35 : 1,
                      ),
                      builder:
                          (BuildContext context, double factor, Widget? _) {
                        return HamishIconView(
                          icon: door.icon,
                          size: 30 * factor,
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
              // الاسم مكتوب كاملاً دائماً: يلتف سطراً ثانياً
              // عند كبر خط النظام أو ضيق الشاشة ولا يقص
              // بنقاط أبداً، ويكبر الشريط نفسه معه فلا ينقص
              // من الصفحة شيء. بلا تصغير قسري (ع-9)؛ الاسم
              // الدلالي الكامل في عقدة الباب، فالنص المرئي
              // زخرفة مكررة لقارئ الشاشة. لونه ووزنه يتبدلان
              // بذوبان هادئ لا قفزة عند تبديل الباب.
              ExcludeSemantics(
                child: AnimatedDefaultTextStyle(
                  duration: reduceMotion ? Duration.zero : HamishMotion.small,
                  curve: HamishMotion.curve,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.35,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.mosqueDark : AppColors.ink,
                  ),
                  child: Text(
                    door.label,
                    maxLines: 2,
                    softWrap: true,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
