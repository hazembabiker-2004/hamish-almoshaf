import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// بحث في الآيات بلا تشكيل تظهر مواضعه مباشرة: يكتب القارئ
/// العبارة كما يعرفها، فيبحث مستودع البيانات في نص البحث
/// المحلي ويعيد المواضع بترتيب المصحف، وتعرض الآية هنا
/// بنصها العثماني الحرفي وموضعها كاملاً: السورة ورقم الآية
/// والصفحة والجزء. ضغط النتيجة يفتح الآية نفسها في المصحف
/// بمميزاتها وزر سماعها. فهرس البحث يجهز عند فتح التبويب،
/// والنتائج مخزنة وافتراضية كسولة، ونتيجة بحث قديم لا
/// تظهر فوق بحث أحدث. تمييز موضع العبارة داخل النص بند
/// لاحق كما في العقد، فلا يدّعى هنا.
class AyahSearch extends StatefulWidget {
  const AyahSearch({
    super.key,
    required this.repository,
    required this.surahNameOf,
    required this.onOpenHit,
  });

  final QuranRepository repository;

  /// اسم السورة برقمها لعرض موضع النتيجة.
  final String Function(int surahId) surahNameOf;
  final ValueChanged<SearchHit> onOpenHit;

  @override
  State<AyahSearch> createState() => _AyahSearchState();
}

