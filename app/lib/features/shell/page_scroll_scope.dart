import 'dart:async';

import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_motion.dart';

/// نطاق تمرير مستقل لصفحة واحدة: متحكم تمرير أساسي خاص
/// بها ودلو PageStorage خاص ومفتاح تخزين بمعرفها، فلا
/// تتشارك الصفحات متحكم التمرير الأساسي الواحد الذي كان
/// ينزل بقية الصفحات بموضع من مرّر قبلها (القراء مثلاً).
/// كل باب وشاشة فوق الأبواب يلف بهذا النطاق بمعرف ثابت،
/// فموضع كل صفحة لها وحدها: يبقى عند العودة إليها ما
/// دامت حية، ولا يرث موضع غيرها ولا يورثه. الصفحات ذات
/// متحكم صريح (القراء والأذكار) يبقى متحكمها كما هو،
/// ونطاقها يحكم تمريراتها الأساسية الداخلية ودلوها.
class HamishPageScrollScope extends StatefulWidget {
  const HamishPageScrollScope({
    super.key,
    required this.pageId,
    required this.child,
  });

  /// معرف ثابت للصفحة يميز مفتاح تخزينها عن كل صفحة أخرى.
  final String pageId;
  final Widget child;

  @override
  State<HamishPageScrollScope> createState() => HamishPageScrollScopeState();
}

/// حالة نطاق تمرير صفحة واحدة؛ يمسكها الهيكل بمفتاح لكل
/// باب ليعيد صفحته لأعلاها عند ضغط بابها المفتوح أصلاً.
class HamishPageScrollScopeState extends State<HamishPageScrollScope> {
  final ScrollController _controller = ScrollController();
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
        child: KeyedSubtree(
          key: PageStorageKey<String>('hamish-page-${widget.pageId}'),
          child: widget.child,
        ),
      ),
    );
  }
}
