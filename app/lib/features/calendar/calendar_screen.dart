import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/calendar/islamic_occasions.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة التقويم الهجري والمناسبات القادمة بالتصميم المعتمد:
/// تاريخ اليوم الهجري والميلادي، شبكة شهر هجري تتنقل بين
/// الشهور وتختار يوماً فتعرض تفاصيله، مناسبات قادمة بعدّ
/// تنازلي بالأيام، واقتراحات صيام الأيام البيض والاثنين
/// والخميس. كل الحساب على الهاتف من [HijriDate] الحسابي،
/// ومعه تنبيه دائم أن الرؤية أو الإعلان الرسمي قد يختلف بيوم.
///
/// [today] يمرر في الاختبارات لتثبيت اليوم، و[onBack] يظهر
/// زر رجوع إن فتحت الشاشة من موضع يحتاج رجوعاً.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.today, this.onBack});

  /// يوم الشاشة، أو يوم الجهاز إن لم يمرر.
  final DateTime? today;

  /// فعل الرجوع، وبلا تمريره لا يظهر زر رجوع.
  final VoidCallback? onBack;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late final DateTime _today = dateOnlyUtc(widget.today ?? DateTime.now());
  late final HijriDate _todayHijri = HijriDate.fromGregorian(_today);

  late int _viewYear = _todayHijri.year;
  late int _viewMonth = _todayHijri.month;
  late HijriDate _selected = _todayHijri;

  void _moveMonth(int delta) {
    setState(() {
      int year = _viewYear;
      int month = _viewMonth + delta;
      if (month < 1) {
        month = 12;
        year--;
      } else if (month > 12) {
        month = 1;
        year++;
      }
      if (year < 1) {
        return;
      }
      _viewYear = year;
      _viewMonth = month;
      _selected = HijriDate(year, month, 1);
    });
  }

  void _goToday() {
    setState(() {
      _viewYear = _todayHijri.year;
      _viewMonth = _todayHijri.month;
      _selected = _todayHijri;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<IslamicOccasion> upcoming = upcomingOccasions(_today);
    final WhiteDaysPeriod whiteDays = nextWhiteDays(_today);
    final List<WeekdayFast> weekdayFasts =
        upcomingMondayThursdayFasts(_today, count: 2);

    final Widget monthSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle(
          title: 'الشهر الهجري',
          subtitle: 'اختر يوماً لعرض تاريخه ومناسبته',
        ),
        MarginFrame(
          marginLabel: 'التقويم',
          child: _MonthGrid(
            viewYear: _viewYear,
            viewMonth: _viewMonth,
            today: _todayHijri,
            selected: _selected,
            onMoveMonth: _moveMonth,
            onGoToday: _goToday,
            onSelect: (HijriDate date) {
              setState(() => _selected = date);
            },
          ),
        ),
      ],
    );

    final Widget occasionsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SectionTitle(
          title: 'المناسبات القادمة',
          subtitle: 'بتواريخها الهجرية والميلادية والعد التنازلي',
        ),
        for (final IslamicOccasion occasion in upcoming) ...<Widget>[
          _OccasionCard(occasion: occasion, today: _today),
          const SizedBox(height: 10),
        ],
        const SectionTitle(
          title: 'صيام مستحب',
          subtitle: 'الأيام البيض والاثنين والخميس القادمة',
        ),
        _WhiteDaysCard(period: whiteDays, today: _today),
        const SizedBox(height: 10),
        for (final WeekdayFast fast in weekdayFasts) ...<Widget>[
          _WeekdayFastCard(fast: fast, today: _today),
          const SizedBox(height: 10),
        ],
        const Text(
          'لا تعرض أيام العيد وأيام التشريق للصيام أبداً، '
          'وتتخطاها الاقتراحات تلقائياً.',
          style: TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 14,
            height: 1.6,
            color: AppColors.goldDark,
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (widget.onBack != null) ...<Widget>[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    height: 56,
                    child: OutlinedButton.icon(
                      onPressed: widget.onBack,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.mosque,
                        side: const BorderSide(
                          color: AppColors.mosque,
                          width: 1.4,
                        ),
                        textStyle: const TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      icon: const HamishIconView(
                        icon: HamishIcon.chevron,
                        size: 22,
                        color: AppColors.mosque,
                        flipHorizontal: true,
                      ),
                      label: const Text('رجوع'),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              MarginFrame(
                marginLabel: 'اليوم هجرياً',
                child: _TodayHeader(
                  todayHijri: _todayHijri,
                  today: _today,
                  next: upcoming.first,
                ),
              ),
              const SizedBox(height: 14),
              const _SightingNotice(),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  if (constraints.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 5, child: monthSection),
                        const SizedBox(width: 18),
                        Expanded(flex: 5, child: occasionsSection),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[monthSection, occasionsSection],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ترويسة اليوم: التاريخ الهجري كبيراً بالأميري، والميلادي
/// تحته، وأقرب مناسبة وعدها التنازلي.
class _TodayHeader extends StatelessWidget {
  const _TodayHeader({
    required this.todayHijri,
    required this.today,
    required this.next,
  });

  final HijriDate todayHijri;
  final DateTime today;
  final IslamicOccasion next;

  @override
  Widget build(BuildContext context) {
    final IslamicOccasion? todayOccasion = occasionOnHijriDate(todayHijri);
    return Semantics(
      container: true,
      header: true,
      label: 'اليوم ${todayHijri.formatAr()}، '
          'الموافق ${formatGregorianAr(today)}'
          '${todayOccasion == null ? '' : '، وهو ${todayOccasion.nameAr}'}'
          '، وأقرب مناسبة ${next.nameAr} ${next.countdownAr(today)}',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'التقويم الهجري',
              style: TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              todayHijri.formatAr(),
              style: const TextStyle(
                fontFamily: AppFonts.amiri,
                fontSize: 34,
                height: 1.45,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
            Text(
              'الموافق ${formatGregorianAr(today)}',
              style: const TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 17,
                height: 1.6,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.paperWarm,
                border: Border.all(color: AppColors.mist),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    HamishIconView(
                      icon: _occasionIcon(next.kind),
                      size: 28,
                      color: AppColors.mosque,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        todayOccasion != null
                            ? 'اليوم ${todayOccasion.nameAr}، '
                                'تقبل الله منا ومنكم'
                            : 'أقرب مناسبة: ${next.nameAr} '
                                '${next.countdownAr(today)}',
                        style: const TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 16,
                          height: 1.6,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// تنبيه اختلاف الرؤية الدائم، مكتوباً لا لوناً وحده.
class _SightingNotice extends StatelessWidget {
  const _SightingNotice();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'تنبيه: ${IslamicOccasion.sightingNoteAr}',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.gold),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Padding(
            padding: EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                HamishIconView(
                  icon: HamishIcon.star,
                  size: 26,
                  color: AppColors.goldDark,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    IslamicOccasion.sightingNoteAr,
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 15,
                      height: 1.65,
                      color: AppColors.ink,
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

/// شبكة شهر هجري واحد مع تنقل بين الشهور وتفاصيل اليوم المختار.
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.viewYear,
    required this.viewMonth,
    required this.today,
    required this.selected,
    required this.onMoveMonth,
    required this.onGoToday,
    required this.onSelect,
  });

  final int viewYear;
  final int viewMonth;
  final HijriDate today;
  final HijriDate selected;
  final ValueChanged<int> onMoveMonth;
  final VoidCallback onGoToday;
  final ValueChanged<HijriDate> onSelect;

  /// أسماء أيام الأسبوع بدءاً من الأحد، ترتيب أعمدة الشبكة.
  static const List<String> _weekHeader = <String>[
    'الأحد',
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
  ];

  @override
  Widget build(BuildContext context) {
    final HijriDate first = HijriDate(viewYear, viewMonth, 1);
    final int days = HijriDate.daysInMonth(viewYear, viewMonth);
    final HijriDate last = HijriDate(viewYear, viewMonth, days);
    // الأحد أول عمود: إزاحة الغرّة بحسب يوم أسبوعها.
    final int offset = first.weekday % 7;
    final DateTime firstGregorian = first.toGregorian();
    final DateTime lastGregorian = last.toGregorian();
    final String gregorianRange =
        '${formatGregorianAr(firstGregorian, withWeekday: false)}'
        ' إلى ${formatGregorianAr(lastGregorian, withWeekday: false)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _MonthNavButton(
              label: 'الشهر السابق',
              flipChevron: true,
              onPressed: () => onMoveMonth(-1),
            ),
            Expanded(
              child: Semantics(
                header: true,
                label:
                    '${first.monthNameAr} ${arabicIndicDigits(viewYear)} هـ، '
                    '$gregorianRange',
                child: ExcludeSemantics(
                  child: Column(
                    children: <Widget>[
                      Text(
                        '${first.monthNameAr} '
                        '${arabicIndicDigits(viewYear)} هـ',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppFonts.amiri,
                          fontSize: 26,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                      Text(
                        gregorianRange,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 14,
                          height: 1.55,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _MonthNavButton(
              label: 'الشهر التالي',
              flipChevron: false,
              onPressed: () => onMoveMonth(1),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            for (final String name in _weekHeader)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // صفوف يدوية لا GridView: إطار الهامش يقيس ارتفاعه
        // الجوهري، ومنفذ الشبكة لا يدعم ذلك فينهار البناء.
        ..._dayRows(offset: offset, days: days),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 18,
          runSpacing: 6,
          children: <Widget>[
            _LegendItem(
              swatch: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.mosque,
                  borderRadius: BorderRadius.all(Radius.circular(4)),
                ),
                child: SizedBox(width: 16, height: 16),
              ),
              label: 'اليوم',
            ),
            _LegendItem(
              swatch: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.goldDark,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(width: 10, height: 10),
              ),
              label: 'مناسبة',
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SelectedDayDetails(date: selected),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: onGoToday,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mosque,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('العودة إلى اليوم'),
          ),
        ),
      ],
    );
  }

  /// صفوف أيام الشهر سبعة في كل صف، وخلية كل يوم بارتفاع ٥٦،
  /// والفراغات قبل الغرّة وبعد آخر الشهر تحفظ محاذاة الأعمدة.
  List<Widget> _dayRows({required int offset, required int days}) {
    final List<Widget> cells = <Widget>[
      for (int i = 0; i < offset; i++) const SizedBox.shrink(),
    ];
    for (int day = 1; day <= days; day++) {
      final HijriDate date = HijriDate(viewYear, viewMonth, day);
      cells.add(
        _DayCell(
          date: date,
          isToday: date == today,
          isSelected: date == selected,
          occasion: occasionOnHijriDate(date),
          onTap: () => onSelect(date),
        ),
      );
    }
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    return <Widget>[
      for (int row = 0; row < cells.length ~/ 7; row++) ...<Widget>[
        if (row > 0) const SizedBox(height: 3),
        SizedBox(
          height: 56,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int col = 0; col < 7; col++) ...<Widget>[
                if (col > 0) const SizedBox(width: 3),
                Expanded(child: cells[row * 7 + col]),
              ],
            ],
          ),
        ),
      ],
    ];
  }
}

/// زر تنقل بين الشهور، هدفه ٥٦×٥٦ ووصفه لقارئ الشاشة كامل.
class _MonthNavButton extends StatelessWidget {
  const _MonthNavButton({
    required this.label,
    required this.flipChevron,
    required this.onPressed,
  });

  final String label;
  final bool flipChevron;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: 56,
        height: 56,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            foregroundColor: AppColors.mosque,
            side: const BorderSide(color: AppColors.mosque, width: 1.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: HamishIconView(
            icon: HamishIcon.chevron,
            size: 26,
            color: AppColors.mosque,
            flipHorizontal: flipChevron,
          ),
        ),
      ),
    );
  }
}

/// خلية يوم في شبكة الشهر: ارتفاعها ٥٦، واليوم مملوء بالأخضر،
/// والمناسبة بنقطة ذهبية، والمختار بإطار ذهبي، وكلها موصوفة
/// نصاً لقارئ الشاشة لا لوناً وحده.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isToday,
    required this.isSelected,
    required this.occasion,
    required this.onTap,
  });

  final HijriDate date;
  final bool isToday;
  final bool isSelected;
  final IslamicOccasion? occasion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String label = '${date.formatAr()}، الموافق '
        '${formatGregorianAr(date.toGregorian())}'
        '${isToday ? '، وهو اليوم' : ''}'
        '${occasion == null ? '' : '، ${occasion!.nameAr}'}';
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: isToday ? AppColors.mosque : AppColors.paperWarm,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected ? AppColors.goldDark : AppColors.mist,
                width: isSelected ? 2.4 : 1,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    arabicIndicDigits(date.day),
                    style: TextStyle(
                      fontFamily: AppFonts.plexArabic,
                      fontSize: 17,
                      height: 1.3,
                      fontWeight: isToday || isSelected
                          ? FontWeight.w800
                          : FontWeight.w600,
                      color: isToday ? AppColors.paper : AppColors.ink,
                    ),
                  ),
                ),
                SizedBox(
                  height: 8,
                  child: occasion == null
                      ? null
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color:
                                isToday ? AppColors.mist : AppColors.goldDark,
                            shape: BoxShape.circle,
                          ),
                          child: const SizedBox(width: 7, height: 7),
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

/// عنصر في دليل علامات الشبكة: علامة واسمها مكتوباً.
class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.swatch, required this.label});

  final Widget swatch;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        swatch,
        const SizedBox(width: 7),
        Text(
          label,
          style: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// تفاصيل اليوم المختار تحت الشبكة، تعلن لقارئ الشاشة عند تغيرها.
class _SelectedDayDetails extends StatelessWidget {
  const _SelectedDayDetails({required this.date});

  final HijriDate date;

  @override
  Widget build(BuildContext context) {
    final IslamicOccasion? occasion = occasionOnHijriDate(date);
    final List<String> notes = <String>[
      if (occasion != null) '${occasion.nameAr}: ${occasion.descriptionAr}',
      if (occasion?.extraNoteAr != null) occasion!.extraNoteAr!,
      if (date.day >= 13 && date.day <= 15 && !isFastingProhibited(date))
        'من الأيام البيض، وصيامها مستحب.',
      if (isFastingProhibited(date)) 'يوم عيد أو تشريق، لا يصام.',
    ];
    final String text = '${date.formatAr()}، الموافق '
        '${formatGregorianAr(date.toGregorian())}'
        '${notes.isEmpty ? '' : '. ${notes.join(' ')}'}';
    return Semantics(
      container: true,
      liveRegion: true,
      label: 'اليوم المختار: $text',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.mist),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 16,
                height: 1.65,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// هيكل بطاقة موحد للمناسبات واقتراحات الصيام: أيقونة في دائرة
/// ومحتوى نصي وشارة عد تنازلي. الشارة بجانب النص في العرض
/// الواسع، وتحت النص في الضيق أو مع الخط المكبر حتى لا تزاحم
/// المحتوى ولا تفيض البطاقة. الوصف لقارئ الشاشة واحد كامل.
class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.icon,
    required this.semanticsLabel,
    required this.countdown,
    required this.child,
  });

  final HamishIcon icon;
  final String semanticsLabel;
  final String countdown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Widget iconBadge = DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.paperWarm,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: HamishIconView(icon: icon, size: 28, color: AppColors.mosque),
      ),
    );
    return Semantics(
      container: true,
      label: semanticsLabel,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paper,
            border: Border.all(color: AppColors.mist),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                final double textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final bool chipBeside =
                    constraints.maxWidth >= 360 && textScale < 1.6;
                if (chipBeside) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      iconBadge,
                      const SizedBox(width: 12),
                      Expanded(child: child),
                      const SizedBox(width: 10),
                      _CountdownChip(label: countdown),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    iconBadge,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          child,
                          const SizedBox(height: 10),
                          _CountdownChip(label: countdown),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة مناسبة قادمة: أيقونة واسم وتاريخان ووصف وعد تنازلي،
/// وتنبيه المولد الخاص إن كانت هي المناسبة.
class _OccasionCard extends StatelessWidget {
  const _OccasionCard({required this.occasion, required this.today});

  final IslamicOccasion occasion;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final String countdown = occasion.countdownAr(today);
    final String label =
        '${occasion.nameAr}، ${occasion.hijriDate.formatAr()}، '
        'الموافق ${formatGregorianAr(occasion.gregorianDate)}، '
        '$countdown. ${occasion.descriptionAr}'
        '${occasion.extraNoteAr == null ? '' : ' ${occasion.extraNoteAr}'}';
    return _CardShell(
      icon: _occasionIcon(occasion.kind),
      semanticsLabel: label,
      countdown: countdown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            occasion.nameAr,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 18,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          Text(
            '${occasion.hijriDate.formatAr()} · '
            '${formatGregorianAr(occasion.gregorianDate, withWeekday: false)}',
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 15,
              height: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
          Text(
            occasion.descriptionAr,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 14.5,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          if (occasion.extraNoteAr != null)
            Text(
              occasion.extraNoteAr!,
              style: const TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: AppColors.clay,
              ),
            ),
        ],
      ),
    );
  }
}

