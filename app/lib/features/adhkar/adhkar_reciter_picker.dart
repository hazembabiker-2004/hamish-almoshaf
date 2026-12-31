/// منتقي قراء الأذكار الحقيقيين بجانب متحدثي نطق الهاتف:
/// دوائر كدوائر القراء والأذكار، ضغط القارئ يختاره
/// ويعاينه بذكر قصير ويحفظه، ونسبته وحقوق مصدره ظاهرة
/// تحته، وتنزيل تسجيلاته للاستعمال بلا إنترنت حيث يسمح
/// مصدره وحده، بتقدم ظاهر وحذف عند الطلب.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_player.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciters.dart';

class AdhkarReciterPicker extends StatelessWidget {
  const AdhkarReciterPicker({super.key, required this.controller});

  final AdhkarReciterController controller;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final AdhkarReciter? selected = controller.selectedReciter;
        final bool previewing = controller.playingDhikrId == -2;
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
                          'قراء الأذكار',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 18,
                            height: 1.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                        Text(
                          previewing && selected != null
                              ? 'تسمع الآن ${selected.name}…'
                              : 'أصوات حقيقية لكل ذكر، بجانب متحدثي '
                                  'نطق هاتفك أسفلها',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.6,
                            fontWeight: FontWeight.w600,
                            color: AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _ReciterCircle(
                      name: 'نطق الهاتف',
                      detail: 'متحدثون أسفله',
                      selected: selected == null,
                      reduceMotion: reduceMotion,
                      semanticsLabel: 'اختر متحدثي نطق الهاتف للأذكار',
                      onTap: () => unawaited(controller.selectReciter(null)),
                    ),
                  ),
                  for (final AdhkarReciter reciter in kAdhkarReciters)
                    Expanded(
                      child: _ReciterCircle(
                        name: reciter.name,
                        detail: '${reciter.coveredCount} من 96 ذكراً',
                        selected: selected?.id == reciter.id,
                        reduceMotion: reduceMotion,
                        semanticsLabel: 'اختر القارئ ${reciter.name} '
                            'للأذكار، يغطي ${reciter.coveredCount} '
                            'من 96 ذكراً',
                        onTap: () =>
                            unawaited(controller.selectReciter(reciter)),
                      ),
                    ),
                ],
              ),
              if (selected != null) ...<Widget>[
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: reduceMotion ? Duration.zero : HamishMotion.small,
                  switchInCurve: HamishMotion.enterCurve,
                  switchOutCurve: HamishMotion.reverseCurve,
                  child: Column(
                    key: ValueKey<String>(selected.id),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        selected.attribution,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.7,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selected.rightsNote,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.7,
                          color: AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ما لا تسجيل له عند ${selected.name} من '
                        'الأذكار يقرأ بنطق هاتفك، ولا يستبدل '
                        'بتسجيل قريب المعنى.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.7,
                          color: AppColors.ink,
                        ),
                      ),
                      if (selected.downloadAllowed) ...<Widget>[
                        const SizedBox(height: 12),
                        if (controller.downloading) ...<Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: controller.downloadTotal == 0
                                  ? null
                                  : controller.downloadDone /
                                      controller.downloadTotal,
                              minHeight: 10,
                              backgroundColor: AppColors.mist,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.mosque,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'جارٍ تنزيل تسجيلات ${selected.name}: '
                            '${controller.downloadDone} من '
                            '${controller.downloadTotal}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                        ] else ...<Widget>[
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: FilledButton.icon(
                              onPressed: () =>
                                  unawaited(controller.downloadAll()),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.mosque,
                                foregroundColor: AppColors.paper,
                                textStyle: const TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              icon: const Icon(Icons.download_outlined),
                              label: Text(
                                controller.downloadedCount >=
                                        selected.distinctRefs.length
                                    ? 'تسجيلات ${selected.name} منزلة، '
                                        'تعمل بلا إنترنت'
                                    : 'نزّل تسجيلات ${selected.name} '
                                        'للاستماع بلا إنترنت '
                                        '(${controller.downloadedCount} '
                                        'من ${selected.distinctRefs.length})',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                          if (controller.downloadedCount > 0) ...<Widget>[
                            const SizedBox(height: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: OutlinedButton.icon(
                                onPressed: () => unawaited(
                                  controller.deleteDownloads(),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.clay,
                                  side: BorderSide(
                                    color: AppColors.clay,
                                    width: 1.4,
                                  ),
                                  textStyle: const TextStyle(
                                    fontFamily: 'IBMPlexSansArabic',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text(
                                  'احذف التسجيلات المنزلة من هاتفي',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ],
                    ],
                  ),
                ),
              ],
              if (controller.message != null) ...<Widget>[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    controller.message!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.7,
                      fontWeight: FontWeight.w800,
                      color: AppColors.clay,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// دائرة قارئ واحدة كدائرة القارئ في صفحة القراء: حلقة
/// ذهبية وتدرج ورقي وحلقة داخلية، والمختار حلقته بلون
/// المسجد أسمك وتكبر دائرته قليلاً بحركة هادئة.
class _ReciterCircle extends StatelessWidget {
  const _ReciterCircle({
    required this.name,
    required this.detail,
    required this.selected,
    required this.reduceMotion,
    required this.semanticsLabel,
    required this.onTap,
  });

  final String name;
  final String detail;
  final bool selected;
  final bool reduceMotion;
  final String semanticsLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          splashColor: AppColors.mist.withValues(alpha: 0.55),
          highlightColor: AppColors.mist.withValues(alpha: 0.35),
          child: Column(
            children: <Widget>[
              AnimatedScale(
                scale: selected ? 1.06 : 1,
                duration: reduceMotion ? Duration.zero : HamishMotion.small,
                curve: HamishMotion.curve,
                child: Container(
                  width: 76,
                  height: 76,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[
                        AppColors.paperWarm,
                        AppColors.mist,
                      ],
                    ),
                    border: Border.all(
                      color: selected ? AppColors.mosque : AppColors.gold,
                      width: selected ? 3.2 : 2.2,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.goldDark.withValues(alpha: 0.20),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.goldDark.withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: HamishIconView(
                      icon: HamishIcon.reciter,
                      size: 34,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 17,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              Text(
                detail,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 12.5,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
