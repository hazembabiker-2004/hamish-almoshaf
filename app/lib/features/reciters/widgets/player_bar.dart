import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_feature_sheet.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// شريط المشغل الواحد في كل شاشات التطبيق: يركّبه الهيكل فوق
/// الأبواب الخمسة فيظهر في اليوم والمصحف والقراء والأذكار
/// والمواقيت وفوق الإعدادات والورد وكل شاشة فوق الأبواب،
/// بلا زحمة: صورة الشيخ واسمه وسورته وآيته الجارية وتقدمه
/// وزر تشغيله في سطرين، ونقره يفتح لوح المشغل الكامل من
/// الأسفل. يختفي عند الخمول التام بصعود ونزول سلسين، ولا
/// حالة له غير حالة بوابة الصوت الواحدة التي هي حالة
/// إشعار التحكم وشاشة القفل والودجت نفسها.
///
/// الآية الجارية: آية المقطع في درس تعلّم التلاوة والمصحف،
/// أو آية التوقيتات داخل سورة كاملة لأحد المشايخ الثلاثة
/// حيث تتوفر توقيتاته؛ لمن لا توقيتات له تظهر السورة وحدها
/// بلا آية مدّعاة.
class GlobalPlayerBar extends StatefulWidget {
  const GlobalPlayerBar({
    super.key,
    required this.gateway,
    this.onOpenMushaf,
  });

  final ReciterAudioGateway gateway;

  /// فتح المصحف عند سورة المقطع وآيته الجارية إن عرفت،
  /// يمرره الهيكل؛ غيابه يخفي الزر من اللوح.
  final void Function(int surahNumber, int? ayahNumber)? onOpenMushaf;

  @override
  State<GlobalPlayerBar> createState() => _GlobalPlayerBarState();
}

