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
/// الودجتات كلها يختار هنا: متغيرات تصميم العارض الأصلي
/// الخمسة الحقيقية (زجاجي داكن، أبيض مشرق بصورة، ثلث
/// ذهبي، المسجد النبوي، الكعبة كاملة) والخط وحجمه، ويكتب
/// اختياراً عاماً يصل الودجتات على الشاشة الرئيسية فوراً،
/// ولكل ودجت وحده اختيار خاص من شاشة إعداده عند إضافته.
/// خطوة الإضافة صادقة بحدود أندرويد: لا وعد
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
      final String? designVariantId =
          prefs.getString(HomeWidgetAppearance.designVariantStorageKey);
      final String? fontFamilyId =
          prefs.getString(HomeWidgetAppearance.fontFamilyStorageKey);
      final int? fontScalePercent =
          prefs.getInt(HomeWidgetAppearance.fontSizeStorageKey);
      if (!mounted) {
        return;
      }
      setState(() {
        _appearance = HomeWidgetAppearance(
          designVariant: HomeWidgetDesignVariant.fromStorage(designVariantId),
          fontFamily: HomeWidgetFontFamily.fromStorage(fontFamilyId),
          fontSize: HomeWidgetFontSize.fromStorage(fontScalePercent),
        );
      });
    } on Object {
      // الافتراضي الزجاجي الداكن هو الصادق عند تعذر القراءة.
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
        HomeWidgetAppearance.designVariantStorageKey,
        next.designVariant.id,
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
          _appearanceNote = 'طبقنا تصميم ${next.designVariant.labelAr} '
              'وبخط ${next.fontFamily.labelAr} بحجم '
              '${next.fontSize.labelAr} على ودجتاتك فوراً.';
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
      key: 'nabawi',
      icon: HamishIcon.minaret,
      name: 'المسجد النبوي: الصلاة القادمة',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'صورة المسجد النبوي كاملة ووقت الصلاة القادمة كبيراً',
      medium: 'صورة المسجد النبوي كاملة وتاريخ اليوم ووقتها وعدّها',
      large: 'صورة المسجد النبوي كاملة وتاريخ اليوم ووقتها وعدّها ومدينتك',
      previewSmall: ['وقتها بخط كبير', 'المسجد النبوي كاملاً'],
      previewMedium: ['وقتها بخط كبير', 'تاريخ اليوم وعدّها التنازلي'],
      previewLarge: [
        'وقتها بخط كبير',
        'الصلاة القادمة وعدّها التنازلي',
        'المسجد النبوي كاملاً ومدينتك',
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
        'أذكار وقتك الآن',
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
          subtitle: 'اضغط معاينة أي ودجت، فتظهر تعديلاته عليها '
              'وحولها من الأسفل: التصميم والخط وحجمه، '
              'وتتغير المعاينة فوراً.',
        ),
        if (_appearanceNote != null) ...<Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              _appearanceNote!,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.65,
                color: AppColors.goldDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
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
                    child: _WidgetCard(
                      widget: widget,
                      appearance: _appearance,
                      onAppearanceChanged: (HomeWidgetAppearance next) =>
                          unawaited(_applyAppearance(next)),
                    ),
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
  const _WidgetCard({
    required this.widget,
    required this.appearance,
    required this.onAppearanceChanged,
  });

  final _HamishWidget widget;
  final HomeWidgetAppearance appearance;

  /// تطبيق تعديل المظهر فوراً على المعاينات والودجتات.
  final ValueChanged<HomeWidgetAppearance> onAppearanceChanged;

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

  /// تعديل الودجت في نفسه: ضغط معاينته يفتح لوحاً سفلياً
  /// سلساً فيه المعاينة الحية كبيرة في الأعلى وتعديلاتها
  /// حولها تحتها، فكل اختيار يغير المعاينة في اللحظة نفسها.
  void _openEditor() {
    unawaited(
      showHamishSheet<void>(
        context: context,
        backgroundColor: AppColors.paper,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => _WidgetEditorSheet(
          widget: widget.widget,
          sizeIndex: _sizeIndex,
          appearance: widget.appearance,
          onChanged: widget.onAppearanceChanged,
        ),
      ),
    );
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
          Semantics(
            button: true,
            label: 'عدّل مظهر ودجت ${w.name}: التصميم والخط وحجمه',
            onTap: _openEditor,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: _openEditor,
                borderRadius: BorderRadius.circular(18),
                child: _WidgetPreview(
                  widget: w,
                  sizeIndex: _sizeIndex,
                  appearance: widget.appearance,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              HamishIconView(
                icon: HamishIcon.star,
                size: 20,
                color: AppColors.goldDark,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'اضغط المعاينة لتعديل التصميم والخط وحجمه',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
            ],
          ),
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

/// تعديل ودجت في نفسه من الأسفل: معاينته الحية ثابتة في
/// أعلى اللوح، وتعديلاتها حولها تحتها تمرر بسلاسة، وكل
/// ضغطة تطبق فوراً فتتغير المعاينة أمام عينك في اللحظة
/// نفسها وتحفظ وتصل ودجتات شاشتك. التصاميم هي متغيرات
/// العارض الأصلي الخمسة الحقيقية ببطاقات مصغرة بتصميمها
/// نفسه تختار منها بنظرة، ثم الخط بخطه نفسه وحجم الخط؛
/// لا أسلوب ولا وضعية ولا لون لا يصل العارض.
class _WidgetEditorSheet extends StatefulWidget {
  const _WidgetEditorSheet({
    required this.widget,
    required this.sizeIndex,
    required this.appearance,
    required this.onChanged,
  });

  final _HamishWidget widget;
  final int sizeIndex;
  final HomeWidgetAppearance appearance;
  final ValueChanged<HomeWidgetAppearance> onChanged;

  @override
  State<_WidgetEditorSheet> createState() => _WidgetEditorSheetState();
}

class _WidgetEditorSheetState extends State<_WidgetEditorSheet> {
  late HomeWidgetAppearance _appearance = widget.appearance;

  void _apply(HomeWidgetAppearance next) {
    setState(() => _appearance = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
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
                    'تعديل ودجت ${widget.widget.name}',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'غيّر ما تشاء، والمعاينة تتغير فوراً '
                    'وتحفظ وحدها.',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.6,
                      fontWeight: FontWeight.w600,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // المعاينة الحية: تبدلها يذوب بسلاسة
                  // بحركة الهامش، فترى كل اختيار عليها
                  // قبل أن ترفع إصبعك عن اللوح.
                  HamishOverlap(
                    duration: HamishMotion.small,
                    child: _WidgetPreview(
                      key: ValueKey<String>(
                        '${_appearance.designVariant.id}-'
                        '${_appearance.fontFamily.id}-'
                        '${_appearance.fontSize.percent}',
                      ),
                      widget: widget.widget,
                      sizeIndex: widget.sizeIndex,
                      appearance: _appearance,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'الآن: تصميم ${_appearance.designVariant.labelAr} '
                      'وبخط ${_appearance.fontFamily.labelAr} '
                      'بحجم ${_appearance.fontSize.labelAr}.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 1.6,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _EditorGroup(
                      title: 'التصميم',
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          for (final HomeWidgetDesignVariant variant
                              in HomeWidgetDesignVariant.values)
                            _DesignTile(
                              variant: variant,
                              selected: _appearance.designVariant == variant,
                              onTap: () => _apply(
                                _appearance.copyWith(designVariant: variant),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _EditorGroup(
                      title: 'خط الودجتات',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final HomeWidgetFontFamily family
                              in HomeWidgetFontFamily.values)
                            _AppearanceChip(
                              label: family.labelAr,
                              selected: _appearance.fontFamily == family,
                              fontFamily: family.flutterFamily,
                              onTap: () => _apply(
                                _appearance.copyWith(fontFamily: family),
                              ),
                            ),
                        ],
                      ),
                    ),
                    _EditorGroup(
                      title: 'حجم خط الودجتات',
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final HomeWidgetFontSize size
                              in HomeWidgetFontSize.values)
                            _AppearanceChip(
                              label: '${size.labelAr} ${size.percentLabelAr}',
                              selected: _appearance.fontSize == size,
                              fontFamily: _appearance.fontFamily.flutterFamily,
                              fontSize: 14 * size.scale,
                              onTap: () => _apply(
                                _appearance.copyWith(fontSize: size),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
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
                        child: const Text('تم، هذا تصميمي'),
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

/// مجموعة تعديل واحدة في لوح الودجت: عنوان كامل قصير
/// واختياراتها تحته مباشرة.
class _EditorGroup extends StatelessWidget {
  const _EditorGroup({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

/// ألوان متغير التصميم بقيم ثيمات العارض الأصلي نفسها
/// (WidgetGlassRenderer): سطحه وحبره وخافته وتمييزه وحدّه.
class _VariantTheme {
  const _VariantTheme({
    required this.gradient,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.border,
  });

  final LinearGradient gradient;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color border;
}

_VariantTheme _variantTheme(HomeWidgetDesignVariant variant) =>
    switch (variant) {
      HomeWidgetDesignVariant.glassDark => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF07131F), Color(0xFF0C2233)],
          ),
          ink: Colors.white,
          muted: Color(0xFFA9BCCB),
          accent: Color(0xFF7FC4F2),
          border: Color(0x40FFFFFF),
        ),
      HomeWidgetDesignVariant.brightPhoto => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Colors.white, Color(0xFFF4F7FB)],
          ),
          ink: Color(0xFF141A22),
          muted: Color(0xFF5A6B7A),
          accent: Color(0xFF1D6FC9),
          border: Color(0x2E141A22),
        ),
      HomeWidgetDesignVariant.thuluthGold => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF050814), Color(0xFF0A1E3D)],
          ),
          ink: Color(0xFFFFFDF4),
          muted: Color(0xFFB9C4D4),
          accent: Color(0xFFE3C578),
          border: Color(0x5AE3C578),
        ),
      HomeWidgetDesignVariant.nabawi => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Colors.white, Color(0xFFF2F6FA)],
          ),
          ink: Color(0xFF141A22),
          muted: Color(0xFF5A6B7A),
          accent: Color(0xFF1D6FC9),
          border: Color(0x2E141A22),
        ),
      HomeWidgetDesignVariant.kaaba => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF060910), Color(0xFF0D1622)],
          ),
          ink: Colors.white,
          muted: Color(0xFFA9BCCB),
          accent: Color(0xFFE3C578),
          border: Color(0x50E3C578),
        ),
    };

