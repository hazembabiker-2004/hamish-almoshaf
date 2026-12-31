/// منتقي متحدثي الأذكار: خمسة ملفات صوتية لنطق الهاتف
/// العربي بدرجة وسرعة مختلفتين، اختيار أيّها يعاينه
/// بذكر قصير فوراً ويحفظه على الهاتف، فيسري على استماع
/// كل ذكر ومجموعة بعدها. الصوت صوت هاتفك مضبوطاً، لا
/// تسجيلات بشرية مدّعاة.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفتاح حفظ المتحدث المختار على الهاتف.
const String kAdhkarVoicePrefKey = 'adhkar_voice_id';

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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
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
              Row(
                children: <Widget>[
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.mosque,
                      border: Border.all(color: AppColors.gold, width: 1.6),
                    ),
                    child: Center(
                      child: HamishIconView(
                        icon: HamishIcon.reciter,
                        size: 24,
                        color: AppColors.paperWarm,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'متحدثو الأذكار',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 18,
                            height: 1.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                        Text(
                          previewing
                              ? 'تسمع الآن متحدثك ${selected.name}…'
                              : 'اختر متحدثك فيعاينك بذكر قصير، '
                                  'ويسري على كل استماع بعدها',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14.5,
                            height: 1.65,
                            color: AppColors.ink.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  for (int i = 0; i < AdhkarVoice.values.length; i++)
                    HamishEntrance(
                      index: i,
                      rise: 12,
                      child: _voiceChip(AdhkarVoice.values[i], selected),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              AnimatedSwitcher(
                duration: HamishMotion.durationFor(context, HamishMotion.small),
                switchInCurve: HamishMotion.enterCurve,
                switchOutCurve: HamishMotion.exitCurve,
                child: Text(
                  '${selected.name}: ${selected.description} · '
                  'صوت هاتفك العربي مضبوطاً بدرجة وسرعة مختلفتين',
                  key: ValueKey<AdhkarVoice>(selected),
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.65,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _voiceChip(AdhkarVoice voice, AdhkarVoice selected) {
    final bool isSelected = voice == selected;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'متحدث ${voice.name}، ${voice.description}'
          '${isSelected ? '، مختار الآن' : ''}. اضغط للمعاينة والاختيار',
      onTap: () => unawaited(_choose(voice)),
      child: ExcludeSemantics(
        child: HamishPressable(
          haptic: true,
          child: InkWell(
            onTap: () => unawaited(_choose(voice)),
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              constraints: const BoxConstraints(minHeight: 56, minWidth: 96),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.mosque : AppColors.paper,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected ? AppColors.mosqueDark : AppColors.gold,
                  width: 1.5,
                ),
                boxShadow: isSelected
                    ? <BoxShadow>[
                        BoxShadow(
                          color: AppColors.mosque.withValues(alpha: 0.32),
                          blurRadius: 13,
                          offset: const Offset(0, 6),
                        ),
                      ]
                    : const <BoxShadow>[],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    AnimatedSwitcher(
                      duration:
                          HamishMotion.durationFor(context, HamishMotion.small),
                      switchInCurve: HamishMotion.enterCurve,
                      switchOutCurve: HamishMotion.exitCurve,
                      child: HamishIconView(
                        key: ValueKey<bool>(isSelected),
                        icon: isSelected ? HamishIcon.check : HamishIcon.play,
                        size: 19,
                        color:
                            isSelected ? AppColors.gold : AppColors.mosqueDark,
                      ),
                    ),
                    const SizedBox(width: 7),
                    AnimatedDefaultTextStyle(
                      duration:
                          HamishMotion.durationFor(context, HamishMotion.small),
                      curve: HamishMotion.enterCurve,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                        color: isSelected
                            ? AppColors.paperWarm
                            : AppColors.mosqueDark,
                      ),
                      child: Text(voice.name),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
