/// البحث العربي المطبّع في الذاكرة — TANZIL_SLICE.md §5 و§9.5.
///
/// [normalizeArabic] تطابق خوارزمية مولّد البذرة
/// (`tool/build_quran_seed.py`) حرفياً، وتطبّق على استعلام المستخدم
/// وعلى نسخة ذاكرة من نص البحث البسيط فقط، ولا تطبّق أبداً على
/// النص العثماني المعروض ولا تخزّن بدله. بحث العبارة الجزئي مقصود:
/// العربية الملتصقة بالواو والفاء تكسر بحث الرمز الكامل، وقياس §5
/// أثبت ذلك على FTS5.
///
/// ملاحظة تطابق: المولّد يبدأ بتطبيع NFC، ولا NFC في مكتبة Dart
/// الأساسية. الصور المفككة التي قد تصل من لوحة المفاتيح تعالج هنا
/// بالنتيجة نفسها، لأن علامات التركيب العربية (الهمزة والمدة فوق
/// الحرف وتحته) داخل نطاق التشكيل المحذوف أصلاً: «ا» مع همزة
/// مركبة تصير «ا» كما تصير «إ» الموحدة، و«و» مع همزة تصير «و»
/// كما تصير «ؤ». اختبارات الوحدة تثبت هذه المتجهات المفككة.

library;

import 'package:flutter/foundation.dart';

// التشكيل والألف الخنجرية وعلامات الوقف والتطويل، بالنطاقات نفسها
// في المولّد: U+064B..U+065F وU+0670 وU+06D6..U+06ED وU+0640.
final RegExp _diacritics = RegExp('[ً-ٰٟۖ-ۭـ]');

// ما ليس حرفاً ولا علامة تركيب ولا رقماً ولا شرطة سفلية يصير
// مسافة، مقابل نمط الترقيم في المولّد.
final RegExp _punctuation = RegExp(r'[^\p{L}\p{M}\p{N}_]+', unicode: true);

final RegExp _whitespace = RegExp(r'\s+');

const Map<String, String> _unify = <String, String>{
  'إ': 'ا',
  'أ': 'ا',
  'آ': 'ا',
  'ٱ': 'ا',
  'ؤ': 'و',
  'ئ': 'ي',
  'ى': 'ي',
  'ة': 'ه',
};

/// تطبيع نص عربي للبحث: حذف التشكيل وعلامات الوقف والتطويل،
/// وتوحيد صور الألف والهمزة والألف المقصورة والتاء المربوطة،
/// وحذف الترقيم، وضغط المسافات.
String normalizeArabic(String text) {
  final String stripped = text.replaceAll(_diacritics, '');
  final StringBuffer unified = StringBuffer();
  for (final int rune in stripped.runes) {
    final String char = String.fromCharCode(rune);
    unified.write(_unify[char] ?? char);
  }
  final String spaced = unified.toString().replaceAll(_punctuation, ' ');
  return spaced.split(_whitespace).where((String w) => w.isNotEmpty).join(' ');
}

/// مطابقة واحدة داخل فهرس البحث قبل جلب الآية للعرض.
@immutable
final class ArabicSearchMatch {
  const ArabicSearchMatch({
    required this.ayahId,
    required this.matchStart,
    required this.matchEnd,
  });

  /// المعرف الشامل للآية المطابقة.
  final int ayahId;

  /// بداية المطابقة في النص المطبّع.
  final int matchStart;

  /// نهاية المطابقة في النص المطبّع، غير شاملة.
  final int matchEnd;

  @override
  bool operator ==(Object other) {
    return other is ArabicSearchMatch &&
        other.ayahId == ayahId &&
        other.matchStart == matchStart &&
        other.matchEnd == matchEnd;
  }

  @override
  int get hashCode => Object.hash(ayahId, matchStart, matchEnd);

  @override
  String toString() => 'ArabicSearchMatch($ayahId, $matchStart..$matchEnd)';
}

/// فهرس ذاكرة لنصوص البحث المطبّعة بترتيب المصحف.
///
/// يبنى مرة واحدة عند أول بحث من نص البحث البسيط الحرفي ويبقى في
/// الذاكرة (6236 سلسلة). إن قيس بناؤه ثقيلاً على جهاز نقل إلى
/// عازل بقرار قياس، لا افتراضاً.
final class ArabicSearchIndex {
  ArabicSearchIndex._(this._ayahIds, this._normalizedTexts);

  /// بناء الفهرس من أزواج المعرف الشامل ونص البحث، بترتيب المصحف.
  factory ArabicSearchIndex.fromSearchTexts(
    Iterable<({int ayahId, String searchText})> entries,
  ) {
    final List<int> ayahIds = <int>[];
    final List<String> normalizedTexts = <String>[];
    for (final ({int ayahId, String searchText}) entry in entries) {
      ayahIds.add(entry.ayahId);
      normalizedTexts.add(normalizeArabic(entry.searchText));
    }
    return ArabicSearchIndex._(ayahIds, normalizedTexts);
  }

  final List<int> _ayahIds;
  final List<String> _normalizedTexts;

  /// عدد الآيات المفهرسة.
  int get length => _ayahIds.length;

  /// بحث عبارة جزئية بترتيب المصحف. استعلام مطبّع أقصر من حرفين
  /// يعيد قائمة فارغة، و[limit] يحد عدد النتائج.
  List<ArabicSearchMatch> search(String query, {int limit = 100}) {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'يجب أن يكون موجباً');
    }
    final String needle = normalizeArabic(query);
    if (needle.length < 2) {
      return const <ArabicSearchMatch>[];
    }
    final List<ArabicSearchMatch> matches = <ArabicSearchMatch>[];
    for (int i = 0; i < _normalizedTexts.length; i++) {
      final int start = _normalizedTexts[i].indexOf(needle);
      if (start >= 0) {
        matches.add(ArabicSearchMatch(
          ayahId: _ayahIds[i],
          matchStart: start,
          matchEnd: start + needle.length,
        ));
        if (matches.length >= limit) {
          break;
        }
      }
    }
    return matches;
  }
}
