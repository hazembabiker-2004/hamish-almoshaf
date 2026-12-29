import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// صفحة القارئ تفتح من الأسفل: دائرة صورته واسمه وسوره
/// المتاحة فعلاً في مصدره، وتشغيل وتنزيل مربوطان ببوابة
/// الصوت وحالة مشغلها الواحدة. من حقوقه بث فقط زر تنزيله
/// معطّل وسببه مكتوب. كل من في الكتالوج له صوت يعمل.
class ReciterSheet extends StatefulWidget {
  const ReciterSheet({
    super.key,
    required this.reciter,
    required this.audioGateway,
    this.favorite = false,
    this.onToggleFavorite,
  });

  final Reciter reciter;
  final ReciterAudioGateway audioGateway;
  final bool favorite;
  final VoidCallback? onToggleFavorite;

  @override
  State<ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends State<ReciterSheet> {
  late bool _favorite = widget.favorite;

  Reciter get reciter => widget.reciter;
  ReciterAudioGateway get audioGateway => widget.audioGateway;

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
    setState(() => _favorite = !_favorite);
    widget.onToggleFavorite?.call();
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
                      color: _favorite ? AppColors.mosque : AppColors.gold,
                      width: _favorite ? 3.2 : 2.4,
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
                      photoAsset: reciter.photoAsset,
                      height: 166,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(
                  reciter.name,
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
              if (widget.onToggleFavorite != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Semantics(
                    button: true,
                    selected: _favorite,
                    label: _favorite
                        ? 'إزالة ${reciter.name} من المفضلين'
                        : 'جعل ${reciter.name} مفضلاً',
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
                            color: _favorite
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
                                color: _favorite
                                    ? AppColors.goldDark
                                    : AppColors.mosque,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _favorite ? 'مفضل' : 'فضّله',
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
                'برواية ${reciter.riwaya}. مصدر التلاوة: '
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
