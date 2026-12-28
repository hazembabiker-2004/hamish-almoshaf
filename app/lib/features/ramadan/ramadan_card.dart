/// بطاقة «وضع رمضان» في صفحة «اليوم».
///
/// تظهر بارزة تلقائياً داخل رمضان بالتقويم الهجري الحسابي،
/// وخارج الشهر بطاقة هادئة فيها تفعيل يدوي للتجربة. عدّاد
/// الإفطار والإمساك من مواقيت مدينة المستخدم المحفوظة المحسوبة
/// على الهاتف، وتسجيل صيام اليوم من البطاقة نفسها بلا عقاب.
/// لا أيقونة اتصال هنا ولا في الشاشة، ولا وضع مبسط منفصل:
/// الواجهة نفسها مريحة لكل الأعمار كما في بقية التطبيق.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/calendar/islamic_occasions.dart'
    show IslamicOccasion;
import 'package:hamish_almushaf/core/data/prayer/prayer.dart'
    show CitiesRepository, SavedPrayerChoice;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_prayer.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_repository.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_screen.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

/// بطاقة وضع رمضان في «اليوم»، تفتح شاشة رمضان الكاملة.
class RamadanCard extends StatefulWidget {
  const RamadanCard({
    super.key,
    this.clock,
    this.repository,
    this.citiesRepository,
    this.fixedPrayerChoice,
    this.onOpenRamadan,
    this.onActiveChanged,
  });

  /// ساعة قابلة للحقن للاختبارات، والافتراضي ساعة الجهاز.
  final DateTime Function()? clock;

  /// مستودع حالة رمضان المحلي؛ بلا تمرير يستعمل SharedPreferences.
  final RamadanRepository? repository;

  /// مستودع المدن لاختيار المواقيت المحفوظ، اختياري.
  final CitiesRepository? citiesRepository;

  /// اختيار مواقيت ثابت للاختبارات والمعاينة فقط.
  final SavedPrayerChoice? fixedPrayerChoice;

  /// فتح شاشة رمضان بمعالج خارجي؛ بلا تمرير تفتح البطاقة الشاشة
  /// نفسها فوق «اليوم» وترجع إليها، فلا يحتاج الهيكل تغييراً.
  final VoidCallback? onOpenRamadan;

  /// يعلم «اليوم» هل الوضع ظاهر الآن ليتقدم موضع البطاقة في
  /// رمضان والتجربة ويهدأ خارجها.
  final ValueChanged<bool>? onActiveChanged;

  @override
  State<RamadanCard> createState() => _RamadanCardState();
}

class _RamadanCardState extends State<RamadanCard> {
  late final RamadanRepository _repository =
      widget.repository ?? const SharedPreferencesRamadanRepository();

  RamadanState? _state;
  RamadanPrayerDay? _prayer;
  bool _prayerLoaded = false;
  bool _saveFailed = false;
  Timer? _timer;
  late DateTime _now = _clockNow();

  DateTime _clockNow() => (widget.clock ?? DateTime.now)();

  RamadanStatus get _status => RamadanStatus.of(_now);

  bool get _active =>
      _status.isActive(manualTrial: _state?.manualTrial ?? false);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    // عدّاد حيّ بدقة الدقيقة: تحديث هادئ كل عشرين ثانية،
    // ويقف مع إغلاق البطاقة فلا مؤقتات معلقة.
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
        widget.onActiveChanged?.call(_active);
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
    try {
      state = await _repository.load();
    } on Object {
      state = const RamadanState();
    }
    if (!mounted) {
      return;
    }
    setState(() => _state = state);
    widget.onActiveChanged?.call(_active);
    await _loadPrayer();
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

  Future<void> _save(RamadanState next, {bool notify = true}) async {
    setState(() {
      _state = next;
      _saveFailed = false;
    });
    if (notify) {
      widget.onActiveChanged?.call(_active);
    }
    try {
      await _repository.save(next);
    } on Object {
      if (mounted) {
        setState(() => _saveFailed = true);
      }
    }
  }

