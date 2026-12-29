import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/live_follow.dart';

/// صفحة مصحف بهامش حيّ: آيات السورة بالنص العثماني الحرفي من
/// بيانات Tanzil كما هو دون أي تغيير، والآية المختارة
/// ومميزاتها أسفل الصفحة لا أعلاها، فتقرأ الصفحة أولاً ثم
/// تجد أدوات آيتك تحتها بلا زحمة: السابق والتالي، استمع
/// وتابع مع شيخ، تفسير، كلمة كلمة، علامة، مشاركة. كل ميزة
/// تحتاج مساحة تظهر من الأسفل بأنيميشن إسلامي سلس (انظر
/// ayah_feature_sheet.dart) فلا تتكدس الألواح على الصفحة.
///
/// متابعة التلاوة الحية: الآية الجارية تظلَّل ويمسح
/// التظليل كلمتها الحالية من أول حرفها إلى آخره مسحاً
/// متدرجاً يقطع الحرف نفسه بنسبة ما نطق منه، متزامناً
/// مع موضع الصوت إطاراً بإطار، ويقف حيث يقف القارئ.
/// الصفحة تمرر إلى الآية الجارية بهدوء كلما تقدمت.
/// البسملة المدمجة في الآية الأولى تعرض عنواناً بفصل عرض
/// فقط (انظر splitBasmalaForDisplay)، والفاتحة بسملتها
/// آيتها الأولى فتبقى آية مرقمة كما هي.
class AyahPage extends StatefulWidget {
  const AyahPage({
    super.key,
    required this.surah,
    required this.ayahs,
    required this.basmalaText,
    required this.selectedAyahId,
    required this.bookmarkedAyahIds,
    required this.onSelectAyah,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
    required this.onListen,
    this.followAyahId,
    this.followWordIndex = -1,
    this.followFraction = 0,
    this.followFractionListenable,
    this.isListening = false,
  });

  final Surah surah;
  final List<Ayah> ayahs;

  /// نص البسملة الحرفي (الآية 1:1) لفصل العرض فقط.
  final String basmalaText;
  final int selectedAyahId;
  final Set<int> bookmarkedAyahIds;
  final ValueChanged<Ayah> onSelectAyah;
  final VoidCallback onTafsir;
  final VoidCallback onWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  /// فتح لوح الاستماع والمتابعة من الأسفل لاختيار الشيخ،
  /// أو إيقاف المتابعة إن كانت جارية (يقرره المصحف).
  final VoidCallback onListen;

  /// آية التلاوة الجارية الآن في هذه السورة إن وجدت، تظلَّل
  /// وتضاء كلمتها ويمرر إليها؛ `null` بلا متابعة جارية.
  final int? followAyahId;

  /// كلمة الآية الجارية الحالية، و-1 بلا كلمة مضاءة بعد.
  final int followWordIndex;

  /// كسر تقدم الآية الجارية 0..1 لشريط تقدمها الرفيع.
  final double followFraction;

  /// كسر تقدم الآية الجارية حياً إطاراً بإطار أثناء
  /// التشغيل: به يتحرك مسح التظليل داخل الكلمة والحرف
  /// بسلاسة كاملة، ويعاد بناء سطر الآية الجارية وحده
  /// لا الصفحة كلها. غيابه يستعمل [followFraction].
  final ValueListenable<double>? followFractionListenable;

  /// هل المتابعة جارية الآن (تشغيل أو توقف مؤقت)؟
  final bool isListening;

  @override
  State<AyahPage> createState() => _AyahPageState();
}

class _AyahPageState extends State<AyahPage> {
  final Map<int, GlobalKey> _ayahKeys = <int, GlobalKey>{};

  Ayah? get _selected {
    for (final Ayah ayah in widget.ayahs) {
      if (ayah.id == widget.selectedAyahId) {
        return ayah;
      }
    }
    return widget.ayahs.isEmpty ? null : widget.ayahs.first;
  }

