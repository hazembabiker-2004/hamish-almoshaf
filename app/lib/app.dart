import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/shell/hamish_shell.dart';

/// جذر «هامش المصحف»: Material عربي RTL، والبيت هو [HamishShell]
/// الذي يدير الإنترو والأبواب الخمسة والLoading. لا أيقونة اتصال
/// ولا مؤشر حالة شبكة في أي مكان.
class HamishApp extends StatelessWidget {
  const HamishApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'هامش المصحف',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HamishShell(),
    );
  }
}
