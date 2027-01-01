import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_painter.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_style.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// أوضاع هدف العدّ: هدف الذكر نفسه، أو ٣٣، أو ١٠٠، أو حر بلا حد.
enum _GoalMode { dhikr, thirtyThree, hundred, free }

/// سبحة ثلاثية الأبعاد ثابتة في مكانها لا تتبع ميلان الجهاز:
/// ٣٣ خرزة مجسّمة على خيط منحنى وشاهد ذهبي وشرابة، تدور بالنقر
/// وبالسحب بأي اتجاه وبقذف الإصبع فتكمل بقصورها وتعدّ ما
/// تتجاوزه ثم تستقر بنابض ناعم على الخرزة التالية، وتتمايل
/// شرابتها مع سرعة دورانها، مع اهتزاز لكل عدّة وأقوى عند
/// الإتمام. وضعيتها كاملة بيد المستخدم: ثماني وضعيات تتموّج
/// بينها، وأشكال خرز وألوان واتجاه دوران واهتزاز، وكلها تُحفظ
/// وتعود كما تركها. نص الذكر فوقها في منطقة ثابتة الارتفاع
/// يتمرر داخلها فلا يحركها طوله أبداً. أهداف العدّ ٣٣/١٠٠/حر
/// كما هي.
///
/// كل فعل له زر كبير مكتوب بجانب الإيماءات، فلا تعتمد السبحة على
/// إيماءة خفية وحدها. عند بلوغ الهدف يُقفل العدّ لحظة ثم يُستدعى
/// [onCompleted] للانتقال التلقائي إلى الذكر التالي؛ وإن غاب الاستدعاء
/// بقيت حالة الإتمام ظاهرة حتى يبدأ المستخدم من جديد بزر مكتوب.
class TasbihCounter extends StatefulWidget {
  const TasbihCounter({
    super.key,
    required this.dhikrText,
    required this.initialTarget,
    this.initialCount = 0,
    this.onCompleted,
    this.onCountChanged,
  });

  /// نص الذكر الجاري عدّه.
  final String dhikrText;

  /// هدف الذكر الأصلي كما في مصدره، ويظهر زر «هدف الذكر» إن لم يكن
  /// ٣٣ أو ١٠٠. صفر أو أقل يعني سبحة حرة من البداية.
  final int initialTarget;

  /// عدد يبدأ منه العدّاد، لاستئناف عدّ محفوظ أو للمعاينة.
  final int initialCount;

  /// يُستدعى بعد إتمام الهدف بمهلة قصيرة، أو فوراً عند ضغط زر
  /// «إتمام والانتقال إلى الذكر التالي»، لتنقل الشاشة إلى الذكر التالي.
  final VoidCallback? onCompleted;

  /// يُستدعى مع كل تغير في العدد، لحفظه أو مزامنته خارج الودجت.
  final ValueChanged<int>? onCountChanged;

  @override
  State<TasbihCounter> createState() => _TasbihCounterState();
}

