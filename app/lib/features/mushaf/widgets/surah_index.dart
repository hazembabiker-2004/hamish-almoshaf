import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/arabic_search.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';

/// فهرس السور الكامل من بيانات المصحف مع بحث فوري بالاسم أو الرقم؛
/// اختيار سورة يفتح صفحتها.
class SurahIndex extends StatefulWidget {
  const SurahIndex({
    super.key,
    required this.surahs,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Surah> surahs;
  final int selectedId;
  final ValueChanged<Surah> onSelect;

  @override
  State<SurahIndex> createState() => _SurahIndexState();
}

class _SurahIndexState extends State<SurahIndex> {
  String _query = '';
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    setState(() => _query = '');
  }

  List<Surah> get _results {
    final query = normalizeArabic(_query);
    if (query.isEmpty) return widget.surahs;
    return widget.surahs.where((surah) {
      return normalizeArabic(surah.nameAr).contains(query) ||
          '${surah.id}' == query;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _controller,
          onChanged: (value) => setState(() => _query = value),
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            labelText: 'بحث في فهرس السور',
            hintText: 'ابحث باسم السورة أو رقمها',
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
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
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: OutlinedButton(
            onPressed: _query.trim().isEmpty ? null : _clear,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.mosqueDark,
              side: const BorderSide(color: AppColors.goldDark, width: 1.4),
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('امسح بحث السور'),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            _query.trim().isEmpty
                ? 'كل سور المصحف: ${results.length} '
                    '${results.length == 2 ? 'سورتان' : 'سورة'}، '
                    'اضغط السورة لفتح صفحتها.'
                : 'وجدنا ${results.length} '
                    '${results.length == 1 ? 'سورة' : 'سور'} بهذا البحث.',
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (results.isEmpty) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'لا سورة بهذا الاسم، جرّب كلمة أقصر أو رقم السورة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton(
              onPressed: _clear,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('امسح البحث وأظهر كل السور'),
            ),
          ),
        ] else
          for (final surah in results)
            _SurahRow(
              surah: surah,
              selected: surah.id == widget.selectedId,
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

  final Surah surah;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'سورة ${surah.nameAr}، ${surah.ayahCount} آية، '
          '${revelationLabel(surah.revelationType)}'
          '${selected ? '، مفتوحة الآن' : ''}',
      onTap: onTap,
      child: ExcludeSemantics(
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
                    '${surah.id}',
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
                        surah.nameAr,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 21,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        '${surah.ayahCount} آية · '
                        '${revelationLabel(surah.revelationType)}'
                        '${selected ? ' · مفتوحة الآن' : ''}',
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const HamishIconView(
                    icon: HamishIcon.check,
                    size: 24,
                    color: AppColors.mosque,
                  )
                else
                  const HamishIconView(
                    icon: HamishIcon.chevron,
                    size: 22,
                    color: AppColors.goldDark,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
