import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// صفحة الشيخ تفتح من الأسفل: دائرة صورته واسمه، ورواياته
/// كلها للاختيار إن تعددت، وسور الرواية المختارة المتاحة
/// فعلاً في مصدرها، وتشغيل وتنزيل ومفضلة لكل رواية مربوطة
/// ببوابة الصوت وحالة مشغلها الواحدة. من حقوقه بث فقط زر
/// تنزيله معطّل وسببه مكتوب. كل من في الكتالوج له صوت يعمل.
class ReciterSheet extends StatefulWidget {
  const ReciterSheet({
    super.key,
    required this.reciter,
    required this.audioGateway,
    this.favorite = false,
    this.onToggleFavorite,
    this.mushafs,
    this.isFavorite,
    this.onToggleFavoriteFor,
  });

  /// المصحف الممثّل للشيخ، وهو الرواية المختارة أولاً.
  final Reciter reciter;

  /// مصاحف الشيخ كلها بترتيب الكتالوج؛ غيابها أو مصحف واحد
  /// يعني رواية واحدة فلا يظهر اختيار.
  final List<Reciter>? mushafs;
  final ReciterAudioGateway audioGateway;

  /// مفضلة الرواية الواحدة عند غياب [isFavorite].
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  /// مفضلة كل رواية بعينها وتبديلها، فتبقى مفضلة المستخدم
  /// المحفوظة لكل مصحف كما هي بعد توحيد الشيخ.
  final bool Function(Reciter mushaf)? isFavorite;
  final void Function(Reciter mushaf)? onToggleFavoriteFor;

