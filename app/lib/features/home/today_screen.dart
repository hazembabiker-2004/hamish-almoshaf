import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';
import 'package:hamish_almushaf/features/home/hero_slide.dart';
import 'package:hamish_almushaf/features/home/today_cards.dart';
import 'package:hamish_almushaf/features/home/today_data.dart';

/// صفحة «اليوم» المتألقة بهيكل النموذج المعتمد دون ازدحام: اسم التطبيق
/// بالرقعة والإعدادات فوق، هيدر Slide للشيوخ، آية اليوم، شرائح تصنيفات
/// وسكة قراء، الصلاة القادمة، الورد والحضور، وآخر موضع.
///
/// كل البيانات نموذج موسوم. تتجاوب من 280 إلى 1440 بلا تمرير أفقي
/// للصفحة وبلا قص، وأهداف اللمس لا تقل عن 48.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.onOpenReciters,
    required this.onOpenSettings,
    this.onOpenWird,
  });

  final VoidCallback onOpenReciters;
  final VoidCallback onOpenSettings;

  /// فتح شاشة الورد والختمة والحفظ من بطاقة ورد اليوم؛ يمرره
  /// الهيكل، وبلا تمرير تبقى البطاقة عرضاً فقط.
  final VoidCallback? onOpenWird;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  String _category = 'all';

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
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: _modelTag(),
              ),
            ),
            const SizedBox(height: 14),
            HeroSlide(
              reciters: todayReciters,
              onOpenReciters: widget.onOpenReciters,
            ),
            const SizedBox(height: 18),
            const AyahTodayCard(),
            const SizedBox(height: 18),
            _categoryChips(),
            const SizedBox(height: 6),
            _railHeader(),
            _reciterRail(width),
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 6),
              child: ReciterPortraitNote(),
            ),
            const SizedBox(height: 10),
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
          ],
        );
      },
    );
  }

  Widget _topBar(double width) {
    final bool narrow = width < 400;
    return Row(
      children: <Widget>[
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.gold, width: 1.8),
          ),
          alignment: Alignment.center,
          child: const HamishIconView(
            icon: HamishIcon.star,
            size: 28,
            color: AppColors.mosque,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // FittedBox يصغّر الاسم كاملاً عند الضيق أو خط نظام
              // مكبّر، بدل حذفه بنقاط كما كان يحدث عند 280 و200%.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: AppFonts.ruqaaNamePadding(narrow ? 34 : 42),
                  child: Text(
                    'هامش المصحف',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: AppFonts.ruqaaNameStyle(
                      fontSize: narrow ? 34 : 42,
                    ),
                    strutStyle: AppFonts.ruqaaNameStrut(narrow ? 34 : 42),
                  ),
                ),
              ),
              Text(
                'الاثنين ٢٨ ديسمبر · ٨ رجب ١٤٤٨هـ — الخرطوم',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13.5,
                  height: 1.6,
                  color: AppColors.ink.withValues(alpha: 0.66),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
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
                constraints: const BoxConstraints(minWidth: 52, minHeight: 56),
                padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const HamishIconView(
                      icon: HamishIcon.settings,
                      size: 24,
                      color: AppColors.mosqueDark,
                    ),
                    if (!narrow) ...<Widget>[
                      const SizedBox(width: 7),
                      const Text(
                        'الإعدادات',
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _modelTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.goldDark,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'نموذج تصميم للتجربة — بيانات مثال',
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 13,
          height: 1.7,
          fontWeight: FontWeight.w700,
          color: Color(0xFFFFF8E6),
        ),
      ),
    );
  }

  Widget _categoryChips() {
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    return SizedBox(
      height: textScale > 1 ? 30 * textScale + 18 : 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: todayCategories.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final TodayCategory category = todayCategories[index];
          final bool selected = category.key == _category;
          return Semantics(
            button: true,
            selected: selected,
            label: 'تصنيف ${category.label}',
            child: Material(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: const BorderSide(color: AppColors.gold, width: 1.5),
              ),
              child: InkWell(
                onTap: () => setState(() => _category = category.key),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  child: Text(
                    category.label,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? const Color(0xFFFFF8E6)
                          : AppColors.mosqueDark,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _railHeader() {
    return Row(
      children: <Widget>[
        const Expanded(
          child: const Text(
            'قراء ينتظرونك',
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 25,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
        ),
        TextButton(
          onPressed: widget.onOpenReciters,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            foregroundColor: AppColors.mosque,
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'كل القراء',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: 4),
              const HamishIconView(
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
    final double photoHeight = itemWidth * 158 / 138;
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    // ارتفاع النصين تحت الصورة يكبر مع تكبير خط النظام حتى لا يُقصّا.
    final double textHeight = (17.5 * 1.35 * 2 + 12.5 * 1.6) * textScale;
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
            child: InkWell(
              onTap: widget.onOpenReciters,
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                width: itemWidth,
                child: Column(
                  children: <Widget>[
                    Container(
                      width: itemWidth,
                      height: photoHeight,
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.gold, width: 2.5),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(72),
                          bottom: Radius.circular(20),
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.ink.withValues(alpha: 0.16),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(70),
                          bottom: Radius.circular(18),
                        ),
                        child: ReciterPortrait(
                          seed: reciter.seed,
                          semanticLabel: 'بورتريه مرسوم للشيخ ${reciter.name}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      reciter.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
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
                        fontSize: 12.5,
                        height: 1.6,
                        color: AppColors.ink.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
