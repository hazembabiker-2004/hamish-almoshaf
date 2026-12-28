import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_models.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_repository.dart';

/// شاشة أسماء الله الحسنى والأدعية والرقية الشرعية بالتصميم
/// المعتمد وبنية أنصت: بطل وقور في الأعلى، بحث مكتوب، شرائح
/// فئات، بطاقات بمصدر كل نص ودرجته مكتوبين، ونسبة وترخيص
/// أسفل الشاشة. كل زر بارتفاع 56 على الأقل ونصه مكتوب،
/// والمحتوى كله من أصل محلي على الهاتف.
class NamesDuasScreen extends StatefulWidget {
  const NamesDuasScreen({super.key, this.repository});

  /// مستودع المحتوى يمرره الهيكل عند الربط؛ بلا تمرير ينشأ هنا.
  final NamesDuasRepository? repository;

  @override
  State<NamesDuasScreen> createState() => _NamesDuasScreenState();
}

class _NamesDuasScreenState extends State<NamesDuasScreen> {
  late final NamesDuasRepository _repository =
      widget.repository ?? NamesDuasRepository();
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  bool _failed = false;
  NamesDuasContent? _content;
  NamesDuasCategory _category = NamesDuasCategory.names;
  String _query = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final NamesDuasContent content = await _repository.loadAll();
      if (!mounted) {
        return;
      }
      setState(() {
        _content = content;
        _loading = false;
      });
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: MarginFrame(
            marginLabel: 'الأسماء والأدعية',
            child: _buildBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading || _failed || _content == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Hero(countsLine: 'أسماء الله بمعانيها، وكل نص بمصدره ودرجته'),
          const SizedBox(height: 20),
          Text(
            _failed
                ? 'تعذر تجهيز الأسماء والأدعية على هاتفك، حاول مرة أخرى.'
                : 'لحظة هادئة… جارٍ تجهيز الأسماء والأدعية على هاتفك.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 1.7,
              color: AppColors.ink,
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: () => unawaited(_load()),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('إعادة المحاولة'),
              ),
            ),
          ],
        ],
      );
    }

    final NamesDuasContent content = _content!;
    final int quranicCount = content.duasOf(NamesDuasCategory.quranic).length;
    final int propheticCount =
        content.duasOf(NamesDuasCategory.prophetic).length;
    final int ruqyahCount = content.duasOf(NamesDuasCategory.ruqyah).length;
    final List<DivineName> names =
        NamesDuasRepository.filterNames(content.names, _query);
    final List<DuaText> duas = NamesDuasRepository.filterDuas(
      content.duasOf(_category),
      _query,
    );
    final int resultCount =
        _category == NamesDuasCategory.names ? names.length : duas.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Hero(
          countsLine: '${content.names.length} اسماً بمعانيها، '
              '$quranicCount دعاء قرآنياً، $propheticCount دعاء نبوياً، '
              '$ruqyahCount نصاً في الرقية الشرعية، '
              'وكل نص بمصدره ودرجته مكتوبين',
        ),
        const SectionTitle(
          title: 'ابحث واختر الفئة',
          subtitle: 'البحث بلا تشكيل، ويشمل الاسم ومعناه ونص الدعاء ومصدره',
        ),
        _SearchField(
          controller: _searchController,
          onChanged: (String value) => setState(() => _query = value),
          onClear: _query.isEmpty ? null : _clearSearch,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final NamesDuasCategory category in NamesDuasCategory.values)
              _CategoryChip(
                label: category.nameAr,
                count: category == NamesDuasCategory.names
                    ? content.names.length
                    : content.duasOf(category).length,
                selected: _category == category,
                onTap: () => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Semantics(
          liveRegion: true,
          child: Text(
            _query.trim().isEmpty
                ? 'المعروض الآن: ${_category.nameAr}، $resultCount نصاً'
                : 'نتائج البحث في ${_category.nameAr}: $resultCount نصاً',
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.6,
              color: AppColors.goldDark,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (resultCount == 0)
          _EmptyResults(onClear: _clearSearch)
        else if (_category == NamesDuasCategory.names)
          _NamesGrid(names: names)
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final DuaText dua in duas) ...[
                _DuaCard(dua: dua),
                const SizedBox(height: 12),
              ],
            ],
          ),
        const SectionTitle(
          title: 'المصادر والنسبة والترخيص',
          subtitle: 'من أين جاء كل نص، وما الذي لا ندعيه',
        ),
        _AttributionCard(content: content),
      ],
    );
  }
}

/// بطل الشاشة الوقور: نجمة ثمانية ذهبية وعنوان وعدّ مكتوب،
/// على أخضر مسجدي عميق كما في أبطال التصميم المعتمد.
class _Hero extends StatelessWidget {
  const _Hero({required this.countsLine});

