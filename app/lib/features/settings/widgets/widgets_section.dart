import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// قسم الـWidgets: ست قصاصات هامش كما في النموذج المعتمد بمرجع
/// داوِم للودجت، وقوة محتوى مرجع أنصت (مواقيت بعدّ تنازلي وآية
/// اليوم وسور في متناول لمسة) بهوية هامش المصحف الأصلية.
///
/// كل ودجت بمقاساته الثلاثة ٢×٢ و٤×٢ و٤×٤ ومحتواه المكتوب لكل
/// مقاس ومعاينة حية للمقاس المختار وبابه الذي يفتحه عند لمسه على
/// الشاشة الرئيسية. خطوة الإضافة صادقة بحدود أندرويد: لا وعد
/// بعدّ ثوانٍ حيّ ولا بشاشة قفل، والإضافة الفعلية من مشغّل الهاتف.
class WidgetsSection extends StatelessWidget {
  const WidgetsSection({super.key});

  static const List<_HamishWidget> _widgets = [
    _HamishWidget(
      icon: HamishIcon.minaret,
      name: 'مواقيت الصلاة',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'الصلاة القادمة ووقتها والمتبقي عليها بخط كبير',
      medium: 'الصلاة القادمة ومدينتك ووقت الصلاة التي بعدها',
      large: 'الصلوات الخمس بأوقاتها والصلاة القادمة مميزة بالكتابة',
      previewSmall: ['الصلاة القادمة', 'وقتها · المتبقي عليها'],
      previewMedium: ['الصلاة القادمة ووقتها', 'مدينتك · الصلاة التي بعدها'],
      previewLarge: [
        'الفجر · الشروق · الظهر',
        'العصر · المغرب · العشاء',
        'الصلاة القادمة مميزة ومكتوبة',
      ],
    ),
    _HamishWidget(
      icon: HamishIcon.mushaf,
      name: 'ورد وحضور',
      door: 'يفتح باب المصحف عند آخر موضع',
      small: 'حضورك هذا الشهر وزر إتمام ورد اليوم',
      medium: 'حضورك وموضع ورد اليوم من السورة والآية',
      large: 'حضورك وورد اليوم كاملاً وآخر موضع وقفت عنده',
      previewSmall: ['حضورك هذا الشهر', 'أتممت ورد اليوم؟'],
      previewMedium: ['حضورك لا يصفّره فوات يوم', 'ورد اليوم: السورة والآيات'],
      previewLarge: [
        'حضورك هذا الشهر',
        'ورد اليوم من الآية إلى الآية',
        'آخر موضع وقفت عنده',
      ],
    ),
    _HamishWidget(
      icon: HamishIcon.tasbih,
      name: 'ذكر اليوم',
      door: 'يفتح باب الأذكار وسبحته',
      small: 'ذكر اليوم وعدّك الحالي بخط كبير',
      medium: 'ذكر اليوم وعدّك وهدفك المكتوب',
      large: 'ذكر اليوم وعدّك وهدفه وذكر الصباح أو المساء بحسب وقتك',
      previewSmall: ['ذكر اليوم', 'عدّك الحالي'],
      previewMedium: ['ذكر اليوم مكتوباً كاملاً', 'عدّك من هدفك'],
      previewLarge: [
        'ذكر اليوم مكتوباً كاملاً',
        'عدّك من هدفك',
        'أذكار وقتك: صباحاً أو مساءً',
      ],
    ),
    _HamishWidget(
      icon: HamishIcon.reciter,
      name: 'تلاوة سريعة',
      door: 'يفتح باب القراء والتلاوة',
      small: 'سورة وقارئ وزر تشغيل في لمسة',
      medium: 'سورة وقارئك ومتابعة كلمة كلمة عند التشغيل',
      large: 'سورك المفضلة وقارئك وآخر تلاوة وقفت عندها',
      previewSmall: ['سورة تختارها', 'قارئك · تشغيل'],
      previewMedium: ['سورة وقارئك المفضل', 'متابعة كلمة كلمة'],
      previewLarge: [
        'سورك المفضلة في لمسة',
        'قارئك المفضل',
        'أكمل آخر تلاوة من حيث وقفت',
      ],
    ),
    _HamishWidget(
      icon: HamishIcon.star,
      name: 'آية اليوم',
      door: 'يفتح موضع الآية في المصحف بتفسيرها',
      small: 'آية اليوم بخط أميري مقروء وموضعها',
      medium: 'آية اليوم كاملة وموضعها من السورة والآية',
      large: 'آية اليوم وموضعها وشرحها المختصر تحتها',
      previewSmall: ['آية اليوم بأميري', 'السورة · الآية'],
      previewMedium: ['آية اليوم كاملة بأميري', 'موضعها: السورة والآية'],
      previewLarge: [
        'آية اليوم كاملة بأميري',
        'موضعها: السورة والآية',
        'شرح مختصر تحتها',
      ],
    ),
    _HamishWidget(
      icon: HamishIcon.kaaba,
      name: 'قبلة وموعد',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'درجة القبلة من الشمال لمدينتك',
      medium: 'درجة القبلة ومدينتك وموعد الجمعة القادمة',
      large: 'درجة القبلة ومسافتك إلى مكة وموعد الجمعة والتاريخ الهجري',
      previewSmall: ['القبلة: درجتها من الشمال', 'مدينتك'],
      previewMedium: ['القبلة: درجتها من الشمال', 'الجمعة القادمة وتاريخها'],
      previewLarge: [
        'القبلة: درجتها من الشمال',
        'مسافتك إلى مكة',
        'الجمعة القادمة والتاريخ الهجري',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(
          title: 'الـWidgets على شاشتك الرئيسية',
          subtitle: 'ست قصاصات هامش بنفس ورق التطبيق وحبره، كل واحدة '
              'بمقاساتها الثلاثة، ولمسها على شاشتك يفتح بابها.',
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 560
                    ? 2
                    : 1;
            const gap = 14.0;
            final cardWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final widget in _widgets)
                  SizedBox(
                    width: cardWidth,
                    child: _WidgetCard(widget: widget),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        const _AndroidHonestyNote(),
      ],
    );
  }
}

class _HamishWidget {
  const _HamishWidget({
    required this.icon,
    required this.name,
    required this.door,
    required this.small,
    required this.medium,
    required this.large,
    required this.previewSmall,
    required this.previewMedium,
    required this.previewLarge,
  });

