/// منتقي صوت الأذكار: ثلاث دوائر مميزة لا أيقونة واحدة
/// مكررة — محمد جمعة بمدالية خضراء ومئذنة، وحمد الدريهم
/// بمدالية ذهبية ومصحف، ونطق الهاتف بمدالية ضبابية وهاتف —
/// وضغط أي دائرة يختارها ويعاينها فوراً بذكر قصير مع
/// موجات صوت متحركة عليها. لا نصوص حقوق طويلة هنا (مكانها
/// الإعدادات)، سطر نسبة عربي قصير فقط. وتنزيل تسجيلات من
/// يسمح مصدره وحده بتقدم حي دائري وإيقاف مؤقت واستئناف
/// وإلغاء وعلامة اكتمال ناعمة.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciter_player.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciters.dart';

class AdhkarReciterPicker extends StatelessWidget {
  const AdhkarReciterPicker({
    super.key,
    required this.controller,
    this.onChoosePhone,
  });

  final AdhkarReciterController controller;

  /// اختيار نطق الهاتف: الشاشة توقف القارئ وتعاين متحدث
  /// النطق المختار فوراً، فتسمع الدائرة كما تسمع القارئ.
  final VoidCallback? onChoosePhone;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (BuildContext context, Widget? child) {
        final AdhkarReciter? selected = controller.selectedReciter;
        final bool previewing = controller.playingDhikrId == -2;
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
                'من يقرأ لك الأذكار؟',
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
                previewing && selected != null
                    ? 'تسمع الآن ${selected.name}… اضغط دائرته '
                        'مرة أخرى لإعادة المعاينة'
                    : 'اضغط أي دائرة فتسمع صوتها فوراً ويصير '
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final AdhkarReciter reciter in kAdhkarReciters)
                    Expanded(
                      child: _VoiceCircle(
                        name: reciter.name,
                        detail: 'يقرأ ${adhkarDigits(reciter.coveredCount)} '
                            'من ${adhkarDigits(96)} ذكراً',
                        icon: reciter.id == 'muhammad-jumah'
                            ? HamishIcon.minaret
                            : HamishIcon.mushaf,
                        gradient: reciter.id == 'muhammad-jumah'
                            ? const <Color>[
                                Color(0xFF2E7D5B),
                                Color(0xFF0E3B2A),
                              ]
                            : const <Color>[
                                Color(0xFFC9A44C),
                                Color(0xFF7A5A16),
                              ],
                        selected: selected?.id == reciter.id,
                        sounding: previewing && selected?.id == reciter.id,
                        semanticsLabel: 'اختر القارئ ${reciter.name} '
                            'للأذكار واسمع معاينته، يغطي '
                            '${adhkarDigits(reciter.coveredCount)} من '
                            '${adhkarDigits(96)} ذكراً',
                        onTap: () =>
                            unawaited(controller.selectReciter(reciter)),
                      ),
                    ),
                  Expanded(
                    child: _VoiceCircle(
                      name: 'نطق الهاتف',
                      detail: 'متحدثون تختارهم أسفلاً',
                      materialIcon: Icons.phone_android_outlined,
                      gradient: const <Color>[
                        Color(0xFF5B7A8C),
                        Color(0xFF2C4552),
                      ],
                      selected: selected == null,
                      sounding: false,
                      semanticsLabel: 'اختر متحدثي نطق الهاتف '
                          'للأذكار واسمع معاينة متحدثك',
                      onTap: () {
                        if (onChoosePhone != null) {
                          onChoosePhone!();
                        } else {
                          unawaited(controller.selectReciter(null));
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: HamishMotion.durationFor(context, HamishMotion.small),
                switchInCurve: HamishMotion.enterCurve,
                switchOutCurve: HamishMotion.exitCurve,
                child: _selectedPanel(context, selected),
              ),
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
                      color: controller.downloadJustCompleted
                          ? AppColors.mosque
                          : AppColors.clay,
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

  /// ما تحت الدوائر بحسب المختار: سطر نسبة عربي قصير فقط،
  /// وتنزيل تفاعلي لمن يسمح مصدره، وإلا بيان قصير أن
  /// الاستماع داخل التطبيق وأن الباقي بنطق الهاتف.
  Widget _selectedPanel(BuildContext context, AdhkarReciter? selected) {
    if (selected == null) {
      return Text(
        'صوتك الآن نطق هاتفك العربي — اختر متحدثك في '
        'الخطوة التالية أسفلاً.',
        key: const ValueKey<String>('phone'),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14,
          height: 1.7,
          fontWeight: FontWeight.w700,
          color: AppColors.mosqueDark,
        ),
      );
    }
    final String attributionLine = selected.id == 'muhammad-jumah'
        ? 'تسجيلات محمد جمعة من OpenDua'
        : 'قراءة حمد الدريهم من موقع حصن المسلم';
    return Column(
      key: ValueKey<String>(selected.id),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '$attributionLine · ما لا تسجيل له عنده يقرأ بنطق هاتفك',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 13.5,
            height: 1.7,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 12),
        if (selected.downloadAllowed)
          _DownloadPanel(controller: controller, reciter: selected)
        else
          const _InfoChip(
            icon: Icons.headphones_outlined,
            text: 'استماع داخل التطبيق فقط، بلا تنزيل',
          ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, size: 22, color: AppColors.mosqueDark),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// لوح التنزيل التفاعلي: حلقة تقدم حية بنسبة مئوية عربية
/// في وسطها تنساب بلا قفز، وعدّ الملفات، وزرا إيقاف مؤقت
/// وإلغاء بنظام واحد، واستئناف من المكان نفسه، وعلامة
/// اكتمال ناعمة تكبر وتستقر عند النجاح الكامل.
class _DownloadPanel extends StatelessWidget {
  const _DownloadPanel({required this.controller, required this.reciter});

  final AdhkarReciterController controller;
  final AdhkarReciter reciter;

  @override
  Widget build(BuildContext context) {
    final int total = reciter.distinctRefs.length;
    final int downloaded = controller.downloadedCount;
    final bool complete = downloaded >= total && total > 0;

    if (controller.downloading) {
      final bool paused = controller.downloadPaused;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: 0,
                end: controller.downloadFraction,
              ),
              duration:
                  HamishMotion.durationFor(context, HamishMotion.progress),
              curve: HamishMotion.enterCurve,
              builder: (BuildContext context, double value, Widget? child) {
                return SizedBox(
                  width: 132,
                  height: 132,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: value <= 0 ? null : value,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          backgroundColor: AppColors.mist,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            paused ? AppColors.goldDark : AppColors.mosque,
                          ),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${adhkarDigits((value * 100).round())}٪',
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 30,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                          Text(
                            paused ? 'موقوف مؤقتاً' : 'جارٍ التنزيل',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            label: 'تنزيل تسجيلات ${reciter.name}: '
                '${adhkarDigits(controller.downloadDone)} من '
                '${adhkarDigits(controller.downloadTotal)}'
                '${paused ? '، موقوف مؤقتاً' : ''}',
            child: ExcludeSemantics(
              child: Text(
                'نزّلنا ${adhkarDigits(controller.downloadDone)} من '
                '${adhkarDigits(controller.downloadTotal)} تسجيلاً'
                '${paused ? ' — موقوف مؤقتاً، استأنف متى شئت' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: _DownloadButton(
                  icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  label: paused ? 'استأنف التنزيل' : 'إيقاف مؤقت',
                  filled: true,
                  onPressed: paused
                      ? controller.resumeDownload
                      : controller.pauseDownload,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DownloadButton(
                  icon: Icons.close_rounded,
                  label: 'إلغاء التنزيل',
                  filled: false,
                  danger: true,
                  onPressed: controller.cancelDownload,
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (complete) ...<Widget>[
          Center(
              child:
                  _CompletionSeal(animate: controller.downloadJustCompleted)),
          const SizedBox(height: 10),
          Text(
            'تسجيلات ${reciter.name} على هاتفك كاملة '
            '(${adhkarDigits(downloaded)} من ${adhkarDigits(total)})، '
            'تعمل بلا إنترنت',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              height: 1.7,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
        ] else
          _DownloadButton(
            icon: Icons.download_rounded,
            label: downloaded == 0
                ? 'نزّل تسجيلات ${reciter.name} للاستماع بلا إنترنت'
                : 'أكمل التنزيل — نزل ${adhkarDigits(downloaded)} '
                    'من ${adhkarDigits(total)}',
            filled: true,
            onPressed: () => unawaited(controller.downloadAll()),
          ),
        if (downloaded > 0) ...<Widget>[
          const SizedBox(height: 10),
          _DownloadButton(
            icon: Icons.delete_outline_rounded,
            label: 'احذف التسجيلات المنزلة من هاتفي',
            filled: false,
            danger: true,
            onPressed: () => unawaited(controller.deleteDownloads()),
          ),
        ],
      ],
    );
  }
}

/// زر تنزيل بنظام واحد: ارتفاع واحد وخط واحد وأيقونة بجانب
/// الاسم، ممتلئ للفعل الرئيسي ومفرّغ لما سواه.
class _DownloadButton extends StatelessWidget {
  const _DownloadButton({
    required this.icon,
    required this.label,
    required this.filled,
    required this.onPressed,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final bool filled;
  final bool danger;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ButtonStyle style = filled
        ? FilledButton.styleFrom(
            backgroundColor: AppColors.mosque,
            foregroundColor: AppColors.paper,
            minimumSize: const Size.fromHeight(60),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: danger ? AppColors.clay : AppColors.mosqueDark,
            side: BorderSide(
              color: danger ? AppColors.clay : AppColors.mosque,
              width: 1.4,
            ),
            minimumSize: const Size.fromHeight(60),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          );
    final Widget child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 22),
        const SizedBox(width: 8),
        Flexible(
          child: Text(label, textAlign: TextAlign.center),
        ),
      ],
    );
    return HamishPressable(
      haptic: true,
      child: filled
          ? FilledButton(onPressed: onPressed, style: style, child: child)
          : OutlinedButton(
              onPressed: onPressed,
              style: style,
              child: child,
            ),
    );
  }
}

/// علامة اكتمال ناعمة: ختم أخضر بحلقة ذهبية وعلامة صح
/// يكبر من صغير ويستقر بمنحنى الهامش، بلا ارتداد.
class _CompletionSeal extends StatelessWidget {
  const _CompletionSeal({required this.animate});

  final bool animate;

  @override
  Widget build(BuildContext context) {
    final Widget seal = Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF2E7D5B), Color(0xFF0E3B2A)],
        ),
        border: Border.all(color: AppColors.gold, width: 3),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.mosque.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(
        child: HamishIconView(
          icon: HamishIcon.check,
          size: 38,
          color: AppColors.paperWarm,
        ),
      ),
    );
    if (!animate) {
      return seal;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: HamishMotion.durationFor(context, HamishMotion.overlap),
      curve: HamishMotion.enterCurve,
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
        );
      },
      child: seal,
    );
  }
}

