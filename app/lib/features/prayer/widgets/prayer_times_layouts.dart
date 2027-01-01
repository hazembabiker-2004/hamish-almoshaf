/// وضعيات عرض مواقيت اليوم: الصفوف الكلاسيكية، وبطاقات
/// شبكية، وخط يوم عمودي، ومدار متحرك هو وضعية الحركة
/// السلسة جداً: الصلوات على مدار دائري بمواضع أوقاتها،
/// وعلامة الآن تنساب حول المدار بكسور الثانية، وقوس
/// التقدم نحو الصلاة القادمة يمتلئ بلا قفز، وبطاقات
/// الصلوات تدخل متتابعة بمنحنى هادئ عند ظهور الوضعية،
/// ولمس أي صلاة يبدل تفاصيلها أسفل المدار بحركة ناعمة.
///
/// كل وضعية تعرض الاسم والوقت بنظام ١٢ والساعة فقط
/// وجرس التنبيه وزر المشاركة بأهداف لمس لا تقل عن ٥٦،
/// فالاختيار بينها ذوق عرض لا نقص وظيفة. الاختيار يحفظ
/// على هاتف المستخدم باسمه.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer/widgets/qibla_compass.dart'
    show DrawnBell;

/// وضعية عرض مواقيت اليوم المختارة، تحفظ باسمها.
enum PrayerTimesLayout {
  rows(
    'الصفوف',
    'كل صلاة في صفها الكامل بجرسها ومشاركتها',
  ),
  orbit(
    'المدار المتحرك',
    'الصلوات على مدار يدور بعلامة الآن وقوس تقدم سلس جداً',
  ),
  cards(
    'البطاقات',
    'بطاقتان في الصف، القادمة مميزة وما مضى باهت',
  ),
  timeline(
    'خط اليوم',
    'خط عمودي يمتلئ مع تقدم اليوم نحو الصلاة القادمة',
  );

  const PrayerTimesLayout(this.nameAr, this.descriptionAr);

  final String nameAr;
  final String descriptionAr;

  /// الوضعية المحفوظة، والافتراضية الصفوف عند غيابها.
  static PrayerTimesLayout fromStorage(String? value) =>
      PrayerTimesLayout.values.firstWhere(
        (PrayerTimesLayout layout) => layout.name == value,
        orElse: () => PrayerTimesLayout.rows,
      );
}

/// عرض مواقيت اليوم بوضعية غير الصفوف؛ الصفوف نفسها
/// تبقى في شاشة المواقيت كما اعتمدت.
class PrayerTimesView extends StatelessWidget {
  const PrayerTimesView({
    super.key,
    required this.layout,
    required this.entries,
    required this.now,
    required this.nextName,
    required this.nextIsToday,
    required this.alertsOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final PrayerTimesLayout layout;
  final List<PrayerEntry> entries;
  final DateTime now;
  final String nextName;

  /// هل الصلاة القادمة من مواقيت اليوم لا فجر الغد.
  final bool nextIsToday;
  final Set<String> alertsOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  bool _isNext(PrayerEntry entry) => nextIsToday && entry.name == nextName;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: HamishMotion.durationFor(
        context,
        const Duration(milliseconds: 650),
      ),
      switchInCurve: HamishMotion.curve,
      switchOutCurve: HamishMotion.reverseCurve,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(
        key: ValueKey<PrayerTimesLayout>(layout),
        child: switch (layout) {
          PrayerTimesLayout.cards => _CardsLayout(
              entries: entries,
              now: now,
              isNext: _isNext,
              alertsOn: alertsOn,
              onToggleAlert: onToggleAlert,
              onShare: onShare,
            ),
          PrayerTimesLayout.timeline => _TimelineLayout(
              entries: entries,
              now: now,
              isNext: _isNext,
              alertsOn: alertsOn,
              onToggleAlert: onToggleAlert,
              onShare: onShare,
            ),
          PrayerTimesLayout.orbit => _OrbitLayout(
              entries: entries,
              now: now,
              isNext: _isNext,
              alertsOn: alertsOn,
              onToggleAlert: onToggleAlert,
              onShare: onShare,
            ),
          PrayerTimesLayout.rows => const SizedBox.shrink(),
        },
      ),
    );
  }
}

