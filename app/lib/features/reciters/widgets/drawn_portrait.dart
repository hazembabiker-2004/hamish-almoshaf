import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';

/// غلاف رقيق حول ReciterPortrait من core/widgets يثبّت الارتفاع والعرض
/// الكامل لبطاقات القراء وألواحهم، والصورة مرسومة نموذجاً حتى ترخص
/// صور القراء الحقيقية فتحل في الموضع والحجم نفسيهما.
class DrawnPortrait extends StatelessWidget {
  const DrawnPortrait({super.key, required this.seed, this.height = 150});

  final int seed;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ReciterPortrait(
        seed: seed,
        semanticLabel: 'صورة مرسومة نموذج للقارئ',
      ),
    );
  }
}
