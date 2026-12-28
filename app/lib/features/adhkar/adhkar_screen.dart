import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_data.dart';
import 'package:hamish_almushaf/features/adhkar/widgets/tasbih_counter.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';

/// شاشة الأذكار: بطل ذكر الوقت، شرائح فئات، بطاقات أذكار بعدّاد لكل ذكر،
/// وسبحة كاملة بعدّاد يعمل وأهداف وتصفير آمن.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  int _categoryIndex = 0;
  late DhikrSample _tasbihDhikr;
  final Map<String, int> _cardCounts = <String, int>{};

  @override
  void initState() {
    super.initState();
    _tasbihDhikr = dhikrOfTheTime(DateTime.now()).dhikr;
    final hour = DateTime.now().hour;
    _categoryIndex = hour >= 4 && hour < 12
        ? 0
        : hour >= 16 && hour < 22
            ? 1
            : 4;
  }

  @override
  Widget build(BuildContext context) {
    final hero = dhikrOfTheTime(DateTime.now());
    final category = kAdhkarCategoriesSample[_categoryIndex];

    final listColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'فئات الأذكار'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < kAdhkarCategoriesSample.length; i++)
              _CategoryChip(
                label: kAdhkarCategoriesSample[i].name,
                selected: _categoryIndex == i,
                onTap: () => setState(() => _categoryIndex = i),
              ),
          ],
        ),
        const SizedBox(height: 16),
        for (final item in category.items)
          _DhikrCard(
            item: item,
            count: _cardCounts['${category.name}:${item.text}'] ?? 0,
            inTasbih: _tasbihDhikr.text == item.text,
            onCount: () => setState(() {
              final key = '${category.name}:${item.text}';
              _cardCounts[key] = (_cardCounts[key] ?? 0) + 1;
            }),
            onSendToTasbih: () => setState(() => _tasbihDhikr = item),
          ),
      ],
    );

    final tasbih = TasbihCounter(
      dhikrText: _tasbihDhikr.text,
      initialTarget: _tasbihDhikr.target,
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
                  _HeroDhikr(
                    title: hero.title,
                    dhikr: hero.dhikr,
                    onUseInTasbih: () =>
                        setState(() => _tasbihDhikr = hero.dhikr),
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
  final DhikrSample dhikr;
  final VoidCallback onUseInTasbih;

  @override
  Widget build(BuildContext context) {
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
              const SampleTag(),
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
              dhikr.note,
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

  final DhikrSample item;
  final int count;
  final bool inTasbih;
  final VoidCallback onCount;
  final VoidCallback onSendToTasbih;

  @override
  Widget build(BuildContext context) {
    final done = count >= item.target;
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
                ? 'أتممت هذا الذكر: $count من ${item.target} · ${item.note}'
                : 'عددك $count من ${item.target} · ${item.note}',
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
