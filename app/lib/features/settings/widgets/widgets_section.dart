import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/home_widgets/home_widget_appearance.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/core/widgets/number_text.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/settings/deferred_load.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// قسم عناصر الشاشة الرئيسية: أحد عشر ودجتاً واضحة أول نظرة بمرجع
/// داوِم للودجت، وقوة محتوى مرجع أنصت (مواقيت بعدّ تنازلي وآية
/// اليوم وسور في متناول لمسة) بهوية هامش المصحف الأصلية.
///
/// كل ودجت بكل أحجامه ٢×٢ و٤×٢ و٤×٤ ومحتواه المكتوب لكل
/// مقاس ومعاينة حية للمقاس المختار بتصميمه النهائي نفسه
/// كما في صور حازم وكما يرسمه العارض الأصلي: معلومة بطل
/// واحدة بأرقام عربية مشرقية لا تنعكس، وخطوط الصور
/// بأدوارها المتناغمة، وبابه الذي يفتحه عند لمسه على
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
      small: 'صورة مسجد مشرقة ووقتها زجاجياً وأسفل أبيض بعدّها التنازلي',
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
      icon: HamishIcon.today,
      name: 'اليوم والصلاة: دائرية زجاجية',
      door: 'يفتح باب المواقيت والقبلة',
      small: 'الوقت الآن واليوم وحلقة المتبقي على الصلاة القادمة',
      medium: 'الوقت واليوم والتاريخان وحلقة وشريط المتبقي على القادمة',
      large: 'الوقت واليوم والتاريخان والمتبقي والصلاة التي بعدها ومدينتك',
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
      small: 'يوم الأسبوع بحبة حمراء ورقم اليوم ضخماً والشهر والهجري',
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
      small: 'ذكر اليوم داخل نقاط برتقالية وعدّك الحالي كبيراً',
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
      icon: HamishIcon.bookmark,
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
      icon: HamishIcon.compass,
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
          const SizedBox(height: 4),
          Text(
            'هامش المصحف',
            maxLines: 1,
            softWrap: false,
            strutStyle: const StrutStyle(
              fontFamily: 'ArefRuqaa',
              height: 1.75,
              forceStrutHeight: true,
            ),
            style: TextStyle(
              fontFamily: 'ArefRuqaa',
              fontSize: 15,
              height: 1.75,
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
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        'خمسة تصاميم لكل ودجت، اختر بنظرة واحدة '
                        'فتتغير المعاينة فوراً. يطبق اختيارك هنا '
                        'على ودجتاتك كلها، ولكل ودجت مضاف '
                        'اختيار خاص من شاشة إعداده على شاشتك '
                        'الرئيسية.',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          height: 1.65,
                          fontWeight: FontWeight.w600,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ),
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
/// أزرق الصورة الأولى وأحمر دقائق الصورة الثانية وذهب
/// الثلث، بقيم العارض الأصلي نفسها.
const Color _previewBlue = Color(0xFF1D6FC9);
const Color _previewRed = Color(0xFFE83B30);
const Color _previewGold = Color(0xFFE3C578);
const Color _previewOrange = Color(0xFFF2994A);
const Color _previewTeal = Color(0xFF2ECC8F);
const Color _previewPillRed = Color(0xFFF26D6D);

class _VariantTheme {
  const _VariantTheme({
    required this.gradient,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.heroAccent,
    required this.border,
  });

  final LinearGradient gradient;
  final Color ink;
  final Color muted;
  final Color accent;

  /// لون دقائق الوقت البطل والصلاة القادمة: أحمر في
  /// الزجاجي الداكن كما في الصورة الثانية، وأزرق في
  /// الفاتحين، وذهبي في الثلث والكعبة.
  final Color heroAccent;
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
          heroAccent: _previewRed,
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
          accent: _previewBlue,
          heroAccent: _previewBlue,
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
          accent: _previewGold,
          heroAccent: _previewGold,
          border: Color(0x5AE3C578),
        ),
      HomeWidgetDesignVariant.nabawi => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[Color(0xFFEAF4EE), Color(0xFFF7FBF8)],
          ),
          ink: Color(0xFF141A22),
          muted: Color(0xFF5A6B7A),
          accent: Color(0xFF1D7A4F),
          heroAccent: _previewBlue,
          border: Color(0x331D7A4F),
        ),
      HomeWidgetDesignVariant.kaaba => const _VariantTheme(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: <Color>[Color(0xFF060910), Color(0xFF0D1622)],
          ),
          ink: Colors.white,
          muted: Color(0xFFA9BCCB),
          accent: _previewGold,
          heroAccent: _previewGold,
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
                  height: 84,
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
/// رسم مصغر من التصميم النهائي نفسه يميز كل متغير
/// بنظرة واحدة: وقت ضخم أبيض ودقائقه حمراء في الزجاجي،
/// ووقت زجاجي فوق مسجد وعدّ أزرق في المشرق، واقرأ
/// بثلث ذهبي، وقبة نبوية وعدّ أزرق، وكعبة بحزامها
/// الذهبي ووقتها. أرقامه مشرقية معزولة بلا انعكاس.
class _VariantMiniArt extends StatelessWidget {
  const _VariantMiniArt({required this.variant, required this.theme});

  final HomeWidgetDesignVariant variant;
  final _VariantTheme theme;