  final HamishIcon icon;
  final String name;

  /// الباب الذي يفتحه لمس الودجت على الشاشة الرئيسية، مكتوباً.
  final String door;
  final String small;
  final String medium;
  final String large;
  final List<String> previewSmall;
  final List<String> previewMedium;
  final List<String> previewLarge;

  String contentFor(int sizeIndex) => switch (sizeIndex) {
        0 => small,
        1 => medium,
        _ => large,
      };

  List<String> previewFor(int sizeIndex) => switch (sizeIndex) {
        0 => previewSmall,
        1 => previewMedium,
        _ => previewLarge,
      };
}

const List<String> _sizeLabels = ['٢×٢', '٤×٢', '٤×٤'];

class _WidgetCard extends StatefulWidget {
  const _WidgetCard({required this.widget});

  final _HamishWidget widget;

  @override
  State<_WidgetCard> createState() => _WidgetCardState();
}

class _WidgetCardState extends State<_WidgetCard> {
  int _sizeIndex = 1;

  void _openAddSteps() {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.paper,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _AddStepsSheet(widget: widget.widget),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.widget;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HamishIconView(
                icon: w.icon,
                size: 32,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  w.name,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SampleTag(label: 'معاينة'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            w.door,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 12),
          _WidgetPreview(widget: w, sizeIndex: _sizeIndex),
          const SizedBox(height: 12),
          Row(
            children: [
              for (int i = 0; i < _sizeLabels.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _SizeChip(
                    label: _sizeLabels[i],
                    widgetName: w.name,
                    selected: _sizeIndex == i,
                    onTap: () => setState(() => _sizeIndex = i),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              'في هذا المقاس: ${w.contentFor(_sizeIndex)}.',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.6,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: _openAddSteps,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('كيف أضيفه إلى شاشتي؟'),
            ),
          ),
        ],
      ),
    );
  }
}

/// معاينة قصاصة الهامش كما تظهر على الشاشة الرئيسية بالمقاس
/// المختار: ورق وحبر ونجمة، ومحتوى يكبر مع المقاس لا يصغر خطه.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({required this.widget, required this.sizeIndex});

