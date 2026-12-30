/// أقسام الورد اليومي وخطة الختمة والحفظ داخل شاشة واحدة،
/// بالتصميم المعتمد أنصت/الهامش الحي وبلا أي كلمة عقاب.
library;

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/wird/wird_widgets.dart';

/// صيغة عدد الآيات عربياً: آية، آيتان، آيات.
String wirdAyahPhrase(int count) {
  return switch (count) {
    1 => 'آية واحدة',
    2 => 'آيتان',
    >= 3 && <= 10 => '${wirdArabicNumber(count)} آيات',
    _ => '${wirdArabicNumber(count)} آية',
  };
}

/// صيغة عدد الصفحات عربياً: صفحة، صفحتان، صفحات.
String wirdPagePhrase(int count) {
  return switch (count) {
    1 => 'صفحة واحدة',
    2 => 'صفحتان',
    >= 3 && <= 10 => '${wirdArabicNumber(count)} صفحات',
    _ => '${wirdArabicNumber(count)} صفحة',
  };
}

/// صيغة عدد الأيام عربياً: يوم، يومان، أيام.
String wirdDayPhrase(int count) {
  return switch (count) {
    1 => 'يوم واحد',
    2 => 'يومان',
    >= 3 && <= 10 => '${wirdArabicNumber(count)} أيام',
    _ => '${wirdArabicNumber(count)} يوماً',
  };
}

/// قسم الورد اليومي: هدف آيات أو صفحات، إنجاز اليوم، حضور ٢٨ يوماً.
class DailyWirdSection extends StatelessWidget {
  const DailyWirdSection({
    super.key,
    required this.state,
    required this.today,
    required this.positionLabel,
    required this.onUnitChanged,
    required this.onGoalChanged,
    required this.onRecord,
    required this.onOpenPosition,
  });

  final WirdState state;
  final DateTime today;

  /// وصف موضع الورد الحالي، باسم السورة إن توفر مستودع المصحف.
  final String positionLabel;
  final ValueChanged<WirdUnit> onUnitChanged;
  final ValueChanged<int> onGoalChanged;

  /// تسجيل مقدار موجب أو تراجع سالب بوحدة الهدف الحالية.
  final ValueChanged<int> onRecord;

  /// فتح المصحف عند موضع الورد، وفارغ إن لم يربطه الهيكل بعد.
  final VoidCallback? onOpenPosition;

