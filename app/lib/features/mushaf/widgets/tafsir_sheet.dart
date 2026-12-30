import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';

/// جالب تفسير سورة، قابل للاستبدال في الاختبارات.
typedef SurahTafsirFetcher = Future<List<AyahTafsir>> Function(
  int surahNumber, {
  required TafsirEdition edition,
  required int expectedAyahCount,
});

Future<List<AyahTafsir>> _defaultFetcher(
  int surahNumber, {
  required TafsirEdition edition,
  required int expectedAyahCount,
}) {
  return fetchSurahTafsir(
    surahNumber,
    edition: edition,
    expectedAyahCount: expectedAyahCount,
  );
}

/// محتوى لوح تفسير الآية داخل لوح الميزة السفلي: يعرض
/// الآية، ويجلب تفسير سورتها كاملة آية آية من مصدره
/// الموثق في `tafsir_source.dart` (خمس طبعات عربية
/// كاملة فحصت حية للسور الـ114 في 2026-12-30) فيعرض
/// تفسير الآية المختارة وزر تفسير السورة كلها، مع اختيار
/// الطبعة ونسبتها وحقوقها ظاهرة معه. التفسير يعرض
/// متصلاً منسوباً لمؤلفه بلا تجميع ولا حزمة تنزيل؛ وبلا
/// إنترنت أو عند تعذر الجلب يقول اللوح ذلك بصدق وبكلمات
/// بسيطة مع زر إعادة محاولة، والمصحف يعمل كاملاً دون
/// هذا اللوح. وإن وثقت حلقة تدبر أمجد سمير لهذه السورة،
/// فتحها زر مكتوب من هنا أيضاً.
class TafsirSheet extends StatefulWidget {
  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayah,
    this.fetcher = _defaultFetcher,
  });

  final Surah surah;
  final Ayah ayah;
  final SurahTafsirFetcher fetcher;

  @override
  State<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<TafsirSheet> {
  /// ذاكرة جلسة لتفسير سورة جلب كاملاً بطبعة، فلا يعاد
  /// جلبه كل فتح؛ لا تحفظ على الجهاز ولا تجمع حزمة.
  static final Map<String, List<AyahTafsir>> _sessionCache =
      <String, List<AyahTafsir>>{};

  TafsirEdition _edition = defaultTafsirEdition;
  List<AyahTafsir>? _tafsir;
  bool _loading = true;
  bool _failed = false;
  bool _showWholeSurah = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final TafsirEdition edition = _edition;
    final String cacheKey = '${edition.identifier}:${widget.surah.id}';
    final List<AyahTafsir>? cached = _sessionCache[cacheKey];
    if (cached != null) {
      setState(() {
        _tafsir = cached;
        _loading = false;
        _failed = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
      _tafsir = null;
    });
    try {
      final List<AyahTafsir> result = await widget.fetcher(
        widget.surah.id,
        edition: edition,
        expectedAyahCount: widget.surah.ayahCount,
      );
      _sessionCache[cacheKey] = result;
      if (!mounted || _edition.identifier != edition.identifier) {
        return;
      }
      setState(() {
        _tafsir = result;
        _loading = false;
      });
    } on Object {
      if (!mounted || _edition.identifier != edition.identifier) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _chooseEdition(TafsirEdition edition) {
    if (edition.identifier == _edition.identifier) {
      return;
    }
    setState(() => _edition = edition);
    unawaited(_load());
  }

  AyahTafsir? get _ayahTafsir {
    final List<AyahTafsir>? tafsir = _tafsir;
    if (tafsir == null) {
      return null;
    }
    for (final AyahTafsir item in tafsir) {
      if (item.ayahNumber == widget.ayah.ayahNo) {
        return item;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final Lecture? amjadTafsir = amjadTafsirForSurah(widget.surah.id);
    final AyahTafsir? ayahTafsir = _ayahTafsir;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'الآية ${widget.ayah.ayahNo} من سورة ${widget.surah.nameAr}',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.mist,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold),
          ),
          child: Text(
            widget.ayah.textUthmani,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 26,
              height: 1.9,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'اختر طبعة التفسير',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.mosqueDark,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final TafsirEdition edition in tafsirEditions)
              Semantics(
                button: true,
                selected: edition.identifier == _edition.identifier,
                label: 'طبعة ${edition.name}'
                    '${edition.identifier == _edition.identifier ? '، المختارة الآن' : ''}',
                onTap: () => _chooseEdition(edition),
                child: ExcludeSemantics(
                  child: ChoiceChip(
                    label: Text(edition.name),
                    selected: edition.identifier == _edition.identifier,
                    onSelected: (_) => _chooseEdition(edition),
                    labelStyle: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: edition.identifier == _edition.identifier
                          ? AppColors.paper
                          : AppColors.ink,
                    ),
                    selectedColor: AppColors.mosque,
                    backgroundColor: AppColors.paperWarm,
                    side: BorderSide(color: AppColors.gold),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_loading)
          Text(
            'لحظة هادئة… جارٍ جلب ${_edition.name} '
            'لسورة ${widget.surah.nameAr} من مصدره.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              height: 1.8,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          )
        else if (_failed) ...[
          Text(
            'تعذر جلب التفسير الآن. التفسير يعرض متصلاً من '
            'مصدره، فلا يظهر بلا إنترنت ولا يجمع داخل '
            'التطبيق. تأكد من اتصالك ثم أعد المحاولة، '
            'والمصحف والتلاوة والأذكار تعمل كاملة دون '
            'إنترنت في هذه الأثناء.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              height: 1.8,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 14),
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
              child: const Text('إعادة محاولة جلب التفسير'),
            ),
          ),
        ] else if (ayahTafsir != null) ...[
          Text(
            '${_edition.name} — الآية ${ayahTafsir.ayahNumber}',
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.mosqueDark,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.paperWarm,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.gold),
            ),
            child: SelectableText(
              ayahTafsir.text,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 20,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: OutlinedButton(
              onPressed: () =>
                  setState(() => _showWholeSurah = !_showWholeSurah),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.mosqueDark,
                backgroundColor: AppColors.paperWarm,
                side: BorderSide(color: AppColors.gold, width: 1.5),
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: Text(
                _showWholeSurah
                    ? 'إخفاء تفسير السورة كاملة'
                    : 'تفسير سورة ${widget.surah.nameAr} كاملة '
                        'آية آية (${widget.surah.ayahCount} آية)',
                textAlign: TextAlign.center,
              ),
            ),
          ),
          if (_showWholeSurah && _tafsir != null) ...[
            const SizedBox(height: 14),
            for (final AyahTafsir item in _tafsir!) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: item.ayahNumber == widget.ayah.ayahNo
                      ? AppColors.mist
                      : AppColors.paper,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'الآية ${item.ayahNumber}',
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansArabic',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.goldDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      item.text,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        height: 1.9,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ],
        const SizedBox(height: 16),
        Text(
          '${_edition.name}، ${_edition.author}. '
          '${_edition.rightsNote} $tafsirAttribution.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 13,
            height: 1.7,
            color: AppColors.ink,
          ),
        ),
        if (amjadTafsir != null) ...<Widget>[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => unawaited(
              showLectureSheet(
                context,
                lecture: amjadTafsir,
                sheikh: lectureSheikhById('amjad-samir'),
              ),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              backgroundColor: AppColors.mosque,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              'تدبر أمجد سمير لسورة ${widget.surah.nameAr}: '
              '${amjadTafsir.title}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w800,
                color: AppColors.paper,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
