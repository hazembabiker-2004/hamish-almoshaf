import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// شيخ واحد: دائرة صورة واسمه تحتها فقط، على بنية أنصت
/// بهوية هامش المصحف، مهما تعددت رواياته فلا مربع ولا نص
/// زائد. حلقة ذهبية رفيعة وحلقة داخلية هادئة وظل خفيف،
/// والمفضل حلقته أسمك بلون المسجد. الضغط يفتح صفحة الشيخ
/// وفيها رواياته للاختيار، والضغط المطول يبدل المفضلة.
class ReciterCard extends StatelessWidget {
  const ReciterCard({
    super.key,
    required this.reciter,
    required this.favorite,
    required this.actionLabel,
    required this.onOpen,
    required this.onToggleFavorite,
    this.mushafs,
  });

  /// المصحف الممثّل للشيخ: به اسمه وصورته في الدائرة.
  final Reciter reciter;

  /// مصاحف الشيخ كلها إن تعددت رواياته؛ تذكر لقارئ الشاشة
  /// وحده، ولا تظهر نصاً في البطاقة.
  final List<Reciter>? mushafs;
  final bool favorite;

  /// فعل الضغط كما يقرأه قارئ الشاشة، مثل «افتح صفحته».
  final String actionLabel;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double diameter =
            math.min(104, math.max(64, constraints.maxWidth * 0.84));
        return Semantics(
          button: true,
          selected: favorite,
          label: mushafs != null && mushafs!.length > 1
              ? '$actionLabel: ${reciter.name}، '
                  'له ${mushafs!.length} روايات تختار من صفحته'
              : '$actionLabel: ${reciter.name}، ${reciter.riwayaLabel}',
          onTap: onOpen,
          onLongPress: onToggleFavorite,
          child: ExcludeSemantics(
            child: InkWell(
              onTap: onOpen,
              onLongPress: onToggleFavorite,
              customBorder: const CircleBorder(),
              splashColor: AppColors.mist.withValues(alpha: 0.55),
              highlightColor: AppColors.mist.withValues(alpha: 0.35),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Container(
                    width: diameter,
                    height: diameter,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          AppColors.paperWarm,
                          AppColors.mist,
                        ],
                      ),
                      border: Border.all(
                        color: favorite ? AppColors.mosque : AppColors.gold,
                        width: favorite ? 3.2 : 2.2,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: AppColors.goldDark.withValues(alpha: 0.20),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.goldDark.withValues(alpha: 0.55),
                          width: 1.2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: DrawnPortrait(
                        seed: reciter.portraitSeed,
                        photoAsset: reciter.photoAsset ??
                            mushafs
                                ?.where((Reciter m) => m.photoAsset != null)
                                .firstOrNull
                                ?.photoAsset,
                        height: diameter - 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    reciter.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 17.5,
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
