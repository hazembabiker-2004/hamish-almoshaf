/// شاشة المحاضرات الدينية في «هامش المصحف».
///
/// دوائر مشايخ في قائمة محاضرات واحدة بلا تقسيم، بترتيبهم
/// كما هو، وضغط الشيخ
/// يفتح محاضراته من الأسفل. الصوت والبودكاست يسمَعان
/// بمشغل التطبيق نفسه وينزّلان إلى ذاكرة الهاتف العامة،
/// والفيديو يعرض مضمناً بمشغل يوتيوب الرسمي من قناة
/// ناشره، وما لا تشغيل مباشراً موثقاً له يفتح عند مصدره
/// بصدق. كل محاضرة تحمل مصدرها وحقوقها كما وثقت حية.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/lectures/lectures_data.dart';
import 'package:hamish_almushaf/features/lectures/lectures_feed.dart';
import 'package:hamish_almushaf/features/lectures/lectures_models.dart';
import 'package:hamish_almushaf/features/lectures/youtube_embed.dart';

/// أسماء السور المرتبطة بمحاضرات موثقة، لزر العودة للمصحف.
const Map<int, String> _surahNames = <int, String>{
  1: 'الفاتحة',
  49: 'الحجرات',
  85: 'البروج',
  109: 'الكافرون',
};

/// شاشة المحاضرات: حلقتان مختارتان ودوائر المشايخ.
///
/// [onOpenSurah] يمرره الهيكل ليعود من محاضرة سورة إلى
/// سورتها في المصحف؛ بلا تمرير يختفي زر العودة وحده.
class LecturesScreen extends StatelessWidget {
  const LecturesScreen({super.key, this.onOpenSurah});

  /// فتح سورة برقمها في المصحف.
  final ValueChanged<int>? onOpenSurah;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: <Widget>[
        Text(
          'المحاضرات الدينية',
          style: TextStyle(
            fontFamily: 'ArefRuqaa',
            fontSize: 32,
            height: 1.5,
            color: AppColors.mosqueDark,
          ),
        ),
        Text(
          'دوائر المشايخ في محاضرات واحدة بلا تقسيم. الصوت والبودكاست '
          'بمشغل التطبيق مع التنزيل، والفيديو بمشغل يوتيوب '
          'الرسمي من قناة ناشره، وكل محاضرة بمصدرها وحقوقها.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            height: 1.8,
            color: AppColors.ink.withValues(alpha: 0.82),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionHeading(title: 'حلقتان مختارتان'),
        const SizedBox(height: 10),
        for (final Lecture lecture in featuredLectures) ...<Widget>[
          _FeaturedCard(
            lecture: lecture,
            onTap: () => unawaited(
              showLectureSheet(
                context,
                lecture: lecture,
                onOpenSurah: onOpenSurah,
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 8),
        const _SectionHeading(title: 'المحاضرات'),
        const SizedBox(height: 12),
        _SheikhCircles(sheikhs: lectureSheikhs, onOpenSurah: onOpenSurah),
      ],
    );
  }
}

/// عنوان قسم بخط وقور ونجمة ذهبية صغيرة.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        HamishIconView(icon: HamishIcon.star, size: 20, color: AppColors.gold),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 19,
            height: 1.6,
            fontWeight: FontWeight.w800,
            color: AppColors.mosqueDark,
          ),
        ),
      ],
    );
  }
}