  Widget _countdown() {
    return const Padding(
      padding: EdgeInsets.fromLTRB(6, 5, 6, 7),
      child: const _PreviewLine(
        'المغرب بعد ساعة و٢٠ دقيقة',
        style: const TextStyle(
          fontFamily: AppFonts.almarai,
          fontSize: 11,
          height: 1.3,
          fontWeight: FontWeight.w800,
          color: _previewBlue,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return switch (variant) {
      HomeWidgetDesignVariant.glassDark => Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const _HeroTime(
                time: '٥:٢٠',
                fontFamily: AppFonts.oswald,
                fallback: const <String>[AppFonts.cairo, AppFonts.almarai],
                fontSize: 34,
                ink: Colors.white,
                accent: _previewRed,
                glass: true,
              ),
              _PreviewLine(
                'الجمعة · ٢٣ رجب ١٤٤٨هـ',
                style: TextStyle(
                  fontFamily: AppFonts.almarai,
                  fontSize: 10,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: theme.muted,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                height: 4,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 0.62,
                  child: ColoredBox(color: _previewTeal),
                ),
              ),
            ],
          ),
        ),
      HomeWidgetDesignVariant.brightPhoto => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  CustomPaint(painter: _ScenePainter(_PreviewScene.mosque)),
                  Center(
                    child: _HeroTime(
                      time: '٥:٤٨',
                      fontFamily: AppFonts.poppins,
                      fallback: <String>[
                        AppFonts.plexArabic,
                        AppFonts.almarai,
                      ],
                      fontSize: 30,
                      ink: Colors.white,
                      accent: Colors.white,
                      glass: true,
                    ),
                  ),
                ],
              ),
            ),
            _countdown(),
          ],
        ),
      HomeWidgetDesignVariant.thuluthGold => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              'اقرأ',
              style: TextStyle(
                fontFamily: AppFonts.katibeh,
                fontSize: 27,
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
            const SizedBox(height: 4),
            _PreviewLine(
              'الجمعة · ٢٣ رجب',
              style: TextStyle(
                fontFamily: AppFonts.katibeh,
                fontSize: 13,
                height: 1.2,
                color: theme.muted,
              ),
            ),
          ],
        ),
      HomeWidgetDesignVariant.nabawi => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Expanded(
              child: CustomPaint(
                painter: _ScenePainter(_PreviewScene.nabawi),
              ),
            ),
            _countdown(),
          ],
        ),
      HomeWidgetDesignVariant.kaaba => const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: CustomPaint(
                painter: _ScenePainter(_PreviewScene.kaaba),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(6, 3, 6, 5),
              child: _HeroTime(
                time: '٥:٤٨',
                fontFamily: AppFonts.oswald,
                fallback: <String>[AppFonts.cairo, AppFonts.almarai],
                fontSize: 20,
                ink: Colors.white,
                accent: _previewGold,
                glass: true,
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
                      // بوبينز وأوزوالد لا يرسمان عربياً،
                      // فاسمهما العربي بالمراعي بتناغم.
                      fontFamilyFallback: const <String>[
                        AppFonts.almarai,
                        AppFonts.plexArabic,
                      ],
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

/// سطر معاينة عربي كامل بلا نقاط قص وبلا انعكاس: يصغر
/// لليسع عرضه فيظهر النص كله كما هو، وكل رقم أو وقت أو
/// تاريخ فيه يتحول للمشرقية ويعزل LTR وحده، فلا ينعكس
/// «٥:٤٨» ولا «٨/١» ولا «٧٥٪» داخل الجملة العربية أبداً.
class _PreviewLine extends StatelessWidget {
  const _PreviewLine(
    this.text, {
    required this.style,
    this.alignment = Alignment.center,
  });

  final String text;
  final TextStyle style;
  final AlignmentGeometry alignment;

  static final RegExp _numericRun = RegExp('[٠-٩]+(?:[:/.-][٠-٩]+)*[٪°]?');

  /// النص العربي كما هو، ومقاطعه الرقمية معزولة LTR.
  static String isolateNumbers(String value) {
    final String eastern = easternDigits(value);
    return eastern.replaceAllMapped(
      _numericRun,
      (Match match) => NumberText.isolate(match.group(0)!),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Padding(
        // حشوة عمودية حتى لا يقص صعود كاتبه الثلث ونزوله
        // عند حدود صندوق السطر.
        padding: EdgeInsets.symmetric(
          vertical:
              (style.height ?? 1) > 1.5 ? (style.fontSize ?? 14) * 0.3 : 0,
        ),
        child: Text(
          isolateNumbers(text),
          maxLines: 1,
          softWrap: false,
          textDirection: TextDirection.rtl,
          style: style.copyWith(
            fontFamilyFallback: <String>[
              ...?style.fontFamilyFallback,
              AppFonts.almarai,
              AppFonts.plexArabic,
              AppFonts.amiri,
              AppFonts.oswald,
            ],
          ),
        ),
      ),
    );
  }
}

/// آية أو ذكر ملتف كامل في مساحته: الخط يصغر مع المقاس
/// والنص يلتف بلا قص ولا نقاط، بأرقام مشرقية معزولة.
class _PreviewWrapped extends StatelessWidget {
  const _PreviewWrapped(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: (style.height ?? 1) > 1.5 ? (style.fontSize ?? 14) * 0.22 : 0,
      ),
      child: Text(
        _PreviewLine.isolateNumbers(text),
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: style.copyWith(
          fontFamilyFallback: <String>[
            ...?style.fontFamilyFallback,
            AppFonts.amiri,
            AppFonts.almarai,
          ],
        ),
      ),
    );
  }
}

/// وقت البطل كما في الصور: ساعات بلون الحبر ودقائق بلون
/// التمييز في الضخم المكثف، أو زجاجي أبيض رفيع فوق
/// الصورة. يرسم LTR معزولاً فلا ينعكس أبداً، وأرقامه
/// المشرقية بالاحتياطي المتناغم مع دور خطه لأن بوبينز
/// وأوزوالد لا يحملانها، ونقطتاه من خط الوقت نفسه.
class _HeroTime extends StatelessWidget {
  const _HeroTime({
    required this.time,
    required this.fontFamily,
    required this.fallback,
    required this.fontSize,
    required this.ink,
    required this.accent,
    this.glass = false,
  });

  final String time;
  final String fontFamily;
  final List<String> fallback;
  final double fontSize;
  final Color ink;
  final Color accent;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final String eastern = easternDigits(time);
    final int colon = eastern.indexOf(':');
    final String hours = colon > 0 ? eastern.substring(0, colon) : eastern;
    final String minutes = colon > 0 ? eastern.substring(colon) : '';
    TextStyle style(Color color) => TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fallback,
          fontSize: fontSize,
          height: 1.05,
          fontWeight: glass ? FontWeight.w300 : FontWeight.w800,
          color: color,
          fontFeatures: const <FontFeature>[
            FontFeature.tabularFigures(),
          ],
          shadows: glass
              ? const <Shadow>[
                  Shadow(
                    color: Color(0x66000000),
                    blurRadius: 10,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: hours, style: style(ink)),
              if (minutes.isNotEmpty)
                TextSpan(text: minutes, style: style(accent)),
            ],
          ),
          maxLines: 1,
          softWrap: false,
          textDirection: TextDirection.ltr,
        ),
      ),
    );
  }
}

/// حلقة تقدم الورد والذكر: قوسها بقدر النسبة وعددها
/// البطل في وسطها بأرقام مشرقية معزولة.
class _PreviewRing extends StatelessWidget {
  const _PreviewRing({
    required this.fraction,
    required this.center,
    required this.centerStyle,
    required this.trackColor,
    required this.arcColor,
    this.caption,
    this.captionStyle,
    this.dotted = false,
    this.sizeFraction = 0.52,
  });

  final double fraction;
  final String center;
  final TextStyle centerStyle;
  final Color trackColor;
  final Color arcColor;
  final String? caption;
  final TextStyle? captionStyle;

