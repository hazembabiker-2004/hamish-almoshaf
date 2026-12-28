import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';

/// إنترو «هامش المصحف»: نقطة نور تبني نجمة الهامش الثمانية، ثم تتتابع
/// كلمات المحتويات بطريقة الكلمة الباقية في النسخة الكاملة، ثم يظهر اسم
/// التطبيق بالرقعة بانسياب يليه الشعار، ويتلاشى المشهد كله للنهاية.
///
/// بلا أي زر وبلا أي وسيلة تجاوز نهائياً، وبلا وميض. النسخة الكاملة لا
/// تتجاوز 4.8 ثانية والمختصرة نحو 1.2 ثانية. مع تقليل الحركة يظهر
/// المشهد ثابتاً مكتملاً وقصيراً.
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
  static const List<String> _contents = <String>[
    'آياتٌ تُتلى',
    'تلاوة وقراء السودان',
    'تفسير',
    'أذكار',
    'مواقيت وقبلة',
    'ورد وحفظ',
  ];

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.full
        ? const Duration(milliseconds: 4800)
        : const Duration(milliseconds: 1200),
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
      // ثابت وقصير: المشهد مكتمل من أول لحظة، وتلاشٍ أخير رقيق فقط.
      _controller.duration = const Duration(milliseconds: 900);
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

  double _ease(double t, double start, double end) =>
      Curves.easeInOut.transform(_segment(t, start, end));

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'هامش المصحف، كل ما يعينك في كتاب الله في هامش واحد',
      child: ColoredBox(
        color: AppColors.paper,
        child: Stack(
          children: <Widget>[
            Positioned.fill(child: CustomPaint(painter: _PaperDotsPainter())),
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
    );
  }

  /// شريط الهامش الأخضر بحافة مذهبة في جهة البداية، كما في النموذج.
  Widget _marginStrip() {
    return PositionedDirectional(
      start: 0,
      top: 0,
      bottom: 0,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double grow =
              _reduceMotion ? 1 : _ease(_controller.value, 0, 0.1);
          return FractionallySizedBox(
            heightFactor: grow,
            alignment: Alignment.topCenter,
            child: Container(
              width: 12,
              decoration: const BoxDecoration(
                color: AppColors.mosque,
                border: const BorderDirectional(
                  end: const BorderSide(color: AppColors.gold, width: 2.5),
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
    final bool full = widget.full && !_reduceMotion;
    // عند تقليل الحركة يقف المشهد مكتملاً، ولا يتحرك إلا التلاشي الأخير.
    final double t = _reduceMotion ? 0.93 : rawT;
    final double fadeOut = 1 - _ease(rawT, 0.93, 1);

    final double starProgress =
        full ? _ease(t, 0.02, 0.3) : _ease(t, 0.02, 0.42);
    final double nameReveal = full ? _ease(t, 0.7, 0.86) : _ease(t, 0.36, 0.68);
    final double sloganIn = full ? _ease(t, 0.84, 0.92) : _ease(t, 0.62, 0.84);

    final double starSize = (screen.width * 0.42).clamp(118.0, 190.0);
    final double nameSize = (screen.width * 0.14).clamp(38.0, 80.0);

    return Opacity(
      opacity: fadeOut,
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: (screen.width * 0.06).clamp(16.0, 36.0),
            vertical: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              HamishStar(
                progress: starProgress,
                size: starSize,
                showLightDot: starProgress < 1,
              ),
              SizedBox(
                height: 58,
                child: full ? _contentsWords(t) : const SizedBox.shrink(),
              ),
              _appName(nameReveal, nameSize),
              const SizedBox(height: 6),
              Opacity(
                opacity: sloganIn,
                child: Transform.translate(
                  offset: Offset(0, 10 * (1 - sloganIn)),
                  child: Text(
                    'كل ما يعينك في كتاب الله في هامش واحد',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: (screen.width * 0.052).clamp(17.0, 23.0),
                      height: 1.7,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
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

  /// كلمات المحتويات تتتابع بطريقة الكلمة الباقية: كلمة واحدة باقية على
  /// الشاشة في كل لحظة، تدخل بهدوء وتبقى ثم تفسح للتي بعدها.
  Widget _contentsWords(double t) {
    const double start = 0.32;
    const double slot = 0.063;
    return Stack(
      alignment: Alignment.center,
      children: <Widget>[
        for (int i = 0; i < _contents.length; i++)
          _contentWord(_contents[i], t, start + i * slot, slot),
      ],
    );
  }

  Widget _contentWord(String word, double t, double begin, double slot) {
    final double local = _segment(t, begin, begin + slot);
    if (local <= 0 || local >= 1) {
      return const SizedBox.shrink();
    }
    final double opacity = local < 0.3
        ? Curves.easeOut.transform(local / 0.3)
        : local > 0.78
            ? 1 - Curves.easeIn.transform((local - 0.78) / 0.22)
            : 1;
    final double rise = local < 0.3
        ? 14 * (1 - local / 0.3)
        : local > 0.78
            ? -10 * ((local - 0.78) / 0.22)
            : 0;
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, rise),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            word,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 30,
              height: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
        ),
      ),
    );
  }

  /// اسم التطبيق بالرقعة ينكشف بانسياب من جهة البداية كأنه يُكتب.
  Widget _appName(double reveal, double fontSize) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ClipRect(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: math.max(reveal, 0.001),
          child: Opacity(
            opacity: reveal <= 0 ? 0 : 1,
            // الحشوة داخل ClipRect حتى يبقى الاسم كاملاً بحوافه
            // ونقاطه وذيوله بعد اكتمال الانكشاف، لا ملاصقاً للقصّ.
            child: Padding(
              padding: AppFonts.ruqaaNamePadding(fontSize),
              child: Text(
                'هامش المصحف',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: AppFonts.ruqaaNameStyle(fontSize: fontSize),
                strutStyle: AppFonts.ruqaaNameStrut(fontSize),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// نقاط ورقية خفيفة كخلفية النموذج المعتمد.
class _PaperDotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint dot = Paint()..color = AppColors.gold.withValues(alpha: 0.16);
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