/// بطاقة حلقة مختارة تفتح لوحها من الأسفل.
class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.lecture, required this.onTap});

  final Lecture lecture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: lecture.title,
      child: Material(
        color: AppColors.paperWarm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: AppColors.gold, width: 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.mosque,
                    border: Border.all(color: AppColors.gold, width: 2),
                  ),
                  child: HamishIconView(
                    icon: HamishIcon.play,
                    size: 26,
                    color: AppColors.paper,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          lecture.title,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            height: 1.6,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (lecture.seriesLabel != null)
                          Text(
                            lecture.seriesLabel!,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.goldDark,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                HamishIconView(
                  icon: HamishIcon.chevron,
                  size: 22,
                  color: AppColors.goldDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// دوائر المشايخ: حلقة ذهبية وحرف الاسم، بلا صور مختلقة.
class _SheikhCircles extends StatelessWidget {
  const _SheikhCircles({required this.sheikhs, required this.onOpenSurah});

  final List<LectureSheikh> sheikhs;
  final ValueChanged<int>? onOpenSurah;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 18,
      children: <Widget>[
        for (final LectureSheikh sheikh in sheikhs)
          _SheikhCircle(
            sheikh: sheikh,
            onTap: () => unawaited(
              _showSheikhSheet(context, sheikh, onOpenSurah: onOpenSurah),
            ),
          ),
      ],
    );
  }
}

/// دائرة شيخ واحدة: ضغطها يفتح محاضراته من الأسفل.
class _SheikhCircle extends StatelessWidget {
  const _SheikhCircle({required this.sheikh, required this.onTap});

  final LectureSheikh sheikh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'محاضرات ${sheikh.name}',
      child: SizedBox(
        width: 108,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.mosque,
                      border: Border.all(color: AppColors.gold, width: 2.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      sheikh.name.characters.first,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 38,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: AppColors.paper,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ExcludeSemantics(
                    child: Text(
                      sheikh.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        height: 1.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Text(
                    '${sheikh.lectures.length} محاضرة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.ink.withValues(alpha: 0.68),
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

/// هيكل لوح سفلي بمقبض مذهب وعنوان وزر إغلاق مكتوب،
/// بإيقاع ألواح التطبيق نفسه.
class _SheetScaffold extends StatelessWidget {
  const _SheetScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 19,
                      height: 1.6,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 56),
                  ),
                  child: Text(
                    'إغلاق',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

Future<void> _showHamishLectureSheet(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext sheetContext) {
      return _SheetScaffold(title: title, child: child);
    },
  );
}

/// محاضرات شيخ من الأسفل كما طلب حازم، بمصدره الرسمي.
Future<void> _showSheikhSheet(
  BuildContext context,
  LectureSheikh sheikh, {
  ValueChanged<int>? onOpenSurah,
}) {
  return _showHamishLectureSheet(
    context,
    title: sheikh.name,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          sheikh.tagline,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            height: 1.8,
            color: AppColors.ink.withValues(alpha: 0.82),
          ),
        ),
        const SizedBox(height: 14),
        for (final Lecture lecture in sheikh.lectures) ...<Widget>[
          _LectureRow(
            lecture: lecture,
            onTap: () => unawaited(
              showLectureSheet(
                context,
                lecture: lecture,
                sheikh: sheikh,
                onOpenSurah: onOpenSurah,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        _SourceButton(
          label: 'المصدر الرسمي: ${sheikh.sourceLabel}',
          url: sheikh.sourceUrl,
        ),
      ],
    ),
  );
}

/// وصف نوع المحاضرة وأيقونته كما يعرضان في الصف.
({HamishIcon icon, String label}) _kindBadge(LectureKind kind) {
  return switch (kind) {
    LectureKind.audio => (icon: HamishIcon.play, label: 'صوت داخل التطبيق'),
    LectureKind.video => (icon: HamishIcon.play, label: 'فيديو مضمن'),
    LectureKind.playlist => (icon: HamishIcon.star, label: 'سلسلة مرئية'),
    LectureKind.podcastFeed => (
        icon: HamishIcon.reciter,
        label: 'بودكاست صوتي',
      ),
    LectureKind.sourcePage => (icon: HamishIcon.chevron, label: 'عند المصدر'),
  };
}

/// صف محاضرة في لوح شيخها.
class _LectureRow extends StatelessWidget {
  const _LectureRow({required this.lecture, required this.onTap});

  final Lecture lecture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ({HamishIcon icon, String label}) badge = _kindBadge(lecture.kind);
    return Semantics(
      button: true,
      label: lecture.title,
      child: Material(
        color: AppColors.paperWarm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.gold, width: 1.2),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                HamishIconView(
                  icon: badge.icon,
                  size: 28,
                  color: AppColors.mosque,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          lecture.title,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            height: 1.6,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          lecture.seriesLabel == null
                              ? '${badge.label} · ${lecture.sourceLabel}'
                              : '${lecture.seriesLabel} · ${badge.label}',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 13.5,
                            height: 1.6,
                            color: AppColors.ink.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                HamishIconView(
                  icon: HamishIcon.chevron,
                  size: 22,
                  color: AppColors.goldDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// زر يفتح رابطاً عند مصدره، ويقول بصدق إن تعذر الفتح.
class _SourceButton extends StatelessWidget {
  const _SourceButton({required this.label, required this.url});

  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () => unawaited(_open(context)),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(color: AppColors.gold, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 15,
          height: 1.6,
          fontWeight: FontWeight.w800,
          color: AppColors.mosqueDark,
        ),
      ),
    );
  }

  Future<void> _open(BuildContext context) async {
    final bool opened = await openLectureSource(url);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر فتح الرابط الآن، حاول مرة أخرى.')),
      );
    }
  }
}

/// مصدر المحاضرة وحقوقها بجملتين صادقتين تحت مشغلها.
class _SourceRightsNote extends StatelessWidget {
  const _SourceRightsNote({required this.lecture});

  final Lecture lecture;

  @override
  Widget build(BuildContext context) {
    return Text(
      'المصدر: ${lecture.sourceLabel}. ${lecture.rightsNote}',
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 14,
        height: 1.8,
        color: AppColors.ink.withValues(alpha: 0.75),
      ),
    );
  }
}

/// فتح محاضرة واحدة من الأسفل بمشغلها المناسب لنوعها.
///
/// يستعملها قسم المحاضرات ولوح التفسير في المصحف معاً:
/// من سورة في المصحف إلى حلقة تدبرها، ومن المحاضرة عودة
/// إلى سورتها بزر [onOpenSurah] إن مرره الهيكل.
Future<void> showLectureSheet(
  BuildContext context, {
  required Lecture lecture,
  LectureSheikh? sheikh,
  ValueChanged<int>? onOpenSurah,
}) {
  return _showHamishLectureSheet(
    context,
    title: lecture.title,
    child: _LectureSheetBody(
      lecture: lecture,
      sheikh: sheikh,
      onOpenSurah: onOpenSurah,
    ),
  );
}

/// جسم لوح محاضرة واحدة بحسب نوعها.
class _LectureSheetBody extends StatelessWidget {
  const _LectureSheetBody({
    required this.lecture,
    required this.sheikh,
    required this.onOpenSurah,
  });

  final Lecture lecture;
  final LectureSheikh? sheikh;
  final ValueChanged<int>? onOpenSurah;

  @override
  Widget build(BuildContext context) {
    final int? surahNumber = lecture.surahNumber;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (lecture.seriesLabel != null) ...<Widget>[
          Text(
            lecture.seriesLabel!,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              height: 1.7,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 12),
        ],
        switch (lecture.kind) {
          LectureKind.video || LectureKind.playlist => YoutubeEmbed(
              title: lecture.title,
              youtubeId: lecture.youtubeId,
              playlistId: lecture.playlistId,
            ),
          LectureKind.audio => _AudioLectureControls(
              item: _AudioItem.fromLecture(lecture, sheikhName: sheikh?.name),
              queue: _audioQueueOf(sheikh, lecture),
            ),
          LectureKind.podcastFeed => _PodcastFeedView(
              lecture: lecture,
              sheikhName: sheikh?.name,
            ),
          LectureKind.sourcePage => Text(
              'هذه المحاضرة تسمع عند مصدرها، فلا تشغيل مباشراً '
              'موثقاً لها داخل التطبيق بعد. افتحها من زر المصدر '
              'تحت، وستسمعها وتنزّلها هناك كما نشرها صاحبها.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15.5,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
        },
        const SizedBox(height: 14),
        _SourceRightsNote(lecture: lecture),
        if (surahNumber != null && onOpenSurah != null) ...<Widget>[
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () {
              Navigator.of(context).popUntil(
                (Route<dynamic> route) => route.isFirst,
              );
              onOpenSurah!(surahNumber);
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: AppColors.mosque,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'افتح سورة ${_surahNames[surahNumber] ?? 'رقم $surahNumber'} '
              'في المصحف',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.paper,
              ),
            ),
          ),
        ],
        if (lecture.watchUrl != null &&
            lecture.kind != LectureKind.audio &&
            lecture.kind != LectureKind.podcastFeed) ...<Widget>[
          const SizedBox(height: 12),
          _SourceButton(
            label: lecture.kind == LectureKind.sourcePage
                ? 'استمع عند المصدر: ${lecture.sourceLabel}'
                : 'افتح عند المصدر: ${lecture.sourceLabel}',
            url: lecture.watchUrl!,
          ),
        ],
      ],
    );
  }

  /// قائمة صوت الشيخ كاملة لينتقل المشغل بين محاضراته.
  List<_AudioItem> _audioQueueOf(LectureSheikh? sheikh, Lecture lecture) {
    if (sheikh == null) {
      return <_AudioItem>[
        _AudioItem.fromLecture(lecture, sheikhName: null),
      ];
    }
    return <_AudioItem>[
      for (final Lecture item in sheikh.lectures)
        if (item.kind == LectureKind.audio)
          _AudioItem.fromLecture(item, sheikhName: sheikh.name),
    ];
  }
}