/// بطاقة تصميم مصغرة بتصميمها نفسه: زجاجي داكن بسطحه
/// الداكن وخطه الزجاجي، ومشرق بصورة بشريط صورته، وثلث
/// ذهبي بخط الثلث الذهبي، ونبوي بقبته الخضراء، وكعبة
/// بمكعبها وحزامها الذهبي. الاسم كامل تحتها، والمختار
/// مؤطر وموسوم بعلامة.
class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.variant,
    required this.selected,
    required this.onTap,
  });

  final HomeWidgetDesignVariant variant;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final _VariantTheme theme = _variantTheme(variant);
    return Semantics(
      button: true,
      selected: selected,
      label: 'تصميم ${variant.labelAr}${selected ? '، مختار' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: 104,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  height: 76,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: theme.gradient,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected ? AppColors.mosque : theme.border,
                      width: selected ? 2.4 : 1.2,
                    ),
                  ),
                  child: _VariantMiniArt(variant: variant, theme: theme),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    if (selected) ...<Widget>[
                      HamishIconView(
                        icon: HamishIcon.check,
                        size: 18,
                        color: AppColors.mosque,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        variant.labelAr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          height: 1.45,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// رسم مصغر يميز كل متغير بنظرة واحدة داخل بطاقته.
class _VariantMiniArt extends StatelessWidget {
  const _VariantMiniArt({required this.variant, required this.theme});

  final HomeWidgetDesignVariant variant;
  final _VariantTheme theme;

  Widget _bars() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            height: 7,
            margin: const EdgeInsetsDirectional.only(end: 22),
            decoration: BoxDecoration(
              color: theme.accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 5,
            margin: const EdgeInsetsDirectional.only(end: 8),
            decoration: BoxDecoration(
              color: theme.ink.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (variant) {
      HomeWidgetDesignVariant.glassDark => Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                height: 1.4,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.75),
                      Colors.white.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 8,
                margin: const EdgeInsetsDirectional.only(end: 26),
                decoration: BoxDecoration(
                  color: theme.accent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 5,
                margin: const EdgeInsetsDirectional.only(end: 10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 5),
              Container(
                height: 5,
                margin: const EdgeInsetsDirectional.only(end: 38),
                decoration: BoxDecoration(
                  color: theme.muted.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      HomeWidgetDesignVariant.brightPhoto => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xFF265C96),
                      Color(0xFF6EA8CD),
                      Color(0xFFF6D6A8),
                    ],
                  ),
                ),
                child: Center(
                  child: HamishIconView(
                    icon: HamishIcon.minaret,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            _bars(),
          ],
        ),
      HomeWidgetDesignVariant.thuluthGold => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              'اقرأ',
              style: TextStyle(
                fontFamily: AppFonts.katibeh,
                fontSize: 30,
                height: 1.1,
                color: theme.accent,
              ),
            ),
            Container(
              width: 38,
              height: 2,
              decoration: BoxDecoration(
                color: theme.accent.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
      HomeWidgetDesignVariant.nabawi => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[Color(0xFFBFD9EE), Color(0xFFF2F6FA)],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE3C578),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Container(
                      width: 42,
                      height: 24,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFF2E8B62),
                            Color(0xFF14532D),
                          ],
                        ),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(999),
                          bottom: Radius.circular(4),
                        ),
                      ),
                    ),
                    Container(
                      width: 58,
                      height: 5,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
            _bars(),
          ],
        ),
      HomeWidgetDesignVariant.kaaba => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 44,
              height: 38,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFF0A0A0C),
                border: Border.all(
                  color: theme.accent.withValues(alpha: 0.65),
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 7),
                  Container(height: 8, color: theme.accent),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Container(
              width: 34,
              height: 2,
              decoration: BoxDecoration(
                color: theme.accent.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ],
        ),
    };
  }
}

