import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// وضع التركيز الصارم بهيكل يعمل أساسياً: مدة مختارة، فئات تطبيقات
/// مشتتة مختارة بعلامات مكتوبة، وبدء تجريبي بعدّ تنازلي وإنهاء آمن.
class FocusSection extends StatefulWidget {
  const FocusSection({super.key});

  @override
  State<FocusSection> createState() => _FocusSectionState();
}

class _FocusSectionState extends State<FocusSection> {
  static const List<String> _distractionGroups = [
    'تطبيقات التواصل',
    'الألعاب',
    'الفيديو والترفيه',
    'الأخبار',
    'التسوق',
  ];

  int _minutes = 30;
  final Set<String> _blocked = <String>{'تطبيقات التواصل', 'الألعاب'};
  bool _running = false;
  int _remainingSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTrial() {
    _timer?.cancel();
    setState(() {
      _running = true;
      _remainingSeconds = _minutes * 60;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_remainingSeconds > 0) {
          _remainingSeconds--;
        } else {
          timer.cancel();
          _running = false;
        }
      });
    });
  }

  void _stopTrial() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _remainingSeconds = 0;
    });
  }

  String get _remainingLabel {
    final minutes = _remainingSeconds ~/ 60;
    final seconds = _remainingSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'وضع التركيز الصارم',
          subtitle:
              'وقت محمي لوردك وحفظك، وهيكل نموذج لا يحجب تطبيقاً حقيقياً بعد.',
        ),
        MarginFrame(
          marginLabel: 'التركيز',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  HamishIconView(
                    icon: HamishIcon.star,
                    size: 28,
                    color: AppColors.mosque,
                  ),
                  Text(
                    'مدة التركيز',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  SampleTag(label: 'هيكل نموذج'),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final minutes in [15, 30, 45, 60])
                    _FocusChip(
                      label: '$minutes دقيقة',
                      selected: _minutes == minutes,
                      onTap: _running
                          ? null
                          : () => setState(() => _minutes = minutes),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'التطبيقات المشتتة التي تحجب أثناء التركيز',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              for (final group in _distractionGroups)
                _BlockedRow(
                  label: group,
                  blocked: _blocked.contains(group),
                  onTap: _running
                      ? null
                      : () => setState(() {
                            if (_blocked.contains(group)) {
                              _blocked.remove(group);
                            } else {
                              _blocked.add(group);
                            }
                          }),
                ),
              const SizedBox(height: 8),
              Text(
                _blocked.isEmpty
                    ? 'لم تختر فئة للحجب بعد، اختر فئة واحدة على الأقل قبل البدء.'
                    : 'سيحجب أثناء التركيز: ${_blocked.join('، ')}.',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 16),
              if (_running) ...[
                Center(
                  child: Semantics(
                    liveRegion: true,
                    label: 'المتبقي على انتهاء التركيز $_remainingLabel',
                    child: Text(
                      _remainingLabel,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 46,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
                const Center(
                  child: Text(
                    'التركيز التجريبي يعمل الآن، بقي على انتهائه هذا الوقت. '
                    'أنهِ التركيز أولاً إن أردت تغيير المدة أو الفئات.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: _stopTrial,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.clay,
                      side: const BorderSide(color: AppColors.clay, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('إنهاء التركيز التجريبي'),
                  ),
                ),
              ] else
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _blocked.isEmpty ? null : _startTrial,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.mosque,
                      foregroundColor: AppColors.paper,
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: Text('ابدأ تركيزاً تجريبياً $_minutes دقيقة'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FocusChip extends StatelessWidget {
  const _FocusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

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

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({
    required this.label,
    required this.blocked,
    required this.onTap,
  });

  final String label;
  final bool blocked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: blocked,
      label: blocked ? '$label، محجوبة أثناء التركيز' : '$label، غير محجوبة',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: blocked ? AppColors.mist : AppColors.paperWarm,
            border: Border.all(
              color: blocked ? AppColors.mosque : AppColors.gold,
              width: blocked ? 1.6 : 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              HamishIconView(
                icon: blocked ? HamishIcon.check : HamishIcon.star,
                size: 26,
                color: blocked ? AppColors.mosque : AppColors.goldDark,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Flexible(
                child: Text(
                  blocked ? 'محجوبة' : 'غير محجوبة',
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
