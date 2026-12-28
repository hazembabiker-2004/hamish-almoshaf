/// مستودع أسماء الله الحسنى والأدعية والرقية: يحمل الأصل الصغير
/// `assets/data/names_duas.json` مرة واحدة ويخزنه في الذاكرة،
/// محلياً على الهاتف بلا قاعدة بيانات. حجمه نحو 41KB خاماً ونحو
/// 9KB مضغوطاً، فيبقى مع أصل الأذكار (نحو 40KB) داخل بند
/// «الأذكار والأدعية وأسماء الله والرقية» في ميزانية الحجم
/// (0.4MB) بهامش واسع.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hamish_almushaf/core/data/arabic_search.dart';
import 'package:hamish_almushaf/features/names_duas/names_duas_models.dart';

/// محمّل نص أصل بمساره؛ يبدل في الاختبارات بقراءة ملف مباشرة.
typedef NamesDuasAssetLoader = Future<String> Function(String assetPath);

final class NamesDuasRepository {
  NamesDuasRepository({NamesDuasAssetLoader? loader})
      : _loader = loader ?? rootBundle.loadString;

  /// مسار أصل الأسماء والأدعية والرقية داخل حزمة التطبيق،
  /// وهو داخل مجلد `assets/data/` المعلن أصلاً في pubspec.
  static const String assetPath = 'assets/data/names_duas.json';

  /// عدد الأسماء الواجب في الأصل، لا يقبل أقل ولا أكثر.
  static const int expectedNamesCount = 99;

  final NamesDuasAssetLoader _loader;
  NamesDuasContent? _cache;

  /// المحتوى كاملاً: الأسماء والأدعية والرقية والنسبة.
  Future<NamesDuasContent> loadAll() async {
    final NamesDuasContent? cached = _cache;
    if (cached != null) {
      return cached;
    }
    final NamesDuasContent parsed = parseNamesDuas(await _loader(assetPath));
    _cache = parsed;
    return parsed;
  }

  /// بحث عربي مطبّع في الأسماء ومعانيها: بلا تشكيل وبتوحيد
  /// صور الألف والتاء المربوطة، كبحث المصحف نفسه.
  Future<List<DivineName>> searchNames(String query) async {
    final NamesDuasContent content = await loadAll();
    return filterNames(content.names, query);
  }

  /// بحث عربي مطبّع في عناوين الأدعية ونصوصها ومصادرها،
  /// مقصوراً على فئة واحدة إن حددت.
  Future<List<DuaText>> searchDuas(
    String query, {
    NamesDuasCategory? category,
  }) async {
    final NamesDuasContent content = await loadAll();
    final List<DuaText> pool =
        category == null ? content.duas : content.duasOf(category);
    return filterDuas(pool, query);
  }

  /// تصفية الأسماء باستعلام مطبّع؛ الاستعلام الفارغ يعيد الكل.
  static List<DivineName> filterNames(List<DivineName> names, String query) {
    final String needle = normalizeArabic(query);
    if (needle.isEmpty) {
      return List<DivineName>.unmodifiable(names);
    }
    return List<DivineName>.unmodifiable(
      names.where(
        (DivineName name) =>
            normalizeArabic(name.name).contains(needle) ||
            normalizeArabic(name.meaning).contains(needle),
      ),
    );
  }

  /// تصفية الأدعية باستعلام مطبّع؛ الاستعلام الفارغ يعيد الكل.
  static List<DuaText> filterDuas(List<DuaText> duas, String query) {
    final String needle = normalizeArabic(query);
    if (needle.isEmpty) {
      return List<DuaText>.unmodifiable(duas);
    }
    return List<DuaText>.unmodifiable(
      duas.where(
        (DuaText dua) =>
            normalizeArabic(dua.title).contains(needle) ||
            normalizeArabic(dua.text).contains(needle) ||
            normalizeArabic(dua.source).contains(needle),
      ),
    );
  }

  /// تحليل نص الأصل والتحقق من سلامته: 99 اسماً فريداً بترتيب
  /// متسلسل، وكل فئة أدعية ممثلة، ومعرفات فريدة، ونسبة موجودة.
  /// أي خلل يرمي [FormatException] فلا يعرض محتوى ناقص صامتاً.
  static NamesDuasContent parseNamesDuas(String jsonText) {
    final Object? decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('أصل الأسماء والأدعية ليس كائن JSON');
    }
    final List<DivineName> names = _parseList(
      decoded['names'],
      'names',
      DivineName.fromJson,
    );
    if (names.length != expectedNamesCount) {
      throw FormatException(
        'أصل الأسماء فيه ${names.length} اسماً لا $expectedNamesCount',
      );
    }
    final Set<String> seenNames = <String>{};
    for (int i = 0; i < names.length; i++) {
      if (names[i].id != i + 1) {
        throw FormatException('ترتيب الأسماء منقطع عند ${names[i].name}');
      }
      if (!seenNames.add(names[i].name)) {
        throw FormatException('اسم مكرر في الأصل: ${names[i].name}');
      }
    }
    final List<DuaText> duas = _parseList(
      decoded['duas'],
      'duas',
      DuaText.fromJson,
    );
    final Set<int> duaIds = <int>{};
    final Set<NamesDuasCategory> categories = <NamesDuasCategory>{};
    for (final DuaText dua in duas) {
      if (!duaIds.add(dua.id)) {
        throw FormatException('معرف دعاء مكرر: ${dua.id}');
      }
      categories.add(dua.category);
    }
    const Set<NamesDuasCategory> duaCategories = <NamesDuasCategory>{
      NamesDuasCategory.quranic,
      NamesDuasCategory.prophetic,
      NamesDuasCategory.ruqyah,
    };
    if (!categories.containsAll(duaCategories)) {
      throw const FormatException('أصل الأدعية ينقصه تمثيل فئة كاملة');
    }
    final List<AttributionNote> attribution = _parseList(
      decoded['attribution'],
      'attribution',
      AttributionNote.fromJson,
    );
    if (attribution.isEmpty) {
      throw const FormatException('أصل الأسماء والأدعية بلا نسبة وترخيص');
    }
    final Object? note = decoded['note'];
    if (note is! String || note.trim().isEmpty) {
      throw const FormatException('أصل الأسماء والأدعية بلا شرح وسم الدرجة');
    }
    return NamesDuasContent(
      names: List<DivineName>.unmodifiable(names),
      duas: List<DuaText>.unmodifiable(duas),
      attribution: List<AttributionNote>.unmodifiable(attribution),
      note: note,
    );
  }

  static List<T> _parseList<T>(
    Object? raw,
    String key,
    T Function(Map<String, Object?> json) fromJson,
  ) {
    if (raw is! List<Object?> || raw.isEmpty) {
      throw FormatException('أصل الأسماء والأدعية بلا قائمة $key');
    }
    return <T>[
      for (final Object? item in raw)
        if (item is Map<String, Object?>)
          fromJson(item)
        else
          throw FormatException('عنصر $key ليس كائن JSON'),
    ];
  }
}
