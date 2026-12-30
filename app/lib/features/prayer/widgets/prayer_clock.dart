/// تصاميم ساعة المواقيت: ستة أشكال احترافية يختارها
/// المستخدم وتحفظ على هاتفه، وكلها بنظام ١٢ ساعة بأرقام
/// عربية مشرقية وصباحاً/مساءً، وكلها تعرض الصلاة القادمة
/// ووقتها والمتبقي عليها فلا يضيع المعنى في الزخرفة.
///
/// - قرص الكسوة: ساعة عقارب حية بعقرب ثوانٍ ينساب بلا
///   قفز، على قرص عميق بحزام ذهبي ككسوة الكعبة.
/// - قوس المحراب: وقت رقمي كبير داخل قوس محراب وقوس
///   تقدم يمتلئ نحو الصلاة القادمة.
/// - عمودا المئذنة: الساعة والدقيقة في عمودين يتبدلان
///   بحركة انزلاق ناعمة كل دقيقة، وشريط ثوانٍ رفيع.
/// - مسار الشمس: قوس نهار من الفجر إلى العشاء عليه
///   مواضع الصلوات وشمس تنساب بموضع الآن الحقيقي.
/// - لوح الحرم: لوح عميق كشاشات الحرم، وقت ضخم وحلقة
///   ثوانٍ حية وشريط تقدم نحو الصلاة القادمة.
/// - حلقة المدار: حلقة تقدم كاملة حول وقت مركزي، عليها
///   مواضع الصلوات ونقطة الآن تنساب نحو القادمة.
///
/// العقارب والشمس وشريط الثواني تتحرك بنبضة رسم وحدها
/// (قيمة تتجدد فيعيد الرسم لا بناء الشجرة)، وتقف عند
/// تقليل حركة النظام. المعاينة في منتقي التصميم ثابتة
/// بلا نبضة حتى لا تعمل أربع ساعات حية معاً.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart'
    show arabicIndicDigits;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/prayer/clock_format.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';

/// تصميم ساعة المواقيت المختار، يحفظ باسمه على الهاتف.
enum PrayerClockDesign {
  kiswaDial(
    'قرص الكسوة',
    'ساعة عقارب حية تنساب ثوانيها على قرص عميق بحزام ذهبي',
  ),
  mihrabArch(
    'قوس المحراب',
    'وقت كبير داخل قوس محراب وقوس تقدم نحو الصلاة القادمة',
  ),
  minaretPillars(
    'عمودا المئذنة',
    'الساعة والدقيقة عمودان يتبدلان بنعومة كل دقيقة',
  ),
  sunPath(
    'مسار الشمس',
    'شمس تنساب على قوس النهار بين مواضع الصلوات',
  ),
  haramBoard(
    'لوح الحرم',
    'لوح عميق بوقت ضخم وحلقة ثوانٍ وشريط تقدم للقادمة',
  ),
  orbitRing(
    'حلقة المدار',
    'حلقة تقدم حول الوقت عليها مواضع الصلوات ونقطة الآن',
  );

  const PrayerClockDesign(this.nameAr, this.descriptionAr);

  final String nameAr;
  final String descriptionAr;

  /// التصميم المحفوظ، والافتراضي قرص الكسوة عند غيابه.
  static PrayerClockDesign fromStorage(String? value) =>
      PrayerClockDesign.values.firstWhere(
        (PrayerClockDesign design) => design.name == value,
        orElse: () => PrayerClockDesign.kiswaDial,
      );
}

/// ساعة المواقيت بتصميمها المختار: الآن الحي، والصلاة
/// القادمة بوقتها بنظام ١٢، والمتبقي عليها، وتقدم الوقت
/// من الصلاة السابقة إليها إن عرف.
class PrayerClock extends StatefulWidget {
  const PrayerClock({
    super.key,
    required this.design,
    required this.now,
    required this.next,
    required this.entries,
    this.progress,
    this.animate = true,
    this.compact = false,
  });

  final PrayerClockDesign design;

  /// الآن كما يبلغه الأب كل ثانية؛ النبضة الداخلية تضيف
  /// كسور الثانية للعقارب وحدها من ساعة الجهاز.
  final DateTime now;

  /// الصلاة القادمة باسمها ووقتها.
  final PrayerEntry next;

  /// مواقيت اليوم لمواضع مسار الشمس.
  final List<PrayerEntry> entries;

