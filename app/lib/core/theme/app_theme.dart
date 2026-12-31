import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';

/// عائلات الخطوط المرخصة OFL المقصوصة عربياً في `assets/fonts`.
abstract final class AppFonts {
  /// آيات وعناوين وقورة.
  static const String amiri = 'Amiri';

  /// واجهة عربية مقروءة لكل الأعمار.
  static const String plexArabic = 'IBMPlexSansArabic';

  /// اسم التطبيق «هامش المصحف» حيث يظهر.
  static const String ruqaa = 'ArefRuqaa';
  static const String cairo = 'Cairo';
  static const String tajawal = 'Tajawal';

  /// خطوط صور الودجتات بالتحديد: المراعي العريض
  /// للعربي الأزرق، كاتبه لليوم والآية، بوبينز الرفيع
  /// للوقت الزجاجي، أوزوالد المكثف للوقت الضخم.
  static const String almarai = 'Almarai';
  static const String katibeh = 'Katibeh';
  static const String poppins = 'Poppins';
  static const String oswald = 'Oswald';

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
    Color? color,
  }) {
    return TextStyle(
      fontFamily: ruqaa,
      fontSize: fontSize,
      height: ruqaaNameLineHeight,
      leadingDistribution: TextLeadingDistribution.even,
      fontWeight: FontWeight.w700,
      color: color ?? AppColors.mosqueDark,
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

/// ثيم «الهامش الحيّ» بوضعيه: فاتح على الورق العاجي، وليلي على
/// ورق ليلي أخضر مسجدي عميق بحبر عاجي وذهب هادئ مقروء.
/// Material عربي RTL، خط كبير مريح وأهداف لمس لا تقل عن 56
/// لكل الأعمار، بلا تدرجات ولا ظلال مبالغ فيها، وبلا أيقونة
/// اتصال أو مؤشر حالة شبكة في أي وضع.
///
/// الوضعان يبنيان من قالب واحد ([_build]) بلوحتين مختلفتين حتى
/// لا يختلف مقاس أو شكل بينهما، وكل ويدجت يقرأ الثيم أو
/// [HamishPalette] ينقلب فوراً مع اختيار المستخدم.
///
/// لون التطبيق ([AppColors.choice] من ألوان مشاركة الآية)
/// يبدل لوحة الوضعين معاً: «ورق المصحف» بقيم النموذج المعتمد
/// حرفياً، والبقية بلوحاتها المشتقة من بطاقة المشاركة، فلا
/// يحتاج جذر التطبيق أي ربط إضافي غير إعادة بنائه عند إعلام
/// متحكم المظهر.
abstract final class AppTheme {
  /// الثيم الفاتح بلون التطبيق المختار؛ «ورق المصحف» هو قيم
  /// النموذج المعتمد نفسها بلا تغيير.
  static ThemeData get light {
    final AppColorChoice choice = AppColors.choice;
    if (choice != AppColorChoice.paper) {
      final HamishPalette palette =
          HamishPalette.forChoice(choice, night: false);
      return _build(
        palette: palette,
        scheme: _schemeFromPalette(palette, Brightness.light),
      );
    }
    return _build(
      palette: HamishPalette.light,
      scheme: ColorScheme.light(
        primary: HamishPalette.light.primary,
        onPrimary: HamishPalette.light.card,
        primaryContainer: HamishPalette.light.mist,
        onPrimaryContainer: HamishPalette.light.heading,
        secondary: HamishPalette.light.goldText,
        onSecondary: HamishPalette.light.card,
        secondaryContainer: HamishPalette.light.scaffold,
        onSecondaryContainer: HamishPalette.light.ink,
        tertiary: HamishPalette.light.clay,
        onTertiary: HamishPalette.light.card,
        tertiaryContainer: HamishPalette.light.mist,
        onTertiaryContainer: HamishPalette.light.clay,
        surface: HamishPalette.light.card,
        onSurface: HamishPalette.light.ink,
        onSurfaceVariant: HamishPalette.light.goldText,
        surfaceDim: HamishPalette.light.scaffold,
        surfaceBright: HamishPalette.light.card,
        surfaceContainerLowest: HamishPalette.light.card,
        surfaceContainerLow: HamishPalette.light.scaffold,
        surfaceContainer: HamishPalette.light.scaffold,
        surfaceContainerHigh: HamishPalette.light.mist,
        surfaceContainerHighest: HamishPalette.light.mist,
        outline: HamishPalette.light.gold,
        outlineVariant: HamishPalette.light.gold,
        inverseSurface: HamishPalette.light.heading,
        onInverseSurface: HamishPalette.light.card,
        inversePrimary: HamishPalette.light.mist,
        error: HamishPalette.light.clay,
        onError: HamishPalette.light.card,
        errorContainer: HamishPalette.light.mist,
        onErrorContainer: HamishPalette.light.clay,
      ),
    );
  }

  /// الثيم الليلي الكامل: أخضر مسجد عميق وورق ليلي وذهب مقروء
  /// بتباين عالٍ (النص الأساسي 13.9:1، الذهب نحو 9.2:1، الأخضر
  /// الهادئ نحو 9.2:1 على الورق الليلي؛ موثق في الاختبارات).
  static ThemeData get dark {
    final AppColorChoice choice = AppColors.choice;
    if (choice != AppColorChoice.paper) {
      final HamishPalette palette =
          HamishPalette.forChoice(choice, night: true);
      return _build(
        palette: palette,
        scheme: _schemeFromPalette(palette, Brightness.dark),
      );
    }
    return _build(
      palette: HamishPalette.dark,
      scheme: ColorScheme.dark(
        primary: AppColors.nightMosque,
        onPrimary: const Color(0xFF062015),
        primaryContainer: const Color(0xFF1B4330),
        onPrimaryContainer: AppColors.nightInk,
        secondary: AppColors.nightGold,
        onSecondary: const Color(0xFF2A1E05),
        secondaryContainer: const Color(0xFF3A2E12),
        onSecondaryContainer: AppColors.nightGold,
        tertiary: AppColors.nightClay,
        onTertiary: const Color(0xFF33160A),
        tertiaryContainer: const Color(0xFF4A2413),
        onTertiaryContainer: const Color(0xFFF3C4A8),
        surface: AppColors.nightPaper,
        onSurface: AppColors.nightInk,
        onSurfaceVariant: AppColors.nightInkMuted,
        surfaceDim: AppColors.nightScaffold,
        surfaceBright: AppColors.nightHighest,
        surfaceContainerLowest: const Color(0xFF05120C),
        surfaceContainerLow: AppColors.nightPaper,
        surfaceContainer: AppColors.nightCard,
        surfaceContainerHigh: AppColors.nightHigh,
        surfaceContainerHighest: AppColors.nightHighest,
        outline: AppColors.nightGoldBorder,
        outlineVariant: AppColors.nightOutlineVariant,
        inverseSurface: AppColors.nightInk,
        onInverseSurface: const Color(0xFF14231A),
        inversePrimary: AppColors.mosque,
        error: const Color(0xFFF2B8A0),
        onError: const Color(0xFF3A1408),
        errorContainer: const Color(0xFF5A2413),
        onErrorContainer: const Color(0xFFF6D3C2),
      ),
    );
  }

  /// مخطط Material مشتق من لوحة لون مختار غير «ورق المصحف»:
  /// كل دور من اللوحة نفسها حتى لا يتسرب لون من هوية أخرى.
  static ColorScheme _schemeFromPalette(
    HamishPalette palette,
    Brightness brightness,
  ) {
    return ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.card,
      primaryContainer: palette.mist,
      onPrimaryContainer: palette.heading,
      secondary: palette.goldText,
      onSecondary: palette.card,
      secondaryContainer: palette.mist,
      onSecondaryContainer: palette.ink,
      tertiary: palette.clay,
      onTertiary: palette.card,
      tertiaryContainer: palette.mist,
      onTertiaryContainer: palette.clay,
      surface: palette.card,
      onSurface: palette.ink,
      onSurfaceVariant: palette.inkMuted,
      surfaceDim: palette.scaffold,
      surfaceBright: palette.card,
      surfaceContainerLowest: palette.scaffold,
      surfaceContainerLow: palette.scaffold,
      surfaceContainer: palette.card,
      surfaceContainerHigh: palette.mist,
      surfaceContainerHighest: palette.mist,
      outline: palette.gold,
      outlineVariant: palette.divider,
      inverseSurface: palette.snackBar,
      onInverseSurface: palette.onSnackBar,
      inversePrimary: palette.mist,
      error: palette.clay,
      onError: palette.card,
      errorContainer: palette.mist,
      onErrorContainer: palette.clay,
    );
  }

  static ThemeData _build({
    required HamishPalette palette,
    required ColorScheme scheme,
  }) {
    final bool night = scheme.brightness == Brightness.dark;
    final TextTheme textTheme = TextTheme(
      displayLarge: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 44,
        height: 1.35,
        fontWeight: FontWeight.w700,
        color: palette.heading,
      ),
      displayMedium: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 36,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: palette.heading,
      ),
      headlineLarge: TextStyle(
        fontFamily: AppFonts.amiri,
        fontSize: 30,
        height: 1.45,
        fontWeight: FontWeight.w700,
        color: palette.ink,
      ),
      headlineMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 24,
        height: 1.5,
        fontWeight: FontWeight.w700,
        color: palette.ink,
      ),
      headlineSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 21,
        height: 1.55,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 20,
        height: 1.55,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 18,
        height: 1.6,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
      titleSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.6,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 18,
        height: 1.75,
        color: palette.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.75,
        color: palette.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.7,
        color: palette.ink,
      ),
      labelLarge: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 16,
        height: 1.5,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
      labelMedium: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      labelSmall: TextStyle(
        fontFamily: AppFonts.plexArabic,
        fontSize: 14,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: scheme.brightness,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      fontFamily: AppFonts.plexArabic,
      fontFamilyFallback: const <String>[AppFonts.amiri],
      scaffoldBackgroundColor: palette.scaffold,
      canvasColor: palette.scaffold,
      dividerColor: palette.divider,
      iconTheme: IconThemeData(color: palette.primary),
      primaryIconTheme: IconThemeData(color: palette.primary),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.scaffold,
        foregroundColor: palette.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: palette.primary),
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 20,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: palette.gold),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: palette.divider,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primaryButton,
          foregroundColor: palette.onPrimaryButton,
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
          foregroundColor: palette.primary,
          minimumSize: const Size(56, 56),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          side: BorderSide(color: palette.gold),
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
          foregroundColor: palette.primary,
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
          foregroundColor: palette.primary,
          minimumSize: const Size(56, 56),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: palette.card,
        selectedColor: palette.primaryButton,
        disabledColor: palette.mist,
        labelStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: palette.ink,
        ),
        secondaryLabelStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: palette.onPrimaryButton,
        ),
        side: BorderSide(color: palette.gold),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      listTileTheme: ListTileThemeData(
        minTileHeight: 56,
        iconColor: palette.primary,
        textColor: palette.ink,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 17,
          height: 1.6,
          fontWeight: FontWeight.w500,
          color: palette.ink,
        ),
        subtitleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 14.5,
          height: 1.65,
          color: palette.goldText,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 20,
          height: 1.55,
          fontWeight: FontWeight.w700,
          color: palette.ink,
        ),
        contentTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          height: 1.7,
          color: palette.ink,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.card,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          height: 1.6,
          color: palette.ink,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.gold),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: night && AppColors.choice == AppColorChoice.paper
            ? AppColors.nightPaper
            : palette.scaffold,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.mist,
        elevation: 0,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
          (Set<WidgetState> states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? palette.primary
                : palette.inkMuted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
          (Set<WidgetState> states) => TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 14,
            height: 1.4,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? palette.ink
                : palette.inkMuted,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: palette.primary,
        unselectedLabelColor: palette.inkMuted,
        indicatorColor: palette.goldText,
        dividerColor: palette.divider,
        labelStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: const TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: night ? palette.goldText : palette.gold,
        linearTrackColor: palette.mist,
        circularTrackColor: palette.mist,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.primary,
        inactiveTrackColor: palette.mist,
        thumbColor: night ? palette.goldText : palette.gold,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.onPrimaryButton
              : palette.goldText,
        ),
        trackColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primaryButton
              : palette.mist,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primaryButton
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll<Color>(palette.onPrimaryButton),
        side: BorderSide(color: palette.gold, width: 1.6),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? palette.primary
              : palette.goldText,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.card,
          foregroundColor: palette.ink,
          selectedBackgroundColor: palette.primaryButton,
          selectedForegroundColor: palette.onPrimaryButton,
          side: BorderSide(color: palette.gold),
          minimumSize: const Size(56, 56),
          textStyle: const TextStyle(
            fontFamily: AppFonts.plexArabic,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      // كل فتح وإغلاق وتداخل بمنحنى الهامش الهادئ الواحد:
      // صفحات تتلاشى وتصعد بخفة، وأقسام مطوية تنفتح وتنطوي
      // بلا تسارع مزعج، على كل المنصات بلا استثناء.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: HamishPageTransitionsBuilder(),
          TargetPlatform.iOS: HamishPageTransitionsBuilder(),
          TargetPlatform.macOS: HamishPageTransitionsBuilder(),
          TargetPlatform.windows: HamishPageTransitionsBuilder(),
          TargetPlatform.linux: HamishPageTransitionsBuilder(),
          TargetPlatform.fuchsia: HamishPageTransitionsBuilder(),
        },
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: palette.card,
        collapsedBackgroundColor: palette.card,
        iconColor: palette.primary,
        collapsedIconColor: palette.primary,
        textColor: palette.ink,
        collapsedTextColor: palette.ink,
        expansionAnimationStyle: HamishMotion.expansionStyle,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.card,
        labelStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          color: palette.goldText,
        ),
        hintStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          color: palette.goldText,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.gold),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.gold),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: night ? palette.goldText : palette.gold,
            width: 1.6,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.snackBar,
        contentTextStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 16,
          height: 1.6,
          color: palette.onSnackBar,
        ),
        actionTextColor: night ? palette.goldText : palette.mist,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: palette.gold),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.snackBar,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.gold),
        ),
        textStyle: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: 14,
          height: 1.5,
          color: palette.onSnackBar,
        ),
      ),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
