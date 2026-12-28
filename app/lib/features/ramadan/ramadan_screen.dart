/// شاشة «وضع رمضان» الكاملة — محلية خالصة بلا حساب وبلا عقاب.
///
/// تظهر تلقائياً في رمضان بالتقويم الهجري الحسابي، وتفعّل يدوياً
/// للتجربة من بطاقتها في «اليوم». فيها عدّاد الإفطار والإمساك من
/// مواقيت مدينة المستخدم المحسوبة على الهاتف، وتتبع صيام هادئ
/// لا يصفّر شيئاً ولا يلوم، وورد رمضاني وختمة على مستودع الورد
/// والختمة نفسه فتتكامل مع شاشتهما وحضورهما، وأذكار من فئات
/// حصن المسلم الموجودة في التطبيق بلا نص مخترع. لا أيقونة اتصال
/// ولا وضع مبسط منفصل؛ الواجهة نفسها لكل الأعمار.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/calendar/islamic_occasions.dart'
    show IslamicOccasion;
import 'package:hamish_almushaf/core/data/adhkar/adhkar.dart'
    show AdhkarCategory, AdhkarRepository, Dhikr;
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CitiesRepository, SavedPrayerChoice;
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_prayer.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

/// شاشة وضع رمضان، تفتح من بطاقتها في «اليوم».
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({
    super.key,
    this.clock,
    this.repository,
    this.wirdRepository,
    this.adhkarRepository,
    this.citiesRepository,
    this.fixedPrayerChoice,
    this.onBack,
  });

  /// ساعة قابلة للحقن للاختبارات، والافتراضي ساعة الجهاز.
  final DateTime Function()? clock;

  /// مستودع حالة رمضان المحلي؛ بلا تمرير يستعمل SharedPreferences.
  final RamadanRepository? repository;

  /// مستودع الورد والختمة نفسه؛ بلا تمرير يستعمل SharedPreferences.
  final WirdRepository? wirdRepository;

  /// مستودع الأذكار الموجود؛ بلا تمرير ينشأ من الأصل المحلي.
  final AdhkarRepository? adhkarRepository;

  /// مستودع المدن لاختيار المواقيت المحفوظ، اختياري.
  final CitiesRepository? citiesRepository;

  /// اختيار مواقيت ثابت للاختبارات والمعاينة فقط.
  final SavedPrayerChoice? fixedPrayerChoice;

  /// رجوع لما قبل الشاشة؛ بلا تمرير ترجع بزر النظام والتنقل.
  final VoidCallback? onBack;

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  late final RamadanRepository _repository =
      widget.repository ?? const SharedPreferencesRamadanRepository();
  late final WirdRepository _wirdRepository =
      widget.wirdRepository ?? const SharedPreferencesWirdRepository();
  late final AdhkarRepository _adhkarRepository =
      widget.adhkarRepository ?? AdhkarRepository();

  RamadanState? _state;
  WirdState? _wird;
  RamadanPrayerDay? _prayer;
  bool _prayerLoaded = false;
  bool _saveFailed = false;
  bool _adhkarFailed = false;
  final Map<AdhkarCategory, List<Dhikr>> _adhkar =
      <AdhkarCategory, List<Dhikr>>{};
  final Set<AdhkarCategory> _expandedAdhkar = <AdhkarCategory>{};
  Timer? _timer;
  late DateTime _now = _clockNow();

  DateTime _clockNow() => (widget.clock ?? DateTime.now)();

  RamadanStatus get _status => RamadanStatus.of(_now);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _timer = Timer.periodic(const Duration(seconds: 20), (Timer timer) {
      if (!mounted) {
        return;
      }
      final DateTime now = _clockNow();
      final bool dayChanged = now.day != _now.day ||
          now.month != _now.month ||
          now.year != _now.year;
      setState(() => _now = now);
      if (dayChanged) {
        unawaited(_loadPrayer());
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    RamadanState state;
    WirdState wird;
    try {
      state = await _repository.load();
    } on Object {
      state = const RamadanState();
    }
    try {
      wird = await _wirdRepository.load();
    } on Object {
      wird = const WirdState();
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _state = state;
      _wird = wird;
    });
    unawaited(_loadPrayer());
    unawaited(_loadAdhkar());
  }

  Future<void> _loadPrayer() async {
    final RamadanPrayerDay? prayer = await loadRamadanPrayerDay(
      now: _now,
      citiesRepository: widget.citiesRepository,
      fixedChoice: widget.fixedPrayerChoice,
    );
    if (mounted) {
      setState(() {
        _prayer = prayer;
        _prayerLoaded = true;
      });
    }
  }

  /// فئتا أذكار رمضان من الموجود: ذكر الوقت والاستغفار والتوبة.
  List<AdhkarCategory> get _adhkarCategories {
    final AdhkarCategory timeCategory = adhkarOfTheTime(_now).category;
    return <AdhkarCategory>{
      timeCategory,
      AdhkarCategory.istighfar,
    }.toList();
  }

  Future<void> _loadAdhkar() async {
    try {
      for (final AdhkarCategory category in _adhkarCategories) {
        final List<Dhikr> items = await _adhkarRepository.byCategory(category);
        if (!mounted) {
          return;
        }
        setState(() => _adhkar[category] = items);
      }
    } on Object {
      if (mounted) {
        setState(() => _adhkarFailed = true);
      }
    }
  }

  Future<void> _saveRamadan(RamadanState next) async {
    setState(() {
      _state = next;
      _saveFailed = false;
    });
    try {
      await _repository.save(next);
    } on Object {
      if (mounted) {
        setState(() => _saveFailed = true);
      }
    }
  }

  Future<void> _saveWird(WirdState next) async {
    setState(() {
      _wird = next;
      _saveFailed = false;
    });
    try {
      await _wirdRepository.save(next);
    } on Object {
      if (mounted) {
        setState(() => _saveFailed = true);
      }
    }
  }

  void _back() {
    final VoidCallback? onBack = widget.onBack;
    if (onBack != null) {
      onBack();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final RamadanState? state = _state;
    return Scaffold(
      backgroundColor: AppColors.paper,
      body: SafeArea(
        child: LayoutBuilder(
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
                        const SizedBox(height: 14),
                        if (state == null)
                          _loading()
                        else ...<Widget>[
                          _countdownHero(state),
                          if (_saveFailed) ...<Widget>[
                            const SizedBox(height: 14),
                            const WirdMarginCard(
                              child: WirdBodyText(
                                'تعذر حفظ آخر تغيير على الهاتف، '
                                'وسيعاد الحفظ مع تغييرك التالي.',
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _fastingSection(state),
                          const SizedBox(height: 14),
                          _wirdSection(),
                          const SizedBox(height: 14),
                          _adhkarSection(),
                          const SizedBox(height: 14),
                          const WirdBodyText(
                            'كل شيء في وضع رمضان محفوظ على هاتفك وحده، '
                            'بلا حساب. ما فاتك لا يصفّر شيئاً ولا يلومك؛ '
                            'حضورك الماضي محفوظ، وابدأ من اليوم بهدوء.',
                            muted: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header() {
    final RamadanStatus status = _status;
    final bool canBack =
        widget.onBack != null || Navigator.of(context).canPop();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (canBack) ...<Widget>[
          Semantics(
            button: true,
            label: 'رجوع',
            onTap: _back,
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
                  onTap: _back,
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
                  'وضع رمضان',
                  style: TextStyle(
                    fontFamily: AppFonts.amiri,
                    fontSize: 30,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              WirdBodyText(
                '${status.hijriToday.formatAr()} · '
                '${formatGregorianAr(_now, withWeekday: false)}',
                muted: true,
              ),
            ],
          ),
        ),
        if (MediaQuery.textScalerOf(context).scale(1) <= 1.4)
          HamishIconView(
            icon: HamishIcon.lantern,
            size: 36,
            color: AppColors.goldDark,
          ),
      ],
    );
  }

  /// Loading أساسي باسم التطبيق بالرقعة كما في كل صفحة.
  Widget _loading() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: <Widget>[
          Padding(
            padding: AppFonts.ruqaaNamePadding(34),
            child: Text(
              'هامش المصحف',
              maxLines: 1,
              softWrap: false,
              style: AppFonts.ruqaaNameStyle(fontSize: 34),
              strutStyle: AppFonts.ruqaaNameStrut(34),
            ),
          ),
          const SizedBox(height: 18),
          CircularProgressIndicator(color: AppColors.mosque),
          const SizedBox(height: 14),
          const WirdBodyText('يُفتح وضع رمضان على هاتفك…', muted: true),
        ],
      ),
    );
  }

  /// بطاقة العدّاد الكبيرة: اليوم، والإفطار أو الإمساك القادم.
  Widget _countdownHero(RamadanState state) {
    final RamadanStatus status = _status;
    final bool trial = !status.isRamadan && state.manualTrial;
    final RamadanPrayerDay? prayer = _prayer;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.mosqueDark,
        border: Border.all(color: AppColors.gold, width: 1.8),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.mosqueDark.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            status.isRamadan
                ? 'رمضان مبارك'
                : trial
                    ? 'وضع رمضان — تجربة يدوية'
                    : 'وضع رمضان',
            style: TextStyle(
              fontFamily: AppFonts.amiri,
              fontSize: 30,
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: AppColors.paperWarm,
            ),
          ),
          Text(
            trial
                ? 'أنت خارج الشهر وتجرّب الوضع كما سيظهر فيه. '
                    '${status.headlineAr}، غرّته حسابياً '
                    '${formatGregorianAr(status.ramadanStart.toGregorian(), withWeekday: false)}.'
                : status.isRamadan
                    ? '${status.headlineAr}، وبقي منه '
                        '${arabicIndicDigits(status.daysLeftInRamadan)} '
                        '${status.daysLeftInRamadan == 1 ? 'يوم' : 'أيام'} '
                        'شاملة اليوم.'
                    : '${status.headlineAr}، ويظهر الوضع تلقائياً '
                        'عند دخوله.',
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 15.5,
              height: 1.7,
              fontWeight: FontWeight.w600,
              color: AppColors.mist,
            ),
          ),
          if (status.isLastTenNights) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              status.isOddNightOfLastTen
                  ? 'من العشر الأواخر، والليلة القادمة وترية؛ '
                      'تحرّ ليلة القدر بالصلاة والدعاء بهدوء.'
                  : 'من العشر الأواخر؛ أيام قليلة وبركة كبيرة، '
                      'فلا يفوتك منها ما تستطيع.',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 15,
                height: 1.7,
                color: AppColors.mist,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (prayer == null)
            Text(
              _prayerLoaded
                  ? 'تعذر حساب مواقيت مدينتك الآن؛ اختر مدينتك من '
                      'المواقيت فيظهر عدّاد الإفطار والإمساك هنا.'
                  : 'تُحسب مواقيت مدينتك على هاتفك…',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 15.5,
                height: 1.7,
                color: AppColors.mist,
              ),
            )
          else
            _heroCountdown(prayer),
          const SizedBox(height: 12),
          Text(
            IslamicOccasion.sightingNoteAr,
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 13.5,
              height: 1.7,
              color: AppColors.mist,
            ),
          ),
          if (!status.isRamadan) ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                _heroButton(
                  label: trial ? 'إيقاف التجربة' : 'تفعيل التجربة الآن',
                  primary: !trial,
                  onTap: () => unawaited(
                    _saveRamadan(state.copyWith(manualTrial: !trial)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroCountdown(RamadanPrayerDay prayer) {
    final RamadanCountdown countdown = prayer.countdown(_now);
    final bool iftarNext = countdown.kind == RamadanCountdownKind.iftar;
    final DateTime otherAt = iftarNext
        ? prayer.tomorrow.fajr
        : (_now.isBefore(prayer.today.fajr)
            ? prayer.today.maghrib
            : prayer.tomorrow.maghrib);
    final String otherName = iftarNext ? 'الإمساك' : 'الإفطار';
    final String otherWhen =
        otherAt.day == _now.day && otherAt.month == _now.month
            ? 'اليوم'
            : 'غداً';
    return Semantics(
      label: '${countdown.kind.nameAr} بعد '
          '${formatRemainingAr(countdown.remaining(_now))}، '
          '${iftarNext ? 'المغرب' : 'الفجر'} '
          '${formatClockAr(countdown.at)} في ${prayer.choice.city.nameAr}. '
          '$otherName $otherWhen ${formatClockAr(otherAt)}. '
          'إفطار اليوم ${formatClockAr(prayer.today.maghrib)} '
          'وإمساك الغد ${formatClockAr(prayer.tomorrow.fajr)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${countdown.kind.nameAr} بعد '
              '${formatRemainingAr(countdown.remaining(_now))}',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 26,
                height: 1.5,
                fontWeight: FontWeight.w800,
                color: AppColors.paperWarm,
              ),
            ),
            Text(
              '${iftarNext ? 'المغرب' : 'الفجر'} '
              '${formatClockAr(countdown.at)} · '
              '${prayer.choice.city.nameAr}، '
              '${prayer.choice.city.countryAr} · '
              '$otherName $otherWhen ${formatClockAr(otherAt)}',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 15,
                height: 1.7,
                fontWeight: FontWeight.w600,
                color: AppColors.mist,
              ),
            ),
            Text(
              'إفطار اليوم ${formatClockAr(prayer.today.maghrib)} · '
              'إمساك الغد ${formatClockAr(prayer.tomorrow.fajr)} '
              'عند الفجر المحسوب',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14.5,
                height: 1.7,
                color: AppColors.mist,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _heroButton({
    required String label,
    required bool primary,
    required VoidCallback onTap,
  }) {
    final Color foreground =
        primary ? AppColors.mosqueDark : AppColors.paperWarm;
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          color: primary ? AppColors.mist : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.gold, width: 1.5),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 16,
                        height: 1.55,
                        fontWeight: FontWeight.w800,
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

  /// تتبع الصيام: شبكة أيام الشهر وملخص هادئ بلا عقاب.
  Widget _fastingSection(RamadanState state) {
    final RamadanStatus status = _status;
    final int year = status.ramadanYear;
    final int fasted = state.fastedCount(year);
    final int excused = state.excusedCount(year);
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const WirdSectionTitle(
            icon: HamishIcon.star,
            title: 'تتبع الصيام',
          ),
          const SizedBox(height: 4),
          WirdBodyText(
            status.isRamadan
                ? 'صمت ${wirdArabicNumber(fasted)} '
                    '${fasted == 1 ? 'يوماً' : 'أيام'} من رمضان '
                    '${wirdArabicNumber(year)}هـ'
                    '${excused > 0 ? '، وسجلت ${wirdArabicNumber(excused)} ${excused == 1 ? 'يوم عذر' : 'أيام عذر'}' : ''}. '
                    'انقر أي يوم مضى لتبديل علامته: صائم، ثم معذور، '
                    'ثم بلا تسجيل. لا تصفير ولا لوم؛ ما حضرته محفوظ.'
                : 'شبكة رمضان ${wirdArabicNumber(year)}هـ القادم '
                    'للمعاينة، وستعمل أيامها عند دخول الشهر. '
                    'في التجربة سجّل صيام اليوم من الزر تحتها، '
                    'ويحفظ منفصلاً عن سجل رمضان الحقيقي.',
          ),
          const SizedBox(height: 12),
          _fastingGrid(state),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: <Widget>[
              _LegendDot(color: AppColors.mosque, label: 'صائم'),
              _LegendDot(color: AppColors.gold, label: 'معذور'),
              _LegendDot(color: AppColors.mist, label: 'بلا تسجيل'),
            ],
          ),
          const SizedBox(height: 14),
          if (status.isRamadan)
            _todayMarkChips(state)
          else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                WirdActionButton(
                  label: state.trialFastedOn(_now)
                      ? 'صمت اليوم (تجربة)، تقبل الله'
                      : 'سجّل صيام اليوم (تجربة)',
                  primary: state.trialFastedOn(_now),
                  icon: HamishIcon.check,
                  onTap: () => unawaited(
                    _saveRamadan(
                      state.withTrialFasted(
                        _now,
                        !state.trialFastedOn(_now),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          if (excused > 0) ...<Widget>[
            const SizedBox(height: 10),
            const WirdBodyText(
              'ومن أفطر لعذر فله أن يقضي على مهل في أيام أخر، '
              'بلا عجلة ولا لوم.',
              muted: true,
            ),
          ],
        ],
      ),
    );
  }

  Widget _todayMarkChips(RamadanState state) {
    final RamadanStatus status = _status;
    final int day = status.dayOfRamadan!;
    final FastMark current = state.markFor(status.ramadanYear, day);
    Widget chip(String label, FastMark mark) {
      return WirdChoiceChip(
        label: label,
        selected: current == mark,
        onTap: () => unawaited(
          _saveRamadan(state.withMark(status.ramadanYear, day, mark)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        WirdBodyText(
          'اليوم ${wirdArabicNumber(day)} من رمضان:',
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            chip('صمت اليوم', FastMark.fasted),
            chip('أفطرت لعذر', FastMark.excused),
            chip('بلا تسجيل', FastMark.none),
          ],
        ),
      ],
    );
  }

  Widget _fastingGrid(RamadanState state) {
    final RamadanStatus status = _status;
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = textScale > 1.4
            ? 3
            : (constraints.maxWidth / 64).floor().clamp(4, 6);
        return Semantics(
          label: 'شبكة أيام رمضان ${wirdArabicNumber(status.ramadanYear)}، '
              'صمت ${wirdArabicNumber(state.fastedCount(status.ramadanYear))} '
              'من ${wirdArabicNumber(kRamadanDays)} يوماً',
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: kRamadanDays,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (BuildContext context, int index) {
              final int day = index + 1;
              final FastMark mark = state.markFor(status.ramadanYear, day);
              final bool isToday =
                  status.isRamadan && status.dayOfRamadan == day;
              final bool markable =
                  status.isRamadan && day <= status.dayOfRamadan!;
              final Color background = switch (mark) {
                FastMark.fasted => AppColors.mosque,
                FastMark.excused => AppColors.gold,
                FastMark.none => AppColors.mist,
              };
              final Color foreground = mark == FastMark.none
                  ? AppColors.ink.withValues(alpha: 0.72)
                  : AppColors.paperWarm;
              final Widget cell = Container(
                constraints: const BoxConstraints(minHeight: 56),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isToday ? AppColors.goldDark : AppColors.gold,
                    width: isToday ? 3 : 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      wirdArabicNumber(day),
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 16,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                        color: foreground,
                      ),
                    ),
                    if (mark != FastMark.none)
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 14,
                        color: foreground,
                      ),
                  ],
                ),
              );
              if (!markable) {
                return Semantics(
                  label: '${wirdArabicNumber(day)} رمضان'
                      '${isToday ? '، وهو اليوم' : ''}، ${mark.nameAr}',
                  child: ExcludeSemantics(child: cell),
                );
              }
              return Semantics(
                button: true,
                label: '${wirdArabicNumber(day)} رمضان'
                    '${isToday ? '، وهو اليوم' : ''}، ${mark.nameAr}، '
                    'اضغط لتبديل العلامة',
                onTap: () => unawaited(
                  _saveRamadan(
                    state.withMark(status.ramadanYear, day, mark.next),
                  ),
                ),
                child: ExcludeSemantics(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => unawaited(
                        _saveRamadan(
                          state.withMark(status.ramadanYear, day, mark.next),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(14),
                      child: cell,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// الورد الرمضاني والختمة على مستودع الورد الموجود نفسه.
  Widget _wirdSection() {
    final WirdState? wird = _wird;
    final RamadanStatus status = _status;
    final int day = status.isRamadan ? status.dayOfRamadan! : 1;
    final int juz = juzForRamadanDay(day);
    final (int pageStart, int pageEnd) = pagesForJuz(juz);
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const WirdSectionTitle(
            icon: HamishIcon.mushaf,
            title: 'ورد رمضان والختمة',
          ),
          const SizedBox(height: 4),
          WirdBodyText(
            status.isRamadan
                ? 'ورد اليوم نحو الجزء ${wirdArabicNumber(juz)}، '
                    'الصفحات ${wirdArabicNumber(pageStart)} إلى '
                    '${wirdArabicNumber(pageEnd)} تقريباً؛ جزء لكل يوم '
                    'يتم به المصحف مع الشهر.'
                : 'في رمضان ورد كل يوم نحو جزء: اليوم الأول نحو '
                    'الجزء ${wirdArabicNumber(juz)}، الصفحات '
                    '${wirdArabicNumber(pageStart)} إلى '
                    '${wirdArabicNumber(pageEnd)} تقريباً.',
          ),
          const SizedBox(height: 12),
          if (wird == null)
            const WirdBodyText('يُفتح وردك المحفوظ على هاتفك…', muted: true)
          else ...<Widget>[
            _khatmaBlock(wird),
            const SizedBox(height: 16),
            _dailyWirdBlock(wird),
          ],
        ],
      ),
    );
  }

  Widget _khatmaBlock(WirdState wird) {
    final KhatmaPlan khatma = wird.khatma;
    if (!khatma.started) {
      final RamadanStatus status = _status;
      final int planDays =
          status.isRamadan ? status.daysLeftInRamadan : kRamadanDays;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          WirdBodyText(
            'ختمة رمضان: المصحف كله في ${wirdArabicNumber(planDays)} '
            '${planDays == 1 ? 'يوم' : 'يوماً'} من اليوم، ومقدار كل '
            'يوم يحسب من الباقي؛ فإن فات يوم أعيد الحساب بهدوء '
            'على ما تبقى بلا لوم ولا تصفير.'
            '${khatma.completedKhatmas > 0 ? ' أتممت قبلها ${wirdArabicNumber(khatma.completedKhatmas)} ${khatma.completedKhatmas == 1 ? 'ختمة' : 'ختمات'}، تقبل الله.' : ''}',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              WirdActionButton(
                label: 'ابدأ ختمة رمضان',
                primary: true,
                icon: HamishIcon.bookmark,
                onTap: () => unawaited(
                  _saveWird(
                    wird.copyWith(
                      khatma: khatma.copyWith(
                        totalDays: planDays,
                        startDayKey: wirdDayKey(_now),
                        positionAyahId: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }
    final int daily = khatma.dailyAyahs(_now);
    final int doneToday = wird.recordFor(_now).khatmaAyahs;
    final int percent = (khatma.progress * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        WirdBodyText(
          'ختمتك جارية: موضعك الآية رقم '
          '${wirdArabicNumber(khatma.positionAyahId)} من المصحف، '
          'أنجزت ${wirdArabicNumber(percent)} بالمئة، ومقدار اليوم '
          '${wirdArabicNumber(daily)} آية، قرأت منها اليوم '
          '${wirdArabicNumber(doneToday)}، والتمام المتوقع '
          '${formatGregorianAr(khatma.expectedFinish(_now), withWeekday: false)} '
          'إن سرت بمقدار اليوم.',
        ),
        const SizedBox(height: 10),
        WirdProgressBar(
          fraction: khatma.progress,
          semanticLabel: 'تقدم الختمة ${wirdArabicNumber(percent)} بالمئة',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: <Widget>[
            WirdActionButton(
              label: 'أتممت مقدار اليوم',
              primary: true,
              icon: HamishIcon.check,
              onTap: () => _recordKhatma(
                  wird, daily - doneToday > 0 ? daily - doneToday : daily),
            ),
            WirdActionButton(
              label: 'زدت ١٠ آيات',
              onTap: () => _recordKhatma(wird, 10),
            ),
            if (doneToday > 0)
              WirdActionButton(
                label: 'تراجع ١٠ آيات',
                onTap: () => _recordKhatma(wird, -10),
              ),
          ],
        ),
      ],
    );
  }

  void _recordKhatma(WirdState wird, int delta) {
    final (WirdState next, bool completed) =
        wird.recordKhatmaReading(_now, delta);
    unawaited(_saveWird(next));
    if (completed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أتممت الختمة، تقبل الله وبارك لك في كتابه.'),
        ),
      );
    }
  }

  Widget _dailyWirdBlock(WirdState wird) {
    final int goal = wird.daily.goal;
    final int done = wird.wirdDoneToday(_now);
    final String unitName = wird.daily.unit == WirdUnit.ayahs ? 'آية' : 'صفحة';
    final bool goalDone = done >= goal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        WirdBodyText(
          goalDone
              ? 'وردك اليومي أتممته اليوم: ${wirdArabicNumber(done)} '
                  'من ${wirdArabicNumber(goal)} $unitName، تقبل الله. '
                  'حضرت ${wirdArabicNumber(wird.presenceCount(_now))} '
                  'من آخر ${wirdArabicNumber(kPresenceWindowDays)} يوماً، '
                  'وفوات يوم لا يصفّر شيئاً.'
              : 'وردك اليومي: ${wirdArabicNumber(done)} من '
                  '${wirdArabicNumber(goal)} $unitName اليوم، وحضرت '
                  '${wirdArabicNumber(wird.presenceCount(_now))} من آخر '
                  '${wirdArabicNumber(kPresenceWindowDays)} يوماً، '
                  'وفوات يوم لا يصفّر شيئاً.',
        ),
        const SizedBox(height: 10),
        WirdProgressBar(
          fraction: goal == 0 ? 0 : done / goal,
          semanticLabel: 'تقدم ورد اليوم ${wirdArabicNumber(done)} '
              'من ${wirdArabicNumber(goal)} $unitName',
        ),
        if (!goalDone) ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              WirdActionButton(
                label: 'أتممت ورد اليوم',
                primary: true,
                icon: HamishIcon.check,
                onTap: () => unawaited(
                  _saveWird(wird.recordWirdReading(_now, goal - done)),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// أذكار رمضان من فئات حصن المسلم الموجودة، بلا نص مخترع.
  Widget _adhkarSection() {
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const WirdSectionTitle(
            icon: HamishIcon.tasbih,
            title: 'أذكار رمضان',
          ),
          const SizedBox(height: 4),
          const WirdBodyText(
            'من أذكار حصن المسلم في التطبيق: ذكر الوقت والاستغفار '
            'والتوبة، بمصدر كل ذكر وعدد تكراره كما هي محفوظة.',
          ),
          const SizedBox(height: 12),
          if (_adhkarFailed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const WirdBodyText(
                  'تعذر فتح الأذكار المحفوظة على الهاتف. جرّب مرة أخرى.',
                ),
                const SizedBox(height: 12),
                Wrap(
                  children: <Widget>[
                    WirdActionButton(
                      label: 'حاول مرة أخرى',
                      primary: true,
                      onTap: () {
                        setState(() => _adhkarFailed = false);
                        unawaited(_loadAdhkar());
                      },
                    ),
                  ],
                ),
              ],
            )
          else if (_adhkar.isEmpty)
            const WirdBodyText('تُفتح الأذكار على هاتفك…', muted: true)
          else
            for (final AdhkarCategory category in _adhkarCategories)
              if (_adhkar[category] != null) _adhkarGroup(category),
        ],
      ),
    );
  }

  Widget _adhkarGroup(AdhkarCategory category) {
    final List<Dhikr> items = _adhkar[category]!;
    final bool expanded = _expandedAdhkar.contains(category);
    final List<Dhikr> shown = expanded ? items : items.take(3).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            category.nameAr,
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 17,
              height: 1.6,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          for (final Dhikr dhikr in shown) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              dhikr.text,
              style: TextStyle(
                fontFamily: AppFonts.amiri,
                fontSize: 21,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
            Text(
              'يكرر ${repeatLabel(dhikr.repeat)}'
              '${dhikrSourceLine(dhikr).isEmpty ? '' : ' · ${dhikrSourceLine(dhikr)}'}',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14,
                height: 1.7,
                fontWeight: FontWeight.w600,
                color: AppColors.ink.withValues(alpha: 0.72),
              ),
            ),
          ],
          if (items.length > 3) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              children: <Widget>[
                WirdActionButton(
                  label: expanded
                      ? 'طيّ ${category.nameAr}'
                      : 'عرض كل ${category.nameAr} '
                          '(${wirdArabicNumber(items.length)})',
                  onTap: () => setState(() {
                    if (expanded) {
                      _expandedAdhkar.remove(category);
                    } else {
                      _expandedAdhkar.add(category);
                    }
                  }),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// نقطة مفتاح ألوان شبكة الصيام باسمها المكتوب.
class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppColors.gold),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 14.5,
              height: 1.6,
              fontWeight: FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}
