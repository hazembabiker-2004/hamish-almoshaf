import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/deferred_load.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قسم الـWidgets: عشر قصاصات هامش واضحة أول نظرة بمرجع
/// داوِم للودجت، وقوة محتوى مرجع أنصت (مواقيت بعدّ تنازلي وآية
/// اليوم وسور في متناول لمسة) بهوية هامش المصحف الأصلية.
///
/// كل ودجت بكل أحجامه ٢×٢ و٤×٢ و٤×٤ ومحتواه المكتوب لكل
/// مقاس ومعاينة حية للمقاس المختار وبابه الذي يفتحه عند لمسه على
/// الشاشة الرئيسية، وودجت التلاوة بصورة الشيخ واسمه. مظهر
/// الودجتات كلها يختار هنا: Liquid زجاجي وبقية الأساليب وألوان
/// التمييز، ويكتب اختياراً عاماً يصل الودجتات على الشاشة
/// الرئيسية فوراً، ولكل ودجت وحده اختيار خاص من شاشة إعداده
/// عند إضافته. خطوة الإضافة صادقة بحدود أندرويد: لا وعد
/// بعدّ ثوانٍ حيّ ولا بشاشة قفل، والإضافة الفعلية من مشغّل الهاتف.
class WidgetsSection extends StatefulWidget {
  const WidgetsSection({super.key, this.deferLoad = false});

  /// تأجيل التحميل حتى تستقر حركة فتح القسم المطوي في
  /// الإعدادات؛ بلا تأجيل عند عرض القسم وحده مباشرة.
  final bool deferLoad;

  @override
  State<WidgetsSection> createState() => _WidgetsSectionState();
}

class _WidgetsSectionState extends State<WidgetsSection> {
  HomeWidgetAppearance _appearance = const HomeWidgetAppearance();
  String? _appearanceNote;

  final DeferredSectionLoad _deferred = DeferredSectionLoad();

  @override
  void initState() {
    super.initState();
    // قراءة مظهر الودجتات المحفوظ بعد استقرار حركة فتح القسم.
    if (widget.deferLoad) {
      _deferred.schedule(() => mounted, _loadAppearance);
    } else {
      unawaited(_loadAppearance());
    }
  }

  @override
  void dispose() {
    _deferred.dispose();
    super.dispose();
  }