  /// نقاط دائرية كما في صورة الذكر، بدل القوس المصمت.
  final bool dotted;
  final double sizeFraction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double side = math.min(
          constraints.maxWidth * sizeFraction,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : constraints.maxWidth * sizeFraction,
        );
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: CustomPaint(
              painter: _RingPainter(
                fraction: fraction.clamp(0, 1),
                trackColor: trackColor,
                arcColor: arcColor,
                dotted: dotted,
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(side * 0.1),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: NumberText(center, style: centerStyle),
                        ),
                        if (caption != null && captionStyle != null)
                          _PreviewLine(caption!, style: captionStyle!),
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

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.fraction,
    required this.trackColor,
    required this.arcColor,
    this.dotted = false,
  });

  final double fraction;
  final Color trackColor;
  final Color arcColor;
  final bool dotted;

  @override
  void paint(Canvas canvas, Size size) {
    if (dotted) {
      const int dots = 40;
      final Offset center = Offset(size.width / 2, size.height / 2);
      final double radius = size.width / 2 - size.width * 0.035;
      final double dotRadius = math.max(1.8, size.width * 0.028);
      for (int i = 0; i < dots; i++) {
        final double angle = -math.pi / 2 + i / dots * math.pi * 2;
        final bool filled = i / dots < fraction;
        canvas.drawCircle(
          center + Offset(math.cos(angle), math.sin(angle)) * radius,
          filled ? dotRadius : dotRadius * 0.72,
          Paint()..color = filled ? arcColor : trackColor,
        );
      }
      return;
    }
    final double stroke = math.max(3, size.width * 0.045);
    final Rect rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final Paint track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (fraction > 0) {
      final Paint arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = arcColor;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        fraction * math.pi * 2,
        false,
        arc,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      fraction != oldDelegate.fraction ||
      trackColor != oldDelegate.trackColor ||
      arcColor != oldDelegate.arcColor ||
      dotted != oldDelegate.dotted;
}

/// بوصلة القبلة: دائرة هادئة وعلامات اتجاهاتها الأربع
/// وإبرتها بدرجة القبلة، والشمال مكتوب فوقها.
class _PreviewCompass extends StatelessWidget {
  const _PreviewCompass({
    required this.degrees,
    required this.ringColor,
    required this.needleColor,
    required this.mutedColor,
    required this.labelStyle,
  });

  final double degrees;
  final Color ringColor;
  final Color needleColor;
  final Color mutedColor;
  final TextStyle labelStyle;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double side = math.min(
          constraints.maxWidth * 0.62,
          constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : constraints.maxWidth * 0.62,
        );
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CompassPainter(
                      degrees: degrees,
                      ringColor: ringColor,
                      needleColor: needleColor,
                      mutedColor: mutedColor,
                    ),
                  ),
                ),
                Positioned(
                  top: side * 0.04,
                  left: 0,
                  right: 0,
                  child: _PreviewLine('ش', style: labelStyle),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter({
    required this.degrees,
    required this.ringColor,
    required this.needleColor,
    required this.mutedColor,
  });

  final double degrees;
  final Color ringColor;
  final Color needleColor;
  final Color mutedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width / 2;
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, radius * 0.045)
      ..color = ringColor;
    canvas.drawCircle(center, radius - ring.strokeWidth, ring);
    final Paint tick = Paint()
      ..strokeWidth = math.max(1.4, radius * 0.04)
      ..strokeCap = StrokeCap.round
      ..color = mutedColor;
    for (int i = 0; i < 4; i++) {
      final double angle = i * math.pi / 2 - math.pi / 2;
      final Offset direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * radius * 0.86,
        center + direction * radius * 1.0,
        tick,
      );
    }
    final double angle = (degrees - 90) * math.pi / 180;
    final Paint needle = Paint()
      ..strokeWidth = math.max(3, radius * 0.09)
      ..strokeCap = StrokeCap.round
      ..color = needleColor;
    canvas.drawLine(
      center,
      center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.78,
      needle,
    );
    canvas.drawCircle(
      center,
      math.max(3, radius * 0.09),
      Paint()..color = needleColor,
    );
  }

  @override
  bool shouldRepaint(_CompassPainter oldDelegate) =>
      degrees != oldDelegate.degrees ||
      ringColor != oldDelegate.ringColor ||
      needleColor != oldDelegate.needleColor ||
      mutedColor != oldDelegate.mutedColor;
}

