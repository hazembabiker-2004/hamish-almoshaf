import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_sheet.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _ReciterFilter { all, learn, sudanese, general, favorites, complete }

/// شاشة القراء على بنية أنصت: بحث عربي متسامح وشرائح خيارات،
/// «تعلّم التلاوة» بارز بالمشايخ الثلاثة، ومشايخ السودان
/// الخمسة عشر أولاً، ثم مشايخ العالم الموثقون في فهرس mp3quran
/// الرسمي المرخص (مضمّناً في التطبيق، ولا مصدر ملغي).
/// كل شيخ مرة واحدة مهما تعددت رواياته: دائرة صورة واسمه
/// تحتها فقط، ورواياته تختار من صفحته. الشبكة كسولة فلا
/// تبنى مئات العناصر دفعة واحدة، وبحث الاسم على فهرس
/// مطبّع مخزن تظهر نتائجه من أولها مباشرة، والمفضلة
/// محفوظة على الهاتف لكل رواية بعينها كما كانت.
class RecitersScreen extends StatefulWidget {
  const RecitersScreen({
    super.key,
    this.audioGateway,
    this.repository,
  });

  /// بوابة الصوت؛ يمررها الهيكل محوّلاً حقيقياً إلى محرك الصوت،
  /// وغيابها ينشئ المحوّل الحقيقي نفسه هنا.
  final ReciterAudioGateway? audioGateway;

  /// مستودع المصحف المشترك؛ يمرره الهيكل نفسه الذي يشاركه
  /// المصحف والورد والإعدادات إلى لوح المعلّم، وغيابه ينشئ
  /// مستودع بذرة Tanzil الحقيقي في اللوح عند فتحه.
  final QuranRepository? repository;

