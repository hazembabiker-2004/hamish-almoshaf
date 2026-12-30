/// عناصر واجهة الورد والختمة والحفظ بأسلوب «الهامش الحيّ» المعتمد:
/// بطاقة بهامش ذهبي في جهة البداية، شرائح أنصت، خطوط المشروع،
/// أهداف لمس لا تقل عن 56، وتجاوب من 280 إلى الشاشات الواسعة.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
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
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.paperWarm, AppColors.mist],
            ),
            border: Border.all(color: AppColors.gold, width: 1.7),
          ),
          alignment: Alignment.center,
          child: HamishIconView(icon: icon, size: 25, color: AppColors.mosque),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontFamily: AppFonts.amiri,
                fontSize: 25,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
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
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.paperWarm, AppColors.paper],
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          children: <Widget>[
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[AppColors.gold, AppColors.mosque],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: 10,
              top: 10,
              child: Opacity(
                opacity: 0.15,
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: 32,
                  color: AppColors.goldDark,
                ),
              ),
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

/// شريط تقدم هادئ ينساب لقيمته الجديدة بلا قفز، بتدرج
/// مسجدي إلى ذهبي وسنّ نور عند رأسه.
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
        height: 13,
        decoration: BoxDecoration(
          color: AppColors.mist,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: HamishMotion.durationFor(context, HamishMotion.progress),
            curve: HamishMotion.curve,
            builder: (BuildContext context, double value, Widget? child) {
              return Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: value,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[AppColors.mosque, AppColors.gold],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// حلقة تقدم الورد والختمة: قوس مذهّب يمتلئ بحركة هادئة
/// حول النسبة المكتوبة، فترى العين مقدارك من أول نظرة
/// بلا حساب. النسبة نصاً داخلها دائماً فلا معنى باللون وحده.
class WirdProgressRing extends StatelessWidget {
  const WirdProgressRing({
    super.key,
    required this.fraction,
    required this.centerLabel,
    required this.semanticLabel,
    this.size = 118,
  });

  final double fraction;
  final String centerLabel;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double clamped = fraction.clamp(0.0, 1.0);
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: HamishMotion.durationFor(context, HamishMotion.progress),
            curve: HamishMotion.curve,
            builder: (BuildContext context, double value, Widget? child) {
              return CustomPaint(
                painter: _WirdRingPainter(
                  fraction: value,
                  trackColor: AppColors.mist,
                  startColor: AppColors.mosque,
                  endColor: AppColors.gold,
                  borderColor: AppColors.gold.withValues(alpha: 0.55),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      centerLabel,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 21,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WirdRingPainter extends CustomPainter {
  const _WirdRingPainter({
    required this.fraction,
    required this.trackColor,
    required this.startColor,
    required this.endColor,
    required this.borderColor,
  });

  final double fraction;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - 8;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius + 5,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        Paint()
          ..shader = SweepGradient(
            startAngle: -math.pi / 2,
            endAngle: math.pi * 1.5,
            colors: <Color>[startColor, endColor],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round,
      );
      final double angle = -math.pi / 2 + math.pi * 2 * fraction;
      canvas.drawCircle(
        Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        ),
        6,
        Paint()..color = endColor,
      );
    }
  }

  @override
  bool shouldRepaint(_WirdRingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.borderColor != borderColor;
}

/// بلاطة رقم صغيرة للورد والختمة: عنوان فوق وقيمة بارزة
/// تحت، في صف يلتف عند الضيق وخط النظام المكبّر.
class WirdStatTile extends StatelessWidget {
  const WirdStatTile({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 128),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 13.5,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 17.5,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
        ],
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
      onTap: onTap,
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: HamishMotion.durationFor(context, HamishMotion.small),
          curve: HamishMotion.curve,
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paperWarm,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.gold, width: 1.5),
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: AppColors.mosque.withValues(alpha: 0.32),
                      blurRadius: 13,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (selected) ...<Widget>[
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 20,
                        color: AppColors.paperWarm,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 15.5,
                          height: 1.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? AppColors.paperWarm
                              : AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ],
                ),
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
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 16,
            height: 1.6,
            fontWeight: FontWeight.w700,
            color: AppColors.mosqueDark,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _StepButton(
              semanticLabel: 'إنقاص $label',
              glyph: '−',
              word: 'إنقاص',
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
                style: TextStyle(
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
              word: 'زيادة',
              onTap: value < max
                  ? () => onChanged((value + step).clamp(min, max))
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.semanticLabel,
    required this.glyph,
    required this.word,
    required this.onTap,
  });

  final String semanticLabel;
  final String glyph;

  /// الاسم المكتوب بجانب الرمز، فلا رمز وحده بصرياً (ع-4).
  final String word;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      onTap: onTap,
      child: ExcludeSemantics(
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
              constraints: const BoxConstraints(minWidth: 76, minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    glyph,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: enabled
                          ? AppColors.mosqueDark
                          : AppColors.ink.withValues(alpha: 0.72),
                    ),
                  ),
                  Text(
                    word,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w800,
                      color: enabled
                          ? AppColors.mosqueDark
                          : AppColors.ink.withValues(alpha: 0.72),
                    ),
                  ),
                ],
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
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: primary ? AppColors.mosque : AppColors.paper,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: primary ? AppColors.mosque : AppColors.gold,
              width: 1.5,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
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
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return Semantics(
      label: 'شبكة حضور ${wirdArabicNumber(presence.length)} يوماً، '
          'حضرت ${wirdArabicNumber(count)} منها',
      child: ExcludeSemantics(
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: presence.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: textScale > 1.4 ? 4 : 7,
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
          ),
          itemBuilder: (BuildContext context, int index) {
            final bool present = presence[index];
            final bool isToday = index == presence.length - 1;
            return HamishEntrance(
              index: index % 7 + index ~/ 7,
              rise: 8,
              child: Container(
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
                    ? HamishIconView(
                        icon: HamishIcon.check,
                        size: 16,
                        color: AppColors.paperWarm,
                      )
                    : Padding(
                        padding: const EdgeInsets.all(2),
                        child: Text(
                          wirdArabicNumber(index + 1),
                          softWrap: false,
                          style: TextStyle(
                            fontFamily: AppFonts.plexArabic,
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink.withValues(alpha: 0.72),
                          ),
                        ),
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// سلسلة الدوام الحالية من حضور آخر الأيام: أيام متتالية
/// تنتهي اليوم، أو أمس إن لم يحضر اليوم بعد فلا تنكسر
/// السلسلة قبل أن يبدأ يومه، وفوات يوم لا يصفّر حضوره
/// الماضي في الشبكة أبداً.
int wirdCurrentStreak(List<bool> presence) {
  int index = presence.length - 1;
  if (index >= 0 && !presence[index]) {
    index--;
  }
  int streak = 0;
  while (index >= 0 && presence[index]) {
    streak++;
    index--;
  }
  return streak;
}

/// بطاقة «داوم» للورد: سلسلة أيامك المتتالية في مدالية
/// نور، وشريط آخر سبعة أيام بحلقات حضور واليوم مميز،
/// وتقدم ورد اليوم، في أول نظرة كما في تطبيقات الدوام
/// لكن بهوية الهامش وبلا عقاب ولا تصفير عند فوات يوم.
class WirdDawamHero extends StatelessWidget {
  const WirdDawamHero({
    super.key,
    required this.presence,
    required this.today,
    required this.done,
    required this.goal,
    required this.unitLabel,
  });

  /// حضور آخر ٢٨ يوماً من الأقدم إلى اليوم.
  final List<bool> presence;
  final DateTime today;
  final int done;
  final int goal;

  /// وحدة الهدف مكتوبة: آية أو صفحة.
  final String unitLabel;

  static const List<String> _weekdayShort = <String>[
    'اث',
    'ثلا',
    'أر',
    'خم',
    'جم',
    'سب',
    'أحد',
  ];

  @override
  Widget build(BuildContext context) {
    final int streak = wirdCurrentStreak(presence);
    final List<bool> week =
        presence.length <= 7 ? presence : presence.sublist(presence.length - 7);
    final double fraction = goal <= 0 ? 0 : (done / goal).clamp(0.0, 1.0);
    final bool reached = goal > 0 && done >= goal;
    final String streakText = switch (streak) {
      0 => 'ابدأ سلسلتك اليوم',
      1 => 'يومك الأول في السلسلة',
      2 => 'يومان على التوالي',
      _ => '${wirdArabicNumber(streak)} أيام على التوالي',
    };
    return Semantics(
      label: 'داوم على وردك: $streakText، وردك اليوم '
          '${wirdArabicNumber(done)} من ${wirdArabicNumber(goal)} '
          '$unitLabel${reached ? '، أتممته' : ''}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: <Color>[AppColors.mosque, AppColors.mosqueDark],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.gold, width: 1.6),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.mosqueDark.withValues(alpha: 0.35),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  // مدالية السلسلة: فانوس وعدد الأيام ينساب
                  // رقمه عند زيادته بدل قفزه.
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.paperWarm.withValues(alpha: 0.14),
                      border: Border.all(color: AppColors.gold, width: 2),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          HamishIconView(
                            icon: HamishIcon.lantern,
                            size: 24,
                            color: AppColors.gold,
                          ),
                          HamishAnimatedInt(
                            value: streak,
                            format: wirdArabicNumber,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 20,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.paperWarm,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'داوم على وردك',
                          style: TextStyle(
                            fontFamily: AppFonts.amiri,
                            fontSize: 27,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: AppColors.paperWarm,
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: HamishMotion.durationFor(
                            context,
                            HamishMotion.small,
                          ),
                          switchInCurve: HamishMotion.enterCurve,
                          switchOutCurve: HamishMotion.exitCurve,
                          child: Text(
                            streakText,
                            key: ValueKey<String>(streakText),
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 16,
                              height: 1.6,
                              fontWeight: FontWeight.w700,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                        Text(
                          reached
                              ? 'ورد اليوم تام، تقبل الله'
                              : 'وردك اليوم ${wirdArabicNumber(done)} من '
                                  '${wirdArabicNumber(goal)} $unitLabel',
                          style: TextStyle(
                            fontFamily: AppFonts.plexArabic,
                            fontSize: 15,
                            height: 1.6,
                            color: AppColors.paperWarm.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // شريط الأسبوع: سبع حلقات تدخل متدرجة،
              // الحاضر ممتلئ بعلامة واليوم بإطار ذهبي.
              Row(
                children: <Widget>[
                  for (int i = 0; i < week.length; i++)
                    Expanded(child: _weekDay(context, week, i)),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: fraction),
                  duration:
                      HamishMotion.durationFor(context, HamishMotion.progress),
                  curve: HamishMotion.enterCurve,
                  builder: (BuildContext context, double value, Widget? child) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 9,
                      backgroundColor:
                          AppColors.paperWarm.withValues(alpha: 0.22),
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _weekDay(BuildContext context, List<bool> week, int index) {
    final bool present = week[index];
    final bool isToday = index == week.length - 1;
    final DateTime day =
        today.subtract(Duration(days: week.length - 1 - index));
    return HamishEntrance(
      index: index,
      rise: 10,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              width: isToday ? 42 : 36,
              height: isToday ? 42 : 36,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: present
                    ? AppColors.gold
                    : AppColors.paperWarm.withValues(alpha: 0.14),
                border: Border.all(
                  color: isToday
                      ? AppColors.paperWarm
                      : AppColors.gold.withValues(alpha: 0.65),
                  width: isToday ? 2.6 : 1.4,
                ),
              ),
              alignment: Alignment.center,
              child: present
                  ? HamishIconView(
                      icon: HamishIcon.check,
                      size: 18,
                      color: AppColors.mosqueDark,
                    )
                  : Text(
                      wirdArabicNumber(day.day),
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppColors.paperWarm.withValues(alpha: 0.85),
                      ),
                    ),
            ),
            const SizedBox(height: 4),
            Text(
              isToday ? 'اليوم' : _weekdayShort[day.weekday - 1],
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 12.5,
                height: 1.3,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                color: isToday
                    ? AppColors.gold
                    : AppColors.paperWarm.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