  @override
  Widget build(BuildContext context) {
    final DailyWird daily = state.daily;
    final bool byAyahs = daily.unit == WirdUnit.ayahs;
    final int done = state.wirdDoneToday(today);
    final int goal = daily.goal;
    final bool reached = done >= goal;
    final List<int> presets =
        byAyahs ? const <int>[10, 20, 40, 100] : const <int>[1, 2, 4, 10];
    final int presence = state.presenceCount(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const WirdSectionTitle(
          icon: HamishIcon.bookmark,
          title: 'ورد اليوم',
        ),
        const SizedBox(height: 6),
        const WirdBodyText(
          'مقدار ثابت كل يوم، وفوات يوم لا يصفّر شيئاً.',
          muted: true,
        ),
        const SizedBox(height: 12),
        HamishEntrance(
          index: 0,
          child: WirdDawamHero(
            presence: state.presenceLast28(today),
            today: today,
            done: done,
            goal: goal,
            unitLabel: byAyahs ? 'آية' : 'صفحة',
          ),
        ),
        const SizedBox(height: 14),
        WirdMarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const WirdBodyText('١ · اختر وحدة وردك', muted: true),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  WirdChoiceChip(
                    label: 'بالآيات',
                    selected: byAyahs,
                    onTap: () => onUnitChanged(WirdUnit.ayahs),
                  ),
                  WirdChoiceChip(
                    label: 'بالصفحات',
                    selected: !byAyahs,
                    onTap: () => onUnitChanged(WirdUnit.pages),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const WirdBodyText('٢ · اختر مقدارك كل يوم', muted: true),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final int preset in presets)
                    WirdChoiceChip(
                      label: byAyahs
                          ? wirdAyahPhrase(preset)
                          : wirdPagePhrase(preset),
                      selected: goal == preset,
                      onTap: () => onGoalChanged(preset),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              WirdStepper(
                label: byAyahs ? 'هدف الآيات اليومي' : 'هدف الصفحات اليومي',
                value: goal,
                min: 1,
                max: byAyahs ? kTotalAyahs : kTotalPages,
                step: byAyahs ? 5 : 1,
                onChanged: onGoalChanged,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        WirdMarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 16,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  WirdProgressRing(
                    fraction: goal == 0 ? 0 : done / goal,
                    centerLabel:
                        '${wirdArabicNumber(goal == 0 ? 0 : (done / goal * 100).round().clamp(0, 100))}٪',
                    semanticLabel: 'أنجزت من ورد اليوم '
                        '${wirdArabicNumber(goal == 0 ? 0 : (done / goal * 100).round().clamp(0, 100))} بالمئة',
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: <Widget>[
                      WirdStatTile(
                        label: 'إنجاز اليوم',
                        value: byAyahs
                            ? wirdAyahPhrase(done)
                            : wirdPagePhrase(done),
                      ),
                      WirdStatTile(
                        label: 'هدفك',
                        value: byAyahs
                            ? wirdAyahPhrase(goal)
                            : wirdPagePhrase(goal),
                      ),
                      WirdStatTile(
                        label: 'بقي عليك',
                        value: byAyahs
                            ? wirdAyahPhrase((goal - done).clamp(0, goal))
                            : wirdPagePhrase((goal - done).clamp(0, goal)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              WirdBodyText('موضعك الآن: $positionLabel'),
              const SizedBox(height: 4),
              Text(
                reached
                    ? 'أتممت ورد اليوم، بارك الله لك. '
                        'أنجزت ${byAyahs ? wirdAyahPhrase(done) : wirdPagePhrase(done)} '
                        'من هدف ${byAyahs ? wirdAyahPhrase(goal) : wirdPagePhrase(goal)}.'
                    : 'أنجزت اليوم '
                        '${byAyahs ? wirdAyahPhrase(done) : wirdPagePhrase(done)} '
                        'من ${byAyahs ? wirdAyahPhrase(goal) : wirdPagePhrase(goal)}.',
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 17,
                  height: 1.75,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              const SizedBox(height: 10),
              WirdProgressBar(
                fraction: goal == 0 ? 0 : done / goal,
                semanticLabel: 'تقدم ورد اليوم ${wirdArabicNumber(done)} من '
                    '${wirdArabicNumber(goal)}',
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  WirdActionButton(
                    label: byAyahs ? 'قرأت آية' : 'قرأت صفحة',
                    onTap: () => onRecord(1),
                  ),
                  if (byAyahs)
                    WirdActionButton(
                      label: 'قرأت ٥ آيات',
                      onTap: () => onRecord(5),
                    ),
                  if (!reached)
                    WirdActionButton(
                      label: 'أتممت ورد اليوم',
                      primary: true,
                      icon: HamishIcon.check,
                      onTap: () => onRecord(goal - done),
                    ),
                  if (done > 0)
                    WirdActionButton(
                      label: 'تراجع',
                      onTap: () => onRecord(-1),
                    ),
                  if (onOpenPosition != null)
                    WirdActionButton(
                      label: 'اقرأ من موضعك',
                      icon: HamishIcon.mushaf,
                      onTap: onOpenPosition,
                    ),
                ],
              ),
              if (daily.completions > 0) ...<Widget>[
                const SizedBox(height: 10),
                WirdBodyText(
                  'أتممت المصحف بالورد '
                  '${wirdArabicNumber(daily.completions)} '
                  '${daily.completions == 1 ? 'مرة' : 'مرات'}، '
                  'وتقبل الله.',
                  muted: true,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        WirdMarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const WirdSectionTitle(
                icon: HamishIcon.star,
                title: 'حضورك آخر ٢٨ يوماً',
              ),
              const SizedBox(height: 8),
              WirdBodyText(
                'حضرت ${wirdArabicNumber(presence)} من '
                '${wirdArabicNumber(kPresenceWindowDays)} يوماً — '
                'حضورك الماضي محفوظ، وفوات يوم لا يصفّر شيئاً.',
              ),
              const SizedBox(height: 12),
              WirdPresenceGrid(presence: state.presenceLast28(today)),
            ],
          ),
        ),
      ],
    );
  }
}

/// قسم خطة الختمة: أيامها ومقدار اليوم وموضعها وتمامها المتوقع.
class KhatmaSection extends StatelessWidget {
  const KhatmaSection({
    super.key,
    required this.state,
    required this.today,
    required this.positionLabel,
    required this.onDaysChanged,
    required this.onStart,
    required this.onRecord,
    required this.onOpenPosition,
  });

  final WirdState state;
  final DateTime today;
  final String positionLabel;
  final ValueChanged<int> onDaysChanged;

  /// بدء خطة جديدة من أول المصحف اليوم، أو إعادة بدئها.
  final VoidCallback onStart;

  /// تسجيل آيات ختمة اليوم أو تراجعها.
  final ValueChanged<int> onRecord;
  final VoidCallback? onOpenPosition;

  @override
  Widget build(BuildContext context) {
    final KhatmaPlan plan = state.khatma;
    final int amount = plan.dailyAyahs(today);
    final int doneToday = state.recordFor(today).khatmaAyahs;
    final DateTime finish = plan.expectedFinish(today);
    final String finishLabel =
        '${wirdArabicNumber(finish.day)}/${wirdArabicNumber(finish.month)}/'
        '${wirdArabicNumber(finish.year)}';
    final int percent = (plan.progress * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const WirdSectionTitle(
          icon: HamishIcon.lantern,
          title: 'خطة الختمة',
        ),
        const SizedBox(height: 6),
        const WirdBodyText(
          'اختر أيام ختمتك فيحسب لك مقدار كل يوم، '
          'وإن فات يوم أعيد الحساب بهدوء على الأيام الباقية.',
          muted: true,
        ),
        const SizedBox(height: 14),
        WirdMarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final int preset in const <int>[7, 15, 30, 60, 90])
                    WirdChoiceChip(
                      label: wirdDayPhrase(preset),
                      selected: plan.totalDays == preset,
                      onTap: () => onDaysChanged(preset),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              WirdStepper(
                label: 'أيام الختمة',
                value: plan.totalDays,
                min: 1,
                max: 3650,
                onChanged: onDaysChanged,
              ),
              const SizedBox(height: 10),
              WirdBodyText(
                'مقدار اليوم ${wirdAyahPhrase(amount)}، '
                'نحو ${wirdPagePhrase(plan.dailyPages)} في اليوم.',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  WirdStatTile(
                    label: 'مقدار كل يوم',
                    value: wirdAyahPhrase(amount),
                  ),
                  WirdStatTile(
                    label: 'نحو',
                    value: '${wirdPagePhrase(plan.dailyPages)} يومياً',
                  ),
                  WirdStatTile(
                    label: 'أيام الختمة',
                    value: wirdDayPhrase(plan.totalDays),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  WirdActionButton(
                    label: plan.started
                        ? 'ابدأ ختمة جديدة من الأول'
                        : 'ابدأ الختمة اليوم',
                    primary: !plan.started,
                    icon: HamishIcon.star,
                    onTap: plan.started
                        ? () async {
                            final bool confirmed = await _confirmWirdAction(
                              context,
                              title: 'ختمة جديدة من الأول؟',
                              body: 'ختمتك الجارية قطعت '
                                  '${wirdArabicNumber(percent)}٪ من المصحف. '
                                  'بدء ختمة جديدة يعيد الموضع إلى الأول، '
                                  'وختماتك التامة المحفوظة تبقى كما هي.',
                              confirmLabel: 'ابدأ من الأول',
                            );
                            if (confirmed) {
                              onStart();
                            }
                          }
                        : onStart,
                  ),
                ],
              ),
              if (plan.completedKhatmas > 0) ...<Widget>[
                const SizedBox(height: 10),
                WirdBodyText(
                  'ختمات أتممتها هنا: '
                  '${wirdArabicNumber(plan.completedKhatmas)}، '
                  'تقبل الله وبارك.',
                  muted: true,
                ),
              ],
            ],
          ),
        ),
        if (plan.started) ...<Widget>[
          const SizedBox(height: 14),
          WirdMarginCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                WirdBodyText('موضع ختمتك الآن: $positionLabel'),
                const SizedBox(height: 4),
                Text(
                  'قطعت ${wirdArabicNumber(percent)}٪ من المصحف، '
                  'وبقيت ${wirdAyahPhrase(plan.remainingAyahs)} '
                  'في ${wirdDayPhrase(plan.daysLeft(today))}.',
                  style: TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 17,
                    height: 1.75,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
                const SizedBox(height: 10),
                WirdProgressBar(
                  fraction: plan.progress,
                  semanticLabel:
                      'تقدم الختمة ${wirdArabicNumber(percent)} بالمئة',
                ),
                const SizedBox(height: 10),
                WirdBodyText(
                  'أنجزت اليوم ${wirdAyahPhrase(doneToday)} '
                  'من مقدار ${wirdAyahPhrase(amount)}، '
                  'والتمام المتوقع $finishLabel إن سرت بمقدار اليوم.',
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    WirdActionButton(
                      label: 'قرأت ١٠ آيات',
                      onTap: () => onRecord(10),
                    ),
                    WirdActionButton(
                      label: 'قرأت ٥٠ آية',
                      onTap: () => onRecord(50),
                    ),
                    if (doneToday < amount)
                      WirdActionButton(
                        label: 'أتممت مقدار اليوم',
                        primary: true,
                        icon: HamishIcon.check,
                        onTap: () => onRecord(amount - doneToday),
                      ),
                    if (doneToday > 0)
                      WirdActionButton(
                        label: 'تراجع',
                        onTap: () => onRecord(-10),
                      ),
                    if (onOpenPosition != null)
                      WirdActionButton(
                        label: 'اقرأ من موضع الختمة',
                        icon: HamishIcon.mushaf,
                        onTap: onOpenPosition,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// قسم الحفظ: مقاطع مستهدفة بتكرار ومراجعة ودرجة إتقان.
class HifzSection extends StatefulWidget {
  const HifzSection({
    super.key,
    required this.state,
    required this.today,
    required this.surahNameOf,
    required this.surahAyahCountOf,
    required this.onAdd,
    required this.onRepeat,
    required this.onReview,
    required this.onMastery,
    required this.onDelete,
  });

  final WirdState state;
  final DateTime today;

  /// اسم سورة برقمها إن توفر مستودع المصحف، وإلا وصف رقمي.
  final String Function(int surahId) surahNameOf;

  /// عدد آيات سورة للتحقق من المقطع، وفارغ إن لم يتوفر المستودع.
  final int? Function(int surahId) surahAyahCountOf;

  final void Function(int surahId, int fromAyah, int ayahCount) onAdd;
  final void Function(HifzItem item, int delta) onRepeat;
  final ValueChanged<HifzItem> onReview;
  final void Function(HifzItem item, HifzMastery mastery) onMastery;
  final ValueChanged<HifzItem> onDelete;

  @override
  State<HifzSection> createState() => _HifzSectionState();
}

class _HifzSectionState extends State<HifzSection> {
  int _surahId = 112;
  int _fromAyah = 1;
  int _ayahCount = 4;

  @override
  Widget build(BuildContext context) {
    final List<HifzItem> items = widget.state.hifz;
    final int mastered = items
        .where((HifzItem item) => item.mastery == HifzMastery.mastered)
        .length;
    final int due =
        items.where((HifzItem item) => item.reviewDue(widget.today)).length;
    final int? surahAyahs = widget.surahAyahCountOf(_surahId);
    final bool rangeValid = surahAyahs == null ||
        (_fromAyah <= surahAyahs && _fromAyah + _ayahCount - 1 <= surahAyahs);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const WirdSectionTitle(
          icon: HamishIcon.mushaf,
          title: 'الحفظ والمراجعة',
        ),
        const SizedBox(height: 6),
        WirdBodyText(
          items.isEmpty
              ? 'اختر مقطعاً صغيراً وكرّره حتى يثبت، '
                  'ثم راجعه على مهل حتى الإتقان.'
              : 'مقاطعك ${wirdArabicNumber(items.length)}، '
                  'المتقن منها ${wirdArabicNumber(mastered)}، '
                  'والمستحق مراجعة لطيفة اليوم ${wirdArabicNumber(due)}.',
          muted: true,
        ),
        const SizedBox(height: 14),
        WirdMarginCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              WirdBodyText('مقطع جديد: ${widget.surahNameOf(_surahId)}'),
              const SizedBox(height: 10),
              WirdActionButton(
                label: 'اختر السورة بالاسم أو الرقم',
                icon: HamishIcon.search,
                onTap: () async {
                  final int? picked = await showModalBottomSheet<int>(
                    context: context,
                    isScrollControlled: true,
                    builder: (BuildContext sheetContext) => _SurahPickerSheet(
                      selectedId: _surahId,
                      surahNameOf: widget.surahNameOf,
                    ),
                  );
                  if (picked != null && mounted) {
                    setState(() {
                      _surahId = picked;
                      _fromAyah = 1;
                    });
                  }
                },
              ),
              const SizedBox(height: 10),
              WirdStepper(
                label: 'رقم السورة',
                value: _surahId,
                min: 1,
                max: 114,
                onChanged: (int value) => setState(() {
                  _surahId = value;
                  _fromAyah = 1;
                }),
              ),
              const SizedBox(height: 10),
              WirdStepper(
                label: 'من الآية',
                value: _fromAyah,
                min: 1,
                max: surahAyahs ?? 286,
                onChanged: (int value) => setState(() => _fromAyah = value),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final int preset in const <int>[3, 5, 10, 20])
                    WirdChoiceChip(
                      label: wirdAyahPhrase(preset),
                      selected: _ayahCount == preset,
                      onTap: () => setState(() => _ayahCount = preset),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              WirdStepper(
                label: 'عدد آيات المقطع',
                value: _ayahCount,
                min: 1,
                max: 286,
                onChanged: (int value) => setState(() => _ayahCount = value),
              ),
              if (!rangeValid) ...<Widget>[
                const SizedBox(height: 8),
                const WirdBodyText(
                  'هذا المقطع يتجاوز آيات السورة، قلّل العدد أو ابدأ أبكر.',
                  muted: true,
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  WirdActionButton(
                    label: 'أضف إلى الحفظ',
                    primary: true,
                    icon: HamishIcon.bookmark,
                    onTap: rangeValid
                        ? () => widget.onAdd(_surahId, _fromAyah, _ayahCount)
                        : null,
                  ),
                ],
              ),
            ],
          ),
        ),
        for (final HifzItem item in items) ...<Widget>[
          const SizedBox(height: 14),
          _HifzItemCard(
            item: item,
            today: widget.today,
            surahName: widget.surahNameOf(item.surahId),
            onRepeat: (int delta) => widget.onRepeat(item, delta),
            onReview: () => widget.onReview(item),
            onMastery: (HifzMastery mastery) => widget.onMastery(item, mastery),
            onDelete: () => widget.onDelete(item),
          ),
        ],
      ],
    );
  }
}

class _HifzItemCard extends StatelessWidget {
  const _HifzItemCard({
    required this.item,
    required this.today,
    required this.surahName,
    required this.onRepeat,
    required this.onReview,
    required this.onMastery,
    required this.onDelete,
  });

  final HifzItem item;
  final DateTime today;
  final String surahName;
  final ValueChanged<int> onRepeat;
  final VoidCallback onReview;
  final ValueChanged<HifzMastery> onMastery;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final int repetitions = item.repetitionsOn(today);
    final bool due = item.reviewDue(today);
    return WirdMarginCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.star,
                size: 22,
                color: AppColors.goldDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$surahName — الآيات ${wirdArabicNumber(item.fromAyah)} '
                  'إلى ${wirdArabicNumber(item.toAyah)}',
                  style: TextStyle(
                    fontFamily: AppFonts.amiri,
                    fontSize: 21,
                    height: 1.55,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          WirdBodyText(
            'كرّرت اليوم ${wirdArabicNumber(repetitions)} '
            '${repetitions == 1 ? 'مرة' : 'مرات'}، '
            'وراجعت المقطع ${wirdArabicNumber(item.reviewCount)} '
            '${item.reviewCount == 1 ? 'مرة' : 'مرات'}'
            '${due ? '، وحان وقت مراجعة لطيفة.' : '، ومراجعته المقبلة على مهل.'}',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HifzMastery mastery in HifzMastery.values)
                WirdChoiceChip(
                  label: mastery.label,
                  selected: item.mastery == mastery,
                  onTap: () => onMastery(mastery),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              WirdActionButton(
                label: 'كرّرت مرة',
                primary: true,
                icon: HamishIcon.check,
                onTap: () => onRepeat(1),
              ),
              if (repetitions > 0)
                WirdActionButton(
                  label: 'تراجع تكرار',
                  onTap: () => onRepeat(-1),
                ),
              WirdActionButton(
                label: 'راجعت اليوم',
                icon: HamishIcon.bookmark,
                onTap: onReview,
              ),
              WirdActionButton(
                label: 'احذف المقطع',
                onTap: () async {
                  final bool confirmed = await _confirmWirdAction(
                    context,
                    title: 'حذف هذا المقطع؟',
                    body: 'سيحذف مقطع $surahName من الحفظ مع تكراره '
                        'ومراجعاته، ولا يرجع بعد الحذف.',
                    confirmLabel: 'احذف المقطع',
                  );
                  if (confirmed) {
                    onDelete();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// تأكيد مكتوب قبل فعل لا تراجع سهلاً عنه، وأزراره ٥٦ فأكثر.
Future<bool> _confirmWirdAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: Semantics(header: true, child: Text(title)),
        content: Text(body),
        actions: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
            child: TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
            child: FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(confirmLabel),
            ),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}

/// منتقي سورة الحفظ بالبحث بالاسم أو الرقم، فلا عدّاد واحداً واحداً
/// حتى ١١٤ وحده (ع-4). الأسماء من [surahNameOf] كما يعرفها الورد.
class _SurahPickerSheet extends StatefulWidget {
  const _SurahPickerSheet({
    required this.selectedId,
    required this.surahNameOf,
  });

  final int selectedId;
  final String Function(int surahId) surahNameOf;

  @override
  State<_SurahPickerSheet> createState() => _SurahPickerSheetState();
}

class _SurahPickerSheetState extends State<_SurahPickerSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<int> get _visible {
    final String query = _query.trim();
    if (query.isEmpty) {
      return List<int>.generate(114, (int index) => index + 1);
    }
    final int? number = int.tryParse(query);
    return <int>[
      for (int id = 1; id <= 114; id++)
        if (widget.surahNameOf(id).contains(query) || id == number) id,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final List<int> visible = _visible;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  'اختر سورة الحفظ',
                  style: TextStyle(
                    fontFamily: AppFonts.amiri,
                    fontSize: 26,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _controller,
                onChanged: (String value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  labelText: 'بحث في السور بالاسم أو الرقم',
                  hintText: 'مثال: الإخلاص أو 112',
                ),
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: _query.trim().isEmpty
                      ? null
                      : () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                  child: const Text('امسح بحث السور'),
                ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  'السور المعروضة الآن ${wirdArabicNumber(visible.length)} سورة.',
                  style: TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: visible.isEmpty
                    ? const WirdBodyText(
                        'لا سورة بهذا الاسم أو الرقم، جرّب كلمة أخرى.',
                        muted: true,
                      )
                    : ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (BuildContext context, int index) {
                          final int id = visible[index];
                          final bool selected = id == widget.selectedId;
                          final String name = widget.surahNameOf(id);
                          return Semantics(
                            button: true,
                            selected: selected,
                            label: '$name، رقمها ${wirdArabicNumber(id)}'
                                '${selected ? '، مختارة الآن' : ''}',
                            onTap: () => Navigator.of(context).pop(id),
                            child: ExcludeSemantics(
                              child: InkWell(
                                onTap: () => Navigator.of(context).pop(id),
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 56,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.paperWarm
                                        : AppColors.paper,
                                    border: Border(
                                      bottom: BorderSide(
                                        color: AppColors.gold,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          '$name — ${wirdArabicNumber(id)}',
                                          style: TextStyle(
                                            fontFamily: AppFonts.plexArabic,
                                            fontSize: 17,
                                            height: 1.6,
                                            fontWeight: selected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                      ),
                                      if (selected)
                                        HamishIconView(
                                          icon: HamishIcon.check,
                                          size: 24,
                                          color: AppColors.mosque,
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
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('إغلاق دون اختيار'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
