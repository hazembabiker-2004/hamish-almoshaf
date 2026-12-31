/// شاشة «المحاضرات» في «هامش المصحف».
///
/// دوائر المشايخ شبكة مضغوطة جنب بعضها (ثلاثة أعمدة في
/// الهاتف وتزيد مع العرض) في قائمة واحدة بلا تقسيم،
/// بترتيبهم كما هو، وضغط الشيخ يفتح محاضراته من الأسفل.
/// الصوت والبودكاست يسمَعان
/// بمشغل التطبيق نفسه وينزّلان إلى ذاكرة الهاتف العامة،
/// والفيديو يعرض مضمناً بمشغل يوتيوب الرسمي من قناة
/// ناشره، وبودكاست RSS وجديد قنوات يوتيوب يزامنان حيين
/// من مصدرهما وقت الفتح فيظهر كل جديد تلقائياً، وما لا
/// تشغيل مباشراً موثقاً له يفتح عند مصدره بصدق. ترتيب
/// لوح الشيخ: بودكاسته ثم برامجه ثم محاضراته ثم جديد
/// قناته، ورابط القناة أخيراً. كل محاضرة بمصدرها وحقوقها.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SliverConstraints;
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/core/home_widgets/app_section.dart'
    show LectureNotificationTarget;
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

/// شاشة المحاضرات: عنوان واحد «المحاضرات»، حلقتان
/// مختارتان، ثم شبكة دوائر المشايخ المضغوطة.
///
/// [onOpenSurah] يمرره الهيكل ليعود من محاضرة سورة إلى
/// سورتها في المصحف؛ بلا تمرير يختفي زر العودة وحده.
class LecturesScreen extends StatefulWidget {
  const LecturesScreen({
    super.key,
    this.onOpenSurah,
    this.initialTarget,
    this.targetToken = 0,
  });

  /// فتح سورة برقمها في المصحف.
  final ValueChanged<int>? onOpenSurah;

  /// هدف إشعار محاضرة جديدة بعينها: يفتح مكانها مباشرة
  /// داخل التطبيق عند وصوله، ولو كانت الشاشة مفتوحة.
  final LectureNotificationTarget? initialTarget;

  /// عدّاد وصول الهدف؛ تغيره يعيد فتح الهدف الجديد.
  final int targetToken;

  @override
  State<LecturesScreen> createState() => _LecturesScreenState();
}

class _LecturesScreenState extends State<LecturesScreen> {
  @override
  void initState() {
    super.initState();
    _openTargetSoon();
  }

  @override
  void didUpdateWidget(LecturesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.targetToken != oldWidget.targetToken) {
      _openTargetSoon();
    }
  }

  /// فتح هدف الإشعار بعد أول إطار حتى تستقر الشاشة
  /// ولوحها فوقها، بلا سباق مع حركة فتح القسم.
  void _openTargetSoon() {
    final LectureNotificationTarget? target = widget.initialTarget;
    if (target == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(
          showLectureNotificationTarget(
            context,
            target: target,
            onOpenSurah: widget.onOpenSurah,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ValueChanged<int>? onOpenSurah = widget.onOpenSurah;
    return CustomScrollView(
      // ذاكرة بناء حول الشاشة فتظهر دوائر الشبكة التالية
      // فوراً عند التمرير بلا بناء الكل دفعة واحدة.
      cacheExtent: 480,
      slivers: <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    'المحاضرات',
                    style: TextStyle(
                      fontFamily: 'ArefRuqaa',
                      fontSize: 30,
                      height: 1.45,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                Text(
                  'اضغط دائرة الشيخ لتفتح محاضراته من الأسفل. '
                  'الصوت بمشغل التطبيق مع التنزيل، والفيديو '
                  'بمشغل يوتيوب الرسمي، وكل محاضرة بمصدرها وحقوقها.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.7,
                    color: AppColors.ink.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: 14),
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
                  const SizedBox(height: 10),
                ],
                const _GoldOrnamentDivider(),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
          sliver: _SheikhGrid(
            sheikhs: lectureSheikhs,
            onOpenSurah: onOpenSurah,
          ),
        ),
      ],
    );
  }
}

