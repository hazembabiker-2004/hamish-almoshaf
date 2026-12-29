import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// لوح «استمع وتابع» من الأسفل: المشايخ الثلاثة أصحاب
/// توقيتات آية بآية، يبدأ أحدهم من الآية المختارة وتتابع
/// الصفحة آيته وكلمتها بسلاسة آية بعد آية حتى آخر السورة
/// ثم التي بعدها، والمشغل الواحد ظاهر في كل الشاشات.
/// من لا توقيتات له لا يدّعى له تتبع كلمة أو آية.
class ListenSheet extends StatelessWidget {
  const ListenSheet({
    super.key,
    required this.surah,
    required this.ayah,
    required this.activeTeacherId,
    required this.isPlaying,
    required this.onChoose,
    required this.onPauseResume,
    required this.onStop,
  });

  final Surah surah;
  final Ayah ayah;

  /// شيخ المتابعة الجارية إن وجدت.
  final String? activeTeacherId;
  final bool isPlaying;
  final ValueChanged<Reciter> onChoose;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'من الآية ${ayah.ayahNo} من سورة ${surah.nameAr}، '
          'وتتابع الصفحة الآية والكلمة مع الشيخ آية بعد آية.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            height: 1.7,
            fontWeight: FontWeight.w600,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 14),
        for (final Reciter teacher in kTeachers) ...[
          _TeacherRow(
            teacher: teacher,
            active: teacher.id == activeTeacherId,
            isPlaying: isPlaying,
            onTap: () => onChoose(teacher),
          ),
          const SizedBox(height: 10),
        ],
        if (activeTeacherId != null) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: FilledButton.icon(
                    onPressed: onPauseResume,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.mosque,
                      foregroundColor: AppColors.paper,
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    icon: HamishIconView(
                      icon: isPlaying ? HamishIcon.pause : HamishIcon.play,
                      size: 24,
                      color: AppColors.paper,
                    ),
                    label: Text(isPlaying ? 'إيقاف مؤقت' : 'استئناف المتابعة'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: OutlinedButton(
                    onPressed: onStop,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosque,
                      side: BorderSide(color: AppColors.mosque, width: 1.4),
                      textStyle: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    child: const Text('إيقاف المتابعة'),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 6),
        Text(
          'تلاوة آية آية من مشروع تلاوات سودانية آية بآية '
          'المرخص CC BY-NC-ND 4.0 وقفاً، بتوقيتات المصدر '
          'نفسه، مع ذكر القارئ والمصدر وبلا تعديل في التلاوة.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            height: 1.6,
            fontWeight: FontWeight.w600,
            color: AppColors.goldDark,
          ),
        ),
      ],
    );
  }
}

class _TeacherRow extends StatelessWidget {
  const _TeacherRow({
    required this.teacher,
    required this.active,
    required this.isPlaying,
    required this.onTap,
  });

  final Reciter teacher;
  final bool active;
  final bool isPlaying;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: active
          ? '${teacher.name}، يتابع معك الآن'
          : 'استمع وتابع مع ${teacher.name}',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: active ? AppColors.mist : AppColors.paperWarm,
              border: Border.all(
                color: active ? AppColors.mosque : AppColors.goldDark,
                width: active ? 1.6 : 1.2,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold, width: 2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: DrawnPortrait(
                    seed: teacher.portraitSeed,
                    photoAsset: teacher.photoAsset,
                    height: 56,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        teacher.name,
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        active
                            ? (isPlaying
                                ? 'يُتلى الآن وتتابع الصفحة معه'
                                : 'متوقف مؤقتاً عند آيتك')
                            : 'مصحف كامل آية آية · متابعة كلمة وآية',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                HamishIconView(
                  icon:
                      active && isPlaying ? HamishIcon.pause : HamishIcon.play,
                  size: 28,
                  color: AppColors.mosque,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
