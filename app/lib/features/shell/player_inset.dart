import 'package:flutter/material.dart';

/// مساحة المشغل السفلي المحفوظة، ينشرها هيكل التطبيق لكل
/// صفحة وباب وشاشة فوق الأبواب.
///
/// كيف لا يقص المشغل أي محتوى؟ المشغل مركّب في
/// `bottomNavigationBar` لا عائماً فوق الجسم، فيحجز ارتفاعه
/// كاملاً خارج منطقة الصفحات أصلاً: لا بطاقة ولا زر ولا
/// هدف عدّ يمر تحته أبداً. فوق ذلك يضيف الهيكل حشواً
/// سفلياً ديناميكياً ([contentClearance]) حول الصفحات كلها
/// يظهر متزامناً مع صعود المشغل ويختفي بنزوله، فلا يلتصق
/// آخر عنصر في أي صفحة بالمشغل ولا يقص عند ظهوره فجأة.
///
/// استعمال الصفحات عند الحاجة (عنصر مثبت أسفلها أو لوح
/// سفلي يريد إزاحة بمقدار المشغل): اقرأ [reservedHeight]
/// بدل تخمين رقم ثابت، فهو الارتفاع المقاس فعلياً ويكبر
/// مع خط النظام المكبر:
/// ```dart
/// final double player = HamishPlayerInset.of(context).reservedHeight;
/// ```
/// بلا هيكل فوق الصفحة (اختبار معزول) يعيد [of] صفراً آمناً.
class HamishPlayerInset extends InheritedWidget {
  const HamishPlayerInset({
    super.key,
    required this.reservedHeight,
    required super.child,
  });

  /// ارتفاع المشغل المقاس فعلياً الآن؛ صفر عند خموله
  /// واختفائه، ويتحرك إطاراً بإطار أثناء صعوده ونزوله.
  final double reservedHeight;

  /// هل المشغل ظاهر أو في طريقه للظهور؟
  bool get playerVisible => reservedHeight > 0.5;

  /// خلوص سفلي إضافي فوق المساحة المحجوزة، يتناسب مع
  /// تقدم ظهور المشغل حتى يتحرك المحتوى والمشغل معاً بلا
  /// قفزة، ويقف عند [maxClearance] مهما كبر خط النظام.
  double get contentClearance => clearanceFor(reservedHeight);

  /// [contentClearance] لارتفاع مقاس بعينه، يستعمله الهيكل
  /// أثناء بناء الحشو قبل نشر النطاق نفسه.
  static double clearanceFor(double reservedHeight) =>
      (reservedHeight / _fullPlayerHeight).clamp(0.0, 1.0) * maxClearance;

  /// أقصى خلوص سفلي يضاف حول الصفحات عند ظهور المشغل.
  static const double maxClearance = 20;

  /// ارتفاع المشغل المعتاد بلا تكبير خط، مرجع تناسب
  /// [contentClearance] وحده لا رقم يعتمد عليه في المقاسات.
  static const double _fullPlayerHeight = 64;

  /// مساحة المشغل في هذا السياق، أو صفر آمن بلا هيكل.
  static HamishPlayerInset of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<HamishPlayerInset>() ??
        const HamishPlayerInset(reservedHeight: 0, child: SizedBox.shrink());
  }

  @override
  bool updateShouldNotify(HamishPlayerInset oldWidget) =>
      reservedHeight != oldWidget.reservedHeight;
}