/// مشهد صورة المعاينة كما في صور حازم: مسجد أبيض مشرق
/// بقباب ومآذن ونخيل وبركة، أو قبة نبوية خضراء بمظلاتها،
/// أو كعبة كاملة بحزامها الذهبي، أو كسوة داكنة بحزامها،
/// أو ليل رمضاني بهلاله. رسم نظيف بلا قص ولا تراكب نص.
enum _PreviewScene { mosque, nabawi, kaaba, kiswah, night }

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene);

  final _PreviewScene scene;

  void _sky(Canvas canvas, Size size, List<Color> colors) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
  }

  void _dome(Canvas canvas, double cx, double baseY, double r, Color color) {
    final Paint paint = Paint()..color = color;
    final Path path = Path()
      ..moveTo(cx - r, baseY)
      ..quadraticBezierTo(cx - r, baseY - r * 1.25, cx, baseY - r * 1.55)
      ..quadraticBezierTo(cx + r, baseY - r * 1.25, cx + r, baseY)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      Offset(cx, baseY - r * 1.62),
      math.max(1.6, r * 0.09),
      Paint()..color = _previewGold,
    );
  }

  void _minaret(
    Canvas canvas,
    double x,
    double baseY,
    double height,
    double width,
    Color color,
    Color tip,
  ) {
    final Paint paint = Paint()..color = color;
    canvas.drawRect(
      Rect.fromLTWH(x - width / 2, baseY - height, width, height),
      paint,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        x - width * 0.85,
        baseY - height * 0.78,
        width * 1.7,
        height * 0.045,
      ),
      paint,
    );
    final Path cone = Path()
      ..moveTo(x - width * 0.8, baseY - height)
      ..lineTo(x, baseY - height * 1.16)
      ..lineTo(x + width * 0.8, baseY - height)
      ..close();
    canvas.drawPath(cone, Paint()..color = tip);
  }

  void _arch(
    Canvas canvas,
    double cx,
    double baseY,
    double width,
    double height,
    Color color,
  ) {
    final Path path = Path()
      ..moveTo(cx - width / 2, baseY)
      ..lineTo(cx - width / 2, baseY - height * 0.62)
      ..quadraticBezierTo(
        cx - width / 2,
        baseY - height,
        cx,
        baseY - height,
      )
      ..quadraticBezierTo(
        cx + width / 2,
        baseY - height,
        cx + width / 2,
        baseY - height * 0.62,
      )
      ..lineTo(cx + width / 2, baseY)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _palm(Canvas canvas, double x, double baseY, double height, bool flip) {
    final Paint trunk = Paint()
      ..color = const Color(0xFF5A4632)
      ..strokeWidth = math.max(2, height * 0.045)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final double topX = x + (flip ? -height * 0.12 : height * 0.12);
    final double topY = baseY - height;
    canvas.drawLine(Offset(x, baseY), Offset(topX, topY), trunk);
    final Paint frond = Paint()
      ..color = const Color(0xFF2E7D52)
      ..strokeWidth = math.max(1.8, height * 0.035)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final double dx in <double>[-0.42, -0.22, 0, 0.22, 0.42]) {
      final Path path = Path()
        ..moveTo(topX, topY)
        ..quadraticBezierTo(
          topX + dx * height * 0.8,
          topY - height * 0.22,
          topX + dx * height,
          topY + height * 0.08,
        );
      canvas.drawPath(path, frond);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    switch (scene) {
      case _PreviewScene.mosque:
        _sky(canvas, size, const <Color>[
          Color(0xFF2F6FAE),
          Color(0xFF7FB2D9),
          Color(0xFFF6D6A8),
        ]);
        canvas.drawCircle(
          Offset(w * 0.86, h * 0.2),
          h * 0.13,
          Paint()..color = Colors.white.withValues(alpha: 0.55),
        );
        final double groundY = h * 0.86;
        // بركة عاكسة أسفل المسجد كما في الصورة.
        canvas.drawRect(
          Rect.fromLTWH(0, groundY, w, h - groundY),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[Color(0xFF9CC3DE), Color(0xFF4E7FA6)],
            ).createShader(Rect.fromLTWH(0, groundY, w, h - groundY)),
        );
        for (int i = 0; i < 3; i++) {
          final double y = groundY + (h - groundY) * (0.3 + i * 0.25);
          canvas.drawLine(
            Offset(w * (0.3 + i * 0.05), y),
            Offset(w * (0.7 - i * 0.05), y),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.5)
              ..strokeWidth = math.max(1.4, h * 0.014)
              ..strokeCap = StrokeCap.round,
          );
        }
        const Color white = Color(0xFFFFFDF6);
        _minaret(canvas, w * 0.18, groundY, h * 0.56, math.max(4, w * 0.02),
            white, const Color(0xFF2E7D8F));
        _minaret(canvas, w * 0.82, groundY, h * 0.56, math.max(4, w * 0.02),
            white, const Color(0xFF2E7D8F));
        canvas.drawRect(
          Rect.fromLTWH(w * 0.29, groundY - h * 0.28, w * 0.42, h * 0.28),
          Paint()..color = white,
        );
        _dome(canvas, w * 0.5, groundY - h * 0.28, h * 0.19, white);
        _dome(canvas, w * 0.37, groundY - h * 0.28, h * 0.11, white);
        _dome(canvas, w * 0.63, groundY - h * 0.28, h * 0.11, white);
        _arch(canvas, w * 0.5, groundY, w * 0.07, h * 0.18,
            const Color(0xFF31556B));
        _arch(canvas, w * 0.4, groundY, w * 0.04, h * 0.12,
            const Color(0xFF7FA8BF));
        _arch(canvas, w * 0.6, groundY, w * 0.04, h * 0.12,
            const Color(0xFF7FA8BF));
        _palm(canvas, w * 0.07, groundY, h * 0.44, false);
        _palm(canvas, w * 0.93, groundY, h * 0.44, true);
      case _PreviewScene.nabawi:
        _sky(canvas, size, const <Color>[
          Color(0xFFBFD9EE),
          Color(0xFFF2F6FA),
        ]);
        final double groundY = h * 0.88;
        canvas.drawRect(
          Rect.fromLTWH(0, groundY, w, h - groundY),
          Paint()..color = const Color(0xFFDCE8EF),
        );
        _minaret(canvas, w * 0.15, groundY, h * 0.58, math.max(4, w * 0.02),
            Colors.white, const Color(0xFF1D7A4F));
        _minaret(canvas, w * 0.87, groundY, h * 0.58, math.max(4, w * 0.02),
            Colors.white, const Color(0xFF1D7A4F));
        canvas.drawRect(
          Rect.fromLTWH(w * 0.25, groundY - h * 0.24, w * 0.5, h * 0.24),
          Paint()..color = Colors.white,
        );
        _dome(canvas, w * 0.58, groundY - h * 0.24, h * 0.2,
            const Color(0xFF1E7A4C));
        _dome(canvas, w * 0.37, groundY - h * 0.24, h * 0.11, Colors.white);
        for (final double cx in <double>[0.3, 0.5, 0.7]) {
          _arch(canvas, w * cx, groundY, w * 0.055, h * 0.16,
              const Color(0xFF9DB8C4));
        }
        // مظلات الساحة أمام المسجد.
        for (final double cx in <double>[0.24, 0.5, 0.76]) {
          final double topY = groundY - h * 0.1;
          canvas.drawLine(
            Offset(w * cx, groundY),
            Offset(w * cx, topY),
            Paint()
              ..color = const Color(0xFF8A9BA6)
              ..strokeWidth = math.max(1.6, h * 0.016),
          );
          final Path umbrella = Path()
            ..moveTo(w * cx - w * 0.11, topY)
            ..quadraticBezierTo(
              w * cx,
              topY - h * 0.13,
              w * cx + w * 0.11,
              topY,
            )
            ..close();
          canvas.drawPath(
            umbrella,
            Paint()..color = const Color(0xFFF3E9D2),
          );
        }
      case _PreviewScene.kaaba:
        _sky(canvas, size, const <Color>[
          Color(0xFF2A3442),
          Color(0xFF10151D),
        ]);
        final double groundY = h * 0.9;
        canvas.drawRect(
          Rect.fromLTWH(0, groundY, w, h - groundY),
          Paint()..color = const Color(0xFF1A212C),
        );
        final double cubeW = math.min(w * 0.3, h * 1.15);
        final double cubeH = h * 0.62;
        final double left = w * 0.5 - cubeW * 0.62;
        final double top = groundY - cubeH;
        final double depth = cubeW * 0.34;
        // الوجه الجانبي والسطح بمنظور هادئ، والكعبة كاملة.
        final Path side = Path()
          ..moveTo(left + cubeW, top)
          ..lineTo(left + cubeW + depth, top - cubeH * 0.14)
          ..lineTo(left + cubeW + depth, groundY - cubeH * 0.14)
          ..lineTo(left + cubeW, groundY)
          ..close();
        canvas.drawPath(side, Paint()..color = const Color(0xFF17171C));
        final Path roof = Path()
          ..moveTo(left, top)
          ..lineTo(left + depth, top - cubeH * 0.14)
          ..lineTo(left + cubeW + depth, top - cubeH * 0.14)
          ..lineTo(left + cubeW, top)
          ..close();
        canvas.drawPath(roof, Paint()..color = const Color(0xFF23232B));
        canvas.drawRect(
          Rect.fromLTWH(left, top, cubeW, cubeH),
          Paint()..color = const Color(0xFF0A0A0C),
        );
        final double bandY = top + cubeH * 0.18;
        final double bandH = cubeH * 0.15;
        canvas.drawRect(
          Rect.fromLTWH(left, bandY, cubeW, bandH),
          Paint()..color = _previewGold,
        );
        final Path sideBand = Path()
          ..moveTo(left + cubeW, bandY)
          ..lineTo(left + cubeW + depth, bandY - cubeH * 0.14)
          ..lineTo(
            left + cubeW + depth,
            bandY - cubeH * 0.14 + bandH,
          )
          ..lineTo(left + cubeW, bandY + bandH)
          ..close();
        canvas.drawPath(sideBand, Paint()..color = const Color(0xFFC9A44E));
        canvas.drawRect(
          Rect.fromLTWH(
            left + cubeW * 0.62,
            groundY - cubeH * 0.34,
            cubeW * 0.16,
            cubeH * 0.34,
          ),
          Paint()..color = _previewGold,
        );
      case _PreviewScene.kiswah:
        _sky(canvas, size, const <Color>[
          Color(0xFF050814),
          Color(0xFF0A1E3D),
        ]);
        for (int i = 1; i < 6; i++) {
          canvas.drawLine(
            Offset(w * i / 6, 0),
            Offset(w * i / 6, h),
            Paint()
              ..color = Colors.white.withValues(alpha: 0.05)
              ..strokeWidth = math.max(2, w * 0.01),
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(0, h * 0.16, w, h * 0.17),
          Paint()..color = _previewGold.withValues(alpha: 0.92),
        );
        for (int i = 0; i < 9; i++) {
          final double cx = w * (0.08 + i * 0.105);
          final double cy = h * 0.245;
          final double r = h * 0.045;
          final Path diamond = Path()
            ..moveTo(cx, cy - r)
            ..lineTo(cx + r, cy)
            ..lineTo(cx, cy + r)
            ..lineTo(cx - r, cy)
            ..close();
          canvas.drawPath(
            diamond,
            Paint()..color = const Color(0xFF7A5E1E),
          );
        }
      case _PreviewScene.night:
        _sky(canvas, size, const <Color>[
          Color(0xFF07131F),
          Color(0xFF12314D),
        ]);
        for (int i = 0; i < 14; i++) {
          final double x = w * ((i * 37 % 100) / 100);
          final double y = h * ((i * 23 % 55) / 100);
          canvas.drawCircle(
            Offset(x, y),
            math.max(1.2, h * 0.012),
            Paint()..color = Colors.white.withValues(alpha: 0.75),
          );
        }
        final Offset moon = Offset(w * 0.82, h * 0.28);
        canvas.drawCircle(
          moon,
          h * 0.17,
          Paint()..color = _previewGold,
        );
        canvas.drawCircle(
          moon + Offset(h * 0.09, -h * 0.05),
          h * 0.15,
          Paint()..color = const Color(0xFF0B2239),
        );
        final double groundY = h;
        const Color silhouette = Color(0xFF04101C);
        _minaret(canvas, w * 0.14, groundY, h * 0.55, w * 0.03, silhouette,
            silhouette);
        canvas.drawRect(
          Rect.fromLTWH(w * 0.24, groundY - h * 0.24, w * 0.5, h * 0.24),
          Paint()..color = silhouette,
        );
        _dome(canvas, w * 0.49, groundY - h * 0.24, h * 0.14, silhouette);
        for (final double cx in <double>[0.36, 0.49, 0.62]) {
          _arch(canvas, w * cx, groundY, w * 0.045, h * 0.13, _previewGold);
        }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter oldDelegate) => scene != oldDelegate.scene;
}