  final _HamishWidget widget;
  final int sizeIndex;

  @override
  Widget build(BuildContext context) {
    final lines = widget.previewFor(sizeIndex);
    return Semantics(
      label: 'معاينة ودجت ${widget.name} بمقاس ${_sizeLabels[sizeIndex]}: '
          '${lines.join('، ')}',
      child: Container(
        constraints: BoxConstraints(
          minHeight: switch (sizeIndex) { 0 => 104, 1 => 104, _ => 148 },
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.paper,
          border: Border.all(color: AppColors.mosque, width: 1.4),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                HamishIconView(
                  icon: widget.icon,
                  size: 26,
                  color: AppColors.mosque,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ),
                const Flexible(
                  child: Text(
                    'هامش المصحف',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'ArefRuqaa',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  line,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: sizeIndex == 0 ? 17 : 15,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SizeChip extends StatelessWidget {
  const _SizeChip({
    required this.label,
    required this.widgetName,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String widgetName;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'مقاس $label لودجت $widgetName${selected ? '، مختار' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paper,
            border: Border.all(
              color: selected ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// خطوة الإضافة الصادقة: الإضافة من مشغّل هاتف أندرويد نفسه،
/// بخطوات مكتوبة مرقمة وحدود النظام بلا وعد كاذب.
class _AddStepsSheet extends StatelessWidget {
  const _AddStepsSheet({required this.widget});

  final _HamishWidget widget;

  @override
  Widget build(BuildContext context) {
    final steps = <String>[
      'اضغط مطولاً على مكان فارغ في شاشتك الرئيسية حتى تظهر خياراتها.',
      'اختر «الودجتات» أو «Widgets» بحسب هاتفك.',
      'ابحث عن «هامش المصحف» واختر ودجت «${widget.name}».',
      'اسحبه إلى مكانه، وكبّره أو صغّره من حوافه بين ٢×٢ و٤×٢ و٤×٤.',
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'إضافة ودجت «${widget.name}» إلى شاشتك',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'الإضافة تتم من شاشة هاتفك الرئيسية نفسها، '
                'فلا يستطيع التطبيق وضع الودجت مكانك:',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.6,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              for (int i = 0; i < steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: AppColors.goldDark, width: 1.4),
                          color: AppColors.paperWarm,
                        ),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            steps[i],
                            style: const TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              height: 1.6,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const _AndroidHonestyNote(),
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mosque,
                    foregroundColor: AppColors.paper,
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('فهمت، سأضيفه من شاشتي'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// صدق حدود أندرويد كما في النموذج المعتمد، مكتوباً لا مخفياً.
class _AndroidHonestyNote extends StatelessWidget {
  const _AndroidHonestyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.mist,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'صدق حدود أندرويد: على شاشتك الرئيسية الحقيقية تحدّث الودجتات '
        'دورياً وعند مواعيد الصلاة وفتح الشاشة، فلا عدّ ثوانٍ حيّاً '
        'هناك، ولا وعد بودجت على شاشة القفل. والمقاسات ٢×٢ و٤×٢ و٤×٤ '
        'تقريبية وتتغير بحسب مشغّل هاتفك.',
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14,
          height: 1.7,
          fontWeight: FontWeight.w600,
          color: AppColors.mosqueDark,
        ),
      ),
    );
  }
}
