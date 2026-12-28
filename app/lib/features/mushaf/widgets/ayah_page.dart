import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// صفحة مصحف بهامش حيّ: آيات السورة بالنص العثماني الحرفي من بيانات
/// Tanzil كما هو دون أي تغيير، تظليل الآية المختارة مع كلمة مكتوبة،
/// وأدوات مكتوبة ظاهرة: تفسير، كلمة كلمة، علامة، مشاركة.
/// البسملة المدمجة في الآية الأولى تعرض عنواناً بفصل عرض فقط
/// (انظر splitBasmalaForDisplay)، والفاتحة بسملتها آيتها الأولى فتبقى
/// آية مرقمة كما هي.
class AyahPage extends StatelessWidget {
  const AyahPage({
    super.key,
    required this.surah,
    required this.ayahs,
    required this.basmalaText,
    required this.selectedAyahId,
    required this.bookmarkedAyahIds,
    required this.showWordByWord,
    required this.onSelectAyah,
    required this.onTafsir,
    required this.onToggleWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
  });

  final Surah surah;
  final List<Ayah> ayahs;

  /// نص البسملة الحرفي (الآية 1:1) لفصل العرض فقط.
  final String basmalaText;
  final int selectedAyahId;
  final Set<int> bookmarkedAyahIds;
  final bool showWordByWord;
  final ValueChanged<Ayah> onSelectAyah;
  final VoidCallback onTafsir;
  final VoidCallback onToggleWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  Ayah? get _selected {
    for (final ayah in ayahs) {
      if (ayah.id == selectedAyahId) return ayah;
    }
    return ayahs.isEmpty ? null : ayahs.first;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final bookmarked =
        selected != null && bookmarkedAyahIds.contains(selected.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MarginFrame(
          marginLabel: 'سورة ${surah.nameAr}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Text(
                  'سورة ${surah.nameAr}',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mosqueDark,
                  ),
                ),
              ),
              Center(
                child: Text(
                  '${surah.ayahCount} آية · '
                  '${revelationLabel(surah.revelationType)}'
                  '${selected == null ? '' : ' · صفحة ${selected.page} · الجزء ${selected.juz}'}',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: AppColors.gold),
              const SizedBox(height: 14),
              for (final ayah in ayahs) _ayahLine(ayah),
              if (selected != null) ...[
                const SizedBox(height: 8),
                Text(
                  'الآية المختارة: ${selected.ayahNo} من سورة '
                  '${surah.nameAr}، اضغط أي آية لاختيارها.',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldDark,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _ToolButton(
              label: 'تفسير',
              icon: HamishIcon.mushaf,
              active: false,
              onTap: onTafsir,
            ),
            _ToolButton(
              label: showWordByWord ? 'إخفاء كلمة كلمة' : 'كلمة كلمة',
              icon: HamishIcon.star,
              active: showWordByWord,
              onTap: onToggleWordByWord,
            ),
            _ToolButton(
              label: bookmarked ? 'العلامة محفوظة' : 'علامة',
              icon: HamishIcon.bookmark,
              active: bookmarked,
              onTap: onToggleBookmark,
            ),
            _ToolButton(
              label: 'مشاركة',
              icon: HamishIcon.lantern,
              active: false,
              onTap: onShare,
            ),
          ],
        ),
        if (showWordByWord) ...[
          const SizedBox(height: 14),
          const _WordByWordPanel(),
        ],
      ],
    );
  }

  Widget _ayahLine(Ayah ayah) {
    final isFirst = ayah.ayahNo == 1 && surah.id != 1;
    final split = isFirst
        ? splitBasmalaForDisplay(ayah.textUthmani, basmalaText)
        : (heading: null, rest: ayah.textUthmani);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (split.heading != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              split.heading!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 28,
                height: 1.9,
                fontWeight: FontWeight.w700,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
        _AyahLine(
          text: split.rest,
          number: ayah.ayahNo,
          selected: ayah.id == selectedAyahId,
          bookmarked: bookmarkedAyahIds.contains(ayah.id),
          isSajdah: ayah.sajdahType != null,
          onTap: () => onSelectAyah(ayah),
        ),
      ],
    );
  }
}

class _AyahLine extends StatelessWidget {
  const _AyahLine({
    required this.text,
    required this.number,
    required this.selected,
    required this.bookmarked,
    required this.isSajdah,
    required this.onTap,
  });

  final String text;
  final int number;
  final bool selected;
  final bool bookmarked;
  final bool isSajdah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'الآية $number${selected ? '، مختارة' : ''}'
          '${bookmarked ? '، عليها علامة' : ''}'
          '${isSajdah ? '، موضع سجدة' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.mist : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.goldDark : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: RichText(
            textDirection: TextDirection.rtl,
            text: TextSpan(
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 27,
                height: 1.9,
                color: AppColors.ink,
              ),
              children: [
                TextSpan(text: text),
                TextSpan(
                  text: '  ﴿$number﴾',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    color: AppColors.goldDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isSajdah)
                  const TextSpan(
                    text: '  موضع سجدة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosque,
                    ),
                  ),
                if (bookmarked)
                  const TextSpan(
                    text: '  عليها علامة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosque,
                    ),
                  ),
                if (selected)
                  const TextSpan(
                    text: '  مختارة',
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mosque,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final HamishIcon icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 118),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: active ? AppColors.mosque : AppColors.paperWarm,
            border: Border.all(
              color: active ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HamishIconView(
                icon: icon,
                size: 24,
                color: active ? AppColors.paper : AppColors.mosque,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: active ? AppColors.paper : AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WordByWordPanel extends StatelessWidget {
  const _WordByWordPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'كلمة كلمة',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              SampleTag(),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (word, meaning) in kWordByWordSample)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.paper,
                    border: Border.all(color: AppColors.gold),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      Text(
                        word,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 22,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        meaning,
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
            ],
          ),
        ],
      ),
    );
  }
}