/// شارة العد التنازلي بالأيام.
class _CountdownChip extends StatelessWidget {
  const _CountdownChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.mist,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 14,
            height: 1.4,
            fontWeight: FontWeight.w800,
            color: AppColors.mosqueDark,
          ),
        ),
      ),
    );
  }
}

/// بطاقة الأيام البيض الحالية أو القادمة بعدها التنازلي.
class _WhiteDaysCard extends StatelessWidget {
  const _WhiteDaysCard({required this.period, required this.today});

  final WhiteDaysPeriod period;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final bool current = period.contains(today);
    final String daysText = period.fastableDates
        .map((HijriDate date) => arabicIndicDigits(date.day))
        .join(' و');
    final String countdown = current
        ? 'نحن الآن في الأيام البيض'
        : 'تبدأ ${countdownLabelAr(period.daysUntilStart(today))}';
    final String datesText = 'الأيام $daysText من ${period.monthNameAr} '
        '${arabicIndicDigits(period.hijriYear)} هـ · '
        'من ${formatGregorianAr(period.fastableDates.first.toGregorian(), withWeekday: false)} '
        'إلى ${formatGregorianAr(period.endGregorian, withWeekday: false)}';
    return _FastingCard(
      icon: HamishIcon.star,
      title: 'الأيام البيض',
      body: '$datesText. صيامها مستحب في كل شهر هجري.',
      note: period.noteAr,
      countdown: countdown,
    );
  }
}

