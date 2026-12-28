/// بطاقة آية قابلة للالتقاط صورة بهوية «الهامش الحيّ».
///
/// البطاقة ترسم بمقاس تصميم ثابت عرضه 540 وحدة منطقية مهما كان
/// مقاس الشاشة أو تكبير خط النظام، فالتقاطها بنسبة بكسل 2 يعطي
/// دائماً صورة عرضها 1080 بكسل. نص الآية يعرض حرفياً كما يمرر من
/// بيانات المصحف، وخطه الأميري يكبر ويصغر تلقائياً حتى يظهر كاملاً؛
/// إن لم يتسع المقاس المختار للآية كاملة بخط مقروء قال الحساب ذلك
/// صراحة في [AyahCardFit.fits] فلا تحفظ صورة ناقصة من كلام الله.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';

/// مقاسات صورة الآية: مربعة للمنشورات، وطولية، وقصصية طولية
/// للآيات الطويلة. الأبعاد المكتوبة هي أبعاد ملف PNG النهائي.
enum AyahImageFormat {
  /// مربعة 1080×1080.
  square(
    id: 'square',
    label: 'مربعة',
    sizeLabel: '1080×1080',
    designHeight: 540,
    maxFontSize: 40,
  ),

  /// طولية 1080×1350.
  portrait(
    id: 'portrait',
    label: 'طولية',
    sizeLabel: '1080×1350',
    designHeight: 675,
    maxFontSize: 42,
  ),

  /// قصصية طولية 1080×1920، تتسع لأطول الآيات بخط مقروء.
  story(
    id: 'story',
    label: 'قصصية طولية',
    sizeLabel: '1080×1920',
    designHeight: 960,
    maxFontSize: 46,
  );

  const AyahImageFormat({
    required this.id,
    required this.label,
    required this.sizeLabel,
    required this.designHeight,
    required this.maxFontSize,
  });

  /// معرف ثابت يدخل اسم ملف الصورة.
  final String id;

  /// اسم المقاس مكتوباً للمستخدم.
  final String label;

  /// أبعاد الصورة النهائية مكتوبة للمستخدم.
  final String sizeLabel;

  /// ارتفاع البطاقة بوحدات التصميم؛ العرض ثابت 540 دائماً.
  final double designHeight;

  /// أكبر خط أميري للآية القصيرة في هذا المقاس.
  final double maxFontSize;

  /// عرض البطاقة بوحدات التصميم.
  static const double designWidth = 540;

  /// نسبة التقاط البطاقة لتصير الصورة بعرض 1080 بكسل.
  static const double capturePixelRatio = 2;

  /// مقاس البطاقة بوحدات التصميم.
  Size get designSize => Size(designWidth, designHeight);

  /// مقاس ملف PNG النهائي بالبكسل.
  Size get imageSize => Size(
        designWidth * capturePixelRatio,
        designHeight * capturePixelRatio,
      );
}

/// خلفيات بطاقة الآية: فاتحتان وداكنتان من ألوان الهامش الحيّ،
/// وتباين نص الآية على خلفيتها قوي في الأربع كلها (يختبر رقمياً).
enum AyahCardPalette {
  /// ورق المصحف العاجي وحبره.
  paper(
    id: 'paper',
    label: 'ورق المصحف',
    isDark: false,
    background: AppColors.paperWarm,
    inner: AppColors.paper,
    text: AppColors.ink,
    secondary: AppColors.goldDark,
    frameOuter: AppColors.mosque,
    frameInner: AppColors.gold,
    star: AppColors.goldDark,
  ),

  /// ضباب ذهبي فاتح بحبر غامق.
  mist(
    id: 'mist',
    label: 'ضباب ذهبي',
    isDark: false,
    background: AppColors.mist,
    inner: AppColors.paperWarm,
    text: AppColors.ink,
    secondary: AppColors.mosqueDark,
    frameOuter: AppColors.mosqueDark,
    frameInner: AppColors.goldDark,
    star: AppColors.mosque,
  ),

