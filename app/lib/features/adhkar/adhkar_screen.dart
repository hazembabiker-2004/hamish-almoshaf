import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_binding.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة الأذكار مربوطة بالمستودع الحقيقي: بطل ذكر الوقت، شرائح
/// الفئات الست، بطاقات أذكار حقيقية بتكرارها ومصدرها ودرجتها مكتوبة
/// وعدّاد لكل ذكر، وسبحة كاملة بعدّاد يعمل وأهداف وتصفير آمن.
/// التصميم المعتمد كما هو، والبيانات من أصل محلي على الهاتف.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key, this.repository});

  /// مستودع الأذكار الحقيقي يمرره الهيكل؛ بلا تمرير ينشأ هنا.
  final AdhkarRepository? repository;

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

  /// ذكر أتمّته السبحة للتو: تصفيرها التلقائي بعد الانتقال لا
  /// يمحو عدد بطاقته المكتمل.
  Object? _tasbihJustCompletedId;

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
                      height: 52,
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
                label: adhkarCategoryLabel(category),
                selected: _category == category,
                onTap: () => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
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
            onSendToTasbih: () => setState(() => _tasbihDhikr = item),
          ),
      ],
    );

    final tasbih = tasbihDhikr == null
        ? const SizedBox.shrink()
        : TasbihCounter(
            // مفتاح بالذكر: انتقال السبحة لذكر جديد يبدأ عدّه
            // من عدد بطاقته المحفوظ لا من صفر دائماً.
            key: ValueKey<Object>(tasbihDhikr.id),
            dhikrText: tasbihDhikr.text,
            initialTarget: tasbihDhikr.repeat < 1 ? 1 : tasbihDhikr.repeat,
            initialCount: _cardCounts[tasbihDhikr.id] ?? 0,
            onCompleted: () => _onTasbihCompleted(tasbihDhikr),
            onCountChanged: (count) =>
                _onTasbihCountChanged(tasbihDhikr, count),
          );

    return SingleChildScrollView(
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
                      onUseInTasbih: () =>
                          setState(() => _tasbihDhikr = heroDhikr),
                    ),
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
              const HamishIconView(
                icon: HamishIcon.lantern,
                size: 28,
                color: AppColors.mosque,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            dhikr.text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 30,
              height: 1.9,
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
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 54,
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
              icon: const HamishIconView(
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
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 112),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? AppColors.mosque : AppColors.paperWarm,
            border: Border.all(
              color: selected ? AppColors.mosqueDark : AppColors.goldDark,
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: selected ? AppColors.paper : AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _DhikrCard extends StatelessWidget {
  const _DhikrCard({
    required this.item,
    required this.count,
    required this.inTasbih,
    required this.onCount,
    required this.onSendToTasbih,
  });

  final Dhikr item;
  final int count;
  final bool inTasbih;
  final VoidCallback onCount;
  final VoidCallback onSendToTasbih;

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
          Text(
            item.text,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 24,
              height: 1.9,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            done
                ? 'أتممت هذا الذكر: $count من $target'
                    '${sourceLine.isEmpty ? '' : ' · $sourceLine'}'
                : 'عددك $count من $target · يكرر ${repeatLabel(item.repeat)}'
                    '${sourceLine.isEmpty ? '' : ' · $sourceLine'}',
            style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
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
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: onSendToTasbih,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.mosque,
                      backgroundColor: inTasbih ? AppColors.mist : null,
                      side: const BorderSide(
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
            ],
          ),
        ],
      ),
    );
  }
}
