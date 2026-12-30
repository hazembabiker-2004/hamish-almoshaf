import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';

/// هيدر «اليوم»: Slide تلقائي كل نحو أربع ثوانٍ بتلاشٍ كامل (Crossfade)
/// وضباب أبيض ناعم، فيه صورة الشيخ بارزة واسمه فقط مرفوعاً
/// قليلاً عن القاع. بلا جمل تلميح وبلا أيقونة تشغيل وبلا مؤشرات.
///
/// الضغط على الهيدر يفتح القراء، والسحب الأفقي يبدّل الشيخ. مع تقليل
/// الحركة يقف التبديل التلقائي ويبقى الضغط والسحب.
class HeroSlide extends StatefulWidget {
  const HeroSlide({
    super.key,
    required this.reciters,
    required this.onOpenReciters,
  });

  final List<TodayReciter> reciters;
  final VoidCallback onOpenReciters;

  @override
  State<HeroSlide> createState() => _HeroSlideState();
}

class _HeroSlideState extends State<HeroSlide> {
  int _index = 0;
  Timer? _timer;
  bool _reduceMotion = false;
  bool _accessibleNavigation = false;

  /// التبديل التلقائي يعمل دائماً بالتلاشي المعتمد، ويقف فقط
  /// مع تقليل الحركة أو التنقل الميسّر في النظام، فلا يتبدل
  /// الاسم وحده تحت تركيز قارئ شاشة فعلي (ع-8). مجرد تفعيل
  /// الدلالات في الجهاز لا يوقفه، فقد كان يجمّد السلايد عند
  /// كثير من المستخدمين بلا قارئ شاشة.
  bool get _autoAdvancePaused => _reduceMotion || _accessibleNavigation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // يبدأ المؤقت من أول مرة، ويعاد ضبطه عند تغير تقليل
    // الحركة أو التنقل الميسّر.
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _accessibleNavigation = MediaQuery.accessibleNavigationOf(context);
    _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (_autoAdvancePaused || widget.reciters.length < 2) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 4), (Timer timer) {
      _show(_index + 1);
    });
  }

  void _show(int index) {
    if (!mounted || widget.reciters.isEmpty) {
      return;
    }
    setState(() {
      _index = index % widget.reciters.length;
      if (_index < 0) {
        _index += widget.reciters.length;
      }
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final double velocity = details.primaryVelocity ?? 0;
    if (velocity.abs() < 120) {
      return;
    }
    // في واجهة عربية: السحب نحو اليسار يقدّم التالي، ونحو اليمين يرجع.
    _show(velocity < 0 ? _index + 1 : _index - 1);
    _restartTimer();
  }

  @override
  Widget build(BuildContext context) {
    final TodayReciter current = widget.reciters[_index];
    return Semantics(
      button: true,
      label: 'الشيخ ${current.name}، اضغط لفتح القراء',
      onTap: widget.onOpenReciters,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: widget.onOpenReciters,
          onHorizontalDragEnd: _onDragEnd,
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double height = (constraints.maxWidth * 0.92).clamp(
                300.0,
                460.0,
              );
              return Container(
                height: height,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.gold, width: 2),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(190),
                    bottom: Radius.circular(28),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.mosqueDark.withValues(alpha: 0.28),
                      blurRadius: 36,
                      offset: const Offset(0, 18),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(188),
                    bottom: Radius.circular(26),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      AnimatedSwitcher(
                        duration: _reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 900),
                        switchInCurve: Curves.easeInOut,
                        switchOutCurve: Curves.easeInOut,
                        layoutBuilder:
                            (Widget? currentChild, List<Widget> previous) {
                          return Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              ...previous,
                              if (currentChild != null) currentChild,
                            ],
                          );
                        },
                        child: _layer(current),
                      ),
                      // إطار داخلي رقيق كالنموذج المعتمد.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Container(
                            margin: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.55),
                                width: 1.5,
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(180),
                                bottom: Radius.circular(20),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// طبقة شيخ واحد: الصورة والضباب والاسم يتلاشون معاً تلاشياً كاملاً.
  Widget _layer(TodayReciter reciter) {
    return Stack(
      key: ValueKey<String>(reciter.name),
      fit: StackFit.expand,
      children: <Widget>[
        // صورة حقيقية مرخصة من الأصل المحلي إن وُضعت، وإلا
        // البورتريه المرسوم في الموضع والحجم نفسيهما.
        // اقتراب بصري بطيء مرة واحدة مع كل شيخ، يقف مع
        // تقليل الحركة، فلا صورة جامدة ولا حركة متكررة.
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: _reduceMotion ? 1 : 1.045, end: 1),
          duration: _reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 2400),
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double scale, Widget? child) {
            return Transform.scale(scale: scale, child: child);
          },
          child: Image.asset(
            reciter.photoAsset,
            fit: BoxFit.cover,
            semanticLabel: 'بورتريه الشيخ ${reciter.name}',
            errorBuilder:
                (BuildContext context, Object error, StackTrace? stackTrace) =>
                    ReciterPortrait(
              seed: reciter.seed,
              semanticLabel: 'بورتريه الشيخ ${reciter.name}',
            ),
          ),
        ),
        const _WhiteMist(),
        Positioned(
          left: 16,
          right: 16,
          // الاسم مرفوع قليلاً عن القاع كما اعتمد حازم.
          bottom: 56,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.paper.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.gold, width: 1.6),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.mosqueDark.withValues(alpha: 0.22),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Text(
                reciter.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 37,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// ضباب أبيض ناعم يكثف عند الأسفل والجوانب لا على الوجه، كما في النموذج.
class _WhiteMist extends StatelessWidget {
  const _WhiteMist();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const <double>[0.42, 0.74, 1],
                colors: <Color>[
                  Colors.white.withValues(alpha: 0),
                  Colors.white.withValues(alpha: 0.55),
                  Colors.white.withValues(alpha: 0.94),
                ],
              ),
            ),
          ),
          for (final Alignment side in const <Alignment>[
            Alignment.centerLeft,
            Alignment.centerRight,
          ])
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(side.x, 0.55),
                  radius: 0.85,
                  colors: <Color>[
                    Colors.white.withValues(alpha: 0.72),
                    Colors.white.withValues(alpha: 0),
                  ],
                  stops: const <double>[0, 0.75],
                ),
              ),
            ),
          for (final Alignment spot in const <Alignment>[
            Alignment(-0.72, 0.62),
            Alignment(0.72, 0.58),
            Alignment(-0.4, 0.92),
            Alignment(0.4, 0.92),
          ])
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: spot,
                  radius: 0.55,
                  colors: <Color>[
                    Colors.white.withValues(alpha: 0.85),
                    Colors.white.withValues(alpha: 0),
                  ],
                  stops: const <double>[0, 0.8],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
