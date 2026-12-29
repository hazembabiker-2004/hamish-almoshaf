import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/intro/intro_star.dart';

/// إنترو «هامش المصحف» — جودة لا سرعة، على مرجعين اعتمدهما حازم:
///
/// * Al Dhafra لكتابة اسم التطبيق: «هامش المصحف» بالرقعة يُكتب من
///   اليمين إلى اليسار بحافة حبر ناعمة تتبعها نقطة قلم ذهبية، ثم
///   يستقر الاسم كاملاً بلا أي قصّ ولا قناع.
/// * Al Kalema Al Baqaya لظهور المحتويات: عبارات خطية تتتابع واحدة
///   بعد أخرى وتبقى كلها على الشاشة، لا كلمة تومض وتختفي قبل أن
///   تُقرأ؛ لكل عبارة خط تذهيب رقيق ينمو تحتها كمسطرة الخطاط.
///
/// المشهد الكامل (أول تشغيل) سبع ثوانٍ وستة أعشار هادئة: نقطة نور
/// تبني النجمة الثمانية من دائرة ومربعين بينهما ٤٥ درجة بتذهيب
/// مطفي، ثم الاسم يكتب على مهل في أكثر من ثانيتين، ثم المحتويات
/// الست متتابعة، ثم الشعار يستقر، ثم تلاشٍ رقيق إلى «اليوم» فلا
/// يختفي المشهد بسرعة قبل أن يقرأ. المختصر بعدها ثانيتان وستة
/// أعشار: نجمة واسم يكتب في أكثر من ثانية وشعار. بلا أي زر تجاوز وبلا
/// وسيلة لإعادته وبلا وميض وبلا أي صوت. مع تقليل الحركة
/// يظهر المشهد مكتملاً ثابتاً من أول لحظة ويتلاشى فقط في آخره.
///
/// كل الرسم [CustomPainter] خفيف والتحريك تحويلات وألفا فقط، بلا
/// أصول صورية؛ فالمشهد سلس عند 60fps وحجمه مصدراً بضعة كيلوبايتات.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.full, required this.onFinished});

  /// كاملة عند أول تشغيل، ومختصرة بعدها.
  final bool full;

  /// يُستدعى مرة واحدة عند اكتمال الإنترو وتلاشيه.
  final VoidCallback onFinished;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  /// عبارات المحتويات بترتيب ظهورها المتتابع، تبقى كلها ظاهرة.
  static const List<String> _contents = <String>[
    'آياتٌ تُتلى',
    'تلاوة وقراء السودان',
    'تفسير',
    'أذكار',
    'مواقيت وقبلة',
    'ورد وحفظ',
  ];

  static const Duration _fullDuration = Duration(milliseconds: 7600);
  static const Duration _shortDuration = Duration(milliseconds: 2600);
  static const Duration _reducedFullDuration = Duration(milliseconds: 1500);
  static const Duration _reducedShortDuration = Duration(milliseconds: 1200);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.full ? _fullDuration : _shortDuration,
  );

  bool _started = false;
  bool _reduceMotion = false;
  bool _finished = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _controller.duration =
          widget.full ? _reducedFullDuration : _reducedShortDuration;
    }
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed && !_finished) {
        _finished = true;
        widget.onFinished();
      }
    });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _segment(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  /// تنعيم خماسي (smootherstep): السرعة والتسارع صفر عند
  /// الطرفين، فتبدأ كتابة الاسم وتنتهي بلا أي قفزة أو
  /// تسارع محسوس، كقلم يلمس الورق ويرفع عنه بهدوء تام.
  double _smoother(double t, double start, double end) {
    final double x = _segment(t, start, end);
    return x * x * x * (x * (x * 6 - 15) + 10);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'هامش المصحف، كل ما يعينك في كتاب الله في هامش واحد',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.paperWarm, AppColors.paper],
            ),
          ),
          child: Stack(
            children: <Widget>[
              const Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _PaperDotsPainter()),
                ),
              ),
              _warmGlow(),
              _marginStrip(),
              AnimatedBuilder(
                animation: _controller,
                builder: (BuildContext context, Widget? child) {
                  return _scene(context, _controller.value);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// ضوء ورقي هادئ جداً خلف النجمة، ثابت لا ينبض فلا وميض ولا إشعاع.
  Widget _warmGlow() {
    return const Positioned.fill(
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.32),
              radius: 0.85,
              colors: <Color>[
                Color(0x1AE5DBBF),
                Color(0x00E5DBBF),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// شريط الهامش الأخضر بحافة مذهبة في جهة البداية ينمو من الأعلى،
  /// كهامش صفحة مصحف يفتح.
  Widget _marginStrip() {
    return PositionedDirectional(
      start: 0,
      top: 0,
      bottom: 0,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double grow =
              _reduceMotion ? 1 : _smoother(_controller.value, 0, 0.10);
          return FractionallySizedBox(
            heightFactor: grow,
            alignment: Alignment.topCenter,
            child: Container(
              width: 12,
              decoration: BoxDecoration(
                color: AppColors.mosque,
                border: BorderDirectional(
                  end: BorderSide(color: AppColors.gold, width: 2.5),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _scene(BuildContext context, double rawT) {
    final Size screen = MediaQuery.sizeOf(context);
    final bool full = widget.full;
    // عند تقليل الحركة يقف المشهد مكتملاً، ولا يتحرك إلا تلاشيه.
    final double t = _reduceMotion ? 0.93 : rawT;
    final double fadeOut = _reduceMotion
        ? 1 - _smoother(rawT, 0.76, 1)
        : 1 - _smoother(rawT, full ? 0.935 : 0.88, 1);

    // الخط الزمني الكامل (7.6 ثانية): نجمة 0.01–0.20، اسم
    // 0.18–0.48 يكتب بتنعيم خماسي في نحو 2.3 ثانية على مهل،
    // محتويات من 0.53 متتابعة، شعار 0.82–0.90 يستقر قبل
    // تلاشٍ 0.94–1. المختصر (2.6 ثانية): نجمة 0.02–0.42،
    // اسم 0.36–0.78 يكتب في نحو 1.1 ثانية، شعار 0.78–0.90،
    // تلاشٍ 0.92–1، وبلا محتويات.
    final double starProgress =
        full ? _smoother(t, 0.01, 0.20) : _smoother(t, 0.02, 0.42);
    final double nameReveal =
        full ? _smoother(t, 0.18, 0.48) : _smoother(t, 0.36, 0.78);
    final double flourishIn =
        full ? _smoother(t, 0.47, 0.54) : _smoother(t, 0.76, 0.86);
    final double sloganIn =
        full ? _smoother(t, 0.82, 0.90) : _smoother(t, 0.78, 0.90);

    final double starSize =
        math.min(screen.width * 0.46, screen.height * 0.3).clamp(104.0, 196.0);
    final double nameSize =
        math.min(screen.width * 0.148, screen.height * 0.1).clamp(34.0, 78.0);
    final double contentSize = (screen.width * 0.056).clamp(17.0, 22.0);
    final double sloganSize = (screen.width * 0.054).clamp(17.0, 23.0);

    return Opacity(
      key: const ValueKey<String>('intro-scene-fade'),
      opacity: fadeOut,
      child: Transform.translate(
        offset: Offset(0, -8 * (1 - fadeOut)),
        child: Center(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: (screen.width * 0.07).clamp(18.0, 40.0),
              vertical: 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IntroStar(
                  key: const ValueKey<String>('intro-star'),
                  progress: starProgress,
                  size: starSize,
                ),
                const SizedBox(height: 2),
                _appName(nameReveal, nameSize),
                _flourish(flourishIn),
                if (full) ...<Widget>[
                  const SizedBox(height: 20),
                  _contentsRows(t, contentSize),
                  const SizedBox(height: 22),
                ] else
                  const SizedBox(height: 16),
                _slogan(sloganIn, sloganSize),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// اسم التطبيق بالرقعة يُكتب من اليمين بحافة حبر ناعمة ونقطة قلم
  /// ذهبية تتبعها. موضع الاسم وحجمه ثابتان من أول إطار فلا يقفز،
  /// وبعد اكتمال الكتابة يعرض نصاً صافياً بلا قناع وبلا قصّ نهائياً،
  /// بحشوة الرقعة الآمنة حول نقاطه والذيول.
  Widget _appName(double reveal, double fontSize) {
    final Widget name = Padding(
      padding: AppFonts.ruqaaNamePadding(fontSize),
      child: Text(
        'هامش المصحف',
        key: const ValueKey<String>('intro-name'),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: AppFonts.ruqaaNameStyle(fontSize: fontSize),
        strutStyle: AppFonts.ruqaaNameStrut(fontSize),
      ),
    );
    final Widget written;
    if (reveal >= 1) {
      written = name;
    } else if (reveal <= 0) {
      written = Opacity(opacity: 0, child: name);
    } else {
      // حافة ناعمة بعرض 36% من الاسم بتدرج خماسي متعدد
      // الوقفات: الحبر خلفها مكتمل وأمامها يذوب تدريجياً كأن
      // القلم ما زال يكتب، لا سكين قصّ حادة ولا خطوة لونية.
      const double soft = 0.36;
      written = Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) {
              final double edge = math.max(0, reveal - soft);
              return LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: <Color>[
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: 0.82),
                  Colors.white.withValues(alpha: 0.45),
                  Colors.white.withValues(alpha: 0.16),
                  Colors.transparent,
                ],
                stops: <double>[
                  0,
                  edge,
                  edge + soft * 0.35,
                  edge + soft * 0.62,
                  edge + soft * 0.85,
                  reveal,
                ],
              ).createShader(bounds);
            },
            child: name,
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: _PenPointPainter(reveal: reveal),
            ),
          ),
        ],
      );
    }
    return FittedBox(fit: BoxFit.scaleDown, child: written);
  }

  /// فاصل تذهيب تحت الاسم: خطان رقيقان ومعيّن صغير في الوسط،
  /// ينفتح من المركز بعد كتابة الاسم.
  Widget _flourish(double progress) {
    return Opacity(
      opacity: progress,
      child: Transform.scale(
        scaleX: 0.25 + 0.75 * progress,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _flourishLine(),
            const SizedBox(width: 10),
            Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: 7,
                height: 7,
                color: AppColors.gold,
              ),
            ),
            const SizedBox(width: 10),
            _flourishLine(),
          ],
        ),
      ),
    );
  }

  Widget _flourishLine() {
    return Container(
      width: 64,
      height: 1.6,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            const Color(0x00B08A3C),
            AppColors.gold,
            const Color(0x00B08A3C),
          ],
        ),
      ),
    );
  }

  /// المحتويات الست في ثلاثة أسطر خطية، عبارتان في السطر بينهما
  /// معيّن ذهبي صغير، تظهر متتابعة بترتيب القراءة وتبقى كلها.
  /// الأسطر محجوزة الحجم من البداية فلا يتحرك شيء أثناء الظهور.
  Widget _contentsRows(double t, double fontSize) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int row = 0; row < 3; row++) ...<Widget>[
          if (row > 0) const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _contentPhrase(row * 2, t, fontSize),
                _contentSeparator(_phraseProgress(row * 2 + 1, t)),
                _contentPhrase(row * 2 + 1, t, fontSize),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// تقدّم ظهور العبارة: تبدأ كل 0.04 من المشهد (نحو 300ms)
  /// وتكتمل في 0.07 (نحو 530ms) بتنعيم خماسي، فتُقرأ كل
  /// عبارة وهي تستقر بهدوء ولا تختفي.
  double _phraseProgress(int index, double t) =>
      _smoother(t, 0.53 + index * 0.04, 0.53 + index * 0.04 + 0.07);

  Widget _contentPhrase(int index, double t, double fontSize) {
    final double progress = _phraseProgress(index, t);
    return Opacity(
      key: ValueKey<String>('intro-content-$index'),
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 12 * (1 - progress)),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                _contents[index],
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.amiri,
                  fontSize: fontSize,
                  height: 1.55,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              const SizedBox(height: 3),
              // مسطرة تذهيب تنمو من جهة البداية تحت العبارة.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: math.max(progress, 0.001),
                  child: Container(
                    height: 1.6,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerRight,
                        end: Alignment.centerLeft,
                        colors: <Color>[
                          AppColors.gold.withValues(alpha: 0.75),
                          AppColors.gold.withValues(alpha: 0.1),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _contentSeparator(double progress) {
    return Opacity(
      opacity: progress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: 6,
            height: 6,
            color: AppColors.gold.withValues(alpha: 0.8),
          ),
        ),
      ),
    );
  }

  Widget _slogan(double progress, double fontSize) {
    return Opacity(
      key: const ValueKey<String>('intro-slogan'),
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, 10 * (1 - progress)),
        child: Text(
          'كل ما يعينك في كتاب الله في هامش واحد',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFonts.amiri,
            fontSize: fontSize,
            height: 1.7,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
      ),
    );
  }
}

