import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_motion.dart';

/// نطاق تمرير مستقل لصفحة واحدة: متحكم تمرير أساسي خاص
/// بها ودلو PageStorage خاص بها، فلا تتشارك الصفحات
/// متحكم التمرير الأساسي الواحد الذي كان ينزل بقية
/// الصفحات بموضع من مرّر قبلها (القراء مثلاً). كل باب
/// وشاشة فوق الأبواب يلف بهذا النطاق بمعرف ثابت، فموضع
/// كل صفحة لها وحدها: يبقى عند العودة إليها ما دامت
/// حية، ولا يرث موضع غيرها ولا يورثه. الصفحات ذات
/// متحكم صريح (القراء والأذكار) يبقى متحكمها كما هو،
/// ونطاقها يحكم تمريراتها الأساسية الداخلية ودلوها.
///
/// لا مفتاح PageStorage على النطاق نفسه أبداً: كان
/// المفتاح يجعل كل تمرير بلا مفتاح خاص داخل الصفحة
/// (القائمة الرئيسية وسكة القراء الأفقية وشرائح
/// التصنيفات وشبكات الحضور) يتشارك معرّف تخزين واحداً
/// في الدلو، فيكتب كل منها موضعه فوق موضع الآخر عند
/// انتهاء تمريره، وأي تمرير يعاد بناؤه (تبديل تصنيف أو
/// فرع تحميل) يرث موضع غيره وينزل به. بلا مفتاح على
/// النطاق يكون معرّف التمريرات بلا مفتاح فارغاً فلا
/// تكتب ولا تقرأ شيئاً، ومتحكم النطاق نفسه
/// keepScrollOffset: false فموضع الصفحة يعيش في
/// موضع تمريرها الحي وحده ما دامت حية، ولا ينتقل عبر
/// التخزين إلى تمرير آخر ولا إلى صفحة أخرى. من أراد
/// حفظ موضع تمرير بعينه عبر إعادة بنائه يعطيه مفتاح
/// PageStorage خاصاً به وحده (كما في الأسماء والأدعية)
/// فيحفظ في دلو صفحته بمعرّفه وحده.
class HamishPageScrollScope extends StatefulWidget {
  const HamishPageScrollScope({
    super.key,
    required this.pageId,
    required this.child,
  });

  /// معرف ثابت للصفحة يميز نطاقها عن كل صفحة أخرى.
  final String pageId;
  final Widget child;

  @override
  State<HamishPageScrollScope> createState() => HamishPageScrollScopeState();
}

/// حالة نطاق تمرير صفحة واحدة؛ يمسكها الهيكل بمفتاح لكل
/// باب ليعيد صفحته لأعلاها عند ضغط بابها المفتوح أصلاً.
class HamishPageScrollScopeState extends State<HamishPageScrollScope> {
  // keepScrollOffset: false: موضع الصفحة في تمريرها
  // الحي وحده، فلا يكتب في دلو التخزين ولا يقرأ منه
  // موضع تمرير آخر عند إعادة بناء أي تمرير فيها.
  final ScrollController _controller =
      ScrollController(keepScrollOffset: false);
  final PageStorageBucket _bucket = PageStorageBucket();

  /// عودة هادئة لأعلى الصفحة بمدة التمرير الموحدة، وفورية
  /// مع تقليل الحركة. صفحة بمتحكم صريح خاص (القراء
  /// والأذكار) لا يرتبط متحكمها الأساسي بتمريرها الرئيسي،
  /// فتكون العودة بلا أثر عندها ولا تكسر موضعها.
  void scrollToTop() {
    if (!_controller.hasClients || _controller.offset <= 0) {
      return;
    }
    final Duration duration =
        HamishMotion.durationFor(context, HamishMotion.scroll);
    if (duration == Duration.zero) {
      _controller.jumpTo(0);
    } else {
      unawaited(
        _controller.animateTo(
          0,
          duration: duration,
          curve: HamishMotion.curve,
        ),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageStorage(
      bucket: _bucket,
      child: PrimaryScrollController(
        controller: _controller,
        child: widget.child,
      ),
    );
  }
}
