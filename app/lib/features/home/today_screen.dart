import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/hero_slide.dart';
import 'package:hamish_almushaf/features/home/today_cards.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';

/// صفحة «اليوم» مرتبة بترتيب يوم المسلم نفسه دون ازدحام: اسم
/// التطبيق بالرقعة وتاريخ اليوم والإعدادات فوق، هيدر الشيوخ، آية
/// اليوم، ثم «يومك في لمحة» (الصلاة القادمة وآخر موضع والورد
/// والحضور) قبل شرائح التصنيفات وسكة القراء، و«أبواب أخرى»
/// أخيراً. كل قسم بعنوان مذهّب ودخول متدرج هادئ يحترم تقليل
/// الحركة، فتعرف العين أين هي وما التالي من أول نظرة.
///
/// كل البطاقات ببيانات حقيقية محفوظة على الهاتف أو محسوبة منه،
/// بلا بيانات تجريبية وبلا وسم نموذج. تتجاوب من 280 إلى 1440 بلا
/// تمرير أفقي للصفحة وبلا قص، وأهداف اللمس لا تقل عن 56.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.onOpenReciters,
    required this.onOpenSettings,
    this.onOpenWird,
    this.onOpenNamesDuas,
    this.onOpenCalendar,
    this.onOpenLectures,
  });

  final VoidCallback onOpenReciters;
  final VoidCallback onOpenSettings;

  /// فتح شاشة الورد والختمة والحفظ من بطاقة ورد اليوم؛ يمرره
  /// الهيكل، وبلا تمرير تبقى البطاقة عرضاً فقط.
  final VoidCallback? onOpenWird;

  /// فتح أسماء الله الحسنى والأدعية والرقية، يمرره الهيكل.
  final VoidCallback? onOpenNamesDuas;

  /// فتح التقويم الهجري والمناسبات، يمرره الهيكل.
  final VoidCallback? onOpenCalendar;

  /// فتح المحاضرات الدينية ودوائر المشايخ، يمرره الهيكل.
  final VoidCallback? onOpenLectures;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  String _category = 'all';

  /// وضع رمضان ظاهر الآن: تلقائياً في الشهر بالتقويم الهجري
  /// الحسابي من أول إطار، أو بتفعيل يدوي تعلمه البطاقة بعد
  /// قراءة حالتها المحفوظة. عند ظهوره تتقدم بطاقته بعد آية
  /// اليوم، وخارج الشهر تهدأ أسفل بطاقة الورد.
  bool _ramadanActive = RamadanStatus.of(DateTime.now()).isRamadan;

  void _onRamadanActiveChanged(bool active) {
    if (mounted && active != _ramadanActive) {
      setState(() => _ramadanActive = active);
    }
  }

  List<TodayReciter> get _railReciters {
    if (_category == 'all') {
      return todayReciters;
    }
    return todayReciters
        .where((TodayReciter r) => r.categories.contains(_category))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double pad = width < 360
            ? 14
            : width < 700
                ? 20
                : 32;
        final bool wide = width >= 860;
        return ListView(
          padding: EdgeInsets.fromLTRB(pad, 14, pad, 28),
          children: <Widget>[
            _Reveal(index: 0, child: _topBar(width)),
            const SizedBox(height: 14),
            _Reveal(
              index: 1,
              child: HeroSlide(
                reciters: todayReciters,
                onOpenReciters: widget.onOpenReciters,
              ),
            ),
            const SizedBox(height: 22),
            const _Reveal(index: 2, child: AyahTodayCard()),
            if (_ramadanActive) ...<Widget>[
              const SizedBox(height: 16),
              _Reveal(
                index: 3,
                child:
                    RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
              ),
            ],
            const SizedBox(height: 26),
            _Reveal(
              index: 3,
              child: _sectionHeading(
                'يومك في لمحة',
                'صلاتك القادمة وموضعك ووردك، من بياناتك المحفوظة على هاتفك',
                HamishIcon.lantern,
              ),
            ),
            const SizedBox(height: 12),
            _Reveal(
              index: 4,
              child: wide
                  ? const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(child: NextPrayerCard()),
                        SizedBox(width: 16),
                        Expanded(child: LastPositionCard()),
                      ],
                    )
                  : const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        NextPrayerCard(),
                        SizedBox(height: 14),
                        LastPositionCard(),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            _Reveal(index: 5, child: WirdCard(onTap: widget.onOpenWird)),
            if (!_ramadanActive) ...<Widget>[
              const SizedBox(height: 14),
              RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
            ],
            const SizedBox(height: 26),
            _Reveal(
              index: 6,
              child: _sectionHeading(
                'أنصت واختر قارئك',
                'قراء السودان والعالم، صنّفهم كما تحب واستمع',
                HamishIcon.compass,
              ),
            ),
            const SizedBox(height: 12),
            _categoryChips(),
            const SizedBox(height: 14),
            _railHeader(),
            _reciterRail(width),
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 6),
              child: ReciterPortraitNote(),
            ),
            if (widget.onOpenNamesDuas != null ||
                widget.onOpenCalendar != null ||
                widget.onOpenLectures != null) ...<Widget>[
              const SizedBox(height: 22),
              _sectionHeading(
                'أبواب أخرى',
                'أسماء الله الحسنى والتقويم والمحاضرات، كلها على هاتفك',
                HamishIcon.star,
              ),
              const SizedBox(height: 12),
              _moreEntries(width),
            ],
          ],
        );
      },
    );
  }

  /// عنوان قسم موحد: قرص أيقونة مذهّب، عنوان أميري، شرح
  /// قصير، وخط ذهبي يمتد بقيته فيفصل الأقسام بلا ازدحام.
  Widget _sectionHeading(String title, String subtitle, HamishIcon icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[AppColors.paperWarm, AppColors.mist],
            ),
            border: Border.all(color: AppColors.gold, width: 1.8),
          ),
          alignment: Alignment.center,
          child: HamishIconView(icon: icon, size: 26, color: AppColors.mosque),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 2,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: LinearGradient(
                    colors: <Color>[
                      AppColors.gold,
                      AppColors.gold.withValues(alpha: 0.05),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _todayLine() {
    final DateTime now = DateTime.now();
    final HijriDate hijri = HijriDate.fromGregorian(now);
    return '${weekdayNamesAr[now.weekday - 1]} '
        '${arabicIndicDigits(now.day)} '
        '${gregorianMonthNamesAr[now.month - 1]} · '
        '${arabicIndicDigits(hijri.day)} ${hijri.monthNameAr} '
        '${arabicIndicDigits(hijri.year)}هـ';
  }

  Widget _settingsButton({bool compact = false}) {
    return Semantics(
      button: true,
      label: 'فتح الإعدادات',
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
          onTap: widget.onOpenSettings,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: BoxConstraints(
              minWidth: 56,
              minHeight: 56,
              maxWidth: compact ? 148 : 260,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: 10,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                HamishIconView(
                  icon: HamishIcon.settings,
                  size: 32,
                  color: AppColors.mosqueDark,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: ExcludeSemantics(
                    child: Text(
                      'الإعدادات',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mosqueDark,
                      ),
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

  Widget _topBar(double width) {
    final double nameSize = width < 520 ? 26 : 42;
    // الاسم يلتف عند الضيق وخط نظام مكبّر بدل تصغيره قسراً.
    final Widget name = Padding(
      padding: AppFonts.ruqaaNamePadding(nameSize),
      child: Semantics(
        header: true,
        child: Text(
          'هامش المصحف',
          style: AppFonts.ruqaaNameStyle(fontSize: nameSize),
          strutStyle: AppFonts.ruqaaNameStrut(nameSize),
        ),
      ),
    );
    final Widget datePill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.mist.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.55)),
      ),
      child: Text(
        _todayLine(),
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 13.5,
          height: 1.6,
          fontWeight: FontWeight.w700,
          color: AppColors.mosqueDark,
        ),
      ),
    );
    final Widget star = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold, width: 1.8),
      ),
      alignment: Alignment.center,
      child: HamishIconView(
        icon: HamishIcon.star,
        size: 28,
        color: AppColors.mosque,
      ),
    );
    // صف واحد: الاسم والإعدادات، والتاريخ تحتهما بعرض
    // الإطار فلا يلتف الاسم ولا التاريخ ولا يطول الرأس
    // ويزاحم هيدر الشيوخ تحته.
    final Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            if (width >= 520) ...<Widget>[
              star,
              const SizedBox(width: 10),
            ],
            Expanded(child: name),
            const SizedBox(width: 8),
            _settingsButton(compact: width < 520),
          ],
        ),
        const SizedBox(height: 6),
        datePill,
      ],
    );
    // إطار هامش مذهّب يجمع الاسم والتاريخ والإعدادات في
    // رأس واحد واضح، بزاوية قوس خفيفة من هوية التطبيق.
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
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
      child: content,
    );
  }

  /// أبواب أخرى بأزرار مكتوبة 56 فأكثر، لكل باب شرح سطر
  /// واحد يعرف به قبل لمسه؛ على الشاشة الواسعة شبكة عمودين.
  Widget _moreEntries(double width) {
    Widget entry(
      String label,
      String subtitle,
      HamishIcon icon,
      VoidCallback onTap,
    ) {
      return Semantics(
        button: true,
        label: '$label، $subtitle',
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
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.mist,
                      border: Border.all(color: AppColors.gold, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: HamishIconView(
                      icon: icon,
                      size: 26,
                      color: AppColors.mosque,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            label,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16.5,
                              height: 1.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13.5,
                              height: 1.55,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink.withValues(alpha: 0.75),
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

    final List<Widget> entries = <Widget>[
      if (widget.onOpenNamesDuas != null)
        entry(
          'أسماء الله الحسنى والأدعية والرقية',
          'تسعة وتسعون اسماً بمعانيها، وأدعية ورقية بمصادرها',
          HamishIcon.lantern,
          widget.onOpenNamesDuas!,
        ),
      if (widget.onOpenCalendar != null)
        entry(
          'التقويم الهجري والمناسبات',
          'شهرك الهجري ومناسباته وعدّها بهدوء',
          HamishIcon.star,
          widget.onOpenCalendar!,
        ),
      if (widget.onOpenLectures != null)
        entry(
          'المحاضرات الدينية ودوائر المشايخ',
          'محاضرات ودوائر تنزّلها وتسمعها دون إنترنت',
          HamishIcon.minaret,
          widget.onOpenLectures!,
        ),
    ];
    if (width >= 760 && entries.length > 1) {
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: <Widget>[
          for (final Widget item in entries)
            SizedBox(width: (width - 64 - 14) / 2, child: item),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 12),
          entries[i],
        ],
      ],
    );
  }

  Widget _categoryChips() {
    // Wrap ظاهر كاملاً بدل تمرير أفقي يقصّ شريحة عند الحافة
    // فيصغر هدفها المرئي عن 56.
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final TodayCategory category in todayCategories)
          _categoryChip(category),
      ],
    );
  }

  Widget _categoryChip(TodayCategory category) {
    final bool selected = category.key == _category;
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: true,
      selected: selected,
      label: 'تصنيف ${category.label}',
      onTap: () => setState(() => _category = category.key),
      child: AnimatedContainer(
        duration: HamishMotion.durationFor(context, HamishMotion.small),
        curve: HamishMotion.curve,
        decoration: BoxDecoration(
          color: selected ? AppColors.mosque : AppColors.paperWarm,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.gold, width: 1.5),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: AppColors.mosque.withValues(alpha: 0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : const <BoxShadow>[],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _category = category.key),
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 56,
              constraints: const BoxConstraints(minWidth: 56),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (selected) ...<Widget>[
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 20,
                        color: AppColors.night
                            ? AppColors.mosqueDark
                            : const Color(0xFFFFF8E6),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        category.label,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? (AppColors.night
                                  ? AppColors.mosqueDark
                                  : const Color(0xFFFFF8E6))
                              : AppColors.mosqueDark,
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
    );
  }

  Widget _railHeader() {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      children: <Widget>[
        Text(
          'قراء ينتظرونك',
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 25,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: AppColors.mosqueDark,
          ),
        ),
        TextButton(
          onPressed: widget.onOpenReciters,
          style: TextButton.styleFrom(
            minimumSize: const Size(56, 56),
            foregroundColor: AppColors.mosque,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'كل القراء',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              HamishIconView(
                icon: HamishIcon.chevron,
                size: 18,
                color: AppColors.mosque,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reciterRail(double width) {
    final List<TodayReciter> reciters = _railReciters;
    final double itemWidth = (width * 0.34).clamp(112.0, 142.0);
    final double photoHeight = itemWidth;
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    // ارتفاع النصين تحت الصورة يكبر مع تكبير خط النظام حتى لا يُقصّا.
    final double textHeight = (17.5 * 1.35 * 2 + 14 * 1.6) * textScale;
    return AnimatedSwitcher(
      duration: HamishMotion.durationFor(context, HamishMotion.overlap),
      switchInCurve: HamishMotion.curve,
      switchOutCurve: HamishMotion.curve,
      child: SizedBox(
        key: ValueKey<String>(_category),
        height: photoHeight + 26 + textHeight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: reciters.length,
          separatorBuilder: (BuildContext context, int index) =>
              const SizedBox(width: 14),
          itemBuilder: (BuildContext context, int index) {
            final TodayReciter reciter = reciters[index];
            return Semantics(
              button: true,
              label:
                  'الشيخ ${reciter.name}، ${reciter.riwaya}، اضغط لفتح القراء',
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: widget.onOpenReciters,
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    width: itemWidth,
                    child: Column(
                      children: <Widget>[
                        // دائرة متقدمة على بنية أنصت: حلقة ذهبية خارجية
                        // وحلقة داخلية وهالة هادئة، والصورة المرخصة
                        // أو البورتريه المرسوم داخلها بلا ادعاء.
                        Container(
                          width: photoHeight,
                          height: photoHeight,
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                AppColors.paperWarm,
                                AppColors.mist,
                              ],
                            ),
                            border:
                                Border.all(color: AppColors.gold, width: 2.5),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: AppColors.ink.withValues(alpha: 0.16),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color:
                                    AppColors.goldDark.withValues(alpha: 0.65),
                                width: 1.4,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ReciterPortrait(
                              seed: reciter.seed,
                              semanticLabel:
                                  'بورتريه مرسوم للشيخ ${reciter.name}',
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          reciter.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 17.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                        Text(
                          reciter.riwaya,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.6,
                            color: AppColors.ink.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// دخول متدرج لأقسام «اليوم»: تلاشٍ وصعود خفيف بترتيب
/// الأقسام، مرة واحدة عند بناء الصفحة، وبلا أي حركة مع
/// تقليل حركة النظام. لا حركة متكررة أبداً.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final double start = (index * 0.09).clamp(0.0, 0.55);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 780),
      curve: Interval(start, 1, curve: HamishMotion.curve),
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
