/// بطاقتا مواقيت الصلاة القابلتان للالتقاط صورة بهوية الهامش
/// الحيّ وألوان مشاركة الآية نفسها: بطاقة مواقيت اليوم كاملة،
/// وبطاقة كل صلاة لوحدها باسمها ووقتها ومدينتها وتاريخيها
/// الهجري والميلادي.
///
/// ترسم البطاقتان بعرض تصميم ثابت 540 وحدة منطقية مهما كان
/// مقاس الشاشة أو تكبير خط النظام، فالتقاطهما بنسبة بكسل 2
/// يعطي دائماً صورة عرضها 1080 بكسل، كما بطاقة الآية تماماً.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_theme.dart';
import 'package:hamish_almushaf/features/prayer/prayer_data.dart';
import 'package:hamish_almushaf/features/prayer_share/prayer_share_data.dart';
import 'package:hamish_almushaf/features/share_ayah/ayah_image_card.dart';

/// مقاييس بطاقتي المواقيت الثابتة، مصدر واحد للتخطيط وارتفاع
/// بطاقة اليوم حتى لا يفيض المحتوى ولا يقصر عن الإطار.
abstract final class PrayerCardLayout {
  /// عرض البطاقة بوحدات التصميم، وهو عرض بطاقة الآية نفسه.
  static const double designWidth = AyahImageFormat.designWidth;

  /// نسبة التقاط البطاقة لتصير الصورة بعرض 1080 بكسل.
  static const double capturePixelRatio = AyahImageFormat.capturePixelRatio;

  /// ارتفاع بطاقة الصلاة الواحدة: مربعة 1080×1080 بعد الالتقاط.
  static const double singleDesignHeight = 540;

  /// حشوة حول الإطار المزدوج، كما بطاقة الآية.
  static const double outerPadding = AyahCardLayout.outerPadding;

  /// فراغ بين حدي الإطار المزدوج.
  static const double frameGap = AyahCardLayout.frameGap;

  /// سمك حد الإطار الداخلي.
  static const double frameInnerBorderWidth =
      AyahCardLayout.frameInnerBorderWidth;

  /// عرض شريط هامش النجوم الثمانية الجانبي.
  static const double marginStripWidth = AyahCardLayout.marginStripWidth;

  /// حشوة محتوى البطاقة أفقياً.
  static const double contentPaddingH = AyahCardLayout.contentPaddingH;

  /// حشوة محتوى البطاقة عمودياً.
  static const double contentPaddingV = AyahCardLayout.contentPaddingV;

  /// ارتفاع عنوان بطاقة اليوم.
  static const double dayTitleHeight = 48;

  /// ارتفاع سطر المدينة في بطاقة اليوم.
  static const double dayCityHeight = 30;

  /// ارتفاع سطر التاريخين في بطاقة اليوم.
  static const double dayDatesHeight = 26;

  /// ارتفاع فاصل الزخرفة (خط ونجمة وخط).
  static const double ornamentHeight = AyahCardLayout.ornamentHeight;

  /// فراغ حول أسطر المواقيت.
  static const double rowsGap = 10;

  /// ارتفاع سطر الموعد الواحد في بطاقة اليوم.
  static const double rowHeight = 60;

  /// ارتفاع سطر طريقة الحساب إن كتب.
  static const double methodHeight = 24;

  /// فراغ قبل اسم التطبيق.
  static const double footerGap = AyahCardLayout.footerGap;

  /// ارتفاع سطر اسم التطبيق بالرقعة كاملاً بلا قص.
  static const double appNameHeight = AyahCardLayout.appNameHeight;

  /// خط اسم التطبيق بالرقعة.
  static const double appNameFontSize = AyahCardLayout.appNameFontSize;

  /// ارتفاع بطاقة اليوم بوحدات التصميم لعدد مواعيدها، محسوب
  /// من المقاييس نفسها التي يرسم بها المحتوى.
  static double dayDesignHeight(PrayerShareData data) {
    const double frame = (outerPadding + frameGap + frameInnerBorderWidth) * 2;
    final double content = contentPaddingV * 2 +
        dayTitleHeight +
        dayCityHeight +
        dayDatesHeight +
        ornamentHeight +
        rowsGap +
        rowHeight * data.entries.length +
        rowsGap +
        ornamentHeight +
        (data.methodName == null ? 0 : methodHeight) +
        footerGap +
        appNameHeight;
    return frame + content;
  }

  /// مقاس بطاقة اليوم بوحدات التصميم.
  static Size dayDesignSize(PrayerShareData data) {
    return Size(designWidth, dayDesignHeight(data));
  }

