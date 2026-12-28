import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/ayah_page.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/surah_index.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_sheet.dart';

/// شاشة المصحف: فهرس سور قابل للبحث وصفحة بهامش حيّ وأدوات مكتوبة.
/// على الشاشات الواسعة عمودان، وعلى الضيقة مفتاح مكتوب بين الفهرس والصفحة.
class MushafScreen extends StatefulWidget {
  const MushafScreen({super.key});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  SurahSample _surah = kSurahIndexSample.first;
  int _selectedAyah = 1;
  bool _showPageOnNarrow = true;
  bool _showWordByWord = false;
  final Set<String> _bookmarks = <String>{};

  String get _bookmarkKey => '${_surah.number}:$_selectedAyah';

  void _selectSurah(SurahSample surah) {
    setState(() {
      _surah = surah;
      _selectedAyah = 1;
      _showPageOnNarrow = true;
    });
  }

  void _openTafsir() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TafsirSheet(surah: _surah, ayahNumber: _selectedAyah),
    );
  }

  void _toggleBookmark() {
    setState(() {
      if (_bookmarks.contains(_bookmarkKey)) {
        _bookmarks.remove(_bookmarkKey);
      } else {
        _bookmarks.add(_bookmarkKey);
      }
    });
    final saved = _bookmarks.contains(_bookmarkKey);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'حفظت علامة عند الآية $_selectedAyah من سورة ${_surah.name} على هاتفك.'
              : 'أزيلت العلامة عن الآية $_selectedAyah من سورة ${_surah.name}.',
          style: const TextStyle(fontFamily: 'IBMPlexSansArabic'),
        ),
      ),
    );
  }

  void _share() {
    final ayahs = kAyahsSample[_surah.number];
    final text = (ayahs != null && _selectedAyah <= ayahs.length)
        ? ayahs[_selectedAyah - 1]
        : 'سورة ${_surah.name}، الآية $_selectedAyah';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.paper,
        title: const Text(
          'مشاركة الآية',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 24,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'سورة ${_surah.name}، الآية $_selectedAyah. '
              'هذا هيكل نموذج، والمشاركة الفعلية تدخل مع ربط النظام.',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.6,
                color: AppColors.goldDark,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            style: TextButton.styleFrom(
              minimumSize: const Size(88, 52),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Widget _page() {
    return AyahPage(
      surah: _surah,
      selectedAyah: _selectedAyah,
      bookmarked: _bookmarks.contains(_bookmarkKey),
      showWordByWord: _showWordByWord,
      onSelectAyah: (ayah) => setState(() => _selectedAyah = ayah),
      onTafsir: _openTafsir,
      onToggleWordByWord: () =>
          setState(() => _showWordByWord = !_showWordByWord),
      onToggleBookmark: _toggleBookmark,
      onShare: _share,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final content = wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 5,
                    child: _page(),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    flex: 4,
                    child: SurahIndex(
                      selectedNumber: _surah.number,
                      onSelect: _selectSurah,
                    ),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _NarrowSwitch(
                    showPage: _showPageOnNarrow,
                    onChanged: (showPage) =>
                        setState(() => _showPageOnNarrow = showPage),
                  ),
                  const SizedBox(height: 14),
                  if (_showPageOnNarrow)
                    _page()
                  else
                    SurahIndex(
                      selectedNumber: _surah.number,
                      onSelect: _selectSurah,
                    ),
                ],
              );
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: content,
            ),
          ),
        );
      },
    );
  }
}

class _NarrowSwitch extends StatelessWidget {
  const _NarrowSwitch({required this.showPage, required this.onChanged});

  final bool showPage;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _SwitchHalf(
            label: 'الصفحة',
            selected: showPage,
            onTap: () => onChanged(true),
          ),
          _SwitchHalf(
            label: 'فهرس السور',
            selected: !showPage,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _SwitchHalf extends StatelessWidget {
  const _SwitchHalf({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.paper : AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
