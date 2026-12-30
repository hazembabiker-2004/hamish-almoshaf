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
/// ببوابة الصوت وحالة مشغلها الواحدة. تنزيل كل القراء مفتوح
/// كاملاً إلى هاتف المستخدم بأمر حازم 2026-12-30، والسور
/// المنزّلة تظهر منزّلة بحجمها عند فتح الصفحة ولو نزّلت في
/// جلسة سابقة، مع إدارة تنزيلات: تنزيل الكل وإلغاء الجاري
/// وحذف المنزّل سورة سورة أو كله. كل من في الكتالوج له صوت يعمل.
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
  bool _cancelDownloadAll = false;
  AudioTrackRequest? _downloadAllCurrent;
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

  ReciterDownloadManager? get _manager => audioGateway is ReciterDownloadManager
      ? audioGateway as ReciterDownloadManager
      : null;

  @override
  void initState() {
    super.initState();
    // فحص ما على الهاتف فعلاً عند الفتح: المنزّلة في جلسة
    // سابقة تظهر منزّلة بحجمها، لا «نزّل» كأنها غائبة.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshDownloads());
  }

  void _refreshDownloads() {
    final ReciterDownloadManager? manager = _manager;
    if (manager == null) {
      return;
    }
    unawaited(
      manager.refreshDownloadedStates(
        reciter.playableSurahs.map(_request),
      ),
    );
  }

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
  /// الهاتف العامة، لكل قارئ في الكتالوج. المنزّلة
  /// والجارية تتجاوز، وخطأ سورة لا يوقف الباقي، وزر
  /// الإلغاء يوقف الجارية ولا يبدأ بعدها سورة.
  Future<void> _downloadAll() async {
    if (_downloadingAll) {
      return;
    }
    setState(() {
      _downloadingAll = true;
      _cancelDownloadAll = false;
      _downloadAllMessage = null;
    });
    int done = 0;
    int failed = 0;
    for (final int surah in reciter.playableSurahs) {
      if (!mounted) {
        return;
      }
      if (_cancelDownloadAll) {
        break;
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
      _downloadAllCurrent = request;
      await audioGateway.download(request);
      _downloadAllCurrent = null;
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
        _downloadAllMessage = _cancelDownloadAll
            ? 'ألغي تنزيل الكل؛ المنزّلة حتى الآن $done سورة '
                'على هاتفك كما هي.'
            : failed == 0
                ? 'اكتمل تنزيل سوره كلها ($done) في Music/هامش المصحف.'
                : 'نزّلت $done سورة وتعذرت $failed، أعد المحاولة '
                    'للباقي من أزرار سورها.';
      });
      _refreshDownloads();
    }
  }

  Future<void> _cancelAll() async {
    _cancelDownloadAll = true;
    final AudioTrackRequest? current = _downloadAllCurrent;
    if (current != null) {
      await _manager?.cancelDownload(current);
    }
  }

  Future<void> _deleteOne(AudioTrackRequest request) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('حذف سورة ${request.surahName} المنزّلة؟'),
        content: const Text(
          'تحذف من Music/هامش المصحف على هاتفك، وتستطيع '
          'تنزيلها مرة أخرى متى شئت.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إبقاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _manager?.deleteDownload(request);
    }
  }

  Future<void> _deleteAllDownloaded(int count) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('حذف سوره المنزّلة كلها ($count)؟'),
        content: const Text(
          'تحذف من Music/هامش المصحف على هاتفك، وتستطيع '
          'تنزيلها مرة أخرى متى شئت.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إبقاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف الكل'),
          ),
        ],
      ),
    );
    if (confirmed != true || _manager == null) {
      return;
    }
    for (final int surah in reciter.playableSurahs) {
      final AudioTrackRequest request = _request(surah);
      if (audioGateway.downloadStates.value[request.key]?.isDownloaded ??
          false) {
        await _manager!.deleteDownload(request);
      }
    }
    _refreshDownloads();
  }

  void _selectMushaf(Reciter mushaf) {
    if (mushaf.id != _selected.id) {
      setState(() => _selected = mushaf);
      _refreshDownloads();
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
              // إدارة تنزيلات هذا القارئ: ملخص المنزّلة على
              // الهاتف بحجمها، وتنزيل الكل أو إلغاؤه، وحذف
              // المنزّلة كلها. تتحدث مع حالات التنزيل نفسها.
              ValueListenableBuilder<Map<String, AudioDownloadState>>(
                valueListenable: audioGateway.downloadStates,
                builder: (context, downloads, _) {
                  int downloadedCount = 0;
                  int downloadedBytes = 0;
                  int downloadingCount = 0;
                  int checkingCount = 0;
                  for (final int surah in reciter.playableSurahs) {
                    final AudioDownloadState? state =
                        downloads[_request(surah).key];
                    switch (state?.status) {
                      case AudioDownloadStatus.downloaded:
                        downloadedCount++;
                        downloadedBytes += state?.sizeBytes ?? 0;
                      case AudioDownloadStatus.downloading:
                        downloadingCount++;
                      case AudioDownloadStatus.checking:
                        checkingCount++;
                      case null:
                        // غياب الحالة مع مدير تنزيلات يعني لم
                        // يفحص بعد، فلا يدّعى أن لا منزّلة قبل
                        // الفحص؛ وبلا مدير لا فحص قادم أصلاً.
                        if (_manager != null) {
                          checkingCount++;
                        }
                      case AudioDownloadStatus.notDownloaded ||
                            AudioDownloadStatus.unavailable ||
                            AudioDownloadStatus.error:
                        break;
                    }
                  }
                  final String summary = checkingCount > 0 &&
                          downloadedCount == 0
                      ? 'جارٍ فحص السور المنزّلة على هاتفك…'
                      : downloadedCount == 0
                          ? 'لا سورة منزّلة على هاتفك بعد؛ '
                              'نزّل سورة أو سوره كلها لتسمعها بلا اتصال.'
                          : 'المنزّلة على هاتفك: $downloadedCount من '
                              '${reciter.playableSurahs.length} سورة'
                              '${downloadedBytes > 0 ? ' · ${formatDownloadSize(downloadedBytes)}' : ''}'
                              '${downloadingCount > 0 ? ' · و$downloadingCount جارٍ تنزيلها' : ''}';
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: downloadedCount > 0
                              ? AppColors.mist
                              : AppColors.paperWarm,
                          border: Border.all(
                            color: downloadedCount > 0
                                ? AppColors.mosque
                                : AppColors.gold,
                            width: downloadedCount > 0 ? 1.5 : 1,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: <Widget>[
                            HamishIconView(
                              icon: downloadedCount > 0
                                  ? HamishIcon.check
                                  : HamishIcon.download,
                              size: 24,
                              color: AppColors.mosque,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                summary,
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 14.5,
                                  height: 1.7,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.mosqueDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: _downloadingAll
                            ? () => unawaited(_cancelAll())
                            : () => unawaited(_downloadAll()),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          side: BorderSide(
                            color: AppColors.gold,
                            width: 1.5,
                          ),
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
                              ? 'إلغاء تنزيل سوره كلها'
                              : 'تنزيل سوره كلها '
                                  '(${reciter.playableSurahs.length}) '
                                  'إلى ذاكرة الهاتف',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                      ),
                      if (downloadedCount > 0 && _manager != null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => unawaited(
                            _deleteAllDownloaded(downloadedCount),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                            side: BorderSide(
                              color: AppColors.goldDark,
                              width: 1.2,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            'حذف سوره المنزّلة كلها ($downloadedCount)',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      ],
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
                  );
                },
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
                              // بلا مدير تنزيلات لا فحص قادم، فالحالة
                              // الابتدائية غير منزّلة لا «يفحص» أبداً.
                              download: downloads[_request(surah).key] ??
                                  AudioDownloadState(
                                    status: _manager == null
                                        ? AudioDownloadStatus.notDownloaded
                                        : AudioDownloadStatus.checking,
                                  ),
                              onTogglePlay: () =>
                                  _togglePlay(_request(surah), playback),
                              onDownload: () =>
                                  audioGateway.download(_request(surah)),
                              onCancelDownload: _manager == null
                                  ? null
                                  : () => unawaited(
                                        _manager!
                                            .cancelDownload(_request(surah)),
                                      ),
                              onDeleteDownload: _manager == null
                                  ? null
                                  : () => unawaited(
                                        _deleteOne(_request(surah)),
                                      ),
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
    this.onCancelDownload,
    this.onDeleteDownload,
  });

  final String name;
  final AudioTrackRequest request;
  final AudioPlaybackState playback;
  final AudioDownloadState download;
  final VoidCallback onTogglePlay;
  final VoidCallback onDownload;

  /// إلغاء التنزيل الجاري وحذف المنزّل، من إدارة التنزيلات؛
  /// غيابهما يعطّل زريهما وحدهما لا التنزيل نفسه.
  final VoidCallback? onCancelDownload;
  final VoidCallback? onDeleteDownload;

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

  /// وسم حالة التنزيل تحت اسم السورة، واضح بلا تخمين:
  /// منزّلة بحجمها، أو جارية بنسبتها، أو يفحص وجودها.
  String? get _downloadStatusLabel {
    return switch (download.status) {
      AudioDownloadStatus.downloaded => download.sizeBytes == null
          ? 'منزّلة على الهاتف'
          : 'منزّلة على الهاتف · ${formatDownloadSize(download.sizeBytes!)}',
      AudioDownloadStatus.downloading => download.progress == null
          ? 'جارٍ التنزيل إلى هاتفك…'
          : 'جارٍ التنزيل ${(download.progress! * 100).round()}٪',
      AudioDownloadStatus.checking => 'جارٍ فحص المنزّلة…',
      AudioDownloadStatus.error => 'تعذر التنزيل · أعد المحاولة',
      AudioDownloadStatus.notDownloaded ||
      AudioDownloadStatus.unavailable =>
        null,
    };
  }

  /// فعل زر التنزيل بحسب الحالة: نزّل، أو ألغِ الجاري،
  /// أو احذف المنزّلة.
  String get _downloadActionLabel {
    return switch (download.status) {
      AudioDownloadStatus.downloaded => 'احذف',
      AudioDownloadStatus.downloading => 'ألغِ',
      AudioDownloadStatus.checking => 'يفحص',
      AudioDownloadStatus.notDownloaded => 'نزّل',
      AudioDownloadStatus.unavailable => 'غير متاح',
      AudioDownloadStatus.error => 'أعد التنزيل',
    };
  }

  VoidCallback? get _downloadAction {
    return switch (download.status) {
      AudioDownloadStatus.downloaded => onDeleteDownload,
      AudioDownloadStatus.downloading => onCancelDownload,
      AudioDownloadStatus.checking || AudioDownloadStatus.unavailable => null,
      AudioDownloadStatus.notDownloaded ||
      AudioDownloadStatus.error =>
        onDownload,
    };
  }

  String get _downloadSemanticsLabel {
    return switch (download.status) {
      AudioDownloadStatus.downloaded =>
        'سورة $name منزّلة على الهاتف، حذفها من التخزين العام',
      AudioDownloadStatus.downloading => 'إلغاء تنزيل سورة $name الجاري',
      AudioDownloadStatus.checking =>
        'جارٍ فحص هل سورة $name منزّلة على الهاتف',
      AudioDownloadStatus.notDownloaded =>
        'تنزيل سورة $name إلى تخزين الهاتف العام',
      AudioDownloadStatus.unavailable => 'تنزيل سورة $name غير متاح الآن',
      AudioDownloadStatus.error => 'تعذر تنزيل سورة $name، إعادة المحاولة',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _playing || _paused || download.isDownloaded
            ? AppColors.mist
            : AppColors.paperWarm,
        border: Border.all(
          color: _playing || _paused || download.isDownloaded
              ? AppColors.mosque
              : AppColors.gold,
          width: _playing || _paused || download.isDownloaded ? 1.6 : 1,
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
                if (_downloadStatusLabel != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (download.isDownloaded) ...<Widget>[
                        HamishIconView(
                          icon: HamishIcon.check,
                          size: 16,
                          color: AppColors.mosque,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          _downloadStatusLabel!,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: download.isDownloaded
                                ? AppColors.mosque
                                : AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Semantics(
            button: true,
            enabled: _downloadAction != null,
            selected: download.isDownloaded,
            label: _downloadSemanticsLabel,
            onTap: _downloadAction,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: _downloadAction,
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
                        icon: download.isDownloaded
                            ? HamishIcon.check
                            : HamishIcon.download,
                        size: 24,
                        color: AppColors.mosque,
                      ),
                      Text(
                        _downloadActionLabel,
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
