/// حفظ حالة وضع رمضان محلياً على الهاتف وحده، بلا حساب وبلا خادم.
///
/// على نمط مستودع الورد نفسه: SharedPreferences بصيغة JSON واحدة
/// بمفتاح مُصدَّر بإصدار، وقراءة متسامحة تعيد افتراضياً آمناً عند
/// أي نقص، وقيمة مشوّهة تنسخ لمفتاح احتياطي ولا تمحى.
library;

import 'dart:convert';

import 'package:hamish_almushaf/features/ramadan/ramadan_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// واجهة حفظ حالة وضع رمضان وتتبع صيامه.
abstract interface class RamadanRepository {
  /// الحالة المحفوظة، أو افتراضية جديدة إن لم يحفظ شيء بعد.
  Future<RamadanState> load();

  /// حفظ الحالة كاملة محلياً.
  Future<void> save(RamadanState state);
}

/// تنفيذ SharedPreferences: JSON واحد بمفتاح مُصدَّر بإصدار.
final class SharedPreferencesRamadanRepository implements RamadanRepository {
  const SharedPreferencesRamadanRepository();

  /// مفتاح الحالة في التفضيلات المحلية.
  static const String storageKey = 'hamish.ramadan.v1';

  /// مفتاح نسخة احتياطية إن وُجدت قيمة مشوّهة لا تُقرأ.
  static const String corruptBackupKey = 'hamish.ramadan.v1.corrupt';

  @override
  Future<RamadanState> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const RamadanState();
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return RamadanState.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            if (entry.key is String) entry.key! as String: entry.value,
        });
      }
      throw const FormatException('ramadan state is not a JSON object');
    } on FormatException {
      if (prefs.getString(corruptBackupKey) == null) {
        await prefs.setString(corruptBackupKey, raw);
      }
      return const RamadanState();
    }
  }

  @override
  Future<void> save(RamadanState state) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(state.toJson()));
  }
}

/// تنفيذ في الذاكرة للاختبارات والمعاينة، لا يحفظ على القرص.
final class InMemoryRamadanRepository implements RamadanRepository {
  InMemoryRamadanRepository([RamadanState initial = const RamadanState()])
      : _state = initial;

  RamadanState _state;

  /// آخر حالة محفوظة، للفحص في الاختبارات.
  RamadanState get current => _state;

  @override
  Future<RamadanState> load() async => _state;

  @override
  Future<void> save(RamadanState state) async {
    _state = state;
  }
}
