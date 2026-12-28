/// عناصر واجهة الورد والختمة والحفظ بأسلوب «الهامش الحيّ» المعتمد:
/// بطاقة بهامش ذهبي في جهة البداية، شرائح أنصت، خطوط المشروع،
/// أهداف لمس لا تقل عن 48، وتجاوب من 280 إلى الشاشات الواسعة.
library;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// أرقام عربية مشرقية كما في النموذج المعتمد.
String wirdArabicNumber(int value) {
  const List<String> digits = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  final String sign = value < 0 ? '-' : '';
  return sign +
      value
          .abs()
          .toString()
          .split('')
          .map((String digit) => digits[int.parse(digit)])
          .join();
}

/// عنوان قسم بأميري وقور مع أيقونة رسمية من أيقونات المشروع.
class WirdSectionTitle extends StatelessWidget {
  const WirdSectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.trailing,
  });

  final HamishIcon icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        HamishIconView(icon: icon, size: 26, color: AppColors.mosque),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: AppFonts.amiri,
              fontSize: 25,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// بطاقة بهامش ذهبي في جهة البداية كما في بطاقات «اليوم».
class WirdMarginCard extends StatelessWidget {
  const WirdMarginCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        borderRadius: BorderRadius.circular(18),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: <Widget>[
            const PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: ColoredBox(color: AppColors.gold),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 24, 18),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

/// نص متن الواجهة بخط المشروع.
class WirdBodyText extends StatelessWidget {
  const WirdBodyText(this.text, {super.key, this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: muted ? 14.5 : 16,
        height: 1.8,
        color: muted ? AppColors.ink.withValues(alpha: 0.72) : AppColors.ink,
      ),
    );
  }
}

/// شريط تقدم هادئ بلون مسجدي على ضباب ذهبي.
class WirdProgressBar extends StatelessWidget {
  const WirdProgressBar({
    super.key,
    required this.fraction,
    required this.semanticLabel,
  });

  /// نسبة التقدم 0..1 وتقصّ عند الطرفين.
  final double fraction;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final double clamped = fraction.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel,
      child: Container(
        height: 12,
        decoration: BoxDecoration(
          color: AppColors.mist,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: clamped,
              heightFactor: 1,
              child: const ColoredBox(color: AppColors.mosque),
            ),
          ),
        ),
      ),
    );
  }
}

/// شريحة اختيار بأسلوب شرائح أنصت في «اليوم».
class WirdChoiceChip extends StatelessWidget {
  const WirdChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? AppColors.mosque : AppColors.paperWarm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            alignment: Alignment.center,
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 15.5,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.paperWarm : AppColors.mosqueDark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// عدّاد خطوات بعنوان وقيمة وأزرار نقص وزيادة كبيرة اللمس.
class WirdStepper extends StatelessWidget {
  const WirdStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 100000,
    this.step = 1,
    this.suffix = '',
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label ${wirdArabicNumber(value)}$suffix',
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 8,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 16,
              height: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _StepButton(
                semanticLabel: 'إنقاص $label',
                glyph: '−',
                onTap: value > min
                    ? () => onChanged((value - step).clamp(min, max))
                    : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 72),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                child: Text(
                  '${wirdArabicNumber(value)}$suffix',
                  style: const TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 18,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              _StepButton(
                semanticLabel: 'زيادة $label',
                glyph: '+',
                onTap: value < max
                    ? () => onChanged((value + step).clamp(min, max))
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.semanticLabel,
    required this.glyph,
    required this.onTap,
  });

  final String semanticLabel;
  final String glyph;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Material(
        color: enabled ? AppColors.paper : AppColors.mist,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: AppColors.gold.withValues(alpha: enabled ? 0.8 : 0.4),
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            alignment: Alignment.center,
            child: Text(
              glyph,
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 22,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: enabled
                    ? AppColors.mosqueDark
                    : AppColors.ink.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر فعل رئيسي أو هادئ بعرض مرن يلتف عند الضيق وخط 200%.
class WirdActionButton extends StatelessWidget {
  const WirdActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final HamishIcon? icon;

  @override
  Widget build(BuildContext context) {
    final Color foreground =
        primary ? AppColors.paperWarm : AppColors.mosqueDark;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      child: Material(
        color: primary ? AppColors.mosque : AppColors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: primary ? AppColors.mosque : AppColors.gold,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  HamishIconView(icon: icon!, size: 20, color: foreground),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 16,
                      height: 1.55,
                      fontWeight: FontWeight.w700,
                      color: foreground,
                    ),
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

/// شبكة حضور ٢٨ يوماً: سبعة أعمدة، اليوم آخرها بإطار ذهبي غامق،
/// والفائت ضبابي هادئ بلا علامة عقاب.
class WirdPresenceGrid extends StatelessWidget {
  const WirdPresenceGrid({super.key, required this.presence});

  /// حضور الأيام من الأقدم إلى اليوم، وطوله ٢٨.
  final List<bool> presence;

  @override
  Widget build(BuildContext context) {
    final int count = presence.where((bool present) => present).length;
    return Semantics(
      label: 'شبكة حضور ${wirdArabicNumber(presence.length)} يوماً، '
          'حضرت ${wirdArabicNumber(count)} منها',
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: presence.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 7,
          mainAxisSpacing: 7,
          crossAxisSpacing: 7,
        ),
        itemBuilder: (BuildContext context, int index) {
          final bool present = presence[index];
          final bool isToday = index == presence.length - 1;
          return Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: present ? AppColors.mosque : AppColors.mist,
              border: Border.all(
                color: isToday ? AppColors.goldDark : AppColors.gold,
                width: isToday ? 3 : 2,
              ),
            ),
            alignment: Alignment.center,
            child: present
                ? const HamishIconView(
                    icon: HamishIcon.check,
                    size: 16,
                    color: AppColors.paperWarm,
                  )
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Text(
                        wirdArabicNumber(index + 1),
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 12,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: AppColors.ink.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}
