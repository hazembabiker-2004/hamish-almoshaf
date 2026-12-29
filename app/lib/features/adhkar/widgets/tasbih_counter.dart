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

/// سبحة ثلاثية الأبعاد متفاعلة مع المستخدم والجهاز: ٣٣ خرزة
/// مجسّمة على خيط منحنى وشاهد ذهبي وشرابة، تدور بالنقر وبالسحب
/// بأي اتجاه وبقذف الإصبع فتكمل بقصورها وتعدّ ما تتجاوزه ثم
/// تستقر بنابض ناعم على الخرزة التالية، وتتمايل شرابتها وإضاءتها
/// وظلها مع ميلان الهاتف، مع اهتزاز لكل عدّة وأقوى عند الإتمام.
/// وضعيتها كاملة بيد المستخدم: خمس وضعيات تتموّج بينها، وأشكال
/// خرز وألوان واتجاه دوران واهتزاز وميلان، وكلها تُحفظ وتعود
/// كما تركها. أهداف العدّ ٣٣/١٠٠/حر كما هي.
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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const String _font = 'IBMPlexSansArabic';
  static const Color _muted = Color(0xFF5C4B36);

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
  bool _tiltEnabled = true;
  bool _tiltAvailable = true;
  bool _locked = false;
  bool _stageFocused = false;
  bool _styleTouched = false;
  bool _styleOpen = false;
  bool _reduceMotion = false;

  /// محرك الحركة: نبضة واحدة تدمج نابض الاستقرار وقصور القذف
  /// وتمايل الشرابة وتموّج الوضعية وميلان الجهاز بخطوات صغيرة
  /// ثابتة، فتبقى الحركة سلسة جداً مهما تفاوتت إطارات الجهاز،
  /// وتقف النبضة تماماً عند السكون فلا تستهلك شيئاً.
  late final Ticker _ticker;
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  double _offset = 0;
  double _targetOffset = 0;
  double _velocity = 0;
  double _sway = 0;
  bool _flinging = false;
  bool _dragging = false;
  Duration? _lastTick;
  TasbihTilt _tilt = TasbihTilt.zero;
  TasbihTilt _tiltTarget = TasbihTilt.zero;
  StreamSubscription<TasbihTilt>? _tiltSubscription;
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
    WidgetsBinding.instance.addObserver(this);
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
      _tilt = TasbihTilt.zero;
      _tiltTarget = TasbihTilt.zero;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_tiltSubscription?.cancel());
      _tiltSubscription = null;
      _tiltTarget = TasbihTilt.zero;
      _ensureTicker();
    } else if (state == AppLifecycleState.resumed) {
      _subscribeTilt();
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
        _tiltEnabled = prefs.getBool('${_prefsPrefix}tilt') ?? true;
      });
    } on Object {
      // غياب التخزين لا يعطّل السبحة: تعمل بالوضعية المعتمدة.
    }
    if (mounted) {
      _subscribeTilt();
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

  /// يشترك في ميلان الجهاز إن فعّله المستخدم ولم يقلّل الحركة؛
  /// غياب الحساس أو معالجه الأصلي يصل خطأ فيُعلن بصدق وتقف
  /// المحاولة، وتبقى السبحة كاملة باللمس والسحب والقذف.
  void _subscribeTilt() {
    if (!_tiltEnabled || _reduceMotion || _tiltSubscription != null) {
      return;
    }
    _tiltSubscription = TasbihTiltChannel.stream().listen(
      (tilt) {
        _tiltTarget = tilt;
        _ensureTicker();
      },
      onError: (Object _) {
        unawaited(_tiltSubscription?.cancel());
        _tiltSubscription = null;
        _tiltTarget = TasbihTilt.zero;
        if (mounted && _tiltAvailable) {
          setState(() => _tiltAvailable = false);
        }
        _ensureTicker();
      },
    );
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
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    unawaited(_tiltSubscription?.cancel());
    WidgetsBinding.instance.removeObserver(this);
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
        (_tilt.x - _tiltTarget.x).abs() < 0.001 &&
        (_tilt.y - _tiltTarget.y).abs() < 0.001 &&
        _sway.abs() < 0.001;
    if (settled) {
      _offset = _targetOffset;
      _velocity = 0;
      _sway = 0;
      _tilt = _tiltTarget;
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
    _tilt = _tilt.lerpTo(_tiltTarget, 1 - math.exp(-8 * dt));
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

  void _setTiltEnabled(bool enabled) {
    setState(() {
      _tiltEnabled = enabled;
      if (enabled) {
        _tiltAvailable = true;
      }
    });
    _saveStyle('tilt', enabled);
    if (enabled) {
      _subscribeTilt();
    } else {
      unawaited(_tiltSubscription?.cancel());
      _tiltSubscription = null;
      _tiltTarget = TasbihTilt.zero;
      _ensureTicker();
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
          Semantics(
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
          const SizedBox(height: 8),
          Text(
            widget.dhikrText,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 25,
              height: 1.8,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          _buildStage(target),
          const SizedBox(height: 2),
          const Text(
            'المس السبحة للعدّ، أو اسحبها بأي اتجاه واقذفها فتدور '
            'بسلاسة، وميّل هاتفك فتتمايل معك',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: _font,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.6,
              color: _muted,
            ),
          ),
          const SizedBox(height: 12),
          _buildProgress(target),
          const SizedBox(height: 10),
          _buildGoals(),
          const SizedBox(height: 10),
          _buildSwatches(),
          const SizedBox(height: 6),
          _buildStylePanel(),
          const SizedBox(height: 8),
          _buildCountButton(),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton(
                onPressed: _finishNow,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 56),
                  foregroundColor: AppColors.mosqueDark,
                  side: BorderSide(color: AppColors.mosque, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: _font,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: Text(
                  widget.onCompleted != null
                      ? 'إتمام والانتقال إلى الذكر التالي'
                      : 'إتمام الذكر',
                ),
              ),
              OutlinedButton(
                onPressed: _count == 0 ? null : _confirmReset,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(120, 56),
                  foregroundColor: AppColors.clay,
                  side: BorderSide(color: AppColors.clay, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: _font,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child:
                    Text(_count == 0 ? 'العدّاد عند الصفر' : 'تصفير العدّاد'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStage(int? target) {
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
                    child: ValueListenableBuilder<int>(
                      valueListenable: _repaint,
                      builder: (context, frame, child) => CustomPaint(
                        painter: TasbihPainter(
                          offset: _offset,
                          beadColor: _beadColor,
                          sway: _reduceMotion ? 0 : _sway,
                          completed: _completed,
                          posture: _posture,
                          previousPosture: _previousPosture,
                          postureBlend: _postureBlend,
                          beadShape: _beadShape,
                          tilt: _reduceMotion ? TasbihTilt.zero : _tilt,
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
                      TasbihPosture.hanging ||
                      TasbihPosture.tilted =>
                        const Alignment(0, -0.163),
                    },
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ar(_count),
                            style: TextStyle(
                              fontFamily: _font,
                              fontSize: 64,
                              fontWeight: FontWeight.w800,
                              height: 1,
                              color: AppColors.mosqueDark,
                              shadows: const [
                                Shadow(
                                  offset: const Offset(0, 2),
                                  color: const Color(0xE6FFFDF4),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _completed
                                ? 'أتممت الذكر — تقبل الله'
                                : target == null
                                    ? 'سبحة حرة — بلا حد'
                                    : 'من ${_ar(target)}',
                            style: TextStyle(
                              fontFamily: _font,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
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
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: math.min(_count / target, 1),
            minHeight: 8,
            color: AppColors.gold,
            backgroundColor: AppColors.mist,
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
        Text(
          'هدف العدّ',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            if (showDhikrGoal)
              _GoalChip(
                label: 'هدف الذكر (${_ar(widget.initialTarget)})',
                selected: _goalMode == _GoalMode.dhikr,
                onTap: () => unawaited(_setGoal(_GoalMode.dhikr)),
              ),
            _GoalChip(
              label: 'الهدف ٣٣',
              selected: _goalMode == _GoalMode.thirtyThree ||
                  (_goalMode == _GoalMode.dhikr && widget.initialTarget == 33),
              onTap: () => unawaited(_setGoal(_GoalMode.thirtyThree)),
            ),
            _GoalChip(
              label: 'الهدف ١٠٠',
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
        Text(
          'مظهر السبحة ولون خرزها',
          style: TextStyle(
            fontFamily: _font,
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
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

  /// وضعية السبحة الكاملة: خمس وضعيات تتموّج بينها وتُحفظ.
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

  /// اتجاه الدوران عند النقر، ومفتاحا الاهتزاز وميلان الجهاز،
  /// وكلها تُحفظ. غياب حساس الميلان يُقال بصدق ولا يعطّل شيئاً.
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
        _ToggleRow(
          label: 'التفاعل مع ميلان الجهاز',
          value: _tiltEnabled,
          onChanged: _setTiltEnabled,
        ),
        if (_tiltEnabled && !_tiltAvailable)
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text(
              'حساس ميلان الجهاز غير متاح هنا، والسبحة تعمل كاملة '
              'باللمس والسحب والقذف',
              style: TextStyle(
                fontFamily: _font,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                height: 1.6,
                color: _muted,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCountButton() {
    if (_completed && widget.onCompleted == null) {
      return FilledButton(
        onPressed: _restart,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(60),
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.mosqueDark,
          textStyle: const TextStyle(
            fontFamily: _font,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: const Text('أتممت الذكر — ابدأ العدّ من جديد'),
      );
    }
    return FilledButton(
      onPressed: _locked ? null : () => _addCount(1),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(60),
        backgroundColor: AppColors.mosque,
        foregroundColor: AppColors.paperWarm,
        textStyle: const TextStyle(
          fontFamily: _font,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      child: Text(_locked ? 'أتممت الذكر — تقبل الله' : 'عدّ مرة واحدة'),
    );
  }
}

/// أرقام عربية مشرقية كما في التصميم المعتمد وبقية التطبيق.
String _ar(int value) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return value.toString().split('').map((c) => digits[int.parse(c)]).join();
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
