import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/theme/app_motion.dart';
import 'package:hamish_almushaf/features/lectures/lectures.dart';
import 'package:hamish_almushaf/features/mushaf/widgets/tafsir_loading.dart';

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
/// متصلاً منسوباً لمؤلفه بلا تجميع ولا حزمة تنزيل.
///
/// أثناء الجلب تظهر حالة تحميل بهوية التطبيق (نجمة
/// الهامش تُبنى واسم التطبيق يُكتب بالرقعة، انظر
/// `tafsir_loading.dart`) والواجهة حولها حية لا تتجمد:
/// اختيار الطبعة وزر أمجد يعملان أثناء الانتظار. للجلب
/// مهلة [TafsirSheet.fetchTimeout]، فإذا انقضت أو تعذر
/// الجلب بلا إنترنت قال اللوح ذلك بصدق وبكلمات بسيطة مع
/// زر إعادة محاولة، وبقي آخر تفسير وصل في هذه الجلسة
/// لهذه السورة ظاهراً تحت الرسالة باسمه وطبعتة فلا يضيع
/// ما وصل، والمصحف يعمل كاملاً دون هذا اللوح. وزر تدبر
/// أمجد سمير مربوط بكل سورة من السور الـ114 (حلقته
/// الموثقة إن وجدت، وإلا مدخل صادق لبودكاسته كله) يبقى
/// ظاهراً في كل حالات اللوح: تحميلاً وفشلاً ونجاحاً.
class TafsirSheet extends StatefulWidget {
  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayah,
    this.fetcher = _defaultFetcher,
    this.fetchTimeout = const Duration(seconds: 20),
  });

  final Surah surah;
  final Ayah ayah;
  final SurahTafsirFetcher fetcher;

  /// مهلة جلب التفسير قبل إعلان تعذره وعرض إعادة
  /// المحاولة وآخر تفسير وصل؛ قابلة للتصغير في الاختبارات.
  final Duration fetchTimeout;

  @override
  State<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<TafsirSheet> {
  /// ذاكرة جلسة لتفسير سورة جلب كاملاً بطبعة، فلا يعاد
  /// جلبه كل فتح؛ لا تحفظ على الجهاز ولا تجمع حزمة،
  /// وحدها الأقصى [_sessionCacheLimit] تفسيرات سور حتى
  /// لا تكبر بلا حد في جلسة طويلة (الأقدم استعمالاً يخرج).
  static final Map<String, List<AyahTafsir>> _sessionCache =
      <String, List<AyahTafsir>>{};

  static const int _sessionCacheLimit = 8;

  /// آخر تفسير وصل بنجاح في هذه الجلسة، يعرض عند فشل
  /// جلب لاحق لسورة نفسها فلا يختفي ما وصل؛ ذاكرة جلسة
  /// فقط، لا يحفظ على الجهاز.
  static List<AyahTafsir>? _lastTafsir;

  TafsirEdition _edition = defaultTafsirEdition;

  /// التفسير المعروض الآن، وقد يكون آخر ما وصل بطبعة
  /// سابقة عند فشل جلب الطبعة المختارة؛ طبعته في
  /// [_shownEdition] فلا ينسب لغير مؤلفه.
  List<AyahTafsir>? _tafsir;
  TafsirEdition? _shownEdition;
  bool _loading = true;
  bool _failed = false;
  bool _timedOut = false;
  bool _showWholeSurah = false;

  /// عدّاد طلبات: رد طلب قديم (تبديل طبعة سريع أو تغير
  /// السورة) يحفظ في ذاكرة الجلسة لكنه لا يطغى على
  /// المعروض الآن.
  int _requestSerial = 0;

  /// مؤقتات مهلة الطلبات الجارية، تلغى كلها عند إغلاق
  /// اللوح فلا يبقى مؤقت معلق خلفه.
  final Set<Timer> _timeoutTimers = <Timer>{};

  @override
  void dispose() {
    for (final Timer timer in _timeoutTimers) {
      timer.cancel();
    }
    _timeoutTimers.clear();
    super.dispose();
  }

  /// يجلب بمهلة [TafsirSheet.fetchTimeout]: إن انقضت قبل
  /// الرد رمى [TimeoutException] لتعرض الواجهة رسالة
  /// الانتظار الطويل وإعادة المحاولة، ورد متأخر بعدها
  /// يحفظ في كاش الجلسة وحده عبر مستدعيه إن وصل.
  Future<List<AyahTafsir>> _fetchWithTimeout(
    int surahId,
    TafsirEdition edition,
  ) {
    final Completer<List<AyahTafsir>> completer = Completer<List<AyahTafsir>>();
    late final Timer timer;
    timer = Timer(widget.fetchTimeout, () {
      _timeoutTimers.remove(timer);
      if (!completer.isCompleted) {
        completer.completeError(
          TimeoutException('tafsir fetch', widget.fetchTimeout),
        );
      }
    });
    _timeoutTimers.add(timer);
    widget
        .fetcher(
      surahId,
      edition: edition,
      expectedAyahCount: widget.surah.ayahCount,
    )
        .then(
      (List<AyahTafsir> result) {
        // حتى الرد المتأخر بعد المهلة يحفظ في كاش الجلسة،
        // فإعادة المحاولة بعده قد تجده جاهزاً بلا جلب.
        _rememberInSession('${edition.identifier}:$surahId', result);
        timer.cancel();
        _timeoutTimers.remove(timer);
        if (!completer.isCompleted) {
          completer.complete(result);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        timer.cancel();
        _timeoutTimers.remove(timer);
        if (!completer.isCompleted) {
          completer.completeError(error, stackTrace);
        }
      },
    );
    return completer.future;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(TafsirSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.surah.id != widget.surah.id ||
        oldWidget.ayah.ayahNo != widget.ayah.ayahNo) {
      _showWholeSurah = false;
      unawaited(_load());
    }
  }

  static void _rememberInSession(String key, List<AyahTafsir> result) {
    _sessionCache.remove(key);
    _sessionCache[key] = result;
    while (_sessionCache.length > _sessionCacheLimit) {
      _sessionCache.remove(_sessionCache.keys.first);
    }
    _lastTafsir = result;
  }

  Future<void> _load() async {
    final int serial = ++_requestSerial;
    final TafsirEdition edition = _edition;
    final int surahId = widget.surah.id;
    final String cacheKey = '${edition.identifier}:$surahId';
    final List<AyahTafsir>? cached = _sessionCache[cacheKey];
    if (cached != null) {
      // استعمال حديث يبقيه في الذاكرة أطول، ويعرض فوراً
      // بلا حالة تحميل ولا جلب جديد.
      _rememberInSession(cacheKey, cached);
      setState(() {
        _tafsir = cached;
        _shownEdition = edition;
        _loading = false;
        _failed = false;
        _timedOut = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
      _timedOut = false;
      // آخر تفسير معروض لسورة نفسها يبقى محفوظاً خلف
      // حالة التحميل، فإن فشل الجلب عاد ظاهراً كما هو؛
      // وتفسير سورة أخرى لا يعرض هنا أبداً.
      if (_tafsir == null ||
          _tafsir!.isEmpty ||
          _tafsir!.first.surahNumber != surahId) {
        final List<AyahTafsir>? last = _lastTafsir;
        if (last != null &&
            last.isNotEmpty &&
            last.first.surahNumber == surahId) {
          _tafsir = last;
          _shownEdition = last.first.edition;
        } else {
          _tafsir = null;
          _shownEdition = null;
        }
      }
    });
    try {
      final List<AyahTafsir> result = await _fetchWithTimeout(surahId, edition);
      _rememberInSession(cacheKey, result);
      if (!mounted || serial != _requestSerial) {
        return;
      }
      setState(() {
        _tafsir = result;
        _shownEdition = edition;
        _loading = false;
        _failed = false;
        _timedOut = false;
      });
    } on Object catch (error) {
      if (!mounted || serial != _requestSerial) {
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
        _timedOut = error is TimeoutException;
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
    // النسبة والحقوق تحت اللوح لطبعة النص الظاهر فعلاً،
    // فآخر تفسير باقٍ عند الفشل ينسب لصاحبه لا للطبعة
    // التي تعذر جلبها.
    final TafsirEdition attributionEdition =
        (!_loading && ayahTafsir != null && _shownEdition != null)
            ? _shownEdition!
            : _edition;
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
        // حالات اللوح الثلاث (تحميل بهوية التطبيق، فشل
        // برسالة وإعادة وآخر تفسير، نجاح بالتفسير) تتداخل
        // بحركة الهامش الواحدة فلا قفزة ولا تجميد.
        HamishOverlap(child: _stateSection(ayahTafsir)),
        const SizedBox(height: 16),
        Text(
          '${attributionEdition.name}، ${attributionEdition.author}. '
          '${attributionEdition.rightsNote} $tafsirAttribution.',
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

  /// قسم حالة اللوح الآن: تحميل، أو فشل، أو التفسير.
  Widget _stateSection(AyahTafsir? ayahTafsir) {
    if (_loading) {
      return SizedBox(
        key: ValueKey<String>('tafsir-loading-${_edition.identifier}'),
        width: double.infinity,
        child: TafsirLoading(
          editionName: _edition.name,
          surahName: widget.surah.nameAr,
        ),
      );
    }
    if (_failed) {
      return SizedBox(
        key: const ValueKey<String>('tafsir-failed'),
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              _timedOut
                  ? 'تعذر جلب التفسير الآن، طال الانتظار ولم '
                      'يصل رد من مصدره. تأكد من اتصالك ثم أعد '
                      'المحاولة، والمصحف والتلاوة والأذكار '
                      'تعمل كاملة دون إنترنت في هذه الأثناء.'
                  : 'تعذر جلب التفسير الآن. التفسير يعرض متصلاً من '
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
            if (ayahTafsir != null) ...<Widget>[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.mist,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold),
                ),
                child: Text(
                  'هذا آخر تفسير وصل إليك في هذه الجلسة '
                  '(${_shownEdition?.name ?? _edition.name})، '
                  'يبقى ظاهراً حتى تنجح إعادة المحاولة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14.5,
                    height: 1.7,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ..._tafsirContent(ayahTafsir),
            ],
          ],
        ),
      );
    }
    if (ayahTafsir != null) {
      return SizedBox(
        key: ValueKey<String>(
          'tafsir-content-${_shownEdition?.identifier}',
        ),
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _tafsirContent(ayahTafsir),
        ),
      );
    }
    return const SizedBox.shrink(
      key: ValueKey<String>('tafsir-empty'),
    );
  }

  /// نص التفسير المعروض وزر السورة كاملة، بعنوان طبعة
  /// النص نفسه لا الطبعة المختارة إن اختلفتا عند الفشل.
  List<Widget> _tafsirContent(AyahTafsir ayahTafsir) {
    final TafsirEdition shown = _shownEdition ?? _edition;
    return <Widget>[
      Text(
        '${shown.name} — الآية ${ayahTafsir.ayahNumber}',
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
          onPressed: () => setState(() => _showWholeSurah = !_showWholeSurah),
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
      if (_showWholeSurah && _tafsir != null) ...<Widget>[
        const SizedBox(height: 14),
        for (final AyahTafsir item in _tafsir!) ...<Widget>[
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
              children: <Widget>[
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
    ];
  }
}
