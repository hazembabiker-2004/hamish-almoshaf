/// بطاقة «تنزيل سور قارئ كاملة» الجاهزة للإدراج في
/// الإعدادات: تختار قارئاً من الكتالوج كله أو تفتح على آخر
/// قارئ استعمل، وتبدأ تنزيل سوره كلها إلى تخزين الهاتف
/// العام أو توقفه مؤقتاً وتستأنفه من حيث وقف، بتقدم حي
/// للكل وللسورة الجارية وعلامة اكتمال ناعمة.
///
/// العمل نفسه في [DownloadAllSurahsController] الواحد،
/// فالبطاقة وصفحة القارئ تريان العمل ذاته، وإغلاق
/// الإعدادات لا يوقف التنزيل. المنزّلة أصلاً تتخطى وتظهر
/// منزّلة بحجمها، والاستئناف يكمل الناقصة وحدها.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/download_all_surahs.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// رقم معزول الاتجاه فلا ينعكس ترتيبه داخل نص عربي،
/// للنسب والأعداد المركبة وحدها.
String _isolated(String value) => '\u2066$value\u2069';

/// شريط تقدم يتحرك بنعومة بين قيمه فلا يقفز مع كل لقطة،
/// وبلا نسبة معلومة ينساب مقطع منه ذهاباً وإياباً حتى
/// تعرف النسبة. تستعمله البطاقة وصفحة القارئ وصفوف سورها.
class SmoothDownloadProgressBar extends StatelessWidget {
  const SmoothDownloadProgressBar({
    super.key,
    required this.fraction,
    this.height = 10,
  });

  /// التقدم 0..1، أو `null` إن لم يعرف الحجم الكلي بعد.
  final double? fraction;
  final double height;