class _GlobalPlayerBarState extends State<GlobalPlayerBar>
    with SingleTickerProviderStateMixin {
  AyahTimings? _timings;
  AyahTeacher? _timingsTeacher;
  final SmoothPosition _smooth = SmoothPosition();

  /// كسر تقدم الشريط حياً إطاراً بإطار؛ النبض يحدّثه وحده
  /// فلا يعاد بناء الشريط وصورته ستين مرة في الثانية،
  /// وبياناته وآيته تتحدث مع أحداث المشغل (١٠٠ms).
  final ValueNotifier<double> _fractionNotifier = ValueNotifier<double>(0);

  /// نبض إطاري أثناء التشغيل وحده، فيتحرك التقدم بسلاسة
  /// كاملة متزامناً مع القارئ ويقف بوقوفه.
  late final Ticker _ticker = createTicker((_) {
    if (mounted) {
      _fractionNotifier.value = _smooth.fraction();
    }
  });

  @override
  void initState() {
    super.initState();
    widget.gateway.playbackState.addListener(_onState);
    _onState();
  }

  @override
  void dispose() {
    widget.gateway.playbackState.removeListener(_onState);
    _ticker.dispose();
    _fractionNotifier.dispose();
    super.dispose();
  }

  void _onState() {
    if (!mounted) {
      return;
    }
    final AudioPlaybackState state = widget.gateway.playbackState.value;
    _smooth.report(
      position: state.position,
      duration: state.duration,
      speed: state.speed,
      playing: state.isPlaying && !state.buffering,
    );
    _fractionNotifier.value =
        state.duration > Duration.zero ? _smooth.fraction() : state.progress;
    if (state.isPlaying && !state.buffering) {
      if (!_ticker.isActive) {
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    final AyahTeacher? teacher = state.request?.ayahTeacher ??
        (state.request == null
            ? null
            : AyahTeacher.byReciterId(state.request!.reciterId));
    if (teacher != null && teacher != _timingsTeacher) {
      _timingsTeacher = teacher;
      _timings = null;
      unawaited(
        widget.gateway.ayahTimings(teacher).then((AyahTimings? timings) {
          if (mounted && _timingsTeacher == teacher) {
            setState(() => _timings = timings);
          }
        }),
      );
    } else if (teacher == null) {
      _timingsTeacher = null;
      _timings = null;
    }
    setState(() {});
  }

  /// الآية الجارية الآن: بمقطع آية أو بتوقيتات مصدر
  /// موثقة، والبسملة صفر كما هي في التوقيتات. لمن لا
  /// توقيتات له تقدير متناسب بعدد آيات السورة يعرض
  /// تقريبياً بصدق، فالتتبع يبين أين القارئ دائماً.
  ({int? ayah, bool estimated}) _liveAyah(AudioPlaybackState state) {
    final AudioTrackRequest? request = state.request;
    if (request == null) {
      return (ayah: null, estimated: false);
    }
    if (request.ayahNumber != null) {
      return (ayah: request.ayahNumber, estimated: false);
    }
    if (state.duration <= Duration.zero) {
      return (ayah: null, estimated: false);
    }
    final AyahTimings? timings = _timings;
    if (timings != null) {
      return (
        ayah:
            timings.ayahAt(request.surahNumber, _smooth.estimate()).ayahNumber,
        estimated: false,
      );
    }
    final int count = kSurahAyahCounts[request.surahNumber - 1];
    final int estimated =
        1 + (_smooth.fraction() * count).floor().clamp(0, count - 1);
    return (ayah: estimated, estimated: true);
  }

  String _placeLabel(AudioPlaybackState state) {
    final AudioTrackRequest request = state.request!;
    final ({int? ayah, bool estimated}) live = _liveAyah(state);
    final int? ayah = live.ayah;
    if (ayah == null) {
      return 'سورة ${request.surahName}';
    }
    if (ayah == 0) {
      return 'سورة ${request.surahName} · البسملة';
    }
    return 'سورة ${request.surahName} · الآية $ayah'
        '${live.estimated ? ' تقريباً' : ''}';
  }

  void _openPanel() {
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'المشغل',
        builder: (BuildContext sheetContext) => PlayerPanel(
          gateway: widget.gateway,
          liveAyahOf: (AudioPlaybackState state) => _liveAyah(state).ayah,
          onOpenMushaf: widget.onOpenMushaf == null
              ? null
              : (int surah, int? ayah) {
                  Navigator.of(sheetContext).pop();
                  widget.onOpenMushaf!(surah, ayah);
                },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AudioPlaybackState state = widget.gateway.playbackState.value;
    final AudioTrackRequest? request = state.request;
    final bool visible =
        request != null && state.status != AudioPlaybackStatus.idle;
    return AnimatedSize(
      duration: HamishMotion.durationFor(context, HamishMotion.overlap),
      curve: HamishMotion.enterCurve,
      alignment: Alignment.bottomCenter,
      child: AnimatedSwitcher(
        duration: HamishMotion.durationFor(context, HamishMotion.overlap),
        switchInCurve: HamishMotion.enterCurve,
        switchOutCurve: HamishMotion.exitCurve,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.35),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: !visible
            ? const SizedBox.shrink(key: ValueKey<String>('player-hidden'))
            : _bar(context, state, request),
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    AudioPlaybackState state,
    AudioTrackRequest request,
  ) {
    final String statusText = switch (state.status) {
      AudioPlaybackStatus.playing =>
        state.buffering ? 'جارٍ التجهيز' : 'يُشغَّل الآن',
      AudioPlaybackStatus.paused => 'متوقف مؤقتاً',
      AudioPlaybackStatus.loading => 'جارٍ التجهيز',
      AudioPlaybackStatus.unavailable ||
      AudioPlaybackStatus.error =>
        state.message ?? 'تعذر التشغيل الآن',
      AudioPlaybackStatus.idle => '',
    };
    // شريط صغير أنيق سطراً واحداً دائماً: صورة ٤٠ واسم
    // وموضع رفيعان وزرّا تحكم دائريان ٤٨، فلا يزحم أي
    // شاشة ولا ينزل سطراً ثانياً على الضيق؛ النص الطويل
    // يختصر بنقاط واللوح الكامل يحمل البيانات كلها.
    return Material(
      key: const ValueKey<String>('player-bar'),
      color: AppColors.paperWarm,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.gold, width: 1.2),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // تقدم رفيع أعلى الشريط يتحرك إطاراً بإطار مع
            // موضع الصوت الفعلي ويقف بوقوفه.
            ValueListenableBuilder<double>(
              valueListenable: _fractionNotifier,
              builder: (BuildContext context, double value, _) {
                return LinearProgressIndicator(
                  value: state.duration > Duration.zero
                      ? value.clamp(0, 1).toDouble()
                      : null,
                  minHeight: 2.5,
                  backgroundColor: AppColors.mist,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.mosque,
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: 'المشغل: ${request.reciterName}، '
                          '${_placeLabel(state)}، $statusText. '
                          'اضغط لفتح لوح المشغل الكامل',
                      onTap: _openPanel,
                      child: ExcludeSemantics(
                        child: InkWell(
                          onTap: _openPanel,
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            children: [
                              _Portrait(request: request, size: 40),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      request.reciterName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'IBMPlexSansArabic',
                                        fontSize: 15,
                                        height: 1.25,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    Text(
                                      '${_placeLabel(state)} · $statusText'
                                      '${state.duration > Duration.zero ? ' · ${formatPlayerTime(_smooth.estimate())} من ${formatPlayerTime(state.duration)}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'IBMPlexSansArabic',
                                        fontSize: 13,
                                        height: 1.25,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.goldDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // موجات صوت حية تنبض مع التلاوة وتسكن
                  // بانسياب عند الإيقاف، فترى العين أن
                  // الصوت يعمل قبل أن تقرأ الحالة.
                  _Equalizer(
                    playing: state.isPlaying && !state.buffering,
                    height: 22,
                  ),
                  const SizedBox(width: 8),
                  // زر واحد في كل حالة: إيقاف أثناء التشغيل أو
                  // التجهيز، واستئناف أو إعادة محاولة بعدهما؛
                  // لا يختفي عند التحميل أو الخطأ فيترك
                  // المستخدم بلا تحكم إلا الإغلاق.
                  if (state.status != AudioPlaybackStatus.unavailable) ...[
                    _RoundControl(
                      key: const ValueKey<String>('player-toggle'),
                      label: state.isPlaying ||
                              state.status == AudioPlaybackStatus.loading
                          ? 'إيقاف مؤقت'
                          : state.status == AudioPlaybackStatus.error
                              ? 'إعادة المحاولة'
                              : 'استئناف',
                      icon: state.isPlaying ||
                              state.status == AudioPlaybackStatus.loading
                          ? HamishIcon.pause
                          : HamishIcon.play,
                      filled: true,
                      size: 48,
                      onTap: state.isPlaying ||
                              state.status == AudioPlaybackStatus.loading
                          ? widget.gateway.pause
                          : widget.gateway.resume,
                    ),
                    const SizedBox(width: 6),
                  ],
                  _StopControl(
                    key: const ValueKey<String>('player-stop'),
                    onTap: widget.gateway.stop,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// زر إيقاف المشغل وإغلاقه: مربع إيقاف صغير داخل دائرة
/// ٤٨، بلا زر نصي عريض يزحم الشريط الصغير.
class _StopControl extends StatelessWidget {
  const _StopControl({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'إيقاف التلاوة وإغلاق المشغل',
      onTap: onTap,
      child: ExcludeSemantics(
        child: HamishPressable(
          haptic: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.goldDark, width: 1.2),
              ),
              child: Center(
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppColors.mosque,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// صورة الشيخ دائرية بإطار مذهب: المرخصة إن وجدت وإلا
/// البورتريه المرسوم، في الشريط واللوح والمصحف.
class _Portrait extends StatelessWidget {
  const _Portrait({required this.request, required this.size});

  final AudioTrackRequest request;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: DrawnPortrait(
        seed: request.portraitSeed,
        photoAsset: request.photoAsset,
        height: size,
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    this.flipIcon = false,
    this.size = 56,
  });

  final String label;
  final HamishIcon icon;

  /// null يعني معطّلاً ويبقى مكتوباً مقروءاً.
  final VoidCallback? onTap;
  final bool filled;
  final bool flipIcon;

  /// قطر الزر؛ ٤٨ في الشريط الصغير و٥٦ في اللوح الكامل.
  final double size;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? label : '$label، غير متاح الآن',
      onTap: onTap,
      child: ExcludeSemantics(
        child: HamishPressable(
          haptic: enabled,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              constraints: BoxConstraints(minWidth: size, minHeight: size),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color:
                    filled && enabled ? AppColors.mosque : AppColors.paperWarm,
                shape: BoxShape.circle,
                border: Border.all(
                  color: enabled ? AppColors.goldDark : AppColors.gold,
                  width: 1.2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // تبديل التشغيل/الإيقاف ينقلب بانسياب:
                  // الأيقونة القديمة تصغر وتتلاشى والجديدة
                  // تكبر مكانها، فلا قفزة بصرية عند النقر.
                  AnimatedSwitcher(
                    duration:
                        HamishMotion.durationFor(context, HamishMotion.small),
                    switchInCurve: HamishMotion.enterCurve,
                    switchOutCurve: HamishMotion.exitCurve,
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.55, end: 1)
                              .animate(animation),
                          child: RotationTransition(
                            turns: Tween<double>(begin: -0.06, end: 0)
                                .animate(animation),
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: HamishIconView(
                      key: ValueKey<HamishIcon>(icon),
                      icon: icon,
                      size: size * 0.44,
                      flipHorizontal: flipIcon,
                      color: filled && enabled
                          ? AppColors.paper
                          : enabled
                              ? AppColors.mosque
                              : AppColors.goldDark,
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

/// وقت المشغل «دقيقة:ثانية» بأرقام عربية مشرقية كما في
/// بقية التطبيق، وساعة إن طال المقطع.
String formatPlayerTime(Duration value) {
  String two(int n) => n.toString().padLeft(2, '0');
  final int hours = value.inHours;
  final int minutes = value.inMinutes.remainder(60);
  final int seconds = value.inSeconds.remainder(60);
  final String text = hours > 0
      ? '$hours:${two(minutes)}:${two(seconds)}'
      : '$minutes:${two(seconds)}';
  const List<String> arabic = <String>[
    '٠',
    '١',
    '٢',
    '٣',
    '٤',
    '٥',
    '٦',
    '٧',
    '٨',
    '٩',
  ];
  return text.replaceAllMapped(
    RegExp('[0-9]'),
    (Match match) => arabic[int.parse(match.group(0)!)],
  );
}

/// لوح المشغل الكامل من الأسفل: صورة الشيخ كبيرة واسمه
/// وسورته وآيته الجارية وحالته، شريط نقل بوقتيه، السابق
/// والتشغيل والتالي، السرعة، فتح المصحف عند الموضع،
/// والإيقاف الكامل. كل تحكم مكتوب وهدفه ٥٦ فأكثر.
class PlayerPanel extends StatefulWidget {
  const PlayerPanel({
    super.key,
    required this.gateway,
    required this.liveAyahOf,
    this.onOpenMushaf,
  });

  final ReciterAudioGateway gateway;
  final int? Function(AudioPlaybackState state) liveAyahOf;
  final void Function(int surahNumber, int? ayahNumber)? onOpenMushaf;

  @override
  State<PlayerPanel> createState() => _PlayerPanelState();
}

class _PlayerPanelState extends State<PlayerPanel>
    with SingleTickerProviderStateMixin {
  double? _dragFraction;
  final SmoothPosition _smooth = SmoothPosition();
  late final Ticker _ticker = createTicker((_) {
    if (mounted) {
      setState(() {});
    }
  });

  @override
  void initState() {
    super.initState();
    widget.gateway.playbackState.addListener(_onState);
    _onState();
  }

  @override
  void dispose() {
    widget.gateway.playbackState.removeListener(_onState);
    _ticker.dispose();
    super.dispose();
  }

  void _onState() {
    if (!mounted) {
      return;
    }
    final AudioPlaybackState state = widget.gateway.playbackState.value;
    _smooth.report(
      position: state.position,
      duration: state.duration,
      speed: state.speed,
      playing: state.isPlaying && !state.buffering,
    );
    if (state.isPlaying && !state.buffering) {
      if (!_ticker.isActive) {
        _ticker.start();
      }
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final AudioPlaybackState state = widget.gateway.playbackState.value;
    final AudioTrackRequest? request = state.request;
    if (request == null || state.status == AudioPlaybackStatus.idle) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'لا تلاوة تعمل الآن. اختر قارئاً أو شيخاً فيبدأ '
            'المشغل هنا وفي كل الشاشات.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              height: 1.7,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 16),
          _PanelButton(
            label: 'إغلاق',
            filled: true,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }
    final int? ayah = widget.liveAyahOf(state);
    final String place = ayah == null
        ? 'سورة ${request.surahName}'
        : ayah == 0
            ? 'سورة ${request.surahName} · البسملة'
            : 'سورة ${request.surahName} · الآية $ayah';
    final String statusText = switch (state.status) {
      AudioPlaybackStatus.playing =>
        state.buffering ? 'جارٍ التجهيز' : 'يُشغَّل الآن',
      AudioPlaybackStatus.paused => 'متوقف مؤقتاً',
      AudioPlaybackStatus.loading => 'جارٍ التجهيز',
      AudioPlaybackStatus.unavailable ||
      AudioPlaybackStatus.error =>
        state.message ?? 'تعذر التشغيل الآن',
      AudioPlaybackStatus.idle => '',
    };
    final double fraction = _dragFraction ??
        (state.duration > Duration.zero ? _smooth.fraction() : 0);
    final Duration shownPosition = _dragFraction == null
        ? _smooth.estimate()
        : Duration(
            milliseconds:
                (state.duration.inMilliseconds * _dragFraction!).round(),
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _PulsingPortrait(
            request: request,
            playing: state.isPlaying && !state.buffering,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: _Equalizer(
            playing: state.isPlaying && !state.buffering,
            height: 26,
            bars: 7,
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            request.reciterName,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$place · $statusText',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          label: 'تقدم التلاوة: ${formatPlayerTime(shownPosition)} '
              'من ${formatPlayerTime(state.duration)}',
          child: TweenAnimationBuilder<double>(
            // مقبض النقل يكبر بانسياب تحت الإصبع عند
            // السحب ويصغر عند الإفلات، والمسار يسمك معه،
            // فيشعر المستخدم أنه يمسك الموضع فعلاً.
            tween: Tween<double>(
              begin: 11,
              end: _dragFraction == null ? 11 : 16,
            ),
            duration: HamishMotion.durationFor(context, HamishMotion.press),
            curve: HamishMotion.enterCurve,
            builder: (BuildContext context, double thumb, Widget? child) {
              return SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  thumbShape: RoundSliderThumbShape(
                    enabledThumbRadius: thumb,
                    elevation: _dragFraction == null ? 1 : 4,
                  ),
                  overlayShape: RoundSliderOverlayShape(
                    overlayRadius: thumb + 12,
                  ),
                  trackHeight: _dragFraction == null ? 4 : 7,
                ),
                child: child!,
              );
            },
            child: Slider(
              value: fraction.clamp(0, 1).toDouble(),
              onChanged: state.duration > Duration.zero
                  ? (double value) => setState(() => _dragFraction = value)
                  : null,
              onChangeEnd: state.duration > Duration.zero
                  ? (double value) {
                      setState(() => _dragFraction = null);
                      unawaited(
                        widget.gateway.seek(
                          Duration(
                            milliseconds:
                                (state.duration.inMilliseconds * value).round(),
                          ),
                        ),
                      );
                    }
                  : null,
              activeColor: AppColors.mosque,
              inactiveColor: AppColors.mist,
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              formatPlayerTime(shownPosition),
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
            Text(
              formatPlayerTime(state.duration),
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _RoundControl(
              label: 'السابق',
              icon: HamishIcon.chevron,
              flipIcon: true,
              onTap: state.hasPrevious ? widget.gateway.previous : null,
            ),
            const SizedBox(width: 14),
            _RoundControl(
              label:
                  state.isPlaying || state.status == AudioPlaybackStatus.loading
                      ? 'إيقاف مؤقت'
                      : state.status == AudioPlaybackStatus.error
                          ? 'إعادة المحاولة'
                          : 'استئناف',
              icon:
                  state.isPlaying || state.status == AudioPlaybackStatus.loading
                      ? HamishIcon.pause
                      : HamishIcon.play,
              filled: true,
              onTap: state.status == AudioPlaybackStatus.unavailable
                  ? null
                  : state.isPlaying ||
                          state.status == AudioPlaybackStatus.loading
                      ? widget.gateway.pause
                      : widget.gateway.resume,
            ),
            const SizedBox(width: 14),
            _RoundControl(
              label: 'التالي',
              icon: HamishIcon.chevron,
              onTap: state.hasNext ? widget.gateway.next : null,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'سرعة التلاوة',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (String label, double speed) in const <(String, double)>[
              ('بطيئة ٠٫٧×', 0.7),
              ('طبيعية ١×', 1),
              ('أسرع ١٫٢٥×', 1.25),
              ('سريعة ١٫٥×', 1.5),
            ])
              _SpeedChip(
                label: label,
                selected: (state.speed - speed).abs() < 0.01,
                onTap: () => unawaited(widget.gateway.setSpeed(speed)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (widget.onOpenMushaf != null) ...[
          _PanelButton(
            label: ayah == null || ayah == 0
                ? 'افتح المصحف عند سورة ${request.surahName}'
                : 'افتح المصحف عند الآية $ayah من ${request.surahName}',
            filled: true,
            onTap: () => widget.onOpenMushaf!(
              request.surahNumber,
              ayah == 0 ? 1 : ayah,
            ),
          ),
          const SizedBox(height: 10),
        ],
        _PanelButton(
          label: 'إيقاف التلاوة وإغلاق المشغل',
          filled: false,
          onTap: () {
            unawaited(widget.gateway.stop());
            Navigator.of(context).pop();
          },
        ),
      ],
    );
  }
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({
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
        child: HamishPressable(
          haptic: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: HamishMotion.durationFor(context, HamishMotion.small),
              curve: HamishMotion.enterCurve,
              constraints: const BoxConstraints(minHeight: 48, minWidth: 88),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? AppColors.mosque : AppColors.paperWarm,
                border: Border.all(
                  color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                  width: 1.2,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedDefaultTextStyle(
                duration: HamishMotion.durationFor(context, HamishMotion.small),
                curve: HamishMotion.enterCurve,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: selected ? AppColors.paper : AppColors.ink,
                ),
                child: Text(label, textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: filled
          ? FilledButton(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(label),
            )
          : OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosque,
                side: BorderSide(color: AppColors.mosque, width: 1.4),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(label),
            ),
    );
  }
}

/// موجات صوت حية للمشغل: أعمدة ذهبية/مسجدية ترقص
/// بموجات جيبية متداخلة أثناء التلاوة، وتسكن بانسياب
/// إلى خط هادئ عند الإيقاف أو التجهيز، فترى العين حالة
/// الصوت من أول نظرة. مع تقليل الحركة تبقى ساكنة.
class _Equalizer extends StatefulWidget {
  const _Equalizer({
    required this.playing,
    this.height = 22,
    this.bars = 5,
  });

  final bool playing;
  final double height;
  final int bars;

  @override
  State<_Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<_Equalizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Equalizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.playing && !reduce) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedOpacity(
        opacity: widget.playing ? 1 : 0.4,
        duration: HamishMotion.durationFor(context, HamishMotion.small),
        curve: HamishMotion.enterCurve,
        child: SizedBox(
          height: widget.height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (BuildContext context, Widget? child) {
              final double phase = _controller.value * math.pi * 2;
              return Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < widget.bars; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 3),
                    _bar(i, phase),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _bar(int index, double phase) {
    // موجتان متداخلتان بترددين مختلفين لكل عمود حتى لا
    // تتحرك الأعمدة كتلة واحدة مملة، وسكونها عند الإيقاف
    // ارتفاع أدنى موحد ينساب إليه المشهد كله.
    final double wave = widget.playing
        ? 0.5 +
            0.32 * math.sin(phase * 2 + index * 1.35) +
            0.18 * math.sin(phase * 3.7 + index * 2.1)
        : 0.16;
    final double fraction = wave.clamp(0.12, 1.0);
    return AnimatedContainer(
      duration: HamishMotion.durationFor(
        context,
        widget.playing ? const Duration(milliseconds: 90) : HamishMotion.small,
      ),
      curve: HamishMotion.enterCurve,
      width: 4,
      height: widget.height * fraction,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[AppColors.mosque, AppColors.gold],
        ),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

/// صورة الشيخ في لوح المشغل بحلقة نور تنبض حولها أثناء
/// التلاوة وتسكن عند الإيقاف، كنبض الصوت نفسه.
class _PulsingPortrait extends StatefulWidget {
  const _PulsingPortrait({required this.request, required this.playing});

  final AudioTrackRequest request;
  final bool playing;

  @override
  State<_PulsingPortrait> createState() => _PulsingPortraitState();
}

class _PulsingPortraitState extends State<_PulsingPortrait>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_PulsingPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    if (widget.playing && !reduce) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 104,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (BuildContext context, Widget? child) {
          final double t = widget.playing ? _controller.value : 0;
          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              for (final double offset in const <double>[0, 0.5])
                Builder(
                  builder: (BuildContext context) {
                    final double wave = (t + offset) % 1.0;
                    return Opacity(
                      opacity: widget.playing ? (1 - wave) * 0.45 : 0,
                      child: Container(
                        width: 76 + 26 * wave,
                        height: 76 + 26 * wave,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.gold,
                            width: 2,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              child!,
            ],
          );
        },
        child: _Portrait(request: widget.request, size: 72),
      ),
    );
  }
}
