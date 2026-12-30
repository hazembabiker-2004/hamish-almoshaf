/// شاشة «الورد والختمة والحفظ» — محلية خالصة بلا حساب.
///
/// ورد يومي بهدف آيات أو صفحات وحضور ٢٨ يوماً بلا عقاب، خطة ختمة
/// بأيام ومقدار يوم محسوب وموضع، وحفظ بمقاطع مستهدفة وتكرار
/// ومراجعة وإتقان. كلها تحفظ على الهاتف وحده عبر [WirdRepository]،
/// ومستودع المصحف اختياري لأسماء السور ومواضع الصفحات فقط.
/// عقد الربط الكامل في README.md بجانب هذا الملف.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/page_loading.dart';
import 'package:hamish_almushaf/features/wird/wird_sections.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

/// أقسام الشاشة الثلاثة.
enum _WirdTab { daily, khatma, hifz }

/// الشاشة الرئيسية للورد والختمة والحفظ.
class WirdScreen extends StatefulWidget {
  const WirdScreen({
    super.key,
    this.repository,
    this.quranRepository,
    this.onBack,
    this.onOpenAyah,
    this.clock,
  });

  /// مستودع الحفظ المحلي؛ بلا تمرير يستعمل SharedPreferences.
  final WirdRepository? repository;

  /// مستودع المصحف لأسماء السور والمواضع، اختياري تماماً:
  /// بدونه تعمل الشاشة كاملة بأوصاف رقمية صادقة.
  final QuranRepository? quranRepository;

  /// رجوع لما قبل الشاشة، وفارغ إن كانت باباً بذاتها.
  final VoidCallback? onBack;

  /// فتح المصحف عند آية بمعرفها الشامل، من موضع الورد أو الختمة.
  final void Function(int ayahId)? onOpenAyah;

  /// ساعة قابلة للحقن للاختبارات، والافتراضي ساعة الجهاز.
  final DateTime Function()? clock;

  @override
  State<WirdScreen> createState() => _WirdScreenState();
}

class _WirdScreenState extends State<WirdScreen> {
  late final WirdRepository _repository =
      widget.repository ?? const SharedPreferencesWirdRepository();

  _WirdTab _tab = _WirdTab.daily;
  WirdState? _state;
  bool _failed = false;
  bool _saveFailed = false;
  List<Surah> _surahs = const <Surah>[];
  final Map<int, String> _ayahLabels = <int, String>{};