  @override
  Widget build(BuildContext context) {
    final double? value = fraction?.clamp(0, 1).toDouble();
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        color: AppColors.mist,
        child: value == null
            ? _IndeterminateSegment(height: height)
            : TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: value),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double animated, Widget? _) {
                  return FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: animated <= 0 ? 0.001 : animated,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[
                            AppColors.mosque,
                            AppColors.goldDark,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(height),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _IndeterminateSegment extends StatefulWidget {
  const _IndeterminateSegment({required this.height});

  final double height;

  @override
  State<_IndeterminateSegment> createState() => _IndeterminateSegmentState();
}

class _IndeterminateSegmentState extends State<_IndeterminateSegment>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double segment = constraints.maxWidth * 0.35;
        return AnimatedBuilder(
          animation: _controller,
          builder: (BuildContext context, Widget? _) {
            final double t = Curves.easeInOut.transform(_controller.value);
            return Stack(
              children: <Widget>[
                PositionedDirectional(
                  start: (constraints.maxWidth - segment) * t,
                  width: segment,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[AppColors.mosque, AppColors.goldDark],
                      ),
                      borderRadius: BorderRadius.circular(widget.height),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// بطاقة تنزيل سور قارئ كاملة، تدرج في الإعدادات كما هي.
///
/// بلا [audioGateway] تنشئ بوابتها الحقيقية بنفسها؛ تمرير
/// بوابة الهيكل المشتركة أولى حتى تتزامن حالات التنزيل
/// مع صفحة القراء لحظة بلحظة. بلا [initialReciter] تفتح
/// على عمل تنزيل الكل الجاري أو الموقوف إن وجد، وإلا آخر
/// قارئ اختير لها، وإلا القارئ المشغّل الآن، وإلا أول
/// مصحف كامل في الكتالوج.
class DownloadAllSurahsCard extends StatefulWidget {
  const DownloadAllSurahsCard({
    super.key,
    this.audioGateway,
    this.initialReciter,
    this.onReciterChanged,
  });

  /// بوابة الصوت المشتركة إن مررها المنسق، وإلا أنشأت
  /// البطاقة بوابتها وحررتها عند إغلاقها ما لم يكن عمل
  /// تنزيل الكل جارياً أو موقوفاً عليها.
  final ReciterAudioGateway? audioGateway;

  /// قارئ تفتح عليه البطاقة بعينه، كآخر قارئ استعمله
  /// المستخدم إن عرفه المنسق.
  final Reciter? initialReciter;

  /// يعلم المنسق باختيار قارئ جديد من منتقي البطاقة.
  final void Function(Reciter reciter)? onReciterChanged;

  @override
  State<DownloadAllSurahsCard> createState() => _DownloadAllSurahsCardState();
}

class _DownloadAllSurahsCardState extends State<DownloadAllSurahsCard> {
  final DownloadAllSurahsController _controller =
      DownloadAllSurahsController.instance;
  late ReciterAudioGateway _gateway;
  CoreReciterAudioGateway? _ownedGateway;
  late Reciter _selected;
  bool _userPicked = false;

  static bool _downloadable(Reciter reciter) =>
      reciter.downloadAllowed && reciter.playableSurahs.isNotEmpty;

  Reciter _resolveInitial() {
    final Reciter? initial = widget.initialReciter;
    if (initial != null && _downloadable(initial)) {
      return initial;
    }
    final String? jobId = _controller.state.value.reciterId;
    if (jobId != null) {
      final Reciter? jobReciter = reciterById(jobId);
      if (jobReciter != null && _downloadable(jobReciter)) {
        return jobReciter;
      }
    }
    final String? playingId = _gateway.playbackState.value.request?.reciterId;
    if (playingId != null) {
      final Reciter? playing = reciterById(playingId);
      if (playing != null && _downloadable(playing)) {
        return playing;
      }
    }
    for (final Reciter reciter in kAllReciters) {
      if (reciter.completeMushaf && _downloadable(reciter)) {
        return reciter;
      }
    }
    return kAllReciters.firstWhere(_downloadable);
  }

  @override
  void initState() {
    super.initState();
    _gateway =
        widget.audioGateway ?? (_ownedGateway = CoreReciterAudioGateway());
    _selected = _resolveInitial();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshSelected();
      unawaited(_openOnLastChosen());
    });
  }

  @override
  void didUpdateWidget(DownloadAllSurahsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ReciterAudioGateway? next = widget.audioGateway;
    if (next != null && !identical(next, _gateway)) {
      _gateway = next;
      _refreshSelected();
    }
  }

  @override
  void dispose() {
    final CoreReciterAudioGateway? owned = _ownedGateway;
    if (owned != null && !_controller.usesGateway(owned)) {
      owned.dispose();
    }
    super.dispose();
  }

  /// آخر قارئ اختير للبطاقة في جلسة سابقة يفتح عليه، ما
  /// لم يمرر المنسق قارئاً أو يختر المستخدم أو يجر عمل.
  Future<void> _openOnLastChosen() async {
    if (widget.initialReciter != null || _controller.state.value.isActive) {
      return;
    }
    final String? lastId =
        await DownloadAllSurahsController.loadLastReciterId();
    if (!mounted || _userPicked || lastId == null || lastId == _selected.id) {
      return;
    }
    final Reciter? last = reciterById(lastId);
    if (last == null || !_downloadable(last)) {
      return;
    }
    setState(() => _selected = last);
    _refreshSelected();
  }

  void _refreshSelected() {
    final ReciterAudioGateway gateway = _gateway;
    if (gateway is ReciterDownloadManager) {
      unawaited(
        (gateway as ReciterDownloadManager).refreshDownloadedStates(
          _selected.playableSurahs.map(
            (int surah) => AudioTrackRequest.forReciter(_selected, surah),
          ),
        ),
      );
    }
  }

  Future<void> _pickReciter() async {
    final Reciter? picked = await showModalBottomSheet<Reciter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) =>
          _ReciterPickerSheet(selectedId: _selected.id),
    );
    if (picked == null || !mounted || picked.id == _selected.id) {
      return;
    }
    setState(() {
      _selected = picked;
      _userPicked = true;
    });
    unawaited(DownloadAllSurahsController.saveLastReciterId(picked.id));
    widget.onReciterChanged?.call(picked);
    _refreshSelected();
  }

  void _start() {
    unawaited(
      _controller.startOrResume(gateway: _gateway, reciter: _selected),
    );
  }

  void _resumeOther(String reciterId) {
    final Reciter? other = reciterById(reciterId);
    if (other == null) {
      return;
    }
    setState(() {
      _selected = other;
      _userPicked = true;
    });
    _refreshSelected();
    unawaited(_controller.resume(gateway: _gateway, reciter: other));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<DownloadAllSurahsState>(
      valueListenable: _controller.state,
      builder: (BuildContext context, DownloadAllSurahsState job, Widget? _) {
        return ValueListenableBuilder<Map<String, AudioDownloadState>>(
          valueListenable: _gateway.downloadStates,
          builder: (
            BuildContext context,
            Map<String, AudioDownloadState> downloads,
            Widget? _,
          ) {
            return _buildCard(job, downloads);
          },
        );
      },
    );
  }

  Widget _buildCard(
    DownloadAllSurahsState job,
    Map<String, AudioDownloadState> downloads,
  ) {
    final ReciterDownloadSummary summary =
        summarizeReciterDownloads(_selected, downloads);
    final bool jobForSelected = job.isFor(_selected.id);
    final DownloadAllSurahsStatus status =
        jobForSelected ? job.status : DownloadAllSurahsStatus.idle;
    final bool complete =
        summary.allDownloaded || status == DownloadAllSurahsStatus.completed;
    final int total = summary.totalSurahs;
    final int downloaded = summary.downloadedCount;
    final double overallFraction =
        jobForSelected ? job.overallFraction : summary.fraction;
    final int percent = (overallFraction * 100).round();
    final int? estimated = summary.estimatedTotalBytes;
    final bool otherJob = job.reciterId != null &&
        !jobForSelected &&
        (job.isActive || job.status == DownloadAllSurahsStatus.paused);
    final String? message = jobForSelected
        ? job.message
        : complete
            ? 'سوره كلها منزّلة على هاتفك، تسمعها بلا اتصال.'
            : summary.checkingCount > 0 && downloaded == 0
                ? 'جارٍ فحص السور المنزّلة على هاتفك…'
                : downloaded > 0
                    ? 'المنزّلة محفوظة على هاتفك؛ الاستئناف يكمل '
                        'الناقصة وحدها ولا يعيد المنزّلة.'
                    : null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(
          color: complete ? AppColors.mosque : AppColors.gold,
          width: complete ? 1.8 : 1.2,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _StatusBadge(status: status, complete: complete),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'تنزيل سور قارئ كاملة',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      'كل سوره إلى مجلد هامش المصحف في موسيقى '
                      'هاتفك، تسمعها بلا اتصال، وتوقف التنزيل '
                      'وتستأنفه من حيث وقف.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.7,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _pickerButton(enabled: !job.isActive),
          if (otherJob) ...<Widget>[
            const SizedBox(height: 10),
            _otherJobBanner(job),
          ],
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: percent.toDouble()),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double animated, Widget? _) {
                  return Text(
                    _isolated('${animated.round()}٪'),
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 30,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  );
                },
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '$downloaded من $total سورة على هاتفك'
                    '${summary.downloadedBytes > 0 ? ' · ${formatDownloadSize(summary.downloadedBytes)}' : ''}'
                    '${estimated != null && !complete ? ' · الكلي تقريباً ${formatDownloadSize(estimated)}' : ''}',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14.5,
                      height: 1.6,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SmoothDownloadProgressBar(fraction: overallFraction, height: 12),
          AnimatedSize(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: AlignmentDirectional.topStart,
            child: _currentSurahLine(job, jobForSelected),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 400),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: Text(
                message,
                key: ValueKey<String>(message),
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                  color: complete ? AppColors.mosque : AppColors.ink,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          _primaryButton(job, status, summary, complete, otherJob),
        ],
      ),
    );
  }

  Widget _pickerButton({required bool enabled}) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'اختيار القارئ، الحالي ${_selected.name} '
          'برواية ${_selected.riwayaLabel}',
      onTap: enabled ? () => unawaited(_pickReciter()) : null,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: enabled ? () => unawaited(_pickReciter()) : null,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: enabled ? AppColors.paperWarm : AppColors.mist,
              border: Border.all(color: AppColors.goldDark, width: 1.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 1.6),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: DrawnPortrait(
                    seed: _selected.portraitSeed,
                    photoAsset: _selected.photoAsset,
                    height: 48,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _selected.name,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      Text(
                        'رواية ${_selected.riwayaLabel} · '
                        '${_selected.completeMushaf ? 'مصحف كامل ${_selected.playableSurahs.length} سورة' : '${_selected.playableSurahs.length} سورة متاحة'}'
                        ' · اضغط لتغيير القارئ',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.6,
                          fontWeight: FontWeight.w600,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                HamishIconView(
                  icon: HamishIcon.chevron,
                  size: 22,
                  color: AppColors.mosque,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _otherJobBanner(DownloadAllSurahsState job) {
    final bool paused = job.status == DownloadAllSurahsStatus.paused;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.mist,
        border: Border.all(color: AppColors.mosque, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              paused
                  ? 'تنزيل سور ${job.reciterName} موقوف مؤقتاً '
                      'عند ${job.downloadedCount} من ${job.totalSurahs} سورة.'
                  : 'جارٍ تنزيل سور ${job.reciterName} الآن: '
                      '${job.downloadedCount} من ${job.totalSurahs} سورة.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.7,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              if (paused) {
                _resumeOther(job.reciterId!);
              } else {
                unawaited(_controller.pause());
              }
            },
            style: TextButton.styleFrom(
              minimumSize: const Size(64, 56),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(paused ? 'استأنفه' : 'أوقفه مؤقتاً'),
          ),
        ],
      ),
    );
  }

  Widget _currentSurahLine(DownloadAllSurahsState job, bool jobForSelected) {
    final bool show = jobForSelected &&
        (job.status == DownloadAllSurahsStatus.running ||
            job.status == DownloadAllSurahsStatus.pausing) &&
        job.currentSurahName != null;
    if (!show) {
      return const SizedBox(width: double.infinity, height: 0);
    }
    final double? fraction = job.currentFraction;
    final int? received = job.currentReceivedBytes;
    final int? totalBytes = job.currentTotalBytes;
    final String size = received != null && totalBytes != null && totalBytes > 0
        ? ' · ${formatDownloadSize(received)} من ${formatDownloadSize(totalBytes)}'
        : '';
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.18),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: Column(
          key: ValueKey<int>(job.currentSurahNumber ?? 0),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'جارٍ تنزيل سورة ${job.currentSurahName}'
              '${fraction == null ? '…' : ' · ${_isolated('${(fraction * 100).round()}٪')}'}'
              '$size',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.7,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
            const SizedBox(height: 6),
            SmoothDownloadProgressBar(fraction: fraction, height: 8),
          ],
        ),
      ),
    );
  }

  Widget _primaryButton(
    DownloadAllSurahsState job,
    DownloadAllSurahsStatus status,
    ReciterDownloadSummary summary,
    bool complete,
    bool otherJob,
  ) {
    final String label;
    final HamishIcon icon;
    final VoidCallback? action;
    if (complete && status != DownloadAllSurahsStatus.running) {
      label = 'سوره كلها منزّلة على هاتفك';
      icon = HamishIcon.check;
      action = null;
    } else if (otherJob && job.isActive) {
      label = 'جارٍ تنزيل سور قارئ آخر…';
      icon = HamishIcon.download;
      action = null;
    } else {
      switch (status) {
        case DownloadAllSurahsStatus.checking:
          label = 'جارٍ فحص المنزّلة على هاتفك…';
          icon = HamishIcon.download;
          action = null;
        case DownloadAllSurahsStatus.running:
          label = 'إيقاف التنزيل مؤقتاً';
          icon = HamishIcon.pause;
          action = () => unawaited(_controller.pause());
        case DownloadAllSurahsStatus.pausing:
          label = 'جارٍ إيقاف التنزيل…';
          icon = HamishIcon.pause;
          action = null;
        case DownloadAllSurahsStatus.paused:
          label = 'استئناف تنزيل سوره كلها';
          icon = HamishIcon.download;
          action = _start;
        case DownloadAllSurahsStatus.completedWithFailures:
          label = 'إعادة محاولة السور المتعذرة (${job.failedCount})';
          icon = HamishIcon.download;
          action = _start;
        case DownloadAllSurahsStatus.completed:
          label = 'سوره كلها منزّلة على هاتفك';
          icon = HamishIcon.check;
          action = null;
        case DownloadAllSurahsStatus.idle:
          final int remaining = summary.totalSurahs - summary.downloadedCount;
          label = summary.downloadedCount == 0
              ? 'تنزيل سوره كلها (${summary.totalSurahs}) إلى هاتفك'
              : 'استئناف تنزيل الباقي ($remaining سورة)';
          icon = HamishIcon.download;
          action = _start;
      }
    }
    return Semantics(
      button: true,
      enabled: action != null,
      label: label,
      onTap: action,
      child: ExcludeSemantics(
        child: FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(60),
            backgroundColor: AppColors.mosque,
            foregroundColor: AppColors.paper,
            disabledBackgroundColor: AppColors.mist,
            disabledForegroundColor: AppColors.mosqueDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
                  child: child,
                ),
              );
            },
            child: Row(
              key: ValueKey<String>(label),
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                HamishIconView(
                  icon: icon,
                  size: 24,
                  color:
                      action == null ? AppColors.mosqueDark : AppColors.paper,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w800,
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

/// شارة حالة البطاقة: تنزيل أو إيقاف أو علامة اكتمال تكبر
/// بنعومة عند وصولها، بلا قفز ولا وميض.
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.complete});

  final DownloadAllSurahsStatus status;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final HamishIcon icon = complete
        ? HamishIcon.check
        : status == DownloadAllSurahsStatus.paused ||
                status == DownloadAllSurahsStatus.pausing
            ? HamishIcon.pause
            : HamishIcon.download;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: complete ? AppColors.mosque : AppColors.mist,
        border: Border.all(
          color: complete ? AppColors.mosque : AppColors.gold,
          width: 1.6,
        ),
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (Widget child, Animation<double> animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(scale: animation, child: child),
          );
        },
        child: HamishIconView(
          key: ValueKey<HamishIcon>(icon),
          icon: icon,
          size: 28,
          color: complete ? AppColors.paper : AppColors.mosque,
        ),
      ),
    );
  }
}

