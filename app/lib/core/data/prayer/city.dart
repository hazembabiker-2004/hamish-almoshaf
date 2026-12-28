/// مدينة باختيار يدوي للمواقيت والقبلة، من أصل صغير
/// `assets/data/cities.json` (إحداثيات GeoNames، SOURCES.md §6).
/// السودان أولاً ثم عواصم عربية وإسلامية ومدن جاليات كبرى.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:hamish_almushaf/core/data/adhkar/adhkar_repository.dart'
    show AssetTextLoader;

@immutable
final class City {
  const City({
    required this.nameAr,
    required this.countryAr,
    required this.latitude,
    required this.longitude,
    required this.utcOffsetHours,
  });

  factory City.fromJson(Map<String, Object?> json) {
    final Object? nameAr = json['nameAr'];
    final Object? countryAr = json['countryAr'];
    final Object? lat = json['lat'];
    final Object? lng = json['lng'];
    final Object? utcOffset = json['utcOffset'];
    if (nameAr is! String ||
        nameAr.isEmpty ||
        countryAr is! String ||
        countryAr.isEmpty ||
        lat is! num ||
        lat < -90 ||
        lat > 90 ||
        lng is! num ||
        lng < -180 ||
        lng > 180 ||
        utcOffset is! num ||
        utcOffset < -12 ||
        utcOffset > 14) {
      throw FormatException('مدينة ناقصة الحقول في الأصل: $json');
    }
    return City(
      nameAr: nameAr,
      countryAr: countryAr,
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      utcOffsetHours: utcOffset.toDouble(),
    );
  }

  final String nameAr;
  final String countryAr;
  final double latitude;
  final double longitude;

  /// فارق التوقيت القياسي عن UTC بالساعات، دون توقيت صيفي؛
  /// من يعمل بالتوقيت الصيفي يعدّله من الإعدادات عند الحاجة.
  final double utcOffsetHours;

  @override
  bool operator ==(Object other) =>
      other is City &&
      other.nameAr == nameAr &&
      other.countryAr == countryAr &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.utcOffsetHours == utcOffsetHours;

  @override
  int get hashCode =>
      Object.hash(nameAr, countryAr, latitude, longitude, utcOffsetHours);
}

/// مستودع المدن: يحمل الأصل مرة واحدة ويخزنه في الذاكرة.
final class CitiesRepository {
  CitiesRepository({AssetTextLoader? loader})
      : _loader = loader ?? rootBundle.loadString;

  /// مسار أصل المدن داخل حزمة التطبيق.
  static const String assetPath = 'assets/data/cities.json';

  final AssetTextLoader _loader;
  List<City>? _cache;

  /// كل المدن بترتيب الأصل: السودان أولاً.
  Future<List<City>> loadAll() async {
    final List<City>? cached = _cache;
    if (cached != null) {
      return cached;
    }
    final List<City> parsed = parseCities(await _loader(assetPath));
    _cache = parsed;
    return parsed;
  }

  /// بحث جزئي في اسم المدينة أو بلدها؛ الفراغ يعيد الكل.
  Future<List<City>> search(String query) async {
    final List<City> all = await loadAll();
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      return all;
    }
    return List<City>.unmodifiable(all.where(
      (City city) =>
          city.nameAr.contains(trimmed) || city.countryAr.contains(trimmed),
    ));
  }

  /// تحليل نص الأصل والتحقق من سلامته.
  static List<City> parseCities(String jsonText) {
    final Object? decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('أصل المدن ليس كائن JSON');
    }
    final Object? rawList = decoded['cities'];
    if (rawList is! List<Object?> || rawList.isEmpty) {
      throw const FormatException('أصل المدن بلا قائمة cities');
    }
    return List<City>.unmodifiable(<City>[
      for (final Object? raw in rawList)
        if (raw is Map<String, Object?>)
          City.fromJson(raw)
        else
          throw const FormatException('عنصر مدينة ليس كائن JSON'),
    ]);
  }
}
