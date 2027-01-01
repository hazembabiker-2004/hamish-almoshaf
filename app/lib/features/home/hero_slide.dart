import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';

/// هيدر «اليوم»: Slide تلقائي كل نحو أربع ثوانٍ بتلاشٍ كامل
/// هادئ، فيه صورة الشيخ واسمه فقط بضباب أبيض كما اعتمد حازم.
///
/// الصورة مدمجة لا تلتهم الصفحة، ومحاذاتها علوية فيبقى الوجه
/// في النصف العلوي واضحاً، والضباب لا يبدأ إلا في الثلث
/// السفلي، والاسم شريط صغير ملتصق بالقاع لا يصعد إلى الوجه
/// أبداً مهما طال أو كبر خط النظام. الضغط يفتح القراء،
/// والسحب الأفقي يبدّل الشيخ، ومع تقليل الحركة أو التنقل
/// الميسّر يقف التبديل التلقائي ويبقى الضغط والسحب.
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

  bool get _autoAdvancePaused => _reduceMotion || _accessibleNavigation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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
              // ارتفاع مدمج: نحو ثلثي العرض لا ضعفه، فتبقى
              // آية اليوم وبقية الأولويات في مجال العين.
              final double height = (constraints.maxWidth * 0.62).clamp(
                204.0,
                292.0,
              );
              const BorderRadius radius = BorderRadius.vertical(
                top: Radius.circular(112),
                bottom: Radius.circular(26),
              );
              return Container(
                height: height,
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppColors.gold.withValues(alpha: 0.75),
                    width: 1.6,
                  ),
                  borderRadius: radius,
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.mosqueDark.withValues(alpha: 0.16),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: radius,
                  child: AnimatedSwitcher(
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 1150),
                    switchInCurve: HamishMotion.curve,
                    switchOutCurve: HamishMotion.curve,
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
                    child: _layer(current, constraints.maxWidth),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// طبقة شيخ واحد: الصورة والضباب والاسم يتلاشون معاً.
  Widget _layer(TodayReciter reciter, double width) {
    return Stack(
      key: ValueKey<String>(reciter.name),
      fit: StackFit.expand,
      children: <Widget>[
        // اقتراب بصري بالكاد يُرى، مرة واحدة مع كل شيخ،
        // ومحاذاة علوية تبقي الوجه في الأعلى بعيداً عن الاسم.
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: _reduceMotion ? 1 : 1.025, end: 1),
          duration: _reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 3200),
          curve: HamishMotion.enterCurve,
          builder: (BuildContext context, double scale, Widget? child) {
            return Transform.scale(
              scale: scale,
              alignment: Alignment.topCenter,
              child: child,
            );
          },
          child: Image.asset(
            reciter.photoAsset,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.72),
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
        // الاسم وحده، شريطاً صغيراً في القاع تماماً: لا يغطي
        // الوجه ولا يقترب منه، ويكبر نحو الأسفل فقط عند
        // التفافه أو تكبير خط النظام.
        Positioned(
          left: 18,
          right: 18,
          bottom: 14,
          child: Center(
            child: Container(
              constraints: BoxConstraints(maxWidth: width * 0.86),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.paper.withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.8),
                  width: 1.3,
                ),
              ),
              child: Text(
                reciter.name,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: width < 340 ? 25 : 28,
                  height: 1.4,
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

/// ضباب أبيض ناعم في الثلث السفلي فقط، حيث يستقر الاسم؛
/// النصف العلوي حيث الوجه بلا ضباب إطلاقاً.
class _WhiteMist extends StatelessWidget {
  const _WhiteMist();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[0.56, 0.82, 1],
            colors: <Color>[
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.42),
              Colors.white.withValues(alpha: 0.9),
            ],
          ),
        ),
      ),
    );
  }
}
