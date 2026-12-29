import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/arabic_search.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';

/// فهرس السور الكامل من بيانات المصحف مع بحث فوري بالاسم أو الرقم؛
/// اختيار سورة يفتح صفحتها. القائمة افتراضية كسولة وأسماؤها
/// المطبّعة مخزنة، فلا يبنى 114 صفاً ولا يطبّع 114 اسماً
/// مع كل حرف.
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

  // أسماء مطبّعة ونتائج مخزنة: التطبيع مرة واحدة لكل قائمة
  // سور لا مع كل حرف يكتبه المستخدم في 114 اسماً، والنتائج
  // نفسها تعاد ما لم يتغير البحث أو القائمة.
  List<Surah>? _normalizedFor;
  List<String> _normalizedNames = const <String>[];
  String? _resultsQuery;
  List<Surah>? _resultsFor;
  List<Surah> _resultsCache = const <Surah>[];
  Map<int, int> _resultIndexById = const <int, int>{};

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
    if (!identical(_normalizedFor, widget.surahs)) {
      _normalizedFor = widget.surahs;
      _normalizedNames = <String>[
        for (final Surah surah in widget.surahs) normalizeArabic(surah.nameAr),
      ];
      _resultsQuery = null;
    }
    if (_resultsQuery == _query && identical(_resultsFor, widget.surahs)) {
      return _resultsCache;
    }
    final String query = normalizeArabic(_query);
    final List<Surah> results = query.isEmpty
        ? widget.surahs
        : <Surah>[
            for (int i = 0; i < widget.surahs.length; i++)
              if (_normalizedNames[i].contains(query) ||
                  '${widget.surahs[i].id}' == query)
                widget.surahs[i],
          ];
    _resultsQuery = _query;
    _resultsFor = widget.surahs;
    _resultsCache = results;
    _resultIndexById = <int, int>{
      for (int i = 0; i < results.length; i++) results[i].id: i,
    };
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final List<Surah> results = _results;
    final Widget list = CustomScrollView(
      // فهرس افتراضي كسول: لا يبنى من السور الـ114 إلا ما
      // حول الشاشة، وبحثها ثابت أعلاه لا يمرر بعيداً.
      cacheExtent: 600,
      slivers: [
        if (results.isEmpty)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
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
              ],
            ),
          )
        else
          SliverList.builder(
            itemCount: results.length,
            findChildIndexCallback: (Key key) {
              if (key is ValueKey<int>) {
                return _resultIndexById[key.value];
              }
              return null;
            },
            itemBuilder: (BuildContext context, int index) {
              final Surah surah = results[index];
              return RepaintBoundary(
                key: ValueKey<int>(surah.id),
                child: _SurahRow(
                  surah: surah,
                  selected: surah.id == widget.selectedId,
                  onTap: () => widget.onSelect(surah),
                ),
              );
            },
          ),
      ],
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool bounded = constraints.hasBoundedHeight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              onChanged: (value) => setState(() => _query = value),
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                color: AppColors.ink,
              ),
              decoration: InputDecoration(
                labelText: 'بحث في فهرس السور',
                hintText: 'ابحث باسم السورة أو رقمها',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                hintStyle: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  color: AppColors.goldDark,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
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
                  borderSide: BorderSide(color: AppColors.gold),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.gold),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.mosque, width: 2),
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
                  side: BorderSide(color: AppColors.goldDark, width: 1.4),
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
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (bounded)
              Expanded(child: list)
            else
              // تضمين في تمرير خارجي يبقى يعمل منكمشاً.
              SizedBox(
                height: results.isEmpty ? 180 : results.length * 76.0,
                child: list,
              ),
          ],
        );
      },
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
              border: Border(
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
                    style: TextStyle(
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
                        style: TextStyle(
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
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 24,
                    color: AppColors.mosque,
                  )
                else
                  HamishIconView(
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
