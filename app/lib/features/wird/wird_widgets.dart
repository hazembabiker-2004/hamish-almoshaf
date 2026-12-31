/// عناصر واجهة الورد والختمة والحفظ بهوية «الهامش الحيّ»:
/// بطل محراب حيّ بتذهيب مطفي وحلقة تقدم كبيرة متحركة، بطاقات
/// بإطار مزدوج وهامش مسبحة، أبواب أقسام مقوسة، أرقام تنساب،
/// دخول متدرج موجي، واحتفال هادئ عند الإتمام. أهداف اللمس
/// لا تقل عن 56، وتجاوب من 280 إلى الشاشات الواسعة، وخط
/// مكبّر وتقليل حركة محترمان في كل عنصر.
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

/// نغمة قسم من أقسام الصفحة الثلاثة: لكل قسم لونه وأيقونته
/// حتى تتميز بطاقاته من أول نظرة ولا تختلط بغيره.
enum WirdTone {
  /// الورد اليومي: أخضر مسجدي وعلامة مصحف.
  daily,

  /// خطة الختمة: ذهب مقروء وفانوس.
  khatma,

  /// الحفظ والمراجعة: طيني وقور ومصحف.
  hifz,

  /// بطاقة عامة بلا قسم.
  plain,
}

/// لون تمييز النغمة نصاً وأيقونة وحداً على الورق.
Color wirdToneColor(WirdTone tone) => switch (tone) {
      WirdTone.daily => AppColors.mosque,
      WirdTone.khatma => AppColors.goldDark,
      WirdTone.hifz => AppColors.clay,
      WirdTone.plain => AppColors.goldDark,
    };

/// أيقونة النغمة الرسمية من أيقونات المشروع.
HamishIcon wirdToneIcon(WirdTone tone) => switch (tone) {
      WirdTone.daily => HamishIcon.bookmark,
      WirdTone.khatma => HamishIcon.lantern,
      WirdTone.hifz => HamishIcon.mushaf,
      WirdTone.plain => HamishIcon.star,
    };

/// لون سطح البطل العميق من لوحة اللون المختار: زرها الرئيسي
/// مغمّقاً أو مفتّحاً بحسب نصه، فيبقى التباين مضموناً في
/// الوضعين وكل ألوان التطبيق.
Color _heroDeep() {
  final HamishPalette palette = AppColors.palette;
  final bool lightText = palette.onPrimaryButton.computeLuminance() > 0.4;
  return Color.lerp(
    palette.primaryButton,
    lightText ? Colors.black : Colors.white,
    0.38,
  )!;
}

/// ذهب مقروء على سطح البطل العميق: ذهب اللوحة مقرباً من لون
/// نص البطل حتى يقرأ صغيراً وكبيراً.
Color _heroGold() => Color.lerp(
      AppColors.palette.gold,
      AppColors.palette.onPrimaryButton,
      0.42,
    )!;

/// مسار قوس محراب مدبب القمة داخل مستطيل، قاعدته مفتوحة
/// إلى أسفل المستطيل كما في محاريب المساجد.
Path wirdArchPath(Rect rect) {
  final double w = rect.width;
  final double h = rect.height;
  final double peakY = rect.top;
  final double shoulderY = rect.top + h * 0.30;
  return Path()
    ..moveTo(rect.left, rect.bottom)
    ..lineTo(rect.left, shoulderY)
    ..quadraticBezierTo(
      rect.left,
      rect.top + h * 0.08,
      rect.left + w * 0.30,
      rect.top + h * 0.045,
    )
    ..quadraticBezierTo(
      rect.left + w * 0.44,
      rect.top + h * 0.015,
      rect.center.dx,
      peakY,
    )
    ..quadraticBezierTo(
      rect.right - w * 0.44,
      rect.top + h * 0.015,
      rect.right - w * 0.30,
      rect.top + h * 0.045,
    )
    ..quadraticBezierTo(
      rect.right,
      rect.top + h * 0.08,
      rect.right,
      shoulderY,
    )
    ..lineTo(rect.right, rect.bottom);
}

/// قصّ على هيئة قوس محراب مغلق القاعدة، لمداليات الأقسام
/// وأبوابها.
class WirdArchClipper extends CustomClipper<Path> {
  const WirdArchClipper();

