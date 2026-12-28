import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/drawn_portrait.dart';

/// صفحة القارئ تفتح من الأسفل: صورة بارزة واسمه وسوره،
/// وتشغيل نموذج يعمل أساسياً بحالة مكتوبة.
class ReciterSheet extends StatefulWidget {
  const ReciterSheet({super.key, required this.reciter});

  final ReciterSample reciter;

  @override
  State<ReciterSheet> createState() => _ReciterSheetState();
}

class _ReciterSheetState extends State<ReciterSheet> {
  String? _playingSurah;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 52,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: DrawnPortrait(
                  seed: widget.reciter.portraitSeed,
                  height: 210,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.reciter.name,
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SampleTag(),
                ],
              ),
              Text(
                widget.reciter.note,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'الصورة مرسومة نموذجاً حتى ترخص صورة القارئ الحقيقية، '
                'والتلاوات تدخل بحزم تنزيل اختيارية تحفظ في تخزين هاتفك العام.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.ink,
                ),
              ),
              const SectionTitle(title: 'سوره'),
              for (final (name, tag) in kReciterSurahsSample)
                _SurahPlayRow(
                  name: name,
                  tag: tag,
                  playing: _playingSurah == name,
                  onTap: () => setState(() {
                    _playingSurah = _playingSurah == name ? null : name;
                  }),
                ),
              const SizedBox(height: 16),
              SizedBox(
                height: 52,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosque,
                    side: const BorderSide(color: AppColors.mosque, width: 1.4),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('إغلاق صفحة القارئ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahPlayRow extends StatelessWidget {
  const _SurahPlayRow({
    required this.name,
    required this.tag,
    required this.playing,
    required this.onTap,
  });

  final String name;
  final String tag;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: playing,
      label: playing ? 'إيقاف سورة $name' : 'تشغيل سورة $name',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: playing ? AppColors.mist : AppColors.paperWarm,
            border: Border.all(
              color: playing ? AppColors.mosque : AppColors.gold,
              width: playing ? 1.6 : 1,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              HamishIconView(
                icon: playing ? HamishIcon.pause : HamishIcon.play,
                size: 28,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'سورة $name',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Text(
                playing ? 'يُشغَّل الآن · $tag' : 'اضغط للتشغيل · $tag',
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
