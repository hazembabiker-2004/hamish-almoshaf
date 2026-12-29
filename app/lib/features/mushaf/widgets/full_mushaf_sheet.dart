import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_feature_sheet.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// حالة متابعة القارئ كما ينشرها المصحف للوح الكامل:
/// آية التلاوة الجارية الآن وإن كانت جلسة «استمع وتابع»
/// قائمة، فاللوح طريق آخر فوق المصحف لا يعيد بناء نفسه
/// من حالة أبيه، بل يسمع هذا الناشر وحده.
typedef MushafFollowState = ({int? ayahId, bool isListening});

/// عدد صفحات مصحف المدينة في بيانات التقسيم.
const int kMushafPageCount = 604;

/// فتح المصحف كاملاً من الأسفل: لوح شبه كامل يصعد بحركة
/// الهامش الهادئة، فيه صفحة المصحف المطبوع نفسها بترقيمها
/// 1..604 وآياتها التي تبدأ فيها من بيانات التقسيم،
/// تقلب بالسحب كما يقلب الكتاب العربي وبأيقونات مكتوبة
/// للصفحة والسور التالية والسابقة، وعودة مكتوبة للمصحف.
/// ضغط أي آية يفتح مميزاتها من الأسفل كما في صفحة السورة
/// (استمع وتابع، تفسير، كلمة كلمة، علامة، مشاركة، والسابقة
/// والتالية)، ومتابعة القارئ جارية داخل اللوح آية وكلمة
/// وحرفاً بسطر الآية نفسه، تنتقل لصفحتها الجارية وحدها
/// ما لم يتصفح القارئ بنفسه بعيداً عنها. يعيد آخر آية
/// اختارها القارئ داخل اللوح ليقف المصحف عندها بعد العودة.
Future<Ayah?> showFullMushafSheet(
  BuildContext context, {
  required QuranRepository repository,
  required List<Surah> surahs,
  required String basmalaText,
  required Ayah initialAyah,
  required Set<int> bookmarkedAyahIds,
  required ValueListenable<MushafFollowState> followState,
  required ValueListenable<double> followFraction,
  required Future<bool?> Function(Ayah ayah) onToggleBookmark,
  required void Function(Surah surah, Ayah ayah) onListen,
  required void Function(Surah surah, Ayah ayah) onTafsir,
  required void Function(Surah surah, Ayah ayah) onWordByWord,
  required void Function(Surah surah, Ayah ayah) onShare,
}) {
  return showHamishSheet<Ayah>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext sheetContext) {
      final Size size = MediaQuery.sizeOf(sheetContext);
      return SizedBox(
        height: size.height * 0.96,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: FullMushafSheet(
              repository: repository,
              surahs: surahs,
              basmalaText: basmalaText,
              initialAyah: initialAyah,
              bookmarkedAyahIds: bookmarkedAyahIds,
              followState: followState,
              followFraction: followFraction,
              onToggleBookmark: onToggleBookmark,
              onListen: onListen,
              onTafsir: onTafsir,
              onWordByWord: onWordByWord,
              onShare: onShare,
            ),
          ),
        ),
      );
    },
  );
}

/// لوح المصحف الكامل: صفحات المدينة الـ604 افتراضية كسولة
/// فلا تبنى إلا الصفحة الظاهرة وجارتاها، وآيات كل صفحة
/// تجلب عند قربها وحدها وتخزن آخر تسع صفحات فالتقليب ذهاباً
/// وعودة فوري، وسورة كبيرة لا تثقل اللوح لأن وحدته صفحة
/// واحدة بآياتها (أكثرها 42 آية) لا سورة كاملة أبداً.
class FullMushafSheet extends StatefulWidget {
  const FullMushafSheet({
    super.key,
    required this.repository,
    required this.surahs,
    required this.basmalaText,
    required this.initialAyah,
    required this.bookmarkedAyahIds,
    required this.followState,
    required this.followFraction,
    required this.onToggleBookmark,
    required this.onListen,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onShare,
  });