/// معاينة الودجت بالمقاس ومتغير التصميم المختارين،
/// بتصميمه النهائي نفسه كما في صور حازم وكما يرسمه
/// العارض الأصلي على الشاشة الرئيسية: لكل ودجت معلومة
/// بطل واحدة وهدفه المختلف، وخمسة تصاميم تتبدل عليها
/// كلها بلا حذف، وخطوط الصور بأدوارها المتناغمة
/// ([HomeWidgetFontRoles]) وحجمها المختار، وعربية كاملة
/// RTL بأرقام مشرقية في كل وقت وتاريخ وعدد بلا انعكاس
/// ولا إنجليزي. أرقام المعاينة نموذجية موسومة «معاينة»
/// في بطاقتها، بقيم عارض الودجت الأصلي النموذجية نفسها.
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

  static const String _weekday = 'الجمعة';
  static const String _hijri = '٢٣ رجب ١٤٤٨هـ';
  static const String _gregorian = '١ يناير ٢٠٢٧';
  static const List<(String, String)> _prayerRow = <(String, String)>[
    ('الفجر', '٥:١٢'),
    ('الشروق', '٦:٣١'),
    ('الظهر', '١٢:٠٥'),
    ('العصر', '٣:٢٤'),
    ('المغرب', '٥:٤٨'),
    ('العشاء', '٧:٠٩'),
  ];

  @override
  Widget build(BuildContext context) {
    final List<String> lines = widget.previewFor(sizeIndex);
    final HomeWidgetDesignVariant variant = appearance.designVariant;
    final _VariantTheme theme = _variantTheme(variant);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = switch (sizeIndex) {
          0 => constraints.maxWidth * 0.52,
          _ => constraints.maxWidth,
        };
        final double height = sizeIndex == 1 ? width / 1.85 : width;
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
                      borderRadius: BorderRadius.circular(width * 0.09),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: _content(width, height, theme),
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

  Widget _content(double w, double h, _VariantTheme theme) {
    final HomeWidgetFontRoles roles =
        HomeWidgetFontRoles(appearance.fontFamily);
    // حجم الخط المختار يكبر النص ويصغره بلا فيض: نمو
    // مخفف كما يلائم العارض الأصلي خطه لعرض الودجت،
    // فلا يقص شيء عند أكبر حجم ولا يختفي عند أصغره.
    final double scale = 1 + (appearance.fontSize.scale - 1) * 0.55;
    final bool dark = appearance.designVariant.isDark;
    final bool roomy = sizeIndex != 0;
    final double pad = math.max(10, w * 0.055);
    // وحدة النص: المقاس العريض ارتفاعه نصف عرضه، فتصغر
    // الأسطر بتناسبه حتى لا يفيض شيء، والبطل يبقى بعرضه.
    final double tu = sizeIndex == 1 ? w * 0.7 : w;

    TextStyle arabic(double fraction, Color color) => TextStyle(
          fontFamily: roles.arabic,
          fontSize: tu * fraction * scale,
          height: 1.35,
          fontWeight: FontWeight.w800,
          color: color,
        );
    TextStyle display(double fraction, Color color) => TextStyle(
          fontFamily: roles.display,
          fontSize: tu * fraction * scale,
          // كاتبه الثلث صعوده ونزوله أوسع من سطره، فارتفاع
          // أوسع حتى لا يقص حرف من الجمعة أو الآية.
          height: 1.85,
          fontWeight: FontWeight.w700,
          color: color,
        );
    TextStyle ayah(double fraction, Color color) => TextStyle(
          fontFamily: roles.ayah,
          fontSize: tu * fraction * scale,
          height: 1.6,
          fontWeight: FontWeight.w700,
          color: color,
        );

    Widget datePair() => Row(
          children: <Widget>[
            Expanded(
              child: _PreviewLine(
                _hijri,
                style: arabic(0.042, theme.muted),
                alignment: AlignmentDirectional.centerStart,
              ),
            ),
            Expanded(
              child: _PreviewLine(
                _gregorian,
                style: arabic(0.042, theme.muted),
                alignment: AlignmentDirectional.centerEnd,
              ),
            ),
          ],
        );

    Widget prayerRow() => Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(height: 1, color: theme.border),
            SizedBox(height: h * 0.03),
            Row(
              children: <Widget>[
                for (final (String name, String time) in _prayerRow)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _PreviewLine(
                          name,
                          style: arabic(
                            0.038,
                            name == 'المغرب' ? theme.heroAccent : theme.muted,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: NumberText(
                            time,
                            style: TextStyle(
                              fontFamily: roles.heroCondensed,
                              fontFamilyFallback: roles.heroCondensedFallback,
                              fontSize: tu * 0.058 * scale,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                              color: name == 'المغرب'
                                  ? theme.heroAccent
                                  : theme.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );

    /// مشهد الودجت بحسب التصميم المختار: هويته في
    /// الزجاجي الداكن والمشرق، وقبة نبوية في النبوي،
    /// وكعبة كاملة في الكعبة، وكسوة ذهبية في الثلث،
    /// فتظهر التصاميم الخمسة على المعاينة نفسها.
    _PreviewScene sceneFor(_PreviewScene identity) =>
        switch (appearance.designVariant) {
          HomeWidgetDesignVariant.kaaba => _PreviewScene.kaaba,
          HomeWidgetDesignVariant.nabawi => _PreviewScene.nabawi,
          HomeWidgetDesignVariant.thuluthGold => _PreviewScene.kiswah,
          HomeWidgetDesignVariant.brightPhoto =>
            identity == _PreviewScene.night ? _PreviewScene.mosque : identity,
          HomeWidgetDesignVariant.glassDark => identity,
        };

    /// أسفل بطاقة الصورة أبيض نظيف في التصميم النهائي
    /// كما في الصورة، ويتبع التصميم المختار في غيره.
    final _VariantTheme photoBottom =
        appearance.designVariant == HomeWidgetDesignVariant.glassDark
            ? _variantTheme(HomeWidgetDesignVariant.brightPhoto)
            : theme;
    final bool photoBottomDark =
        appearance.designVariant == HomeWidgetDesignVariant.thuluthGold ||
            appearance.designVariant == HomeWidgetDesignVariant.kaaba;

    /// شريط صورة الودجت بمشهده الكامل وفوقه محتواه
    /// الزجاجي، بلا قص ولا تراكب على النص.
    Widget photoBand(
      double fraction,
      _PreviewScene identity, {
      Widget? overlay,
      Alignment overlayAlignment = Alignment.center,
    }) {
      return SizedBox(
        height: h * fraction,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // الصورة المرخصة نفسها كما في العارض الأصلي،
            // لا رسماً شكلياً، فالمعاينة كما تظهر فعلاً.
            switch (sceneFor(identity)) {
              _PreviewScene.mosque => Image.asset(
                  'assets/widget-images/nabawi_umbrellas_bright.jpg',
                  fit: BoxFit.cover,
                ),
              _PreviewScene.nabawi => Image.asset(
                  'assets/widget-images/nabawi_wide_cc0.jpg',
                  fit: BoxFit.cover,
                ),
              _PreviewScene.kaaba => Image.asset(
                  'assets/widget-images/kaaba_full_day.jpg',
                  fit: BoxFit.cover,
                ),
              _PreviewScene.kiswah ||
              _PreviewScene.night =>
                CustomPaint(painter: _ScenePainter(sceneFor(identity))),
            },
            if (overlay != null)
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0x59000000),
                      Color(0x00000000),
                    ],
                    stops: <double>[0, 0.65],
                  ),
                ),
              ),
            if (overlay != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad),
                child: Align(alignment: overlayAlignment, child: overlay),
              ),
          ],
        ),
      );
    }

    Widget body(List<Widget> children, {_VariantTheme? background}) {
      final Widget content = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: pad,
          vertical: pad * 0.6,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
      if (background == null) {
        return content;
      }
      return DecoratedBox(
        decoration: BoxDecoration(gradient: background.gradient),
        child: content,
      );
    }

    Widget pill(String text, Color background, Color foreground) {
      return Center(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: w * 0.07,
            vertical: h * 0.02,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
          ),
          child: _PreviewLine(text, style: arabic(0.052, foreground)),
        ),
      );
    }

    switch (widget.key) {
      case 'prayer':
        // مواقيت اليوم كما في الصورة: وقت بطل ضخم أبيض
        // ودقائقه حمراء واليوم ثلثاً صغيراً بجانبه،
        // وتاريخان، وصف مواقيت مرتب القادمة فيه حمراء.
        return body(<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _PreviewLine(
                  'مواقيت الصلاة',
                  style: arabic(0.045, theme.muted),
                  alignment: AlignmentDirectional.centerStart,
                ),
              ),
              _PreviewLine(
                'أم درمان',
                style: arabic(0.045, theme.muted),
                alignment: AlignmentDirectional.centerEnd,
              ),
            ],
          ),
          Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                textDirection: TextDirection.ltr,
                children: <Widget>[
                  Flexible(
                    child: _HeroTime(
                      time: '٥:٤٨',
                      fontFamily: roles.heroCondensed,
                      fallback: roles.heroCondensedFallback,
                      fontSize: w * 0.21 * scale,
                      ink: theme.ink,
                      accent: theme.heroAccent,
                    ),
                  ),
                  SizedBox(width: w * 0.03),
                  Flexible(
                    child: _PreviewLine(
                      _weekday,
                      style: display(0.07, theme.heroAccent),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (roomy) ...<Widget>[
            datePair(),
            SizedBox(height: h * 0.035),
            prayerRow(),
          ] else
            _PreviewLine(
              'المغرب بعد ساعة و٢٠ دقيقة',
              style: arabic(0.058, theme.heroAccent),
            ),
        ]);
      case 'prayer_card':
      case 'nabawi':
        // بطاقة مسجد مشرقة كما في الصورة: مشهد مسجد كامل
        // ووقت زجاجي رفيع وتاريخه فوقه، وأسفل أبيض نظيف
        // بخط عربي عريض أسود وأزرق.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            photoBand(
              0.54,
              widget.key == 'nabawi'
                  ? _PreviewScene.nabawi
                  : _PreviewScene.mosque,
              overlayAlignment: const Alignment(0, -0.45),
              overlay: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _HeroTime(
                    time: '٥:٤٨',
                    fontFamily: roles.heroThin,
                    fallback: roles.heroThinFallback,
                    fontSize: w * 0.165 * scale,
                    ink: Colors.white,
                    accent: Colors.white,
                    glass: true,
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: w * 0.03,
                      vertical: h * 0.012,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: _PreviewLine(
                      '$_hijri · $_gregorian',
                      style: arabic(0.042, Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: body(
                <Widget>[
                  const Spacer(),
                  _PreviewLine(
                    'الصلاة القادمة',
                    style: arabic(0.048, photoBottom.muted),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _PreviewLine(
                          'المغرب ',
                          style: arabic(0.064, photoBottom.ink),
                        ),
                        _PreviewLine(
                          'بعد ساعة و٢٠ دقيقة',
                          style: arabic(
                            0.064,
                            photoBottomDark ? photoBottom.accent : _previewBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (roomy)
                    _PreviewLine(
                      'بعدها العشاء ٧:٠٩',
                      style: arabic(0.045, photoBottom.muted),
                    ),
                  const Spacer(),
                ],
                background: photoBottom,
              ),
            ),
          ],
        );
      case 'prayer_glass':
        // اليوم والصلاة زجاجية داكنة هادئة كما في الصورة:
        // وقت بطل واليوم بجانبه، وحلقة نقاط للمتبقي،
        // وحبة القادمة، وشريط تقدم أخضر أسفل.
        return body(<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _PreviewLine(
                  'أوقات الصلاة',
                  style: arabic(0.045, theme.muted),
                  alignment: AlignmentDirectional.centerStart,
                ),
              ),
              _PreviewLine(
                'أم درمان',
                style: arabic(0.045, theme.muted),
                alignment: AlignmentDirectional.centerEnd,
              ),
            ],
          ),
          Expanded(
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: 4,
                  child: _PreviewRing(
                    fraction: 0.62,
                    dotted: true,
                    sizeFraction: 0.98,
                    center: '٦٢٪',
                    centerStyle: TextStyle(
                      fontFamily: roles.heroCondensed,
                      fontFamilyFallback: roles.heroCondensedFallback,
                      fontSize: tu * 0.095 * scale,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: theme.ink,
                    ),
                    trackColor: theme.border,
                    arcColor: _previewTeal,
                    caption: 'المتبقي',
                    captionStyle: arabic(0.04, theme.muted),
                  ),
                ),
                SizedBox(width: w * 0.03),
                Expanded(
                  flex: 6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        children: <Widget>[
                          Flexible(
                            child: _HeroTime(
                              time: '٥:٢٠',
                              fontFamily: roles.heroCondensed,
                              fallback: roles.heroCondensedFallback,
                              fontSize: w * 0.16 * scale,
                              ink: theme.ink,
                              accent: theme.heroAccent,
                            ),
                          ),
                          SizedBox(width: w * 0.025),
                          Flexible(
                            child: _PreviewLine(
                              _weekday,
                              style: display(
                                0.065,
                                dark ? _previewGold : theme.heroAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      _PreviewLine(
                        '$_hijri · $_gregorian',
                        style: arabic(0.042, theme.muted),
                      ),
                      SizedBox(height: h * 0.025),
                      pill(
                        'المغرب بعد ٢٨ دقيقة',
                        dark
                            ? Colors.white.withValues(alpha: 0.14)
                            : _previewBlue.withValues(alpha: 0.12),
                        theme.ink,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: <Widget>[
              _PreviewLine(
                'المتبقي على المغرب',
                style: arabic(0.042, theme.muted),
              ),
              SizedBox(width: w * 0.03),
              Expanded(
                child: Container(
                  height: math.max(4, h * 0.025),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: theme.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: 0.62,
                    child: ColoredBox(color: _previewTeal),
                  ),
                ),
              ),
              SizedBox(width: w * 0.03),
              _PreviewLine('٦٢٪', style: arabic(0.042, _previewTeal)),
            ],
          ),
          if (sizeIndex == 2) ...<Widget>[
            SizedBox(height: h * 0.02),
            _PreviewLine(
              'بعدها العشاء ٧:٠٩ · أم درمان',
              style: arabic(0.045, theme.muted),
            ),
          ],
        ]);
      case 'date':
        // التاريخ كما في الصورة: حبة حمراء فيها اليوم،
        // ورقم يوم ضخم، والشهر تحته، والهجري ذهبياً.
        return body(<Widget>[
          pill(_weekday, _previewPillRed, Colors.white),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: NumberText(
                  '١',
                  style: TextStyle(
                    fontFamily: roles.heroCondensed,
                    fontFamilyFallback: roles.heroCondensedFallback,
                    fontSize: tu * 0.34 * scale,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    color: theme.ink,
                  ),
                ),
              ),
            ),
          ),
          _PreviewLine('يناير', style: arabic(0.07, theme.ink)),
          _PreviewLine(
            _hijri,
            style: arabic(0.05, dark ? _previewGold : theme.heroAccent),
          ),
          if (sizeIndex == 2) ...<Widget>[
            SizedBox(height: h * 0.02),
            _PreviewLine(
              'الصلاة القادمة: المغرب ٥:٤٨',
              style: arabic(0.045, theme.muted),
            ),
          ],
        ]);
      case 'wird':
        // ورد اليوم: نسبة بطل داخل قوس تقدم أخضر،
        // وسطر الإتمام، والسلسلة أسفل.
        return body(<Widget>[
          _PreviewLine(
            'ورد اليوم',
            style: arabic(0.048, theme.muted),
          ),
          SizedBox(height: h * 0.02),
          Expanded(
            child: _PreviewRing(
              fraction: 0.75,
              sizeFraction: 0.82,
              center: '٧٥٪',
              centerStyle: TextStyle(
                fontFamily: roles.heroCondensed,
                fontFamilyFallback: roles.heroCondensedFallback,
                fontSize: tu * 0.16 * scale,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: theme.ink,
              ),
              trackColor: theme.border,
              arcColor: _previewTeal,
              caption: 'من ورد اليوم',
              captionStyle: arabic(0.045, theme.muted),
            ),
          ),
          _PreviewLine(
            'بقي ٥ آيات على ورد اليوم',
            style: arabic(0.058, dark ? theme.ink : _previewBlue),
          ),
          if (roomy)
            _PreviewLine(
              'داوم: ٧ أيام على التوالي',
              style: arabic(0.045, theme.muted),
            ),
        ]);
      case 'dhikr':
        // ذكر اليوم كما في الصورة: نقاط برتقالية دائرية
        // وعدد كبير في وسطها وهدفه تحته، وزر التسبيح.
        return body(<Widget>[
          _PreviewLine(
            'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
            style: arabic(
              0.056,
              dark ? _previewOrange : _previewBlue,
            ),
          ),
          SizedBox(height: h * 0.02),
          Expanded(
            child: _PreviewRing(
              fraction: 17 / 33,
              dotted: true,
              sizeFraction: 0.86,
              center: '١٧',
              centerStyle: TextStyle(
                fontFamily: roles.heroCondensed,
                fontFamilyFallback: roles.heroCondensedFallback,
                fontSize: tu * 0.19 * scale,
                height: 1.05,
                fontWeight: FontWeight.w800,
                color: theme.ink,
              ),
              trackColor:
                  dark ? _previewOrange.withValues(alpha: 0.28) : theme.border,
              arcColor: _previewOrange,
              caption: 'من ٣٣',
              captionStyle: arabic(0.045, theme.muted),
            ),
          ),
          pill('سبّح', _previewOrange, Colors.white),
          if (sizeIndex == 2) ...<Widget>[
            SizedBox(height: h * 0.02),
            _PreviewLine(
              'أذكار المساء بعدها',
              style: arabic(0.045, theme.muted),
            ),
          ],
        ]);
      case 'recitation':
        // التلاوة الجارية: كعبة كاملة أعلى، وقارئ وسورة،
        // وآية كاملة على أسفل أبيض نظيف، وموجة وأزرار.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            photoBand(0.34, _PreviewScene.kaaba),
            Expanded(
              child: body(
                <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      ClipOval(
                        child: Image.asset(
                          'assets/reciters/alzain-mohamed-ahmed.webp',
                          width: w * 0.08,
                          height: w * 0.08,
                          fit: BoxFit.cover,
                          semanticLabel: 'صورة الشيخ',
                          errorBuilder: (context, error, stackTrace) =>
                              HamishIconView(
                            icon: widget.icon,
                            size: w * 0.1,
                            color: photoBottom.accent,
                          ),
                        ),
                      ),
                      SizedBox(width: w * 0.025),
                      Flexible(
                        child: _PreviewLine(
                          'الزين محمد أحمد · سورة طه · الآية ١١٤',
                          style: arabic(
                            0.05,
                            photoBottomDark ? photoBottom.ink : _previewBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: _PreviewWrapped(
                        'وَقُل رَّبِّ زِدْنِي عِلْمًا',
                        style: ayah(0.07, photoBottom.ink),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      for (final double fraction in <double>[
                        0.35,
                        0.65,
                        1,
                        0.55,
                        0.85,
                        0.45,
                        0.75,
                        0.3,
                      ])
                        Container(
                          width: math.max(3, w * 0.014),
                          height: h * 0.07 * fraction,
                          margin: EdgeInsets.symmetric(horizontal: w * 0.008),
                          decoration: BoxDecoration(
                            color: photoBottom.accent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: h * 0.025),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: <Widget>[
                      HamishIconView(
                        icon: HamishIcon.chevron,
                        flipHorizontal: true,
                        size: w * 0.07,
                        color: photoBottom.muted,
                      ),
                      Container(
                        width: w * 0.09,
                        height: w * 0.09,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: photoBottom.accent.withValues(alpha: 0.2),
                        ),
                        child: HamishIconView(
                          icon: HamishIcon.play,
                          size: w * 0.07,
                          color: photoBottom.ink,
                        ),
                      ),
                      HamishIconView(
                        icon: HamishIcon.chevron,
                        size: w * 0.07,
                        color: photoBottom.muted,
                      ),
                    ],
                  ),
                ],
                background: photoBottom,
              ),
            ),
          ],
        );
      case 'ayah':
        // آية اليوم: مسجد مشرق وعنوانها ثلثاً زجاجياً،
        // والآية كاملة بأميري على أسفل أبيض ومصدرها.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            photoBand(
              0.3,
              _PreviewScene.mosque,
              overlayAlignment: const Alignment(0, -0.55),
              overlay: _PreviewLine(
                'آية اليوم',
                style: display(0.082, Colors.white).copyWith(
                  shadows: const <Shadow>[
                    Shadow(
                      color: Color(0x66000000),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: body(
                <Widget>[
                  Expanded(
                    child: Center(
                      child: _PreviewWrapped(
                        'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
                        style: ayah(0.085, photoBottom.ink),
                      ),
                    ),
                  ),
                  _PreviewLine(
                    'سورة الشرح · الآية ٦',
                    style: arabic(
                      0.048,
                      photoBottomDark ? photoBottom.accent : _previewBlue,
                    ),
                  ),
                ],
                background: photoBottom,
              ),
            ),
          ],
        );
      case 'qibla':
        // اتجاه القبلة: بوصلة كبيرة وإبرتها، والدرجة
        // بطلاً، والمدينة والمسافة والجمعة أسفل.
        return body(<Widget>[
          _PreviewLine(
            'اتجاه القبلة',
            style: arabic(0.048, theme.muted),
          ),
          Expanded(
            child: _PreviewCompass(
              degrees: 145,
              ringColor: theme.border,
              needleColor: theme.heroAccent,
              mutedColor: theme.muted,
              labelStyle: arabic(0.045, theme.muted),
            ),
          ),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: NumberText(
                '١٤٥°',
                style: TextStyle(
                  fontFamily: roles.heroCondensed,
                  fontFamilyFallback: roles.heroCondensedFallback,
                  fontSize: tu * 0.13 * scale,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: theme.ink,
                ),
              ),
            ),
          ),
          _PreviewLine(
            'أم درمان',
            style: arabic(0.055, dark ? theme.accent : _previewBlue),
          ),
          if (roomy)
            _PreviewLine(
              'إلى الكعبة ١٦٢٠ كم · الجمعة ٨/١',
              style: arabic(0.045, theme.muted),
            ),
        ]);
      case 'ramadan':
        // رمضان: ليل وهلال وعنوان ثلث زجاجي، والموعد
        // القادم بطلاً، وإفطار وإمساك، وهجري أسفل.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            photoBand(
              0.34,
              _PreviewScene.night,
              overlay: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  HamishIconView(
                    icon: HamishIcon.lantern,
                    size: w * 0.09,
                    color: _previewGold,
                  ),
                  SizedBox(width: w * 0.02),
                  Flexible(
                    child: _PreviewLine(
                      '١٢ رمضان',
                      style: display(0.088, Colors.white).copyWith(
                        shadows: const <Shadow>[
                          Shadow(
                            color: Color(0x66000000),
                            blurRadius: 10,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: body(<Widget>[
                const Spacer(),
                _PreviewLine(
                  'الإفطار ٥:٤٨',
                  style: arabic(0.07, theme.ink),
                ),
                _PreviewLine(
                  'بعد ساعة و٢٠ دقيقة · الإمساك ٥:٠٥',
                  style: arabic(0.05, dark ? theme.accent : _previewBlue),
                ),
                const Spacer(),
                if (roomy)
                  _PreviewLine(
                    _hijri,
                    style: arabic(0.045, theme.muted),
                  ),
              ]),
            ),
          ],
        );
      default:
        return body(<Widget>[
          for (final String line in widget.previewFor(sizeIndex))
            _PreviewLine(line, style: arabic(0.055, theme.ink)),
        ]);
    }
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
                      // علامة × لا تحملها العائلات العربية.
                      fontFamilyFallback: const <String>[AppFonts.oswald],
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
                        child: NumberText(
                          easternDigits(i + 1),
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