/// دائرة صوت واحدة مميزة بلونها ورمزها: مدالية متدرجة
/// بحلقة ذهبية، والمختارة حلقتها أسمك وعليها علامة اختيار،
/// والجارية معاينتها موجات صوت متحركة تحت رمزها وزر
/// تشغيل صغير على حافتها يدل أن الضغط يسمعك.
class _VoiceCircle extends StatelessWidget {
  const _VoiceCircle({
    required this.name,
    required this.detail,
    required this.gradient,
    required this.selected,
    required this.sounding,
    required this.semanticsLabel,
    required this.onTap,
    this.icon,
    this.materialIcon,
  });

  final String name;
  final String detail;
  final List<Color> gradient;
  final bool selected;
  final bool sounding;
  final String semanticsLabel;
  final VoidCallback onTap;
  final HamishIcon? icon;
  final IconData? materialIcon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      onTap: onTap,
      child: ExcludeSemantics(
        child: HamishPressable(
          haptic: true,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            splashColor: AppColors.mist.withValues(alpha: 0.55),
            highlightColor: AppColors.mist.withValues(alpha: 0.35),
            child: Column(
              children: <Widget>[
                AnimatedScale(
                  scale: selected ? 1.07 : 1,
                  duration:
                      HamishMotion.durationFor(context, HamishMotion.small),
                  curve: HamishMotion.enterCurve,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        width: 84,
                        height: 84,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: gradient,
                          ),
                          border: Border.all(
                            color: selected ? AppColors.mosque : AppColors.gold,
                            width: selected ? 3.4 : 2.2,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: gradient.last.withValues(alpha: 0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  AppColors.paperWarm.withValues(alpha: 0.55),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              if (icon != null)
                                HamishIconView(
                                  icon: icon!,
                                  size: 34,
                                  color: AppColors.paperWarm,
                                )
                              else
                                Icon(
                                  materialIcon,
                                  size: 34,
                                  color: AppColors.paperWarm,
                                ),
                              const SizedBox(height: 3),
                              _SoundBars(active: sounding),
                            ],
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: -2,
                        bottom: -2,
                        child: AnimatedSwitcher(
                          duration: HamishMotion.durationFor(
                            context,
                            HamishMotion.small,
                          ),
                          switchInCurve: HamishMotion.enterCurve,
                          switchOutCurve: HamishMotion.exitCurve,
                          child: Container(
                            key: ValueKey<bool>(selected),
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected
                                  ? AppColors.mosque
                                  : AppColors.paperWarm,
                              border: Border.all(
                                color: AppColors.gold,
                                width: 1.6,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: AppColors.ink.withValues(alpha: 0.18),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Center(
                              child: HamishIconView(
                                icon: selected
                                    ? HamishIcon.check
                                    : HamishIcon.play,
                                size: 16,
                                color: selected
                                    ? AppColors.paperWarm
                                    : AppColors.mosqueDark,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 17.5,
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
      ),
    );
  }
}

/// موجات صوت صغيرة تحت رمز الدائرة: ساكنة قصيرة، وتتموج
/// بسلاسة أثناء المعاينة فيعرف المستخدم أي صوت يعمل.
class _SoundBars extends StatefulWidget {
  const _SoundBars({required this.active});

  final bool active;

  @override
  State<_SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<_SoundBars>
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
  void didUpdateWidget(_SoundBars oldWidget) {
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
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            for (int i = 0; i < 5; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 3),
              Container(
                width: 3.5,
                height: widget.active
                    ? 6 +
                        9 *
                            (0.5 +
                                0.5 *
                                    math.sin(
                                      _controller.value * math.pi * 2 +
                                          i * 1.15,
                                    ))
                    : 5,
                decoration: BoxDecoration(
                  color: AppColors.paperWarm
                      .withValues(alpha: widget.active ? 0.95 : 0.55),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
