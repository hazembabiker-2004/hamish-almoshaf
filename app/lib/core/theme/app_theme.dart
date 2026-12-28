import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// عائلات الخطوط المرخصة OFL المقصوصة عربياً في `assets/fonts`.
abstract final class AppFonts {
  /// آيات وعناوين وقورة.
  static const String amiri = 'Amiri';

  /// واجهة عربية مقروءة لكل الأعمار.
  static const String plexArabic = 'IBMPlexSansArabic';

  /// اسم التطبيق «هامش المصحف» حيث يظهر.
  static const String ruqaa = 'ArefRuqaa';

  /// ارتفاع سطر آمن لاسم التطبيق بالرقعة.
  ///
  /// مقاييس Aref Ruqaa الطبيعية صعود 1.221em ونزول 0.244em وفجوة
  /// 0.098em (سطر طبيعي 1.563em)، وحبر الاسم يصعد نحو 0.84em فوق
  /// خط الأساس بنقاط الشين والفاء وألف اللام، وحافته الأولى ملاصقة
  /// لحدّ التقدم بلا هامش جانبي. الارتفاعات الأصغر من الطبيعي
  /// (1.4–1.55 سابقاً) تضغط صندوق السطر وتعرّض الذيول للقصّ عند
  /// أي Clip أو تداخل مع السطر التالي، لذا 1.75 مع توزيع قيادة
  /// متساوٍ يعطي فوق الحبر وتحته هامشاً مريحاً دون فراغ مفرط.
  static const double ruqaaNameLineHeight = 1.95;

  /// أسلوب اسم التطبيق بالرقعة في مواضعه كلها (إنترو، هيدر اليوم،
  /// عن التطبيق، Loading) حتى لا يختلف موضع عن آخر.
  static TextStyle ruqaaNameStyle({
    required double fontSize,
    Color color = AppColors.mosqueDark,
  }) {
    return TextStyle(
      fontFamily: ruqaa,
      fontSize: fontSize,
      height: ruqaaNameLineHeight,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  /// Strut قسري بنفس مقاييس الاسم: يمنع أي أسلوب محيط أو خط نظام
  /// مكبّر من ضغط ارتفاع السطر تحت الحد الآمن.
  static StrutStyle ruqaaNameStrut(double fontSize) {
    return StrutStyle(
      fontFamily: ruqaa,
      fontSize: fontSize,
      height: ruqaaNameLineHeight,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: FontWeight.w700,
      forceStrutHeight: true,
    );
  }

  /// حشوة أمان حول الاسم داخل أي قصّ أو إطار: الحافة الأولى للحبر
  /// ملاصقة لحدّ النص، فبلا حشوة تُشذّب شعرة من الهاء عند ClipRect
  /// الإنترو أو حدود البطاقات.
  static EdgeInsets ruqaaNamePadding(double fontSize) {
    return EdgeInsets.symmetric(
      horizontal: fontSize * 0.14,
      vertical: fontSize * 0.22,
    );
  }
}

/// ثيم «الهامش الحيّ»: Material عربي RTL على ورق عاجي، خط كبير
/// مريح وأهداف لمس لا تقل عن 56 لكل الأعمار، بلا تدرجات ولا ظلال مبالغ فيها.
abstract final class AppTheme {
  static ThemeData get light {
    const ColorScheme scheme = ColorScheme.light(
      primary: AppColors.mosque,
      onPrimary: AppColors.paper,
      primaryContainer: AppColors.mist,
      onPrimaryContainer: AppColors.mosqueDark,
      secondary: AppColors.goldDark,
      onSecondary: AppColors.paper,
      secondaryContainer: AppColors.paperWarm,
      onSecondaryContainer: AppColors.ink,
      tertiary: AppColors.clay,
      onTertiary: AppColors.paper,
      surface: AppColors.paper,
      onSurface: AppColors.ink,
      surfaceContainerLowest: AppColors.paper,
      surfaceContainerLow: AppColors.paperWarm,
      surfaceContainer: AppColors.paperWarm,
      surfaceContainerHigh: AppColors.mist,
      surfaceContainerHighest: AppColors.mist,
      outline: AppColors.gold,
      outlineVariant: AppColors.gold,
      error: AppColors.clay,
      onError: AppColors.paper,
    );

    const TextTheme textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 44,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: AppColors.mosqueDark,
      ),
      displayMedium: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 36,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: AppColors.mosqueDark,
      ),
      headlineLarge: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 30,
        height: 1.45,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 24,
        height: 1.5,
        fontWeight: FontWeight.w700,
        color: AppColors.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 21,
        height: 1.55,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 20,
        height: 1.55,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 18,
        height: 1.6,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      titleSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.6,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 18,
        height: 1.75,
        color: AppColors.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.75,
        color: AppColors.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.7,
        color: AppColors.ink,
      ),
      labelLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: AppColors.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
      labelSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: AppColors.ink,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: AppFonts.plexArabic,
      fontFamilyFallback: const <String>[AppFonts.amiri],
      scaffoldBackgroundColor: AppColors.paperWarm,
      canvasColor: AppColors.paperWarm,
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.paperWarm,
        foregroundColor: AppColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 20,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.gold),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.mist,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.mosque,
          foregroundColor: AppColors.paper,
          minimumSize: const Size(56, 56),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.mosque,
          minimumSize: const Size(56, 56),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          side: const BorderSide(color: AppColors.gold),
          textStyle: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.mosque,
          minimumSize: const Size(56, 56),
          textStyle: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.mosque,
          minimumSize: const Size(56, 56),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.paper,
        selectedColor: AppColors.mosque,
        disabledColor: AppColors.mist,
        labelStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.ink,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.paper,
        ),
        side: const BorderSide(color: AppColors.gold),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      listTileTheme: const ListTileThemeData(
        minTileHeight: 56,
        iconColor: AppColors.mosque,
        textColor: AppColors.ink,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 17,
          height: 1.6,
          fontWeight: FontWeight.w500,
          color: AppColors.ink,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 14.5,
          height: 1.65,
          color: AppColors.goldDark,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.gold,
        linearTrackColor: AppColors.mist,
        circularTrackColor: AppColors.mist,
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.mosque,
        inactiveTrackColor: AppColors.mist,
        thumbColor: AppColors.gold,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.paper
              : AppColors.goldDark,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.mosque
              : AppColors.mist,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.paper,
        hintStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          color: AppColors.goldDark,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.gold),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.gold),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.6),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.mosqueDark,
        contentTextStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          height: 1.6,
          color: AppColors.paper,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
