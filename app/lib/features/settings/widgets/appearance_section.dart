import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// قسم «المظهر» في الإعدادات: فاتح أو ليلي أو حسب نظام
/// الهاتف، ولون التطبيق كله من ألوان بطاقة مشاركة الآية
/// الأربعة (ورق المصحف، ضباب ذهبي، أخضر مسجدي، حبر ليلي)
/// تتبعه أيقونة الهاتف حيث يدعم المشغّل الأيقونات البديلة.
/// الاختياران ينقلبان على التطبيق والمصحف فوراً ويحفظان
/// محلياً على الجهاز فقط، بلا حساب وبلا أيقونة اتصال وبلا
/// وضع مبسط: راحة كل الأعمار هي الافتراض الوحيد.
///
/// الربط للمنسّق: ضع `const AppearanceSection()` في قائمة
/// أقسام `settings_screen.dart` حيث يناسب، ولا شيء آخر؛ القسم
/// يقرأ ويغيّر [AppearanceController.shared] نفسه الذي يستمع
/// له جذر التطبيق، فيعمل وحده فاتحاً وليلياً.
///
/// ألوان القسم كلها من [HamishPalette] عبر الثيم، فينقلب هو
/// نفسه مع الاختيار لحظة الضغط عليه.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key, this.controller});

  /// متحكم المظهر؛ بلا تمرير يستعمل النسخة الحية المشتركة،
  /// ويحقن في الاختبارات بمتحكم معزول.
  final AppearanceController? controller;

  @override
  Widget build(BuildContext context) {
    final AppearanceController appearance =
        controller ?? AppearanceController.shared;
    final HamishPalette c = context.hamish;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 5,
                height: 44,
                margin: const EdgeInsetsDirectional.only(end: 10, top: 2),
                decoration: BoxDecoration(
                  color: c.gold,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Semantics(
                      header: true,
                      child: Text(
                        'المظهر',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      'فاتح وليلي، ولون التطبيق كله من ألوان مشاركة الآية، '
                      'واختيارك يحفظ على جهازك ويبقى كما تركته.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        height: 1.5,
                        color: c.goldText,
                      ),
                    ),
                  ],
                ),
              ),
              HamishIconView(
                icon: HamishIcon.lantern,
                size: 30,
                color: c.goldText,
              ),
            ],
          ),
        ),
        _MarginFrame(
          palette: c,
          child: ListenableBuilder(
            listenable: appearance,
            builder: (BuildContext context, Widget? child) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (final AppearanceMode mode in AppearanceMode.values)
                    _AppearanceOption(
                      mode: mode,
                      choice: appearance.colorChoice,
                      selected: appearance.mode == mode,
                      palette: c,
                      onTap: () => unawaited(appearance.setMode(mode)),
                    ),
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'المظهر الآن: ${appearance.mode.labelAr}. '
                      'يتبدل التطبيق والمصحف فوراً عند الاختيار.',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.65,
                        color: c.goldText,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        _MarginFrame(
          palette: c,
          label: 'لون التطبيق',
          child: ListenableBuilder(
            listenable: appearance,
            builder: (BuildContext context, Widget? child) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      'لون التطبيق',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'ألوان بطاقة مشاركة الآية نفسها، للشاشات كلها '
                    'والمصحف، وتتبعها أيقونة الهاتف حيث يدعم '
                    'مشغّلك الأيقونات البديلة.',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.6,
                      color: c.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final AppColorChoice choice in AppColorChoice.values)
                    _ColorOption(
                      choice: choice,
                      selected: appearance.colorChoice == choice,
                      palette: c,
                      onTap: () => unawaited(appearance.setColorChoice(choice)),
                    ),
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'لون التطبيق الآن: '
                      '${appearance.colorChoice.labelAr}. '
                      '${switch (appearance.iconApplied) {
                        true => 'وبدّل النظام أيقونة الهاتف معه، '
                            'وقد يتأخر ظهورها في بعض المشغّلات.',
                        false => 'أيقونة الهاتف لم تتغير على هذا '
                            'الجهاز بعد، ولون التطبيق تغير كاملاً.',
                        null => 'تتغير الشاشات فوراً عند الاختيار.',
                      }}',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.65,
                        color: c.goldText,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// إطار الهامش الحيّ بألوان الثيم: حدّ مزدوج وشريط جانبي
/// باسم «المظهر»، ينقلب فاتحاً وليلياً مع بقية التطبيق.
class _MarginFrame extends StatelessWidget {
  const _MarginFrame({
    required this.palette,
    required this.child,
    this.label = 'المظهر',
  });

  final HamishPalette palette;
  final Widget child;

  /// اسم الشريط الجانبي العمودي.
  final String label;

  @override
  Widget build(BuildContext context) {
    final bool narrow = MediaQuery.sizeOf(context).width < 340;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        border: Border.all(color: palette.frameBorder, width: 1.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: palette.gold, width: 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                width: narrow ? 26 : 36,
                child: Center(
                  child: ExcludeSemantics(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        color: palette.card,
                        child: Text(
                          'المظهر',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.goldText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 16, 16),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// خيار مظهر واحد: معاينة صغيرة للورق والحبر والذهب كما سيبدو،
/// واسمه وشرحه مكتوبين دائماً لا لون وحده، وهدف لمس مريح.
class _AppearanceOption extends StatelessWidget {
  const _AppearanceOption({
    required this.mode,
    required this.choice,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final AppearanceMode mode;

  /// لون التطبيق الحالي، لمعاينة الفاتح والليلي به.
  final AppColorChoice choice;
  final bool selected;
  final HamishPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        label: 'المظهر ${mode.labelAr}، ${mode.descriptionAr}'
            '${selected ? '، مختار الآن' : ''}',
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: selected ? c.mist : c.card,
                border: Border.all(
                  color: selected ? c.frameBorder : c.gold,
                  width: selected ? 1.8 : 1.2,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  _AppearancePreview(mode: mode, choice: choice),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          mode.labelAr,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          mode.descriptionAr,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.55,
                            color: c.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (selected)
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.primaryButton,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.gold, width: 1.2),
                      ),
                      child: Center(
                        child: HamishIconView(
                          icon: HamishIcon.check,
                          size: 20,
                          color: c.onPrimaryButton,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c.gold, width: 1.4),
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
}

/// معاينة مصغرة: ورق وحبر ونجمة ذهبية؛ «حسب النظام» نصفها
/// فاتح ونصفها ليلي حتى يفهم بلا شرح طويل.
class _AppearancePreview extends StatelessWidget {
  const _AppearancePreview({required this.mode, required this.choice});

  final AppearanceMode mode;
  final AppColorChoice choice;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 62,
      height: 46,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gold, width: 1.2),
      ),
      child: switch (mode) {
        AppearanceMode.light => _half(night: false),
        AppearanceMode.dark => _half(night: true),
        AppearanceMode.system => Row(
            children: <Widget>[
              Expanded(child: _half(night: false)),
              Expanded(child: _half(night: true)),
            ],
          ),
      },
    );
  }

  _PreviewHalf _half({required bool night}) {
    final HamishPalette palette = HamishPalette.forChoice(choice, night: night);
    return _PreviewHalf(
      paper: palette.scaffold,
      ink: palette.ink,
      gold: palette.goldText,
    );
  }
}

class _PreviewHalf extends StatelessWidget {
  const _PreviewHalf({
    required this.paper,
    required this.ink,
    required this.gold,
  });

  final Color paper;
  final Color ink;
  final Color gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: paper,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: gold,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 4),
          FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: 0.62,
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// خيار لون تطبيق واحد: معاينة بألوان بطاقة مشاركة الآية
/// نفسها (خلفية ووجه وإطار ونجمة)، واسمه وشرحه مكتوبين دائماً
/// لا لون وحده، وهدف لمس مريح لكل الأعمار.
class _ColorOption extends StatelessWidget {
  const _ColorOption({
    required this.choice,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final AppColorChoice choice;
  final bool selected;
  final HamishPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final HamishPalette c = palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        selected: selected,
        label: 'لون التطبيق ${choice.labelAr}، ${choice.descriptionAr}'
            '${selected ? '، مختار الآن' : ''}',
        onTap: onTap,
        child: ExcludeSemantics(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              constraints: const BoxConstraints(minHeight: 72),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: selected ? c.mist : c.card,
                border: Border.all(
                  color: selected ? c.frameBorder : c.gold,
                  width: selected ? 1.8 : 1.2,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: <Widget>[
                  _ColorPreview(choice: choice),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          choice.labelAr,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          choice.descriptionAr,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            height: 1.55,
                            color: c.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (selected)
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: c.primaryButton,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.gold, width: 1.2),
                      ),
                      child: Center(
                        child: HamishIconView(
                          icon: HamishIcon.check,
                          size: 20,
                          color: c.onPrimaryButton,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c.gold, width: 1.4),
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
}

/// معاينة مصغرة لبطاقة المشاركة بهذا اللون: خلفيتها وإطارها
/// ووجهها الداخلي ونجمتها، كما سيراها في صورة الآية.
class _ColorPreview extends StatelessWidget {
  const _ColorPreview({required this.choice});

  final AppColorChoice choice;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 62,
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: choice.shareBackground,
        border: Border.all(color: choice.shareFrame, width: 1.6),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: choice.shareInner,
          border: Border.all(color: choice.shareFrame, width: 0.8),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: HamishIconView(
            icon: HamishIcon.star,
            size: 22,
            color: choice.shareStar,
          ),
        ),
      ),
    );
  }
}
