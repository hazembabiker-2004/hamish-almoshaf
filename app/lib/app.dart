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
/// المظهر فاتح/ليلي/حسب النظام من [AppearanceController.shared]:
/// قسم المظهر في الإعدادات يغيّره، وهذا الجذر يستمع فينقلب
/// التطبيق والمصحف فوراً، والاختيار محفوظ محلياً على الجهاز.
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
    return MaterialApp(
      title: 'هامش المصحف',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _appearance.mode.themeMode,
      builder: (BuildContext context, Widget? child) {
        AppColors.night = Theme.of(context).brightness == Brightness.dark;
        // تبديل الفاتح/الليلي ولون التطبيق يذوب بهدوء بمنحنى
        // الهامش، لا قلباً لونياً مفاجئاً على الشاشة كلها.
        return AnimatedTheme(
          data: Theme.of(context),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : HamishMotion.page,
          curve: HamishMotion.curve,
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
