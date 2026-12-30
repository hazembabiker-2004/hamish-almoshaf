/// مستودع الأذكار: يحمل الأصل الصغير `assets/data/adhkar.json`
/// مرة واحدة ويخزنه في الذاكرة، بلا إنترنت وبلا قاعدة بيانات.
/// حجمه نحو 47KB، داخل بند الأذكار في ميزانية الحجم (0.4MB).
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hamish_almushaf/core/data/adhkar/dhikr.dart';

/// محمّل نص أصل بمساره؛ يبدل في الاختبارات بقراءة ملف مباشرة.
typedef AssetTextLoader = Future<String> Function(String assetPath);

final class AdhkarRepository {
  AdhkarRepository({AssetTextLoader? loader})
      : _loader = loader ?? rootBundle.loadString;

  /// مسار أصل الأذكار داخل حزمة التطبيق.
  static const String assetPath = 'assets/data/adhkar.json';

  final AssetTextLoader _loader;
  List<Dhikr>? _cache;

  /// كل الأذكار بترتيب الأصل: الفئات، وداخل كل فئة ترتيب
  /// التطبيق الخاص (القرآن ثم المتفق عليه ثم الصحيح ثم الحسن).
  Future<List<Dhikr>> loadAll() async {
    final List<Dhikr>? cached = _cache;
    if (cached != null) {
      return cached;
    }
    final List<Dhikr> parsed = parseAdhkar(await _loader(assetPath));
    _cache = parsed;
    return parsed;
  }

  /// أذكار فئة واحدة بترتيبها في الأصل.
  Future<List<Dhikr>> byCategory(AdhkarCategory category) async {
    final List<Dhikr> all = await loadAll();
    return List<Dhikr>.unmodifiable(
      all.where((Dhikr dhikr) => dhikr.category == category),
    );
  }

  /// تحليل نص الأصل والتحقق من سلامته: معرفات فريدة وكل فئة ممثلة.
  /// أي خلل يرمي [FormatException] فلا يعرض محتوى ناقص صامتاً.
  static List<Dhikr> parseAdhkar(String jsonText) {
    final Object? decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('أصل الأذكار ليس كائن JSON');
    }
    final Object? rawList = decoded['adhkar'];
    if (rawList is! List<Object?> || rawList.isEmpty) {
      throw const FormatException('أصل الأذكار بلا قائمة adhkar');
    }
    final List<Dhikr> adhkar = <Dhikr>[
      for (final Object? raw in rawList)
        if (raw is Map<String, Object?>)
          Dhikr.fromJson(raw)
        else
          throw const FormatException('عنصر ذكر ليس كائن JSON'),
    ];
    final Set<int> ids = <int>{};
    final Set<AdhkarCategory> categories = <AdhkarCategory>{};
    for (final Dhikr dhikr in adhkar) {
      if (!ids.add(dhikr.id)) {
        throw FormatException('معرف ذكر مكرر: ${dhikr.id}');
      }
      categories.add(dhikr.category);
    }
    if (categories.length != AdhkarCategory.values.length) {
      throw const FormatException('أصل الأذكار ينقصه تمثيل فئة كاملة');
    }
    return List<Dhikr>.unmodifiable(adhkar);
  }
}
