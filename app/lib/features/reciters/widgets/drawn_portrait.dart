import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';

/// صورة القارئ في بطاقات القراء وألواحهم بالارتفاع والعرض الكامل.
///
/// إن وُجدت صورة حقيقية مرخصة في الأصل المحلي [photoAsset] تحت
/// `assets/reciters/` ظهرت هي، وإلا ظهر البورتريه المرسوم في
/// الموضع والحجم نفسيهما. لا تقدَّم صورة مولّدة على أنها حقيقية،
/// ووسم الوصول محايد لا يدّعي أياً منهما.
class DrawnPortrait extends StatelessWidget {
  const DrawnPortrait({
    super.key,
    required this.seed,
    this.photoAsset,
    this.height = 150,
  });

  final int seed;

  /// مسار الصورة الحقيقية المحلية إن وُضعت، وإلا `null`.
  final String? photoAsset;
  final double height;

  @override
  Widget build(BuildContext context) {
    final drawn = ReciterPortrait(
      seed: seed,
      semanticLabel: 'بورتريه القارئ',
    );
    final asset = photoAsset;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: asset == null
          ? drawn
          : Image.asset(
              asset,
              fit: BoxFit.cover,
              semanticLabel: 'بورتريه القارئ',
              // غياب الملف أو عدم إعلان المجلد في pubspec بعد يعيد
              // المرسوم بهدوء، فلا تنكسر البطاقة أبداً.
              errorBuilder: (context, error, stackTrace) => drawn,
            ),
    );
  }
}
