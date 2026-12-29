import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/widgets/reciter_portrait.dart';

/// صورة الشيخ في دوائر القراء وألواحهم بالارتفاع والعرض الكامل.
///
/// إن وُجدت صورة حقيقية مرخصة موثقة المصدر في الأصل المحلي
/// [photoAsset] تحت `assets/reciters/` ظهرت هي مقصوصة من
/// أعلاها فلا يضيع الوجه، وإلا ظهر البورتريه التوضيحي العام
/// الذي زوده حازم في الموضع والحجم نفسيهما، وهو رسم عام لا
/// يمثل شيخاً بعينه ولا يقدم على أنه صورة القارئ. لا صورة
/// بلا ترخيص موثق، ووسم الوصول محايد لا يدّعي أياً منهما.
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
              alignment: Alignment.topCenter,
              semanticLabel: 'بورتريه القارئ',
              // غياب الملف أو عدم إعلان المجلد في pubspec بعد يعيد
              // المرسوم بهدوء، فلا تنكسر البطاقة أبداً.
              errorBuilder: (context, error, stackTrace) => drawn,
            ),
    );
  }
}