  @override
  Path getClip(Size size) {
    final Path arch = wirdArchPath(Offset.zero & size);
    return arch
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(WirdArchClipper oldClipper) => false;
}

/// نجمة ثمانية صغيرة كنجوم التذهيب في الهوامش.
Path _eightStar(Offset center, double radius) {
  final Path path = Path();
  for (int i = 0; i < 16; i++) {
    final double r = i.isEven ? radius : radius * 0.45;
    final double angle = -math.pi / 2 + i * math.pi / 8;
    final Offset point = Offset(
      center.dx + r * math.cos(angle),
      center.dy + r * math.sin(angle),
    );
    if (i == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}

/// زخرفة بطل المحراب: أقواس متداخلة بتذهيب مطفي، نجوم
/// ثمانية خافتة في الهامشين، وهالة نور خلف الحلقة، وحبات
/// مسبحة على قاعدة المحراب. كلها زخرف لا يحمل معنى وحده.
class _MihrabPainter extends CustomPainter {
  const _MihrabPainter({
    required this.gold,
    required this.glow,
    required this.completed,
  });

  final Color gold;
  final Color glow;
  final bool completed;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    // هالة نور هادئة خلف موضع الحلقة في قلب المحراب.
    final Offset glowCenter = Offset(size.width / 2, size.height * 0.52);
    canvas.drawCircle(
      glowCenter,
      size.shortestSide * 0.46,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            glow.withValues(alpha: completed ? 0.34 : 0.20),
            glow.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(
          center: glowCenter,
          radius: size.shortestSide * 0.46,
        )),
    );
    // ثلاثة أقواس متداخلة تتناقص شفافيتها إلى الداخل.
    for (int i = 0; i < 3; i++) {
      final double inset = 10.0 + i * 13;
      final Rect archRect = Rect.fromLTRB(
        inset,
        12 + i * 10,
        size.width - inset,
        size.height - 6,
      );
      canvas.drawPath(
        wirdArchPath(archRect),
        Paint()
          ..color = gold.withValues(alpha: 0.55 - i * 0.15)
          ..style = PaintingStyle.stroke
          ..strokeWidth = i == 0 ? 1.8 : 1.2,
      );
    }
    // نجوم التذهيب في الهامشين العلويين وعلى القاعدة.
    final Paint starPaint = Paint()
      ..color = gold.withValues(alpha: completed ? 0.85 : 0.5);
    for (final Offset spot in <Offset>[
      const Offset(30, 34),
      Offset(size.width - 30, 34),
      Offset(22, size.height * 0.42),
      Offset(size.width - 22, size.height * 0.42),
    ]) {
      canvas.drawPath(_eightStar(spot, 7), starPaint);
    }
    // حبات مسبحة على قاعدة المحراب.
    final Paint beadPaint = Paint()..color = gold.withValues(alpha: 0.55);
    const int beads = 15;
    for (int i = 0; i < beads; i++) {
      final double x = full.left + 26 + (size.width - 52) * i / (beads - 1);
      canvas.drawCircle(Offset(x, size.height - 13), 2.2, beadPaint);
    }
    // قمة المحراب: نجمة أكبر عند الاكتمال احتفالاً هادئاً.
    canvas.drawPath(
      _eightStar(Offset(size.width / 2, 20), completed ? 11 : 8),
      Paint()..color = gold.withValues(alpha: completed ? 1 : 0.75),
    );
  }

  @override
  bool shouldRepaint(_MihrabPainter oldDelegate) =>
      oldDelegate.gold != gold ||
      oldDelegate.glow != glow ||
      oldDelegate.completed != completed;
}

/// إطار قوس محراب مرسوم فوق مدالية مقصوصة بهيئته، فلا
/// يقصّ القصّ حدودها كما يفعل حدّ الحاوية المستطيل.
class WirdArchFrame extends StatelessWidget {
  const WirdArchFrame({
    super.key,
    required this.child,
    required this.borderColor,
    this.borderWidth = 1.6,
  });

  final Widget child;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _ArchOutlinePainter(
        color: borderColor,
        width: borderWidth,
      ),
      child: ClipPath(clipper: const WirdArchClipper(), child: child),
    );
  }
}

class _ArchOutlinePainter extends CustomPainter {
  const _ArchOutlinePainter({required this.color, required this.width});

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final Path arch = wirdArchPath(
      Rect.fromLTRB(
        width / 2,
        width / 2,
        size.width - width / 2,
        size.height - width / 2,
      ),
    )
      ..lineTo(size.width - width / 2, size.height - width / 2)
      ..lineTo(width / 2, size.height - width / 2)
      ..close();
    canvas.drawPath(
      arch,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_ArchOutlinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.width != width;
}

/// انضغاط هادئ تحت الإصبع لأزرار الورد وشرائحه، يحترم
/// تقليل الحركة فلا يتحرك عندها.
class WirdPressScale extends StatefulWidget {
  const WirdPressScale({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<WirdPressScale> createState() => _WirdPressScaleState();
}

class _WirdPressScaleState extends State<WirdPressScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final bool reduce = HamishMotion.reduceMotionOf(context);
    return Listener(
      onPointerDown: widget.enabled
          ? (PointerDownEvent event) => setState(() => _pressed = true)
          : null,
      onPointerUp: widget.enabled
          ? (PointerUpEvent event) => setState(() => _pressed = false)
          : null,
      onPointerCancel: widget.enabled
          ? (PointerCancelEvent event) => setState(() => _pressed = false)
          : null,
      child: AnimatedScale(
        scale: _pressed && !reduce ? 0.965 : 1,
        duration: HamishMotion.durationFor(
          context,
          _pressed ? HamishMotion.press : HamishMotion.pressRelease,
        ),
        curve: HamishMotion.enterCurve,
        child: widget.child,
      ),
    );
  }
}

/// عنوان قسم: مدالية قوس محراب بأيقونة القسم، عنوان أميري
/// وقور، وفاصل تذهيب بنجمة يمتد في الهامش.
class WirdSectionTitle extends StatelessWidget {
  const WirdSectionTitle({
    super.key,
    required this.icon,
    required this.title,
    this.tone = WirdTone.plain,
    this.trailing,
  });