  Future<void> _loadAppearance() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? styleId =
          prefs.getString(HomeWidgetAppearance.styleStorageKey);
      final String? accentId =
          prefs.getString(HomeWidgetAppearance.accentStorageKey);
      final String? modeId =
          prefs.getString(HomeWidgetAppearance.modeStorageKey);
      final String? fontFamilyId =
          prefs.getString(HomeWidgetAppearance.fontFamilyStorageKey);
      final int? fontScalePercent =
          prefs.getInt(HomeWidgetAppearance.fontSizeStorageKey);
      if (!mounted) {
        return;
      }
      setState(() {
        _appearance = HomeWidgetAppearance(
          style: HomeWidgetStyle.fromStorage(styleId),
          accent: HomeWidgetAccent.fromStorage(accentId),
          mode: HomeWidgetMode.fromStorage(modeId),
          fontFamily: HomeWidgetFontFamily.fromStorage(fontFamilyId),
          fontSize: HomeWidgetFontSize.fromStorage(fontScalePercent),
        );
      });
    } on Object {
      // الافتراضي Liquid الزجاجي هو الصادق عند تعذر القراءة.
    }
  }

  /// يطبق المظهر العام فوراً: يحفظه هنا ويكتبه بمفاتيح عقد
  /// الودجتات نفسها فيبث الأصلي تحديثها على الشاشة الرئيسية.
  Future<void> _applyAppearance(HomeWidgetAppearance next) async {
    setState(() {
      _appearance = next;
      _appearanceNote = null;
    });
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        HomeWidgetAppearance.styleStorageKey,
        next.style.id,
      );
      await prefs.setString(
        HomeWidgetAppearance.accentStorageKey,
        next.accent.id,
      );
      await prefs.setString(
        HomeWidgetAppearance.modeStorageKey,
        next.mode.id,
      );
      await prefs.setString(
        HomeWidgetAppearance.fontFamilyStorageKey,
        next.fontFamily.id,
      );
      await prefs.setInt(
        HomeWidgetAppearance.fontSizeStorageKey,
        next.fontSize.percent,
      );
      await const MethodChannel('app.hamishalmushaf.quran/widgets')
          .invokeMethod<int>(
        'writeWidgetData',
        <String, Object?>{'values': next.toWidgetValues()},
      ).timeout(const Duration(seconds: 2));
      if (mounted) {
        setState(() {
          _appearanceNote = 'طبقنا تصميم ${next.style.labelAr} '
              'بوضعية ${next.mode.labelAr} ولون ${next.accent.labelAr} '
              'وبخط ${next.fontFamily.labelAr} بحجم '
              '${next.fontSize.labelAr} على ودجتاتك فوراً. ودجت '
              'اخترت له من شاشة إعداده مظهراً مختلفاً عمداً يبقى '
              'على خاصه حتى ترجعه لاختيار التطبيق من هناك.';
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _appearanceNote = 'حفظنا اختيارك هنا، وسيصل ودجتاتك '
              'عند فتح التطبيق التالي.';
        });
      }
    }
  }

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
      key: 'prayer_card',
      icon: HamishIcon.minaret,
      name: 'الصلاة القادمة: بطاقة مسجد',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'صورة مسجد ووقت الصلاة القادمة كبيراً وعدّها التنازلي',
      medium: 'صورة مسجد وتاريخ اليوم ووقتها كبيراً وعدّها التنازلي',
      large: 'صورة مسجد وتاريخ اليوم ووقتها وعدّها والصلاة التي بعدها ومدينتك',
      previewSmall: ['وقتها بخط كبير', 'الصلاة القادمة وعدّها التنازلي'],
      previewMedium: ['وقتها بخط كبير', 'تاريخ اليوم وعدّها التنازلي'],
      previewLarge: [
        'وقتها بخط كبير',
        'الصلاة القادمة وعدّها التنازلي',
        'بعدها ومدينتك',
      ],
    ),
    _HamishWidget(
      key: 'prayer_glass',
      icon: HamishIcon.minaret,
      name: 'اليوم والصلاة: دائرية زجاجية',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'الوقت الآن ويوم الأسبوع كبيراً والصلاة القادمة وعدّها',
      medium: 'يوم الأسبوع بالرقعة والتاريخان والصلاة القادمة وعدّها',
      large: 'التاريخ واليوم ووقتها وعدّها والصلاة التي بعدها ومدينتك',
      previewSmall: ['وقتها بخط كبير', 'اليوم وعدّها التنازلي'],
      previewMedium: ['وقتها بخط كبير', 'التاريخ الهجري والميلادي'],
      previewLarge: [
        'وقتها بخط كبير',
        'اليوم وعدّها التنازلي',
        'بعدها ومدينتك',
      ],
    ),
    _HamishWidget(
      key: 'date',
      icon: HamishIcon.star,
      name: 'التاريخ واليوم',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'يوم الأسبوع بحبة حمراء ورقم اليوم كبيراً',
      medium: 'اليوم والشهر والتاريخ الهجري والصلاة القادمة',
      large: 'اليوم ورقمه كبيراً والشهر والهجري والصلاة القادمة ووقتها',
      previewSmall: ['يوم الأسبوع', 'رقم اليوم كبيراً'],
      previewMedium: ['رقم اليوم والشهر', 'التاريخ الهجري'],
      previewLarge: [
        'رقم اليوم كبيراً',
        'الشهر والتاريخ الهجري',
        'الصلاة القادمة ووقتها',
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
      small: 'الآية الجارية كاملة مظللة وقارئك وسورتك باختصار',
      medium: 'الآية التي يقرأها القارئ كاملة مظللة متزامنة معه',
      large: 'الآية الجارية كاملة بخط يكبر مع الودجت وتحكم كامل',
      previewSmall: ['الآية الجارية كاملة', 'قارئك · السورة · الآية'],
      previewMedium: [
        'الآية الجارية كاملة مظللة',
        'قارئك · السورة · رقم الآية'
      ],
      previewLarge: [
        'الآية الجارية كاملة مظللة',
        'قارئك · السورة · رقم الآية',
        'خطها يكبر كلما كبّرت الودجت',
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
          title: 'عناصر الشاشة الرئيسية',
          subtitle: 'عشر قصاصات هامش بكل أحجامها ٢×٢ و٤×٢ و٤×٤، '
              'بتصاميم واضحة أول نظرة وخطوط تختارها '
              'وتحفظ، ولمسها على شاشتك يفتح بابها.',
        ),
        _AppearanceCard(
          appearance: _appearance,
          note: _appearanceNote,
          onChanged: (HomeWidgetAppearance next) =>
              unawaited(_applyAppearance(next)),
        ),
        const SizedBox(height: 14),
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
                    child: _WidgetCard(widget: widget, appearance: _appearance),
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
  const _WidgetCard({required this.widget, required this.appearance});

  final _HamishWidget widget;
  final HomeWidgetAppearance appearance;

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
      // صعود اللوح وتنزيله وإغلاقه بمنحنى الهامش الهادئ
      // ومدده، وبلا حركة مع تقليل حركة النظام.
      showHamishSheet<void>(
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
          _WidgetPreview(
              widget: w, sizeIndex: _sizeIndex, appearance: widget.appearance),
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

/// بطاقة مظهر الودجتات العام: أساليب Liquid الزجاجي وبقيتها
/// وألوان التمييز، تطبق فوراً على المعاينات تحتها وعلى
/// الودجتات الموجودة على الشاشة الرئيسية.
class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({
    required this.appearance,
    required this.note,
    required this.onChanged,
  });

  final HomeWidgetAppearance appearance;
  final String? note;
  final ValueChanged<HomeWidgetAppearance> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'مظهر الودجتات وألوانها',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'اختر تصميماً ووضعية ولوناً وخطاً وحجم خط فيطبق '
            'كلها فوراً على ودجتاتك بكل أحجامها ويحفظ. ولكل '
            'ودجت وحده مظهر خاص تختاره من شاشة إعداده عند '
            'إضافته أو إعادة إعداده على شاشتك الرئيسية، '
            'ومنها زر يرجعه لاختيار التطبيق هذا. اسم '
            'التطبيق يبقى بالرقعة دائماً، وبطاقتا الصلاة '
            'القادمة (المسجد والزجاجي الشفاف) بتصميمهما '
            'الثابت ويصلهما الخط وحجمه وحدهما.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.65,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'التصميم',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HomeWidgetStyle style in HomeWidgetStyle.values)
                _AppearanceChip(
                  label: style.labelAr,
                  selected: appearance.style == style,
                  swatch: _styleSwatch(style),
                  onTap: () => onChanged(appearance.copyWith(style: style)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'وضعية العرض',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'هامش بإطاره وشريط نجومه، زجاجي بسيط بلا إطار، '
            'بطل كبير يقرأ بلمحة، ومدمج أهدأ وأصغر.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13,
              height: 1.6,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HomeWidgetMode mode in HomeWidgetMode.values)
                _AppearanceChip(
                  label: mode.labelAr,
                  selected: appearance.mode == mode,
                  onTap: () => onChanged(appearance.copyWith(mode: mode)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'لون التمييز',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HomeWidgetAccent accent in HomeWidgetAccent.values)
                _AppearanceChip(
                  label: accent.labelAr,
                  selected: appearance.accent == accent,
                  swatch: _accentColor(accent, dark: false),
                  onTap: () => onChanged(appearance.copyWith(accent: accent)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'خط الودجتات',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HomeWidgetFontFamily family
                  in HomeWidgetFontFamily.values)
                _AppearanceChip(
                  label: family.labelAr,
                  selected: appearance.fontFamily == family,
                  fontFamily: family.flutterFamily,
                  onTap: () =>
                      onChanged(appearance.copyWith(fontFamily: family)),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'حجم خط الودجتات',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final HomeWidgetFontSize size in HomeWidgetFontSize.values)
                _AppearanceChip(
                  label: '${size.labelAr} ${size.percentLabelAr}',
                  selected: appearance.fontSize == size,
                  fontFamily: appearance.fontFamily.flutterFamily,
                  fontSize: 14 * size.scale,
                  onTap: () => onChanged(appearance.copyWith(fontSize: size)),
                ),
            ],
          ),
          if (note != null) ...<Widget>[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                note!,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.65,
                  color: AppColors.goldDark,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AppearanceChip extends StatelessWidget {
  const _AppearanceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.swatch,
    this.fontFamily,
    this.fontSize,
  });

  final String label;
  final bool selected;

  /// عينة لون الأسلوب أو التمييز؛ بلا عينة في رقائق الخط
  /// وحجمه، إذ يعرض الاسم نفسه بالخط والحجم المختارين.
  final Color? swatch;

  /// خط عرض الاسم، لرقائق خط الودجتات وحجمه.
  final String? fontFamily;

  /// حجم عرض الاسم، لرقائق حجم خط الودجتات.
  final double? fontSize;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label${selected ? '، مختار' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 104),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paper,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (swatch != null) ...<Widget>[
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: swatch,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.goldDark, width: 1.2),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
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
                      fontFamily: fontFamily ?? 'IBMPlexSansArabic',
                      fontSize: fontSize ?? 14,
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

/// لون عينة الأسلوب كما في خلفيته الأصلية على الشاشة الرئيسية.
Color _styleSwatch(HomeWidgetStyle style) => switch (style) {
      HomeWidgetStyle.liquid => const Color(0xB3FFFFFF),
      HomeWidgetStyle.paper => const Color(0xFFFFFDF4),
      HomeWidgetStyle.night => const Color(0xFF122B1E),
      HomeWidgetStyle.mosque => const Color(0xFF17573A),
      HomeWidgetStyle.mihrab => const Color(0xFF0E3D28),
      HomeWidgetStyle.zellij => const Color(0xFF0F5E63),
      HomeWidgetStyle.dawn => const Color(0xFFF0C9B8),
      HomeWidgetStyle.sand => const Color(0xFFE5DBBF),
      HomeWidgetStyle.transparent => const Color(0x14FFFFFF),
    };

/// لون التمييز بقيمه الأصلية نفسها في HamishWidgetAppearance.kt.
Color _accentColor(HomeWidgetAccent accent, {required bool dark}) =>
    switch (accent) {
      HomeWidgetAccent.mosque =>
        dark ? const Color(0xFFA8D8BC) : const Color(0xFF17573A),
      HomeWidgetAccent.gold =>
        dark ? const Color(0xFFE3C578) : const Color(0xFF7A5A1E),
      HomeWidgetAccent.clay =>
        dark ? const Color(0xFFF0B48E) : const Color(0xFFA34A2A),
      HomeWidgetAccent.night =>
        dark ? const Color(0xFFA9C6E8) : const Color(0xFF1D3A5F),
      HomeWidgetAccent.rose =>
        dark ? const Color(0xFFF2C4CE) : const Color(0xFF8E3B52),
      HomeWidgetAccent.teal =>
        dark ? const Color(0xFF9FDDD8) : const Color(0xFF0F5E63),
    };

/// معاينة قصاصة الهامش بالمقاس والأسلوب واللون المختارين،
/// وودجت التلاوة بصورة الشيخ الدائرية كما على الشاشة الرئيسية.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    required this.widget,
    required this.sizeIndex,
    required this.appearance,
  });

  final _HamishWidget widget;
  final int sizeIndex;
  final HomeWidgetAppearance appearance;

  @override
  Widget build(BuildContext context) {
    // بطاقتا الصلاة القادمة بتصميم ثابت: معاينتهما هي
    // تصميمهما نفسه، لا أسلوب الودجتات العام.
    if (<String>{'prayer', 'prayer_card', 'prayer_glass', 'date', 'dhikr'}
        .contains(widget.key)) {
      return _DedicatedPrayerPreview(
        widget: widget,
        sizeIndex: sizeIndex,
        appearance: appearance,
      );
    }
    final lines = widget.previewFor(sizeIndex);
    final bool dark = appearance.style.isDark;
    final bool ornamentVisible = appearance.mode == HomeWidgetMode.hamish;
    final Color primary =
        dark ? const Color(0xFFFFFDF4) : const Color(0xFF0E3D28);
    final Color secondary =
        dark ? const Color(0xFFF5ECD7) : const Color(0xFF2B2118);
    final Color accent = _accentColor(appearance.accent, dark: dark);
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
                    '${_sizeLabels[sizeIndex]} بتصميم '
                    '${appearance.style.labelAr} ووضعية '
                    '${appearance.mode.labelAr} ولون '
                    '${appearance.accent.labelAr} وبخط '
                    '${appearance.fontFamily.labelAr} بحجم '
                    '${appearance.fontSize.labelAr}: ${lines.join('، ')}'
                    '${widget.key == 'recitation' ? '، بصورة الشيخ واسمه' : ''}',
                child: ExcludeSemantics(
                  // خلفية ملونة خلف المعاينة حتى يقرأ Liquid
                  // الزجاجي والشفاف كما على شاشة رئيسية حقيقية.
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: <Color>[
                          Color(0xFF17573A),
                          Color(0xFF7A5A1E),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    padding: const EdgeInsets.all(10),
                    // بطاقة الودجت نفسها كما على الشاشة
                    // الرئيسية: زاوية ٢٤ كودجتات سامسونج
                    // الواقعية، وإطار ذهبي داخلي وشريط نجوم
                    // في وضعية هامش وحدها، وسطح نظيف بلا
                    // إطار في زجاجي بسيط، وقوس محراب داخلي
                    // في تصميم محراب. المعاينة هي التصميم.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: _styleGradient(appearance.style),
                        border: Border.all(
                          color: appearance.style == HomeWidgetStyle.liquid
                              ? const Color(0xBFFFFFFF)
                              : AppColors.gold,
                          width: 1.4,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Container(
                        margin: EdgeInsets.all(
                          appearance.mode == HomeWidgetMode.glass ? 0 : 5,
                        ),
                        decoration: BoxDecoration(
                          border: appearance.mode == HomeWidgetMode.glass
                              ? null
                              : Border.all(color: AppColors.gold),
                          borderRadius:
                              appearance.style == HomeWidgetStyle.mihrab &&
                                      appearance.mode != HomeWidgetMode.glass
                                  ? const BorderRadius.vertical(
                                      top: Radius.circular(120),
                                      bottom: Radius.circular(18),
                                    )
                                  : BorderRadius.circular(19),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (ornamentVisible)
                              SizedBox(
                                width: 18,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Column(
                                    children: [
                                      for (int i = 0; i < 3; i++)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 8),
                                          child: HamishIconView(
                                            icon: HamishIcon.star,
                                            size: 13,
                                            color: AppColors.gold,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            if (ornamentVisible)
                              Container(width: 1, color: AppColors.gold),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      children: [
                                        if (widget.key == 'recitation')
                                          ClipOval(
                                            child: Image.asset(
                                              'assets/reciters/'
                                              'alzain-mohamed-ahmed.webp',
                                              width: sizeIndex == 2 ? 48 : 38,
                                              height: sizeIndex == 2 ? 48 : 38,
                                              fit: BoxFit.cover,
                                              semanticLabel: 'صورة الشيخ',
                                              errorBuilder: (context, error,
                                                      stackTrace) =>
                                                  HamishIconView(
                                                icon: widget.icon,
                                                size: 34,
                                                color: accent,
                                              ),
                                            ),
                                          )
                                        else
                                          // ميدالية مقوسة كأيقونة
                                          // الودجت الأصلية: ترى على
                                          // الفاتح والداكن معاً.
                                          Container(
                                            width: 40,
                                            height: 40,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: <Color>[
                                                  Color(0xFF1B6B4A),
                                                  Color(0xFF0E3D28),
                                                ],
                                              ),
                                              border: Border.all(
                                                color: AppColors.gold,
                                              ),
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                top: Radius.circular(999),
                                                bottom: Radius.circular(10),
                                              ),
                                            ),
                                            child: HamishIconView(
                                              icon: widget.icon,
                                              size: 24,
                                              color: const Color(0xFFFFF6DE),
                                            ),
                                          ),
                                        const SizedBox(width: 8),
                                        if (sizeIndex != 0 &&
                                            appearance.mode !=
                                                HomeWidgetMode.hero)
                                          Expanded(
                                            child: Text(
                                              widget.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: appearance
                                                    .fontFamily.flutterFamily,
                                                fontSize: 15 *
                                                    appearance.fontSize.scale,
                                                fontWeight: FontWeight.w800,
                                                color: primary,
                                              ),
                                            ),
                                          ),
                                        const Spacer(),
                                        if (appearance.mode !=
                                            HomeWidgetMode.compact)
                                          Flexible(
                                            child: Padding(
                                              padding:
                                                  AppFonts.ruqaaNamePadding(15),
                                              child: Text(
                                                'هامش المصحف',
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.visible,
                                                style: AppFonts.ruqaaNameStyle(
                                                  fontSize: 15,
                                                  color: accent,
                                                ),
                                                strutStyle:
                                                    AppFonts.ruqaaNameStrut(15),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    for (int i = 0;
                                        i < lines.length &&
                                            !(appearance.mode ==
                                                    HomeWidgetMode.hero &&
                                                i >= 2);
                                        i++)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 2),
                                        child: Text(
                                          lines[i],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            // المعاينة بخط الودجتات
                                            // وحجمه المختارين في
                                            // الإعدادات كما سيظهران
                                            // على الشاشة الرئيسية.
                                            fontFamily: appearance
                                                .fontFamily.flutterFamily,
                                            fontSize: (sizeIndex == 2
                                                    ? 18
                                                    : 16) *
                                                appearance.fontSize.scale *
                                                (i == 0 &&
                                                        appearance.mode ==
                                                            HomeWidgetMode.hero
                                                    ? 1.24
                                                    : 1),
                                            height: 1.4,
                                            fontWeight: FontWeight.w800,
                                            color: i == 0 ? primary : secondary,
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

/// معاينة بطاقتي الصلاة القادمة بتصميمهما الثابت كما
/// على الشاشة الرئيسية: بطاقة مسجد بصورة ووقت كبير
/// فوقها وعدّ تحتها، وزجاجي شفاف بنص أبيض متمركز.
/// خط الودجتات المختار وحجمه يصلانها كما يصلان
/// الودجت نفسه، وأسلوب الودجتات العام لا يبدلها.
class _DedicatedPrayerPreview extends StatelessWidget {
  const _DedicatedPrayerPreview({
    required this.widget,
    required this.sizeIndex,
    required this.appearance,
  });

  final _HamishWidget widget;
  final int sizeIndex;
  final HomeWidgetAppearance appearance;

  @override
  Widget build(BuildContext context) {
    final List<String> lines = widget.previewFor(sizeIndex);
    final bool card = widget.key == 'prayer_card';
    final String family = appearance.fontFamily.flutterFamily;
    final double scale = appearance.fontSize.scale;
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
                    '${_sizeLabels[sizeIndex]} بتصميم ثابت '
                    'وبخط ${appearance.fontFamily.labelAr} بحجم '
                    '${appearance.fontSize.labelAr}: ${lines.join('، ')}',
                child: ExcludeSemantics(
                  child: card
                      ? Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Color(0xFFFFFDF8),
                                Color(0xFFF6EDD8),
                              ],
                            ),
                            border: Border.all(
                              color: const Color(0xFFD8C491),
                              width: 1.2,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: <Color>[
                                        Color(0xFF265C96),
                                        Color(0xFF6EA8CD),
                                        Color(0xFFF6D6A8),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: <Widget>[
                                      HamishIconView(
                                        icon: HamishIcon.minaret,
                                        size: sizeIndex == 2 ? 44 : 32,
                                        color: const Color(0xFFFFFDF4),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          8,
                                          2,
                                          8,
                                          8,
                                        ),
                                        child: Text(
                                          lines[0],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: family,
                                            fontSize:
                                                (sizeIndex == 2 ? 24 : 20) *
                                                    scale,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
                                child: Column(
                                  children: <Widget>[
                                    Text(
                                      'الصلاة القادمة',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: family,
                                        fontSize: 12 * scale,
                                        fontWeight: FontWeight.w700,
                                        color: const Color(0xFF5A6B62),
                                      ),
                                    ),
                                    for (int i = 1; i < lines.length; i++)
                                      Text(
                                        lines[i],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: family,
                                          fontSize: (i == 1 ? 15 : 12) * scale,
                                          fontWeight: FontWeight.w800,
                                          color: i == 1
                                              ? AppColors.mosque
                                              : AppColors.goldDark,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: <Color>[
                                Color(0xFF17573A),
                                Color(0xFF7A5A1E),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: <Color>[
                                  Color(0xFF161A1E),
                                  Color(0xFF05070A),
                                ],
                              ),
                              border: Border.all(
                                color: const Color(0xB3FFFFFF),
                                width: 1.2,
                              ),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  lines[1],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: family,
                                    fontSize: 13 * scale,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFFD9E6EC),
                                  ),
                                ),
                                Text(
                                  widget.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: family,
                                    fontSize: 16 * scale,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                Text(
                                  lines[0],
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: family,
                                    fontSize:
                                        (sizeIndex == 2 ? 28 : 23) * scale,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                if (lines.length > 2)
                                  Text(
                                    lines[2],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: family,
                                      fontSize: 12 * scale,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFFD9E6EC),
                                    ),
                                  ),
                              ],
                            ),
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

/// تدرج خلفية الأسلوب بقيم drawable الأصلي نفسها.
LinearGradient _styleGradient(HomeWidgetStyle style) => switch (style) {
      HomeWidgetStyle.liquid => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0x3DFFFFFF), Color(0x8FFFFFFF)],
        ),
      HomeWidgetStyle.paper => const LinearGradient(
          colors: <Color>[Color(0xFFFFFDF4), Color(0xFFFFFDF4)],
        ),
      HomeWidgetStyle.night => const LinearGradient(
          colors: <Color>[Color(0xFF122B1E), Color(0xFF122B1E)],
        ),
      HomeWidgetStyle.mosque => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF17573A), Color(0xFF0E3D28)],
        ),
      HomeWidgetStyle.mihrab => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF1B6B4A), Color(0xFF07281A)],
        ),
      HomeWidgetStyle.zellij => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFF14707A), Color(0xFF07333F)],
        ),
      HomeWidgetStyle.dawn => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFFFFF6DE), Color(0xFFF0C9B8)],
        ),
      HomeWidgetStyle.sand => const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFFFFF8E6), Color(0xFFE5DBBF)],
        ),
      HomeWidgetStyle.transparent => const LinearGradient(
          colors: <Color>[Color(0x14FFFFFF), Color(0x14FFFFFF)],
        ),
    };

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
      'اختر «العناصر» أو ما يقابلها بلغة هاتفك.',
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
