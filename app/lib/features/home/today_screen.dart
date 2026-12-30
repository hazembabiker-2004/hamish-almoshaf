import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/calendar/hijri_date.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/hero_slide.dart';
import 'package:hamish_almushaf/features/home/today_cards.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';
import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';

/// صفحة «اليوم» المتألقة بهيكل النموذج المعتمد دون ازدحام: اسم التطبيق
/// بالرقعة والإعدادات فوق، هيدر Slide للشيوخ، آية اليوم، شرائح تصنيفات
/// وسكة قراء، الصلاة القادمة، الورد والحضور، وآخر موضع.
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
            _topBar(width),
            const SizedBox(height: 14),
            HeroSlide(
              reciters: todayReciters,
              onOpenReciters: widget.onOpenReciters,
            ),
            const SizedBox(height: 24),
            const AyahTodayCard(),
            if (_ramadanActive) ...<Widget>[
              const SizedBox(height: 16),
              RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
            ],
            const SizedBox(height: 24),
            _categoryChips(),
            const SizedBox(height: 18),
            _railHeader(),
            _reciterRail(width),
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 6),
              child: ReciterPortraitNote(),
            ),
            const SizedBox(height: 18),
            _sectionHeading(
                'أكمل يومك', 'صلاتك وموضعك ووردك من بياناتك المحفوظة'),
            const SizedBox(height: 12),
            if (wide)
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(child: NextPrayerCard()),
                  SizedBox(width: 16),
                  Expanded(child: LastPositionCard()),
                ],
              )
            else ...<Widget>[
              const NextPrayerCard(),
              const SizedBox(height: 14),
              const LastPositionCard(),
            ],
            const SizedBox(height: 14),
            WirdCard(onTap: widget.onOpenWird),
            if (!_ramadanActive) ...<Widget>[
              const SizedBox(height: 14),
              RamadanTodayCard(onActiveChanged: _onRamadanActiveChanged),
            ],
            if (widget.onOpenNamesDuas != null ||
                widget.onOpenCalendar != null ||
                widget.onOpenLectures != null) ...<Widget>[
              const SizedBox(height: 14),
              _moreEntries(),
            ],
          ],
        );
      },
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 25,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: AppColors.mosqueDark,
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

  Widget _settingsButton() {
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
            constraints: const BoxConstraints(
              minWidth: 56,
              minHeight: 56,
              maxWidth: 260,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
    final bool narrow = width < 400;
    final Widget nameAndDate = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // الاسم يلتف عند الضيق وخط نظام مكبّر بدل تصغيره قسراً.
        Padding(
          padding: AppFonts.ruqaaNamePadding(narrow ? 30 : 42),
          child: Semantics(
            header: true,
            child: Text(
              'هامش المصحف',
              style: AppFonts.ruqaaNameStyle(fontSize: narrow ? 30 : 42),
              strutStyle: AppFonts.ruqaaNameStrut(narrow ? 30 : 42),
            ),
          ),
        ),
        Text(
          _todayLine(),
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.6,
            color: AppColors.ink.withValues(alpha: 0.72),
          ),
        ),
      ],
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
    // عند ضيق الشاشة ينزل زر الإعدادات المكتوب تحت الاسم بعرض
    // كامل، فلا يزاحم الاسم ولا يضغطه في عمود ضيق يلتف حروفاً.
    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          nameAndDate,
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _settingsButton(),
          ),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        star,
        const SizedBox(width: 10),
        Expanded(child: nameAndDate),
        const SizedBox(width: 8),
        _settingsButton(),
      ],
    );
  }

  /// مدخلا الأسماء والأدعية والتقويم الهجري بأزرار مكتوبة 56.
  Widget _moreEntries() {
    Widget entry(String label, HamishIcon icon, VoidCallback onTap) {
      return Semantics(
        button: true,
        label: label,
        child: Material(
          color: AppColors.paperWarm,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: AppColors.gold, width: 1.5),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: <Widget>[
                  HamishIconView(icon: icon, size: 28, color: AppColors.mosque),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          height: 1.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.onOpenNamesDuas != null)
          entry(
            'أسماء الله الحسنى والأدعية والرقية',
            HamishIcon.lantern,
            widget.onOpenNamesDuas!,
          ),
        if (widget.onOpenNamesDuas != null &&
            (widget.onOpenCalendar != null || widget.onOpenLectures != null))
          const SizedBox(height: 12),
        if (widget.onOpenCalendar != null)
          entry(
            'التقويم الهجري والمناسبات',
            HamishIcon.star,
            widget.onOpenCalendar!,
          ),
        if (widget.onOpenCalendar != null && widget.onOpenLectures != null)
          const SizedBox(height: 12),
        if (widget.onOpenLectures != null)
          entry(
            'المحاضرات الدينية ودوائر المشايخ',
            HamishIcon.minaret,
            widget.onOpenLectures!,
          ),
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
      child: Material(
        color: selected ? AppColors.mosque : AppColors.paperWarm,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: AppColors.gold, width: 1.5),
        ),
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
    return SizedBox(
      height: photoHeight + 20 + textHeight,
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
            label: 'الشيخ ${reciter.name}، ${reciter.riwaya}، اضغط لفتح القراء',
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
                          border: Border.all(color: AppColors.gold, width: 2.5),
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
                              color: AppColors.goldDark.withValues(alpha: 0.65),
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
    );
  }
}
