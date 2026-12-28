import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// سبحة بعدّاد يعمل: حبات مرسومة تتقدم مع كل ضغطة، أهداف مكتوبة،
/// وتصفير آمن بتأكيد قبل فقدان العدد.
class TasbihCounter extends StatefulWidget {
  const TasbihCounter({
    super.key,
    required this.dhikrText,
    required this.initialTarget,
  });

  final String dhikrText;
  final int initialTarget;

  @override
  State<TasbihCounter> createState() => _TasbihCounterState();
}

class _TasbihCounterState extends State<TasbihCounter> {
  int _count = 0;
  late int _target = widget.initialTarget;

  @override
  void didUpdateWidget(TasbihCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dhikrText != widget.dhikrText) {
      _count = 0;
      _target = widget.initialTarget;
    }
  }

  bool get _done => _target > 0 && _count >= _target;

  void _increment() {
    setState(() => _count++);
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
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Text(
          'عددك الآن $_count، وسيعود إلى صفر. هل أنت متأكد؟',
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(96, 52),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('إبقاء العدد'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 52),
              backgroundColor: AppColors.clay,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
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
      setState(() => _count = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MarginFrame(
      marginLabel: 'السبحة',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'السبحة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              SampleTag(),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.dhikrText,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 27,
              height: 1.9,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Semantics(
              button: true,
              label: 'اضغط للعد، العدد الآن $_count'
                  '${_target > 0 ? ' من $_target' : ''}',
              child: InkWell(
                onTap: _increment,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 216,
                  height: 216,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _BeadsPainter(
                            progress: _target > 0
                                ? math.min(_count / _target, 1)
                                : (_count % 33) / 33,
                            done: _done,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$_count',
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 52,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                          Text(
                            _done
                                ? 'أتممت الهدف، تقبل الله'
                                : _target > 0
                                    ? 'من $_target · اضغط للعد'
                                    : 'عدّ مفتوح · اضغط للعد',
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'هدف العدّ',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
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
              for (final target in [33, 100, 500])
                _TargetChip(
                  label: '$target مرة',
                  selected: _target == target,
                  onTap: () => setState(() => _target = target),
                ),
              _TargetChip(
                label: 'عدّ مفتوح',
                selected: _target == 0,
                onTap: () => setState(() => _target = 0),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: _count == 0 ? null : _confirmReset,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.clay,
                side: const BorderSide(color: AppColors.clay, width: 1.4),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(
                _count == 0 ? 'العدّاد عند الصفر' : 'تصفير العدّاد',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TargetChip extends StatelessWidget {
  const _TargetChip({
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 92),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paperWarm,
            border: Border.all(
              color: selected ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// حبات سبحة مرسومة حول العدّاد، المنجزة منها ذهبية والباقية خفيفة،
/// والتقدم مكتوب أيضاً فلا يعتمد على اللون وحده.
class _BeadsPainter extends CustomPainter {
  const _BeadsPainter({required this.progress, required this.done});

  final double progress;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    const beads = 33;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 14;
    final doneCount = (progress * beads).round();
    for (var i = 0; i < beads; i++) {
      final angle = -math.pi / 2 + i * 2 * math.pi / beads;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      final isDone = i < doneCount;
      canvas.drawCircle(
        point,
        isDone ? 8 : 6,
        Paint()
          ..color = isDone
              ? (done ? AppColors.mosque : AppColors.goldDark)
              : AppColors.mist,
      );
      canvas.drawCircle(
        point,
        isDone ? 8 : 6,
        Paint()
          ..color = AppColors.goldDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_BeadsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.done != done;
}
