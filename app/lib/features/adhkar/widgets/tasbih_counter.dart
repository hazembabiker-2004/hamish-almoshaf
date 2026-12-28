import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_painter.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// أوضاع هدف العدّ: هدف الذكر نفسه، أو ٣٣، أو ١٠٠، أو حر بلا حد.
enum _GoalMode { dhikr, thirtyThree, hundred, free }

/// سبحة ثلاثية الأبعاد بمطابقة التصميم المعتمد وتحسينها: ٣٣ خرزة
/// مجسّمة على خيط منحنى وشاهد ذهبي وشرابة، تدور بالنقر على الخرزة
/// التالية وبالسحب، مع اهتزاز خفيف لكل عدّة واهتزاز أقوى عند الإتمام،
/// وأهداف ٣٣/١٠٠/حر وألوان خرز قابلة للتبديل.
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
  static const Color _muted = Color(0xFF5C4B36);

  late int _count = widget.initialCount;
  late _GoalMode _goalMode =
      widget.initialTarget > 0 ? _GoalMode.dhikr : _GoalMode.free;
  TasbihBeadColor _beadColor = TasbihBeadColor.green;
  bool _locked = false;
  bool _stageFocused = false;

  late final AnimationController _spin;
  late final ValueNotifier<double> _offset;
  double _targetOffset = 0;
  double _spinFrom = 0;
  double _spinTo = 0;
  Timer? _advanceTimer;
  final FocusNode _stageFocus = FocusNode(debugLabel: 'tasbihStage');

  double _dragStartX = 0;
  double _dragStartOffset = 0;
  int _dragSteps = 0;
  double _dragUnit = 1;
  final GlobalKey _stageKey = GlobalKey();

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
    _offset = ValueNotifier<double>(_targetOffset);
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 540),
    )..addListener(_onSpinTick);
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
      _offset.value = _targetOffset;
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _spin.dispose();
    _offset.dispose();
    _stageFocus.dispose();
    super.dispose();
  }

  void _onSpinTick() {
    final t = Curves.easeOutQuint.transform(_spin.value);
    _offset.value = _spinFrom + (_spinTo - _spinFrom) * t;
  }

  /// يدير السبحة [steps] خرزة؛ وعند تقليل الحركة تقفز ثابتة بلا دوران.
  void _spinBy(int steps) {
    _targetOffset += TasbihPainter.stepAngle * steps;
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.stop();
      _offset.value = _targetOffset;
      return;
    }
    _spinFrom = _offset.value;
    _spinTo = _targetOffset;
    unawaited(_spin.forward(from: 0));
  }

  void _addCount(int n, {bool fromDrag = false}) {
    if (_locked || n <= 0) {
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    if (!fromDrag) {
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
      unawaited(HapticFeedback.heavyImpact());
      _advanceTimer?.cancel();
      if (widget.onCompleted != null) {
        _advanceTimer = Timer(const Duration(milliseconds: 600), () {
          if (!mounted) {
            return;
          }
          unawaited(HapticFeedback.mediumImpact());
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
          title: const Text(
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
            style: const TextStyle(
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
    unawaited(HapticFeedback.lightImpact());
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
    unawaited(HapticFeedback.lightImpact());
    setState(() => _beadColor = color);
  }

  /// زر الإتمام المكتوب: انتقال فوري للتالي إن وُجد، وإلا بدء جديد.
  void _finishNow() {
    _advanceTimer?.cancel();
    unawaited(HapticFeedback.mediumImpact());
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
        title: const Text(
          'تصفير العدّاد؟',
          style: TextStyle(
            fontFamily: _font,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Text(
          'عددك الآن ${_ar(_count)}، وسيعود إلى صفر. هل أنت متأكد؟',
          style: const TextStyle(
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

  void _onDragStart(DragStartDetails details) {
    _spin.stop();
    final box = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    _dragUnit = (box?.size.width ?? 340) / 340;
    _dragStartX = details.globalPosition.dx;
    _dragStartOffset = _targetOffset;
    _dragSteps = 0;
  }

  /// السحب يدير السبحة بإصبع المستخدم، وكل خرزة تتجاوز موضعها تُعدّ.
  void _onDragUpdate(DragUpdateDetails details) {
    if (_locked) {
      return;
    }
    final unit = _dragUnit;
    final angle = (details.globalPosition.dx - _dragStartX) / (85 * unit);
    _targetOffset = _dragStartOffset + angle;
    _offset.value = _targetOffset;
    final steps = (angle.abs() / TasbihPainter.stepAngle).round();
    if (steps > _dragSteps) {
      final add = steps - _dragSteps;
      _dragSteps = steps;
      _addCount(add, fromDrag: true);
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
            child: const Text(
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
            style: const TextStyle(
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
            'المس السبحة للعدّ، أو اسحبها بإصبعك فتدور وتنزلق خرزاتها',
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
                  side: const BorderSide(color: AppColors.mosque, width: 1.4),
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
                  side: const BorderSide(color: AppColors.clay, width: 1.4),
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
                    child: ValueListenableBuilder<double>(
                      valueListenable: _offset,
                      builder: (context, offset, _) => CustomPaint(
                        painter: TasbihPainter(
                          offset: offset,
                          beadColor: _beadColor,
                          sway: (_targetOffset - offset).clamp(-1, 1) * 0.18,
                          completed: _completed,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: const Alignment(0, -0.163),
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ar(_count),
                            style: const TextStyle(
                              fontFamily: _font,
                              fontSize: 64,
                              fontWeight: FontWeight.w800,
                              height: 1,
                              color: AppColors.mosqueDark,
                              shadows: [
                                Shadow(
                                  offset: Offset(0, 2),
                                  color: Color(0xE6FFFDF4),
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
                            style: const TextStyle(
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
                    label: 'سبحة ثلاثية الأبعاد — المس للعدّ أو اسحب '
                        'لتدويرها. العدد الآن ${_ar(_count)}'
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
                          onHorizontalDragStart: _onDragStart,
                          onHorizontalDragUpdate: _onDragUpdate,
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
      return const Text(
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
            style: const TextStyle(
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
        const Text(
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
        const Text(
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
                  const Text(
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
