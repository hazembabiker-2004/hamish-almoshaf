import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// بطاقة قارئ على بنية أنصت بهوية هامش المصحف: صورة دائرية
/// متقدمة بحلقتين ذهبيتين وهالة هادئة ووسم حالة، والاسم تحتها
/// مكتوباً كبيراً، والرواية والبلد أو المصدر تحت الاسم، وزر فتح
/// مكتوب ونجمة مفضل باسمها. الصورة الحقيقية المرخصة إن وجدت،
/// وإلا البورتريه المرسوم في الدائرة نفسها بلا ادعاء. الضغط على
/// الدائرة أو الزر يفتح لوح القارئ من الأسفل بصورته كبيرة.
class ReciterCard extends StatelessWidget {
  const ReciterCard({
    super.key,
    required this.reciter,
    required this.favorite,
    required this.actionLabel,
    required this.onOpen,
    required this.onToggleFavorite,
  });

  final Reciter reciter;
  final bool favorite;
  final String actionLabel;
  final VoidCallback onOpen;
  final VoidCallback onToggleFavorite;

  String get _statusLabel => reciter.collecting
      ? 'قيد الجمع'
      : reciter.completeMushaf
          ? 'مصحف كامل'
          : '${reciter.playableSurahs.length} سورة';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.gold, width: 1.2),
        borderRadius: BorderRadius.circular(22),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Semantics(
              button: true,
              label: 'افتح صفحة الشيخ ${reciter.name}، ${reciter.riwaya}',
              onTap: onOpen,
              child: ExcludeSemantics(
                child: InkWell(
                  onTap: onOpen,
                  customBorder: const CircleBorder(),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        padding: const EdgeInsets.all(5),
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
                          border: Border.all(color: AppColors.gold, width: 2.5),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppColors.goldDark.withValues(alpha: 0.22),
                              blurRadius: 16,
                              offset: const Offset(0, 7),
                            ),
                          ],
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.goldDark.withValues(alpha: 0.65),
                              width: 1.4,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: DrawnPortrait(
                            seed: reciter.portraitSeed,
                            photoAsset: reciter.photoAsset,
                            height: 70,
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        end: -6,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: reciter.collecting
                                ? AppColors.paperWarm
                                : AppColors.mosque,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.gold),
                          ),
                          child: Text(
                            _statusLabel,
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: reciter.collecting
                                  ? AppColors.goldDark
                                  : AppColors.paper,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            reciter.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 19.5,
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            reciter.note,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.55,
              fontWeight: FontWeight.w600,
              color: AppColors.goldDark,
            ),
          ),
          Text(
            reciter.riwaya,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13.5,
              height: 1.55,
              fontWeight: FontWeight.w600,
              color: AppColors.ink.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 12),
          // زران مكدسان بعرض البطاقة: جنباً إلى جنب في عمود
          // ضيق كان يكسر «افتح صفحته» حروفاً عمودية.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton(
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(
                actionLabel,
                textAlign: TextAlign.center,
                maxLines: 2,
                softWrap: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            button: true,
            selected: favorite,
            label: favorite
                ? 'إزالة ${reciter.name} من المفضلين'
                : 'جعل ${reciter.name} مفضلاً',
            onTap: onToggleFavorite,
            child: ExcludeSemantics(
              child: InkWell(
                onTap: onToggleFavorite,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: favorite ? AppColors.mist : AppColors.paperWarm,
                    border: Border.all(color: AppColors.goldDark),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      HamishIconView(
                        icon: HamishIcon.star,
                        size: 28,
                        color: favorite ? AppColors.goldDark : AppColors.mosque,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          favorite ? 'مفضل' : 'فضّله',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