class _AppearanceChip extends StatelessWidget {
  const _AppearanceChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.fontFamily,
    this.fontSize,
  });

  final String label;
  final bool selected;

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

/// سطر معاينة كامل بلا نقاط قص: يصغر لليسع عرضه فيظهر
/// النص كله كما هو، لا مقصوصاً ولا مبتوراً.
class _PreviewLine extends StatelessWidget {
  const _PreviewLine(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );
  }
}

/// معاينة الودجت بالمقاس ومتغير التصميم المختارين، بألوان
/// ثيم العارض الأصلي نفسه: المشرق والنبوي بشريط صورتهما
/// فوق النص، والثلث الذهبي بخط الثلث، والكعبة بأيقونتها
/// الذهبية، والزجاجي الداكن بخطه الزجاجي العلوي. وودجت
/// التلاوة بصورة الشيخ الدائرية كما على الشاشة الرئيسية،
/// والخط وحجمه المختاران يصلان نصوصها كلها.
class _WidgetPreview extends StatelessWidget {
  const _WidgetPreview({
    super.key,
    required this.widget,
    required this.sizeIndex,
    required this.appearance,
  });

  final _HamishWidget widget;
  final int sizeIndex;
  final HomeWidgetAppearance appearance;

  Widget _photoBand(HomeWidgetDesignVariant variant) {
    final double height = switch (sizeIndex) {
      0 => 44,
      1 => 52,
      _ => 88,
    };
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: variant == HomeWidgetDesignVariant.nabawi
                ? const <Color>[Color(0xFFBFD9EE), Color(0xFFF2F6FA)]
                : const <Color>[
                    Color(0xFF265C96),
                    Color(0xFF6EA8CD),
                    Color(0xFFF6D6A8),
                  ],
          ),
        ),
        child: Center(
          child: variant == HomeWidgetDesignVariant.nabawi
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE3C578),
                        shape: BoxShape.circle,
                      ),
                    ),
                    Container(
                      width: sizeIndex == 2 ? 64 : 46,
                      height: sizeIndex == 2 ? 36 : 26,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: <Color>[
                            Color(0xFF2E8B62),
                            Color(0xFF14532D),
                          ],
                        ),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(999),
                          bottom: Radius.circular(4),
                        ),
                      ),
                    ),
                    Container(
                      width: sizeIndex == 2 ? 88 : 64,
                      height: 5,
                      color: Colors.white,
                    ),
                  ],
                )
              : HamishIconView(
                  icon: HamishIcon.minaret,
                  size: sizeIndex == 2 ? 40 : 28,
                  color: Colors.white,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<String> lines = widget.previewFor(sizeIndex);
    final HomeWidgetDesignVariant variant = appearance.designVariant;
    final _VariantTheme theme = _variantTheme(variant);
    final bool photoBand = variant == HomeWidgetDesignVariant.brightPhoto ||
        variant == HomeWidgetDesignVariant.nabawi;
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
                    '${variant.labelAr} وبخط '
                    '${appearance.fontFamily.labelAr} بحجم '
                    '${appearance.fontSize.labelAr}: ${lines.join('، ')}'
                    '${widget.key == 'recitation' ? '، بصورة الشيخ واسمه' : ''}',
                child: ExcludeSemantics(
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      gradient: theme.gradient,
                      border: Border.all(color: theme.border, width: 1.4),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Stack(
                      children: <Widget>[
                        if (variant == HomeWidgetDesignVariant.kaaba)
                          PositionedDirectional(
                            end: 6,
                            bottom: 2,
                            child: HamishIconView(
                              icon: HamishIcon.kaaba,
                              size: sizeIndex == 2 ? 64 : 44,
                              color: theme.accent.withValues(alpha: 0.28),
                            ),
                          ),
                        if (variant == HomeWidgetDesignVariant.thuluthGold)
                          PositionedDirectional(
                            end: 10,
                            bottom: 0,
                            child: Text(
                              'اقرأ',
                              style: TextStyle(
                                fontFamily: AppFonts.katibeh,
                                fontSize: sizeIndex == 2 ? 56 : 40,
                                height: 1.1,
                                color: theme.accent.withValues(alpha: 0.3),
                              ),
                            ),
                          ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (photoBand) _photoBand(variant),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    if (variant ==
                                        HomeWidgetDesignVariant
                                            .glassDark) ...<Widget>[
                                      Container(
                                        height: 1.4,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: <Color>[
                                              Colors.white
                                                  .withValues(alpha: 0.75),
                                              Colors.white
                                                  .withValues(alpha: 0.08),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                    Row(
                                      children: <Widget>[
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
                                                color: theme.accent,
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
                                        if (sizeIndex != 0)
                                          Expanded(
                                            child: _PreviewLine(
                                              widget.name,
                                              style: TextStyle(
                                                fontFamily: appearance
                                                    .fontFamily.flutterFamily,
                                                fontSize: 15 *
                                                    appearance.fontSize.scale,
                                                fontWeight: FontWeight.w800,
                                                color: theme.ink,
                                              ),
                                            ),
                                          )
                                        else
                                          const Spacer(),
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
                                                color: theme.accent,
                                              ),
                                              strutStyle:
                                                  AppFonts.ruqaaNameStrut(15),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    for (int i = 0; i < lines.length; i++)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 2),
                                        child: _PreviewLine(
                                          lines[i],
                                          style: TextStyle(
                                            // المعاينة بخط الودجتات
                                            // وحجمه المختارين في
                                            // الإعدادات كما سيظهران
                                            // على الشاشة الرئيسية.
                                            fontFamily: appearance
                                                .fontFamily.flutterFamily,
                                            fontSize:
                                                (sizeIndex == 2 ? 18 : 16) *
                                                    appearance.fontSize.scale,
                                            height: 1.4,
                                            fontWeight: FontWeight.w800,
                                            color: i == 0
                                                ? theme.ink
                                                : theme.muted,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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
