import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/hamish_margin.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_card.dart';
import 'package:hamish_almushaf/features/reciters/widgets/reciter_sheet.dart';
import 'package:hamish_almushaf/features/reciters/widgets/teacher_sheet.dart';

enum _ReciterFilter { all, learn, sudanese, general }

/// شاشة القراء: بحث وشرائح خيارات، «تعلّم التلاوة» بارز يظهر المشايخ
/// الثلاثة فقط، وقراء السودان أولاً ثم القراء العامون.
class RecitersScreen extends StatefulWidget {
  const RecitersScreen({super.key});

  @override
  State<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends State<RecitersScreen> {
  _ReciterFilter _filter = _ReciterFilter.all;
  String _query = '';
  final Set<String> _favorites = <String>{};

  bool _matches(ReciterSample reciter) =>
      _query.isEmpty || reciter.name.contains(_query.trim());

  void _openReciter(ReciterSample reciter) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => ReciterSheet(reciter: reciter),
    );
  }

  void _openTeacher(ReciterSample teacher) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.paper,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TeacherSheet(teacher: teacher),
    );
  }

  void _toggleFavorite(ReciterSample reciter) {
    setState(() {
      if (_favorites.contains(reciter.name)) {
        _favorites.remove(reciter.name);
      } else {
        _favorites.add(reciter.name);
      }
    });
  }

  Widget _grid(List<ReciterSample> reciters, {required bool teacher}) {
    if (reciters.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Text(
          'لا قارئ بهذا الاسم في القائمة النموذج، جرّب كلمة أقصر.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            color: AppColors.goldDark,
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1024
            ? 4
            : constraints.maxWidth >= 700
                ? 3
                : constraints.maxWidth >= 340
                    ? 2
                    : 1;
        const gap = 16.0;
        final cardWidth =
            (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final reciter in reciters)
              SizedBox(
                width: cardWidth,
                child: ReciterCard(
                  reciter: reciter,
                  favorite: _favorites.contains(reciter.name),
                  actionLabel: teacher ? 'تعلّم معه' : 'افتح صفحته',
                  onOpen: () =>
                      teacher ? _openTeacher(reciter) : _openReciter(reciter),
                  onToggleFavorite: () => _toggleFavorite(reciter),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final teachers = kTeachersSample.where(_matches).toList();
    final sudanese = kSudaneseRecitersSample.where(_matches).toList();
    final general = kGeneralRecitersSample.where(_matches).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Expanded(
                    child: Text(
                      'القراء',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  SampleTag(label: 'قائمة نموذج'),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'صور مرسومة نموذجاً حتى ترخص الصور الحقيقية، '
                'وقراء السودان في المقدمة دائماً.',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 14,
                  height: 1.6,
                  color: AppColors.goldDark,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                onChanged: (value) => setState(() => _query = value),
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  color: AppColors.ink,
                ),
                decoration: InputDecoration(
                  hintText: 'ابحث باسم القارئ',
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
                    borderSide:
                        const BorderSide(color: AppColors.mosque, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _FilterChip(
                    label: 'الكل',
                    selected: _filter == _ReciterFilter.all,
                    prominent: false,
                    onTap: () => setState(() => _filter = _ReciterFilter.all),
                  ),
                  _FilterChip(
                    label: 'تعلّم التلاوة',
                    selected: _filter == _ReciterFilter.learn,
                    prominent: true,
                    onTap: () => setState(() => _filter = _ReciterFilter.learn),
                  ),
                  _FilterChip(
                    label: 'قراء السودان',
                    selected: _filter == _ReciterFilter.sudanese,
                    prominent: false,
                    onTap: () =>
                        setState(() => _filter = _ReciterFilter.sudanese),
                  ),
                  _FilterChip(
                    label: 'قراء عامون',
                    selected: _filter == _ReciterFilter.general,
                    prominent: false,
                    onTap: () =>
                        setState(() => _filter = _ReciterFilter.general),
                  ),
                ],
              ),
              if (_filter == _ReciterFilter.learn) ...[
                const SectionTitle(
                  title: 'تعلّم التلاوة آية آية',
                  subtitle:
                      'المشايخ الثلاثة فقط، مصحف كل واحد كامل 114 سورة مقطعاً آية آية. '
                      'اختر شيخاً فتظهر الآيات من الأسفل.',
                ),
                _grid(teachers, teacher: true),
              ],
              if (_filter == _ReciterFilter.all ||
                  _filter == _ReciterFilter.sudanese) ...[
                const SectionTitle(
                  title: 'قراء السودان',
                  subtitle: 'في المقدمة كما يليق بأهل البلد.',
                ),
                _grid(sudanese, teacher: false),
              ],
              if (_filter == _ReciterFilter.all ||
                  _filter == _ReciterFilter.general) ...[
                const SectionTitle(title: 'قراء عامون'),
                _grid(general, teacher: false),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.prominent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool prominent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final background = selected
        ? AppColors.mosque
        : prominent
            ? AppColors.mist
            : AppColors.paperWarm;
    final foreground = selected ? AppColors.paper : AppColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: BoxConstraints(
            minHeight: prominent ? 58 : 52,
            minWidth: prominent ? 168 : 104,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: background,
            border: Border.all(
              color: prominent ? AppColors.goldDark : AppColors.gold,
              width: prominent ? 2 : 1.2,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (prominent) ...[
                HamishIconView(
                  icon: HamishIcon.reciter,
                  size: 24,
                  color: selected ? AppColors.paper : AppColors.mosque,
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: prominent ? 18 : 16,
                    fontWeight: FontWeight.w800,
                    color: foreground,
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
