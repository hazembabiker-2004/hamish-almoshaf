import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/data/data.dart'
    show QuranRepository, UserRepository;
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/hero_slide.dart';
import 'package:hamish_almushaf/features/home/today_cards.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/prayer/prayer_binding.dart'
    show CitiesRepository;
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';
import 'package:hamish_almushaf/features/shell/player_inset.dart';

/// صفحة «اليوم» بهدوء وأولوية ظاهرة، من الأعلى إلى الأسفل:
///
/// ١. رأس خفيف: اسم التطبيق والتاريخ والإعدادات.
/// ٢. هيدر Slide مدمج: صورة الشيخ واسمه فقط.
/// ٣. آية اليوم كاملة بمصدرها — معلومة البطل الواحدة.
/// ٤. «يومك في لمحة»: الصلاة القادمة ثم ورد اليوم، بطاقتين
///    هادئتين لكل منهما خطوة تالية واحدة، ثم آخر موضع سطراً.
/// ٥. «أنصت واختر قارئك»: تصنيفات وسكة قراء صغيرة.
/// ٦. «أبواب أخرى» أخيراً.
///
/// مساحات فارغة واسعة بين الأقسام، وعناوين كاملة لا تقص،
/// وأرقام معزولة الاتجاه فلا تنعكس. آخر المحتوى يظهر كاملاً
/// فوق المشغل السفلي: الهيكل يحفظ مساحة المشغل خارج الجسم،
/// وهنا حشو سفلي سخي يضاف إليه خلوص المشغل المنشور.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.onOpenReciters,
    required this.onOpenSettings,
    this.onOpenWird,
    this.onOpenNamesDuas,
    this.onOpenCalendar,
    this.onOpenLectures,
    this.quranRepository,
    this.userRepository,
    this.citiesRepository,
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

  /// مستودعات الهيكل المشتركة لعمر التطبيق، تمرر لبطاقات
  /// اليوم فلا تنشئ كل بطاقة مستودعها الخاص. كل مستودع
  /// مصحف جديد بمثبت بذرة جديد يعيد قراءة قاعدة البذرة
  /// كاملة وبصمتها SHA-256 تزامنياً على خيط الواجهة عند
  /// أول استعلام، فكانت آية اليوم وآخر موضع والهيكل
  /// يكررون العمل الثقيل نفسه ثلاث مرات عند فتح التطبيق
  /// فيتعليق «اليوم» فجأة. بالمستودع المشترك الواحد
  /// يحدث التحقق مرة واحدة ويشارك مستقبله وذاكرته
  /// الجميع. بلا تمرير (اختبار معزول) تنشئ البطاقات
  /// مستودعات التطبيق كما كانت.
  final QuranRepository? quranRepository;
  final UserRepository? userRepository;
  final CitiesRepository? citiesRepository;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  String _category = 'all';

  /// وضع رمضان ظاهر الآن: تلقائياً في الشهر بالتقويم الهجري
  /// الحسابي من أول إطار، أو بتفعيل يدوي تعلمه البطاقة بعد
  /// قراءة حالتها المحفوظة. عند ظهوره تتقدم بطاقته بعد آية
  /// اليوم، وخارج الشهر تهدأ أسفل ورد اليوم.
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
    // حشو سفلي سخي فوق مساحة المشغل المحفوظة في الهيكل،
    // فيظهر آخر محتوى الصفحة كاملاً فوقه بلا قص ولا التصاق.
    final double bottomPad =
        56 + HamishPlayerInset.of(context).contentClearance;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double pad = width < 360
            ? 16
            : width < 700
                ? 22
                : 36;
        final bool wide = width >= 860;
        return ListView(
          // تمرير الصفحة الرئيسي صريح: متحكم نطاق تمرير
          // «اليوم» وحده في الهيكل، لا متحكم مسار مشترك.
          primary: true,
          padding: EdgeInsets.fromLTRB(pad, 18, pad, bottomPad),
          children: <Widget>[
            _Reveal(index: 0, child: _topBar(width)),
            const SizedBox(height: 20),
            _Reveal(
              index: 1,
              child: HeroSlide(
                reciters: todayReciters,
                onOpenReciters: widget.onOpenReciters,
              ),
            ),
            const SizedBox(height: 32),
            _Reveal(
              index: 2,
              child: AyahTodayCard(repository: widget.quranRepository),
            ),
            if (_ramadanActive) ...<Widget>[
              const SizedBox(height: 20),
              _Reveal(
                index: 3,
                child:
                    RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
              ),
            ],
            const SizedBox(height: 40),
            const _Reveal(index: 3, child: _SectionTitle('يومك في لمحة')),
            const SizedBox(height: 18),
            _Reveal(
              index: 4,
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: NextPrayerCard(
                            citiesRepository: widget.citiesRepository,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(child: WirdCard(onTap: widget.onOpenWird)),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        NextPrayerCard(
                          citiesRepository: widget.citiesRepository,
                        ),
                        const SizedBox(height: 20),
                        WirdCard(onTap: widget.onOpenWird),
                      ],
                    ),
            ),
            if (!_ramadanActive) ...<Widget>[
              const SizedBox(height: 20),
              RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
            ],
            const SizedBox(height: 28),
            _Reveal(
              index: 5,
              child: LastPositionCard(
                userRepository: widget.userRepository,
                quranRepository: widget.quranRepository,
              ),
            ),
            const SizedBox(height: 44),
            const _Reveal(index: 6, child: _SectionTitle('أنصت واختر قارئك')),
            const SizedBox(height: 18),
            _categoryChips(),
            const SizedBox(height: 8),
            _railHeader(),
            _reciterRail(width),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: ReciterPortraitNote(),
            ),
            if (widget.onOpenNamesDuas != null ||
                widget.onOpenCalendar != null ||
                widget.onOpenLectures != null) ...<Widget>[
              const SizedBox(height: 44),
              const _SectionTitle('أبواب أخرى'),
              const SizedBox(height: 18),
              _moreEntries(width),
            ],
          ],
        );
      },
    );
  }

  String _todayLine() {
    final DateTime now = DateTime.now();
    final HijriDate hijri = HijriDate.fromGregorian(now);
    // كل مجموعة أرقام معزولة الاتجاه فلا تنعكس داخل السطر.
    String num(Object value) => '\u2066${arabicIndicDigits(value)}\u2069';
    return '${weekdayNamesAr[now.weekday - 1]} ${num(now.day)} '
        '${gregorianMonthNamesAr[now.month - 1]} · '
        '${num(hijri.day)} ${hijri.monthNameAr} ${num(hijri.year)}هـ';
  }

  /// رأس خفيف بلا إطار ولا صندوق: الاسم بالرقعة والإعدادات
  /// في صف، والتاريخ سطراً هادئاً تحتهما.
  Widget _topBar(double width) {
    final double nameSize = width < 520 ? 25 : 38;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // التفاف لا صف قسري: عند خط نظام كبير يأخذ زر
        // الإعدادات عرضه الكامل في سطر تالٍ بدل سحق الاسم
        // إلى عرض صفري وفيض الزر عن حافة الشاشة، وعند
        // الخط العادي يبقيان في سطر واحد بطرفيه كما كانا.
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Padding(
              padding: AppFonts.ruqaaNamePadding(nameSize),
              child: Semantics(
                header: true,
                child: Text(
                  'هامش المصحف',
                  style: AppFonts.ruqaaNameStyle(fontSize: nameSize),
                  strutStyle: AppFonts.ruqaaNameStrut(nameSize),
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'فتح الإعدادات',
              child: Material(
                color: AppColors.paperWarm,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                  side: BorderSide(
                    color: AppColors.gold.withValues(alpha: 0.55),
                  ),
                ),
                child: InkWell(
                  onTap: widget.onOpenSettings,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 56,
                      minHeight: 56,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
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
                        if (width >= 360) const SizedBox(width: 7),
                        if (width >= 360)
                          Flexible(
                            child: ExcludeSemantics(
                              child: Text(
                                'الإعدادات',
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
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          _todayLine(),
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.7,
            fontWeight: FontWeight.w600,
            color: AppColors.ink.withValues(alpha: 0.72),
          ),
        ),
      ],
    );
  }

  /// أبواب أخرى: صفوف هادئة مكتوبة كاملة، لكل باب شرح سطر.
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
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.gold.withValues(alpha: 0.45)),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                children: <Widget>[
                  HamishIconView(
                    icon: icon,
                    size: 28,
                    color: AppColors.goldDark,
                  ),
                  const SizedBox(width: 14),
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
                              height: 1.55,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 13.5,
                              height: 1.6,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink.withValues(alpha: 0.72),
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
        spacing: 16,
        runSpacing: 16,
        children: <Widget>[
          for (final Widget item in entries)
            SizedBox(width: (width - 72 - 16) / 2, child: item),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int i = 0; i < entries.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 14),
          entries[i],
        ],
      ],
    );
  }

  Widget _categoryChips() {
    // Wrap ظاهر كاملاً بدل تمرير أفقي يقصّ شريحة عند الحافة.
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
          border: Border.all(
            color: AppColors.gold.withValues(alpha: 0.6),
          ),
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
            fontSize: 23,
            height: 1.55,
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
              // مرن يلتف عند خط كبير بدل فيض الزر عن الشاشة.
              const Flexible(
                child: Text(
                  'كل القراء',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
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
    final double itemWidth = (width * 0.30).clamp(104.0, 128.0);
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    // ارتفاع الاسم والرواية تحت الصورة يكبر مع خط النظام فلا يقصّان.
    final double textHeight = (17 * 1.4 * 2 + 14 * 1.6) * textScale;
    return AnimatedSwitcher(
      duration: HamishMotion.durationFor(
        context,
        const Duration(milliseconds: 520),
      ),
      switchInCurve: HamishMotion.curve,
      switchOutCurve: HamishMotion.curve,
      child: SizedBox(
        key: ValueKey<String>(_category),
        height: itemWidth + 24 + textHeight,
        child: ListView.separated(
          // سكة أفقية مستقلة تماماً عن تمرير الصفحة
          // العمودي: لا ترث متحكمه ولا موضعه أبداً.
          primary: false,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: reciters.length,
          separatorBuilder: (BuildContext context, int index) =>
              const SizedBox(width: 16),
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
                        Container(
                          width: itemWidth,
                          height: itemWidth,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.paperWarm,
                            border: Border.all(
                              color: AppColors.gold.withValues(alpha: 0.8),
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: ReciterPortrait(
                              seed: reciter.seed,
                              semanticLabel:
                                  'بورتريه مرسوم للشيخ ${reciter.name}',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          reciter.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 17,
                            height: 1.4,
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

/// عنوان قسم هادئ: كلمة كاملة بالأميري وخط ذهبي قصير تحتها،
/// بلا قرص أيقونة ولا شرح طويل يزاحم المحتوى.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 27,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 56,
          height: 3,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ],
    );
  }
}

/// دخول متدرج ناعم جداً لأقسام «اليوم»: تلاشٍ طويل وصعود
/// بالكاد يُرى بترتيب الأولوية، مرة واحدة، وبلا أي حركة مع
/// تقليل حركة النظام.
class _Reveal extends StatelessWidget {
  const _Reveal({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final double start = (index * 0.07).clamp(0.0, 0.45);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 950),
      curve: Interval(start, 1, curve: HamishMotion.enterCurve),
      builder: (BuildContext context, double t, Widget? child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