/// نقطة قلم ذهبية عند حافة كتابة الاسم، هالتها رقيقة وتخفت عند
/// طرفي الكتابة فلا تومض.
class _PenPointPainter extends CustomPainter {
  const _PenPointPainter({required this.reveal});

  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    final double fade = math.sin(math.pi * reveal.clamp(0.0, 1.0));
    if (fade <= 0.01) {
      return;
    }
    // الكتابة من اليمين: حافة الحبر تنتقل نحو اليسار مع التقدّم،
    // وارتفاعها عند خط أساس الرقعة تقريباً.
    final Offset point = Offset(
      size.width * (1 - reveal),
      size.height * 0.58,
    );
    canvas.drawCircle(
      point,
      11,
      Paint()
        ..shader = ui.Gradient.radial(
          point,
          11,
          <Color>[
            AppColors.gold.withValues(alpha: 0.14 * fade),
            AppColors.gold.withValues(alpha: 0),
          ],
        ),
    );
    canvas.drawCircle(
      point,
      4.2,
      Paint()..color = AppColors.gold.withValues(alpha: fade),
    );
    canvas.drawCircle(
      point,
      1.8,
      Paint()..color = AppColors.paper.withValues(alpha: 0.95 * fade),
    );
  }

  @override
  bool shouldRepaint(_PenPointPainter oldDelegate) =>
      oldDelegate.reveal != reveal;
}

/// نقاط ورقية خفيفة كخلفية النموذج المعتمد، ثابتة في طبقة وحدها.
class _PaperDotsPainter extends CustomPainter {
  const _PaperDotsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint dot = Paint()..color = AppColors.gold.withValues(alpha: 0.08);
    const double step = 22;
    for (double y = step / 2; y < size.height; y += step) {
      for (double x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperDotsPainter oldDelegate) => false;
}