  @override
  void initState() {
    super.initState();
    // فتح المصحف والتلاوة جارية: مرر إلى آيتها من أول
    // إطار فلا يبحث المستخدم عن موضع القارئ بنفسه.
    if (widget.followAyahId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFollow(widget.followAyahId!);
      });
    }
  }

  void _scrollToFollow(int follow) {
    final BuildContext? ayahContext = _ayahKeys[follow]?.currentContext;
    if (ayahContext != null && mounted) {
      unawaited(
        Scrollable.ensureVisible(
          ayahContext,
          alignment: 0.25,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  @override
  void didUpdateWidget(AyahPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? follow = widget.followAyahId;
    if (follow != null && follow != oldWidget.followAyahId) {
      // تمرير هادئ إلى الآية الجارية كلما تقدمت التلاوة،
      // فلا تضيع العين بين الآيات ولا يقفز النص قفزاً.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFollow(follow);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Ayah? selected = _selected;
    if (widget.ayahs.isEmpty || selected == null) {
      return MarginFrame(
        marginLabel: 'سورة ${widget.surah.nameAr}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'لا آيات معروضة في هذه الصفحة بعد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'اختر سورة من الفهرس، أو ابحث عن عبارة في الآيات، '
              'فتفتح صفحتها هنا بآياتها كاملة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }
    final bool bookmarked = widget.bookmarkedAyahIds.contains(selected.id);
    final int selectedIndex =
        widget.ayahs.indexWhere((Ayah a) => a.id == selected.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarginFrame(
          marginLabel: 'سورة ${widget.surah.nameAr}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Text(
                  'سورة ${widget.surah.nameAr}',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              Center(
                child: Text(
                  '${widget.surah.ayahCount} آية · '
                  '${revelationLabel(widget.surah.revelationType)}'
                  ' · صفحة ${selected.page} · الجزء ${selected.juz}',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: AppColors.gold),
              const SizedBox(height: 14),
              for (final Ayah ayah in widget.ayahs) _ayahLine(ayah),
              const SizedBox(height: 8),
              Text(
                'اضغط أي آية لاختيارها، فتجدها ومميزاتها أسفل الصفحة.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // الآية المختارة ومميزاتها أسفل الصفحة، تتبدل
        // بتلاشٍ وصعود خفيفين كلما اخترت آية أخرى أو
        // تقدمت المتابعة، فلا زحمة فوق النص أبداً.
        AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.06),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: _SelectedAyahFeatures(
            key: ValueKey<int>(selected.id),
            surah: widget.surah,
            selected: selected,
            bookmarked: bookmarked,
            isListening: widget.isListening,
            hasPrevious: selectedIndex > 0,
            hasNext:
                selectedIndex >= 0 && selectedIndex < widget.ayahs.length - 1,
            onPrevious: selectedIndex > 0
                ? () => widget.onSelectAyah(widget.ayahs[selectedIndex - 1])
                : null,
            onNext:
                selectedIndex >= 0 && selectedIndex < widget.ayahs.length - 1
                    ? () => widget.onSelectAyah(widget.ayahs[selectedIndex + 1])
                    : null,
            onListen: widget.onListen,
            onTafsir: widget.onTafsir,
            onWordByWord: widget.onWordByWord,
            onToggleBookmark: widget.onToggleBookmark,
            onShare: widget.onShare,
          ),
        ),
      ],
    );
  }

  Widget _ayahLine(Ayah ayah) {
    final bool isFirst = ayah.ayahNo == 1 && widget.surah.id != 1;
    final ({String? heading, String rest}) split = isFirst
        ? splitBasmalaForDisplay(ayah.textUthmani, widget.basmalaText)
        : (heading: null, rest: ayah.textUthmani);
    final bool following = ayah.id == widget.followAyahId;
    return Column(
      key: _ayahKeys.putIfAbsent(ayah.id, () => GlobalKey()),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (split.heading != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              split.heading!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 28,
                height: 1.9,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        _AyahLine(
          text: split.rest,
          number: ayah.ayahNo,
          selected: ayah.id == widget.selectedAyahId,
          bookmarked: widget.bookmarkedAyahIds.contains(ayah.id),
          isSajdah: ayah.sajdahType != null,
          following: following,
          followWordIndex: following ? widget.followWordIndex : -1,
          followFraction: following ? widget.followFraction : 0,
          followFractionListenable:
              following ? widget.followFractionListenable : null,
          onTap: () => widget.onSelectAyah(ayah),
        ),
      ],
    );
  }
}

/// سطر آية واحد: نصها العثماني حرفياً، وتظليل اختيارها
/// ينتقل بسلاسة، وإن كانت تُتلى الآن مسح التظليل كلمتها
/// الجارية من أول حرفها إلى آخره متدرجاً يقطع الحرف
/// نفسه، وما قبلها بلون مذهب هادئ، وشريط تقدمها تحتها.
class _AyahLine extends StatelessWidget {
  const _AyahLine({
    required this.text,
    required this.number,
    required this.selected,
    required this.bookmarked,
    required this.isSajdah,
    required this.following,
    required this.followWordIndex,
    required this.followFraction,
    required this.followFractionListenable,
    required this.onTap,
  });

  final String text;
  final int number;
  final bool selected;
  final bool bookmarked;
  final bool isSajdah;
  final bool following;
  final int followWordIndex;
  final double followFraction;
  final ValueListenable<double>? followFractionListenable;
  final VoidCallback onTap;

  /// كلمات الآية بمسحها عند كسر [fraction] من مدتها:
  /// ما نطق مذهب، والجارية يمسحها التظليل داخلها حرفاً
  /// حرفاً، وما لم يبلغ بحبره. وزن الخط واحد للكل فلا
  /// يعاد تشكيل السطر ولا يقفز النص مع كل كلمة.
  List<InlineSpan> _wordSpans(double fraction) {
    final List<String> words = ayahWords(text);
    final ({int wordIndex, double wordFraction}) sweep =
        wordSweepAt(words, fraction);
    final List<InlineSpan> spans = <InlineSpan>[];
    for (int i = 0; i < words.length; i++) {
      final bool last = i == words.length - 1;
      if (i == sweep.wordIndex) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: SweepWord(
              word: words[i],
              fraction: sweep.wordFraction,
            ),
          ),
        );
        if (!last) {
          spans.add(const TextSpan(text: ' '));
        }
      } else {
        spans.add(
          TextSpan(
            text: last ? words[i] : '${words[i]} ',
            style: TextStyle(
              color: i < sweep.wordIndex ? AppColors.goldDark : AppColors.ink,
            ),
          ),
        );
      }
    }
    return spans;
  }

  Widget _content(double fraction) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RichText(
          textDirection: TextDirection.rtl,
          text: TextSpan(
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 27,
              height: 1.9,
              color: AppColors.ink,
            ),
            children: [
              if (following) ..._wordSpans(fraction) else TextSpan(text: text),
              TextSpan(
                text: '  \uFD3F$number\uFD3E',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 20,
                  color: AppColors.goldDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (following)
                TextSpan(
                  text: '  تُتلى الآن',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
              if (isSajdah)
                TextSpan(
                  text: '  موضع سجدة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
              if (bookmarked)
                TextSpan(
                  text: '  عليها علامة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
              if (selected && !following)
                TextSpan(
                  text: '  مختارة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosque,
                  ),
                ),
            ],
          ),
        ),
        if (following) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: fraction.clamp(0, 1).toDouble(),
            minHeight: 3,
            backgroundColor: AppColors.paperWarm,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.mosque),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ValueListenable<double>? listenable =
        following ? followFractionListenable : null;
    return Semantics(
      button: true,
      selected: selected,
      label: 'الآية $number${selected ? '، مختارة' : ''}'
          '${following ? '، تُتلى الآن' : ''}'
          '${bookmarked ? '، عليها علامة' : ''}'
          '${isSajdah ? '، موضع سجدة' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: following || selected ? AppColors.mist : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: following
                  ? AppColors.mosque
                  : selected
                      ? AppColors.goldDark
                      : Colors.transparent,
              width: following ? 1.6 : 1.2,
            ),
          ),
          // سطر الآية الجارية وحده يعاد بناؤه كل إطار من
          // كسر تقدمها الحي، فالمسح سلس كاملاً بلا إعادة
          // بناء الصفحة وآياتها كلها ستين مرة في الثانية.
          child: listenable == null
              ? _content(followFraction)
              : ValueListenableBuilder<double>(
                  valueListenable: listenable,
                  builder: (BuildContext context, double fraction, _) =>
                      _content(fraction),
                ),
        ),
      ),
    );
  }
}

