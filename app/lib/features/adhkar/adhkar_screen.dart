import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة الأذكار على بنية أنصت بهوية هامش المصحف: ذكر الوقت بطلاً
/// أول ما يرى، شرائح فئات بعدّ أذكارها، ملخص تقدم الفئة وزر
/// للذكر التالي غير المتم، بطاقات بعدّاد وشريط تقدم ومصدر ودرجة
/// مكتوبين، وسبحة كاملة بعدّاد يعمل وأهداف وتصفير آمن. البيانات
/// حقيقية من أصل محلي على الهاتف، والعدّ محفوظ في الجلسة متزامناً
/// بين البطاقة والسبحة.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key, this.repository, this.onOpenNamesDuas});

  /// مستودع الأذكار الحقيقي يمرره الهيكل؛ بلا تمرير ينشأ هنا.
  final AdhkarRepository? repository;

  /// فتح أسماء الله الحسنى والأدعية والرقية، يمرره الهيكل.
  final VoidCallback? onOpenNamesDuas;

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  late final AdhkarRepository _repository =
      widget.repository ?? createAdhkarRepository();

  bool _loading = true;
  bool _failed = false;
  Map<AdhkarCategory, List<Dhikr>> _byCategory =
      const <AdhkarCategory, List<Dhikr>>{};
  late AdhkarCategory _category;
  Dhikr? _tasbihDhikr;
  final Map<Object, int> _cardCounts = <Object, int>{};
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _tasbihKey = GlobalKey();

  /// ذكر أتمّته السبحة للتو: تصفيرها التلقائي بعد الانتقال لا
  /// يمحو عدد بطاقته المكتمل.
  Object? _tasbihJustCompletedId;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// إرسال ذكر إلى السبحة مع تمرير ظاهر إليها وإعلان لقارئ
  /// الشاشة، فلا يبدو الضغط بلا أثر (ع-5).
  void _sendToTasbih(Dhikr item) {
    setState(() => _tasbihDhikr = item);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? tasbihContext = _tasbihKey.currentContext;
      if (tasbihContext != null && mounted) {
        unawaited(
          Scrollable.ensureVisible(
            tasbihContext,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: 0.05,
          ),
        );
      }
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      'السبحة الآن على ذكر: ${_shortDhikr(item.text)}',
      TextDirection.rtl,
    );
  }

  String _shortDhikr(String text) =>
      text.length <= 48 ? text : '${text.substring(0, 48)}…';

  @override
  void initState() {
    super.initState();
    _category = adhkarOfTheTime(DateTime.now()).category;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final lists = await Future.wait<List<Dhikr>>(<Future<List<Dhikr>>>[
        for (final category in kAdhkarCategoryOrder)
          loadAdhkarCategory(_repository, category),
      ]);
      if (!mounted) {
        return;
      }
      final byCategory = <AdhkarCategory, List<Dhikr>>{
        for (var i = 0; i < kAdhkarCategoryOrder.length; i++)
          kAdhkarCategoryOrder[i]: lists[i],
      };
      setState(() {
        _byCategory = byCategory;
        _loading = false;
        _tasbihDhikr ??= _heroDhikr(byCategory);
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

  /// ذكر البطل: أول ذكر في فئة الوقت، وإن خلت فأول ذكر متاح.
  Dhikr? _heroDhikr(Map<AdhkarCategory, List<Dhikr>> byCategory) {
    final heroCategory = adhkarOfTheTime(DateTime.now()).category;
    final heroItems = byCategory[heroCategory] ?? const <Dhikr>[];
    if (heroItems.isNotEmpty) {
      return heroItems.first;
    }
    for (final category in kAdhkarCategoryOrder) {
      final items = byCategory[category] ?? const <Dhikr>[];
      if (items.isNotEmpty) {
        return items.first;
      }
    }
    return null;
  }

  /// الذكر التالي لذكر السبحة في فئته نفسها، ويلف إلى أولها
  /// بعد آخرها فلا تقف السبحة عند نهاية الفئة.
  Dhikr? _nextDhikr(Dhikr current) {
    final items = _byCategory[current.category] ?? const <Dhikr>[];
    if (items.isEmpty) {
      return null;
    }
    final index = items.indexWhere((item) => item.id == current.id);
    if (index < 0) {
      return items.first;
    }
    return items[(index + 1) % items.length];
  }

  /// إتمام السبحة ينقلها إلى الذكر التالي في فئته ويجعل فئته
  /// هي المعروضة، فيرى المستخدم بطاقته وعدّها.
  void _onTasbihCompleted(Dhikr current) {
    final next = _nextDhikr(current);
    if (next == null || !mounted) {
      return;
    }
    setState(() {
      _tasbihJustCompletedId = current.id;
      _tasbihDhikr = next;
      _category = next.category;
    });
    if (mounted) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        'أتممت ذكر ${_shortDhikr(current.text)}، تقبل الله. '
        'انتقلنا في السبحة إلى ${_shortDhikr(next.text)}',
        TextDirection.rtl,
      );
    }
  }

  /// كل عدّة في السبحة تحدّث عدّاد بطاقة ذكرها نفسه، فلا
  /// يتناقض عدد السبحة وعدد البطاقة أبداً.
  void _onTasbihCountChanged(Dhikr current, int count) {
    if (!mounted) {
      return;
    }
    if (count == 0 && _tasbihJustCompletedId == current.id) {
      _tasbihJustCompletedId = null;
      return;
    }
    if ((_cardCounts[current.id] ?? 0) == count) {
      return;
    }
    setState(() => _cardCounts[current.id] = count);
  }

  /// ملخص تقدم الفئة المعروضة وزر الذكر التالي غير المتم،
  /// فيعرف المستخدم أين وصل دون عدّ البطاقات بنفسه.
  Widget _categoryProgress(List<Dhikr> items, Dhikr? tasbihDhikr) {
    final int doneItems = items.where((Dhikr item) {
      final int target = item.repeat < 1 ? 1 : item.repeat;
      return (_cardCounts[item.id] ?? 0) >= target;
    }).length;
    final double progress = items.isEmpty ? 0 : doneItems / items.length;
    Dhikr? next;
    for (final Dhikr item in items) {
      final int target = item.repeat < 1 ? 1 : item.repeat;
      if ((_cardCounts[item.id] ?? 0) < target) {
        next = item;
        break;
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paperWarm,
        border: Border.all(color: AppColors.gold),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                'تقدم ${adhkarCategoryLabel(_category)}',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.mosqueDark,
                ),
              ),
              Text(
                'أتممت $doneItems من ${items.length}',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.goldDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
            label: 'أتممت $doneItems من ${items.length} في هذه الفئة',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 12,
                backgroundColor: AppColors.mist,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.mosque),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton.icon(
              onPressed: next == null ? null : () => _sendToTasbih(next!),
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
                icon: next == null ? HamishIcon.check : HamishIcon.tasbih,
                size: 24,
                color: AppColors.paper,
              ),
              label: Text(
                next == null
                    ? 'أتممت أذكار هذه الفئة، تقبّل الله'
                    : 'الذكر التالي في السبحة',
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _failed) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: MarginFrame(
              marginLabel: 'الأذكار',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _failed
                        ? 'تعذر تجهيز الأذكار على هاتفك، حاول مرة أخرى.'
                        : 'لحظة هادئة… جارٍ تجهيز الأذكار على هاتفك.',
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
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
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
              ),
            ),
          ),
        ),
      );
    }

    final hero = adhkarOfTheTime(DateTime.now());
    final heroDhikr = _heroDhikr(_byCategory);
    final items = _byCategory[_category] ?? const <Dhikr>[];
    final tasbihDhikr = _tasbihDhikr ?? heroDhikr;

    final listColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'فئات الأذكار'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final category in kAdhkarCategoryOrder)
              _CategoryChip(
                label:
                    '${adhkarCategoryLabel(category)} · ${_byCategory[category]?.length ?? 0}',
                selected: _category == category,
                onTap: () => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (items.isNotEmpty) _categoryProgress(items, tasbihDhikr),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'لا أذكار في هذه الفئة بعد.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
        for (final item in items)
          _DhikrCard(
            item: item,
            count: _cardCounts[item.id] ?? 0,
            inTasbih: tasbihDhikr?.id == item.id,
            onCount: () => setState(() {
              _cardCounts[item.id] = (_cardCounts[item.id] ?? 0) + 1;
            }),
            onUndo: () => setState(() {
              final int current = _cardCounts[item.id] ?? 0;
              if (current > 0) {
                _cardCounts[item.id] = current - 1;
              }
            }),
            onReset: () => setState(() => _cardCounts[item.id] = 0),
            onSendToTasbih: () => _sendToTasbih(item),
          ),
      ],
    );

    final tasbih = tasbihDhikr == null
        ? const SizedBox.shrink()
        : KeyedSubtree(
            key: _tasbihKey,
            child: TasbihCounter(
              // مفتاح بالذكر: انتقال السبحة لذكر جديد يبدأ عدّه
              // من عدد بطاقته المحفوظ لا من صفر دائماً.
              key: ValueKey<Object>(tasbihDhikr.id),
              dhikrText: tasbihDhikr.text,
              initialTarget: tasbihDhikr.repeat < 1 ? 1 : tasbihDhikr.repeat,
              initialCount: _cardCounts[tasbihDhikr.id] ?? 0,
              onCompleted: () => _onTasbihCompleted(tasbihDhikr),
              onCountChanged: (count) =>
                  _onTasbihCountChanged(tasbihDhikr, count),
            ),
          );

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 900;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (heroDhikr != null)
                    _HeroDhikr(
                      title: hero.title,
                      dhikr: heroDhikr,
                      onUseInTasbih: () => _sendToTasbih(heroDhikr),
                    ),
                  if (widget.onOpenNamesDuas != null) ...[
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 64),
                      child: OutlinedButton.icon(
                        onPressed: widget.onOpenNamesDuas,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.mosqueDark,
                          backgroundColor: AppColors.paperWarm,
                          side: BorderSide(
                            color: AppColors.gold,
                            width: 1.5,
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: HamishIconView(
                          icon: HamishIcon.lantern,
                          size: 26,
                          color: AppColors.mosque,
                        ),
                        label: const Text(
                          'أسماء الله الحسنى والأدعية والرقية',
                        ),
                      ),
                    ),
                  ],
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 6, child: listColumn),
                        const SizedBox(width: 24),
                        Expanded(
                          flex: 5,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: tasbih,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    const SizedBox(height: 18),
                    tasbih,
                    listColumn,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HeroDhikr extends StatelessWidget {
  const _HeroDhikr({
    required this.title,
    required this.dhikr,
    required this.onUseInTasbih,
  });

  final String title;
  final Dhikr dhikr;
  final VoidCallback onUseInTasbih;

  @override
  Widget build(BuildContext context) {
    final sourceLine = dhikrSourceLine(dhikr);
    return MarginFrame(
      marginLabel: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _DhikrMedallion(icon: _dhikrIcon(dhikr), size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            dhikr.text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 25,
              height: 1.8,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              sourceLine.isEmpty
                  ? repeatLabel(dhikr.repeat)
                  : '${repeatLabel(dhikr.repeat)} · $sourceLine',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton.icon(
              onPressed: onUseInTasbih,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              icon: HamishIconView(
                icon: HamishIcon.tasbih,
                size: 24,
                color: AppColors.paper,
              ),
              label: const Text('عدّه في السبحة'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56, minWidth: 112),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.mosque : AppColors.paperWarm,
              border: Border.all(
                color: selected ? AppColors.mosqueDark : AppColors.goldDark,
                width: 1.2,
              ),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) ...[
                  HamishIconView(
                    icon: HamishIcon.check,
                    size: 20,
                    color: AppColors.paper,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? AppColors.paper : AppColors.ink,
                    ),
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

/// مدالية ذكر دائرية كبيرة كصورة القارئ في بطاقته: دائرة
/// خضراء بإطار ذهبي وأيقونة إسلامية كبيرة واضحة داخلها.
class _DhikrMedallion extends StatelessWidget {
  const _DhikrMedallion({required this.icon, this.size = 76});

  final HamishIcon icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.mosqueDark,
        border: Border.all(color: AppColors.gold, width: 2.5),
      ),
      alignment: Alignment.center,
      child: HamishIconView(
        icon: icon,
        size: 36,
        color: AppColors.gold,
      ),
    );
  }
}

/// أيقونة مدالية الذكر بحسب فئته.
HamishIcon _dhikrIcon(Dhikr item) => switch (item.category) {
      AdhkarCategory.morning => HamishIcon.today,
      AdhkarCategory.evening => HamishIcon.lantern,
      AdhkarCategory.afterPrayer => HamishIcon.minaret,
      AdhkarCategory.sleep => HamishIcon.star,
      AdhkarCategory.istighfar => HamishIcon.tasbih,
      AdhkarCategory.ruqyah => HamishIcon.mushaf,
    };

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    required this.item,
    required this.count,
    required this.inTasbih,
    required this.onCount,
    required this.onUndo,
    required this.onReset,
    required this.onSendToTasbih,
  });

  final Dhikr item;
  final int count;
  final bool inTasbih;
  final VoidCallback onCount;
  final VoidCallback onUndo;
  final VoidCallback onReset;
  final VoidCallback onSendToTasbih;

  Future<void> _confirmReset(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.paper,
        title: Text(
          'تصفير عدّ هذا الذكر؟',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        content: Text(
          'عددك الآن $count، وسيعود إلى صفر. هل أنت متأكد؟',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            height: 1.6,
            color: AppColors.ink,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(
              minimumSize: const Size(96, 56),
              foregroundColor: AppColors.mosque,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('إبقاء العدد'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              minimumSize: const Size(96, 56),
              backgroundColor: AppColors.clay,
              foregroundColor: AppColors.paper,
              textStyle: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: const Text('نعم، صفّر'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      onReset();
    }
  }

  /// لوح سفلي بالذكر كبيراً وعدّاده، كلوح القارئ تماماً.
  void _openSheet(BuildContext context) {
    final int target = item.repeat < 1 ? 1 : item.repeat;
    var sheetCount = count;
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.paper,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: _DhikrMedallion(
                      icon: _dhikrIcon(item),
                      size: 96,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    item.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 30,
                      height: 1.9,
                      color: AppColors.mosqueDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'عددك $sheetCount من $target · '
                    'يكرر ${repeatLabel(item.repeat)}'
                    '${dhikrSourceLine(item).isEmpty ? '' : ' · ${dhikrSourceLine(item)}'}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.goldDark,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 64),
                    child: FilledButton(
                      onPressed: () {
                        onCount();
                        setSheetState(() => sheetCount++);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mosque,
                        foregroundColor: AppColors.paper,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('عدّ مرة'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        onSendToTasbih();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.mosque,
                        side: BorderSide(
                          color: AppColors.mosque,
                          width: 1.4,
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: const Text('إلى السبحة'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: TextButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.mosqueDark,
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
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = item.repeat < 1 ? 1 : item.repeat;
    final done = count >= target;
    final sourceLine = dhikrSourceLine(item);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(
          color: done ? AppColors.mosque : AppColors.gold,
          width: done ? 1.6 : 1.2,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // كتصميم القراء: مدالية دائرية صغيرة بجانب النص،
          // وضغط البطاقة يفتح لوحاً من الأسفل بالذكر كبيراً.
          Semantics(
            button: true,
            label: 'افتح الذكر كبيراً: '
                '${item.text.length <= 48 ? item.text : '${item.text.substring(0, 48)}…'}',
            onTap: () => _openSheet(context),
            child: ExcludeSemantics(
              child: InkWell(
                onTap: () => _openSheet(context),
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DhikrMedallion(icon: _dhikrIcon(item)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        item.text,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 21,
                          height: 1.8,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            done
                ? 'أتممت هذا الذكر: $count من $target'
                    '${sourceLine.isEmpty ? '' : ' · $sourceLine'}'
                : 'عددك $count من $target · يكرر ${repeatLabel(item.repeat)}'
                    '${sourceLine.isEmpty ? '' : ' · $sourceLine'}',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (count / target).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: AppColors.mist,
              valueColor: AlwaysStoppedAnimation<Color>(
                done ? AppColors.goldDark : AppColors.mosque,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              Semantics(
                button: true,
                label: '${done ? 'زد مرة أخرى' : 'عدّ مرة'}: '
                    '${item.text.length <= 48 ? item.text : '${item.text.substring(0, 48)}…'}، '
                    'عددك $count من $target',
                onTap: onCount,
                child: ExcludeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: FilledButton(
                      onPressed: onCount,
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            done ? AppColors.mosqueDark : AppColors.mosque,
                        foregroundColor: AppColors.paper,
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(done ? 'زد مرة أخرى' : 'عدّ مرة'),
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: inTasbih
                    ? 'هذا الذكر في السبحة الآن، اضغط للذهاب إلى السبحة'
                    : 'إلى السبحة: عدّ هذا الذكر في السبحة',
                onTap: onSendToTasbih,
                child: ExcludeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: OutlinedButton(
                      onPressed: onSendToTasbih,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.mosque,
                        backgroundColor: inTasbih ? AppColors.mist : null,
                        side: BorderSide(
                          color: AppColors.mosque,
                          width: 1.4,
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(
                        inTasbih ? 'في السبحة الآن' : 'إلى السبحة',
                      ),
                    ),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: count == 0 ? null : onUndo,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.mosqueDark,
                    side: BorderSide(color: AppColors.goldDark),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('تراجع مرة'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: OutlinedButton(
                  onPressed: count == 0
                      ? null
                      : () => unawaited(_confirmReset(context)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.clay,
                    side: BorderSide(color: AppColors.clay),
                    textStyle: const TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  child: const Text('صفّر عدّ هذا الذكر'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
