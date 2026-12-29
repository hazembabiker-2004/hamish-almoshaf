import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// لوح ميزة يظهر من الأسفل بأنيميشن إسلامي سلس جداً:
/// صعود هادئ بمنحنى خروج ناعم مع تلاشٍ ونجمة هامش صغيرة
/// تنفتح فوق مقبض مذهب، فلا قفز ولا زحمة على الصفحة.
/// كل ميزة آية تحتاج مساحة (تفسير، كلمة كلمة، مشاركة،
/// استماع ومتابعة) ولوح المشغل الكامل تفتح من هنا وحدها،
/// فيبقى إيقاع الظهور واحداً في التطبيق كله. مع تقليل
/// الحركة يظهر اللوح فوراً بلا حركة.
Future<T?> showAyahFeatureSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    sheetAnimationStyle: reduceMotion
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 520),
            reverseDuration: Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
    builder: (BuildContext sheetContext) {
      return AyahFeatureSheet(title: title, child: builder(sheetContext));
    },
  );
}

/// هيكل اللوح السفلي: مقبض مذهب ونجمة هامش تنفتح بسلاسة
/// وعنوان مكتوب وزر إغلاق مكتوب، والمحتوى يمرر إن طال فلا
/// يفيض عن الشاشة ولا يزحم ما تحته.
class AyahFeatureSheet extends StatelessWidget {
  const AyahFeatureSheet({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // نجمة الهامش تنفتح دوراناً وتكبيراً هادئين عند
            // ظهور اللوح، زخرفة إسلامية واحدة بلا زحمة.
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 640),
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double t, Widget? child) {
                  return Opacity(
                    opacity: t,
                    child: Transform.rotate(
                      angle: (1 - t) * 0.6,
                      child: Transform.scale(
                        scale: 0.55 + 0.45 * t,
                        child: child,
                      ),
                    ),
                  );
                },
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: 30,
                  color: AppColors.goldDark,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mosqueDark,
                      ),
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'إغلاق $title',
                  onTap: () => Navigator.of(context).pop(),
                  child: ExcludeSemantics(
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints:
                            const BoxConstraints(minWidth: 76, minHeight: 56),
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paperWarm,
                          border: Border.all(color: AppColors.goldDark),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'إغلاق',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(height: 1, color: AppColors.gold),
            const SizedBox(height: 16),
            // المحتوى يصعد ويتلاشى داخل اللوح نفسه بعد
            // استقراره، فتقرأ العين العنوان ثم الميزة.
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: reduceMotion ? 1 : 0, end: 1),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 560),
              curve: Curves.easeOutCubic,
              builder: (BuildContext context, double t, Widget? child) {
                return Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, 18 * (1 - t)),
                    child: child,
                  ),
                );
              },
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
