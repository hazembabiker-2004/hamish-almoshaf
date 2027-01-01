/// منتقي متحدثي نطق الهاتف: خمس بطاقات مميزة بصرياً لا
/// خمسة أزرار متشابهة — لكل متحدث لونه ورمزه وموجة صوته
/// المرسومة بدرجته وسرعته الحقيقيتين — وضغط أي بطاقة
/// يعاينها بذكر قصير فوراً ويحفظها، والموجة تتموج أثناء
/// المعاينة. الصوت صوت هاتفك العربي مضبوطاً، لا تسجيلات
/// بشرية مدّعاة.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفتاح حفظ المتحدث المختار على الهاتف.
const String kAdhkarVoicePrefKey = 'adhkar_voice_id';

/// هوية كل متحدث البصرية: لون ورمز يميزانه من نظرة واحدة.
({List<Color> gradient, IconData icon}) _voiceIdentity(AdhkarVoice voice) =>
    switch (voice) {
      AdhkarVoice.calm => (
          gradient: const <Color>[Color(0xFF2E7D5B), Color(0xFF0E3B2A)],
          icon: Icons.spa_outlined,
        ),
      AdhkarVoice.solemn => (
          gradient: const <Color>[Color(0xFF31556B), Color(0xFF122A3A)],
          icon: Icons.nightlight_outlined,
        ),
      AdhkarVoice.clear => (
          gradient: const <Color>[Color(0xFFC9A44C), Color(0xFF7A5A16)],
          icon: Icons.record_voice_over_outlined,
        ),
      AdhkarVoice.gentle => (
          gradient: const <Color>[Color(0xFFB4664A), Color(0xFF6E3520)],
          icon: Icons.favorite_border_rounded,
        ),
      AdhkarVoice.brisk => (
          gradient: const <Color>[Color(0xFF5B7A8C), Color(0xFF2C4552)],
          icon: Icons.directions_walk_rounded,
        ),
    };

class AdhkarVoicePicker extends StatefulWidget {
  const AdhkarVoicePicker({super.key, required this.controller, this.onChoose});

  final AdhkarTtsController controller;

  /// ينادى عند اختيار متحدث، ليعيد الاستماع لنطق الهاتف
  /// إن كان قارئ حقيقي مختاراً بجانبه.
  final VoidCallback? onChoose;

  @override
  State<AdhkarVoicePicker> createState() => _AdhkarVoicePickerState();
}

