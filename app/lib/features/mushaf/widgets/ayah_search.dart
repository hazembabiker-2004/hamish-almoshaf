import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_repository.dart';
import 'package:hamish_almushaf/core/theme/app_colors.dart';
import 'package:hamish_almushaf/core/widgets/hamish_icons.dart';

/// بحث في الآيات بلا تشكيل: يكتب القارئ العبارة كما يعرفها،
/// فيبحث مستودع البيانات في نص البحث المحلي ويعيد المواضع بترتيب
/// المصحف، وتعرض الآية هنا بنصها العثماني الحرفي وموضعها كاملاً:
/// السورة ورقم الآية والصفحة والجزء. ضغط النتيجة يفتح موضعها.
/// تمييز موضع العبارة داخل النص بند لاحق كما في العقد، فلا يدّعى هنا.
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

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _searched = false;
        _failed = false;
        _hits = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_search(value.trim()));
    });
  }

  Future<void> _search(String query) async {
    setState(() {
      _searching = true;
      _failed = false;
    });
    try {
      final hits = await widget.repository.search(query);
      if (!mounted || _controller.text.trim() != query) return;
      setState(() {
        _hits = hits;
        _searched = true;
        _searching = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _searching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: (value) {
            if (value.trim().length >= 2) unawaited(_search(value.trim()));
          },
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            color: AppColors.ink,
          ),
          decoration: InputDecoration(
            labelText: 'بحث في الآيات',
            hintText: 'ابحث في الآيات بلا تشكيل، مثل: اياك نعبد',
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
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
              borderSide: const BorderSide(color: AppColors.mosque, width: 2),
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
              side: const BorderSide(color: AppColors.goldDark, width: 1.4),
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
        if (_searching)
          Semantics(
            liveRegion: true,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'جارٍ البحث في المصحف…',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.goldDark,
                ),
              ),
            ),
          )
        else if (_failed) ...[
          const Text(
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
              onPressed: () => unawaited(_search(_controller.text.trim())),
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
        ] else if (_searched && _hits.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'لا موضع بهذه العبارة، جرّب كلمات أقل أو صورة أخرى للكلمة.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                color: AppColors.goldDark,
              ),
            ),
          )
        else if (_searched) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _hits.length >= 100
                  ? 'وجدنا مواضع كثيرة، تظهر أول 100 موضع بترتيب المصحف.'
                  : 'وجدنا ${_hits.length} '
                      '${_hits.length == 1 ? 'موضعاً واحداً' : 'موضعاً'} '
                      'بترتيب المصحف، اضغط الموضع لفتحه.',
              style: const TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.goldDark,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final hit in _hits)
            _HitRow(
              hit: hit,
              surahName: widget.surahNameOf(hit.ayah.surahId),
              onTap: () => widget.onOpenHit(hit),
            ),
        ] else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text(
              'اكتب عبارة من الآية بلا تشكيل وبلا همزات إن شئت، '
              'وتظهر مواضعها في المصحف كله.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                height: 1.7,
                color: AppColors.goldDark,
              ),
            ),
          ),
      ],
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
      label: '$place: ${ayah.textUthmani}. اضغط لفتح الموضع',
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
                  style: const TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mosque,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  ayah.textUthmani,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    height: 1.9,
                    color: AppColors.ink,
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
