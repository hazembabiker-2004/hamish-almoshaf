import 'package:flutter/material.dart';

import 'package:hamish_almushaf/core/theme/app_colors.dart';

/// أصل البورتريه التوضيحي العام لمن لا صورة حقيقية مرخصة له.
///
/// صورة واحدة زودها حازم في 2026-12-29، قصت على حدود دائرتها
/// تماماً بلا هامش أبيض (زواياها شفافة) وصغرت WebP ‏400×400.
/// هي رسم عام لا يمثل شيخاً بعينه ولا يقدم على أنه صورة القارئ،
/// والصورة الحقيقية المرخصة وحدها تسبقها حيث وجدت لأصحابها.
const String kGenericReciterPortraitAsset =
    'assets/reciters/generic-reciter-portrait.webp';

/// بورتريه شيخ بلا صورة حقيقية مرخصة: البورتريه التوضيحي
/// العام نفسه في كل موضع (قراء ومشغل وألواح)، يملأ دائرته
/// من الحافة إلى الحافة بلا أبيض زائد.
class ReciterPortrait extends StatelessWidget {
  const ReciterPortrait({super.key, this.seed = 0, this.semanticLabel});

  /// بقية توافق مع مواضع النداء؛ لم يعد يغير الشكل، فالبورتريه
  /// العام واحد لكل من لا صورة مرخصة له بأمر حازم.
  final int seed;

  /// بقية توافق مع مواضع النداء؛ وسم الوصول يبقى محايداً عمداً
  /// فلا ينسب الرسم العام إلى شيخ بعينه مهما مرر النداء.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      kGenericReciterPortraitAsset,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      semanticLabel: 'بورتريه قارئ توضيحي عام',
      // غياب الأصل لأي سبب يعيد مساحة هادئة بلون الهوية،
      // فلا تنكسر البطاقة ولا تظهر علامة خطأ للمستخدم.
      errorBuilder: (context, error, stackTrace) => ColoredBox(
        color: AppColors.mosque,
        child: Icon(Icons.person, color: AppColors.gold),
      ),
    );
  }
}

/// تنبيه صغير يرافق البورتريهات بصدق: العام لا يمثل أحداً.
class ReciterPortraitNote extends StatelessWidget {
  const ReciterPortraitNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'من لا صورة حقيقية مرخّصة له يظهر ببورتريه توضيحي عام '
      'لا يمثل شيخاً بعينه.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'IBMPlexSansArabic',
        fontSize: 14,
        height: 1.7,
        color: AppColors.ink.withValues(alpha: 0.72),
      ),
    );
  }
}