  final String countsLine;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.mosqueDark,
        border: Border.all(color: AppColors.gold, width: 1.2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.gold, width: 1.4),
                color: AppColors.mosque,
              ),
              child: const Center(
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: 38,
                  color: AppColors.mist,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'أسماء الله الحسنى والأدعية والرقية',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 30,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.paper,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              countsLine,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.7,
                color: AppColors.mist,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// حقل بحث بارتفاع 56 على الأقل واسم مكتوب وزر مسح مكتوب.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'ابحث بالاسم أو المعنى أو كلمة من الدعاء',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    height: 1.6,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: 'مثال: الرحمن، أو الشفاء، أو البقرة',
                    hintStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      color: AppColors.goldDark,
                    ),
                    prefixIcon: const Padding(
                      padding: EdgeInsetsDirectional.only(start: 12, end: 4),
                      child: HamishIconView(
                        icon: HamishIcon.search,
                        size: 24,
                        color: AppColors.mosque,
                      ),
                    ),
                    prefixIconConstraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 56,
                    ),
                    filled: true,
                    fillColor: AppColors.paperWarm,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.goldDark,
                        width: 1.2,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.goldDark,
                        width: 1.2,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.mosque,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 10),
              SizedBox(
                height: 56,
                child: OutlinedButton(
                  onPressed: onClear,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    side: const BorderSide(
                      color: AppColors.goldDark,
                      width: 1.2,
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('مسح البحث'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// شريحة فئة بارتفاع 56 واسمها وعددها مكتوبين، وحالتها
/// المختارة معلنة لقارئ الشاشة لا باللون وحده.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label، $count نصاً${selected ? '، مختارة الآن' : ''}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56, minWidth: 128),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paperWarm,
            border: Border.all(
              color: selected ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$label ($count)',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.5,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// شبكة الأسماء المتجاوبة: عمود عند الضيق أو كبر الخط،
/// ثم عمودان فثلاثة فأربعة مع اتساع الشاشة.
class _NamesGrid extends StatelessWidget {
  const _NamesGrid({required this.names});

  final List<DivineName> names;

  @override
  Widget build(BuildContext context) {
    // لا LayoutBuilder هنا: إطار الهامش يستعمل IntrinsicHeight
    // فلا يبني أبناء LayoutBuilder. العرض المتاح يقدر من عرض
    // الشاشة ناقص حشوات الشاشة والإطار وشريط الهامش.
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double available =
        screenWidth > 1180 + 32 ? 1180 - 109 : screenWidth - 109;
    final int columns = (available < 420 || textScale > 1.6)
        ? 1
        : available < 720
            ? 2
            : available < 980
                ? 3
                : 4;
    const double spacing = 12;
    final double cardWidth = (available - spacing * (columns - 1)) / columns;
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: [
        for (final DivineName name in names)
          SizedBox(
            width: cardWidth,
            child: _NameCard(name: name),
          ),
      ],
    );
  }
}

/// بطاقة اسم واحد: الاسم بخط أميري كبير، ومعناه، ومصدره
/// ودرجته مكتوبين أسفلها.
class _NameCard extends StatelessWidget {
  const _NameCard({required this.name});

  final DivineName name;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'الاسم ${name.id} من 99: ${name.name}. ${name.meaning}. '
          'المصدر: ${name.source}. الدرجة: ${name.grade}',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.gold, width: 1.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${name.id} من 99',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                    color: AppColors.mosqueDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name.meaning,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 15,
                    height: 1.75,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                const Divider(color: AppColors.mist, height: 1),
                const SizedBox(height: 8),
                _SourceGradeLine(source: name.source, grade: name.grade),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة دعاء أو رقية: عنوان مكتوب، ونص مشكول بخط أميري،
/// وتكراره إن ورد، ومصدره ودرجته مكتوبين.
class _DuaCard extends StatelessWidget {
  const _DuaCard({required this.dua});

  final DuaText dua;

  @override
  Widget build(BuildContext context) {
    final String repeatLine = dua.repeat > 1 ? 'يكرر ${dua.repeat} مرات. ' : '';
    return Semantics(
      label: '${dua.title}. ${dua.text}. $repeatLine'
          'المصدر: ${dua.source}. الدرجة: ${dua.grade}',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paperWarm,
            border: Border.all(color: AppColors.gold, width: 1.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const HamishIconView(
                      icon: HamishIcon.lantern,
                      size: 22,
                      color: AppColors.goldDark,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        dua.title,
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          height: 1.6,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                    if (dua.repeat > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.paper,
                          border: Border.all(
                            color: AppColors.goldDark,
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'يكرر ${dua.repeat} مرات',
                          style: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            height: 1.5,
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  dua.text,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    height: 1.95,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: AppColors.mist, height: 1),
                const SizedBox(height: 8),
                _SourceGradeLine(source: dua.source, grade: dua.grade),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// سطر المصدر والدرجة مكتوبين كاملين، لا لون ولا رمز وحده.
class _SourceGradeLine extends StatelessWidget {
  const _SourceGradeLine({required this.source, required this.grade});

  final String source;
  final String grade;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _MetaTag(text: 'المصدر: $source'),
        _MetaTag(text: 'الدرجة: $grade'),
      ],
    );
  }
}

class _MetaTag extends StatelessWidget {
  const _MetaTag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.goldDark, width: 1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.55,
          color: AppColors.goldDark,
        ),
      ),
    );
  }
}

/// حالة بحث بلا نتائج، بزر مسح مكتوب بارتفاع 56.
class _EmptyResults extends StatelessWidget {
  const _EmptyResults({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold, width: 1.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'لا نتائج لهذا البحث في هذه الفئة. '
              'جرّب كلمة أقصر، أو امسح البحث لعرض الفئة كاملة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.75,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 56,
              child: FilledButton(
                onPressed: onClear,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.mosque,
                  foregroundColor: AppColors.paper,
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('مسح البحث وعرض الكل'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بطاقة النسبة والترخيص: فقرات الأصل كما هي، وشرح وسم
/// الدرجة «—» في أولها.
class _AttributionCard extends StatelessWidget {
  const _AttributionCard({required this.content});

  final NamesDuasContent content;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.goldDark, width: 1.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              content.note,
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                height: 1.75,
                color: AppColors.mosqueDark,
              ),
            ),
            for (final AttributionNote note in content.attribution) ...[
              const SizedBox(height: 14),
              Text(
                note.title,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1.6,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                note.text,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  height: 1.8,
                  color: AppColors.ink,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
