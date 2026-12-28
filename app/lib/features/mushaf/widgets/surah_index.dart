import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// فهرس السور مع بحث فوري؛ اختيار سورة يفتح صفحتها.
class SurahIndex extends StatefulWidget {
  const SurahIndex({
    super.key,
    required this.selectedNumber,
    required this.onSelect,
  });

  final int selectedNumber;
  final ValueChanged<SurahSample> onSelect;

  @override
  State<SurahIndex> createState() => _SurahIndexState();
}

class _SurahIndexState extends State<SurahIndex> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = kSurahIndexSample
        .where((s) => _query.isEmpty || s.name.contains(_query.trim()))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Expanded(
              child: Text(
                'فهرس السور',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            SampleTag(label: 'فهرس نموذج مختصر'),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          onChanged: (value) => setState(() => _query = value),
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            hintText: 'ابحث باسم السورة',
            hintStyle: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              color: AppColors.goldDark,
            ),
            prefixIcon: const Padding(
              padding: EdgeInsets.all(12),
              child: HamishIconView(
                icon: HamishIcon.search,
                size: 24,
                color: AppColors.mosque,
              ),
            ),
            filled: true,
            fillColor: AppColors.paperWarm,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.gold),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.gold),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.mosque, width: 2),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (results.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'لا سورة بهذا الاسم في الفهرس النموذج، جرّب كلمة أقصر.',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                color: AppColors.goldDark,
              ),
            ),
          )
        else
          for (final surah in results)
            _SurahRow(
              surah: surah,
              selected: surah.number == widget.selectedNumber,
              onTap: () => widget.onSelect(surah),
            ),
      ],
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({
    required this.surah,
    required this.selected,
    required this.onTap,
  });

  final SurahSample surah;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'سورة ${surah.name}، ${surah.ayahCount} آية، ${surah.revelation}'
          '${selected ? '، مفتوحة الآن' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.mist : Colors.transparent,
            border: const Border(
              bottom: BorderSide(color: AppColors.paperWarm, width: 1),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? AppColors.mosque : AppColors.goldDark,
                    width: selected ? 2 : 1.2,
                  ),
                  color: AppColors.paper,
                ),
                child: Text(
                  '${surah.number}',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah.name,
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      '${surah.ayahCount} آية · ${surah.revelation}'
                      '${selected ? ' · مفتوحة الآن' : ''}',
                      style: const TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.goldDark,
                      ),
                    ),
                  ],
                ),
              ),
              const HamishIconView(
                icon: HamishIcon.chevron,
                size: 22,
                color: AppColors.goldDark,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