  Future<void> _open() async {
    final VoidCallback? external = widget.onOpenRamadan;
    if (external != null) {
      external();
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => RamadanScreen(
          clock: widget.clock,
          repository: _repository,
          citiesRepository: widget.citiesRepository,
          fixedPrayerChoice: widget.fixedPrayerChoice,
        ),
      ),
    );
    if (mounted) {
      _now = _clockNow();
      await _load();
    }
  }

  Future<void> _setTrial(bool enabled) async {
    final RamadanState state = _state ?? const RamadanState();
    // عند التفعيل نفتح الشاشة قبل إعلام «اليوم» بتقدم البطاقة،
    // حتى لا يعاد تركيب البطاقة في موضعها الجديد قبل الفتح.
    await _save(state.copyWith(manualTrial: enabled), notify: !enabled);
    if (enabled && mounted) {
      await _open();
      if (mounted) {
        widget.onActiveChanged?.call(_active);
      }
    }
  }

  Future<void> _toggleFastedToday() async {
    final RamadanState state = _state ?? const RamadanState();
    final RamadanStatus status = _status;
    if (status.isRamadan) {
      final int day = status.dayOfRamadan!;
      final bool fasted =
          state.markFor(status.ramadanYear, day) == FastMark.fasted;
      await _save(
        state.withMark(
          status.ramadanYear,
          day,
          fasted ? FastMark.none : FastMark.fasted,
        ),
      );
    } else {
      await _save(
        state.withTrialFasted(_now, !state.trialFastedOn(_now)),
      );
    }
  }

  bool get _fastedToday {
    final RamadanState? state = _state;
    if (state == null) {
      return false;
    }
    final RamadanStatus status = _status;
    if (status.isRamadan) {
      return state.markFor(status.ramadanYear, status.dayOfRamadan!) ==
          FastMark.fasted;
    }
    return state.trialFastedOn(_now);
  }

  @override
  Widget build(BuildContext context) {
    if (_state == null) {
      return const WirdMarginCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            WirdSectionTitle(icon: HamishIcon.lantern, title: 'وضع رمضان'),
            SizedBox(height: 4),
            WirdBodyText('يُفتح وضع رمضان على هاتفك…', muted: true),
          ],
        ),
      );
    }
    return _active ? _activeCard() : _quietCard();
  }

  /// البطاقة البارزة داخل رمضان أو أثناء التجربة اليدوية.
  Widget _activeCard() {
    final RamadanStatus status = _status;
    final bool trial = !status.isRamadan;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: AppColors.mosqueDark,
        border: Border.all(color: AppColors.gold, width: 1.8),
        borderRadius: BorderRadius.circular(20),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.mosqueDark.withValues(alpha: 0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.lantern,
                size: 34,
                color: AppColors.mist,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        trial ? 'وضع رمضان — تجربة' : 'رمضان مبارك',
                        style: TextStyle(
                          fontFamily: AppFonts.amiri,
                          fontSize: 27,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: AppColors.paperWarm,
                        ),
                      ),
                    ),
                    Text(
                      trial
                          ? 'تجربة يدوية خارج الشهر · ${status.headlineAr}'
                          : status.headlineAr,
                      style: TextStyle(
                        fontFamily: AppFonts.plexArabic,
                        fontSize: 15,
                        height: 1.65,
                        fontWeight: FontWeight.w600,
                        color: AppColors.mist,
                      ),
                    ),
                    if (status.isLastTenNights)
                      Text(
                        status.isOddNightOfLastTen
                            ? 'من العشر الأواخر، وليلة وترية قادمة؛ '
                                'تحرّ ليلة القدر بهدوء.'
                            : 'من العشر الأواخر؛ أيام قليلة وبركة كبيرة.',
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 14.5,
                          height: 1.65,
                          color: AppColors.mist,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _countdownLines(dark: true),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              _darkButton(
                label: 'افتح وضع رمضان',
                primary: true,
                onTap: () => unawaited(_open()),
              ),
              _darkButton(
                label:
                    _fastedToday ? 'صمت اليوم، تقبل الله' : 'سجّل صيام اليوم',
                primary: false,
                onTap: () => unawaited(_toggleFastedToday()),
              ),
              if (trial)
                _darkButton(
                  label: 'إيقاف التجربة',
                  primary: false,
                  onTap: () => unawaited(_setTrial(false)),
                ),
            ],
          ),
          if (_saveFailed) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              'تعذر حفظ آخر تغيير على الهاتف، وسيعاد الحفظ مع تغييرك التالي.',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14,
                height: 1.65,
                color: AppColors.mist,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// البطاقة الهادئة خارج رمضان: موعد الشهر وزر تجربة يدوية.
  Widget _quietCard() {
    final RamadanStatus status = _status;
    final HijriDate start = status.ramadanStart;
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const WirdSectionTitle(
            icon: HamishIcon.lantern,
            title: 'وضع رمضان',
          ),
          const SizedBox(height: 4),
          WirdBodyText(
            '${status.headlineAr}، غرّته حسابياً '
            '${formatGregorianAr(start.toGregorian(), withWeekday: false)}. '
            'يظهر تلقائياً في الشهر بعدّاد الإفطار والإمساك وورد '
            'الختمة وتتبع الصيام، وجرّبه الآن إن شئت.',
          ),
          const SizedBox(height: 8),
          _countdownLines(dark: false),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: <Widget>[
              WirdActionButton(
                label: 'جرّب وضع رمضان الآن',
                primary: true,
                icon: HamishIcon.lantern,
                onTap: () => unawaited(_setTrial(true)),
              ),
            ],
          ),
          if (_saveFailed) ...<Widget>[
            const SizedBox(height: 10),
            const WirdBodyText(
              'تعذر حفظ آخر تغيير على الهاتف، وسيعاد الحفظ مع تغييرك التالي.',
              muted: true,
            ),
          ],
        ],
      ),
    );
  }

  /// سطرا العدّاد والموعد الآخر، أو غياب المواقيت بصدق.
  Widget _countdownLines({required bool dark}) {
    final Color mainColor = dark ? AppColors.paperWarm : AppColors.ink;
    final Color mutedColor =
        dark ? AppColors.mist : AppColors.ink.withValues(alpha: 0.72);
    final RamadanPrayerDay? prayer = _prayer;
    if (prayer == null) {
      return Text(
        _prayerLoaded
            ? 'تعذر حساب مواقيت مدينتك الآن؛ اختر مدينتك من '
                'المواقيت فيظهر عدّاد الإفطار والإمساك هنا.'
            : 'تُحسب مواقيت مدينتك على هاتفك…',
        style: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 15,
          height: 1.7,
          color: mutedColor,
        ),
      );
    }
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
    final String prayerName = iftarNext ? 'المغرب' : 'الفجر';
    return Semantics(
      label: '${countdown.kind.nameAr} بعد '
          '${formatRemainingAr(countdown.remaining(_now))}، '
          '$prayerName ${formatClockAr(countdown.at)} في '
          '${prayer.choice.city.nameAr}. '
          '$otherName $otherWhen ${formatClockAr(otherAt)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              '${countdown.kind.nameAr} بعد '
              '${formatRemainingAr(countdown.remaining(_now))}',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: dark ? 22 : 18,
                height: 1.55,
                fontWeight: FontWeight.w800,
                color: mainColor,
              ),
            ),
            Text(
              '$prayerName ${formatClockAr(countdown.at)} · '
              '${prayer.choice.city.nameAr} · '
              '$otherName $otherWhen ${formatClockAr(otherAt)}',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14.5,
                height: 1.7,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            ),
            if (dark)
              Text(
                IslamicOccasion.sightingNoteAr,
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 13.5,
                  height: 1.7,
                  color: mutedColor,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _darkButton({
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
}