  @override
  State<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends State<RecitersScreen> {
  static const String _favoritesKey = 'hamish_reciter_favorites';

  _ReciterFilter _filter = _ReciterFilter.all;
  String _query = '';

  /// عبارة البحث مطبّعة مرة واحدة عند كتابتها، لا مع كل
  /// شيخ في كل بناء.
  String _normalizedQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  /// مشايخ تعلّم التلاوة بهويات ثابتة، ففهرس بحثهم المخزن
  /// لا يعاد بناؤه مع كل إطار.
  static final List<ReciterSheikh> _teacherSheikhs = <ReciterSheikh>[
    for (final Reciter teacher in kTeachers)
      ReciterSheikh(mushafs: <Reciter>[teacher]),
  ];

  /// نص بحث كل شيخ مطبّعاً مرة واحدة في عمر التطبيق: اسمه
  /// ورواياته وبلده، وصورته بلا مسافات لمطابقة «عبدالصمد»
  /// بـ«عبد الصمد». البحث بعدها احتواء نصي فقط.
  static final Expando<(String, String)> _searchHaystacks =
      Expando<(String, String)>();
  final Set<String> _favorites = <String>{};
  late final ReciterAudioGateway _gateway;
  CoreReciterAudioGateway? _ownedGateway;

  @override
  void initState() {
    super.initState();
    _gateway =
        widget.audioGateway ?? (_ownedGateway = CoreReciterAudioGateway());
    unawaited(_loadFavorites());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _ownedGateway?.dispose();
    super.dispose();
  }

  Future<void> _loadFavorites() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      final List<String> saved =
          prefs.getStringList(_favoritesKey) ?? const <String>[];
      if (mounted && saved.isNotEmpty) {
        setState(() => _favorites.addAll(saved));
      }
    } on Object {
      // بلا مفضلة محفوظة نبدأ فارغين بصدق.
    }
  }

  (String, String) _haystack(ReciterSheikh sheikh) {
    final (String, String)? cached = _searchHaystacks[sheikh];
    if (cached != null) {
      return cached;
    }
    final StringBuffer buffer = StringBuffer(normalizeArabicName(sheikh.name));
    for (final Reciter mushaf in sheikh.mushafs) {
      buffer
        ..write(' ')
        ..write(normalizeArabicName(mushaf.riwaya))
        ..write(' ')
        ..write(normalizeArabicName(mushaf.country));
    }
    final String haystack = buffer.toString();
    final (String, String) value = (haystack, haystack.replaceAll(' ', ''));
    _searchHaystacks[sheikh] = value;
    return value;
  }

  /// البحث يجد الشيخ باسمه أو بأي رواية من رواياته أو بلده،
  /// فمن بحث «ورش» وجد مشايخها ولو لم تكن روايتهم الأولى،
  /// ومن بحث كلمات متفرقة «عبد الباسط ورش» وجد من تجتمع
  /// فيه كلها، وبلا مسافات «عبدالصمد» يجد «عبد الصمد».
  bool _matches(ReciterSheikh sheikh) {
    final String query = _normalizedQuery;
    if (query.isEmpty) {
      return true;
    }
    final (String haystack, String compact) = _haystack(sheikh);
    if (compact.contains(query.replaceAll(' ', ''))) {
      return true;
    }
    for (final String token in query.split(' ')) {
      if (token.isNotEmpty && !haystack.contains(token)) {
        return false;
      }
    }
    return true;
  }

  /// نتائج البحث والتصفية تظهر من أولها مباشرة: أي تغيير
  /// فيهما يعيد التمرير إلى الأعلى فلا تبقى النتائج خلف
  /// موضع تمرير قديم.
  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _normalizedQuery = normalizeArabicName(value);
    });
    _scrollToTop();
  }

  void _setFilter(_ReciterFilter filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    _scrollToTop();
  }

  bool _isFavorite(ReciterSheikh sheikh) =>
      sheikh.mushafs.any((Reciter mushaf) => _favorites.contains(mushaf.id));

  void _openReciter(ReciterSheikh sheikh) {
    showHamishSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReciterSheet(
        reciter: sheikh.representative,
        mushafs: sheikh.mushafs,
        audioGateway: _gateway,
        isFavorite: (Reciter mushaf) => _favorites.contains(mushaf.id),
        onToggleFavoriteFor: _toggleFavorite,
      ),
    );
  }

  void _openTeacher(Reciter teacher) {
    showHamishSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TeacherSheet(
        teacher: teacher,
        audioGateway: _gateway,
        repository: widget.repository,
        favorite: _favorites.contains(teacher.id),
        onToggleFavorite: () => _toggleFavorite(teacher),
      ),
    );
  }

  void _toggleFavorite(Reciter reciter) {
    setState(() {
      if (_favorites.contains(reciter.id)) {
        _favorites.remove(reciter.id);
      } else {
        _favorites.add(reciter.id);
      }
    });
    unawaited(_saveFavorites());
  }

  /// ضغط مطول على دائرة الشيخ: إن كانت أي رواية له مفضلة
  /// أزيلت رواياته كلها من المفضلة، وإلا فضّلت روايته
  /// الأولى. مفضلة كل رواية من صفحته تبقى بعينها.
  void _toggleSheikhFavorite(ReciterSheikh sheikh) {
    setState(() {
      if (_isFavorite(sheikh)) {
        _favorites.removeAll(
          sheikh.mushafs.map((Reciter mushaf) => mushaf.id),
        );
      } else {
        _favorites.add(sheikh.representative.id);
      }
    });
    unawaited(_saveFavorites());
  }

  Future<void> _saveFavorites() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      await prefs.setStringList(_favoritesKey, _favorites.toList());
    } on Object {
      // الحفظ تعذر هذه المرة؛ الاختيار يعمل في الجلسة.
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _normalizedQuery = '';
    });
    _scrollToTop();
  }

  /// أعمدة دوائر القراء بحسب العرض وخط النظام: ثلاثة على
  /// الهاتف، وأكثر على الشاشات الواسعة، وأقل مع خط كبير.
  int _columns(double width, double textScale) {
    final int base = width >= 1024
        ? 6
        : width >= 760
            ? 5
            : width >= 540
                ? 4
                : width >= 300
                    ? 3
                    : 2;
    return textScale >= 1.6 && base > 2 ? base - 1 : base;
  }

  /// ارتفاع عنصر القارئ: الدائرة والاسم بسطرين تحتها،
  /// ويكبر مع خط النظام فلا يقص الاسم.
  double _itemHeight(double width, int columns, double textScale) {
    final double itemWidth = (width - 14 * (columns - 1)) / columns;
    final double diameter = (itemWidth * 0.84).clamp(64, 104);
    return diameter + 13 + 17.5 * 1.45 * 2 * textScale;
  }

  /// شبكة كسولة: عنصر القارئ يبنى عند اقترابه من الشاشة فقط،
  /// فمئات قراء العالم لا يثقلون أول إطار.
  /// دائرة شيخ واحد واسمه فقط؛ المعلم يفتح لوح الآيات،
  /// وغيره صفحته برواياته للاختيار.
  Widget _card(ReciterSheikh sheikh) {
    final Reciter representative = sheikh.representative;
    final bool teacher = representative.group == ReciterGroup.teacher;
    return RepaintBoundary(
      child: ReciterCard(
        reciter: representative,
        mushafs: sheikh.mushafs,
        favorite: _isFavorite(sheikh),
        actionLabel: teacher ? 'تعلّم معه' : 'افتح صفحته',
        onOpen: () =>
            teacher ? _openTeacher(representative) : _openReciter(sheikh),
        onToggleFavorite: () => _toggleSheikhFavorite(sheikh),
      ),
    );
  }

  Widget _gridSliver(List<ReciterSheikh> reciters) {
    if (reciters.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _filter == _ReciterFilter.favorites && _query.trim().isEmpty
                    ? 'لا مفضلين بعد؛ افتح صفحة أي قارئ وفضّله من هناك.'
                    : 'لا قارئ بهذا الاسم في القائمة، جرّب كلمة أقصر.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
              if (_query.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: _clearSearch,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosqueDark,
                      side: BorderSide(color: AppColors.goldDark, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('امسح البحث وأظهر كل القراء'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    // القوائم الصغيرة (المشايخ الثلاثة ونتائج بحث ضيقة) تبنى
    // كاملة فلا يختفي آخرها خلف كسل الشبكة؛ والكبيرة كسولة.
    if (reciters.length <= 6) {
      return SliverToBoxAdapter(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double width = constraints.maxWidth;
            final double textScale = MediaQuery.textScalerOf(context).scale(1);
            final int columns = _columns(width, textScale);
            final double itemWidth = (width - 14 * (columns - 1)) / columns;
            return Wrap(
              spacing: 14,
              runSpacing: 18,
              children: [
                for (final ReciterSheikh sheikh in reciters)
                  SizedBox(
                    width: itemWidth,
                    height: _itemHeight(width, columns, textScale),
                    child: _card(sheikh),
                  ),
              ],
            );
          },
        ),
      );
    }
    return SliverLayoutBuilder(
      builder: (BuildContext context, constraints) {
        final double width = constraints.crossAxisExtent;
        final double textScale = MediaQuery.textScalerOf(context).scale(1);
        final int columns = _columns(width, textScale);
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 18,
            crossAxisSpacing: 14,
            mainAxisExtent: _itemHeight(width, columns, textScale),
          ),
          itemCount: reciters.length,
          itemBuilder: (BuildContext context, int index) =>
              _card(reciters[index]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // القوائم المطلوبة للتصفية الحالية وحدها تحسب، فلا
    // يرشح الكتالوج كله خمس مرات مع كل حرف بحث.
    final List<ReciterSheikh> teachers = _filter == _ReciterFilter.learn
        ? _teacherSheikhs.where(_matches).toList()
        : const <ReciterSheikh>[];
    final List<ReciterSheikh> sudanese =
        _filter == _ReciterFilter.all || _filter == _ReciterFilter.sudanese
            ? kSudaneseSheikhs.where(_matches).toList()
            : const <ReciterSheikh>[];
    // مشايخ العالم بلا تكرار: الأساسيون وعفيف وكتالوج العالم
    // كله الموثق من mp3quran مضمّناً في التطبيق بلا شبكة،
    // وكل شيخ مرة واحدة برواياته كلها في صفحته.
    final List<ReciterSheikh> general =
        _filter == _ReciterFilter.all || _filter == _ReciterFilter.general
            ? kGeneralSheikhs.where(_matches).toList()
            : const <ReciterSheikh>[];
    final List<ReciterSheikh> favorites = _filter == _ReciterFilter.favorites
        ? <ReciterSheikh>[..._teacherSheikhs, ...kAllSheikhs]
            .where((ReciterSheikh s) => _isFavorite(s) && _matches(s))
            .toList()
        : const <ReciterSheikh>[];
    final List<ReciterSheikh> complete = _filter == _ReciterFilter.complete
        ? kAllSheikhs
            .where((ReciterSheikh s) => s.hasCompleteMushaf && _matches(s))
            .toList()
        : const <ReciterSheikh>[];
    final int totalShown = switch (_filter) {
      _ReciterFilter.learn => teachers.length,
      _ReciterFilter.sudanese => sudanese.length,
      _ReciterFilter.general => general.length,
      _ReciterFilter.favorites => favorites.length,
      _ReciterFilter.complete => complete.length,
      _ReciterFilter.all => sudanese.length + general.length,
    };

    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            controller: _scrollController,
            // ذاكرة بناء حول الشاشة فتظهر أول نتائج البحث
            // فوراً رغم رأس الشاشة وشرائحها، بلا بناء الكل.
            cacheExtent: 600,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1180),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              'القراء',
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              'السودان أولاً، ثم العالم من مصدر المصاحف الصوتية المفتوح: '
                              '${kAllSheikhs.length} قارئاً، '
                              '${kAllReciters.length} مصحفاً.',
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 14,
                                height: 1.6,
                                fontWeight: FontWeight.w600,
                                color: AppColors.goldDark,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: _searchController,
                            onChanged: _onQueryChanged,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              color: AppColors.ink,
                            ),
                            decoration: InputDecoration(
                              labelText: 'بحث في القراء',
                              hintText: 'ابحث باسم القارئ أو روايته أو بلده',
                              hintStyle: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                color: AppColors.goldDark,
                              ),
                              prefixIcon: Padding(
                                padding: const EdgeInsets.all(12),
                                child: HamishIconView(
                                  icon: HamishIcon.search,
                                  size: 24,
                                  color: AppColors.mosque,
                                ),
                              ),
                              suffixIcon: _query.trim().isEmpty
                                  ? null
                                  : Semantics(
                                      button: true,
                                      label: 'امسح بحث القراء',
                                      onTap: _clearSearch,
                                      child: ExcludeSemantics(
                                        child: InkWell(
                                          onTap: _clearSearch,
                                          customBorder: const CircleBorder(),
                                          child: SizedBox(
                                            width: 56,
                                            height: 56,
                                            child: Center(
                                              child: Text(
                                                'مسح',
                                                style: TextStyle(
                                                  fontFamily:
                                                      'IBMPlexSansArabic',
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppColors.mosque,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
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
                                borderSide: BorderSide(
                                    color: AppColors.mosque, width: 2),
                              ),
                            ),
                          ),
                          if (_query.trim().isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                'وجدنا $totalShown قارئاً بهذا البحث.',
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          // سكة شرائح أفقية واحدة على بنية أنصت،
                          // فلا تأكل الخيارات الشاشة قبل البطاقات.
                          SizedBox(
                            height: 64,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _FilterChip(
                                    label: 'الكل',
                                    selected: _filter == _ReciterFilter.all,
                                    prominent: false,
                                    onTap: () => _setFilter(_ReciterFilter.all),
                                  ),
                                  const SizedBox(width: 10),
                                  _FilterChip(
                                    label: 'تعلّم التلاوة',
                                    selected: _filter == _ReciterFilter.learn,
                                    prominent: true,
                                    onTap: () =>
                                        _setFilter(_ReciterFilter.learn),
                                  ),
                                  const SizedBox(width: 10),
                                  _FilterChip(
                                    label: 'قراء السودان',
                                    selected:
                                        _filter == _ReciterFilter.sudanese,
                                    prominent: false,
                                    onTap: () =>
                                        _setFilter(_ReciterFilter.sudanese),
                                  ),
                                  const SizedBox(width: 10),
                                  _FilterChip(
                                    label: 'قراء العالم',
                                    selected: _filter == _ReciterFilter.general,
                                    prominent: false,
                                    onTap: () =>
                                        _setFilter(_ReciterFilter.general),
                                  ),
                                  const SizedBox(width: 10),
                                  _FilterChip(
                                    label: 'المفضلون',
                                    selected:
                                        _filter == _ReciterFilter.favorites,
                                    prominent: false,
                                    onTap: () =>
                                        _setFilter(_ReciterFilter.favorites),
                                  ),
                                  const SizedBox(width: 10),
                                  _FilterChip(
                                    label: 'مصحف كامل',
                                    selected:
                                        _filter == _ReciterFilter.complete,
                                    prominent: false,
                                    onTap: () =>
                                        _setFilter(_ReciterFilter.complete),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              ..._sectionSlivers(
                teachers: teachers,
                sudanese: sudanese,
                general: general,
                favorites: favorites,
                complete: complete,
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 28)),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _sectionSlivers({
    required List<ReciterSheikh> teachers,
    required List<ReciterSheikh> sudanese,
    required List<ReciterSheikh> general,
    required List<ReciterSheikh> favorites,
    required List<ReciterSheikh> complete,
  }) {
    Widget section(String title, List<ReciterSheikh> reciters) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: SectionTitle(title: title),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
            _gridSliver(reciters),
          ],
        ),
      );
    }

    return switch (_filter) {
      _ReciterFilter.learn => [
          section(
            'تعلّم التلاوة آية آية',
            teachers,
          ),
        ],
      _ReciterFilter.sudanese => [
          section(
            'قراء السودان',
            sudanese,
          ),
        ],
      _ReciterFilter.general => [
          section(
            'قراء العالم',
            general,
          ),
        ],
      _ReciterFilter.favorites => [
          section(
            'المفضلون',
            favorites,
          ),
        ],
      _ReciterFilter.complete => [
          section(
            'مصحف كامل',
            complete,
          ),
        ],
      // عند البحث يخفى القسم الخالي فلا يدفع النتائج أسفل
      // الشبكة الكسولة بعيداً عن الشاشة.
      _ReciterFilter.all => [
          if (sudanese.isNotEmpty || _query.trim().isEmpty)
            section(
              'قراء السودان',
              sudanese,
            ),
          if (general.isNotEmpty || _query.trim().isEmpty)
            section(
              'قراء العالم',
              general,
            ),
          if (sudanese.isEmpty && general.isEmpty && _query.trim().isNotEmpty)
            section(
              'قراء العالم',
              general,
            ),
        ],
    };
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.prominent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool prominent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? AppColors.mosque
        : prominent
            ? AppColors.mist
            : AppColors.paperWarm;
    final foreground = selected ? AppColors.paper : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: IntrinsicWidth(
            child: Container(
              constraints: BoxConstraints(
                minHeight: 56,
                minWidth: prominent ? 168 : 104,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: background,
                border: Border.all(
                  color: prominent ? AppColors.goldDark : AppColors.gold,
                  width: prominent ? 2 : 1.2,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (prominent) ...[
                    HamishIconView(
                      icon: HamishIcon.reciter,
                      size: 24,
                      color: selected ? AppColors.paper : AppColors.mosque,
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (selected) ...[
                    HamishIconView(
                      icon: HamishIcon.check,
                      size: 20,
                      color: foreground,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: prominent ? 18 : 16,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: foreground,
                      ),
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

/// تطبيع اسم عربي للبحث المتسامح: بلا تشكيل ولا همزات مميزة،
/// وة/ه وي/ى سواء، ومسافات مضغوطة بلا تعبير نمطي يبنى مع
/// كل نداء، فلا يضيع قارئ لاختلاف كتابة ولا يثقل البحث.
String normalizeArabicName(String value) {
  final StringBuffer out = StringBuffer();
  bool lastWasSpace = true;
  for (final int rune in value.runes) {
    if (rune >= 0x064B && rune <= 0x065F ||
        rune == 0x0670 ||
        rune >= 0x06D6 && rune <= 0x06ED ||
        rune == 0x0640) {
      continue;
    }
    if (rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D) {
      if (!lastWasSpace) {
        out.writeCharCode(0x20);
        lastWasSpace = true;
      }
      continue;
    }
    lastWasSpace = false;
    out.writeCharCode(switch (rune) {
      0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627,
      0x0629 => 0x0647,
      0x0649 => 0x064A,
      0x0624 => 0x0648,
      0x0626 => 0x064A,
      _ => rune,
    });
  }
  final String result = out.toString();
  return result.endsWith(' ') ? result.substring(0, result.length - 1) : result;
}
