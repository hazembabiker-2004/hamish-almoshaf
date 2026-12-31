import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_models.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_repository.dart';

/// شاشة أسماء الله الحسنى والأدعية والرقية الشرعية بتصميم
/// دوائر القراء نفسه: بطل وقور في الأعلى، بحث مكتوب، شرائح
/// فئات، ثم الأسماء والأدعية دوائر بحلقة ذهبية تظهر كلها
/// صاعدة من الأسفل متتابعة. البناء كامل لا كسول: الدوائر
/// كلها تبنى دفعة واحدة داخل Wrap مع RepaintBoundary لكل
/// دائرة، والحركة تحويل وشفافية فقط فلا يعاد رسم محتواها
/// ولا يعلق التمرير ببناء عناصر جديدة. ضغط دائرة اسم يصعد
/// لوحاً يكتب فيه الاسم بخط الرقعة كأنه يكتب الآن ثم يظهر
/// شرحه ومصدره ودرجته، وضغط دائرة دعاء يصعد لوح نصه كاملاً
/// بمصدره ودرجته وتكراره، ونسبة وحقوق أسفل الشاشة.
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
      // مفتاح تخزين مستقل لهذه الصفحة وحدها: موضع تمريرها
      // يحفظ في دلو صفحتها داخل الهيكل فلا يرث موضع القراء
      // أو أي صفحة أخرى ولا يورثه لها.
      key: const PageStorageKey<String>('names-duas-scroll'),
      primary: true,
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
            style: TextStyle(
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
            style: TextStyle(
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
          _CirclesGrid(
            key: ValueKey<NamesDuasCategory>(_category),
            itemCount: names.length,
            itemBuilder: (BuildContext context, int index, double diameter) =>
                _NameCircle(name: names[index], diameter: diameter),
          )
        else
          _CirclesGrid(
            key: ValueKey<NamesDuasCategory>(_category),
            itemCount: duas.length,
            itemBuilder: (BuildContext context, int index, double diameter) =>
                _DuaCircle(dua: duas[index], diameter: diameter),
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
              child: Center(
                child: HamishIconView(
                  icon: HamishIcon.star,
                  size: 38,
                  color: AppColors.mist,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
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
              style: TextStyle(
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
        Text(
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
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 17,
                    height: 1.6,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: 'مثال: الرحمن، أو الشفاء، أو البقرة',
                    hintStyle: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      color: AppColors.goldDark,
                    ),
                    prefixIcon: Padding(
                      padding:
                          const EdgeInsetsDirectional.only(start: 12, end: 4),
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
                      borderSide: BorderSide(
                        color: AppColors.goldDark,
                        width: 1.2,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.goldDark,
                        width: 1.2,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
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
                    side: BorderSide(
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

/// شبكة دوائر متجاوبة كشبكة القراء: ثلاثة في الصف على
/// الهاتف وتزيد مع الاتساع وتنقص مع كبر الخط. تبنى كلها
/// دفعة واحدة (لا SliverGrid كسول) وتصعد كل دائرة من
/// الأسفل متتابعة بحركة واحدة متحكمها هنا، فالتحريك
/// تحويل وشفافية على أبناء جاهزين لا إعادة بناء محتوى.
class _CirclesGrid extends StatefulWidget {
  const _CirclesGrid(
      {super.key, required this.itemCount, required this.itemBuilder});

  final int itemCount;
  final Widget Function(BuildContext context, int index, double diameter)
      itemBuilder;

  @override
  State<_CirclesGrid> createState() => _CirclesGridState();
}

class _CirclesGridState extends State<_CirclesGrid>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        _entrance.value = 1;
      } else {
        unawaited(_entrance.forward());
      }
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // لا LayoutBuilder هنا: إطار الهامش يستعمل IntrinsicHeight
    // فلا يبني أبناء LayoutBuilder. العرض المتاح يقدر من عرض
    // الصفحة ناقص حشوات الشاشة والإطار وشريط الهامش بدقة:
    // الهيكل يقص الصفحات عند 1080، والإطار الضيق (أقل من
    // 340) شريطه 26 وحشوته 12 فيخصم 94، وغيره شريطه 36
    // وحشوته 16 فيخصم 112.
    final double textScale = MediaQuery.textScalerOf(context).scale(1);
    final double screenWidth = MediaQuery.sizeOf(context).width;
    final double pageWidth = screenWidth > 1080 ? 1080 : screenWidth;
    final double available = pageWidth - (pageWidth < 340 ? 94 : 112);
    // دوائر بجانب بعضها شبكة في كل عرض، لا تحت بعضها أبداً:
    // عمودان على أضيق شاشة، وثلاثة على الهاتف المعتاد
    // (360 و390) كما في شبكة القراء، وتزيد مع الاتساع.
    // العتبات على العرض المتاح داخل الإطار لا عرض الشاشة،
    // فلا تنزل الهواتف إلى عمودين وهي تسع ثلاثة.
    int columns = available < 190
        ? 2
        : available < 430
            ? 3
            : available < 650
                ? 4
                : available < 880
                    ? 5
                    : 6;
    if (textScale >= 1.6 && columns > 2) {
      columns -= 1;
    }
    const double spacing = 14;
    final double itemWidth = (available - spacing * (columns - 1)) / columns;
    // قطر الدائرة كما في دوائر القراء، يحسب هنا لا بـLayoutBuilder
    // لأن إطار الهامش يستعمل IntrinsicHeight فلا يبني أبناءه،
    // ولا يتجاوز عرض عنصره أبداً فلا يفيض على أضيق شاشة.
    final double diameter =
        (itemWidth * 0.84).clamp(48, 104).clamp(0, itemWidth).toDouble();
    final int count = widget.itemCount;
    return Wrap(
      spacing: spacing,
      runSpacing: 18,
      children: [
        for (int index = 0; index < count; index++)
          SizedBox(
            width: itemWidth,
            // موجة الدخول لأول ستة وثلاثين دائرة وحدها وهي
            // ما يرى عند الفتح، وما بعدها ثابت بلا متحرك
            // إطارات فلا تعلق الحركة ولا التمرير مع تسع
            // وتسعين دائرة مبنية كلها دفعة واحدة.
            child: index < 36
                ? _RiseFromBottom(
                    animation: _entrance,
                    start: (index / 35) * 0.62,
                    child: RepaintBoundary(
                      child: widget.itemBuilder(context, index, diameter),
                    ),
                  )
                : RepaintBoundary(
                    child: widget.itemBuilder(context, index, diameter),
                  ),
          ),
      ],
    );
  }
}

/// صعود دائرة واحدة من الأسفل مع تلاشٍ وكبر خفيف، بمنحنى
/// حركة الهامش الواحد. الطفل يمر كما هو فلا يعاد بناؤه أو
/// رسمه مع كل إطار، بل يتحرك ويشف فقط.
class _RiseFromBottom extends StatelessWidget {
  const _RiseFromBottom({
    required this.animation,
    required this.start,
    required this.child,
  });

  final Animation<double> animation;
  final double start;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (BuildContext context, Widget? builtChild) {
        final double t =
            Interval(start, start + 0.38, curve: HamishMotion.curve)
                .transform(animation.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 46),
            child: Transform.scale(scale: 0.92 + 0.08 * t, child: builtChild),
          ),
        );
      },
    );
  }
}

/// دائرة اسم واحد كدائرة القارئ: حلقة ذهبية وتدرج ورقي
/// وحلقة داخلية وظل خفيف، والاسم داخلها وترتيبه تحتها فقط.
/// الضغط يصعد لوح الشرح الذي يكتب فيه الاسم بالرقعة.
class _NameCircle extends StatelessWidget {
  const _NameCircle({required this.name, required this.diameter});

  final DivineName name;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'افتح شرح الاسم ${name.id} من 99: ${name.name}',
      onTap: () => _openNameSheet(context, name),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => _openNameSheet(context, name),
          customBorder: const CircleBorder(),
          splashColor: AppColors.mist.withValues(alpha: 0.55),
          highlightColor: AppColors.mist.withValues(alpha: 0.35),
          child: Column(
            children: [
              _CircleShell(
                diameter: diameter,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        name.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          height: 1.45,
                          color: AppColors.mosqueDark,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                '${name.id} من 99',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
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

/// دائرة دعاء أو رقية كدائرة القارئ: رمز داخلها وعنوانها
/// تحتها، وتكرارها مكتوب إن ورد. الضغط يصعد لوح نصها
/// كاملاً بمصدره ودرجته.
class _DuaCircle extends StatelessWidget {
  const _DuaCircle({required this.dua, required this.diameter});

  final DuaText dua;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final String repeatLine = dua.repeat > 1 ? '، يكرر ${dua.repeat} مرات' : '';
    return Semantics(
      button: true,
      label: 'افتح نص: ${dua.title}$repeatLine. '
          'المصدر: ${dua.source}. الدرجة: ${dua.grade}',
      onTap: () => _openDuaSheet(context, dua),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => _openDuaSheet(context, dua),
          customBorder: const CircleBorder(),
          splashColor: AppColors.mist.withValues(alpha: 0.55),
          highlightColor: AppColors.mist.withValues(alpha: 0.35),
          child: Column(
            children: [
              _CircleShell(
                diameter: diameter,
                child: Center(
                  child: HamishIconView(
                    icon: HamishIcon.lantern,
                    size: 40,
                    color: AppColors.mosque,
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Text(
                dua.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 17.5,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
              if (dua.repeat > 1)
                Text(
                  'يكرر ${dua.repeat} مرات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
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

/// هيكل الدائرة المشترك مع دوائر القراء: قطر يتبع عرض
/// العنصر بين 64 و104، تدرج ورقي، حلقة ذهبية خارجية
/// وحلقة داخلية هادئة وظل خفيف.
class _CircleShell extends StatelessWidget {
  const _CircleShell({required this.diameter, required this.child});

  final double diameter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: diameter,
        height: diameter,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[AppColors.paperWarm, AppColors.mist],
          ),
          border: Border.all(color: AppColors.gold, width: 2.2),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColors.goldDark.withValues(alpha: 0.20),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.goldDark.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}

/// صعود لوح شرح الاسم من الأسفل بحركة الهامش.
void _openNameSheet(BuildContext context, DivineName name) {
  unawaited(
    showHamishSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.paperWarm,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) => _NameSheet(name: name),
    ),
  );
}

/// صعود لوح نص الدعاء من الأسفل بحركة الهامش.
void _openDuaSheet(BuildContext context, DuaText dua) {
  unawaited(
    showHamishSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.paperWarm,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) => _DuaSheet(dua: dua),
    ),
  );
}

/// لوح شرح الاسم: الاسم يكتب الآن بخط الرقعة حرفاً بعد حرف
/// من اليمين كما يكتب باليد، وسن قلم ذهبي يتبع موضع
/// الكتابة، ثم يصعد الشرح والمصدر والدرجة بعده. مع تقليل
/// حركة النظام يظهر كل شيء كاملاً فوراً.
class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.name});

  final DivineName name;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _writing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        _writing.value = 1;
      } else {
        unawaited(_writing.forward());
      }
    });
  }

  @override
  void dispose() {
    _writing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DivineName name = widget.name;
    return _SheetShell(
      semanticsLabel: 'الاسم ${name.id} من 99: ${name.name}. ${name.meaning}. '
          'المصدر: ${name.source}. الدرجة: ${name.grade}',
      children: [
        Text(
          'الاسم ${name.id} من 99',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            fontWeight: FontWeight.w800,
            height: 1.6,
            color: AppColors.goldDark,
          ),
        ),
        const SizedBox(height: 10),
        _RuqaaWriting(name: name.name, animation: _writing),
        const SizedBox(height: 14),
        AnimatedBuilder(
          animation: _writing,
          builder: (BuildContext context, Widget? child) {
            final double t = const Interval(0.55, 1, curve: HamishMotion.curve)
                .transform(_writing.value);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, (1 - t) * 18),
                child: child,
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name.meaning,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 18,
                  height: 1.85,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: _SourceGradeLine(source: name.source, grade: name.grade),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// كتابة الاسم بالرقعة كأنه يكتب الآن: قصّ يكشف النص من
/// اليمين إلى اليسار بتقدم الحركة، وسن قلم ذهبي عند حد
/// الكشف يتحرك معه ثم يختفي عند الاكتمال. ارتفاع السطر
/// 1.9 حتى لا تقص ذيول الرقعة الصاعدة والنازلة.
class _RuqaaWriting extends StatelessWidget {
  const _RuqaaWriting({required this.name, required this.animation});

  final String name;
  final Animation<double> animation;

  static const TextStyle _style = TextStyle(
    fontFamily: 'ArefRuqaa',
    fontSize: 64,
    fontWeight: FontWeight.w700,
    height: 1.9,
  );

  @override
  Widget build(BuildContext context) {
    final TextStyle style = _style.copyWith(color: AppColors.mosqueDark);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth;
        final TextPainter painter = TextPainter(
          text: TextSpan(text: name, style: style),
          textDirection: TextDirection.rtl,
          maxLines: 1,
        )..layout();
        final double naturalWidth = painter.width;
        final double textWidth =
            naturalWidth > maxWidth ? maxWidth : naturalWidth;
        final double textHeight = painter.height;
        painter.dispose();
        return SizedBox(
          height: textHeight,
          child: AnimatedBuilder(
            animation: animation,
            builder: (BuildContext context, Widget? child) {
              final double progress = const Interval(
                0,
                0.72,
                curve: HamishMotion.curve,
              ).transform(animation.value);
              // موضع سن القلم من اليمين: يبدأ عند أول الاسم
              // يميناً وينتهي عند آخره يساراً.
              final double penFromRight =
                  (maxWidth - textWidth) / 2 + textWidth * progress;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRect(
                      clipper: _WritingClipper(progress: progress),
                      child: child,
                    ),
                  ),
                  if (progress > 0 && progress < 1)
                    Positioned(
                      right: penFromRight - 7,
                      bottom: textHeight * 0.18,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.gold,
                          border: Border.all(
                            color: AppColors.goldDark,
                            width: 1.4,
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppColors.goldDark.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.mosqueDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, maxLines: 1, style: style),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// قصّ الكتابة: يكشف من اليمين (بداية الكتابة العربية)
/// بنسبة التقدم، فيظهر الاسم كأنه يخط الآن.
class _WritingClipper extends CustomClipper<Rect> {
  const _WritingClipper({required this.progress});

  final double progress;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTRB(
        size.width * (1 - progress), 0, size.width, size.height);
  }

  @override
  bool shouldReclip(_WritingClipper oldClipper) =>
      oldClipper.progress != progress;
}

/// لوح نص الدعاء كاملاً: عنوانه ونصه المشكول وتكراره
/// ومصدره ودرجته مكتوبين.
class _DuaSheet extends StatelessWidget {
  const _DuaSheet({required this.dua});

  final DuaText dua;

  @override
  Widget build(BuildContext context) {
    final String repeatLine = dua.repeat > 1 ? 'يكرر ${dua.repeat} مرات. ' : '';
    return _SheetShell(
      semanticsLabel: '${dua.title}. ${dua.text}. $repeatLine'
          'المصدر: ${dua.source}. الدرجة: ${dua.grade}',
      children: [
        Text(
          dua.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 18,
            fontWeight: FontWeight.w800,
            height: 1.6,
            color: AppColors.mosqueDark,
          ),
        ),
        if (dua.repeat > 1) ...[
          const SizedBox(height: 8),
          Center(child: _MetaTag(text: 'يكرر ${dua.repeat} مرات')),
        ],
        const SizedBox(height: 14),
        Text(
          dua.text,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 24,
            height: 1.95,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 16),
        Center(child: _SourceGradeLine(source: dua.source, grade: dua.grade)),
      ],
    );
  }
}

/// هيكل اللوح السفلي المشترك: حشوة آمنة وتمرير عند الحاجة
/// وزر إغلاق مكتوب بارتفاع 56، ووصف كامل لقارئ الشاشة.
class _SheetShell extends StatelessWidget {
  const _SheetShell({required this.semanticsLabel, required this.children});

  final String semanticsLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Semantics(
            label: semanticsLabel,
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('إغلاق'),
            ),
          ),
        ],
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
        style: TextStyle(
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
            Text(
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
              style: TextStyle(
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
                style: TextStyle(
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
                style: TextStyle(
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
