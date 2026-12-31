import 'package:flutter/material.dart';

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
  State<HamishPageScrollScope> createState() => _HamishPageScrollScopeState();
}

class _HamishPageScrollScopeState extends State<HamishPageScrollScope> {
  final ScrollController _controller = ScrollController();
  final PageStorageBucket _bucket = PageStorageBucket();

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