  @override
  State<ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends State<ReciterSheet> {
  late Reciter _selected = widget.reciter;
  late bool _favorite = widget.favorite;
  bool _downloadingAll = false;
  String? _downloadAllMessage;

  Reciter get reciter => _selected;
  ReciterAudioGateway get audioGateway => widget.audioGateway;

  List<Reciter> get _mushafs => widget.mushafs ?? <Reciter>[widget.reciter];

  bool get _isFavorite => widget.isFavorite?.call(_selected) ?? _favorite;

  String? get _photoAsset {
    for (final Reciter mushaf in _mushafs) {
      if (mushaf.photoAsset != null) {
        return mushaf.photoAsset;
      }
    }
    return null;
  }

  AudioTrackRequest _request(int surahNumber) =>
      AudioTrackRequest.forReciter(reciter, surahNumber);

  Future<void> _togglePlay(
    AudioTrackRequest request,
    AudioPlaybackState state,
  ) async {
    if (state.isCurrent(request) && state.isPlaying) {
      await audioGateway.pause();
    } else if (state.isCurrent(request) && state.isPaused) {
      await audioGateway.resume();
    } else {
      await audioGateway.play(request);
    }
  }

  void _toggleFavorite() {
    if (widget.onToggleFavoriteFor != null) {
      // المفضلة بيد الشاشة الأم فتتحدث حلقة البطاقة معها،
      // وإعادة البناء هنا تقرأ حالتها الجديدة للرواية.
      widget.onToggleFavoriteFor!(_selected);
      setState(() {});
    } else {
      setState(() => _favorite = !_favorite);
      widget.onToggleFavorite?.call();
    }
  }

  /// تنزيل سور الرواية المختارة كلها تباعاً إلى ذاكرة
  /// الهاتف العامة، لمن سمح مصدره وحده. المنزّلة
  /// والجارية تتجاوز، وخطأ سورة لا يوقف الباقي.
  Future<void> _downloadAll() async {
    if (_downloadingAll || !reciter.downloadAllowed) {
      return;
    }
    setState(() {
      _downloadingAll = true;
      _downloadAllMessage = null;
    });
    int done = 0;
    int failed = 0;
    for (final int surah in reciter.playableSurahs) {
      if (!mounted) {
        return;
      }
      final AudioTrackRequest request = _request(surah);
      final AudioDownloadState state =
          audioGateway.downloadStates.value[request.key] ??
              const AudioDownloadState.notDownloaded();
      if (state.status == AudioDownloadStatus.downloaded ||
          state.status == AudioDownloadStatus.downloading) {
        done++;
        continue;
      }
      await audioGateway.download(request);
      final AudioDownloadState after =
          audioGateway.downloadStates.value[request.key] ??
              const AudioDownloadState.notDownloaded();
      if (after.status == AudioDownloadStatus.downloaded) {
        done++;
      } else {
        failed++;
      }
      if (mounted) {
        setState(() {
          _downloadAllMessage =
              'نزّلت $done من ${reciter.playableSurahs.length} سورة'
              '${failed == 0 ? '' : '، وتعذرت $failed'}…';
        });
      }
    }
    if (mounted) {
      setState(() {
        _downloadingAll = false;
        _downloadAllMessage = failed == 0
            ? 'اكتمل تنزيل سوره كلها ($done) في Music/هامش المصحف.'
            : 'نزّلت $done سورة وتعذرت $failed، أعد المحاولة '
                'للباقي من أزرار سورها.';
      });
    }
  }

  void _selectMushaf(Reciter mushaf) {
    if (mushaf.id != _selected.id) {
      setState(() => _selected = mushaf);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              Center(
                child: Container(
                  width: 176,
                  height: 176,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[AppColors.paperWarm, AppColors.mist],
                    ),
                    border: Border.all(
                      color: _isFavorite ? AppColors.mosque : AppColors.gold,
                      width: _isFavorite ? 3.2 : 2.4,
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.goldDark.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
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
                    clipBehavior: Clip.antiAlias,
                    child: DrawnPortrait(
                      seed: reciter.portraitSeed,
                      photoAsset: _photoAsset,
                      height: 166,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(
                  widget.reciter.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 27,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              Text(
                reciter.note,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              if (_mushafs.length > 1) ...[
                SectionTitle(title: 'رواياته (${_mushafs.length})'),
                _RiwayaSelector(
                  mushafs: _mushafs,
                  selectedId: _selected.id,
                  onSelect: _selectMushaf,
                ),
              ],
              if (widget.onToggleFavorite != null ||
                  widget.onToggleFavoriteFor != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Semantics(
                    button: true,
                    selected: _isFavorite,
                    label: _isFavorite
                        ? 'إزالة رواية ${reciter.riwayaLabel} '
                            'ل${widget.reciter.name} من المفضلين'
                        : 'جعل رواية ${reciter.riwayaLabel} '
                            'ل${widget.reciter.name} مفضلة',
                    onTap: _toggleFavorite,
                    child: ExcludeSemantics(
                      child: InkWell(
                        onTap: _toggleFavorite,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 56),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _isFavorite
                                ? AppColors.mist
                                : AppColors.paperWarm,
                            border: Border.all(color: AppColors.goldDark),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HamishIconView(
                                icon: HamishIcon.star,
                                size: 28,
                                color: _isFavorite
                                    ? AppColors.goldDark
                                    : AppColors.mosque,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isFavorite ? 'مفضل' : 'فضّله',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                '${reciter.completeMushaf ? 'مصحفه الكامل 114 سورة' : 'تلاواته المختارة ${reciter.playableSurahs.length} سورة'} '
                'برواية ${reciter.riwayaLabel}. مصدر التلاوة: '
                '${reciter.source.label}. ${reciter.rightsNote}',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.ink,
                ),
              ),
              ValueListenableBuilder<AudioPlaybackState>(
                valueListenable: audioGateway.playbackState,
                builder: (context, state, _) {
                  final current = state.request;
                  if (current == null ||
                      current.reciterId != reciter.id ||
                      state.status == AudioPlaybackStatus.idle) {
                    return const SizedBox.shrink();
                  }
                  final text = switch (state.status) {
                    AudioPlaybackStatus.playing =>
                      'يُشغَّل الآن: سورة ${current.surahName}',
                    AudioPlaybackStatus.paused =>
                      'متوقف مؤقتاً: سورة ${current.surahName}',
                    AudioPlaybackStatus.loading =>
                      'جارٍ تجهيز سورة ${current.surahName}',
                    AudioPlaybackStatus.unavailable ||
                    AudioPlaybackStatus.error =>
                      state.message ?? 'تعذر التشغيل الآن',
                    AudioPlaybackStatus.idle => '',
                  };
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosque,
                      ),
                    ),
                  );
                },
              ),
              SectionTitle(
                title: 'سوره المتاحة (${reciter.playableSurahs.length})',
              ),
              if (reciter.downloadAllowed) ...[
                OutlinedButton.icon(
                  onPressed:
                      _downloadingAll ? null : () => unawaited(_downloadAll()),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    side: BorderSide(color: AppColors.gold, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: HamishIconView(
                    icon: HamishIcon.download,
                    size: 24,
                    color: AppColors.mosque,
                  ),
                  label: Text(
                    _downloadingAll
                        ? 'جارٍ تنزيل سوره كلها…'
                        : 'تنزيل سوره كلها (${reciter.playableSurahs.length}) '
                            'إلى ذاكرة الهاتف',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                if (_downloadAllMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _downloadAllMessage!,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14.5,
                      height: 1.8,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ],
              ValueListenableBuilder<AudioPlaybackState>(
                valueListenable: audioGateway.playbackState,
                builder: (context, playback, _) {
                  return ValueListenableBuilder<
                      Map<String, AudioDownloadState>>(
                    valueListenable: audioGateway.downloadStates,
                    builder: (context, downloads, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final surah in reciter.playableSurahs)
                            _SurahPlayRow(
                              name: kSurahNames[surah - 1],
                              playback: playback,
                              request: _request(surah),
                              download: downloads[_request(surah).key] ??
                                  const AudioDownloadState.notDownloaded(),
                              onTogglePlay: () =>
                                  _togglePlay(_request(surah), playback),
                              downloadAllowed: reciter.downloadAllowed,
                              onDownload: () =>
                                  audioGateway.download(_request(surah)),
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    side: BorderSide(color: AppColors.mosque, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إغلاق صفحة القارئ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// اختيار رواية الشيخ: شرائح هادئة بوسم كل رواية وعدد
/// سورها، والمختارة بلون المسجد وعلامة صح. الضغط يبدل
/// السور والتشغيل والتنزيل والمفضلة إلى تلك الرواية.
class _RiwayaSelector extends StatelessWidget {
  const _RiwayaSelector({
    required this.mushafs,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Reciter> mushafs;
  final String selectedId;
  final void Function(Reciter mushaf) onSelect;

  @override
  Widget build(BuildContext context) {
    final List<String> labels = ReciterSheikh(mushafs: mushafs).riwayaLabels;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        for (int i = 0; i < mushafs.length; i++) _chip(mushafs[i], labels[i]),
      ],
    );
  }

  Widget _chip(Reciter mushaf, String label) {
    final bool selected = mushaf.id == selectedId;
    final String surahs = mushaf.completeMushaf
        ? 'مصحف كامل'
        : '${mushaf.playableSurahs.length} سورة';
    return Semantics(
      button: true,
      selected: selected,
      label: 'رواية $label، $surahs',
      onTap: () => onSelect(mushaf),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => onSelect(mushaf),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosque : AppColors.goldDark,
                width: selected ? 1.8 : 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (selected) ...<Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    '$label · $surahs',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      height: 1.5,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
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

class _SurahPlayRow extends StatelessWidget {
  const _SurahPlayRow({
    required this.name,
    required this.request,
    required this.playback,
    required this.download,
    required this.onTogglePlay,
    required this.onDownload,
    required this.downloadAllowed,
  });

  final String name;
  final AudioTrackRequest request;
  final AudioPlaybackState playback;
  final AudioDownloadState download;
  final VoidCallback onTogglePlay;
  final VoidCallback onDownload;

  /// حقوق القارئ: إن منعت التنزيل عطّل زره ووسم «بث فقط».
  final bool downloadAllowed;

  bool get _isCurrent => playback.isCurrent(request);
  bool get _playing => _isCurrent && playback.isPlaying;
  bool get _paused => _isCurrent && playback.isPaused;

  String get _playStatus {
    if (_playing) {
      return 'يُشغَّل الآن';
    }
    if (_paused) {
      return 'متوقف مؤقتاً · اضغط للاستئناف';
    }
    if (_isCurrent && playback.status == AudioPlaybackStatus.loading) {
      return 'جارٍ التجهيز';
    }
    return 'اضغط للتشغيل';
  }

  String get _downloadLabel {
    if (!downloadAllowed) {
      return 'بث فقط';
    }
    return switch (download.status) {
      AudioDownloadStatus.notDownloaded => 'نزّل',
      AudioDownloadStatus.downloading => download.progress == null
          ? 'جارٍ التنزيل'
          : 'جارٍ التنزيل ${(download.progress! * 100).round()}٪',
      AudioDownloadStatus.downloaded => 'منزّلة',
      AudioDownloadStatus.unavailable => 'التنزيل غير متاح بعد',
      AudioDownloadStatus.error => 'تعذر التنزيل · أعد المحاولة',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _playing || _paused ? AppColors.mist : AppColors.paperWarm,
        border: Border.all(
          color: _playing || _paused ? AppColors.mosque : AppColors.gold,
          width: _playing || _paused ? 1.6 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            selected: _playing,
            label: _playing
                ? 'إيقاف سورة $name مؤقتاً'
                : _paused
                    ? 'استئناف سورة $name'
                    : 'تشغيل سورة $name',
            onTap: onTogglePlay,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: onTogglePlay,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 76, minHeight: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HamishIconView(
                        icon: _playing ? HamishIcon.pause : HamishIcon.play,
                        size: 26,
                        color: AppColors.mosque,
                      ),
                      Text(
                        _playing
                            ? 'أوقف'
                            : _paused
                                ? 'استأنف'
                                : 'شغّل',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'سورة $name',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                Text(
                  _playStatus,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            enabled: downloadAllowed &&
                download.status != AudioDownloadStatus.downloading &&
                download.status != AudioDownloadStatus.downloaded,
            selected: download.status == AudioDownloadStatus.downloaded,
            label: downloadAllowed
                ? 'تنزيل سورة $name إلى تخزين الهاتف العام'
                : 'تنزيل سورة $name معطّل: بث فقط، لا تنزيل '
                    'بانتظار إذن صاحب الحق',
            child: ExcludeSemantics(
              child: InkWell(
                onTap: !downloadAllowed ||
                        download.status == AudioDownloadStatus.downloading ||
                        download.status == AudioDownloadStatus.downloaded
                    ? null
                    : onDownload,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints:
                      const BoxConstraints(minWidth: 76, minHeight: 56),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HamishIconView(
                        icon: download.status == AudioDownloadStatus.downloaded
                            ? HamishIcon.check
                            : HamishIcon.download,
                        size: 24,
                        color: downloadAllowed
                            ? AppColors.mosque
                            : AppColors.goldDark,
                      ),
                      Text(
                        _downloadLabel,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