class _TasbihCounterState extends State<TasbihCounter>
    with SingleTickerProviderStateMixin {
  static const String _font = 'IBMPlexSansArabic';
  static Color get _muted => AppColors.goldDark;

  late int _count = widget.initialCount;
  late _GoalMode _goalMode =
      widget.initialTarget > 0 ? _GoalMode.dhikr : _GoalMode.free;
  TasbihBeadColor _beadColor = TasbihBeadColor.green;
  TasbihPosture _posture = TasbihPosture.hanging;
  TasbihPosture? _previousPosture;
  double _postureBlend = 1;
  TasbihBeadShape _beadShape = TasbihBeadShape.round;
  TasbihDirection _direction = TasbihDirection.right;
  bool _haptics = true;
  bool _locked = false;
  bool _stageFocused = false;
  bool _styleTouched = false;
  bool _styleOpen = false;
  bool _reduceMotion = false;

  /// محرك الحركة: نبضة واحدة تدمج نابض الاستقرار وقصور القذف
  /// وتمايل الشرابة وتموّج الوضعية بخطوات صغيرة ثابتة، فتبقى
  /// الحركة سلسة جداً مهما تفاوتت إطارات الجهاز، وتقف النبضة
  /// تماماً عند السكون فلا تستهلك شيئاً.
  late final Ticker _ticker;
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  double _offset = 0;
  double _targetOffset = 0;
  double _velocity = 0;
  double _sway = 0;
  bool _flinging = false;
  bool _dragging = false;
  Duration? _lastTick;
  DateTime _lastBeadHaptic = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _advanceTimer;
  final FocusNode _stageFocus = FocusNode(debugLabel: 'tasbihStage');

  Offset _dragStart = Offset.zero;
  double _dragStartOffset = 0;
  int _dragSteps = 0;
  double _dragUnit = 1;
  double _flingStartOffset = 0;
  int _flingSteps = 0;
  final GlobalKey _stageKey = GlobalKey();

  static const String _prefsPrefix = 'tasbih.style.';

  int? get _target => switch (_goalMode) {
        _GoalMode.dhikr => widget.initialTarget,
        _GoalMode.thirtyThree => 33,
        _GoalMode.hundred => 100,
        _GoalMode.free => null,
      };

  bool get _completed => _locked;

  @override
  void initState() {
    super.initState();
    _targetOffset = widget.initialCount * TasbihPainter.stepAngle;
    _offset = _targetOffset;
    _ticker = createTicker(_onTick);
    unawaited(_loadStyle());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _ticker.stop();
      _offset = _targetOffset;
      _velocity = 0;
      _flinging = false;
      _sway = 0;
      _postureBlend = 1;
      _previousPosture = null;
    }
  }

  /// يحمّل وضعية السبحة وشكلها واتجاهها وخياراتها المحفوظة،
  /// فتعود كما تركها المستخدم، ولا يطغى على تغيير لمسه قبل
  /// اكتمال التحميل.
  Future<void> _loadStyle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _styleTouched) {
        return;
      }
      T? saved<T extends Enum>(String key, List<T> values) {
        final name = prefs.getString('$_prefsPrefix$key');
        for (final value in values) {
          if (value.name == name) {
            return value;
          }
        }
        return null;
      }

      setState(() {
        _posture =
            saved('posture', TasbihPosture.values) ?? TasbihPosture.hanging;
        _beadShape =
            saved('beadShape', TasbihBeadShape.values) ?? TasbihBeadShape.round;
        _beadColor =
            saved('beadColor', TasbihBeadColor.values) ?? TasbihBeadColor.green;
        _direction =
            saved('direction', TasbihDirection.values) ?? TasbihDirection.right;
        _haptics = prefs.getBool('${_prefsPrefix}haptics') ?? true;
      });
    } on Object {
      // غياب التخزين لا يعطّل السبحة: تعمل بالوضعية المعتمدة.
    }
  }

  void _saveStyle(String key, Object value) {
    _styleTouched = true;
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (value is bool) {
          await prefs.setBool('$_prefsPrefix$key', value);
        } else {
          await prefs.setString('$_prefsPrefix$key', value.toString());
        }
      } on Object {
        // الحفظ تحسين لا شرط: فشله لا يوقف العدّ ولا الحركة.
      }
    }());
  }

  @override
  void didUpdateWidget(TasbihCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dhikrText != widget.dhikrText ||
        oldWidget.initialTarget != widget.initialTarget) {
      _advanceTimer?.cancel();
      _count = widget.initialCount;
      _goalMode = widget.initialTarget > 0 ? _GoalMode.dhikr : _GoalMode.free;
      _locked = false;
      _targetOffset = widget.initialCount * TasbihPainter.stepAngle;
      _offset = _targetOffset;
      _velocity = 0;
      _flinging = false;
      _repaint.value++;
    } else if (widget.initialCount != oldWidget.initialCount &&
        widget.initialCount != _count &&
        !_locked) {
      // عدّ تغيّر خارج السبحة (عدّاد ذكر في لوح مجموعته):
      // تعتمده السبحة في مكانها فلا يتناقض العدّان أبداً.
      _count = widget.initialCount;
      _targetOffset = _count * TasbihPainter.stepAngle;
      if (_reduceMotion) {
        _offset = _targetOffset;
        _velocity = 0;
      }
      _ensureTicker();
      _repaint.value++;
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _ticker.dispose();
    _repaint.dispose();
    _stageFocus.dispose();
    super.dispose();
  }

  void _ensureTicker() {
    if (!_reduceMotion && !_ticker.isActive) {
      _lastTick = null;
      unawaited(_ticker.start());
    }
  }

  /// نبضة محرك الحركة: خطوات فرعية لا تتجاوز ١/٢٤٠ ثانية
  /// حتى يثبت النابض والقصور على أي معدل إطارات.
  void _onTick(Duration elapsed) {
    final last = _lastTick;
    _lastTick = elapsed;
    if (last == null) {
      return;
    }
    var dt = (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond;
    if (dt <= 0) {
      return;
    }
    dt = math.min(dt, 0.05);
    var remaining = dt;
    while (remaining > 0) {
      final step = math.min(remaining, 1 / 240);
      _integrate(step);
      remaining -= step;
    }
    _repaint.value++;
    final settled = !_dragging &&
        !_flinging &&
        (_targetOffset - _offset).abs() < 0.0005 &&
        _velocity.abs() < 0.01 &&
        _postureBlend >= 1 &&
        _sway.abs() < 0.001;
    if (settled) {
      _offset = _targetOffset;
      _velocity = 0;
      _sway = 0;
      _ticker.stop();
      _lastTick = null;
      _repaint.value++;
    }
  }

  void _integrate(double dt) {
    if (_flinging) {
      _offset += _velocity * dt;
      _targetOffset = _offset;
      // احتكاك أسي: قذفة قوية تدور خرزات عدة ثم تهدأ بسلاسة.
      _velocity *= math.exp(-2.3 * dt);
      _flingSteps = _countCrossed(_flingStartOffset, _flingSteps);
      if (_locked) {
        _flinging = false;
        _velocity = 0;
        _snapTarget();
      } else if (_velocity.abs() < 0.85) {
        _flinging = false;
        _snapTarget();
      }
    } else if (!_dragging) {
      // نابض شبه حرج التخميد: يصل بسرعة ويستقر بلا اهتزاز زائد،
      // ودفعة النقر الابتدائية تعطيه انطلاقة الخرزة الحقيقية.
      final acceleration = 175 * (_targetOffset - _offset) - 24.5 * _velocity;
      _velocity += acceleration * dt;
      _offset += _velocity * dt;
    }
    final swayTarget = (-_velocity * 0.045).clamp(-0.35, 0.35);
    _sway += (swayTarget - _sway) * (1 - math.exp(-10 * dt));
    if (_postureBlend < 1) {
      _postureBlend = math.min(
          1,
          _postureBlend +
              (1 - _postureBlend) * (1 - math.exp(-6.5 * dt)) +
              dt * 0.35);
      if (_postureBlend >= 0.999) {
        _postureBlend = 1;
        _previousPosture = null;
      }
    }
  }

  /// يستقر الهدف على أقرب خرزة كاملة بعد سحب أو قذف، فتقف
  /// الخرزة التالية داخل حلقتها الذهبية تماماً.
  void _snapTarget() {
    _targetOffset =
        (_offset / TasbihPainter.stepAngle).round() * TasbihPainter.stepAngle;
  }

  /// يعدّ الخرز المتجاوز منذ بدء سحب أو قذف، في أي اتجاه،
  /// ويعيد مجموع المتجاوز حتى الآن.
  int _countCrossed(double startOffset, int already) {
    if (_locked) {
      return already;
    }
    final steps =
        ((_offset - startOffset).abs() / TasbihPainter.stepAngle).round();
    if (steps > already) {
      _addCount(steps - already, motionHandled: true);
      return steps;
    }
    return already;
  }

  void _haptic(Future<void> Function() feedback) {
    if (_haptics) {
      unawaited(feedback());
    }
  }

  /// نبضة الخرزة الواحدة، ممهّلة قليلاً حتى لا تتحول القذفة
  /// السريعة إلى طنين متصل.
  void _beadHaptic() {
    final now = DateTime.now();
    if (now.difference(_lastBeadHaptic).inMilliseconds < 45) {
      return;
    }
    _lastBeadHaptic = now;
    _haptic(HapticFeedback.selectionClick);
  }

  /// يدير السبحة [steps] خرزة في اتجاه المستخدم المختار مع
  /// دفعة انطلاق؛ وعند تقليل الحركة تقفز ثابتة بلا دوران.
  void _spinBy(int steps) {
    _flinging = false;
    _targetOffset += _direction.sign * TasbihPainter.stepAngle * steps;
    if (_reduceMotion) {
      _ticker.stop();
      _offset = _targetOffset;
      _velocity = 0;
      _repaint.value++;
      return;
    }
    _velocity += _direction.sign * 1.7;
    _ensureTicker();
  }

  void _addCount(int n, {bool motionHandled = false}) {
    if (_locked || n <= 0) {
      return;
    }
    _beadHaptic();
    if (!motionHandled) {
      _spinBy(n);
    }
    var next = _count + n;
    final target = _target;
    var completedNow = false;
    if (target != null && next >= target) {
      next = target;
      completedNow = true;
    }
    setState(() {
      _count = next;
      _locked = completedNow;
    });
    widget.onCountChanged?.call(_count);
    if (completedNow) {
      _haptic(HapticFeedback.heavyImpact);
      _advanceTimer?.cancel();
      if (widget.onCompleted != null) {
        _advanceTimer = Timer(const Duration(milliseconds: 600), () {
          if (!mounted) {
            return;
          }
          _haptic(HapticFeedback.mediumImpact);
          widget.onCompleted?.call();
          if (mounted) {
            setState(() {
              _count = 0;
              _locked = false;
            });
            widget.onCountChanged?.call(0);
          }
        });
      }
    }
  }

  Future<void> _setGoal(_GoalMode mode) async {
    if (mode == _goalMode) {
      return;
    }
    // هدف جديد بنفس رقم الهدف الجاري (كهدف ذكر ٣٣ وزر
    // الهدف ٣٣) تبديل اسم لا تبديل عدّ، فلا تصفير ولا سؤال.
    final int? nextTarget = switch (mode) {
      _GoalMode.dhikr => widget.initialTarget,
      _GoalMode.thirtyThree => 33,
      _GoalMode.hundred => 100,
      _GoalMode.free => null,
    };
    if (nextTarget != null && nextTarget == _target) {
      setState(() => _goalMode = mode);
      return;
    }
    if (_count > 0) {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.paper,
          title: Text(
            'تغيير هدف العدّ؟',
            style: TextStyle(
              fontFamily: _font,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          content: Text(
            'عددك الآن ${_ar(_count)}، وتغيير الهدف يبدأ العدّ '
            'من صفر. هل أنت متأكد؟',
            style: TextStyle(
              fontFamily: _font,
              fontSize: 16,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              style: TextButton.styleFrom(
                minimumSize: const Size(96, 56),
                foregroundColor: AppColors.mosque,
                textStyle: const TextStyle(
                  fontFamily: _font,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('إبقاء هدفي وعددي'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size(96, 56),
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: _font,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('نعم، غيّر الهدف'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) {
        return;
      }
    }
    _advanceTimer?.cancel();
    _haptic(HapticFeedback.lightImpact);
    setState(() {
      _goalMode = mode;
      _count = 0;
      _locked = false;
    });
    widget.onCountChanged?.call(0);
  }

  void _setBeadColor(TasbihBeadColor color) {
    if (color == _beadColor) {
      return;
    }
    _haptic(HapticFeedback.lightImpact);
    setState(() => _beadColor = color);
    _saveStyle('beadColor', color.name);
  }

  /// تغيير الوضعية تموّج كامل: الهندسة الحالية تصير نقطة
  /// البدء والحلقة والشاهد والشرابة تنساب إلى الوضعية الجديدة.
  void _setPosture(TasbihPosture posture) {
    if (posture == _posture && _postureBlend >= 1) {
      return;
    }
    _haptic(HapticFeedback.lightImpact);
    setState(() {
      _previousPosture = _reduceMotion ? null : _posture;
      _posture = posture;
      _postureBlend = _reduceMotion ? 1 : 0;
    });
    _saveStyle('posture', posture.name);
    _ensureTicker();
    _repaint.value++;
  }

  void _setBeadShape(TasbihBeadShape shape) {
    if (shape == _beadShape) {
      return;
    }
    _haptic(HapticFeedback.lightImpact);
    setState(() => _beadShape = shape);
    _saveStyle('beadShape', shape.name);
    _repaint.value++;
  }

  void _setDirection(TasbihDirection direction) {
    if (direction == _direction) {
      return;
    }
    _haptic(HapticFeedback.lightImpact);
    setState(() => _direction = direction);
    _saveStyle('direction', direction.name);
  }

  void _setHaptics(bool enabled) {
    setState(() => _haptics = enabled);
    _saveStyle('haptics', enabled);
    if (enabled) {
      unawaited(HapticFeedback.lightImpact());
    }
  }

  /// زر الإتمام المكتوب: انتقال فوري للتالي إن وُجد، وإلا بدء جديد.
  void _finishNow() {
    _advanceTimer?.cancel();
    _haptic(HapticFeedback.mediumImpact);
    widget.onCompleted?.call();
    if (mounted) {
      setState(() {
        _count = 0;
        _locked = false;
      });
      widget.onCountChanged?.call(0);
    }
  }

  void _restart() {
    setState(() {
      _count = 0;
      _locked = false;
    });
    widget.onCountChanged?.call(0);
  }

  Future<void> _confirmReset() async {
    if (_count == 0) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.paper,
        title: Text(
          'تصفير العدّاد؟',
          style: TextStyle(
            fontFamily: _font,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Text(
          'عددك الآن ${_ar(_count)}، وسيعود إلى صفر. هل أنت متأكد؟',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 16,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(96, 56),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: _font,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('إبقاء العدد'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 56),
              backgroundColor: AppColors.clay,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: _font,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('نعم، صفّر'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _advanceTimer?.cancel();
      _restart();
    }
  }

  /// لمس السبحة يمسكها فوراً: يقف قصورها ونابضها تحت إصبع
  /// المستخدم، وتُحفظ نقطة اللمس حتى لا تضيع أول حركة سحب.
  void _onPanDown(DragDownDetails details) {
    _flinging = false;
    _velocity = 0;
    _targetOffset = _offset;
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    _dragUnit = (box?.size.width ?? 340) / 340;
    _dragStart = details.globalPosition;
    _dragStartOffset = _offset;
    _dragSteps = 0;
  }

  void _onPanStart(DragStartDetails details) {
    _dragging = true;
    _applyDrag(details.globalPosition);
    _ensureTicker();
  }

  /// السحب بأي اتجاه يدير السبحة بإصبع المستخدم لحظة بلحظة:
  /// يميناً أو أعلى يدفع الخرز قدماً، ويساراً أو أسفل يعيده،
  /// وكل خرزة تتجاوز موضعها تُعدّ بنبضتها.
  void _onPanUpdate(DragUpdateDetails details) {
    _applyDrag(details.globalPosition);
  }

  void _applyDrag(Offset globalPosition) {
    if (_locked) {
      return;
    }
    final delta = globalPosition - _dragStart;
    final angle = (delta.dx - delta.dy) / (85 * _dragUnit);
    final previous = _offset;
    _offset = _dragStartOffset + angle;
    _targetOffset = _offset;
    // سرعة لحظية تقريبية لتمايل الشرابة أثناء السحب نفسه.
    _velocity = ((_offset - previous) / 0.016).clamp(-18, 18);
    _dragSteps = _countCrossed(_dragStartOffset, _dragSteps);
    _repaint.value++;
  }

  /// إفلات الإصبع بسرعة يقذف السبحة فتكمل بقصورها وتعدّ ما
  /// تتجاوزه، وإفلاته ببطء يستقر بها نابضاً على أقرب خرزة.
  void _onPanEnd(DragEndDetails details) {
    _dragging = false;
    if (_locked || _reduceMotion) {
      _snapTarget();
      _offset = _targetOffset;
      _velocity = 0;
      _repaint.value++;
      return;
    }
    final pixels = details.velocity.pixelsPerSecond;
    final angular =
        ((pixels.dx - pixels.dy) / (85 * _dragUnit)).clamp(-16.0, 16.0);
    if (angular.abs() > 1.1) {
      _velocity = angular;
      _flinging = true;
      _flingStartOffset = _offset;
      _flingSteps = 0;
    } else {
      _velocity = angular;
      _snapTarget();
    }
    _ensureTicker();
  }

  void _onPanCancel() {
    _dragging = false;
    _velocity = 0;
    _snapTarget();
    if (_reduceMotion) {
      _offset = _targetOffset;
      _repaint.value++;
    } else {
      _ensureTicker();
    }
  }

  KeyEventResult _onStageKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.space)) {
      _addCount(1);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    return MarginFrame(
      marginLabel: 'السبحة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'السبحة',
                    style: TextStyle(
                      fontFamily: _font,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: _GoalSummary(target: target, count: _count),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildDhikrText(context),
          const SizedBox(height: 14),
          _buildStage(target),
          const SizedBox(height: 8),
          Text(
            'المس السبحة للعدّ، أو اسحبها واقذفها فتدور بسلاسة',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.6,
              color: _muted,
            ),
          ),
          const SizedBox(height: 14),
          _buildProgress(target),
          const SizedBox(height: 16),
          _buildActions(),
          const SizedBox(height: 22),
          _buildGoals(),
          const SizedBox(height: 18),
          _buildSwatches(),
          const SizedBox(height: 10),
          _buildStylePanel(),
        ],
      ),
    );
  }

  /// أزرار السبحة الثلاثة بنظام واحد: ارتفاع واحد وأحجام
  /// متناسقة وخط واحد — عدّ مرة ممتلئاً لأنه الفعل الأول،
  /// وإتمام وانتقال وتصفير مفرّغين بجانبه، فلا يبحث
  /// المستخدم عن خطوته التالية.
  Widget _buildActions() {
    if (_completed && widget.onCompleted == null) {
      return FilledButton(
        onPressed: _restart,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(62),
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.mosqueDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: const Text('أتممت الذكر — ابدأ العدّ من جديد'),
      );
    }
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: _ActionButton(
            label: _locked ? 'أتممت الذكر' : 'عدّ مرة',
            icon: Icons.touch_app_outlined,
            filled: true,
            onPressed: _locked ? null : () => _addCount(1),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: _ActionButton(
            label: widget.onCompleted != null ? 'إتمام وانتقال' : 'إتمام',
            icon: Icons.skip_next_rounded,
            filled: false,
            onPressed: _finishNow,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: _ActionButton(
            label: 'تصفير',
            icon: Icons.restart_alt_rounded,
            filled: false,
            danger: true,
            onPressed: _count == 0 ? null : _confirmReset,
          ),
        ),
      ],
    );
  }

  /// نص الذكر كاملاً فوق السبحة في حوضه الخاص: لا يقص
  /// ولا يتمرر داخل صندوق ضيق ولا يزاحم السبحة، فالصفحة
  /// نفسها تتمّرر والسبحة تحته بحجمها الكامل دائماً.
  Widget _buildDhikrText(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.gold.withValues(alpha: 0.55),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'ذكرك الآن',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: _muted,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedSwitcher(
            duration: _reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: Text(
              widget.dhikrText,
              key: ValueKey<String>(widget.dhikrText),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 25,
                height: 1.9,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(int? target) {
    // لون ملتقط لكل بناء: طفل الذوبان الخارج يحتفظ بلونه
    // القديم والداخل بالجديد، فيذوب اللون على الخرز نفسه.
    final TasbihBeadColor beadColor = _beadColor;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: AspectRatio(
          aspectRatio: 360 / 392,
          child: DecoratedBox(
            key: _stageKey,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color:
                    _stageFocused ? AppColors.mosqueDark : Colors.transparent,
                width: 3,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    // معاينة اللون حية على السبحة نفسها: تبديل
                    // لون الخرز يذوب من القديم إلى الجديد على
                    // الخرز ذاته لا على عيّنة منفصلة.
                    child: AnimatedSwitcher(
                      duration: _reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 420),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: ValueListenableBuilder<int>(
                        key: ValueKey<TasbihBeadColor>(beadColor),
                        valueListenable: _repaint,
                        builder: (context, frame, child) => CustomPaint(
                          size: Size.infinite,
                          painter: TasbihPainter(
                            offset: _offset,
                            beadColor: beadColor,
                            sway: _reduceMotion ? 0 : _sway,
                            completed: _completed,
                            posture: _posture,
                            previousPosture: _previousPosture,
                            postureBlend: _postureBlend,
                            beadShape: _beadShape,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedAlign(
                    duration: _reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    alignment: switch (_posture) {
                      TasbihPosture.wide => const Alignment(0, -0.26),
                      TasbihPosture.suspended => const Alignment(0, 0.08),
                      TasbihPosture.round => const Alignment(0, -0.19),
                      // قلبية: العدّاد في قلب القلب فوق وسطه بقليل،
                      // ولانهائية: في تقاطع حلقتيها، وشاهد جانبي:
                      // في وسط حلقتها كالمتدلّية.
                      TasbihPosture.heart => const Alignment(0, -0.02),
                      TasbihPosture.infinity => const Alignment(0, -0.34),
                      TasbihPosture.hanging ||
                      TasbihPosture.tilted ||
                      TasbihPosture.sideShahid =>
                        const Alignment(0, -0.163),
                    },
                    child: ExcludeSemantics(
                      // عدّاد كبير واضح في وسط السبحة على قرص
                      // ورقي شفاف يفصله عن الخرز، ويصغر بخط
                      // متناسب عند الأعداد الكبيرة فلا يقص أبداً،
                      // وهدفه كامل تحته وبقيّته بجانبه.
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paper.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.gold.withValues(alpha: 0.65),
                            width: 1.2,
                          ),
                        ),
                        // العدد وهدفه يلتفان داخل حد واحد ثم
                        // يصغر القرص كله متناسباً إن ضاقت
                        // السبحة أو كبر خط النظام، فلا يفيض
                        // سفلياً ولا يقص حرف منه.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 170),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _ar(_count),
                                    style: TextStyle(
                                      fontFamily: _font,
                                      fontSize: 72,
                                      fontWeight: FontWeight.w800,
                                      height: 1,
                                      color: AppColors.mosqueDark,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 170),
                                child: Text(
                                  _completed
                                      ? 'أتممت الذكر — تقبل الله'
                                      : target == null
                                          ? 'سبحة حرة — بلا حد'
                                          : 'من ${_ar(target)} · '
                                              'بقي ${_ar(target - _count)}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: _font,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.goldDark,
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
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: 'سبحة ${_posture.label} — المس للعدّ أو اسحب '
                        'بأي اتجاه واقذفها لتدويرها. العدد الآن ${_ar(_count)}'
                        '${target != null ? ' من ${_ar(target)}' : ''}',
                    onTap: _locked ? null : () => _addCount(1),
                    child: Focus(
                      focusNode: _stageFocus,
                      onKeyEvent: _onStageKey,
                      onFocusChange: (focused) =>
                          setState(() => _stageFocused = focused),
                      child: ExcludeSemantics(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _addCount(1),
                          onPanDown: _onPanDown,
                          onPanStart: _onPanStart,
                          onPanUpdate: _onPanUpdate,
                          onPanEnd: _onPanEnd,
                          onPanCancel: _onPanCancel,
                          child: const SizedBox.expand(),
                        ),
                      ),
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

  Widget _buildProgress(int? target) {
    if (target == null) {
      return Text(
        'سبحة حرة — عدّ كما تشاء، بلا حد ولا قفل',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: _font,
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.goldDark,
        ),
      );
    }
    final percent = (_count / target * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0,
            end: math.min(_count / target, 1),
          ),
          duration:
              _reduceMotion ? Duration.zero : const Duration(milliseconds: 480),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 10,
              color: _completed ? AppColors.mosque : AppColors.gold,
              backgroundColor: AppColors.mist,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          liveRegion: _completed,
          child: Text(
            _completed
                ? 'أنجزت ${_ar(_count)} من ${_ar(target)} — أتممت الهدف، '
                    'تقبل الله'
                : 'أنجزت ${_ar(_count)} من ${_ar(target)} '
                    '(${_ar(percent)}٪)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGoals() {
    final showDhikrGoal = widget.initialTarget > 0 &&
        widget.initialTarget != 33 &&
        widget.initialTarget != 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('هدف العدّ — اختره فيظهر كاملاً في وسط السبحة'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (showDhikrGoal)
              _GoalChip(
                label: 'هدف الذكر ${_ar(widget.initialTarget)} مرة',
                selected: _goalMode == _GoalMode.dhikr,
                onTap: () => unawaited(_setGoal(_GoalMode.dhikr)),
              ),
            _GoalChip(
              label: 'الهدف ٣٣ مرة',
              selected: _goalMode == _GoalMode.thirtyThree ||
                  (_goalMode == _GoalMode.dhikr && widget.initialTarget == 33),
              onTap: () => unawaited(_setGoal(_GoalMode.thirtyThree)),
            ),
            _GoalChip(
              label: 'الهدف ١٠٠ مرة',
              selected: _goalMode == _GoalMode.hundred ||
                  (_goalMode == _GoalMode.dhikr && widget.initialTarget == 100),
              onTap: () => unawaited(_setGoal(_GoalMode.hundred)),
            ),
            _GoalChip(
              label: 'حر بلا حد',
              selected: _goalMode == _GoalMode.free,
              onTap: () => unawaited(_setGoal(_GoalMode.free)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSwatches() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('لون الخرز — تراه على السبحة نفسها فوراً'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final color in TasbihBeadColor.values)
              _BeadSwatch(
                color: color,
                selected: color == _beadColor,
                onTap: () => _setBeadColor(color),
              ),
          ],
        ),
      ],
    );
  }

  /// لوح وضعية السبحة وشكلها واتجاهها وخياراتها، مطوي حتى
  /// يفتحه المستخدم فينساب بسلاسة، فتبقى السبحة وعدّها في
  /// الواجهة والتحكم الكامل بضغطة واحدة مكتوبة.
  Widget _buildStylePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _styleOpen,
          label: 'وضعية السبحة وشكلها واتجاهها',
          onTap: () => setState(() => _styleOpen = !_styleOpen),
          child: ExcludeSemantics(
            child: InkWell(
              onTap: () {
                _haptic(HapticFeedback.lightImpact);
                setState(() => _styleOpen = !_styleOpen);
              },
              borderRadius: BorderRadius.circular(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Row(
                  children: [
                    Expanded(
                        child: _sectionTitle('وضعية السبحة وشكلها واتجاهها')),
                    AnimatedRotation(
                      turns: _styleOpen ? 0.5 : 0,
                      duration: _reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more,
                        color: AppColors.mosqueDark,
                        size: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration:
              _reduceMotion ? Duration.zero : const Duration(milliseconds: 450),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _styleOpen
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    _buildPostures(),
                    const SizedBox(height: 12),
                    _buildBeadShapes(),
                    const SizedBox(height: 12),
                    _buildDirectionAndToggles(),
                    const SizedBox(height: 4),
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontFamily: _font,
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: AppColors.ink,
      ),
    );
  }

  /// وضعية السبحة الكاملة: ثماني وضعيات تتموّج بينها وتُحفظ.
  Widget _buildPostures() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('وضعية السبحة'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final posture in TasbihPosture.values)
              _GoalChip(
                label: posture.label,
                selected: posture == _posture,
                onTap: () => _setPosture(posture),
              ),
          ],
        ),
      ],
    );
  }

  /// شكل الخرزة: كروي وبيضاوي ومضلّع ومسطّح، ويُحفظ.
  Widget _buildBeadShapes() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('شكل الخرز'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final shape in TasbihBeadShape.values)
              _GoalChip(
                label: shape.label,
                selected: shape == _beadShape,
                onTap: () => _setBeadShape(shape),
              ),
          ],
        ),
      ],
    );
  }

  /// اتجاه الدوران عند النقر ومفتاح اهتزاز العدّ، وكلاهما يُحفظ.
  Widget _buildDirectionAndToggles() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('اتجاه الدوران عند النقر'),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final direction in TasbihDirection.values)
              _GoalChip(
                label: direction.label,
                selected: direction == _direction,
                onTap: () => _setDirection(direction),
              ),
          ],
        ),
        const SizedBox(height: 6),
        _ToggleRow(
          label: 'اهتزاز العدّ',
          value: _haptics,
          onChanged: _setHaptics,
        ),
      ],
    );
  }
}

/// أرقام عربية مشرقية كما في التصميم المعتمد وبقية التطبيق.
String _ar(int value) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return value.toString().split('').map((c) => digits[int.parse(c)]).join();
}