/// منتقي قارئ البطاقة: بحث فوري في كتالوج المصاحف القابلة
/// للتنزيل كلها، والسودانيون أولاً كما في صفحة القراء.
class _ReciterPickerSheet extends StatefulWidget {
  const _ReciterPickerSheet({required this.selectedId});

  final String selectedId;

  @override
  State<_ReciterPickerSheet> createState() => _ReciterPickerSheetState();
}

class _ReciterPickerSheetState extends State<_ReciterPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  static final List<Reciter> _downloadableReciters = <Reciter>[
    for (final Reciter reciter in kAllReciters)
      if (reciter.downloadAllowed && reciter.playableSurahs.isNotEmpty) reciter,
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Reciter> get _filtered {
    final String query = _query.trim();
    if (query.isEmpty) {
      return _downloadableReciters;
    }
    final String key = reciterSheikhKey(query);
    return <Reciter>[
      for (final Reciter reciter in _downloadableReciters)
        if (reciterSheikhKey(reciter.name).contains(key) ||
            reciter.name.contains(query) ||
            reciter.riwayaLabel.contains(query))
          reciter,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.86;
    final List<Reciter> reciters = _filtered;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'اختر القارئ',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 25,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              Text(
                'تنزّل سوره المتاحة كلها إلى هاتفك، والمنزّلة '
                'أصلاً تتخطى ولا تعاد.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.7,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: (String value) => setState(() => _query = value),
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم القارئ أو الرواية',
                  hintStyle: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    color: AppColors.goldDark,
                  ),
                  prefixIcon: HamishIconView(
                    icon: HamishIcon.search,
                    size: 22,
                    color: AppColors.mosque,
                  ),
                  filled: true,
                  fillColor: AppColors.paperWarm,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.gold),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.gold),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: AppColors.mosque, width: 1.6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: reciters.isEmpty
                    ? Center(
                        child: Text(
                          'لا قارئ بهذا الاسم.',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: reciters.length,
                        itemBuilder: (BuildContext context, int index) {
                          return _pickerRow(reciters[index]);
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pickerRow(Reciter reciter) {
    final bool selected = reciter.id == widget.selectedId;
    return Semantics(
      button: true,
      selected: selected,
      label: '${reciter.name}، رواية ${reciter.riwayaLabel}، '
          '${reciter.playableSurahs.length} سورة',
      onTap: () => Navigator.of(context).pop(reciter),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => Navigator.of(context).pop(reciter),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.mist : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosque : AppColors.gold,
                width: selected ? 1.6 : 1,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 1.4),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: DrawnPortrait(
                    seed: reciter.portraitSeed,
                    photoAsset: reciter.photoAsset,
                    height: 48,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        reciter.name,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 19,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      Text(
                        'رواية ${reciter.riwayaLabel} · '
                        '${reciter.completeMushaf ? 'مصحف كامل ${reciter.playableSurahs.length} سورة' : '${reciter.playableSurahs.length} سورة متاحة'}',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 13.5,
                          height: 1.6,
                          fontWeight: FontWeight.w600,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 24,
                    color: AppColors.mosque,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