  DateTime get _today => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
    });
    try {
      final WirdState state = await _repository.load();
      if (!mounted) {
        return;
      }
      setState(() => _state = state);
      unawaited(_loadSurahs());
      _resolvePositionLabels(state);
    } on Object {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  Future<void> _loadSurahs() async {
    final QuranRepository? repository = widget.quranRepository;
    if (repository == null) {
      return;
    }
    try {
      final List<Surah> surahs = await repository.surahs();
      if (mounted) {
        setState(() => _surahs = surahs);
      }
    } on Object {
      // أسماء السور تحسين عرض فقط؛ الأوصاف الرقمية تبقى صادقة.
    }
  }

  void _resolvePositionLabels(WirdState state) {
    final QuranRepository? repository = widget.quranRepository;
    if (repository == null) {
      return;
    }
    for (final int ayahId in <int>{
      state.daily.positionAyahId,
      state.khatma.positionAyahId,
    }) {
      if (_ayahLabels.containsKey(ayahId)) {
        continue;
      }
      unawaited(() async {
        try {
          final Ayah ayah = await repository.ayahById(ayahId);
          final String surahName = _surahNameOf(ayah.surahId);
          if (mounted) {
            setState(() {
              _ayahLabels[ayahId] = 'سورة $surahName، الآية '
                  '${wirdArabicNumber(ayah.ayahNo)}، '
                  'صفحة ${wirdArabicNumber(ayah.page)}';
            });
          }
        } on Object {
          // يبقى الوصف الرقمي الاحتياطي.
        }
      }());
    }
  }

  String _surahNameOf(int surahId) {
    for (final Surah surah in _surahs) {
      if (surah.id == surahId) {
        return surah.nameAr;
      }
    }
    return 'رقم ${wirdArabicNumber(surahId)}';
  }

  int? _surahAyahCountOf(int surahId) {
    for (final Surah surah in _surahs) {
      if (surah.id == surahId) {
        return surah.ayahCount;
      }
    }
    return null;
  }

  String _ayahPositionLabel(int ayahId) {
    return _ayahLabels[ayahId] ??
        'الآية رقم ${wirdArabicNumber(ayahId)} من المصحف';
  }

  void _update(WirdState next) {
    setState(() => _state = next);
    _resolvePositionLabels(next);
    unawaited(() async {
      try {
        await _repository.save(next);
        if (mounted && _saveFailed) {
          setState(() => _saveFailed = false);
        }
      } on Object {
        if (mounted) {
          setState(() => _saveFailed = true);
        }
      }
    }());
  }

  void _openWirdPosition(WirdState state) {
    final void Function(int ayahId)? open = widget.onOpenAyah;
    if (open == null) {
      return;
    }
    if (state.daily.unit == WirdUnit.ayahs) {
      open(state.daily.positionAyahId);
      return;
    }
    final QuranRepository? repository = widget.quranRepository;
    if (repository == null) {
      return;
    }
    unawaited(() async {
      try {
        final List<int> starts =
            await repository.divisionStarts(DivisionKind.page);
        final int page = state.daily.positionPage;
        if (page >= 1 && page <= starts.length) {
          open(starts[page - 1]);
        }
      } on Object {
        // فتح المصحف تحسين تنقل؛ الورد نفسه محفوظ ويعمل.
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final WirdState? state = _state;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double pad = width < 360
            ? 14
            : width < 700
                ? 20
                : 32;
        return ListView(
          padding: EdgeInsets.fromLTRB(pad, 14, pad, 28),
          children: <Widget>[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _header(),
                    const SizedBox(height: 10),
                    if (_failed)
                      _failureCard()
                    else if (state == null)
                      const _WirdLoading()
                    else ...<Widget>[
                      if (_saveFailed) ...<Widget>[
                        const WirdMarginCard(
                          child: WirdBodyText(
                            'تعذر حفظ آخر تغيير على الهاتف، '
                            'وسيعاد الحفظ مع تغييرك التالي.',
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      _tabChips(),
                      const SizedBox(height: 14),
                      AnimatedSwitcher(
                        duration: HamishMotion.durationFor(
                          context,
                          HamishMotion.overlap,
                        ),
                        switchInCurve: HamishMotion.curve,
                        switchOutCurve: HamishMotion.curve,
                        transitionBuilder:
                            (Widget child, Animation<double> animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.02),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey<_WirdTab>(_tab),
                          child: _section(state),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppColors.paperWarm, AppColors.paper],
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.65)),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(28),
          bottom: Radius.circular(20),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.onBack != null) ...<Widget>[
            Semantics(
              button: true,
              label: 'رجوع',
              onTap: widget.onBack,
              child: ExcludeSemantics(
                child: Material(
                  color: AppColors.paperWarm,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: AppColors.gold.withValues(alpha: 0.6),
                      width: 1.5,
                    ),
                  ),
                  child: InkWell(
                    onTap: widget.onBack,
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 116, minHeight: 56),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          HamishIconView(
                            icon: HamishIcon.chevron,
                            size: 24,
                            color: AppColors.mosqueDark,
                            flipHorizontal: true,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'رجوع',
                              style: TextStyle(
                                fontFamily: AppFonts.plexArabic,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(
                    'الورد والختمة والحفظ',
                    style: TextStyle(
                      fontFamily: AppFonts.amiri,
                      fontSize: 28,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                const WirdBodyText(
                  'كل شيء محفوظ على هاتفك وحده، بلا حساب.',
                  muted: true,
                ),
              ],
            ),
          ),
          if (MediaQuery.textScalerOf(context).scale(1) <= 1.4)
            HamishIconView(
              icon: HamishIcon.lantern,
              size: 34,
              color: AppColors.goldDark,
            ),
        ],
      ),
    );
  }

  /// أقسام الشاشة الثلاثة في إطار واحد كأبواب صغيرة،
  /// المختار منها مميز بلونه وظله وينساب التمييز بينها.
  Widget _tabChips() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: WirdChoiceChip(
              label: 'الورد اليومي',
              selected: _tab == _WirdTab.daily,
              onTap: () => setState(() => _tab = _WirdTab.daily),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: WirdChoiceChip(
              label: 'خطة الختمة',
              selected: _tab == _WirdTab.khatma,
              onTap: () => setState(() => _tab = _WirdTab.khatma),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: WirdChoiceChip(
              label: 'الحفظ والمراجعة',
              selected: _tab == _WirdTab.hifz,
              onTap: () => setState(() => _tab = _WirdTab.hifz),
            ),
          ),
        ],
      ),
    );
  }

  Widget _failureCard() {
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const WirdBodyText(
            'تعذر قراءة وردك المحفوظ على الهاتف. '
            'بياناتك لم تمس، جرّب مرة أخرى.',
          ),
          const SizedBox(height: 12),
          Wrap(
            children: <Widget>[
              WirdActionButton(
                label: 'حاول مرة أخرى',
                primary: true,
                onTap: () => unawaited(_load()),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _section(WirdState state) {
    final DateTime today = _today;
    return switch (_tab) {
      _WirdTab.daily => DailyWirdSection(
          state: state,
          today: today,
          positionLabel: state.daily.unit == WirdUnit.ayahs
              ? _ayahPositionLabel(state.daily.positionAyahId)
              : 'الصفحة ${wirdArabicNumber(state.daily.positionPage)} '
                  'من المصحف',
          onUnitChanged: (WirdUnit unit) => _update(
            state.copyWith(daily: state.daily.copyWith(unit: unit)),
          ),
          onGoalChanged: (int goal) => _update(
            state.copyWith(
              daily: state.daily.unit == WirdUnit.ayahs
                  ? state.daily.copyWith(goalAyahs: goal)
                  : state.daily.copyWith(goalPages: goal),
            ),
          ),
          onRecord: (int delta) =>
              _update(state.recordWirdReading(today, delta)),
          onOpenPosition: widget.onOpenAyah == null ||
                  (state.daily.unit == WirdUnit.pages &&
                      widget.quranRepository == null)
              ? null
              : () => _openWirdPosition(state),
        ),
      _WirdTab.khatma => KhatmaSection(
          state: state,
          today: today,
          positionLabel: _ayahPositionLabel(state.khatma.positionAyahId),
          onDaysChanged: (int days) => _update(
            state.copyWith(khatma: state.khatma.copyWith(totalDays: days)),
          ),
          onStart: () => _update(
            state.copyWith(
              khatma: state.khatma.copyWith(
                startDayKey: wirdDayKey(today),
                positionAyahId: 1,
              ),
            ),
          ),
          onRecord: (int delta) {
            final (WirdState next, bool completed) =
                state.recordKhatmaReading(today, delta);
            _update(next);
            if (completed && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'أتممت الختمة، تقبل الله وبارك لك في كتابه.',
                  ),
                ),
              );
            }
          },
          onOpenPosition: widget.onOpenAyah == null
              ? null
              : () => widget.onOpenAyah!(state.khatma.positionAyahId),
        ),
      _WirdTab.hifz => HifzSection(
          state: state,
          today: today,
          surahNameOf: (int surahId) => 'سورة ${_surahNameOf(surahId)}',
          surahAyahCountOf: _surahAyahCountOf,
          onAdd: (int surahId, int fromAyah, int ayahCount) {
            final HifzItem item = HifzItem(
              id: 'hifz-${today.microsecondsSinceEpoch}-${state.hifz.length}',
              surahId: surahId,
              fromAyah: fromAyah,
              ayahCount: ayahCount,
              createdDayKey: wirdDayKey(today),
            );
            _update(
              state.copyWith(
                hifz: List<HifzItem>.unmodifiable(
                  <HifzItem>[...state.hifz, item],
                ),
              ),
            );
          },
          onRepeat: (HifzItem item, int delta) {
            final int repetitions =
                (item.repetitionsOn(today) + delta).clamp(0, 1 << 30);
            _updateItem(
              state,
              item.copyWith(
                repetitionsToday: repetitions,
                repetitionsDayKey: wirdDayKey(today),
              ),
            );
          },
          onReview: (HifzItem item) {
            final WirdDayRecord record = state.recordFor(today);
            final Map<String, WirdDayRecord> days =
                Map<String, WirdDayRecord>.of(state.days);
            days[wirdDayKey(today)] =
                record.copyWith(hifzReviews: record.hifzReviews + 1);
            _update(
              _withItem(
                state,
                item.copyWith(
                  reviewCount: item.reviewCount + 1,
                  lastReviewedDayKey: wirdDayKey(today),
                ),
              ).copyWith(
                days: Map<String, WirdDayRecord>.unmodifiable(days),
              ),
            );
          },
          onMastery: (HifzItem item, HifzMastery mastery) =>
              _updateItem(state, item.copyWith(mastery: mastery)),
          onDelete: (HifzItem item) => _update(
            state.copyWith(
              hifz: List<HifzItem>.unmodifiable(
                state.hifz
                    .where((HifzItem other) => other.id != item.id)
                    .toList(),
              ),
            ),
          ),
        ),
    };
  }

  WirdState _withItem(WirdState state, HifzItem item) {
    return state.copyWith(
      hifz: List<HifzItem>.unmodifiable(<HifzItem>[
        for (final HifzItem other in state.hifz)
          other.id == item.id ? item : other,
      ]),
    );
  }

  void _updateItem(WirdState state, HifzItem item) =>
      _update(_withItem(state, item));
}

/// تحميل الورد: اسم من أسماء الله الحسنى يكتب بالرقعة
/// كما في تحميل كل صفحة، واسم التطبيق تحته، بلا دوّار
/// غريب عن الهوية وبلا حركة متكررة.
class _WirdLoading extends StatelessWidget {
  const _WirdLoading();

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    final String name = hamishDivineNames[
        now.difference(DateTime(now.year)).inDays % hamishDivineNames.length];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: <Widget>[
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: 1),
            duration: HamishMotion.durationFor(
              context,
              const Duration(milliseconds: 900),
            ),
            curve: HamishMotion.curve,
            builder: (BuildContext context, double t, Widget? child) {
              return DivineNameRuqaaWriting(
                name: name,
                progress: t,
                fontSize: 52,
              );
            },
          ),
          const WirdBodyText('من أسماء الله الحسنى', muted: true),
          Padding(
            padding: AppFonts.ruqaaNamePadding(30),
            child: Text(
              'هامش المصحف',
              maxLines: 1,
              softWrap: false,
              style: AppFonts.ruqaaNameStyle(fontSize: 30),
              strutStyle: AppFonts.ruqaaNameStrut(30),
            ),
          ),
          const WirdBodyText('يُفتح وردك المحفوظ على هاتفك…', muted: true),
        ],
      ),
    );
  }
}