  final QuranRepository repository;
  final List<Surah> surahs;
  final String basmalaText;
  final Ayah initialAyah;
  final Set<int> bookmarkedAyahIds;
  final ValueListenable<MushafFollowState> followState;
  final ValueListenable<double> followFraction;
  final Future<bool?> Function(Ayah ayah) onToggleBookmark;
  final void Function(Surah surah, Ayah ayah) onListen;
  final void Function(Surah surah, Ayah ayah) onTafsir;
  final void Function(Surah surah, Ayah ayah) onWordByWord;
  final void Function(Surah surah, Ayah ayah) onShare;

  @override
  State<FullMushafSheet> createState() => _FullMushafSheetState();
}

class _FullMushafSheetState extends State<FullMushafSheet> {
  late final PageController _pageController;
  late int _currentPage;
  late Ayah _selectedAyah;
  late final Set<int> _bookmarkedAyahIds;
  late final Map<int, Surah> _surahById;

  /// آيات آخر صفحات فتحت، فالرجوع صفحة فوري بلا استعلام.
  final LinkedHashMap<int, List<Ayah>> _pageCache =
      LinkedHashMap<int, List<Ayah>>();
  final Set<int> _loadingPages = <int>{};
  final Set<int> _failedPages = <int>{};

  /// بدايات الصفحات بمعرفات الآيات الشاملة، بها تعرف صفحة
  /// أي آية جارية وصفحة أول كل سورة بلا استعلام لكل انتقال.
  List<int>? _pageStarts;

  final Map<int, GlobalKey> _ayahKeys = <int, GlobalKey>{};
  bool _userDragging = false;
  bool _initialRevealDone = false;

  /// صفحة القارئ التي تصفح المستخدم بعيداً عنها بيده أثناء
  /// التلاوة: لا تصارعه المتابعة بإرجاعه، وتعود وحدها متى
  /// تقدم القارئ لصفحة أخرى أو ضغط زر العودة لصفحته.
  int? _followSuppressedPage;

  MushafFollowState get _follow => widget.followState.value;

  int? get _followPage {
    final int? ayahId = _follow.ayahId;
    return ayahId == null ? null : _pageOfAyahId(ayahId);
  }