  /// أخضر مسجدي عميق بورق عاجي.
  mosque(
    id: 'mosque',
    label: 'أخضر مسجدي',
    isDark: true,
    background: AppColors.mosqueDark,
    inner: AppColors.mosque,
    text: AppColors.paper,
    secondary: AppColors.mist,
    frameOuter: AppColors.gold,
    frameInner: AppColors.mist,
    star: AppColors.mist,
  ),

  /// حبر ليلي بورق عاجي وتذهيب.
  ink(
    id: 'ink',
    label: 'حبر ليلي',
    isDark: true,
    background: AppColors.ink,
    inner: Color(0xFF3A2C1E),
    text: AppColors.paper,
    secondary: AppColors.mist,
    frameOuter: AppColors.gold,
    frameInner: AppColors.gold,
    star: AppColors.mist,
  );

  const AyahCardPalette({
    required this.id,
    required this.label,
    required this.isDark,
    required this.background,
    required this.inner,
    required this.text,
    required this.secondary,
    required this.frameOuter,
    required this.frameInner,
    required this.star,
  });

  /// معرف ثابت يدخل اسم ملف الصورة.
  final String id;

  /// اسم الخلفية مكتوباً للمستخدم.
  final String label;

  /// هل الخلفية داكنة.
  final bool isDark;

  /// لون خلفية البطاقة الخارجي.
  final Color background;

  /// لون وجه البطاقة الداخلي الذي يقرأ عليه النص.
  final Color inner;

  /// لون نص الآية واسم التطبيق.
  final Color text;

  /// لون النسبة والإسناد والزخارف الثانوية.
  final Color secondary;

  /// لون حد الإطار الخارجي.
  final Color frameOuter;

  /// لون حد الإطار الداخلي وفاصل الهامش.
  final Color frameInner;

  /// لون النجوم الثمانية.
  final Color star;
}

/// نتيجة حساب اتساع نص آية في مقاس بطاقة.
@immutable
final class AyahCardFit {
  const AyahCardFit({required this.fontSize, required this.fits});

  /// خط الأميري المحسوب بوحدات التصميم.
  final double fontSize;

  /// هل تظهر الآية كاملة بهذا الخط داخل المقاس.
  final bool fits;
}

/// مقاييس بطاقة الآية الثابتة وحساب خطها، مصدر واحد للتخطيط
/// والحساب حتى لا يختلفا أبداً.
abstract final class AyahCardLayout {
  /// حشوة حول الإطار المزدوج.
  static const double outerPadding = 18;

  /// فراغ بين حدي الإطار المزدوج.
  static const double frameGap = 6;

  /// سمك حد الإطار الداخلي؛ حاويته تحشو بمقداره من كل جهة،
  /// فيحسب في عرض منطقة النص وارتفاعها حتى لا يفيض التخطيط.
  static const double frameInnerBorderWidth = 1.2;

  /// عرض شريط هامش النجوم الثمانية الجانبي.
  static const double marginStripWidth = 44;

  /// حشوة محتوى البطاقة أفقياً.
  static const double contentPaddingH = 24;

  /// حشوة محتوى البطاقة عمودياً.
  static const double contentPaddingV = 14;

  /// ارتفاع سطر اسم السورة.
  static const double headerHeight = 40;

  /// ارتفاع فاصل الزخرفة (خط ونجمة وخط).
  static const double ornamentHeight = 14;

  /// فراغ حول منطقة نص الآية.
  static const double textGap = 8;

  /// ارتفاع سطر نسبة السورة والآية.
  static const double referenceHeight = 26;

  /// ارتفاع سطر إسناد نص القرآن.
  static const double attributionHeight = 21;

  /// فراغ قبل اسم التطبيق.
  static const double footerGap = 6;

  /// ارتفاع سطر اسم التطبيق بالرقعة كاملاً بلا قص.
  static const double appNameHeight = 52;

  /// خط اسم التطبيق بالرقعة.
  static const double appNameFontSize = 27;

  /// ارتفاع سطر نص الآية الأميري نسبة لخطه.
  static const double ayahLineHeight = 1.9;

  /// أصغر خط أميري مقروء في صورة بعرض 1080؛ دونه لا تصغر الآية
  /// بل يقال إن المقاس لا يتسع لها كاملة.
  static const double minFontSize = 13;

