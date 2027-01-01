import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// بطاقة مواقيت بهوية ودجت المواقيت نفسها حرفياً، بأمر
/// حازم: تصميم صفحة المواقيت وتصميم الودجت تصميم واحد
/// يراه المستخدم كذلك في المكانين.
///
/// عناصر الهوية الموحدة (يطابقها وكيل الودجت في
/// `widget_background.xml` وتخطيطات `widget_prayer_*`):
/// - ورق عاجي `#FFFDF4` (بطاقة اللوحة) بزوايا 20.
/// - حد ذهبي `#B08A3C` بعرض 1.5 وخط مسجدي `#17573A`
///   رفيع بعرض 1 على الحافة نفسها.
/// - خط ذهبي فاتح `#F0DFAE` داخلي مزاح 5 بزوايا 16.
/// - حشوة محتوى 16 من الحافة كما الودجت.
/// - رأس: أيقونة مئذنة 36، عنوان أخضر مسجدي عريض،
///   واسم التطبيق بخط الرقعة ذهبياً داكناً `#7A5A1E`
///   في الطرف المقابل.
/// - نص رئيسي أخضر عميق `#0E3D28`، وثانوي حبر
///   `#2B2118`، وثالث ذهبي داكن `#7A5A1E`، بخط
///   IBM Plex Sans Arabic وعناوين الصلوات بالأميري.
/// الألوان تقرأ من لوحة التطبيق فتنقلب ليلاً معه،
/// وقيمها الفاتحة هي قيم الودجت نفسها.
class PrayerWidgetCard extends StatelessWidget {
  const PrayerWidgetCard({
    super.key,
    required this.child,
    this.title,
    this.icon = HamishIcon.minaret,
    this.padding = const EdgeInsets.all(11),
  });

  final Widget child;

  /// عنوان الرأس كما عنوان الودجت؛ بلا عنوان لا رأس.
  final String? title;
  final HamishIcon icon;

  /// حشوة داخل الخط الذهبي الداخلي؛ مع إزاحته 5 يصير
  /// مجموعها من الحافة 16 كما حشوة الودجت.
  final EdgeInsets padding;

  /// ذهب حد الودجت وذهبه الفاتح الداخلي بقيمتيهما.
  static const Color widgetGold = Color(0xFFB08A3C);
  static const Color widgetGoldLight = Color(0xFFF0DFAE);

  @override
  Widget build(BuildContext context) {
    final Color goldBorder = AppColors.night ? AppColors.gold : widgetGold;
    final Color goldInner = AppColors.night
        ? AppColors.gold.withValues(alpha: 0.45)
        : widgetGoldLight;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: goldBorder, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.mosque, width: 1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          margin: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            border: Border.all(color: goldInner, width: 1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (title != null) ...[
                  PrayerWidgetHeader(title: title!, icon: icon),
                  const SizedBox(height: 8),
                ],
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// رأس بطاقة المواقيت كما رأس الودجت: مئذنة 36 وعنوان
/// مسجدي عريض واسم التطبيق بالرقعة ذهبياً في الطرف
/// المقابل. يستعمل داخل البطاقة وفوق صفوف المواقيت.
class PrayerWidgetHeader extends StatelessWidget {
  const PrayerWidgetHeader({
    super.key,
    required this.title,
    this.icon = HamishIcon.minaret,
  });

  final String title;
  final HamishIcon icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        HamishIconView(
          icon: icon,
          size: 36,
          color: AppColors.mosque,
        ),
        const SizedBox(width: 8),
        Expanded(
          // العنوان كاملاً دائماً يلتف على سطرين عند الحاجة،
          // بلا نقاط قص تخفي آخره أبداً.
          child: Text(
            title,
            softWrap: true,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.mosque,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: ExcludeSemantics(
            child: Text(
              'هامش المصحف',
              softWrap: true,
              style: TextStyle(
                fontFamily: 'ArefRuqaa',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.4,
                color: AppColors.goldDark,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
