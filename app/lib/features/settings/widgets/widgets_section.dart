import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// قسم الـWidgets: سبع قصاصات هامش كما في النموذج المعتمد بمرجع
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
      key: 'prayer',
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
      key: 'wird',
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
      key: 'dhikr',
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
      key: 'recitation',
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
      key: 'ayah',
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
      key: 'qibla',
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
    _HamishWidget(
      key: 'ramadan',
      icon: HamishIcon.lantern,
      name: 'رمضان: الإفطار والإمساك',
      door: 'يفتح باب اليوم وبطاقة وضع رمضان',
      small: 'يوم رمضان والمتبقي على الإفطار أو الإمساك بخط كبير',
      medium: 'يوم رمضان وموعد الإفطار أو الإمساك القادم والمتبقي عليه ومدينتك',
      large: 'يوم رمضان وجزء اليوم وموعدا الإفطار والإمساك والمتبقي على القادم',
      previewSmall: ['اليوم من رمضان', 'الإفطار بعد'],
      previewMedium: ['اليوم من رمضان', 'الإفطار ووقته · المتبقي عليه'],
      previewLarge: [
        'اليوم من رمضان وجزؤه',
        'الإفطار ووقته · الإمساك ووقته',
        'المتبقي على القادم منهما',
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
          subtitle: 'سبع قصاصات هامش بنفس ورق التطبيق وحبره، كل واحدة '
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
    required this.key,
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

  /// مفتاح مقدم الودجت الأصلي لطلب إضافته مباشرة.
  final String key;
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

  /// إضافة مباشرة: يطلب من هاتفك وضع الودجت على شاشتك،
  /// وإن لم يدعم هاتفك الطلب تظهر خطوات الإضافة اليدوية.
  Future<void> _addDirectly() async {
    var added = false;
    try {
      added = await const MethodChannel(
            'app.hamishalmushaf.quran/widgets',
          ).invokeMethod<bool>(
            'requestPinWidget',
            <String, Object?>{'key': widget.widget.key},
          ).timeout(const Duration(seconds: 2)) ??
          false;
    } on Object {
      added = false;
    }
    if (!mounted) {
      return;
    }
    if (!added) {
      _openAddSteps();
    }
  }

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
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              HamishIconView(
                icon: w.icon,
                size: 32,
                color: AppColors.mosque,
              ),
              Text(
                w.name,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SampleTag(label: 'معاينة'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            w.door,
            style: TextStyle(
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
          Text(
            'في هذا المقاس: ${w.contentFor(_sizeIndex)}.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton(
              onPressed: () => unawaited(_addDirectly()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('أضف إلى شاشتي'),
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
    // نسبة حقيقية لكل مقاس: ٢×٢ مربع بنصف العرض، ٤×٢
    // عريض بضعف ارتفاعه تقريباً، ٤×٤ مربع بالعرض الكامل.
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = switch (sizeIndex) {
          0 => constraints.maxWidth * 0.52,
          _ => constraints.maxWidth,
        };
        return Align(
          child: SizedBox(
            width: width,
            child: AspectRatio(
              aspectRatio: sizeIndex == 1 ? 1.85 : 1,
              child: Semantics(
                label: 'معاينة ودجت ${widget.name} بمقاس '
                    '${_sizeLabels[sizeIndex]}: ${lines.join('، ')}',
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      // معاينة بمرجع داوِم: أخضر مسجدي عميق وورق فاتح وذهبي،
                      // زوايا مستديرة كبيرة وخط واضح من بعيد.
                      color: AppColors.mosqueDark,
                      border: Border.all(color: AppColors.gold, width: 1.6),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            HamishIconView(
                              icon: widget.icon,
                              size: sizeIndex == 0 ? 30 : 34,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 8),
                            if (sizeIndex != 0)
                              Expanded(
                                child: Text(
                                  widget.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'IBMPlexSansArabic',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.paper,
                                  ),
                                ),
                              ),
                            const Spacer(),
                            Flexible(
                              child: Padding(
                                padding: AppFonts.ruqaaNamePadding(15),
                                child: Text(
                                  'هامش المصحف',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.visible,
                                  style: AppFonts.ruqaaNameStyle(
                                    fontSize: 15,
                                    color: AppColors.gold,
                                  ),
                                  strutStyle: AppFonts.ruqaaNameStrut(15),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        for (final line in lines)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              line,
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: sizeIndex == 2 ? 18 : 16,
                                height: 1.4,
                                fontWeight: FontWeight.w800,
                                color: AppColors.paperWarm,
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
      },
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
      onTap: onTap,
      child: ExcludeSemantics(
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (selected) ...<Widget>[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 16,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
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
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'هاتفك لم يقبل الإضافة المباشرة، فأضفه بنفسك '
                'بهذه الخطوات البسيطة:',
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
                          style: TextStyle(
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
                            style: TextStyle(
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
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.mist,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'تتحدث الودجتات عند فتح التطبيق وكل ٣٠ دقيقة تقريباً '
        'بحسب هاتفك. كبّر أي ودجت أو صغّره من حوافه بعد إضافته.',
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