/// جرس تنبيه الصلاة وزر مشاركتها بأهداف لمس ٥٦، مشتركان
/// بين الوضعيات كلها فلا تتفرق أسماؤهما الدلالية.
class _AlertAndShare extends StatelessWidget {
  const _AlertAndShare({
    required this.entry,
    required this.alertOn,
    required this.onToggleAlert,
    required this.onShare,
    this.light = false,
  });

  final PrayerEntry entry;
  final bool alertOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  /// على خلفية مسجدية داكنة (بطاقة الصلاة القادمة).
  final bool light;

  @override
  Widget build(BuildContext context) {
    final Color foreground = light ? AppColors.paper : AppColors.mosqueDark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (entry.isPrayer)
          Semantics(
            button: true,
            selected: alertOn,
            label: alertOn
                ? 'تنبيه ${entry.name} مختار ومحفوظ، اضغط لإلغاء اختياره'
                : 'تنبيه ${entry.name} غير مختار، اضغط لاختياره وحفظه',
            onTap: () => onToggleAlert(entry),
            child: ExcludeSemantics(
              child: InkWell(
                onTap: () => onToggleAlert(entry),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 56, minHeight: 56),
                  alignment: Alignment.center,
                  child: DrawnBell(active: alertOn),
                ),
              ),
            ),
          )
        else
          SizedBox(
            width: 56,
            child: Text(
              'بلا تنبيه',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: light ? AppColors.paper : AppColors.goldDark,
              ),
            ),
          ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 56, minHeight: 56),
          padding: EdgeInsets.zero,
          onPressed: () => onShare(entry),
          tooltip: 'تنزيل ومشاركة ${entry.name} بالصورة',
          icon: Icon(Icons.share_outlined, color: foreground),
        ),
      ],
    );
  }
}

String _stateLabel(PrayerEntry entry, DateTime now, bool isNext) {
  if (isNext) {
    return 'الصلاة القادمة';
  }
  if (entry.at.isBefore(now)) {
    return entry.isPrayer ? 'دخل وقتها اليوم' : 'شروق اليوم مضى';
  }
  return entry.isPrayer ? 'محسوبة لمدينتك' : 'علامة وقت الشروق';
}