  /// تقدم الوقت من السابقة إلى القادمة ٠..١ إن عرف.
  final double? progress;

  /// معاينة المنتقي ثابتة بلا نبضة رسم.
  final bool animate;

  /// معاينة صغيرة: الرسم وحده بلا نصوص الصلاة القادمة.
  final bool compact;

  @override
  State<PrayerClock> createState() => _PrayerClockState();
}

class _PrayerClockState extends State<PrayerClock>
    with SingleTickerProviderStateMixin {
  /// لحظة الرسم الحية بكسور الثانية؛ تتجدد بالنبضة فيعيد
  /// الرسم وحده بلا إعادة بناء أي ويدجت.
  final ValueNotifier<DateTime> _live = ValueNotifier<DateTime>(
    DateTime.now(),
  );
  Ticker? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(PrayerClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    final bool wanted =
        widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (wanted && _ticker == null) {
      _ticker = createTicker((Duration _) {
        _live.value = DateTime.now();
      })
        ..start();
    } else if (!wanted && _ticker != null) {
      _ticker?.dispose();
      _ticker = null;
      _live.value = widget.now;
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _live.dispose();
    super.dispose();
  }

  Duration get _remaining {
    final Duration left = widget.next.at.difference(widget.now);
    return left.isNegative ? Duration.zero : left;
  }

  String get _remainingLabel {
    final Duration left = _remaining;
    final int hours = left.inHours;
    final int minutes = left.inMinutes % 60;
    final int seconds = left.inSeconds % 60;
    String two(int value) =>
        arabicIndicDigits(value.toString().padLeft(2, '0'));
    return '${two(hours)}:${two(minutes)}:${two(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final Widget face = switch (widget.design) {
      PrayerClockDesign.kiswaDial => _KiswaDial(
          live: _live,
          fallback: widget.now,
          compact: widget.compact,
        ),
      PrayerClockDesign.mihrabArch => _MihrabArch(
          now: widget.now,
          progress: widget.progress,
          compact: widget.compact,
        ),
      PrayerClockDesign.minaretPillars => _MinaretPillars(
          now: widget.now,
          live: _live,
          fallback: widget.now,
          compact: widget.compact,
        ),
      PrayerClockDesign.sunPath => _SunPath(
          live: _live,
          fallback: widget.now,
          entries: widget.entries,
          nextName: widget.next.name,
          compact: widget.compact,
        ),
      PrayerClockDesign.haramBoard => _HaramBoard(
          live: _live,
          fallback: widget.now,
          progress: widget.progress,
          compact: widget.compact,
        ),
      PrayerClockDesign.orbitRing => _OrbitRing(
          live: _live,
          fallback: widget.now,
          entries: widget.entries,
          nextName: widget.next.name,
          progress: widget.progress,
          compact: widget.compact,
        ),
    };
    if (widget.compact) {
      return ExcludeSemantics(child: face);
    }
    return Semantics(
      label: 'ساعة الآن ${formatClock12Ar(widget.now)}، '
          'الصلاة القادمة ${widget.next.name} '
          'عند ${widget.next.clockLabel}، '
          'والمتبقي عليها نحو ${_remaining.inHours} ساعة و'
          '${_remaining.inMinutes % 60} دقيقة',
      child: ExcludeSemantics(
        child: Column(
          children: [
            AnimatedSwitcher(
              duration: HamishMotion.durationFor(
                context,
                const Duration(milliseconds: 650),
              ),
              switchInCurve: HamishMotion.curve,
              switchOutCurve: HamishMotion.reverseCurve,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale:
                        Tween<double>(begin: 0.96, end: 1).animate(animation),
                    child: child,
                  ),
                );
              },
              child: KeyedSubtree(
                key: ValueKey<PrayerClockDesign>(widget.design),
                child: face,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.next.name,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 44,
                fontWeight: FontWeight.w700,
                height: 1.25,
                color: AppColors.mosqueDark,
              ),
            ),
            Text(
              'عند الساعة ${widget.next.clockLabel}',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _remainingLabel,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            Text(
              'المتبقي على ${widget.next.name} من ساعة هاتفك الآن',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.goldDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// قرص الكسوة: عقارب ساعة ودقيقة وثوانٍ منسابة على قرص
/// عميق، أرقامه ١٢..١١ بأرقام مشرقية، وفترته مكتوبة.
class _KiswaDial extends StatelessWidget {
  const _KiswaDial({
    required this.live,
    required this.fallback,
    required this.compact,
  });

  final ValueNotifier<DateTime> live;
  final DateTime fallback;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double size = compact ? 104 : 232;
    return SizedBox(
      width: size,
      height: size,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: live,
        builder: (BuildContext context, DateTime moment, Widget? _) {
          return CustomPaint(
            painter: _KiswaDialPainter(
              moment: moment.year == fallback.year ? moment : fallback,
            ),
          );
        },
      ),
    );
  }
}

class _KiswaDialPainter extends CustomPainter {
  const _KiswaDialPainter({required this.moment});

  final DateTime moment;

  static const Color _disc = Color(0xFF18241D);
  static const Color _discDeep = Color(0xFF0D1511);
  static const Color _gold = Color(0xFFC9A24B);
  static const Color _goldSoft = Color(0xFFE6C87E);
  static const Color _ivory = Color(0xFFF5ECD7);

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2 - 4;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[_disc, _discDeep],
          stops: <double>[0.55, 1],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    // حزام ذهبي بمعينات مطرزة حول الحافة كحزام الكسوة.
    canvas.drawCircle(
      center,
      radius - 3,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.drawCircle(
      center,
      radius * 0.86,
      Paint()
        ..color = _gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    for (int i = 0; i < 36; i++) {
      final double angle = i * 10 * math.pi / 180;
      final Offset point = Offset(
        center.dx + (radius - 9) * math.sin(angle),
        center.dy - (radius - 9) * math.cos(angle),
      );
      _diamond(canvas, point, radius * 0.022 + 1.4, _goldSoft);
    }
    // أرقام الساعات ١٢..١١ بأرقام مشرقية مستقيمة دائماً.
    for (int hour = 1; hour <= 12; hour++) {
      final double angle = hour % 12 * 30 * math.pi / 180;
      final double at = radius * 0.70;
      _label(
        canvas,
        arabicIndicDigits(hour),
        Offset(
          center.dx + at * math.sin(angle),
          center.dy - at * math.cos(angle),
        ),
        color: hour == 12 ? _goldSoft : _ivory,
        fontSize: radius * (hour >= 10 ? 0.115 : 0.135),
        bold: hour == 12,
      );
    }
    final double seconds = moment.second + moment.millisecond / 1000;
    final double minutes = moment.minute + seconds / 60;
    final double hours = hour12Of(moment.hour) % 12 + minutes / 60;
    _hand(canvas, center, hours * 30, radius * 0.46, radius * 0.045, _ivory);
    _hand(
        canvas, center, minutes * 6, radius * 0.66, radius * 0.032, _goldSoft);
    // عقرب الثواني رفيع ذهبي ينساب بكسور الثانية بلا قفز.
    _hand(canvas, center, seconds * 6, radius * 0.78, 1.6, _gold,
        tail: radius * 0.18);
    canvas.drawCircle(center, radius * 0.045, Paint()..color = _gold);
    canvas.drawCircle(
      center,
      radius * 0.022,
      Paint()..color = _discDeep,
    );
    // الفترة مكتوبة تحت المركز: صباحاً أو مساءً.
    _label(
      canvas,
      clockPeriodAr(moment.hour),
      Offset(center.dx, center.dy + radius * 0.34),
      color: _goldSoft,
      fontSize: radius * 0.13,
      bold: true,
    );
  }

  void _hand(
    Canvas canvas,
    Offset center,
    double degrees,
    double length,
    double width,
    Color color, {
    double tail = 0,
  }) {
    final double angle = degrees * math.pi / 180;
    final Offset direction = Offset(math.sin(angle), -math.cos(angle));
    canvas.drawLine(
      center - direction * tail,
      center + direction * length,
      Paint()
        ..color = color
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  void _diamond(Canvas canvas, Offset center, double r, Color color) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.62, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.62, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _label(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double fontSize,
    bool bold = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_KiswaDialPainter oldDelegate) =>
      oldDelegate.moment != moment;
}

/// قوس المحراب: وقت رقمي كبير داخل قوس، وقوس تقدم حوله
/// يمتلئ من الصلاة السابقة إلى القادمة بحركة ناعمة.
class _MihrabArch extends StatelessWidget {
  const _MihrabArch({
    required this.now,
    required this.progress,
    required this.compact,
  });

  final DateTime now;
  final double? progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double width = compact ? 104 : 232;
    final double height = compact ? 104 : 218;
    return SizedBox(
      width: width,
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: (progress ?? 0).clamp(0.0, 1.0)),
        duration: HamishMotion.durationFor(
          context,
          const Duration(milliseconds: 900),
        ),
        curve: HamishMotion.curve,
        builder: (BuildContext context, double value, Widget? child) {
          return CustomPaint(
            painter: _MihrabArchPainter(
              progress: value,
              hasProgress: progress != null,
            ),
            child: child,
          );
        },
        child: Center(
          child: Padding(
            padding: EdgeInsets.only(top: compact ? 14 : 34),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatClock12ArShort(now),
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: compact ? 25 : 56,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: AppColors.mosqueDark,
                  ),
                ),
                Text(
                  clockPeriodAr(now.hour),
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: compact ? 11 : 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDark,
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

class _MihrabArchPainter extends CustomPainter {
  const _MihrabArchPainter({
    required this.progress,
    required this.hasProgress,
  });

  final double progress;
  final bool hasProgress;

  Path _archPath(Size size, double inset) {
    final double left = inset;
    final double right = size.width - inset;
    final double bottom = size.height - inset;
    final double springY = size.height * 0.34;
    return Path()
      ..moveTo(left, bottom)
      ..lineTo(left, springY)
      ..cubicTo(
        left,
        size.height * 0.10,
        size.width * 0.30,
        inset,
        size.width / 2,
        inset,
      )
      ..cubicTo(
        size.width * 0.70,
        inset,
        right,
        size.height * 0.10,
        right,
        springY,
      )
      ..lineTo(right, bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _archPath(size, 4),
      Paint()..color = AppColors.paperWarm,
    );
    canvas.drawPath(
      _archPath(size, 4),
      Paint()
        ..color = PrayerClockGold.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.drawPath(
      _archPath(size, 12),
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    // قوس التقدم على محيط القوس الداخلي: يبدأ من أسفل
    // اليمين ويمتلئ نحو القمة ثم اليسار مع اقتراب الصلاة.
    if (hasProgress) {
      final Path arch = _archPath(size, 12);
      for (final metric in arch.computeMetrics()) {
        final double length = metric.length;
        // المحيط يبدأ أسفل اليسار صاعداً؛ نرسم الجزء
        // المنقضي من التقدم وحده بلون مسجدي أسمك.
        canvas.drawPath(
          metric.extractPath(0, length * progress),
          Paint()
            ..color = AppColors.mosque
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    // نجمة ثمانية صغيرة في قمة القوس.
    final Offset apex = Offset(size.width / 2, size.height * 0.13);
    final double r = size.width * 0.045;
    final Path star = Path();
    for (int i = 0; i < 16; i++) {
      final double angle = i * math.pi / 8 - math.pi / 2;
      final double at = i.isEven ? r : r * 0.45;
      final Offset point = Offset(
        apex.dx + at * math.cos(angle),
        apex.dy + at * math.sin(angle),
      );
      if (i == 0) {
        star.moveTo(point.dx, point.dy);
      } else {
        star.lineTo(point.dx, point.dy);
      }
    }
    star.close();
    canvas.drawPath(star, Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(_MihrabArchPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.hasProgress != hasProgress;
}

/// ذهب حد الساعة بقيمة ودجت المواقيت نفسها.
abstract final class PrayerClockGold {
  static const Color border = Color(0xFFB08A3C);
}

/// عمودا المئذنة: الساعة والدقيقة في عمودين طويلين
/// يتبدل رقمهما بانزلاق ناعم كل دقيقة، وبينهما نقطتان،
/// وشريط ثوانٍ ينساب أسفلهما، والفترة مكتوبة فوقهما.
class _MinaretPillars extends StatelessWidget {
  const _MinaretPillars({
    required this.now,
    required this.live,
    required this.fallback,
    required this.compact,
  });

  final DateTime now;
  final ValueNotifier<DateTime> live;
  final DateTime fallback;
  final bool compact;

  Widget _pillar(BuildContext context, String value, String caption) {
    final double width = compact ? 40 : 92;
    final double height = compact ? 54 : 148;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: AppColors.mosqueDark,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(width / 2),
              bottom: const Radius.circular(14),
            ),
            border: Border.all(color: PrayerClockGold.border, width: 1.6),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: HamishMotion.durationFor(
                context,
                const Duration(milliseconds: 700),
              ),
              switchInCurve: HamishMotion.curve,
              switchOutCurve: HamishMotion.reverseCurve,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.35),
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
                  fontFamily: 'Amiri',
                  fontSize: compact ? 21 : 52,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFFF5ECD7),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        SizedBox(
          width: width,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              caption,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: compact ? 10 : 14,
                fontWeight: FontWeight.w800,
                color: AppColors.goldDark,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String hour = arabicIndicDigits(hour12Of(now.hour));
    final String minute =
        arabicIndicDigits(now.minute.toString().padLeft(2, '0'));
    return SizedBox(
      width: compact ? 104 : 232,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            clockPeriodAr(now.hour),
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: compact ? 11 : 16,
              fontWeight: FontWeight.w800,
              color: AppColors.goldDark,
            ),
          ),
          // المضغوط داخل معاينة 108: فواصل أقصر حتى لا يفيض
          // المحتوى 2px بالخطوط الحقيقية عند 360×640.
          SizedBox(height: compact ? 2 : 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _pillar(context, hour, 'الساعة'),
              Padding(
                padding: EdgeInsets.only(top: compact ? 20 : 52),
                child: Text(
                  ':',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: compact ? 20 : 44,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              _pillar(context, minute, 'الدقيقة'),
            ],
          ),
          SizedBox(height: compact ? 4 : 12),
          // شريط الثواني ينساب بكسور الثانية بلا قفز.
          SizedBox(
            width: compact ? 92 : 200,
            child: ValueListenableBuilder<DateTime>(
              valueListenable: live,
              builder: (BuildContext context, DateTime moment, Widget? _) {
                final DateTime shown =
                    moment.year == fallback.year ? moment : fallback;
                final double fraction =
                    (shown.second + shown.millisecond / 1000) / 60;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: compact ? 4 : 7,
                    backgroundColor: AppColors.mist,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// مسار الشمس: قوس من الفجر إلى العشاء عليه مواضع
/// الصلوات بأسمائها، وشمس ذهبية تنساب بموضع الآن، ووقت
/// الآن الرقمي بنظام ١٢ في قلب القوس.
class _SunPath extends StatelessWidget {
  const _SunPath({
    required this.live,
    required this.fallback,
    required this.entries,
    required this.nextName,
    required this.compact,
  });

  final ValueNotifier<DateTime> live;
  final DateTime fallback;
  final List<PrayerEntry> entries;
  final String nextName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double width = compact ? 104 : 300;
    final double height = compact ? 104 : 216;
    return SizedBox(
      width: width,
      height: height,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: live,
        builder: (BuildContext context, DateTime moment, Widget? _) {
          final DateTime shown =
              moment.year == fallback.year ? moment : fallback;
          return CustomPaint(
            painter: _SunPathPainter(
              moment: shown,
              entries: entries,
              nextName: nextName,
              compact: compact,
            ),
          );
        },
      ),
    );
  }
}

class _SunPathPainter extends CustomPainter {
  const _SunPathPainter({
    required this.moment,
    required this.entries,
    required this.nextName,
    required this.compact,
  });

  final DateTime moment;
  final List<PrayerEntry> entries;
  final String nextName;
  final bool compact;

  /// موضع لحظة على قوس اليوم من الفجر إلى العشاء ٠..١.
  double _fractionOf(DateTime at) {
    if (entries.length < 2) {
      return 0.5;
    }
    final int start = entries.first.at.millisecondsSinceEpoch;
    final int end = entries.last.at.millisecondsSinceEpoch;
    if (end <= start) {
      return 0.5;
    }
    return ((at.millisecondsSinceEpoch - start) / (end - start))
        .clamp(0.0, 1.0);
  }

  Offset _pointOnArc(Size size, double fraction) {
    // قوس نصف دائري: الفجر يميناً في RTL والعشاء يساراً،
    // والظهر قرب القمة.
    final Offset center = Offset(size.width / 2, size.height * 0.78);
    final double radiusX = size.width * 0.42;
    final double radiusY = size.height * 0.62;
    final double angle = math.pi * fraction;
    return Offset(
      center.dx + radiusX * math.cos(angle),
      center.dy - radiusY * math.sin(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // خط الأفق.
    final double horizonY = size.height * 0.78;
    canvas.drawLine(
      Offset(size.width * 0.04, horizonY),
      Offset(size.width * 0.96, horizonY),
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.7)
        ..strokeWidth = 1.4,
    );
    // قوس النهار: منقضيه مسجدي وباقيه ذهبي خافت.
    final Path arc = Path();
    for (int i = 0; i <= 60; i++) {
      final Offset point = _pointOnArc(size, i / 60);
      if (i == 0) {
        arc.moveTo(point.dx, point.dy);
      } else {
        arc.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      arc,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2 : 3
        ..strokeCap = StrokeCap.round,
    );
    final double nowFraction = _fractionOf(moment);
    final Path done = Path();
    final int steps = (nowFraction * 60).ceil();
    for (int i = 0; i <= steps; i++) {
      final Offset point = _pointOnArc(size, nowFraction * i / steps);
      if (i == 0) {
        done.moveTo(point.dx, point.dy);
      } else {
        done.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      done,
      Paint()
        ..color = AppColors.mosque
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2.6 : 4
        ..strokeCap = StrokeCap.round,
    );
    // مواضع الصلوات على القوس بأسمائها، والقادمة أكبر.
    for (final PrayerEntry entry in entries) {
      final Offset point = _pointOnArc(size, _fractionOf(entry.at));
      final bool isNext = entry.name == nextName;
      canvas.drawCircle(
        point,
        isNext ? (compact ? 4.5 : 7) : (compact ? 3 : 4.5),
        Paint()..color = isNext ? AppColors.mosque : AppColors.gold,
      );
      if (!compact) {
        _label(
          canvas,
          entry.name,
          Offset(point.dx, point.dy - 17),
          color: isNext ? AppColors.mosqueDark : AppColors.goldDark,
          fontSize: 12.5,
          bold: isNext,
        );
      }
    }
    // الشمس بموضع الآن الحقيقي تنساب مع الثواني.
    final Offset sun = _pointOnArc(size, nowFraction);
    canvas.drawCircle(
      sun,
      compact ? 7 : 13,
      Paint()..color = AppColors.gold.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      sun,
      compact ? 4.5 : 8.5,
      Paint()..color = const Color(0xFFE6C87E),
    );
    // وقت الآن الرقمي في قلب القوس بنظام ١٢.
    _label(
      canvas,
      formatClock12ArShort(moment),
      Offset(size.width / 2, size.height * (compact ? 0.58 : 0.55)),
      color: AppColors.mosqueDark,
      fontSize: compact ? 19 : 44,
      bold: true,
      amiri: true,
    );
    _label(
      canvas,
      clockPeriodAr(moment.hour),
      Offset(size.width / 2, size.height * (compact ? 0.78 : 0.74)),
      color: AppColors.goldDark,
      fontSize: compact ? 10 : 15,
      bold: true,
    );
  }

  void _label(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double fontSize,
    bool bold = false,
    bool amiri = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: amiri ? 'Amiri' : 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_SunPathPainter oldDelegate) =>
      oldDelegate.moment != moment ||
      oldDelegate.nextName != nextName ||
      oldDelegate.entries != entries;
}

/// لوح الحرم: لوح عميق بإطار ذهبي مزدوج ومعينات أركان،
/// وقت ضخم بنظام ١٢، حلقة ثوانٍ تنساب حول معينة مركزية،
/// وشريط تقدم نحو الصلاة القادمة أسفله.
class _HaramBoard extends StatelessWidget {
  const _HaramBoard({
    required this.live,
    required this.fallback,
    required this.progress,
    required this.compact,
  });

  final ValueNotifier<DateTime> live;
  final DateTime fallback;
  final double? progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double width = compact ? 104 : 300;
    final double height = compact ? 104 : 208;
    return SizedBox(
      width: width,
      height: height,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: live,
        builder: (BuildContext context, DateTime moment, Widget? _) {
          final DateTime shown =
              moment.year == fallback.year ? moment : fallback;
          return CustomPaint(
            painter: _HaramBoardPainter(
              moment: shown,
              progress: progress,
              compact: compact,
            ),
          );
        },
      ),
    );
  }
}

class _HaramBoardPainter extends CustomPainter {
  const _HaramBoardPainter({
    required this.moment,
    required this.progress,
    required this.compact,
  });

  final DateTime moment;
  final double? progress;
  final bool compact;

  static const Color _disc = Color(0xFF14231B);
  static const Color _discDeep = Color(0xFF0B130E);
  static const Color _gold = Color(0xFFC9A24B);
  static const Color _goldSoft = Color(0xFFE6C87E);
  static const Color _ivory = Color(0xFFF5ECD7);
  static const Color _aligned = Color(0xFF8FD0AC);

  @override
  void paint(Canvas canvas, Size size) {
    final Rect board = Rect.fromLTWH(2, 2, size.width - 4, size.height - 4);
    final RRect outer = RRect.fromRectAndRadius(
      board,
      Radius.circular(compact ? 16 : 28),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_disc, _discDeep],
        ).createShader(board),
    );
    canvas.drawRRect(
      outer,
      Paint()
        ..color = _gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 1.2 : 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        board.deflate(compact ? 5 : 9),
        Radius.circular(compact ? 12 : 21),
      ),
      Paint()
        ..color = _gold.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    // معينات الأركان الأربعة كزخرفة الحزام.
    for (final Offset corner in <Offset>[
      Offset(board.left + 14, board.top + 14),
      Offset(board.right - 14, board.top + 14),
      Offset(board.left + 14, board.bottom - 14),
      Offset(board.right - 14, board.bottom - 14),
    ]) {
      _diamond(canvas, corner, compact ? 3 : 5, _goldSoft);
    }
    // الوقت الضخم وفترته.
    _label(
      canvas,
      formatClock12ArShort(moment),
      Offset(size.width / 2, size.height * (compact ? 0.40 : 0.38)),
      color: _ivory,
      fontSize: compact ? 27 : 72,
      amiri: true,
    );
    _label(
      canvas,
      clockPeriodAr(moment.hour),
      Offset(size.width / 2, size.height * (compact ? 0.62 : 0.60)),
      color: _goldSoft,
      fontSize: compact ? 11 : 19,
    );
    // حلقة الثواني الحية حول معينة، تنساب بكسور الثانية.
    final Offset ringCenter =
        Offset(size.width / 2, size.height * (compact ? 0.80 : 0.79));
    final double ringRadius = compact ? 9 : 17;
    final double seconds = (moment.second + moment.millisecond / 1000) / 60;
    canvas.drawCircle(
      ringCenter,
      ringRadius,
      Paint()
        ..color = _gold.withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2.4 : 4,
    );
    canvas.drawArc(
      Rect.fromCircle(center: ringCenter, radius: ringRadius),
      -math.pi / 2,
      seconds * 2 * math.pi,
      false,
      Paint()
        ..color = _aligned
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 2.4 : 4
        ..strokeCap = StrokeCap.round,
    );
    _diamond(canvas, ringCenter, compact ? 3 : 5.5, _goldSoft);
    // شريط التقدم نحو القادمة في قاعدة اللوح.
    if (progress != null) {
      final double barY = size.height - (compact ? 7 : 13);
      final double barLeft = size.width * 0.14;
      final double barWidth = size.width * 0.72;
      canvas.drawLine(
        Offset(barLeft, barY),
        Offset(barLeft + barWidth, barY),
        Paint()
          ..color = _gold.withValues(alpha: 0.30)
          ..strokeWidth = compact ? 3 : 5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        Offset(barLeft + barWidth, barY),
        Offset(barLeft + barWidth * (1 - progress!.clamp(0.0, 1.0)), barY),
        Paint()
          ..color = _aligned
          ..strokeWidth = compact ? 3 : 5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  void _diamond(Canvas canvas, Offset center, double r, Color color) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.62, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.62, center.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _label(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double fontSize,
    bool amiri = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: amiri ? 'Amiri' : 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_HaramBoardPainter oldDelegate) =>
      oldDelegate.moment != moment || oldDelegate.progress != progress;
}

/// حلقة المدار: تقدم الوقت من السابقة إلى القادمة حلقة
/// كاملة حول الوقت المركزي، ومواضع صلوات اليوم نقاطاً
/// على مدار خارجي، ونقطة الآن الذهبية تنساب مع الثواني.
class _OrbitRing extends StatelessWidget {
  const _OrbitRing({
    required this.live,
    required this.fallback,
    required this.entries,
    required this.nextName,
    required this.progress,
    required this.compact,
  });

  final ValueNotifier<DateTime> live;
  final DateTime fallback;
  final List<PrayerEntry> entries;
  final String nextName;
  final double? progress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final double size = compact ? 104 : 244;
    return SizedBox(
      width: size,
      height: size,
      child: ValueListenableBuilder<DateTime>(
        valueListenable: live,
        builder: (BuildContext context, DateTime moment, Widget? _) {
          final DateTime shown =
              moment.year == fallback.year ? moment : fallback;
          return CustomPaint(
            painter: _OrbitRingPainter(
              moment: shown,
              entries: entries,
              nextName: nextName,
              progress: progress,
              compact: compact,
            ),
          );
        },
      ),
    );
  }
}

class _OrbitRingPainter extends CustomPainter {
  const _OrbitRingPainter({
    required this.moment,
    required this.entries,
    required this.nextName,
    required this.progress,
    required this.compact,
  });

  final DateTime moment;
  final List<PrayerEntry> entries;
  final String nextName;
  final double? progress;
  final bool compact;

  double _dayFraction(DateTime at) {
    if (entries.length < 2) {
      return 0.5;
    }
    final int start = entries.first.at.millisecondsSinceEpoch;
    final int end = entries.last.at.millisecondsSinceEpoch;
    if (end <= start) {
      return 0.5;
    }
    return ((at.millisecondsSinceEpoch - start) / (end - start))
        .clamp(0.0, 1.0);
  }

  Offset _onRing(Offset center, double radius, double fraction) {
    // الفجر أعلى الحلقة والدوران مع عقارب الساعة.
    final double angle = -math.pi / 2 + fraction * 2 * math.pi;
    return Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double outer = size.width / 2 - (compact ? 8 : 16);
    final double inner = outer * 0.78;
    // المدار الخارجي الخافت ومواضع الصلوات عليه.
    canvas.drawCircle(
      center,
      outer,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 1.4 : 2.2,
    );
    for (final PrayerEntry entry in entries) {
      final Offset point = _onRing(center, outer, _dayFraction(entry.at));
      final bool isNext = entry.name == nextName;
      canvas.drawCircle(
        point,
        isNext ? (compact ? 4.5 : 7.5) : (compact ? 3 : 5),
        Paint()..color = isNext ? AppColors.mosque : AppColors.gold,
      );
      if (!compact && entry.isPrayer) {
        _label(
          canvas,
          entry.name,
          _onRing(center, outer + 1, _dayFraction(entry.at)) +
              Offset(0, point.dy < center.dy ? -13 : 13),
          color: isNext ? AppColors.mosqueDark : AppColors.goldDark,
          fontSize: 12,
          bold: isNext,
        );
      }
    }
    // نقطة الآن تنساب على المدار بكسور الثانية.
    final Offset nowPoint = _onRing(center, outer, _dayFraction(moment));
    canvas.drawCircle(
      nowPoint,
      compact ? 6 : 10,
      Paint()..color = AppColors.gold.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      nowPoint,
      compact ? 3.5 : 6,
      Paint()..color = const Color(0xFFE6C87E),
    );
    // حلقة التقدم نحو القادمة.
    canvas.drawCircle(
      center,
      inner,
      Paint()
        ..color = AppColors.mist
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 5 : 10,
    );
    if (progress != null) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: inner),
        -math.pi / 2,
        progress!.clamp(0.0, 1.0) * 2 * math.pi,
        false,
        Paint()
          ..color = AppColors.mosque
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 5 : 10
          ..strokeCap = StrokeCap.round,
      );
    }
    // الوقت المركزي وفترته.
    _label(
      canvas,
      formatClock12ArShort(moment),
      Offset(center.dx, center.dy - (compact ? 7 : 14)),
      color: AppColors.mosqueDark,
      fontSize: compact ? 20 : 46,
      bold: true,
      amiri: true,
    );
    _label(
      canvas,
      clockPeriodAr(moment.hour),
      Offset(center.dx, center.dy + (compact ? 12 : 26)),
      color: AppColors.goldDark,
      fontSize: compact ? 10 : 16,
      bold: true,
    );
  }

  void _label(
    Canvas canvas,
    String text,
    Offset center, {
    required Color color,
    required double fontSize,
    bool bold = false,
    bool amiri = false,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: amiri ? 'Amiri' : 'IBMPlexSansArabic',
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_OrbitRingPainter oldDelegate) =>
      oldDelegate.moment != moment ||
      oldDelegate.progress != progress ||
      oldDelegate.nextName != nextName ||
      oldDelegate.entries != entries;
}
