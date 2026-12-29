import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// وسم صريح بأن المحتوى المعروض بيانات نموذج لا بيانات حقيقية بعد.
class SampleTag extends StatelessWidget {
  const SampleTag({super.key, this.label = 'نموذج'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.goldDark, width: 1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.goldDark,
        ),
      ),
    );
  }
}

/// عنوان قسم بهامش ذهبي صغير، والكلمة مكتوبة دائماً لا لون وحده.
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 5,
            height: subtitle == null ? 26 : 44,
            margin: const EdgeInsetsDirectional.only(end: 10, top: 2),
            decoration: BoxDecoration(
              color: AppColors.gold,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.goldDark,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// شريط هامش جانبي بنجوم ثمانية مرسومة واسم عمودي اختياري.
/// منفصل عن [MarginFrame] حتى تستعمله صفحة المصحف الافتراضية
/// بارتفاع الشاشة وحده، فلا ترسم النجوم على طول سورة كاملة
/// ولا يعاد رسمها مع تمرير الآيات.
class HamishMarginStrip extends StatelessWidget {
  const HamishMarginStrip({super.key, this.label, this.width = 36});

  final String? label;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _MarginStarsPainter(color: AppColors.goldDark),
              ),
            ),
          ),
          if (label != null)
            Center(
              child: ExcludeSemantics(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    color: AppColors.paper,
                    child: Text(
                      label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.goldDark,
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
}

/// إطار «الهامش الحيّ»: حدّ مزدوج وشريط هامش جانبي بنجوم ثمانية مرسومة،
/// كما في المصحف الورقي وهوامشه المزخرفة.
class MarginFrame extends StatelessWidget {
  const MarginFrame({
    super.key,
    required this.child,
    this.marginLabel,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final String? marginLabel;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    // على الشاشات الصغيرة يضيق شريط الهامش حتى لا يزاحم النص،
    // وتبقى النجوم والاسم ظاهرين بهوية الهامش نفسها.
    final bool narrow = MediaQuery.sizeOf(context).width < 340;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.mosque, width: 1.4),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.gold, width: 1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: narrow ? 26 : 36,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _MarginStarsPainter(
                          color: AppColors.goldDark,
                        ),
                      ),
                    ),
                    if (marginLabel != null)
                      Center(
                        child: ExcludeSemantics(
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              color: AppColors.paper,
                              child: Text(
                                marginLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'IBMPlexSansArabic',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.goldDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(width: 1, color: AppColors.gold),
              Expanded(
                child: Padding(
                  padding: narrow
                      ? const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 14,
                        )
                      : padding,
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

class _MarginStarsPainter extends CustomPainter {
  const _MarginStarsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    const step = 46.0;
    for (var y = step / 2; y < size.height; y += step) {
      _drawEightStar(canvas, Offset(size.width / 2, y), 9, paint);
    }
  }

  void _drawEightStar(Canvas canvas, Offset center, double r, Paint paint) {
    for (final turn in [0.0, math.pi / 4]) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final angle = turn + i * math.pi / 2;
        final point = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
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
    canvas.drawCircle(center, 1.6, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarginStarsPainter oldDelegate) =>
      oldDelegate.color != color;
}