/// مقطع صوتي واحد جاهز لمشغل التطبيق وتنزيله، من محاضرة
/// صوتية في الكتالوج أو حلقة بودكاست جلبت حية.
final class _AudioItem {
  const _AudioItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.url,
    required this.fileName,
  });

  factory _AudioItem.fromLecture(Lecture lecture, {String? sheikhName}) {
    final String artist = sheikhName ?? lecture.sourceLabel;
    return _AudioItem(
      id: 'lecture:${lecture.id}',
      title: lecture.title,
      artist: artist,
      url: lecture.url ?? '',
      fileName: '$artist - ${lecture.title}',
    );
  }

  factory _AudioItem.fromEpisode(
    PodcastEpisode episode, {
    required String artist,
  }) {
    return _AudioItem(
      id: 'lecture:podcast:${episode.audioUrl.hashCode}',
      title: episode.title,
      artist: artist,
      url: episode.audioUrl,
      fileName: '$artist - ${episode.title}',
    );
  }

  final String id;
  final String title;
  final String artist;
  final String url;

  /// اسم ملف التنزيل المقترح، تنظفه خدمة التنزيل وتضمن
  /// امتداده قبل الحفظ في Music/هامش المصحف.
  final String fileName;

  AudioTrack get remoteTrack => AudioTrack.remote(
        id: id,
        title: title,
        uri: url,
        reciterName: artist,
      );
}

