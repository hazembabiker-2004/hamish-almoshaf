import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';
import 'package:hamish_almushaf/features/lectures/hisn_al_muslim_data.dart';

/// باب «حصن المسلم» الكامل في واجهة الأذكار: يفتح من
/// الأسفل قائمة أبوابه الـ132 كلها بترتيب المؤلف مع
/// المقدمة وفضل الذكر، ونسبته ووسم «وقف لله تعالى»
/// ظاهرة في رأسه، وضغط أي باب يصعد نصوصه كاملة من
/// الأسفل كما نشرت بلا حذف أو إضافة أو تغيير. البيانات
/// مضمنة في التطبيق فتعمل كاملة بلا إنترنت.
Future<void> showHisnAlMuslimSheet(BuildContext context) {
  return showHamishSheet<void>(
    context: context,
    backgroundColor: AppColors.paper,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const HisnAlMuslimSheet(),
  );
}

/// قائمة أبواب «حصن المسلم» الـ132 والمقدمة، بحثاً وفتحاً.
class HisnAlMuslimSheet extends StatefulWidget {
  const HisnAlMuslimSheet({super.key});

  @override
  State<HisnAlMuslimSheet> createState() => _HisnAlMuslimSheetState();
}

class _HisnAlMuslimSheetState extends State<HisnAlMuslimSheet> {
  String _query = '';

  List<HisnChapter> get _chapters {
    final String query = _query.trim();
    if (query.isEmpty) {
      return hisnAlMuslimChapters;
    }
    return hisnAlMuslimChapters
        .where((HisnChapter chapter) => chapter.title.contains(query))
        .toList();
  }

  void _openChapter(HisnChapter chapter) {
    unawaited(
      showHamishSheet<void>(
        context: context,
        backgroundColor: AppColors.paper,
        isScrollControlled: true,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => _HisnChapterSheet(chapter: chapter),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<HisnChapter> chapters = _chapters;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    HamishIconView(
                      icon: HamishIcon.mushaf,
                      size: 30,
                      color: AppColors.mosque,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          'حصن المسلم كاملاً',
                          style: TextStyle(
                            fontFamily: 'IBMPlexSansArabic',
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mosqueDark,
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'إغلاق حصن المسلم',
                      onTap: () => Navigator.of(context).pop(),
                      child: ExcludeSemantics(
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            constraints: const BoxConstraints(
                              minHeight: 56,
                              minWidth: 76,
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.paperWarm,
                              border: Border.all(color: AppColors.goldDark),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              'إغلاق',
                              style: TextStyle(
                                fontFamily: 'IBMPlexSansArabic',
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'وقف لله تعالى',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.goldDark,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  hisnAttribution,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.7,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'المقدمة وفضل الذكر ثم أبوابه الـ132 كلها '
                  'بترتيب المؤلف، مضمنة في التطبيق تعمل بلا '
                  'إنترنت. اختر باباً فتظهر نصوصه كاملة من '
                  'الأسفل.',
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    height: 1.7,
                    fontWeight: FontWeight.w600,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (String value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    color: AppColors.ink,
                  ),
                  decoration: InputDecoration(
                    hintText: 'ابحث في أبواب حصن المسلم',
                    hintStyle: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 15,
                      color: AppColors.ink,
                    ),
                    filled: true,
                    fillColor: AppColors.paperWarm,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.gold),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppColors.gold),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          Flexible(
            child: chapters.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                    child: Text(
                      'لا باب بهذا الاسم في حصن المسلم، '
                      'جرّب كلمة أخرى أو امسح البحث لترى '
                      'الأبواب الـ132 كلها.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 16,
                        height: 1.7,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    itemCount: chapters.length,
                    itemBuilder: (BuildContext context, int index) {
                      final HisnChapter chapter = chapters[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Semantics(
                          button: true,
                          label: chapter.number == 0
                              ? 'افتح ${chapter.title} من الأسفل'
                              : 'افتح الباب ${chapter.number}: '
                                  '${chapter.title} من الأسفل',
                          onTap: () => _openChapter(chapter),
                          child: ExcludeSemantics(
                            child: InkWell(
                              onTap: () => _openChapter(chapter),
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 64,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.paperWarm,
                                  border: Border.all(color: AppColors.gold),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.mist,
                                        border: Border.all(
                                          color: AppColors.goldDark,
                                        ),
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                      child: Text(
                                        chapter.number == 0
                                            ? 'مقدمة'
                                            : '${chapter.number}',
                                        style: TextStyle(
                                          fontFamily: 'IBMPlexSansArabic',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.mosqueDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        chapter.title,
                                        style: TextStyle(
                                          fontFamily: 'Amiri',
                                          fontSize: 19,
                                          height: 1.6,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ),
                                    HamishIconView(
                                      icon: HamishIcon.chevron,
                                      size: 24,
                                      color: AppColors.mosque,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// نصوص باب واحد من «حصن المسلم» كاملة كما نشرت، مع
/// نسبته ووسم الوقف في آخره.
class _HisnChapterSheet extends StatelessWidget {
  const _HisnChapterSheet({required this.chapter});

  final HisnChapter chapter;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SheetHandle(),
            Semantics(
              header: true,
              child: Text(
                chapter.number == 0
                    ? chapter.title
                    : 'الباب ${chapter.number}: ${chapter.title}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 24,
                  height: 1.7,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mosqueDark,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'وقف لله تعالى',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
            const SizedBox(height: 14),
            for (final String paragraph in chapter.paragraphs) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  border: Border.all(color: AppColors.gold),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SelectableText(
                  paragraph,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    height: 2,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Text(
              hisnAttribution,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                height: 1.7,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 16),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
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
                child: const Text('رجوع إلى أبواب حصن المسلم'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
      child: Center(
        child: Container(
          width: 52,
          height: 5,
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}