/// البطاقات: شبكة عمودين (عمود واحد عند الضيق الشديد أو
/// خط نظام كبير)، القادمة ممتلئة مسجدياً، وما مضى باهت
/// بعلامة، وكل بطاقة بجرسها ومشاركتها.
class _CardsLayout extends StatelessWidget {
  const _CardsLayout({
    required this.entries,
    required this.now,
    required this.isNext,
    required this.alertsOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final List<PrayerEntry> entries;
  final DateTime now;
  final bool Function(PrayerEntry entry) isNext;
  final Set<String> alertsOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool single = constraints.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.45;
        final int columns = single ? 1 : 2;
        final double cardWidth =
            (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final PrayerEntry entry in entries)
              SizedBox(
                width: cardWidth,
                child: _PrayerCard(
                  entry: entry,
                  now: now,
                  isNext: isNext(entry),
                  alertOn: alertsOn.contains(entry.name),
                  onToggleAlert: onToggleAlert,
                  onShare: onShare,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PrayerCard extends StatelessWidget {
  const _PrayerCard({
    required this.entry,
    required this.now,
    required this.isNext,
    required this.alertOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final PrayerEntry entry;
  final DateTime now;
  final bool isNext;
  final bool alertOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  @override
  Widget build(BuildContext context) {
    final bool passed = entry.at.isBefore(now) && !isNext;
    final Color nameColor = isNext
        ? AppColors.paper
        : AppColors.mosqueDark.withValues(alpha: passed ? 0.62 : 1);
    final Color subColor = isNext
        ? AppColors.paper.withValues(alpha: 0.9)
        : AppColors.goldDark.withValues(alpha: passed ? 0.7 : 1);
    return AnimatedContainer(
      duration: HamishMotion.durationFor(
        context,
        const Duration(milliseconds: 550),
      ),
      curve: HamishMotion.curve,
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
      decoration: BoxDecoration(
        color: isNext ? AppColors.mosque : AppColors.paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isNext ? AppColors.mosqueDark : AppColors.gold,
          width: isNext ? 1.8 : 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${passed ? '✓ ' : ''}${entry.name}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    color: nameColor,
                  ),
                ),
              ),
              if (isNext)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'القادمة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.paper,
                    ),
                  ),
                ),
            ],
          ),
          // الجرس والمشاركة بجانب الوقت مباشرة لا أسفل البطاقة.
          Row(
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  entry.clockLabel,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: nameColor,
                  ),
                ),
              ),
              const Spacer(),
              _AlertAndShare(
                entry: entry,
                alertOn: alertOn,
                onToggleAlert: onToggleAlert,
                onShare: onShare,
                light: isNext,
              ),
            ],
          ),
          Text(
            _stateLabel(entry, now, isNext),
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// خط اليوم: خط عمودي على يمين الصفوف (بداية RTL) يمتلئ
/// بلون مسجدي حتى موضع الآن بين الصلوات، ونقاطه عند كل
/// صلاة، والقادمة أكبر بهالة هادئة.
class _TimelineLayout extends StatelessWidget {
  const _TimelineLayout({
    required this.entries,
    required this.now,
    required this.isNext,
    required this.alertsOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final List<PrayerEntry> entries;
  final DateTime now;
  final bool Function(PrayerEntry entry) isNext;
  final Set<String> alertsOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  /// تقدم الآن بين أول موعد وآخره ٠..١ لامتلاء الخط.
  double get _progress {
    if (entries.length < 2) {
      return 0;
    }
    final int start = entries.first.at.millisecondsSinceEpoch;
    final int end = entries.last.at.millisecondsSinceEpoch;
    if (end <= start) {
      return 0;
    }
    return ((now.millisecondsSinceEpoch - start) / (end - start))
        .clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: _progress),
      duration: HamishMotion.durationFor(
        context,
        const Duration(milliseconds: 900),
      ),
      curve: HamishMotion.curve,
      builder: (BuildContext context, double progress, Widget? child) {
        return CustomPaint(
          painter: _TimelinePainter(
            progress: progress,
            count: entries.length,
            nextIndex: entries.indexWhere(isNext),
          ),
          child: child,
        );
      },
      child: Column(
        children: [
          for (final PrayerEntry entry in entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 34),
              child: Container(
                constraints: const BoxConstraints(minHeight: 68),
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isNext(entry) ? AppColors.mist : AppColors.paper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isNext(entry) ? AppColors.mosque : AppColors.gold,
                    width: isNext(entry) ? 1.8 : 1.3,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.name,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                          Text(
                            _stateLabel(entry, now, isNext(entry)),
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        entry.clockLabel,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    _AlertAndShare(
                      entry: entry,
                      alertOn: alertsOn.contains(entry.name),
                      onToggleAlert: onToggleAlert,
                      onShare: onShare,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.progress,
    required this.count,
    required this.nextIndex,
  });

  final double progress;
  final int count;
  final int nextIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (count == 0 || size.height <= 0) {
      return;
    }
    // الخط عند بداية RTL (يمين الشاشة) والصفوف مزاحة عنه.
    final double x = size.width - 17;
    final double rowHeight = size.height / count;
    final double top = rowHeight / 2;
    final double bottom = size.height - rowHeight / 2;
    canvas.drawLine(
      Offset(x, top),
      Offset(x, bottom),
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.5)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(x, top),
      Offset(x, top + (bottom - top) * progress),
      Paint()
        ..color = AppColors.mosque
        ..strokeWidth = 3.6
        ..strokeCap = StrokeCap.round,
    );
    for (int i = 0; i < count; i++) {
      final Offset point = Offset(x, top + rowHeight * i);
      final bool isNext = i == nextIndex;
      if (isNext) {
        canvas.drawCircle(
          point,
          12,
          Paint()..color = AppColors.mosque.withValues(alpha: 0.22),
        );
      }
      canvas.drawCircle(
        point,
        isNext ? 7 : 5,
        Paint()..color = isNext ? AppColors.mosque : AppColors.gold,
      );
      canvas.drawCircle(
        point,
        isNext ? 3 : 2.2,
        Paint()..color = AppColors.paper,
      );
    }
  }

  @override
  bool shouldRepaint(_TimelinePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.count != count ||
      oldDelegate.nextIndex != nextIndex;
}

/// المدار المتحرك: وضعية الحركة السلسة جداً.
///
/// الصلوات الست على مدار بمواضع أوقاتها من الفجر إلى
/// العشاء، وعلامة الآن شمس صغيرة تنساب حول المدار
/// بكسور الثانية، وقوس التقدم من السابقة إلى القادمة
/// يمتلئ لحظة بلحظة، والبطاقات تدخل متتابعة عند الظهور،
/// ولمس صلاة يعرض تفاصيلها أسفل المدار بتبديل ناعم.
/// النبضة تجدد قيمة الرسم وحدها فلا إعادة بناء للشجرة
/// مع كل إطار، وتقف عند تقليل حركة النظام.
class _OrbitLayout extends StatefulWidget {
  const _OrbitLayout({
    required this.entries,
    required this.now,
    required this.isNext,
    required this.alertsOn,
    required this.onToggleAlert,
    required this.onShare,
  });

  final List<PrayerEntry> entries;
  final DateTime now;
  final bool Function(PrayerEntry entry) isNext;
  final Set<String> alertsOn;
  final ValueChanged<PrayerEntry> onToggleAlert;
  final ValueChanged<PrayerEntry> onShare;

  @override
  State<_OrbitLayout> createState() => _OrbitLayoutState();
}

class _OrbitLayoutState extends State<_OrbitLayout>
    with TickerProviderStateMixin {
  final ValueNotifier<DateTime> _live = ValueNotifier<DateTime>(
    DateTime.now(),
  );
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Ticker? _ticker;
  String? _selectedName;

  PrayerEntry get _selected {
    for (final PrayerEntry entry in widget.entries) {
      if (entry.name == _selectedName) {
        return entry;
      }
    }
    for (final PrayerEntry entry in widget.entries) {
      if (widget.isNext(entry)) {
        return entry;
      }
    }
    return widget.entries.first;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _entrance.value = 1;
      _ticker?.dispose();
      _ticker = null;
      _live.value = widget.now;
    } else {
      if (!_entrance.isCompleted && !_entrance.isAnimating) {
        _entrance.forward();
      }
      _ticker ??= createTicker((Duration _) {
        _live.value = DateTime.now();
      })
        ..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _entrance.dispose();
    _live.dispose();
    super.dispose();
  }

  /// زاوية موعد على المدار: الفجر أعلى المدار والعشاء
  /// يكمل الدورة تقريباً، بترتيب اليوم باتجاه عقارب الساعة.
  double _angleOf(DateTime at) {
    final List<PrayerEntry> entries = widget.entries;
    if (entries.length < 2) {
      return -math.pi / 2;
    }
    final int start = entries.first.at.millisecondsSinceEpoch;
    final int end = entries.last.at.millisecondsSinceEpoch;
    final double fraction = end <= start
        ? 0
        : ((at.millisecondsSinceEpoch - start) / (end - start)).clamp(0.0, 1.0);
    // يترك فراغاً أسفل المدار بين العشاء وفجر الغد.
    return -math.pi / 2 + fraction * math.pi * 2 * 0.88;
  }

  /// زوايا عرض البطاقات بفصل زاوي أدنى: مواضع الأوقات
  /// الحقيقية تقرّب الفجر من الشروق حتى تتراكب بطاقتاهما،
  /// فتتباعد البطاقات بترتيبها نفسه على المدار بلا تراكب،
  /// وعلامة الآن وحدها على موضع الوقت الحقيقي.
  List<double> _displayAngles() {
    final List<double> angles = <double>[
      for (final PrayerEntry entry in widget.entries) _angleOf(entry.at),
    ];
    if (angles.length < 2) {
      return angles;
    }
    const double minSeparation = 0.92;
    const double start = -math.pi / 2;
    const double end = start + math.pi * 2 * 0.88;
    for (int i = 1; i < angles.length; i++) {
      if (angles[i] < angles[i - 1] + minSeparation) {
        angles[i] = angles[i - 1] + minSeparation;
      }
    }
    if (angles.last > end) {
      angles[angles.length - 1] = end;
      for (int i = angles.length - 2; i >= 0; i--) {
        if (angles[i] > angles[i + 1] - minSeparation) {
          angles[i] = angles[i + 1] - minSeparation;
        }
      }
    }
    if (angles.first < start) {
      angles[0] = start;
      for (int i = 1; i < angles.length; i++) {
        if (angles[i] < angles[i - 1] + minSeparation) {
          angles[i] = angles[i - 1] + minSeparation;
        }
      }
    }
    return angles;
  }

  @override
  Widget build(BuildContext context) {
    final PrayerEntry selected = _selected;
    final List<double> displayAngles = _displayAngles();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double size = math.min(constraints.maxWidth, 380);
            final Offset center = Offset(size / 2, size / 2);
            final double orbitRadius = size * 0.36;
            return Center(
              child: SizedBox(
                width: size,
                height: size,
                child: AnimatedBuilder(
                  animation: _entrance,
                  builder: (BuildContext context, Widget? _) {
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: ValueListenableBuilder<DateTime>(
                            valueListenable: _live,
                            builder: (
                              BuildContext context,
                              DateTime moment,
                              Widget? __,
                            ) {
                              final DateTime shown =
                                  moment.year == widget.now.year
                                      ? moment
                                      : widget.now;
                              return CustomPaint(
                                painter: _OrbitPainter(
                                  nowAngle: _angleOf(shown),
                                  nextAngle: _angleOf(
                                    widget.entries
                                        .firstWhere(
                                          widget.isNext,
                                          orElse: () => widget.entries.last,
                                        )
                                        .at,
                                  ),
                                  entrance: Curves.easeOutCubic
                                      .transform(_entrance.value),
                                ),
                              );
                            },
                          ),
                        ),
                        // قلب المدار: الصلاة القادمة ووقتها.
                        Center(
                          child: SizedBox(
                            width: size * 0.44,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selected.name,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 34,
                                    fontWeight: FontWeight.w700,
                                    height: 1.2,
                                    color: AppColors.mosqueDark,
                                  ),
                                ),
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: Text(
                                    selected.clockLabel,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'IBMPlexSansArabic',
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.goldDark,
                                    ),
                                  ),
                                ),
                                Text(
                                  _stateLabel(
                                    selected,
                                    widget.now,
                                    widget.isNext(selected),
                                  ),
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'IBMPlexSansArabic',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.goldDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        for (int i = 0; i < widget.entries.length; i++)
                          _orbitNode(
                            context,
                            entry: widget.entries[i],
                            index: i,
                            angle: displayAngles[i],
                            center: center,
                            orbitRadius: orbitRadius,
                            size: size,
                          ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          'المس صلاة على المدار لعرض تفاصيلها، وعلامة الشمس '
          'هي موضع الآن بين الصلوات.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: HamishMotion.durationFor(
            context,
            const Duration(milliseconds: 550),
          ),
          switchInCurve: HamishMotion.curve,
          switchOutCurve: HamishMotion.reverseCurve,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.08),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Container(
            key: ValueKey<String>(selected.name),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: widget.isNext(selected) ? AppColors.mist : AppColors.paper,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color:
                    widget.isNext(selected) ? AppColors.mosque : AppColors.gold,
                width: widget.isNext(selected) ? 1.8 : 1.3,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${selected.name} · ${selected.clockLabel}',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      Text(
                        _stateLabel(
                          selected,
                          widget.now,
                          widget.isNext(selected),
                        ),
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                // الجرس على بطاقة المدار بجانب وقتها؛ هنا
                // المشاركة وحدها فلا يتكرر الجرس.
                IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 56, minHeight: 56),
                  padding: EdgeInsets.zero,
                  onPressed: () => widget.onShare(selected),
                  tooltip: 'تنزيل ومشاركة ${selected.name} بالصورة',
                  icon: Icon(
                    Icons.share_outlined,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// بطاقة صلاة على المدار تدخل متتابعة: تظهر وتنمو
  /// بمنحنى هادئ بتأخر يسير عن سابقتها، فتتولد الحركة
  /// سلسة جداً بلا قفز ولا ارتداد.
  Widget _orbitNode(
    BuildContext context, {
    required PrayerEntry entry,
    required int index,
    required double angle,
    required Offset center,
    required double orbitRadius,
    required double size,
  }) {
    final Offset point = Offset(
      center.dx + orbitRadius * math.cos(angle),
      center.dy + orbitRadius * math.sin(angle),
    );
    final double nodeWidth = size < 320 ? 82 : 94;
    const double nodeHeight = 76;
    final double left =
        (point.dx - nodeWidth / 2).clamp(0, math.max(0, size - nodeWidth));
    final double top =
        (point.dy - nodeHeight / 2).clamp(0, math.max(0, size - nodeHeight));
    final double delay = index * 0.09;
    final double t = Curves.easeOutCubic.transform(
      ((_entrance.value - delay) / (1 - delay)).clamp(0.0, 1.0),
    );
    final bool isNext = widget.isNext(entry);
    final bool isSelected = entry.name == _selected.name;
    final bool passed = entry.at.isBefore(widget.now) && !isNext;
    return Positioned(
      left: left,
      top: top,
      width: nodeWidth,
      height: nodeHeight,
      child: Opacity(
        opacity: t,
        child: Transform.scale(
          scale: 0.82 + 0.18 * t,
          child: Semantics(
            button: true,
            selected: isSelected,
            label: '${entry.name} ${entry.clockLabel}، '
                '${_stateLabel(entry, widget.now, isNext)}، '
                'اضغط لعرض تفاصيلها',
            onTap: () => setState(() => _selectedName = entry.name),
            child: ExcludeSemantics(
              child: InkWell(
                onTap: () => setState(() => _selectedName = entry.name),
                borderRadius: BorderRadius.circular(16),
                child: AnimatedContainer(
                  duration: HamishMotion.durationFor(
                    context,
                    const Duration(milliseconds: 450),
                  ),
                  curve: HamishMotion.curve,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                  decoration: BoxDecoration(
                    color: isNext ? AppColors.mosque : AppColors.paper,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.goldDark
                          : isNext
                              ? AppColors.mosqueDark
                              : AppColors.gold,
                      width: isSelected ? 2.2 : 1.3,
                    ),
                    boxShadow: isNext
                        ? <BoxShadow>[
                            BoxShadow(
                              color: AppColors.mosque.withValues(alpha: 0.35),
                              blurRadius: 14,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${passed ? '✓ ' : ''}${entry.name}',
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          color: isNext
                              ? AppColors.paper
                              : AppColors.mosqueDark.withValues(
                                  alpha: passed ? 0.62 : 1,
                                ),
                        ),
                      ),
                      // الوقت وجرسه بجانبه مباشرة على البطاقة.
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              entry.clockLabel,
                              maxLines: 1,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: isNext
                                    ? AppColors.paper
                                    : AppColors.goldDark.withValues(
                                        alpha: passed ? 0.7 : 1,
                                      ),
                              ),
                            ),
                          ),
                          if (entry.isPrayer)
                            Semantics(
                              button: true,
                              selected: widget.alertsOn.contains(entry.name),
                              label: widget.alertsOn.contains(entry.name)
                                  ? 'تنبيه ${entry.name} مختار ومحفوظ، '
                                      'اضغط لإلغاء اختياره'
                                  : 'تنبيه ${entry.name} غير مختار، '
                                      'اضغط لاختياره وحفظه',
                              onTap: () => widget.onToggleAlert(entry),
                              child: ExcludeSemantics(
                                child: InkWell(
                                  onTap: () => widget.onToggleAlert(entry),
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: Center(
                                      child: DrawnBell(
                                        active: widget.alertsOn
                                            .contains(entry.name),
                                        size: 24,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox(width: 40, height: 40),
                        ],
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

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({
    required this.nowAngle,
    required this.nextAngle,
    required this.entrance,
  });

  final double nowAngle;
  final double nextAngle;
  final double entrance;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width * 0.36;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);
    // مدار اليوم الخافت يرسم نفسه مع الدخول.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * 0.88 * entrance,
      false,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    // قوس التقدم من بداية اليوم إلى الآن بلون مسجدي.
    final double doneSweep = (nowAngle + math.pi / 2) * entrance;
    if (doneSweep > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        doneSweep,
        false,
        Paint()
          ..color = AppColors.mosque
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
    // علامة الآن: شمس صغيرة بهالة تنساب حول المدار.
    final Offset sun = Offset(
      center.dx + radius * math.cos(nowAngle),
      center.dy + radius * math.sin(nowAngle),
    );
    canvas.drawCircle(
      sun,
      13 * entrance,
      Paint()..color = AppColors.gold.withValues(alpha: 0.32),
    );
    canvas.drawCircle(
      sun,
      7 * entrance,
      Paint()..color = const Color(0xFFE6C87E),
    );
    canvas.drawCircle(
      sun,
      7 * entrance,
      Paint()
        ..color = AppColors.goldDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) =>
      oldDelegate.nowAngle != nowAngle ||
      oldDelegate.nextAngle != nextAngle ||
      oldDelegate.entrance != entrance;
}