/// مشغل محاضرة صوتية بمشغل التطبيق نفسه: تشغيل وإيقاف،
/// شريط موضع، سرعة، وتنزيل إلى ذاكرة الهاتف العامة مع
/// تقدمه، وتشغيل المنزّل من الذاكرة إن وجد.
class _AudioLectureControls extends StatefulWidget {
  const _AudioLectureControls({required this.item, required this.queue});

  final _AudioItem item;
  final List<_AudioItem> queue;

  @override
  State<_AudioLectureControls> createState() => _AudioLectureControlsState();
}

class _AudioLectureControlsState extends State<_AudioLectureControls> {
  late final Stream<PlayerSnapshot> _states =
      AudioPlayerService.instance.stateStream;
  StreamSubscription<DownloadProgress>? _downloadSub;
  DownloadedAudioFile? _downloaded;
  double? _downloadFraction;
  bool _downloading = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_checkDownloaded());
  }

  @override
  void dispose() {
    unawaited(_downloadSub?.cancel());
    super.dispose();
  }

  Future<void> _checkDownloaded() async {
    try {
      final DownloadedAudioFile? saved = await DownloadService.instance
          .findDownloaded(widget.item.fileName)
          .timeout(const Duration(seconds: 3));
      if (mounted && saved != null) {
        setState(() => _downloaded = saved);
      }
    } on Object {
      // تعذر الفحص لا يمنع الاستماع من المصدر.
    }
  }

  Future<AudioTrack> _trackFor(_AudioItem item) async {
    if (item.id == widget.item.id && _downloaded != null) {
      return _downloaded!.toTrack(
        id: item.id,
        title: item.title,
        reciterName: item.artist,
      );
    }
    try {
      final DownloadedAudioFile? saved = await DownloadService.instance
          .findDownloaded(item.fileName)
          .timeout(const Duration(seconds: 3));
      if (saved != null) {
        return saved.toTrack(
          id: item.id,
          title: item.title,
          reciterName: item.artist,
        );
      }
    } on Object {
      // بلا ملف منزّل يشغّل من مصدره مباشرة.
    }
    return item.remoteTrack;
  }

  Future<void> _toggle(PlayerSnapshot snapshot) async {
    setState(() => _message = null);
    try {
      if (snapshot.track?.id == widget.item.id) {
        await AudioPlayerService.instance.togglePlayPause();
        return;
      }
      final List<AudioTrack> queue = <AudioTrack>[
        for (final _AudioItem item in widget.queue) await _trackFor(item),
      ];
      final AudioTrack track = queue.firstWhere(
        (AudioTrack candidate) => candidate.id == widget.item.id,
        orElse: () => widget.item.remoteTrack,
      );
      await AudioPlayerService.instance.playTrack(track, queue: queue);
    } on Object {
      if (mounted) {
        setState(
          () => _message = 'تعذّر تشغيل الصوت الآن، تحقق من الاتصال وحاول '
              'مرة أخرى.',
        );
      }
    }
  }

  void _download() {
    if (_downloading) {
      return;
    }
    setState(() {
      _downloading = true;
      _downloadFraction = null;
      _message = null;
    });
    _downloadSub = DownloadService.instance
        .download(
      url: Uri.parse(widget.item.url),
      fileName: widget.item.fileName,
      title: widget.item.title,
      artist: widget.item.artist,
    )
        .listen(
      (DownloadProgress progress) {
        if (!mounted) {
          return;
        }
        setState(() {
          _downloadFraction = progress.fraction;
          if (progress.status == DownloadStatus.completed) {
            _downloading = false;
            _downloaded = progress.file;
            _message = 'نزّلت إلى Music/هامش المصحف، وتسمع الآن '
                'من ذاكرة الهاتف.';
          } else if (progress.status == DownloadStatus.error ||
              progress.status == DownloadStatus.cancelled) {
            _downloading = false;
            _message =
                progress.errorMessage ?? 'تعذّر إكمال التنزيل، حاول مرة أخرى.';
          }
        });
      },
      onError: (Object error) {
        if (mounted) {
          setState(() {
            _downloading = false;
            _message = 'تعذّر إكمال التنزيل، حاول مرة أخرى.';
          });
        }
      },
    );
  }

  Future<void> _deleteDownloaded() async {
    try {
      final bool deleted = await DownloadService.instance.deleteDownloaded(
        widget.item.fileName,
      );
      if (mounted && deleted) {
        setState(() {
          _downloaded = null;
          _message = 'حذف المنزّل من ذاكرة الهاتف.';
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _message = 'تعذّر حذف المنزّل الآن.');
      }
    }
  }

  Future<void> _cycleSpeed(double current) async {
    const List<double> speeds = <double>[1, 1.25, 1.5, 1.75, 2, 0.75, 0.5];
    final int index = speeds.indexWhere(
      (double speed) => (speed - current).abs() < 0.01,
    );
    final double next = speeds[(index + 1) % speeds.length];
    try {
      await AudioPlayerService.instance.setSpeed(next);
    } on Object {
      // سرعة تعذرت تبقى الحالية، بلا رسالة تزعج الاستماع.
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PlayerSnapshot>(
      stream: _states,
      initialData: PlayerSnapshot.initial,
      builder: (BuildContext context, AsyncSnapshot<PlayerSnapshot> snap) {
        final PlayerSnapshot snapshot = snap.data ?? PlayerSnapshot.initial;
        final bool isCurrent = snapshot.track?.id == widget.item.id;
        final bool playing = isCurrent && snapshot.isPlaying;
        final bool loading =
            isCurrent && snapshot.status == PlaybackStatus.loading;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Semantics(
                  button: true,
                  label: playing ? 'إيقاف مؤقت' : 'تشغيل',
                  child: Material(
                    color: AppColors.mosque,
                    shape: CircleBorder(
                      side: BorderSide(color: AppColors.gold, width: 2),
                    ),
                    child: InkWell(
                      onTap: () => unawaited(_toggle(snapshot)),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: loading
                            ? Padding(
                                padding: const EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                  color: AppColors.paper,
                                ),
                              )
                            : HamishIconView(
                                icon: playing
                                    ? HamishIcon.pause
                                    : HamishIcon.play,
                                size: 32,
                                color: AppColors.paper,
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isCurrent
                            ? '${_formatDuration(snapshot.position)} / '
                                '${_formatDuration(snapshot.duration)}'
                            : _downloaded != null
                                ? 'منزّلة على الهاتف، تسمع بلا اتصال'
                                : 'تسمع بمشغل التطبيق من مصدرها',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          height: 1.7,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      if (isCurrent && snapshot.errorMessage != null)
                        Text(
                          snapshot.errorMessage!,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.7,
                            color: AppColors.clay,
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(_cycleSpeed(snapshot.speed)),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(64, 56),
                  ),
                  child: Text(
                    '×${_formatSpeed(snapshot.speed)}',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ),
            if (isCurrent && snapshot.duration > Duration.zero)
              Slider(
                value: snapshot.progress,
                activeColor: AppColors.mosque,
                inactiveColor: AppColors.mist,
                onChanged: (double value) {
                  unawaited(
                    AudioPlayerService.instance.seek(
                      snapshot.duration * value,
                    ),
                  );
                },
              ),
            const SizedBox(height: 8),
            if (_downloading) ...<Widget>[
              LinearProgressIndicator(
                value: _downloadFraction,
                minHeight: 8,
                color: AppColors.mosque,
                backgroundColor: AppColors.mist,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              Text(
                _downloadFraction == null
                    ? 'جارٍ التنزيل إلى Music/هامش المصحف…'
                    : 'جارٍ التنزيل: '
                        '${(_downloadFraction! * 100).round()}٪',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.7,
                  color: AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
            ] else if (_downloaded != null)
              Row(
                children: <Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 22,
                    color: AppColors.mosque,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'منزّلة في Music/هامش المصحف',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14.5,
                        height: 1.7,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => unawaited(_deleteDownloaded()),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 56),
                    ),
                    child: Text(
                      'حذف المنزّل',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.clay,
                      ),
                    ),
                  ),
                ],
              )
            else
              OutlinedButton.icon(
                onPressed: _download,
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
                  'تنزيل إلى ذاكرة الهاتف',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            if (_message != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _message!,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  height: 1.8,
                  color: AppColors.ink.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

String _formatDuration(Duration duration) {
  final int totalSeconds = duration.inSeconds;
  final int hours = totalSeconds ~/ 3600;
  final int minutes = (totalSeconds % 3600) ~/ 60;
  final int seconds = totalSeconds % 60;
  final String mm = minutes.toString().padLeft(2, '0');
  final String ss = seconds.toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
}

String _formatSpeed(double speed) {
  return speed == speed.roundToDouble()
      ? speed.round().toString()
      : speed.toString();
}

/// حلقات بودكاست رسمي تجلب حية من رابطه وقت الفتح، فلا
/// روابط حلقات قديمة ميتة، وكل حلقة تسمع وتنزّل بمشغلنا.
class _PodcastFeedView extends StatefulWidget {
  const _PodcastFeedView({required this.lecture, required this.sheikhName});

  final Lecture lecture;
  final String? sheikhName;

  @override
  State<_PodcastFeedView> createState() => _PodcastFeedViewState();
}

class _PodcastFeedViewState extends State<_PodcastFeedView> {
  late Future<List<PodcastEpisode>> _episodes = _fetch();

  Future<List<PodcastEpisode>> _fetch() {
    return fetchPodcastEpisodes(widget.lecture.url ?? '');
  }

  void _retry() {
    setState(() => _episodes = _fetch());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PodcastEpisode>>(
      future: _episodes,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<PodcastEpisode>> snapshot,
      ) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: <Widget>[
                CircularProgressIndicator(color: AppColors.mosque),
                const SizedBox(height: 14),
                Text(
                  'تجلب الحلقات الآن من رابط البودكاست الرسمي…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    height: 1.8,
                    color: AppColors.ink.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          );
        }
        final List<PodcastEpisode> episodes =
            snapshot.data ?? const <PodcastEpisode>[];
        if (snapshot.hasError || episodes.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'تعذّر جلب حلقات البودكاست الآن. تحقق من '
                'الاتصال ثم أعد المحاولة، فالحلقات تجلب حية '
                'من مصدرها ولا تخزن روابط قديمة.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.9,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _retry,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  side: BorderSide(color: AppColors.gold, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  'إعادة المحاولة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            ],
          );
        }
        final String artist = widget.sheikhName ?? widget.lecture.sourceLabel;
        final List<_AudioItem> queue = <_AudioItem>[
          for (final PodcastEpisode episode in episodes)
            _AudioItem.fromEpisode(episode, artist: artist),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'أحدث ${episodes.length} حلقة من الرابط الرسمي، '
              'اضغط حلقة لتسمعها وتنزّلها بمشغل التطبيق.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.8,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < episodes.length; i++) ...<Widget>[
              _EpisodeRow(
                episode: episodes[i],
                onTap: () => unawaited(
                  _showHamishLectureSheet(
                    context,
                    title: episodes[i].title,
                    child: _AudioLectureControls(
                      item: queue[i],
                      queue: queue,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

/// صف حلقة بودكاست واحدة بعنوانها ومدتها المعلنة.
class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({required this.episode, required this.onTap});

  final PodcastEpisode episode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: episode.title,
      child: Material(
        color: AppColors.paperWarm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.gold, width: 1.2),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                HamishIconView(
                  icon: HamishIcon.play,
                  size: 28,
                  color: AppColors.mosque,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          episode.title,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15.5,
                            height: 1.6,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (episode.durationLabel != null)
                          Text(
                            'المدة: ${episode.durationLabel}',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13.5,
                              height: 1.6,
                              color: AppColors.ink.withValues(alpha: 0.7),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                HamishIconView(
                  icon: HamishIcon.chevron,
                  size: 22,
                  color: AppColors.goldDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
