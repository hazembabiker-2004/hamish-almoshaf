import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hamish_almushaf/core/diagnostics/crash_log.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/core/theme/appearance_controller.dart';
import 'package:hamish_almushaf/features/shell/hamish_shell.dart';

/// جذر «هامش المصحف»: Material عربي RTL، والبيت هو [HamishShell]
/// الذي يدير الإنترو والأبواب الخمسة والLoading. لا أيقونة اتصال
/// ولا مؤشر حالة شبكة في أي مكان وفي أي مظهر.
///
/// المظهر فاتح/ليلي/حسب النظام ولون التطبيق من
/// [AppearanceController.shared]: قسم المظهر في الإعدادات
/// يغيّرهما، وهذا الجذر يستمع فينقلب التطبيق كله فوراً،
/// والاختيار محفوظ محلياً على الجهاز.
///
/// لماذا [_AppearanceRebuilder]؟ أغلب الشاشات تقرأ ألوان
/// [AppColors] الخام ولا تعتمد على الثيم، وصفحة `home` داخل
/// Navigator لا يعيد بناءها تبدل الثيم، فكانت أجزاء تنقلب
/// وأجزاء تبقى على المود القديم حتى إعادة بناء عابرة. عند أي
/// تبدل في المود أو اللون أو سطوع النظام يعاد بناء الشجرة
/// كلها مرة واحدة مع بقاء حالة كل صفحة وموضعها كما هي،
/// فتنقلب كل الشاشات والألواح والمشغل في الإطار نفسه.
class HamishApp extends StatefulWidget {
  const HamishApp({super.key, this.appearanceController, this.previousCrash});

  /// متحكم المظهر؛ بلا تمرير يستعمل النسخة الحية المشتركة،
  /// ويحقن في الاختبارات بمتحكم معزول.
  final AppearanceController? appearanceController;

  /// وصف خروج التشغيل السابق قبل استقراره إن حدث، يعرضه
  /// الهيكل ببساطة فوق «اليوم» مرة واحدة.
  final PreviousCrash? previousCrash;

  @override
  State<HamishApp> createState() => _HamishAppState();
}

class _HamishAppState extends State<HamishApp> {
  late final AppearanceController _appearance =
      widget.appearanceController ?? AppearanceController.shared;

  @override
  void initState() {
    super.initState();
    _appearance.addListener(_onAppearanceChanged);
    if (!_appearance.loaded) {
      // عادة يقرأ main الاختيار قبل أول إطار؛ هذا احتياط لمن
      // يبني الجذر مباشرة (اختبارات) حتى لا يبقى بلا قراءة.
      unawaited(_appearance.load());
    }
  }

  @override
  void dispose() {
    _appearance.removeListener(_onAppearanceChanged);
    super.dispose();
  }

  void _onAppearanceChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return MaterialApp(
      title: 'هامش المصحف',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _appearance.mode.themeMode,
      // تبديل الفاتح/الليلي ولون التطبيق يذوب بهدوء بمنحنى
      // الهامش في أجزاء Material، لا قلباً لونياً مفاجئاً.
      themeAnimationDuration: reduceMotion ? Duration.zero : HamishMotion.page,
      themeAnimationCurve: HamishMotion.curve,
      builder: (BuildContext context, Widget? child) {
        // السطوع المستهدف يحسم من الاختيار وسطوع الهاتف
        // مباشرة، لا من ثيم AnimatedTheme المتحرك الذي يقلب
        // سطوعه في منتصف الحركة، فتنقلب الألوان الخام من
        // أول إطار مع بقية التطبيق.
        final bool night = switch (_appearance.mode) {
          AppearanceMode.dark => true,
          AppearanceMode.light => false,
          AppearanceMode.system =>
            MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        };
        AppColors.night = night;
        return _AppearanceRebuilder(
          signature:
              '${_appearance.mode.name}|${_appearance.colorChoice.id}|$night',
          child: child ?? const SizedBox.shrink(),
        );
      },
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HamishShell(previousCrash: widget.previousCrash),
    );
  }
}

/// يعيد بناء الشجرة كلها مرة واحدة عند تبدل توقيع المظهر،
/// مع بقاء حالة كل عنصر وموضعه: لا مفاتيح جديدة ولا إعادة
/// إنشاء صفحات، بل وسم كل عنصر بأنه يحتاج بناءً فيعيد قراءة
/// ألوان [AppColors] والثيم الجديدين. بلا هذا تبقى الشاشات
/// غير المعتمدة على الثيم على ألوان المود السابق.
class _AppearanceRebuilder extends StatefulWidget {
  const _AppearanceRebuilder({required this.signature, required this.child});

  /// المود ولون التطبيق والسطوع الفعلي مجتمعة؛ أي تبدل فيها
  /// يعني أن ألوان الشاشات كلها يجب أن تنقلب.
  final String signature;

  final Widget child;

  @override
  State<_AppearanceRebuilder> createState() => _AppearanceRebuilderState();
}

class _AppearanceRebuilderState extends State<_AppearanceRebuilder> {
  @override
  void didUpdateWidget(_AppearanceRebuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.signature != widget.signature) {
      // بعد الإطار الحالي حتى لا يوسم عنصر أثناء بنائه،
      // والحركة اللونية جارية أصلاً فلا يلاحظ تأخر إطار.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        void markAll(Element element) {
          element.markNeedsBuild();
          element.visitChildElements(markAll);
        }

        (context as Element).visitChildElements(markAll);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