  /// مقاس بطاقة الصلاة الواحدة بوحدات التصميم.
  static const Size singleDesignSize = Size(designWidth, singleDesignHeight);
}

/// بطاقة مواقيت اليوم كاملة: العنوان والمدينة والتاريخان
/// الهجري والميلادي، ثم كل موعد باسمه ووقته، والصلاة القادمة
/// مظللة ومكتوب عليها «القادمة» لا باللون وحده، والشروق
/// باهت لأنه علامة وقت لا صلاة، وطريقة الحساب واسم التطبيق
/// بالرقعة في أسفلها.
class PrayerDayImageCard extends StatelessWidget {
  const PrayerDayImageCard({
    required this.data,
    required this.palette,
    super.key,
  });

  /// مواقيت اليوم ومدينته وتاريخه.
  final PrayerShareData data;

  /// خلفية البطاقة من خلفيات مشاركة الآية نفسها.
  final AyahCardPalette palette;

  @override
  Widget build(BuildContext context) {
    return _PrayerCardFrame(
      palette: palette,
      height: PrayerCardLayout.dayDesignHeight(data),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _titleRow('مواقيت الصلاة', fontSize: 32),
          _line(
            'في ${data.cityLabel}',
            height: PrayerCardLayout.dayCityHeight,
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: palette.text,
          ),
          _line(
            '${data.hijriLabel} · ${data.gregorianLabel}',
            height: PrayerCardLayout.dayDatesHeight,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            color: palette.secondary,
          ),
          _ornament(palette),
          const SizedBox(height: PrayerCardLayout.rowsGap),
          for (final PrayerEntry entry in data.entries)
            _row(entry, highlighted: entry.name == data.highlightName),
          const SizedBox(height: PrayerCardLayout.rowsGap),
          _ornament(palette),
          if (data.methodName != null)
            _line(
              'طريقة الحساب: ${data.methodName}',
              height: PrayerCardLayout.methodHeight,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.secondary,
            ),
          const SizedBox(height: PrayerCardLayout.footerGap),
          _appName(palette),
        ],
      ),
    );
  }

  Widget _titleRow(String title, {required double fontSize}) {
    return SizedBox(
      height: PrayerCardLayout.dayTitleHeight,
      child: Row(
        children: <Widget>[
          _star(palette, 20),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppFonts.amiri,
                  fontSize: fontSize,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
            ),
          ),
          _star(palette, 20),
        ],
      ),
    );
  }

  Widget _row(PrayerEntry entry, {required bool highlighted}) {
    final Color nameColor = entry.isPrayer ? palette.text : palette.secondary;
    return SizedBox(
      height: PrayerCardLayout.rowHeight,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: highlighted
              ? palette.frameOuter.withValues(alpha: 0.14)
              : Colors.transparent,
          border: Border.all(
            color: highlighted ? palette.frameInner : Colors.transparent,
            width: 1.2,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: <Widget>[
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  entry.name,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: AppFonts.amiri,
                    fontSize: 26,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: nameColor,
                  ),
                ),
              ),
            ),
            if (highlighted) ...<Widget>[
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: palette.frameInner, width: 1.2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'القادمة',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: FontWeight.w800,
                    color: palette.secondary,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  entry.clockLabel,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: AppFonts.plexArabic,
                    fontSize: 27,
                    height: 1.4,
                    fontWeight: FontWeight.w800,
                    color: nameColor,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة صلاة واحدة لوحدها مربعة: اسمها كبيراً بالأميري،
/// ووقتها أبرز ما فيها، ومدينتها وتاريخاها الهجري والميلادي
/// وطريقة الحساب إن عرفت، واسم التطبيق بالرقعة في أسفلها.
class PrayerSingleImageCard extends StatelessWidget {
  const PrayerSingleImageCard({
    required this.data,
    required this.entry,
    required this.palette,
    super.key,
  });

  /// مواقيت اليوم ومدينته وتاريخه.
  final PrayerShareData data;

  /// الموعد المعروض وحده، صلاة أو شروقاً.
  final PrayerEntry entry;

  /// خلفية البطاقة من خلفيات مشاركة الآية نفسها.
  final AyahCardPalette palette;

  @override
  Widget build(BuildContext context) {
    return _PrayerCardFrame(
      palette: palette,
      height: PrayerCardLayout.singleDesignHeight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            height: 64,
            child: Row(
              children: <Widget>[
                _star(palette, 22),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      data.titleFor(entry),
                      maxLines: 1,
                      softWrap: false,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.amiri,
                        fontSize: 42,
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                ),
                _star(palette, 22),
              ],
            ),
          ),
          _line(
            'في ${data.cityLabel}',
            height: 34,
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: palette.text,
          ),
          _ornament(palette),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                SizedBox(
                  width: 300,
                  height: 300,
                  child: CustomPaint(
                    painter: _EightStarPainter(
                      color: palette.star.withValues(alpha: 0.10),
                      strokeWidth: 2,
                    ),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        entry.clockLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: AppFonts.plexArabic,
                          fontSize: 96,
                          height: 1.25,
                          fontWeight: FontWeight.w800,
                          color: palette.text,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    _line(
                      data.hijriLabel,
                      height: 30,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: palette.secondary,
                    ),
                    _line(
                      data.gregorianLabel,
                      height: 30,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: palette.secondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          _ornament(palette),
          if (data.methodName != null)
            _line(
              'طريقة الحساب: ${data.methodName}',
              height: PrayerCardLayout.methodHeight,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.secondary,
            ),
          const SizedBox(height: PrayerCardLayout.footerGap),
          _appName(palette),
        ],
      ),
    );
  }
}