  final HamishIcon icon;
  final String title;
  final WirdTone tone;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Color accent = wirdToneColor(tone);
    return Row(
      children: <Widget>[
        WirdArchFrame(
          borderColor: AppColors.gold,
          borderWidth: 1.7,
          child: Container(
            width: 48,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.paperWarm,
                  AppColors.mist.withValues(alpha: 0.75),
                ],
              ),
            ),
            alignment: const Alignment(0, 0.25),
            child: HamishIconView(icon: icon, size: 26, color: accent),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontFamily: AppFonts.amiri,
                fontSize: 25,
                height: 1.45,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        ),
        if (MediaQuery.textScalerOf(context).scale(1) <= 1.4) ...<Widget>[
          const SizedBox(width: 10),
          SizedBox(
            width: 54,
            child: ExcludeSemantics(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      height: 1.4,
                      color: AppColors.gold.withValues(alpha: 0.65),
                    ),
                  ),
                  const SizedBox(width: 4),
                  HamishIconView(
                    icon: HamishIcon.star,
                    size: 13,
                    color: AppColors.goldDark,
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 12,
                    height: 1.4,
                    color: AppColors.gold.withValues(alpha: 0.65),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (trailing != null) ...<Widget>[
          const SizedBox(width: 10),
          trailing!,
        ],
      ],
    );
  }
}

/// بطاقة الهامش الحيّ: إطار مزدوج بتذهيب مطفي، شريط هامش
/// في جهة البداية بلون القسم وحبات مسبحة، ونجوم زوايا
/// خافتة. النغمة تميز بطاقة كل قسم عن غيرها.
class WirdMarginCard extends StatelessWidget {
  const WirdMarginCard({
    super.key,
    required this.child,
    this.tone = WirdTone.plain,
  });

  final Widget child;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final Color accent = wirdToneColor(tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.paperWarm, AppColors.paper],
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.09),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: <Widget>[
            // الإطار الداخلي الثاني كما في صفحات المصحف المذهبة.
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.35),
                    ),
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
              ),
            ),
            // شريط الهامش بلون القسم وحباته.
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: 7,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[AppColors.gold, accent],
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: 12,
              bottom: 8,
              child: Opacity(
                opacity: 0.13,
                child: HamishIconView(
                  icon: wirdToneIcon(tone),
                  size: 34,
                  color: accent,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 25, 18),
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
        color: muted ? AppColors.ink.withValues(alpha: 0.78) : AppColors.ink,
      ),
    );
  }
}

/// شريط تقدم هادئ ينساب لقيمته الجديدة بلا قفز، بتدرج
/// مسجدي إلى ذهبي وحبة نور عند رأسه.
class WirdProgressBar extends StatelessWidget {
  const WirdProgressBar({
    super.key,
    required this.fraction,
    required this.semanticLabel,
    this.tone = WirdTone.plain,
  });