class _AyahSearchState extends State<AyahSearch> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  bool _failed = false;
  bool _searched = false;
  List<SearchHit> _hits = const [];
  Map<int, int> _hitIndexByAyahId = const <int, int>{};

  /// جيل البحث الحالي: نتيجة بحث تجاوزه بحث أحدث تهمل،
  /// فلا تومض نتائج عبارة قديمة فوق عبارة أحدث.
  int _generation = 0;

  /// ذاكرة نتائج لكل مستودع تبقى بعد تبديل تبويب اللوح،
  /// فإعادة عبارة بحثت قبل قليل تظهر في الإطار نفسه.
  static final Expando<Map<String, List<SearchHit>>> _caches =
      Expando<Map<String, List<SearchHit>>>();
  static final Expando<bool> _prewarmed = Expando<bool>();

  Map<String, List<SearchHit>> get _cache =>
      _caches[widget.repository] ??= <String, List<SearchHit>>{};

  @override
  void initState() {
    super.initState();
    // تجهيز فهرس بحث المستودع عند فتح تبويب البحث، أثناء
    // قراءة التلميح وكتابة العبارة، فتظهر أول نتيجة مباشرة
    // بلا انتظار بناء الفهرس عند أول حرفين.
    if (_prewarmed[widget.repository] != true) {
      _prewarmed[widget.repository] = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          widget.repository
              .search('الله', limit: 1)
              .then((_) {}, onError: (Object _) {}),
        );
      });
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _setHits(List<SearchHit> hits) {
    _hits = hits;
    _hitIndexByAyahId = <int, int>{
      for (int i = 0; i < hits.length; i++) hits[i].ayah.id: i,
    };
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final String query = value.trim();
    final int generation = ++_generation;
    if (query.length < 2) {
      setState(() {
        _searched = false;
        _failed = false;
        _searching = false;
        _setHits(const <SearchHit>[]);
      });
      return;
    }
    final List<SearchHit>? cached = _cache[query];
    if (cached != null) {
      // نتيجة مخزنة: تظهر مباشرة في إطار الكتابة نفسه.
      setState(() {
        _setHits(cached);
        _searched = true;
        _failed = false;
        _searching = false;
      });
      return;
    }
    // مؤشر البحث يظهر فوراً، والبحث نفسه بعد مهلة قصيرة
    // جداً تجمع ضربات الكتابة السريعة بلا إحساس انتظار.
    setState(() {
      _searching = true;
      _failed = false;
    });
    _debounce = Timer(const Duration(milliseconds: 90), () {
      unawaited(_search(query, generation));
    });
  }

  Future<void> _search(String query, int generation) async {
    final List<SearchHit>? cached = _cache[query];
    if (cached != null) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _setHits(cached);
        _searched = true;
        _searching = false;
        _failed = false;
      });
      return;
    }
    if (mounted && generation == _generation) {
      setState(() {
        _searching = true;
        _failed = false;
      });
    }
    try {
      final List<SearchHit> hits = await widget.repository.search(query);
      final Map<String, List<SearchHit>> cache = _cache;
      cache.remove(query);
      cache[query] = hits;
      while (cache.length > 16) {
        cache.remove(cache.keys.first);
      }
      if (!mounted || generation != _generation) return;
      setState(() {
        _setHits(hits);
        _searched = true;
        _searching = false;
      });
    } on Object {
      if (!mounted || generation != _generation) return;
      setState(() {
        _failed = true;
        _searching = false;
      });
    }
  }

  void _retry() {
    final String query = _controller.text.trim();
    if (query.length < 2) return;
    unawaited(_search(query, ++_generation));
  }

  Widget _status() {
    if (_searching && _hits.isEmpty) {
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            'جارٍ البحث في المصحف…',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.goldDark,
            ),
          ),
        ),
      );
    }
    if (_failed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'تعذر إتمام البحث، حاول مرة أخرى.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.clay,
            ),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton(
              onPressed: _retry,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.mosque,
                foregroundColor: AppColors.paper,
                textStyle: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('إعادة البحث'),
            ),
          ),
        ],
      );
    }
    if (_searched && _hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Text(
          'لا موضع بهذه العبارة، جرّب كلمات أقل أو صورة أخرى للكلمة.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 15,
            color: AppColors.goldDark,
          ),
        ),
      );
    }
    if (_searched || _hits.isNotEmpty) {
      return Semantics(
        liveRegion: true,
        child: Text(
          _searching
              ? 'جارٍ البحث في المصحف…'
              : _hits.length >= 100
                  ? 'وجدنا مواضع كثيرة، تظهر أول 100 موضع بترتيب المصحف.'
                  : 'وجدنا ${_hits.length} '
                      '${_hits.length == 1 ? 'موضعاً واحداً' : 'موضعاً'} '
                      'بترتيب المصحف، اضغط الموضع لفتح الآية '
                      'ومميزاتها والاستماع إليها.',
          style: TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.goldDark,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(
        'اكتب عبارة من الآية بلا تشكيل وبلا همزات إن شئت، '
        'وتظهر مواضعها في المصحف كله مباشرة.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: 'IBMPlexSansArabic',
          fontSize: 15,
          height: 1.7,
          color: AppColors.goldDark,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool bounded = constraints.hasBoundedHeight;
        final Widget results = CustomScrollView(
          // نتائج افتراضية كسولة: مئة موضع لا تبنى دفعة
          // واحدة، بل ما حول الشاشة منها فقط.
          cacheExtent: 600,
          slivers: [
            SliverToBoxAdapter(child: _status()),
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
            if (_hits.isNotEmpty && !_failed)
              SliverList.builder(
                itemCount: _hits.length,
                findChildIndexCallback: (Key key) {
                  if (key is ValueKey<int>) {
                    return _hitIndexByAyahId[key.value];
                  }
                  return null;
                },
                itemBuilder: (BuildContext context, int index) {
                  final SearchHit hit = _hits[index];
                  return RepaintBoundary(
                    key: ValueKey<int>(hit.ayah.id),
                    child: _HitRow(
                      hit: hit,
                      surahName: widget.surahNameOf(hit.ayah.surahId),
                      onTap: () => widget.onOpenHit(hit),
                    ),
                  );
                },
              ),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (value) {
                final String query = value.trim();
                if (query.length >= 2) {
                  _debounce?.cancel();
                  unawaited(_search(query, ++_generation));
                }
              },
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 16,
                color: AppColors.ink,
              ),
              decoration: InputDecoration(
                labelText: 'بحث في الآيات',
                hintText: 'ابحث في الآيات بلا تشكيل، مثل: اياك نعبد',
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                hintStyle: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  color: AppColors.goldDark,
                ),
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(12),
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
                  borderSide: BorderSide(color: AppColors.gold),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.gold),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.mosque, width: 2),
                ),
              ),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: OutlinedButton(
                onPressed: _controller.text.trim().isEmpty
                    ? null
                    : () {
                        _controller.clear();
                        _onChanged('');
                      },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.mosqueDark,
                  side: BorderSide(color: AppColors.goldDark, width: 1.4),
                  textStyle: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                child: const Text('امسح عبارة البحث'),
              ),
            ),
            const SizedBox(height: 10),
            if (bounded)
              Expanded(child: results)
            else
              SizedBox(height: 520, child: results),
          ],
        );
      },
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({
    required this.hit,
    required this.surahName,
    required this.onTap,
  });

  final SearchHit hit;
  final String surahName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ayah = hit.ayah;
    final place = 'سورة $surahName، الآية ${ayah.ayahNo}، صفحة ${ayah.page}، '
        'الجزء ${ayah.juz}';
    return Semantics(
      button: true,
      label:
          '$place: ${ayah.textUthmani}. اضغط لفتح الآية ومميزاتها والاستماع إليها',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.paper,
              border: Border.all(color: AppColors.gold),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  place,
                  style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  ayah.textUthmani,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    height: 1.9,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    HamishIconView(
                      icon: HamishIcon.play,
                      size: 20,
                      color: AppColors.mosque,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'اضغط لفتح الآية ومميزاتها والاستماع إليها',
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.mosque,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