/// ملخص هدف العدّ بجانب عنوان السبحة: الهدف كاملاً غير
/// مقصوص من أول نظرة قبل لمس أي شيء.
class _GoalSummary extends StatelessWidget {
  const _GoalSummary({required this.target, required this.count});

  final int? target;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: Text(
        target == null
            ? 'سبحة حرة بلا حد'
            : 'الهدف ${_ar(target!)} مرة · عددك ${_ar(count)}',
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: AppColors.mosqueDark,
        ),
      ),
    );
  }
}

/// زر فعل سبحة بنظام واحد: ارتفاع ٦٢ وخط واحد وأيقونة فوق
/// الاسم عند ضيق العرض أو بجانبه، والاسم لا يقص أبداً.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onPressed,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final bool danger;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final Widget child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 7),
          Text(label),
        ],
      ),
    );
    if (filled) {
      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(62),
          backgroundColor: AppColors.mosque,
          foregroundColor: AppColors.paperWarm,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(62),
        foregroundColor: danger ? AppColors.clay : AppColors.mosqueDark,
        side: BorderSide(
          color: danger ? AppColors.clay : AppColors.mosque,
          width: 1.4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        textStyle: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 16.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      child: child,
    );
  }
}

/// صف مفتاح مكتوب الاسم بارتفاع لمس مريح، فلا يعتمد التبديل
/// على أيقونة أو لون وحده.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: label,
      onTap: () => onChanged(!value),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => onChanged(!value),
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Switch(
                  value: value,
                  onChanged: onChanged,
                  activeThumbColor: AppColors.paperWarm,
                  activeTrackColor: AppColors.mosque,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({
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
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 104),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  Text(
                    '✓',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.paperWarm,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paperWarm : AppColors.ink,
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

/// عيّنة لون خرز مجسّمة باسمها المكتوب تحتها، وحلقة ذهبية عند اختيارها.
class _BeadSwatch extends StatelessWidget {
  const _BeadSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final TasbihBeadColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'خرز ${color.label}${selected ? ' — مختار الآن' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-0.32, -0.4),
                      radius: 1.05,
                      colors: [color.highlight, color.base, color.dark],
                      stops: const [0, 0.58, 1],
                    ),
                    border: Border.all(
                      color: selected ? AppColors.gold : AppColors.mist,
                      width: selected ? 3.5 : 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.ink.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                      if (selected)
                        BoxShadow(
                          color: AppColors.gold.withValues(alpha: 0.45),
                          blurRadius: 0,
                          spreadRadius: 3,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  color.label,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppColors.mosqueDark : AppColors.ink,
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