/// فاصل تذهيب هادئ: خطان ونجمة ثمانية في الوسط، يفصل
/// الحلقتين المختارتين عن شبكة الدوائر بلا عنوان زائد.
class _GoldOrnamentDivider extends StatelessWidget {
  const _GoldOrnamentDivider();

  @override
  Widget build(BuildContext context) {
    final Widget line = Expanded(
      child: Container(
        height: 1.2,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[
              AppColors.gold.withValues(alpha: 0),
              AppColors.gold.withValues(alpha: 0.75),
            ],
          ),
        ),
      ),
    );
    return ExcludeSemantics(
      child: Row(
        children: <Widget>[
          line,
          const SizedBox(width: 10),
          HamishIconView(
            icon: HamishIcon.star,
            size: 18,
            color: AppColors.gold,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 1.2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: <Color>[
                    AppColors.gold.withValues(alpha: 0.75),
                    AppColors.gold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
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
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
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

/// شبكة دوائر المشايخ المضغوطة جنب بعضها كما أمر حازم:
/// ثلاثة أعمدة في الهاتف وتزيد مع العرض، بلا صف أفقي
/// ممتد ولا تمرير أفقي، وبلا تقسيم سودانيين وعالم،
/// فلا تأخذ الدوائر مساحة كبيرة. على إيقاع شبكة القراء
/// نفسه: دائرة بحلقة ذهبية والاسم تحتها.
class _SheikhGrid extends StatelessWidget {
  const _SheikhGrid({required this.sheikhs, required this.onOpenSurah});

  final List<LectureSheikh> sheikhs;
  final ValueChanged<int>? onOpenSurah;

  /// أعمدة الشبكة بحسب العرض المتاح: ثلاثة في الهاتف،
  /// وتزيد كلما اتسعت الشاشة، وينقص عمود مع خط نظام
  /// كبير حتى لا يقص الاسم تحت الدائرة.
  int _columns(double width, double textScale) {
    final int base = width >= 1100
        ? 7
        : width >= 900
            ? 6
            : width >= 720
                ? 5
                : width >= 520
                    ? 4
                    : width >= 260
                        ? 3
                        : 2;
    return textScale >= 1.6 && base > 2 ? base - 1 : base;
  }

  /// قطر دائرة الشيخ داخل عمودها، مضغوطاً لا يبتلع الصف.
  double _diameter(double width, int columns) {
    final double itemWidth = (width - 12 * (columns - 1)) / columns;
    return (itemWidth * 0.82).clamp(58, 92);
  }

  /// ارتفاع عنصر الشبكة: الدائرة والاسم بسطرين وعدد
  /// المحاضرات تحتها، ويكبر مع خط النظام فلا يقص شيء.
  double _itemHeight(double width, int columns, double textScale) {
    return _diameter(width, columns) +
        8 +
        (15 * 1.45 * 2 + 12 * 1.5) * textScale +
        4;
  }

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (BuildContext context, SliverConstraints constraints) {
        final double width = constraints.crossAxisExtent;
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        final int columns = _columns(width, textScale);
        final double diameter = _diameter(width, columns);
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 16,
            crossAxisSpacing: 12,
            mainAxisExtent: _itemHeight(width, columns, textScale),
          ),
          itemCount: sheikhs.length,
          itemBuilder: (BuildContext context, int index) {
            final LectureSheikh sheikh = sheikhs[index];
            return RepaintBoundary(
              child: _SheikhCircle(
                sheikh: sheikh,
                diameter: diameter,
                index: index,
                onTap: () => unawaited(
                  _showSheikhSheet(context, sheikh, onOpenSurah: onOpenSurah),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// عدد محاضرات الشيخ بصياغة عربية سليمة تحت اسمه.
String _lectureCountLabel(int count) {
  return switch (count) {
    1 => 'محاضرة واحدة',
    2 => 'محاضرتان',
    >= 3 && <= 10 => '$count محاضرات',
    _ => '$count محاضرة',
  };
}

/// دائرة شيخ واحدة في الشبكة: حلقة ذهبية وحلقة داخلية
/// هادئة وحرف الاسم بخط أميري، بلا صور مختلقة، والاسم
/// وعدد المحاضرات تحتها. تصعد وتظهر بنعومة متدرجة
/// بمنحنى حركة التطبيق الواحد، وضغطها يفتح محاضراته
/// من الأسفل كما هو.
class _SheikhCircle extends StatelessWidget {
  const _SheikhCircle({
    required this.sheikh,
    required this.diameter,
    required this.index,
    required this.onTap,
  });

  final LectureSheikh sheikh;
  final double diameter;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget circle = Semantics(
      button: true,
      label: 'محاضرات ${sheikh.name}، '
          '${_lectureCountLabel(orderedLecturesForSheikh(sheikh).length)}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            splashColor: AppColors.mist.withValues(alpha: 0.55),
            highlightColor: AppColors.mist.withValues(alpha: 0.35),
            child: Column(
              children: <Widget>[
                Container(
                  width: diameter,
                  height: diameter,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: <Color>[AppColors.paperWarm, AppColors.mist],
                    ),
                    border: Border.all(color: AppColors.gold, width: 2.2),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.goldDark.withValues(alpha: 0.2),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.mosque,
                          AppColors.mosqueDark,
                        ],
                      ),
                      border: Border.all(
                        color: AppColors.goldDark.withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      sheikh.name.characters.first,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: diameter * 0.42,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: AppColors.paper,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  sheikh.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
                Text(
                  _lectureCountLabel(orderedLecturesForSheikh(sheikh).length),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.ink.withValues(alpha: 0.66),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // ظهور ناعم متدرج: أول اثنتي عشرة دائرة تصعد وتتلاشى
    // بمنحنى الهامش الهادئ، وما بعدها يظهر مباشرة عند
    // التمرير فلا يعاد المشهد مع كل صف، وتقليل حركة
    // النظام يلغي الحركة كلها.
    if (index >= 12 || HamishMotion.reduceMotionOf(context)) {
      return circle;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: HamishMotion.overlap + Duration(milliseconds: index * 45),
      curve: HamishMotion.curve,
      builder: (BuildContext context, double value, Widget? child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - value)),
            child: child,
          ),
        );
      },
      child: circle,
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
        for (final Lecture lecture
            in orderedLecturesForSheikh(sheikh)) ...<Widget>[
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
        label: 'بودكاست صوتي حي',
      ),
    LectureKind.youtubeFeed => (
        icon: HamishIcon.play,
        label: 'جديد القناة حياً',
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

/// فتح مكان محاضرة إشعار جديد بعينها داخل التطبيق
/// مباشرة: حلقة البودكاست بمشغل التطبيق نفسه، وفيديو
/// يوتيوب أو القائمة بمشغل يوتيوب الرسمي مضمناً، بلا
/// فتح خارجي وبلا ترك المستخدم يبحث في القسم. إن نقص
/// معرف الحلقة أو تغير الكتالوج فتح لوح المصدر نفسه،
/// ثم لوح الشيخ، فلا يضيع ضغط الإشعار أبداً.
Future<void> showLectureNotificationTarget(
  BuildContext context, {
  required LectureNotificationTarget target,
  ValueChanged<int>? onOpenSurah,
}) async {
  LectureSheikh? sheikh =
      target.sheikhId.isEmpty ? null : lectureSheikhById(target.sheikhId);
  Lecture? lecture;
  if (sheikh != null) {
    for (final Lecture item in orderedLecturesForSheikh(sheikh)) {
      if (item.id == target.sourceId) {
        lecture = item;
        break;
      }
    }
  }
  if (lecture == null) {
    // المصدر قد ينسب لشيخ آخر في الكتالوج (قائمة مشتركة
    // مثلاً)؛ ابحث عنه في الكل قبل أي تراجع.
    for (final LectureSheikh candidate in lectureSheikhs) {
      for (final Lecture item in orderedLecturesForSheikh(candidate)) {
        if (item.id == target.sourceId) {
          sheikh = candidate;
          lecture = item;
          break;
        }
      }
      if (lecture != null) {
        break;
      }
    }
  }
  final String title = target.episodeTitle.isNotEmpty
      ? target.episodeTitle
      : (lecture?.title ?? 'محاضرة جديدة');
  if (target.isPodcastEpisode) {
    final String artist = sheikh?.name ?? lecture?.sourceLabel ?? 'المحاضرات';
    final _AudioItem item = _AudioItem(
      id: 'lecture:podcast:${target.episodeId}',
      title: title,
      artist: artist,
      url: target.audioUrl,
      fileName: '$artist - $title',
      downloadAllowed: lecture?.downloadAllowed ?? false,
    );
    await _showHamishLectureSheet(
      context,
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _AudioLectureControls(
            item: item,
            queue: <_AudioItem>[item],
          ),
          if (lecture != null) ...<Widget>[
            const SizedBox(height: 14),
            _SourceRightsNote(lecture: lecture),
          ],
        ],
      ),
    );
    return;
  }
  if (target.isYoutubeEpisode) {
    await _showHamishLectureSheet(
      context,
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          YoutubeEmbed(title: title, youtubeId: target.videoId),
          if (lecture != null) ...<Widget>[
            const SizedBox(height: 14),
            _SourceRightsNote(lecture: lecture),
          ],
          const SizedBox(height: 12),
          _SourceButton(
            label: lecture == null
                ? 'افتح عند المصدر'
                : 'افتح عند المصدر: ${lecture.sourceLabel}',
            url: 'https://www.youtube.com/watch?v=${target.videoId}',
          ),
        ],
      ),
    );
    return;
  }
  if (lecture != null) {
    await showLectureSheet(
      context,
      lecture: lecture,
      sheikh: sheikh,
      onOpenSurah: onOpenSurah,
    );
    return;
  }
  if (sheikh != null) {
    await _showSheikhSheet(context, sheikh, onOpenSurah: onOpenSurah);
  }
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
          LectureKind.video => YoutubeEmbed(
              title: lecture.title,
              youtubeId: lecture.youtubeId,
            ),
          LectureKind.playlist => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                YoutubeEmbed(
                  title: lecture.title,
                  playlistId: lecture.playlistId,
                ),
                const SizedBox(height: 14),
                _PlaylistEpisodesView(
                  playlistId: lecture.playlistId ?? '',
                  lecture: lecture,
                ),
              ],
            ),
          LectureKind.audio => _AudioLectureControls(
              item: _AudioItem.fromLecture(lecture, sheikhName: sheikh?.name),
              queue: _audioQueueOf(sheikh, lecture),
            ),
          LectureKind.podcastFeed => _PodcastFeedView(
              lecture: lecture,
              sheikhName: sheikh?.name,
            ),
          LectureKind.youtubeFeed => _YoutubeFeedView(lecture: lecture),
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
    required this.downloadAllowed,
  });

  factory _AudioItem.fromLecture(Lecture lecture, {String? sheikhName}) {
    final String artist = sheikhName ?? lecture.sourceLabel;
    return _AudioItem(
      id: 'lecture:${lecture.id}',
      title: lecture.title,
      artist: artist,
      url: lecture.url ?? '',
      fileName: '$artist - ${lecture.title}',
      downloadAllowed: lecture.downloadAllowed,
    );
  }

  factory _AudioItem.fromEpisode(
    PodcastEpisode episode, {
    required String artist,
    required bool downloadAllowed,
  }) {
    return _AudioItem(
      id: 'lecture:podcast:${episode.audioUrl.hashCode}',
      title: episode.title,
      artist: artist,
      url: episode.audioUrl,
      fileName: '$artist - ${episode.title}',
      downloadAllowed: downloadAllowed,
    );
  }

  final String id;
  final String title;
  final String artist;
  final String url;

  /// اسم ملف التنزيل المقترح، تنظفه خدمة التنزيل وتضمن
  /// امتداده قبل الحفظ في Music/هامش المصحف.
  final String fileName;

  /// بوابة حقوق التنزيل من مصدر المحاضرة أو البودكاست.
  final bool downloadAllowed;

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
            _message =
                'نزّلت إلى مجلد الموسيقى في هاتفك داخل «هامش المصحف»، وتسمع الآن '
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
                    ? 'جارٍ التنزيل إلى مجلد الموسيقى في هاتفك داخل «هامش المصحف»…'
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
                      'منزّلة في مجلد الموسيقى في هاتفك داخل «هامش المصحف»',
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
            else if (!widget.item.downloadAllowed)
              Text(
                'التنزيل إلى ذاكرة الهاتف غير متاح لهذا المصدر: '
                'يستمع داخل التطبيق، والحقوق لصاحبها.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14.5,
                  height: 1.8,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink.withValues(alpha: 0.8),
                ),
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

  Future<List<PodcastEpisode>> _fetch({bool forceRefresh = false}) {
    return fetchPodcastEpisodes(
      widget.lecture.url ?? '',
      sourceId: widget.lecture.id,
      titleContains: widget.lecture.episodeFilter,
      forceRefresh: forceRefresh,
    );
  }

  void _retry() {
    setState(() => _episodes = _fetch(forceRefresh: true));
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
                'حلقات هذا البودكاست تظهر هنا من مصدرها، '
                'وآخر حلقات وصلت إليك تبقى محفوظة عندك. '
                'اضغط إعادة المحاولة متى توفر الاتصال.',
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
            _AudioItem.fromEpisode(
              episode,
              artist: artist,
              downloadAllowed: widget.lecture.downloadAllowed,
            ),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'كل الحلقات (${episodes.length}) من رابط '
              'البودكاست المنشور، الأحدث أولاً. اضغط حلقة '
              'لتسمعها${widget.lecture.downloadAllowed ? ' وتنزّلها' : ''} '
              'بمشغل التطبيق.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.8,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                side: BorderSide(color: AppColors.gold, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'مزامنة الآن مع المصدر',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: episode.imageUrl == null
                      ? Container(
                          width: 96,
                          height: 54,
                          color: AppColors.mist,
                          child: HamishIconView(
                            icon: HamishIcon.play,
                            size: 28,
                            color: AppColors.mosque,
                          ),
                        )
                      : Image.network(
                          episode.imageUrl!,
                          width: 96,
                          height: 54,
                          fit: BoxFit.cover,
                          errorBuilder: (
                            BuildContext context,
                            Object error,
                            StackTrace? stackTrace,
                          ) =>
                              Container(
                            width: 96,
                            height: 54,
                            color: AppColors.mist,
                            child: HamishIconView(
                              icon: HamishIcon.play,
                              size: 28,
                              color: AppColors.mosque,
                            ),
                          ),
                        ),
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

/// أحدث فيديوهات قناة يوتيوب تجلب حية من RSS القناة
/// الرسمي وقت الفتح، فكل فيديو جديد ينشره صاحب القناة
/// يظهر هنا تلقائياً بلا تحديث للتطبيق، ويعرض بمشغل
/// يوتيوب الرسمي مضمناً ولا ينزّل. «مزامنة الآن» تعيد
/// الجلب فوراً من المصدر.
class _YoutubeFeedView extends StatefulWidget {
  const _YoutubeFeedView({required this.lecture});

  final Lecture lecture;

  @override
  State<_YoutubeFeedView> createState() => _YoutubeFeedViewState();
}

class _YoutubeFeedViewState extends State<_YoutubeFeedView> {
  late Future<List<YoutubeEpisode>> _episodes = _fetch();

  Future<List<YoutubeEpisode>> _fetch({bool forceRefresh = false}) {
    return fetchYoutubeEpisodes(
      widget.lecture.url ?? '',
      sourceId: widget.lecture.id,
      channelId: widget.lecture.channelId,
      titleContains: widget.lecture.episodeFilter,
      forceRefresh: forceRefresh,
    );
  }

  void _retry() {
    setState(() => _episodes = _fetch(forceRefresh: true));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<YoutubeEpisode>>(
      future: _episodes,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<YoutubeEpisode>> snapshot,
      ) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: <Widget>[
                CircularProgressIndicator(color: AppColors.mosque),
                const SizedBox(height: 14),
                Text(
                  'يزامن جديد القناة الآن من يوتيوب…',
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
        final List<YoutubeEpisode> episodes =
            snapshot.data ?? const <YoutubeEpisode>[];
        if (snapshot.hasError || episodes.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (widget.lecture.uploadsPlaylistId != null) ...<Widget>[
                YoutubeEmbed(
                  title: 'كل فيديوهات القناة',
                  playlistId: widget.lecture.uploadsPlaylistId,
                ),
                const SizedBox(height: 12),
              ],
              Text(
                'كل فيديوهات القناة تشاهد هنا بمشغل يوتيوب '
                'الرسمي، وأحدثها يظهر في قائمة تحت متى '
                'توفر الاتصال. آخر ما وصل إليك يبقى محفوظاً عندك.',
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'أحدث فيديوهات القناة (${episodes.length}) '
              'الأحدث أولاً، وكل جديد ينشر يظهر هنا '
              'تلقائياً ويصلك إشعار به. اضغط فيديو ليشاهد '
              'بمشغل يوتيوب الرسمي داخل التطبيق.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.8,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                side: BorderSide(color: AppColors.gold, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'مزامنة الآن مع القناة',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _ChannelPlaylistsView(lecture: widget.lecture),
            const SizedBox(height: 16),
            for (final YoutubeEpisode episode in episodes) ...<Widget>[
              _YoutubeEpisodeRow(
                episode: episode,
                onTap: () => unawaited(
                  _showHamishLectureSheet(
                    context,
                    title: episode.title,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        YoutubeEmbed(
                          title: episode.title,
                          youtubeId: episode.videoId,
                        ),
                        const SizedBox(height: 14),
                        _SourceRightsNote(lecture: widget.lecture),
                        const SizedBox(height: 12),
                        _SourceButton(
                          label:
                              'افتح عند المصدر: ${widget.lecture.sourceLabel}',
                          url: episode.watchUrl,
                        ),
                      ],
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

/// صف فيديو جديد من القناة بعنوانه وتاريخ نشره المعلن.
class _YoutubeEpisodeRow extends StatelessWidget {
  const _YoutubeEpisodeRow({required this.episode, required this.onTap});

  final YoutubeEpisode episode;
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    episode.thumbnailUrl,
                    width: 96,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (
                      BuildContext context,
                      Object error,
                      StackTrace? stackTrace,
                    ) =>
                        Container(
                      width: 96,
                      height: 54,
                      color: AppColors.mist,
                      child: HamishIconView(
                        icon: HamishIcon.play,
                        size: 28,
                        color: AppColors.mosque,
                      ),
                    ),
                  ),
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
                        if (episode.publishedLabel != null ||
                            episode.durationLabel != null)
                          Text(
                            <String>[
                              if (episode.publishedLabel != null)
                                episode.publishedLabel!.contains('T')
                                    ? 'نشر: ${episode.publishedLabel!.split('T').first}'
                                    : episode.publishedLabel!,
                              if (episode.durationLabel != null)
                                episode.durationLabel!,
                            ].join(' · '),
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

/// قوائم تشغيل القناة كلها حية من صفحة قوائمها
/// الرسمية، أولها «كل فيديوهات القناة» (المحمّلات)،
/// فأي قائمة جديدة تنشأ تظهر تلقائياً. تعذر جلبها
/// يبقي «كل فيديوهات القناة» وحده بلا رسالة خطأ.
class _ChannelPlaylistsView extends StatefulWidget {
  const _ChannelPlaylistsView({required this.lecture});

  final Lecture lecture;

  @override
  State<_ChannelPlaylistsView> createState() => _ChannelPlaylistsViewState();
}

class _ChannelPlaylistsViewState extends State<_ChannelPlaylistsView> {
  late final Future<List<YoutubePlaylist>> _playlists = fetchChannelPlaylists(
    widget.lecture.url ?? '',
    sourceId: widget.lecture.id,
    channelId: widget.lecture.channelId,
  );

  void _openPlaylist(YoutubePlaylist playlist) {
    unawaited(
      _showHamishLectureSheet(
        context,
        title: playlist.title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            YoutubeEmbed(
              title: playlist.title,
              playlistId: playlist.playlistId,
            ),
            const SizedBox(height: 14),
            _PlaylistEpisodesView(
              playlistId: playlist.playlistId,
              lecture: widget.lecture,
            ),
            const SizedBox(height: 14),
            _SourceRightsNote(lecture: widget.lecture),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? uploadsId = widget.lecture.uploadsPlaylistId;
    return FutureBuilder<List<YoutubePlaylist>>(
      future: _playlists,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<YoutubePlaylist>> snapshot,
      ) {
        final List<YoutubePlaylist> playlists = <YoutubePlaylist>[
          if (uploadsId != null)
            YoutubePlaylist(
              playlistId: uploadsId,
              title: 'كل فيديوهات القناة',
              videoCountLabel: 'تشغيل الكل تباعاً',
            ),
          ...?snapshot.data,
        ];
        if (playlists.isEmpty) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'قوائم تشغيل القناة (${playlists.length})، '
              'وكل قائمة جديدة تظهر تلقائياً. اضغط قائمة '
              'لتشاهد فيديوهاتها كلها داخل التطبيق.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.8,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 8),
            for (final YoutubePlaylist playlist in playlists) ...<Widget>[
              _PlaylistRow(
                playlist: playlist,
                onTap: () => _openPlaylist(playlist),
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

/// صف قائمة تشغيل واحدة بمصغرتها وعدد فيديوهاتها.
class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({required this.playlist, required this.onTap});

  final YoutubePlaylist playlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: playlist.title,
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
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: playlist.thumbnailUrl == null
                      ? Container(
                          width: 96,
                          height: 54,
                          color: AppColors.mist,
                          child: HamishIconView(
                            icon: HamishIcon.play,
                            size: 28,
                            color: AppColors.mosque,
                          ),
                        )
                      : Image.network(
                          playlist.thumbnailUrl!,
                          width: 96,
                          height: 54,
                          fit: BoxFit.cover,
                          errorBuilder: (
                            BuildContext context,
                            Object error,
                            StackTrace? stackTrace,
                          ) =>
                              Container(
                            width: 96,
                            height: 54,
                            color: AppColors.mist,
                            child: HamishIconView(
                              icon: HamishIcon.play,
                              size: 28,
                              color: AppColors.mosque,
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          playlist.title,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15.5,
                            height: 1.6,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        if (playlist.videoCountLabel != null)
                          Text(
                            playlist.videoCountLabel!,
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

/// فيديوهات قائمة تشغيل كلها حية من صفحتها الرسمية،
/// كل فيديو يشاهد مضمناً وحده، وكل فيديو يضاف إلى
/// القائمة يظهر تلقائياً. تعذر الجلب يبقي مشغل
/// القائمة فوقه يعمل بلا رسالة خطأ.
class _PlaylistEpisodesView extends StatefulWidget {
  const _PlaylistEpisodesView({
    required this.playlistId,
    required this.lecture,
  });

  final String playlistId;
  final Lecture lecture;

  @override
  State<_PlaylistEpisodesView> createState() => _PlaylistEpisodesViewState();
}

class _PlaylistEpisodesViewState extends State<_PlaylistEpisodesView> {
  late Future<List<YoutubeEpisode>> _episodes =
      fetchPlaylistEpisodes(widget.playlistId);

  void _retry() {
    setState(
      () => _episodes =
          fetchPlaylistEpisodes(widget.playlistId, forceRefresh: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.playlistId.isEmpty) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<List<YoutubeEpisode>>(
      future: _episodes,
      builder: (
        BuildContext context,
        AsyncSnapshot<List<YoutubeEpisode>> snapshot,
      ) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.mosque),
            ),
          );
        }
        final List<YoutubeEpisode> episodes =
            snapshot.data ?? const <YoutubeEpisode>[];
        if (snapshot.hasError || episodes.isEmpty) {
          return OutlinedButton(
            onPressed: _retry,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              side: BorderSide(color: AppColors.gold, width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'إظهار فيديوهات القائمة كلها',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'فيديوهات القائمة (${episodes.length})، '
              'وكل جديد يضاف إليها يظهر تلقائياً. اضغط '
              'فيديو ليشاهد وحده، أو شغل القائمة كلها '
              'تباعاً من المشغل فوق.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14.5,
                height: 1.8,
                color: AppColors.ink.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _retry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                side: BorderSide(color: AppColors.gold, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(
                'مزامنة الآن مع القائمة',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final YoutubeEpisode episode in episodes) ...<Widget>[
              _YoutubeEpisodeRow(
                episode: episode,
                onTap: () => unawaited(
                  _showHamishLectureSheet(
                    context,
                    title: episode.title,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        YoutubeEmbed(
                          title: episode.title,
                          youtubeId: episode.videoId,
                        ),
                        const SizedBox(height: 14),
                        _SourceRightsNote(lecture: widget.lecture),
                        const SizedBox(height: 12),
                        _SourceButton(
                          label:
                              'افتح عند المصدر: ${widget.lecture.sourceLabel}',
                          url: episode.watchUrl,
                        ),
                      ],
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