  /// مجموع ارتفاعات ما حول نص الآية داخل وجه البطاقة.
  static const double chromeHeight = contentPaddingV * 2 +
      headerHeight +
      ornamentHeight +
      textGap * 2 +
      ornamentHeight +
      referenceHeight +
      attributionHeight +
      footerGap +
      appNameHeight;

  /// عرض منطقة نص الآية بوحدات التصميم.
  static const double textWidth = AyahImageFormat.designWidth -
      outerPadding * 2 -
      frameGap * 2 -
      frameInnerBorderWidth * 2 -
      marginStripWidth -
      1 -
      contentPaddingH * 2;

  /// ارتفاع منطقة نص الآية في مقاس بعينه.
  static double textHeight(AyahImageFormat format) {
    return format.designHeight -
        outerPadding * 2 -
        frameGap * 2 -
        frameInnerBorderWidth * 2 -
        chromeHeight;
  }

  /// يحسب أكبر خط أميري تظهر به [ayahText] كاملة في [format].
  ///
  /// بحث ثنائي بخطوات نصف وحدة بين أصغر خط مقروء وأكبر خط
  /// للمقاس، بقياس TextPainter نفسه الذي سيرسم النص، وبلا أي
  /// تأثير لتكبير خط النظام لأن الصورة ثابتة المقاس.
  static AyahCardFit fit(String ayahText, AyahImageFormat format) {
    final double availableHeight = textHeight(format);
    bool fitsAt(double fontSize) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: ayahText,
          style: TextStyle(
            fontFamily: AppFonts.amiri,
            fontSize: fontSize,
            height: ayahLineHeight,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: textWidth);
      final bool fits = painter.height <= availableHeight;
      painter.dispose();
      return fits;
    }

    if (!fitsAt(minFontSize)) {
      return const AyahCardFit(fontSize: minFontSize, fits: false);
    }
    if (fitsAt(format.maxFontSize)) {
      return AyahCardFit(fontSize: format.maxFontSize, fits: true);
    }
    double low = minFontSize;
    double high = format.maxFontSize;
    while (high - low > 0.5) {
      final double mid = (low + high) / 2;
      if (fitsAt(mid)) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return AyahCardFit(fontSize: low, fits: true);
  }
}

/// بطاقة آية بهوية الهامش الحيّ: إطار مزدوج، وشريط هامش جانبي
/// بنجوم ثمانية مرسومة، ونجمة ثمانية كبيرة خلف النص، واسم السورة
/// ونسبة الآية وإسناد النص، واسم التطبيق بالرقعة كاملاً في أسفلها.
///
/// ترسم بمقاس تصميمها الثابت؛ من يعرضها معاينة يصغرها بـ FittedBox
/// ومن يلتقطها يلتقطها بنسبة [AyahImageFormat.capturePixelRatio].
class AyahImageCard extends StatelessWidget {
  const AyahImageCard({
    required this.surah,
    required this.ayah,
    required this.format,
    required this.palette,
    super.key,
  });

  /// السورة التي منها الآية، لاسمها في الترويسة والنسبة.
  final Surah surah;

  /// الآية بنصها العثماني الحرفي كما في بيانات المصحف.
  final Ayah ayah;

  /// مقاس الصورة المختار.
  final AyahImageFormat format;

  /// خلفية البطاقة المختارة.
  final AyahCardPalette palette;