  bool get _followAway =>
      _follow.ayahId != null &&
      _followSuppressedPage != null &&
      _followPage == _followSuppressedPage &&
      _currentPage != _followPage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialAyah.page.clamp(1, kMushafPageCount);
    _selectedAyah = widget.initialAyah;
    _bookmarkedAyahIds = Set<int>.of(widget.bookmarkedAyahIds);
    _surahById = <int, Surah>{
      for (final Surah surah in widget.surahs) surah.id: surah,
    };
    _pageController = PageController(initialPage: _currentPage - 1);
    widget.followState.addListener(_onFollowChanged);
    unawaited(_loadPageStarts());
    unawaited(_loadPage(_currentPage));
  }

  @override
  void dispose() {
    widget.followState.removeListener(_onFollowChanged);
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadPageStarts() async {
    try {
      final List<int> starts =
          await widget.repository.divisionStarts(DivisionKind.page);
      if (!mounted || starts.length != kMushafPageCount) {
        return;
      }
      _pageStarts = starts;
      // متابعة كانت جارية قبل وصول البدايات تلحق بصفحتها الآن.
      _onFollowChanged();
      if (mounted) {
        setState(() {});
      }
    } on Object {
      // بلا بدايات تبقى الصفحات تقلب وتفتح بترقيمها،
      // ويتعطل انتقال السور والمتابعة بين الصفحات وحدها.
    }
  }

  /// جلب آيات صفحة واحدة وتخزينها، وجارتاها بعدها بهدوء
  /// فالتقليب التالي جاهز قبل ضغطه. صفحة فشلت تبقى
  /// مكتوبة بزر إعادة فتحها، ولا تعلق بقية الصفحات بها.
  Future<void> _loadPage(int page) async {
    if (page < 1 || page > kMushafPageCount) {
      return;
    }
    if (_pageCache.containsKey(page) || _loadingPages.contains(page)) {
      return;
    }
    _loadingPages.add(page);
    try {
      final List<Ayah> ayahs =
          await widget.repository.ayahsInDivision(DivisionKind.page, page);
      _pageCache.remove(page);
      _pageCache[page] = ayahs;
      while (_pageCache.length > 9) {
        _pageCache.remove(_pageCache.keys.first);
      }
      _failedPages.remove(page);
      if (!mounted) {
        return;
      }
      if ((page - _currentPage).abs() <= 1) {
        setState(() {});
      }
      if (page == _currentPage) {
        unawaited(_loadPage(page - 1));
        unawaited(_loadPage(page + 1));
        if (!_initialRevealDone) {
          _initialRevealDone = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _revealAyah(_selectedAyah.id, animate: false);
          });
        }
        final int? followAyahId = _follow.ayahId;
        if (followAyahId != null && _followPage == page && !_followAway) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _revealAyah(followAyahId, animate: true);
          });
        }
      }
    } on Object {
      _failedPages.add(page);
      if (mounted && page == _currentPage) {
        setState(() {});
      }
    } finally {
      _loadingPages.remove(page);
    }
  }

  /// صفحة آية بمعرفها الشامل من بدايات الصفحات بحثاً
  /// ثنائياً، فلا مسح لستمائة بداية مع كل آية جارية.
  int? _pageOfAyahId(int ayahId) {
    final List<int>? starts = _pageStarts;
    if (starts == null) {
      return ayahId == _selectedAyah.id ? _selectedAyah.page : null;
    }
    int low = 0;
    int high = starts.length - 1;
    int page = 1;
    while (low <= high) {
      final int mid = (low + high) ~/ 2;
      if (starts[mid] <= ayahId) {
        page = mid + 1;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return page;
  }

  Surah? _surahOfAyahId(int ayahId) {
    for (final Surah surah in widget.surahs) {
      if (ayahId >= surah.startAyahId && ayahId <= surah.endAyahId) {
        return surah;
      }
    }
    return null;
  }

  /// صفحة أول السورة التالية لما في الصفحة الحالية،
  /// ونهاية المصحف حد مكتوب لا زر صامت.
  int? get _nextSurahPage {
    final List<int>? starts = _pageStarts;
    if (starts == null || _currentPage >= kMushafPageCount) {
      return null;
    }
    final int lastAyahId = starts[_currentPage] - 1;
    final Surah? surah = _surahOfAyahId(lastAyahId);
    if (surah == null) {
      return null;
    }
    for (final Surah item in widget.surahs) {
      if (item.id > surah.id) {
        return _pageOfAyahId(item.startAyahId);
      }
    }
    return null;
  }

  /// صفحة أول السورة السابقة: من وسط سورة يعود لأولها
  /// أولاً، ومن أولها يعود لأول التي قبلها.
  int? get _previousSurahPage {
    final List<int>? starts = _pageStarts;
    if (starts == null || _currentPage <= 1) {
      return null;
    }
    final int firstAyahId = starts[_currentPage - 1];
    final Surah? surah = _surahOfAyahId(firstAyahId);
    if (surah == null) {
      return null;
    }
    if (firstAyahId > surah.startAyahId) {
      return _pageOfAyahId(surah.startAyahId);
    }
    Surah? previous;
    for (final Surah item in widget.surahs) {
      if (item.id < surah.id) {
        previous = item;
      }
    }
    return previous == null ? null : _pageOfAyahId(previous.startAyahId);
  }

  /// انتقال لصفحة: القريبة تنزلق بحركة الهامش كما تقلب
  /// الورقة، والبعيدة (بدء تلاوة في موضع آخر) تقفز فلا
  /// تمر بمئات الصفحات. تصفح يدوي بعيداً عن صفحة القارئ
  /// يكبح إرجاع المتابعة لهذه الصفحة وحدها.
  void _goToPage(int page, {required bool manual}) {
    final int target = page.clamp(1, kMushafPageCount);
    if (manual) {
      final int? followPage = _followPage;
      _followSuppressedPage =
          followPage != null && target != followPage ? followPage : null;
    }
    if (target == _currentPage) {
      if (mounted) {
        setState(() {});
      }
      return;
    }
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion || (target - _currentPage).abs() > 2) {
      _pageController.jumpToPage(target - 1);
    } else {
      unawaited(
        _pageController.animateToPage(
          target - 1,
          duration: HamishMotion.page,
          curve: HamishMotion.curve,
        ),
      );
    }
  }

  void _onPageChanged(int index) {
    final int page = index + 1;
    final bool manual = _userDragging;
    setState(() => _currentPage = page);
    if (manual) {
      final int? followPage = _followPage;
      _followSuppressedPage =
          followPage != null && page != followPage ? followPage : null;
    }
    unawaited(_loadPage(page));
  }

  /// متابعة القارئ داخل اللوح: آية جارية جديدة تظلَّل
  /// وتمسح كلمتها وحرفها بسطرها نفسه، وإن انتقلت لصفحة
  /// أخرى انتقل اللوح لصفحتها وحدها، وإن بقيت في الصفحة
  /// مررت إليها بهدوء إن خرجت عن منطقة الرؤية المريحة.
  void _onFollowChanged() {
    if (!mounted) {
      return;
    }
    setState(() {});
    final int? ayahId = _follow.ayahId;
    if (ayahId == null) {
      _followSuppressedPage = null;
      return;
    }
    final int? page = _pageOfAyahId(ayahId);
    if (page == null) {
      return;
    }
    if (_followSuppressedPage != null && page == _followSuppressedPage) {
      return;
    }
    _followSuppressedPage = null;
    if (page != _currentPage) {
      _goToPage(page, manual: false);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _revealAyah(ayahId, animate: true);
      });
    }
  }

  /// إظهار آية في صفحتها الحالية إن لم تكن ظاهرة براحة،
  /// فلا تقفز الصفحة مع كل آية وهي أمام العين أصلاً.
  void _revealAyah(int ayahId, {required bool animate}) {
    if (!mounted) {
      return;
    }
    final BuildContext? ayahContext = _ayahKeys[ayahId]?.currentContext;
    if (ayahContext == null) {
      return;
    }
    final RenderObject? render = ayahContext.findRenderObject();
    if (render is RenderBox && render.hasSize) {
      final double top = render.localToGlobal(Offset.zero).dy;
      final double bottom = top + render.size.height;
      final double height = MediaQuery.sizeOf(context).height;
      if (top >= height * 0.14 && bottom <= height * 0.8) {
        return;
      }
    }
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    unawaited(
      Scrollable.ensureVisible(
        ayahContext,
        alignment: 0.3,
        duration: animate && !reduceMotion ? HamishMotion.page : Duration.zero,
        curve: HamishMotion.curve,
      ),
    );
  }

  Surah _surahOf(Ayah ayah) => _surahById[ayah.surahId] ?? widget.surahs.first;

  /// ضغط آية يختارها ويفتح مميزاتها من الأسفل فوق اللوح،
  /// كما تضغط في صفحة السورة تماماً.
  void _openAyahFeatures(Ayah ayah) {
    setState(() => _selectedAyah = ayah);
    unawaited(
      showAyahFeatureSheet<void>(
        context,
        title: 'مميزات الآية',
        builder: (BuildContext sheetContext) => _AyahFeaturesContent(
          repository: widget.repository,
          surahs: widget.surahs,
          initialAyah: ayah,
          bookmarkedAyahIds: _bookmarkedAyahIds,
          followState: widget.followState,
          onAyahChanged: (Ayah changed) {
            if (!mounted) {
              return;
            }
            setState(() => _selectedAyah = changed);
            final int page = changed.page.clamp(1, kMushafPageCount);
            if (page != _currentPage) {
              _goToPage(page, manual: true);
            } else {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _revealAyah(changed.id, animate: true);
              });
            }
          },
          onBookmarkChanged: (int ayahId, bool saved) {
            if (!mounted) {
              return;
            }
            setState(() {
              if (saved) {
                _bookmarkedAyahIds.add(ayahId);
              } else {
                _bookmarkedAyahIds.remove(ayahId);
              }
            });
          },
          onToggleBookmark: widget.onToggleBookmark,
          onListen: (Surah surah, Ayah chosen) {
            Navigator.of(sheetContext).pop();
            widget.onListen(surah, chosen);
          },
          onTafsir: widget.onTafsir,
          onWordByWord: widget.onWordByWord,
          onShare: widget.onShare,
        ),
      ),
    );
  }

  void _close() {
    Navigator.of(context).pop<Ayah>(_selectedAyah);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            'المصحف كاملاً',
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                        ),
                        Text(
                          'صفحة صفحة بترقيم المصحف المطبوع، '
                          'واضغط أي آية لمميزاتها.',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Semantics(
                    button: true,
                    label: 'عودة إلى صفحة المصحف',
                    onTap: _close,
                    child: ExcludeSemantics(
                      child: InkWell(
                        onTap: _close,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 104,
                            minHeight: 56,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.paperWarm,
                            border: Border.all(color: AppColors.goldDark),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              HamishIconView(
                                icon: HamishIcon.chevron,
                                size: 18,
                                flipHorizontal: true,
                                color: AppColors.mosque,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'عودة',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 16,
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
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: NotificationListener<ScrollNotification>(
              onNotification: (ScrollNotification notification) {
                if (notification is ScrollStartNotification &&
                    notification.metrics.axis == Axis.horizontal) {
                  _userDragging = notification.dragDetails != null;
                } else if (notification is ScrollEndNotification &&
                    notification.metrics.axis == Axis.horizontal) {
                  _userDragging = false;
                }
                return false;
              },
              child: PageView.builder(
                controller: _pageController,
                itemCount: kMushafPageCount,
                onPageChanged: _onPageChanged,
                itemBuilder: (BuildContext context, int index) {
                  return _pageView(index + 1);
                },
              ),
            ),
          ),
        ),
        // زر العودة لصفحة القارئ يصعد بهدوء متى تصفح
        // المستخدم بعيداً عنها أثناء التلاوة، ويختفي بعودته.
        AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : HamishMotion.overlap,
          switchInCurve: HamishMotion.curve,
          switchOutCurve: HamishMotion.reverseCurve,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: SizeTransition(
                sizeFactor: animation,
                axisAlignment: -1,
                child: child,
              ),
            );
          },
          child: _followAway
              ? Padding(
                  key: const ValueKey<String>('return-to-reciter'),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: FilledButton(
                      onPressed: () {
                        final int? page = _followPage;
                        _followSuppressedPage = null;
                        if (page != null) {
                          _goToPage(page, manual: false);
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mosque,
                        foregroundColor: AppColors.paper,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('العودة إلى صفحة القارئ'),
                    ),
                  ),
                )
              : const SizedBox.shrink(
                  key: ValueKey<String>('no-return'),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: _navigationBar(),
        ),
      ],
    );
  }

  /// شريط التقليب أسفل اللوح: السورة والصفحة السابقتان
  /// يميناً كما يرجع في الكتاب العربي، والتاليتان يساراً،
  /// ورقم الصفحة بينهما مكتوباً، وحدّا أول المصحف وآخره
  /// معطّلان مكتوبي السبب لا صامتين.
  Widget _navigationBar() {
    final int? previousSurah = _previousSurahPage;
    final int? nextSurah = _nextSurahPage;
    return SizedBox(
      height: 90,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _NavButton(
              label: 'السورة السابقة',
              icon: HamishIcon.mushaf,
              flipIcon: true,
              disabledNote: 'غير متاحة عند أول المصحف',
              onTap: previousSurah == null
                  ? null
                  : () => _goToPage(previousSurah, manual: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _NavButton(
              label: 'الصفحة السابقة',
              icon: HamishIcon.chevron,
              flipIcon: true,
              disabledNote: 'غير متاحة عند أول المصحف',
              onTap: _currentPage <= 1
                  ? null
                  : () => _goToPage(_currentPage - 1, manual: true),
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            liveRegion: true,
            label: 'صفحة $_currentPage من $kMushafPageCount',
            child: ExcludeSemantics(
              child: Container(
                width: 78,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  border: Border.all(color: AppColors.gold),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$_currentPage',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 19,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                    Text(
                      'من $kMushafPageCount',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 12.5,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _NavButton(
              label: 'الصفحة التالية',
              icon: HamishIcon.chevron,
              disabledNote: 'غير متاحة عند آخر المصحف',
              onTap: _currentPage >= kMushafPageCount
                  ? null
                  : () => _goToPage(_currentPage + 1, manual: true),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _NavButton(
              label: 'السورة التالية',
              icon: HamishIcon.mushaf,
              disabledNote: 'غير متاحة عند آخر المصحف',
              onTap: nextSurah == null
                  ? null
                  : () => _goToPage(nextSurah, manual: true),
            ),
          ),
        ],
      ),
    );
  }

  /// صفحة واحدة بإطار الهامش: اسم سورتها وجزؤها فوقها،
  /// ورقمها تحتها، وآياتها كسولة داخلها فلا يبنى منها إلا
  /// ما حول الشاشة ولو طالت آياتها، وخطها يكبر على الواسعة.
  Widget _pageView(int page) {
    final List<Ayah>? ayahs = _pageCache[page];
    if (ayahs == null) {
      if (!_failedPages.contains(page)) {
        unawaited(_loadPage(page));
      }
      return _pageFrame(
        page: page,
        marginLabel: 'صفحة $page',
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _failedPages.contains(page)
                        ? 'تعذر فتح صفحة $page، حاول مرة أخرى.'
                        : 'جارٍ فتح صفحة $page…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
                if (_failedPages.contains(page)) ...[
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: FilledButton(
                      onPressed: () {
                        setState(() => _failedPages.remove(page));
                        unawaited(_loadPage(page));
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mosque,
                        foregroundColor: AppColors.paper,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('إعادة فتح الصفحة'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    if (_ayahKeys.length > 320) {
      // مفاتيح آيات صفحات غادرت منذ زمن لا تلزم؛ الحالية
      // وجارتاها تبقى لتمرير المتابعة إليها بدقة.
      final Set<int> keep = <int>{
        for (final int near in <int>[page - 1, page, page + 1])
          for (final Ayah ayah in _pageCache[near] ?? const <Ayah>[]) ayah.id,
      };
      _ayahKeys.removeWhere((int id, GlobalKey _) => !keep.contains(id));
    }
    final List<String> surahNames = <String>[];
    for (final Ayah ayah in ayahs) {
      final String name = _surahOf(ayah).nameAr;
      if (!surahNames.contains(name)) {
        surahNames.add(name);
      }
    }
    final int? juz = ayahs.isEmpty ? null : ayahs.first.juz;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double fontSize = constraints.maxWidth >= 700
            ? 30
            : constraints.maxWidth >= 430
                ? 28
                : 26;
        return _pageFrame(
          page: page,
          marginLabel: surahNames.isEmpty
              ? 'صفحة $page'
              : 'سورة ${surahNames.join(' وسورة ')}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        surahNames.isEmpty
                            ? 'صفحة $page'
                            : 'سورة ${surahNames.join(' · سورة ')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 21,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    if (juz != null)
                      Text(
                        'الجزء $juz',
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
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                color: AppColors.gold,
              ),
              Expanded(
                child: ayahs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'لا آيات تبدأ في هذه الصفحة في بيانات المصحف.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        cacheExtent: 700,
                        itemCount: ayahs.length,
                        itemBuilder: (BuildContext context, int index) {
                          final Ayah ayah = ayahs[index];
                          return RepaintBoundary(
                            key: ValueKey<int>(ayah.id),
                            child: _ayahBlock(ayah, fontSize),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                        child: Container(height: 1, color: AppColors.gold)),
                    const SizedBox(width: 12),
                    Semantics(
                      label: 'صفحة $page من $kMushafPageCount',
                      child: ExcludeSemantics(
                        child: Text(
                          '﴿ $page ﴾',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 19,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Container(height: 1, color: AppColors.gold)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _pageFrame({
    required int page,
    required String marginLabel,
    required Widget child,
  }) {
    return Semantics(
      container: true,
      label: 'صفحة $page من $kMushafPageCount',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.paper,
          border: Border.all(color: AppColors.mosque, width: 1.4),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.gold, width: 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HamishMarginStrip(label: marginLabel, width: 34),
              Container(width: 1, color: AppColors.gold),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  /// آية في الصفحة: لافتة سورتها وبسملتها إن بدأت هنا كما
  /// في المطبوع، ثم سطرها نفسه بتظليل اختيارها ومسح
  /// متابعة القارئ كلمة وحرفاً كما في صفحة السورة.
  Widget _ayahBlock(Ayah ayah, double fontSize) {
    final Surah surah = _surahOf(ayah);
    final bool startsSurah = ayah.ayahNo == 1;
    final ({String? heading, String rest}) split = startsSurah && surah.id != 1
        ? splitBasmalaForDisplay(ayah.textUthmani, widget.basmalaText)
        : (heading: null, rest: ayah.textUthmani);
    final bool following = ayah.id == _follow.ayahId;
    return Column(
      key: _ayahKeys.putIfAbsent(ayah.id, () => GlobalKey()),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (startsSurah) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.paperWarm,
              border: Border.all(color: AppColors.goldDark, width: 1.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  'سورة ${surah.nameAr}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 27,
                    height: 1.35,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
                Text(
                  '${surah.ayahCount} آية · '
                  '${revelationLabel(surah.revelationType)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13.5,
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ),
          ),
          if (split.heading != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                split.heading!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: fontSize + 1,
                  height: 1.9,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
        ],
        AyahLine(
          text: split.rest,
          number: ayah.ayahNo,
          selected: ayah.id == _selectedAyah.id,
          bookmarked: _bookmarkedAyahIds.contains(ayah.id),
          isSajdah: ayah.sajdahType != null,
          following: following,
          followWordIndex: -1,
          followFraction: 0,
          followFractionListenable: following ? widget.followFraction : null,
          fontSize: fontSize,
          onTap: () => _openAyahFeatures(ayah),
        ),
      ],
    );
  }
}

/// زر تقليب مكتوب الاسم بأيقونة، وحدّه معطّل مكتوب السبب.
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.disabledNote,
    required this.onTap,
    this.flipIcon = false,
  });

  final String label;
  final HamishIcon icon;
  final String disabledNote;
  final VoidCallback? onTap;
  final bool flipIcon;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: enabled ? label : '$label، $disabledNote',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: BoxDecoration(
              color: enabled ? AppColors.paperWarm : AppColors.paper,
              border: Border.all(
                color: enabled ? AppColors.goldDark : AppColors.gold,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HamishIconView(
                  icon: icon,
                  size: 22,
                  flipHorizontal: flipIcon,
                  color: enabled ? AppColors.mosque : AppColors.goldDark,
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13.5,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                    color: enabled ? AppColors.ink : AppColors.goldDark,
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

/// محتوى لوح مميزات آية داخل المصحف الكامل: موضعها
/// مكتوب وأدواتها كما في صفحة السورة، والسابقة والتالية
/// تنتقلان بآية المصحف نفسه ولو عبرتا صفحة أو سورة،
/// فيتحرك اللوح خلف اللوح الصغير لصفحتها الجديدة.
class _AyahFeaturesContent extends StatefulWidget {
  const _AyahFeaturesContent({
    required this.repository,
    required this.surahs,
    required this.initialAyah,
    required this.bookmarkedAyahIds,
    required this.followState,
    required this.onAyahChanged,
    required this.onBookmarkChanged,
    required this.onToggleBookmark,
    required this.onListen,
    required this.onTafsir,
    required this.onWordByWord,
    required this.onShare,
  });

  final QuranRepository repository;
  final List<Surah> surahs;
  final Ayah initialAyah;
  final Set<int> bookmarkedAyahIds;
  final ValueListenable<MushafFollowState> followState;
  final ValueChanged<Ayah> onAyahChanged;
  final void Function(int ayahId, bool saved) onBookmarkChanged;
  final Future<bool?> Function(Ayah ayah) onToggleBookmark;
  final void Function(Surah surah, Ayah ayah) onListen;
  final void Function(Surah surah, Ayah ayah) onTafsir;
  final void Function(Surah surah, Ayah ayah) onWordByWord;
  final void Function(Surah surah, Ayah ayah) onShare;

  @override
  State<_AyahFeaturesContent> createState() => _AyahFeaturesContentState();
}

class _AyahFeaturesContentState extends State<_AyahFeaturesContent> {
  late Ayah _ayah;
  late final Map<int, Surah> _surahById;
  bool _moving = false;

  Surah get _surah => _surahById[_ayah.surahId] ?? widget.surahs.first;

  int get _maxAyahId {
    int max = 0;
    for (final Surah surah in widget.surahs) {
      if (surah.endAyahId > max) {
        max = surah.endAyahId;
      }
    }
    return max;
  }

  @override
  void initState() {
    super.initState();
    _ayah = widget.initialAyah;
    _surahById = <int, Surah>{
      for (final Surah surah in widget.surahs) surah.id: surah,
    };
  }

  Future<void> _moveTo(int ayahId) async {
    if (_moving || ayahId < 1 || ayahId > _maxAyahId) {
      return;
    }
    _moving = true;
    try {
      final Ayah next = await widget.repository.ayahById(ayahId);
      if (!mounted) {
        return;
      }
      setState(() => _ayah = next);
      widget.onAyahChanged(next);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذر فتح الآية المجاورة، حاول مرة أخرى.',
              style: TextStyle(fontFamily: 'IBMPlexSansArabic'),
            ),
          ),
        );
      }
    } finally {
      _moving = false;
    }
  }

  Future<void> _toggleBookmark() async {
    final bool? saved = await widget.onToggleBookmark(_ayah);
    if (!mounted || saved == null) {
      return;
    }
    widget.onBookmarkChanged(_ayah.id, saved);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Surah surah = _surah;
    final bool bookmarked = widget.bookmarkedAyahIds.contains(_ayah.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          label: 'الآية ${_ayah.ayahNo} من سورة ${surah.nameAr}، '
              'صفحة ${_ayah.page}، الجزء ${_ayah.juz}',
          child: ExcludeSemantics(
            child: Text(
              'الآية ${_ayah.ayahNo} من سورة ${surah.nameAr} · '
              'صفحة ${_ayah.page} · الجزء ${_ayah.juz}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                height: 1.5,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<MushafFollowState>(
          valueListenable: widget.followState,
          builder: (BuildContext context, MushafFollowState follow, _) {
            final List<Widget> tools = <Widget>[
              AyahToolButton(
                compact: true,
                label: 'الآية السابقة',
                icon: HamishIcon.chevron,
                active: false,
                flipIcon: true,
                disabledNote: 'غير متاحة عند أول المصحف',
                onTap: _ayah.id <= 1
                    ? null
                    : () => unawaited(_moveTo(_ayah.id - 1)),
              ),
              AyahToolButton(
                compact: true,
                label: 'الآية التالية',
                icon: HamishIcon.chevron,
                active: false,
                disabledNote: 'غير متاحة عند آخر المصحف',
                onTap: _ayah.id >= _maxAyahId
                    ? null
                    : () => unawaited(_moveTo(_ayah.id + 1)),
              ),
              AyahToolButton(
                compact: true,
                label: follow.isListening ? 'إيقاف المتابعة' : 'استمع وتابع',
                icon: follow.isListening ? HamishIcon.pause : HamishIcon.play,
                active: follow.isListening,
                onTap: () => widget.onListen(surah, _ayah),
              ),
              AyahToolButton(
                compact: true,
                label: 'تفسير',
                icon: HamishIcon.mushaf,
                active: false,
                onTap: () => widget.onTafsir(surah, _ayah),
              ),
              AyahToolButton(
                compact: true,
                label: 'كلمة كلمة',
                icon: HamishIcon.star,
                active: false,
                onTap: () => widget.onWordByWord(surah, _ayah),
              ),
              AyahToolButton(
                compact: true,
                label: bookmarked ? 'العلامة محفوظة' : 'علامة',
                icon: HamishIcon.bookmark,
                active: bookmarked,
                onTap: () => unawaited(_toggleBookmark()),
              ),
              AyahToolButton(
                compact: true,
                label: 'مشاركة',
                icon: HamishIcon.lantern,
                active: false,
                onTap: () => widget.onShare(surah, _ayah),
              ),
            ];
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final int columns = constraints.maxWidth >= 620 ? 7 : 3;
                final double toolWidth =
                    (constraints.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final Widget tool in tools)
                      SizedBox(width: toolWidth, child: tool),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}