/// إطار البطاقة المشترك: إطار مزدوج وشريط هامش جانبي بنجوم
/// ثمانية، كما بطاقة الآية، وبمقاس تصميم ثابت لا يتأثر بتكبير
/// خط النظام واتجاه عربي دائماً.
class _PrayerCardFrame extends StatelessWidget {
  const _PrayerCardFrame({
    required this.palette,
    required this.height,
    required this.child,
  });

  final AyahCardPalette palette;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.noScaling,
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: PrayerCardLayout.designWidth,
          height: height,
          child: ColoredBox(
            color: palette.background,
            child: Padding(
              padding: const EdgeInsets.all(PrayerCardLayout.outerPadding),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.inner,
                  border: Border.all(color: palette.frameOuter, width: 2.5),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Container(
                  margin: const EdgeInsets.all(PrayerCardLayout.frameGap),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: palette.frameInner,
                      width: PrayerCardLayout.frameInnerBorderWidth,
                    ),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SizedBox(
                        width: PrayerCardLayout.marginStripWidth,
                        child: CustomPaint(
                          painter: _MarginStarsPainter(color: palette.star),
                        ),
                      ),
                      Container(width: 1, color: palette.frameInner),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: PrayerCardLayout.contentPaddingH,
                            vertical: PrayerCardLayout.contentPaddingV,
                          ),
                          child: child,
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
  }
}

/// سطر مكتوب واحد في البطاقة، يصغر ولا يقص إن طال.
Widget _line(
  String text, {
  required double height,
  required double fontSize,
  required FontWeight fontWeight,
  required Color color,
}) {
  return SizedBox(
    height: height,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: AppFonts.plexArabic,
          fontSize: fontSize,
          height: 1.5,
          fontWeight: fontWeight,
          color: color,
        ),
      ),
    ),
  );
}

/// نجمة ثمانية واحدة بمقاس معلوم.
Widget _star(AyahCardPalette palette, double size) {
  return SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _EightStarPainter(color: palette.star, strokeWidth: 1.4),
    ),
  );
}

/// فاصل زخرفة: خط ونجمة ثمانية وخط.
Widget _ornament(AyahCardPalette palette) {
  return SizedBox(
    height: PrayerCardLayout.ornamentHeight,
    child: Row(
      children: <Widget>[
        Expanded(child: Container(height: 1, color: palette.frameInner)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: _star(palette, PrayerCardLayout.ornamentHeight),
        ),
        Expanded(child: Container(height: 1, color: palette.frameInner)),
      ],
    ),
  );
}

/// اسم التطبيق بالرقعة كاملاً بلا قص في أسفل البطاقة.
Widget _appName(AyahCardPalette palette) {
  return SizedBox(
    height: PrayerCardLayout.appNameHeight,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: AppFonts.ruqaaNamePadding(
            PrayerCardLayout.appNameFontSize,
          ),
          child: Text(
            'هامش المصحف',
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            strutStyle: AppFonts.ruqaaNameStrut(
              PrayerCardLayout.appNameFontSize,
            ),
            style: AppFonts.ruqaaNameStyle(
              fontSize: PrayerCardLayout.appNameFontSize,
              color: palette.text,
            ),
          ),
        ),
      ),
    ),
  );
}

/// نجمة ثمانية مرسومة: مربعان أحدهما مدور ٤٥ درجة ونقطة مركز،
/// كما في بطاقة الآية وهوامش المصحف الورقي.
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
/// هوامش المصحف المزخرفة وبطاقة الآية.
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
