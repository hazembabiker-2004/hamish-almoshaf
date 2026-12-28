import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/basmala.dart';
import 'package:hamish_almushaf/features/mushaf/mushaf_data.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// صفحة مصحف بهامش حيّ: آيات السورة بالنص العثماني الحرفي من بيانات
/// Tanzil كما هو دون أي تغيير، تظليل الآية المختارة مع كلمة مكتوبة،
/// وشريط آية مختارة أعلى الصفحة بأدوات مكتوبة ظاهرة في متناول اليد
/// دائماً (تفسير، كلمة كلمة، علامة، مشاركة) وتنقل آية آية، كما يبقي
/// مرجع أنصت أدوات القارئ والمشغل حول الصفحة لا مدفونة آخرها،
/// بهوية هامش المصحف الأصلية دون نسخ.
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
    if (ayahs.isEmpty || selected == null) {
      return MarginFrame(
        marginLabel: 'سورة ${surah.nameAr}',
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'لا آيات معروضة في هذه الصفحة بعد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'اختر سورة من الفهرس، أو ابحث عن عبارة في الآيات، '
              'فتفتح صفحتها هنا بآياتها كاملة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      );
    }
    final int selectedIndex = ayahs.indexWhere((a) => a.id == selected.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectedAyahBar(
          surah: surah,
          selected: selected,
          bookmarked: bookmarked,
          showWordByWord: showWordByWord,
          hasPrevious: selectedIndex > 0,
          hasNext: selectedIndex >= 0 && selectedIndex < ayahs.length - 1,
          onPrevious: selectedIndex > 0
              ? () => onSelectAyah(ayahs[selectedIndex - 1])
              : null,
          onNext: selectedIndex >= 0 && selectedIndex < ayahs.length - 1
              ? () => onSelectAyah(ayahs[selectedIndex + 1])
              : null,
          onTafsir: onTafsir,
          onToggleWordByWord: onToggleWordByWord,
          onToggleBookmark: onToggleBookmark,
          onShare: onShare,
        ),
        const SizedBox(height: 14),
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
                  ' · صفحة ${selected.page} · الجزء ${selected.juz}',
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
              const SizedBox(height: 8),
              const Text(
                'اضغط أي آية لاختيارها، فتتحرك أدواتها معك في الشريط أعلاه.',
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
        if (showWordByWord) ...[
          const SizedBox(height: 14),
          _WordByWordPanel(surah: surah, selected: selected),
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
    this.flipIcon = false,
    this.compact = false,
  });

  final String label;
  final HamishIcon icon;
  final bool active;

  /// null يعني معطّلاً عند حدّ السورة، ويبقى مكتوباً مقروءاً.
  final VoidCallback? onTap;
  final bool flipIcon;

  /// على الشاشة الصغيرة: خط وحشو أضيق حتى لا ينكسر اسم الزر.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      selected: active,
      enabled: enabled,
      label: enabled ? label : '$label، غير متاحة عند حدّ السورة',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints:
              BoxConstraints(minHeight: 56, minWidth: compact ? 0 : 118),
          padding:
              EdgeInsets.symmetric(horizontal: compact ? 8 : 14, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? AppColors.mosque
                : enabled
                    ? AppColors.paperWarm
                    : AppColors.paper,
            border: Border.all(
              color: active
                  ? AppColors.mosqueDark
                  : enabled
                      ? AppColors.goldDark
                      : AppColors.gold,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              HamishIconView(
                icon: icon,
                size: compact ? 20 : 24,
                flipHorizontal: flipIcon,
                color: active
                    ? AppColors.paper
                    : enabled
                        ? AppColors.mosque
                        : AppColors.goldDark,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: compact ? 14.5 : 16,
                  fontWeight: FontWeight.w800,
                  color: active
                      ? AppColors.paper
                      : enabled
                          ? AppColors.ink
                          : AppColors.goldDark,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WordByWordPanel extends StatelessWidget {
  const _WordByWordPanel({required this.surah, required this.selected});

  final Surah surah;
  final Ayah selected;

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
          Row(
            children: [
              Expanded(
                child: Text(
                  'كلمة كلمة — الآية ${selected.ayahNo} '
                  'من سورة ${surah.nameAr}',
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SampleTag(),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'المعاني المعروضة نموذج لآية البسملة حتى تدخل بيانات '
            'كلمة كلمة لكل آية، فلا تنسب لآيتك المختارة بعد.',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              height: 1.6,
              fontWeight: FontWeight.w600,
              color: AppColors.goldDark,
            ),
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

/// شريط الآية المختارة أعلى الصفحة: موضعها مكتوب دائماً، وأدواتها
/// وتنقلها آية آية في متناول اليد دون تمرير إلى آخر السورة،
/// وحدّا أول السورة وآخرها مكتوبان لا صامتان.
class _SelectedAyahBar extends StatelessWidget {
  const _SelectedAyahBar({
    required this.surah,
    required this.selected,
    required this.bookmarked,
    required this.showWordByWord,
    required this.hasPrevious,
    required this.hasNext,
    required this.onPrevious,
    required this.onNext,
    required this.onTafsir,
    required this.onToggleWordByWord,
    required this.onToggleBookmark,
    required this.onShare,
  });

  final Surah surah;
  final Ayah selected;
  final bool bookmarked;
  final bool showWordByWord;
  final bool hasPrevious;
  final bool hasNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onTafsir;
  final VoidCallback onToggleWordByWord;
  final VoidCallback onToggleBookmark;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.goldDark, width: 1.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            label: 'الآية المختارة: ${selected.ayahNo} من سورة '
                '${surah.nameAr}، صفحة ${selected.page}، '
                'الجزء ${selected.juz}',
            child: Text(
              'الآية المختارة: ${selected.ayahNo} من ${surah.nameAr}'
              ' · صفحة ${selected.page} · الجزء ${selected.juz}',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.mosqueDark,
              ),
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              // ثلاثة أزرار في الصف على الهاتف وزرّان على الشاشة
              // الصغيرة، فلا يتكدس الشريط طولاً ولا يبعد النص.
              final int columns = constraints.maxWidth < 300 ? 2 : 3;
              final double toolWidth =
                  (constraints.maxWidth - 10 * (columns - 1)) / columns;
              Widget sized(Widget child) =>
                  SizedBox(width: toolWidth, child: child);
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: 'الآية السابقة',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: onPrevious,
                    flipIcon: true,
                  )),
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: 'الآية التالية',
                    icon: HamishIcon.chevron,
                    active: false,
                    onTap: onNext,
                  )),
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: 'تفسير',
                    icon: HamishIcon.mushaf,
                    active: false,
                    onTap: onTafsir,
                  )),
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: showWordByWord ? 'إخفاء كلمة كلمة' : 'كلمة كلمة',
                    icon: HamishIcon.star,
                    active: showWordByWord,
                    onTap: onToggleWordByWord,
                  )),
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: bookmarked ? 'العلامة محفوظة' : 'علامة',
                    icon: HamishIcon.bookmark,
                    active: bookmarked,
                    onTap: onToggleBookmark,
                  )),
                  sized(_ToolButton(
                    compact: toolWidth < 110,
                    label: 'مشاركة',
                    icon: HamishIcon.lantern,
                    active: false,
                    onTap: onShare,
                  )),
                ],
              );
            },
          ),
          if (!hasPrevious || !hasNext) ...[
            const SizedBox(height: 8),
            Text(
              !hasPrevious
                  ? 'أنت عند أول آية في السورة.'
                  : 'أنت عند آخر آية في السورة.',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