  @override
  Widget build(BuildContext context) {
    final AyahCardFit fit = AyahCardLayout.fit(ayah.textUthmani, format);
    // الصورة ثابتة المقاس: تكبير خط نظام المستخدم لا يغيرها،
    // واتجاهها عربي دائماً مهما كان اتجاه ما حولها.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.noScaling,
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: AyahImageFormat.designWidth,
          height: format.designHeight,
          child: ColoredBox(
            color: palette.background,
            child: Padding(
              padding: const EdgeInsets.all(AyahCardLayout.outerPadding),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.inner,
                  border: Border.all(color: palette.frameOuter, width: 2.5),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Container(
                  margin: const EdgeInsets.all(AyahCardLayout.frameGap),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: palette.frameInner,
                      width: AyahCardLayout.frameInnerBorderWidth,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        width: AyahCardLayout.marginStripWidth,
                        child: CustomPaint(
                          painter: _MarginStarsPainter(color: palette.star),
                        ),
                      ),
                      Container(width: 1, color: palette.frameInner),
                      Expanded(child: _content(fit)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(AyahCardFit fit) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AyahCardLayout.contentPaddingH,
        vertical: AyahCardLayout.contentPaddingV,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: AyahCardLayout.headerHeight,
            child: Row(
              children: <Widget>[
                _star(20),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'سورة ${surah.nameAr}',
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.amiri,
                        fontSize: 28,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
                _star(20),
              ],
            ),
          ),
          _ornament(),
          const SizedBox(height: AyahCardLayout.textGap),
          SizedBox(
            height: AyahCardLayout.textHeight(format),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 320,
                  height: 320,
                  child: CustomPaint(
                    painter: _EightStarPainter(
                      color: palette.star.withValues(alpha: 0.10),
                      strokeWidth: 2,
                    ),
                  ),
                ),
                Text(
                  ayah.textUthmani,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppFonts.amiri,
                    fontSize: fit.fontSize,
                    height: AyahCardLayout.ayahLineHeight,
                    color: palette.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AyahCardLayout.textGap),
          _ornament(),
          SizedBox(
            height: AyahCardLayout.referenceHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'سورة ${surah.nameAr} · الآية ${ayah.ayahNo}',
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 17,
                  height: 1.5,
                  fontWeight: FontWeight.w700,
                  color: palette.secondary,
                ),
              ),
            ),
          ),
          SizedBox(
            height: AyahCardLayout.attributionHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'نص القرآن الكريم: مشروع Tanzil',
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.plexArabic,
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                  color: palette.secondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: AyahCardLayout.footerGap),
          SizedBox(
            height: AyahCardLayout.appNameHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: AppFonts.ruqaaNamePadding(
                    AyahCardLayout.appNameFontSize,
                  ),
                  child: Text(
                    'هامش المصحف',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    strutStyle: AppFonts.ruqaaNameStrut(
                      AyahCardLayout.appNameFontSize,
                    ),
                    style: AppFonts.ruqaaNameStyle(
                      fontSize: AyahCardLayout.appNameFontSize,
                      color: palette.text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _star(double size) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _EightStarPainter(color: palette.star, strokeWidth: 1.4),
      ),
    );
  }

  Widget _ornament() {
    return SizedBox(
      height: AyahCardLayout.ornamentHeight,
      child: Row(
        children: <Widget>[
          Expanded(child: Container(height: 1, color: palette.frameInner)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _star(AyahCardLayout.ornamentHeight),
          ),
          Expanded(child: Container(height: 1, color: palette.frameInner)),
        ],
      ),
    );
  }
}

/// نجمة ثمانية مرسومة: مربعان أحدهما مدور ٤٥ درجة ونقطة مركز،
/// كما في هوامش المصحف الورقي وأيقونة التطبيق.
class _EightStarPainter extends CustomPainter {
  const _EightStarPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2 - strokeWidth;
    drawEightStar(canvas, center, radius, color, strokeWidth);
  }

  /// يرسم نجمة ثمانية واحدة حول [center] بنصف قطر [radius].
  static void drawEightStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double strokeWidth,
  ) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    for (final double turn in <double>[0, math.pi / 4]) {
      final Path path = Path();
      for (int i = 0; i < 4; i++) {
        final double angle = turn + i * math.pi / 2;
        final Offset point = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
    canvas.drawCircle(
      center,
      math.min(3, math.max(1.2, radius * 0.12)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_EightStarPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}

/// شريط هامش البطاقة: نجوم ثمانية متتابعة على طوله كما في
/// هوامش المصحف المزخرفة.
class _MarginStarsPainter extends CustomPainter {
  const _MarginStarsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double step = 52;
    for (double y = step / 2; y < size.height; y += step) {
      _EightStarPainter.drawEightStar(
        canvas,
        Offset(size.width / 2, y),
        10,
        color,
        1.2,
      );
    }
  }

  @override
  bool shouldRepaint(_MarginStarsPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