/// بطاقة صيام اثنين أو خميس قادم بعده التنازلي.
class _WeekdayFastCard extends StatelessWidget {
  const _WeekdayFastCard({required this.fast, required this.today});

  final WeekdayFast fast;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final bool inRamadan = fast.hijriDate.month == 9;
    return _FastingCard(
      icon: HamishIcon.bookmark,
      title: 'صيام ${fast.weekdayNameAr}',
      body: '${fast.hijriDate.formatAr()} · '
          '${formatGregorianAr(fast.gregorianDate, withWeekday: false)}',
      note: inRamadan ? 'هذا اليوم داخل رمضان، فهو من صيام الشهر نفسه.' : null,
      countdown: fast.countdownAr(today),
    );
  }
}

/// بطاقة اقتراح صيام موحدة الشكل والوصول.
class _FastingCard extends StatelessWidget {
  const _FastingCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.countdown,
    this.note,
  });

  final HamishIcon icon;
  final String title;
  final String body;
  final String countdown;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      icon: icon,
      semanticsLabel:
          '$title، $body، $countdown${note == null ? '' : '. $note'}',
      countdown: countdown,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 18,
              height: 1.5,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          Text(
            body,
            style: const TextStyle(
              fontFamily: AppFonts.plexArabic,
              fontSize: 15,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          if (note != null)
            Text(
              note!,
              style: const TextStyle(
                fontFamily: AppFonts.plexArabic,
                fontSize: 14,
                height: 1.6,
                fontWeight: FontWeight.w700,
                color: AppColors.clay,
              ),
            ),
        ],
      ),
    );
  }
}

/// أيقونة كل مناسبة من أيقونات الهامش الإسلامية المرسومة.
HamishIcon _occasionIcon(IslamicOccasionKind kind) {
  return switch (kind) {
    IslamicOccasionKind.hijriNewYear => HamishIcon.today,
    IslamicOccasionKind.ashura => HamishIcon.bookmark,
    IslamicOccasionKind.mawlid => HamishIcon.star,
    IslamicOccasionKind.ramadanStart => HamishIcon.lantern,
    IslamicOccasionKind.eidAlFitr => HamishIcon.star,
    IslamicOccasionKind.arafah => HamishIcon.kaaba,
    IslamicOccasionKind.eidAlAdha => HamishIcon.kaaba,
  };
}