  /// نسبة التقدم 0..1 وتقصّ عند الطرفين.
  final double fraction;
  final String semanticLabel;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final double clamped = fraction.clamp(0.0, 1.0);
    final Color accent = wirdToneColor(tone);
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: Container(
          height: 14,
          decoration: BoxDecoration(
            color: AppColors.mist.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: clamped),
              duration:
                  HamishMotion.durationFor(context, HamishMotion.progress),
              curve: HamishMotion.enterCurve,
              builder: (BuildContext context, double value, Widget? child) {
                return LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints box) {
                    final double headX = box.maxWidth * value;
                    return Stack(
                      children: <Widget>[
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: value,
                            heightFactor: 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: <Color>[accent, AppColors.gold],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (value > 0.01)
                          PositionedDirectional(
                            start: (headX - 7).clamp(0, box.maxWidth - 14),
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.paperWarm,
                                  border: Border.all(
                                    color: AppColors.goldDark,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// حلقة تقدم كبيرة: قوس مذهّب يمتلئ بحركة هادئة حول النسبة
/// المكتوبة، تحيطه حبات أجزاء ثلاثون كحبات المسبحة، ورأس
/// نور عند طرف القوس. النسبة نصاً داخلها دائماً فلا معنى
/// باللون وحده، وعند التمام تتوجها نجمة.
class WirdProgressRing extends StatelessWidget {
  const WirdProgressRing({
    super.key,
    required this.fraction,
    required this.centerLabel,
    required this.semanticLabel,
    this.size = 132,
    this.subLabel,
    this.onDark = false,
    this.tone = WirdTone.plain,
  });

  final double fraction;
  final String centerLabel;
  final String semanticLabel;
  final double size;
  final String? subLabel;

  /// على سطح البطل العميق: نص وحلقة بلوني البطل المضمونين.
  final bool onDark;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final double clamped = fraction.clamp(0.0, 1.0);
    final bool completed = clamped >= 1;
    final Color textColor =
        onDark ? AppColors.palette.onPrimaryButton : AppColors.mosqueDark;
    final Color subColor = onDark
        ? AppColors.palette.onPrimaryButton.withValues(alpha: 0.88)
        : AppColors.ink.withValues(alpha: 0.78);
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: clamped),
            duration: HamishMotion.durationFor(
              context,
              const Duration(milliseconds: 900),
            ),
            curve: HamishMotion.enterCurve,
            builder: (BuildContext context, double value, Widget? child) {
              return CustomPaint(
                painter: _WirdRingPainter(
                  fraction: value,
                  trackColor: onDark
                      ? AppColors.palette.onPrimaryButton
                          .withValues(alpha: 0.22)
                      : AppColors.mist,
                  startColor: onDark ? _heroGold() : wirdToneColor(tone),
                  endColor: onDark
                      ? AppColors.palette.onPrimaryButton
                      : AppColors.gold,
                  beadColor: onDark
                      ? _heroGold().withValues(alpha: 0.8)
                      : AppColors.gold.withValues(alpha: 0.75),
                  completed: completed && value >= 0.999,
                ),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(size * 0.16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (completed)
                            HamishIconView(
                              icon: HamishIcon.star,
                              size: size * 0.16,
                              color: onDark ? _heroGold() : AppColors.goldDark,
                            ),
                          Text(
                            centerLabel,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: size * 0.21,
                              height: 1.3,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          if (subLabel != null)
                            Text(
                              subLabel!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: AppFonts.plexArabic,
                                fontSize: size * 0.105,
                                height: 1.4,
                                fontWeight: FontWeight.w700,
                                color: subColor,
                              ),
                            ),
                        ],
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
    required this.beadColor,
    required this.completed,
  });

  final double fraction;
  final Color trackColor;
  final Color startColor;
  final Color endColor;
  final Color beadColor;
  final bool completed;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - size.shortestSide * 0.09;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    final double stroke = size.shortestSide * 0.085;
    // حبات الأجزاء الثلاثون حول الحلقة، الممتلئ منها بلون الذهب.
    const int beads = 30;
    for (int i = 0; i < beads; i++) {
      final double angle = -math.pi / 2 + math.pi * 2 * i / beads;
      final double beadRadius = radius + stroke * 0.95;
      final bool lit = i / beads <= fraction && fraction > 0;
      canvas.drawCircle(
        Offset(
          center.dx + beadRadius * math.cos(angle),
          center.dy + beadRadius * math.sin(angle),
        ),
        lit ? 2.6 : 1.8,
        Paint()..color = beadColor.withValues(alpha: lit ? 1 : 0.4),
      );
    }
    // إطار داخلي رفيع كإطار صفحة المصحف.
    canvas.drawCircle(
      center,
      radius - stroke * 0.95,
      Paint()
        ..color = beadColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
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
            colors: <Color>[startColor, endColor, startColor],
            stops: const <double>[0, 0.75, 1],
          ).createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      final double angle = -math.pi / 2 + math.pi * 2 * fraction;
      final Offset head = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      // هالة رأس القوس ثم حبته.
      canvas.drawCircle(
        head,
        stroke * 0.95,
        Paint()..color = endColor.withValues(alpha: 0.30),
      );
      canvas.drawCircle(head, stroke * 0.52, Paint()..color = endColor);
      canvas.drawCircle(
        head,
        stroke * 0.52,
        Paint()
          ..color = startColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
    if (completed) {
      canvas.drawPath(
        _eightStar(Offset(center.dx, center.dy - radius - stroke * 0.4), 9),
        Paint()..color = beadColor,
      );
    }
  }

  @override
  bool shouldRepaint(_WirdRingPainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.startColor != startColor ||
      oldDelegate.endColor != endColor ||
      oldDelegate.beadColor != beadColor ||
      oldDelegate.completed != completed;
}

/// بطل المحراب الحيّ لقسم من الأقسام: سطح عميق بأقواس
/// متداخلة وتذهيب مطفي، عنوان أميري، حلقة تقدم كبيرة في
/// قلب المحراب، ولوح سفلي شفاف لشريط الأسبوع أو الأرقام.
/// عند الاكتمال تشتد الهالة والنجوم احتفالاً هادئاً.
class WirdMihrabHero extends StatelessWidget {
  const WirdMihrabHero({
    super.key,
    required this.title,
    required this.subtitle,
    required this.fraction,
    required this.centerLabel,
    required this.centerCaption,
    required this.semanticLabel,
    required this.icon,
    this.footer,
    this.completed = false,
  });

  final String title;

  /// سطر تحت العنوان، قد يحمل أرقاماً منسابة.
  final Widget subtitle;
  final double fraction;
  final String centerLabel;
  final String centerCaption;
  final String semanticLabel;
  final HamishIcon icon;
  final Widget? footer;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final Color onHero = AppColors.palette.onPrimaryButton;
    final Color gold = _heroGold();
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.palette.primaryButton, _heroDeep()],
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.palette.gold, width: 1.7),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: _heroDeep().withValues(alpha: 0.42),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: CustomPaint(
              painter: _MihrabPainter(
                gold: gold,
                glow: gold,
                completed: completed,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 30, 20, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            WirdArchFrame(
                              borderColor: gold,
                              child: Container(
                                width: 52,
                                height: 62,
                                decoration: BoxDecoration(
                                  color: onHero.withValues(alpha: 0.14),
                                ),
                                alignment: const Alignment(0, 0.3),
                                child: HamishIconView(
                                  icon: icon,
                                  size: 28,
                                  color: gold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    title,
                                    style: TextStyle(
                                      fontFamily: AppFonts.amiri,
                                      fontSize: 30,
                                      height: 1.4,
                                      fontWeight: FontWeight.w700,
                                      color: onHero,
                                    ),
                                  ),
                                  subtitle,
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (BuildContext context, BoxConstraints box) {
                            final double ringSize = math.min(
                                228, math.max(168, box.maxWidth * 0.62));
                            return Center(
                              child: WirdProgressRing(
                                fraction: fraction,
                                centerLabel: centerLabel,
                                subLabel: centerCaption,
                                semanticLabel: semanticLabel,
                                size: ringSize,
                                onDark: true,
                              ),
                            );
                          },
                        ),
                        if (footer != null) ...<Widget>[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            decoration: BoxDecoration(
                              color: onHero.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: gold.withValues(alpha: 0.55),
                              ),
                            ),
                            child: footer,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// بلاطة رقم صغيرة: أيقونة وعنوان فوق وقيمة بارزة تحت،
/// بسقف بلون القسم، في صف يلتف عند الضيق وخط النظام المكبّر.
class WirdStatTile extends StatelessWidget {
  const WirdStatTile({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.tone = WirdTone.plain,
  });

  final String label;
  final String value;
  final HamishIcon? icon;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final Color accent = wirdToneColor(tone);
    return IntrinsicWidth(
      child: Container(
        constraints: const BoxConstraints(minWidth: 124),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              AppColors.mist.withValues(alpha: 0.62),
              AppColors.paperWarm,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(height: 4, color: accent.withValues(alpha: 0.85)),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (icon != null) ...<Widget>[
                          HamishIconView(icon: icon!, size: 17, color: accent),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 13.5,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    AnimatedSwitcher(
                      duration:
                          HamishMotion.durationFor(context, HamishMotion.small),
                      switchInCurve: HamishMotion.enterCurve,
                      switchOutCurve: HamishMotion.exitCurve,
                      transitionBuilder:
                          (Widget child, Animation<double> animation) {
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.18),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        );
                      },
                      child: Text(
                        value,
                        key: ValueKey<String>(value),
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 18,
                          height: 1.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شريحة اختيار: المختارة ممتلئة بتدرج القسم ومدالية علامة
/// ذهبية، وتنضغط تحت الإصبع بهدوء.
class WirdChoiceChip extends StatelessWidget {
  const WirdChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tone = WirdTone.plain,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final HamishPalette palette = AppColors.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: WirdPressScale(
          child: AnimatedContainer(
            duration: HamishMotion.durationFor(context, HamishMotion.small),
            curve: HamishMotion.enterCurve,
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[palette.primaryButton, _heroDeep()],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[AppColors.paperWarm, AppColors.paper],
                    ),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.gold : AppColors.gold,
                width: selected ? 1.8 : 1.4,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: palette.primaryButton.withValues(alpha: 0.34),
                        blurRadius: 14,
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
                  constraints:
                      const BoxConstraints(minHeight: 56, minWidth: 88),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AnimatedSize(
                        duration: HamishMotion.durationFor(
                          context,
                          HamishMotion.small,
                        ),
                        curve: HamishMotion.enterCurve,
                        child: selected
                            ? Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(end: 7),
                                child: Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: _heroGold(),
                                  ),
                                  alignment: Alignment.center,
                                  child: HamishIconView(
                                    icon: HamishIcon.check,
                                    size: 15,
                                    color: _heroDeep(),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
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
                                ? palette.onPrimaryButton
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
      ),
    );
  }
}

/// عدّاد خطوات في لوح واحد: عنوان فوق، وإنقاص وقيمة منسابة
/// وزيادة في صف واحد متماسك لا يتفكك عند الضيق، وأزراره
/// كبيرة اللمس بأسماء مكتوبة لا رموز وحدها.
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
    this.tone = WirdTone.plain,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String suffix;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final Color accent = wirdToneColor(tone);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.42),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final Widget minus = _StepButton(
                semanticLabel: 'إنقاص $label',
                glyph: '−',
                word: 'إنقاص',
                accent: accent,
                onTap: value > min
                    ? () => onChanged((value - step).clamp(min, max))
                    : null,
              );
              final Widget plus = _StepButton(
                semanticLabel: 'زيادة $label',
                glyph: '+',
                word: 'زيادة',
                accent: accent,
                onTap: value < max
                    ? () => onChanged((value + step).clamp(min, max))
                    : null,
              );
              final Widget valueBox = Container(
                constraints: const BoxConstraints(minWidth: 64, minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withValues(alpha: 0.7)),
                ),
                alignment: Alignment.center,
                child: HamishAnimatedInt(
                  value: value,
                  format: (int v) => '${wirdArabicNumber(v)}$suffix',
                  style: TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 21,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              );
              if (MediaQuery.textScalerOf(context).scale(1) > 1.5) {
                return Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: <Widget>[
                    minus,
                    SizedBox(width: 92, child: valueBox),
                    plus,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  minus,
                  const SizedBox(width: 10),
                  Expanded(child: valueBox),
                  const SizedBox(width: 10),
                  plus,
                ],
              );
            },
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
    required this.word,
    required this.accent,
    required this.onTap,
  });

  final String semanticLabel;
  final String glyph;

  /// الاسم المكتوب بجانب الرمز، فلا رمز وحده بصرياً.
  final String word;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color foreground =
        enabled ? AppColors.mosqueDark : AppColors.ink.withValues(alpha: 0.72);
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: WirdPressScale(
          enabled: enabled,
          child: Material(
            color: enabled ? AppColors.paperWarm : AppColors.mist,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: enabled
                    ? accent.withValues(alpha: 0.85)
                    : AppColors.gold.withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                constraints: const BoxConstraints(minWidth: 72, minHeight: 56),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (glyph == '−')
                      Container(
                        width: 15,
                        height: 3.4,
                        decoration: BoxDecoration(
                          color: foreground,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      )
                    else
                      Text(
                        glyph,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: foreground,
                        ),
                      ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        word,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 14.5,
                          height: 1.3,
                          fontWeight: FontWeight.w800,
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
      ),
    );
  }
}

/// زر فعل رئيسي أو هادئ بعرض مرن يلتف عند الضيق وخط 200%،
/// الرئيسي بتدرج عميق وإطار ذهبي وظل، وينضغط تحت الإصبع.
class WirdActionButton extends StatelessWidget {
  const WirdActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.primary = false,
    this.icon,
    this.tone = WirdTone.plain,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final HamishIcon? icon;
  final WirdTone tone;

  @override
  Widget build(BuildContext context) {
    final HamishPalette palette = AppColors.palette;
    final bool enabled = onTap != null;
    final Color foreground =
        primary && enabled ? palette.onPrimaryButton : AppColors.mosqueDark;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: WirdPressScale(
          enabled: enabled,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: primary && enabled
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[palette.primaryButton, _heroDeep()],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        AppColors.paperWarm,
                        AppColors.paper,
                      ],
                    ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: primary && enabled
                    ? AppColors.gold
                    : wirdToneColor(tone).withValues(alpha: 0.75),
                width: 1.6,
              ),
              boxShadow: primary && enabled
                  ? <BoxShadow>[
                      BoxShadow(
                        color: palette.primaryButton.withValues(alpha: 0.34),
                        blurRadius: 15,
                        offset: const Offset(0, 7),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  constraints:
                      const BoxConstraints(minHeight: 56, minWidth: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (icon != null) ...<Widget>[
                        HamishIconView(
                          icon: icon!,
                          size: 21,
                          color: primary && enabled ? _heroGold() : foreground,
                        ),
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
        ),
      ),
    );
  }
}

/// باب قسم من أبواب الصفحة الثلاثة: قوس محراب صغير بأيقونة
/// واسم، المختار ممتلئ بتدرج عميق وإطار ذهبي وينساب التمييز
/// بين الأبواب، وهدفه لا يقل عن 56.
class WirdDoorTab extends StatelessWidget {
  const WirdDoorTab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final HamishIcon icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HamishPalette palette = AppColors.palette;
    final Color foreground =
        selected ? palette.onPrimaryButton : AppColors.mosqueDark;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: WirdPressScale(
          child: AnimatedContainer(
            duration: HamishMotion.durationFor(context, HamishMotion.small),
            curve: HamishMotion.enterCurve,
            constraints: const BoxConstraints(minHeight: 72),
            decoration: BoxDecoration(
              gradient: selected
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[palette.primaryButton, _heroDeep()],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[AppColors.paperWarm, AppColors.paper],
                    ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(34),
                bottom: Radius.circular(18),
              ),
              border: Border.all(
                color: AppColors.gold,
                width: selected ? 1.9 : 1.3,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: palette.primaryButton.withValues(alpha: 0.36),
                        blurRadius: 16,
                        offset: const Offset(0, 7),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(34),
                  bottom: Radius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      HamishIconView(
                        icon: icon,
                        size: 25,
                        color: selected ? _heroGold() : AppColors.goldDark,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 15,
                          height: 1.45,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(height: 5),
                      AnimatedContainer(
                        duration: HamishMotion.durationFor(
                          context,
                          HamishMotion.small,
                        ),
                        curve: HamishMotion.enterCurve,
                        width: selected ? 34 : 12,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: selected
                              ? _heroGold()
                              : AppColors.gold.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// بلاطة نظرة سريعة على قسم: أيقونته واسمه وقيمته وشريط
/// تقدمه المصغر، تضغط فتنقل لقسمها. تميز الأقسام الثلاثة
/// في أول الصفحة قبل اختيار الباب.
class WirdOverviewTile extends StatelessWidget {
  const WirdOverviewTile({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final double fraction;
  final WirdTone tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = wirdToneColor(tone);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label: $value',
      onTap: onTap,
      child: ExcludeSemantics(
        child: WirdPressScale(
          child: AnimatedContainer(
            duration: HamishMotion.durationFor(context, HamishMotion.small),
            curve: HamishMotion.enterCurve,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[AppColors.paperWarm, AppColors.paper],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color:
                    selected ? accent : AppColors.gold.withValues(alpha: 0.6),
                width: selected ? 2 : 1.3,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: accent.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        HamishIconView(
                          icon: wirdToneIcon(tone),
                          size: 20,
                          color: accent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontFamily: AppFonts.plexArabic,
                              fontSize: 14,
                              height: 1.45,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 16.5,
                        height: 1.45,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    const SizedBox(height: 7),
                    WirdProgressBar(
                      fraction: fraction,
                      semanticLabel: label,
                      tone: tone,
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

/// احتفال هادئ عند إتمام: لوح مذهب بنجوم تدخل متدرجة
/// وعنوان أميري، بلا صخب ولا حركة متكررة، ويعلن لقارئ
/// الشاشة مرة واحدة.
class WirdCelebration extends StatelessWidget {
  const WirdCelebration({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: '$title. $body',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 15),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: <Color>[
                AppColors.mist.withValues(alpha: 0.85),
                AppColors.paperWarm,
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.goldDark, width: 1.6),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppColors.goldDark.withValues(alpha: 0.22),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < 3; i++)
                    HamishEntrance(
                      index: i,
                      rise: 10,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 3),
                        child: HamishIconView(
                          icon: HamishIcon.star,
                          size: i == 1 ? 30 : 21,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppFonts.amiri,
                        fontSize: 23,
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      body,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 15,
                        height: 1.7,
                        color: AppColors.ink.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// شبكة حضور ٢٨ يوماً: سبعة أعمدة تدخل موجة قطرية، الحاضر
/// مدالية مسجدية بعلامة ذهبية، واليوم بإطار ذهبي غامق
/// يكبر بهدوء عند دخوله، والفائت ضبابي هادئ بلا علامة عقاب.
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
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemBuilder: (BuildContext context, int index) {
            final bool present = presence[index];
            final bool isToday = index == presence.length - 1;
            return HamishEntrance(
              index: index % 7 + index ~/ 7,
              rise: 9,
              child: _PresenceCell(
                present: present,
                isToday: isToday,
                dayNumber: index + 1,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PresenceCell extends StatelessWidget {
  const _PresenceCell({
    required this.present,
    required this.isToday,
    required this.dayNumber,
  });

  final bool present;
  final bool isToday;
  final int dayNumber;

  @override
  Widget build(BuildContext context) {
    final Widget cell = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: present
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.palette.primaryButton,
                  _heroDeep(),
                ],
              )
            : null,
        color: present ? null : AppColors.mist.withValues(alpha: 0.75),
        border: Border.all(
          color: isToday ? AppColors.goldDark : AppColors.gold,
          width: isToday ? 3 : 1.8,
        ),
        boxShadow: present
            ? <BoxShadow>[
                BoxShadow(
                  color:
                      AppColors.palette.primaryButton.withValues(alpha: 0.30),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : const <BoxShadow>[],
      ),
      alignment: Alignment.center,
      child: present
          ? HamishIconView(
              icon: HamishIcon.check,
              size: 17,
              color: _heroGold(),
            )
          : Padding(
              padding: const EdgeInsets.all(2),
              child: Text(
                wirdArabicNumber(dayNumber),
                softWrap: false,
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
            ),
    );
    if (!isToday) {
      return cell;
    }
    // خلية اليوم تكبر كبراً هادئاً واحداً عند دخولها ثم
    // تستقر، فلا حركة متكررة تسرق العين أو تعلق الاختبارات.
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: HamishMotion.durationFor(
        context,
        const Duration(milliseconds: 1100),
      ),
      curve: HamishMotion.enterCurve,
      builder: (BuildContext context, double t, Widget? child) {
        return Transform.scale(scale: 0.9 + t * 0.17, child: child);
      },
      child: cell,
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

/// شريط آخر سبعة أيام على سطح البطل: حلقات حضور تدخل
/// متدرجة، الحاضر ممتلئ ذهبياً بعلامة، واليوم أكبر بإطار
/// نور واسم «اليوم» تحته.
class WirdWeekStrip extends StatelessWidget {
  const WirdWeekStrip({
    super.key,
    required this.presence,
    required this.today,
  });

  /// حضور آخر الأيام من الأقدم إلى اليوم؛ يعرض آخر سبعة.
  final List<bool> presence;
  final DateTime today;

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
    final List<bool> week =
        presence.length <= 7 ? presence : presence.sublist(presence.length - 7);
    return Row(
      children: <Widget>[
        for (int i = 0; i < week.length; i++)
          Expanded(child: _weekDay(context, week, i)),
      ],
    );
  }

  Widget _weekDay(BuildContext context, List<bool> week, int index) {
    final bool present = week[index];
    final bool isToday = index == week.length - 1;
    final DateTime day =
        today.subtract(Duration(days: week.length - 1 - index));
    final Color onHero = AppColors.palette.onPrimaryButton;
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
              width: isToday ? 44 : 37,
              height: isToday ? 44 : 37,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: present
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[_heroGold(), AppColors.palette.gold],
                      )
                    : null,
                color: present ? null : onHero.withValues(alpha: 0.14),
                border: Border.all(
                  color: isToday ? onHero : _heroGold().withValues(alpha: 0.7),
                  width: isToday ? 2.6 : 1.4,
                ),
                boxShadow: isToday
                    ? <BoxShadow>[
                        BoxShadow(
                          color: _heroGold().withValues(alpha: 0.45),
                          blurRadius: 12,
                        ),
                      ]
                    : const <BoxShadow>[],
              ),
              alignment: Alignment.center,
              child: present
                  ? HamishIconView(
                      icon: HamishIcon.check,
                      size: 18,
                      color: _heroDeep(),
                    )
                  : Text(
                      wirdArabicNumber(day.day),
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 13,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: onHero.withValues(alpha: 0.9),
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
                color: isToday ? _heroGold() : onHero.withValues(alpha: 0.88),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة «داوم» للورد ببطل المحراب: سلسلة أيامك المتتالية
/// وعددها المنساب، حلقة تقدم ورد اليوم الكبيرة في قلب
/// المحراب، وشريط آخر سبعة أيام في لوحه السفلي، بهوية
/// الهامش وبلا عقاب ولا تصفير عند فوات يوم.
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

  @override
  Widget build(BuildContext context) {
    final int streak = wirdCurrentStreak(presence);
    final double fraction = goal <= 0 ? 0 : (done / goal).clamp(0.0, 1.0);
    final bool reached = goal > 0 && done >= goal;
    final int percent = (fraction * 100).round();
    final String streakText = switch (streak) {
      0 => 'ابدأ سلسلتك اليوم',
      1 => 'يومك الأول في السلسلة',
      2 => 'يومان على التوالي',
      _ => '${wirdArabicNumber(streak)} أيام على التوالي',
    };
    final Color onHero = AppColors.palette.onPrimaryButton;
    return WirdMihrabHero(
      title: 'داوم على وردك',
      icon: HamishIcon.lantern,
      fraction: fraction,
      completed: reached,
      centerLabel: '${wirdArabicNumber(percent)}٪',
      centerCaption: reached ? 'ورد اليوم تام' : 'من ورد اليوم',
      semanticLabel: 'داوم على وردك: $streakText، وردك اليوم '
          '${wirdArabicNumber(done)} من ${wirdArabicNumber(goal)} '
          '$unitLabel${reached ? '، أتممته' : ''}',
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AnimatedSwitcher(
            duration: HamishMotion.durationFor(context, HamishMotion.small),
            switchInCurve: HamishMotion.enterCurve,
            switchOutCurve: HamishMotion.exitCurve,
            child: Text(
              streakText,
              key: ValueKey<String>(streakText),
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 16.5,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: _heroGold(),
              ),
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: <Widget>[
              HamishAnimatedInt(
                value: done,
                format: wirdArabicNumber,
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 17,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: onHero,
                ),
              ),
              Text(
                'من ${wirdArabicNumber(goal)} $unitLabel اليوم',
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 15,
                  height: 1.6,
                  color: onHero.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Builder(
            builder: (BuildContext context) {
              final Widget label = Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  HamishIconView(
                    icon: HamishIcon.star,
                    size: 18,
                    color: _heroGold(),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'أيامك السبعة الأخيرة',
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 14,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: onHero.withValues(alpha: 0.92),
                      ),
                    ),
                  ),
                ],
              );
              final Widget streakLabel = HamishAnimatedInt(
                value: streak,
                format: (int v) => 'سلسلتك ${wirdArabicNumber(v)}',
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 14,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: _heroGold(),
                ),
              );
              if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[label, streakLabel],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: label),
                  const SizedBox(width: 10),
                  streakLabel,
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          WirdWeekStrip(presence: presence, today: today),
        ],
      ),
    );
  }
}

/// مسار درجات إتقان الحفظ: أربع حبات متصلة تمتلئ حتى درجة
/// المقطع الحالية بحركة هادئة، وأسماء الدرجات تحتها.
class WirdMasteryTrack extends StatelessWidget {
  const WirdMasteryTrack({
    super.key,
    required this.stage,
    required this.labels,
  });

  /// الدرجة الحالية 0..labels.length-1.
  final int stage;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'درجة الإتقان: ${labels[stage.clamp(0, labels.length - 1)]}',
      child: ExcludeSemantics(
        child: Row(
          children: <Widget>[
            for (int i = 0; i < labels.length; i++) ...<Widget>[
              if (i > 0)
                Expanded(
                  child: AnimatedContainer(
                    duration:
                        HamishMotion.durationFor(context, HamishMotion.small),
                    curve: HamishMotion.enterCurve,
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i <= stage ? AppColors.clay : AppColors.mist,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AnimatedContainer(
                    duration:
                        HamishMotion.durationFor(context, HamishMotion.small),
                    curve: HamishMotion.enterCurve,
                    width: i == stage ? 34 : 26,
                    height: i == stage ? 34 : 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= stage ? AppColors.clay : AppColors.paperWarm,
                      border: Border.all(
                        color: i == stage ? AppColors.goldDark : AppColors.gold,
                        width: i == stage ? 2.4 : 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: i < stage
                        ? HamishIconView(
                            icon: HamishIcon.check,
                            size: 14,
                            color: AppColors.paperWarm,
                          )
                        : i == stage
                            ? HamishIconView(
                                icon: HamishIcon.star,
                                size: 16,
                                color: AppColors.paperWarm,
                              )
                            : null,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// حبات تكرار اليوم لمقطع حفظ: حبة لكل تكرار حتى عشرين،
/// وما زاد يكتب عدداً، فترى العين مقدار التكرار بلا حساب.
class WirdRepetitionBeads extends StatelessWidget {
  const WirdRepetitionBeads({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    const int shown = 20;
    final int lit = count.clamp(0, shown);
    return ExcludeSemantics(
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          for (int i = 0; i < shown; i++)
            AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              width: i < lit ? 15 : 11,
              height: i < lit ? 15 : 11,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < lit
                    ? AppColors.clay
                    : AppColors.mist.withValues(alpha: 0.8),
                border: Border.all(
                  color: i < lit ? AppColors.goldDark : AppColors.gold,
                  width: 1.3,
                ),
              ),
            ),
          if (count > shown)
            Text(
              'و${wirdArabicNumber(count - shown)} أخرى',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 13.5,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: AppColors.clay,
              ),
            ),
        ],
      ),
    );
  }
}