class _AdhkarVoicePickerState extends State<AdhkarVoicePicker> {
  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final AdhkarVoice saved =
          AdhkarVoice.byId(prefs.getString(kAdhkarVoicePrefKey));
      if (mounted) {
        widget.controller.selectVoice(saved);
      }
    } on Object {
      // تعذر الحفظ لا يمنع الاستماع بالمتحدث الهادئ.
    }
  }

  Future<void> _choose(AdhkarVoice voice) async {
    unawaited(() async {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(kAdhkarVoicePrefKey, voice.id);
      } on Object {
        // الاختيار يعمل في الجلسة وإن تعذر حفظه.
      }
    }());
    widget.onChoose?.call();
    await widget.controller.previewVoice(voice);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, Widget? child) {
        final AdhkarVoice selected = widget.controller.voice;
        final bool previewing = widget.controller.speakingDhikrId == -1;
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppColors.gold.withValues(alpha: 0.65),
              width: 1.4,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'متحدثو نطق هاتفك',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 18,
                  height: 1.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                previewing
                    ? 'تسمع الآن متحدثك ${selected.name}…'
                    : 'اضغط أي بطاقة فتسمع متحدثها فوراً ويصير '
                        'صوت أذكارك',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  // بطاقات جنباً إلى جنب: ثلاث في الصف على
                  // الهاتف واثنتان في الباقي، وكلها بحجم واحد.
                  final int columns = constraints.maxWidth >= 620 ? 5 : 3;
                  final double itemWidth =
                      (constraints.maxWidth - 10 * (columns - 1)) / columns;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      for (int i = 0; i < AdhkarVoice.values.length; i++)
                        SizedBox(
                          width: itemWidth,
                          child: HamishEntrance(
                            index: i,
                            rise: 12,
                            child: _VoiceCard(
                              voice: AdhkarVoice.values[i],
                              selected: AdhkarVoice.values[i] == selected,
                              sounding: previewing &&
                                  AdhkarVoice.values[i] == selected,
                              onTap: () =>
                                  unawaited(_choose(AdhkarVoice.values[i])),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: HamishMotion.durationFor(context, HamishMotion.small),
                switchInCurve: HamishMotion.enterCurve,
                switchOutCurve: HamishMotion.exitCurve,
                child: Text(
                  'متحدثك الآن: ${selected.name} — ${selected.description}',
                  key: ValueKey<AdhkarVoice>(selected),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14.5,
                    height: 1.65,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// بطاقة متحدث واحدة: مدالية بلونه ورمزه، واسمه، وموجة
/// صوته بارتفاعات من درجته وسرعته، ووصفه القصير. المختارة
/// إطارها بلونها أسمك وعليها علامة اختيار، والجارية
/// معاينتها موجتها تتموج.
class _VoiceCard extends StatelessWidget {
  const _VoiceCard({
    required this.voice,
    required this.selected,
    required this.sounding,
    required this.onTap,
  });

  final AdhkarVoice voice;
  final bool selected;
  final bool sounding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ({List<Color> gradient, IconData icon}) identity =
        _voiceIdentity(voice);
    return Semantics(
      button: true,
      selected: selected,
      label: 'متحدث ${voice.name}، ${voice.description}'
          '${selected ? '، مختار الآن' : ''}. اضغط للمعاينة والاختيار',
      onTap: onTap,
      child: ExcludeSemantics(
        child: HamishPressable(
          haptic: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              constraints: const BoxConstraints(minHeight: 148),
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
              decoration: BoxDecoration(
                color: selected
                    ? identity.gradient.last.withValues(alpha: 0.10)
                    : AppColors.paper,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? identity.gradient.last : AppColors.gold,
                  width: selected ? 2.4 : 1.3,
                ),
                boxShadow: selected
                    ? <BoxShadow>[
                        BoxShadow(
                          color: identity.gradient.last.withValues(alpha: 0.28),
                          blurRadius: 13,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : const <BoxShadow>[],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        width: 58,
                        height: 58,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: identity.gradient,
                          ),
                          border: Border.all(
                            color: AppColors.gold,
                            width: selected ? 2.6 : 1.8,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            identity.icon,
                            size: 28,
                            color: AppColors.paperWarm,
                          ),
                        ),
                      ),
                      if (selected)
                        PositionedDirectional(
                          end: -4,
                          bottom: -4,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.mosque,
                              border: Border.all(
                                color: AppColors.gold,
                                width: 1.4,
                              ),
                            ),
                            child: Center(
                              child: HamishIconView(
                                icon: HamishIcon.check,
                                size: 13,
                                color: AppColors.paperWarm,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Text(
                    voice.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 18,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _VoiceWave(
                    voice: voice,
                    color: identity.gradient.last,
                    active: sounding,
                  ),
                  const SizedBox(height: 7),
                  Text(
                    voice.description,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// موجة صوت المتحدث: أعمدة بارتفاعات ثابتة من درجته
/// وسرعته الحقيقيتين فيميز بصره قبل سمعه، وتتموج بسلاسة
/// أثناء معاينته.
class _VoiceWave extends StatefulWidget {
  const _VoiceWave({
    required this.voice,
    required this.color,
    required this.active,
  });

  final AdhkarVoice voice;
  final Color color;
  final bool active;

  @override
  State<_VoiceWave> createState() => _VoiceWaveState();
}

class _VoiceWaveState extends State<_VoiceWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_VoiceWave oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.active && !reduce) {
      if (!_controller.isAnimating) {
        unawaited(_controller.repeat());
      }
    } else {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ارتفاع أساسي لكل عمود من درجة الصوت وسرعته، فالوقور
    // العميق البطيء أعمدته قصيرة عريضة الإيقاع، والنشيط
    // السريع أعمدته أطول وأكثف تموجاً.
    final double pitch = widget.voice.pitch;
    final double rate = widget.voice.rate;
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        // الأعمدة السبعة بعرضها الطبيعي 46؛ إن ضاقت
        // البطاقة عنها صغرت الأعمدة وفجواتها متناسبة
        // معاً فلا تفيض ولو بأعشار البكسل.
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            double avail = 46;
            if (constraints.maxWidth.isFinite && constraints.maxWidth < avail) {
              avail = (constraints.maxWidth - 0.5).clamp(7.0, 46.0);
            }
            final double scale = avail / 46;
            return SizedBox(
              width: avail,
              height: 24,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < 7; i++) ...<Widget>[
                    if (i > 0) SizedBox(width: 3 * scale),
                    Container(
                      width: 4 * scale,
                      height: _barHeight(i, pitch, rate),
                      decoration: BoxDecoration(
                        color: widget.color
                            .withValues(alpha: widget.active ? 0.95 : 0.65),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  double _barHeight(int i, double pitch, double rate) {
    final double base = 7 + 11 * (pitch - 0.75).clamp(0.0, 0.55) / 0.55;
    final double shape = 0.55 + 0.45 * math.sin(i * (1.1 + rate * 0.7)).abs();
    if (!widget.active) {
      return (base * shape).clamp(4.0, 22.0);
    }
    final double wave = 0.5 +
        0.5 *
            math.sin(
              _controller.value * math.pi * 2 * rate + i * 0.9,
            );
    return (4 + (base + 6) * shape * wave).clamp(4.0, 24.0);
  }
}