/// كلمة جارية يمسحها التظليل من أولها إلى آخرها: خلفية
/// وحبر يتدرجان من اليمين (بداية الكلمة العربية) بنسبة
/// ما نطق منها، فيقطع حد المسح الحرف الجاري نفسه ولا
/// يضاء حرف كامل قبل نطقه ولا يتأخر عنه. الكلمة تبقى
/// نصاً واحداً مشكلاً كما هو، فلا تنكسر حروفها المتصلة.
class SweepWord extends StatelessWidget {
  const SweepWord({super.key, required this.word, required this.fraction});

  final String word;

  /// كسر ما نطق من الكلمة 0..1.
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final double swept = fraction.clamp(0, 1).toDouble();
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: <Color>[AppColors.mist, Colors.transparent],
                stops: <double>[swept, swept],
              ),
            ),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (Rect bounds) => LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: <Color>[AppColors.mosqueDark, AppColors.ink],
            stops: <double>[swept, swept],
          ).createShader(bounds),
          child: Text(
            word,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 27,
              height: 1.9,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
    this.flipIcon = false,
    this.compact = false,
  });

  final String label;
  final HamishIcon icon;
  final bool active;

  /// null يعني معطّلاً عند حدّ السورة، ويبقى مكتوباً مقروءاً.
  final VoidCallback? onTap;
  final bool flipIcon;

  /// على الشاشة الصغيرة: خط وحشو أضيق حتى لا ينكسر اسم الزر.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      label: enabled ? label : '$label، غير متاحة عند حدّ السورة',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints:
              BoxConstraints(minHeight: 56, minWidth: compact ? 0 : 118),
          padding:
              EdgeInsets.symmetric(horizontal: compact ? 8 : 14, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.mosque
                : enabled
                    ? AppColors.paperWarm
                    : AppColors.paper,
            border: Border.all(
              color: active
                  ? AppColors.mosqueDark
                  : enabled
                      ? AppColors.goldDark
                      : AppColors.gold,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HamishIconView(
                icon: icon,
                size: compact ? 20 : 24,
                flipHorizontal: flipIcon,
                color: active
                    ? AppColors.paper
                    : enabled
                        ? AppColors.mosque
                        : AppColors.goldDark,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: compact ? 14.5 : 16,
                  fontWeight: FontWeight.w800,
                  color: active
                      ? AppColors.paper
                      : enabled
                          ? AppColors.ink
                          : AppColors.goldDark,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// الآية المختارة ومميزاتها أسفل الصفحة: نصها وموضعها
/// مكتوبان، وأدواتها كلها تحتها، وحدّا أول السورة وآخرها
/// مكتوبان لا صامتان.
class _SelectedAyahFeatures extends StatelessWidget {
  const _SelectedAyahFeatures({
    super.key,
    required this.surah,
    required this.selected,
    required this.bookmarked,
    required this.isListening,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    required this.onListen,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
  });

  final Surah surah;
  final Ayah selected;
  final bool bookmarked;
  final bool isListening;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onListen;
  final VoidCallback onTafsir;
  final VoidCallback onWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.goldDark, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            label: 'الآية المختارة: ${selected.ayahNo} من سورة '
                '${surah.nameAr}، صفحة ${selected.page}، '
                'الجزء ${selected.juz}',
            child: Text(
              'الآية المختارة: ${selected.ayahNo} من ${surah.nameAr}'
              ' · صفحة ${selected.page} · الجزء ${selected.juz}',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            selected.textUthmani,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 25,
              height: 1.9,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // ثلاثة أزرار في الصف على الهاتف وزرّان على الشاشة
              // الصغيرة، فلا يتكدس الشريط طولاً ولا يبعد النص.
              final int columns = constraints.maxWidth < 300 ? 2 : 3;
              final double toolWidth =
                  (constraints.maxWidth - 10 * (columns - 1)) / columns;
              Widget sized(Widget child) =>
                  SizedBox(width: toolWidth, child: child);
              final bool compact = toolWidth < 110;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  sized(_ToolButton(
                    compact: compact,
                    label: 'الآية السابقة',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: onPrevious,
                    flipIcon: true,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: 'الآية التالية',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: onNext,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: isListening ? 'إيقاف المتابعة' : 'استمع وتابع',
                    icon: isListening ? HamishIcon.pause : HamishIcon.play,
                    active: isListening,
                    onTap: onListen,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: 'تفسير',
                    icon: HamishIcon.mushaf,
                    active: false,
                    onTap: onTafsir,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: 'كلمة كلمة',
                    icon: HamishIcon.star,
                    active: false,
                    onTap: onWordByWord,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: bookmarked ? 'العلامة محفوظة' : 'علامة',
                    icon: HamishIcon.bookmark,
                    active: bookmarked,
                    onTap: onToggleBookmark,
                  )),
                  sized(_ToolButton(
                    compact: compact,
                    label: 'مشاركة',
                    icon: HamishIcon.lantern,
                    active: false,
                    onTap: onShare,
                  )),
                ],
              );
            },
          ),
          if (!hasPrevious || !hasNext) ...[
            const SizedBox(height: 8),
            Text(
              !hasPrevious
                  ? 'أنت عند أول آية في السورة.'
                  : 'أنت عند آخر آية في السورة.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
