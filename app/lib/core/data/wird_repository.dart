/// حفظ الورد والختمة والحفظ محلياً على الهاتف وحده.
///
/// اخترنا SharedPreferences بصيغة JSON واحدة مفتاحها مُصدَّر بإصدار
/// بدل هجرة قاعدة المستخدم: الحالة صغيرة، والقراءة المتسامحة في
/// [WirdState.fromJson] تعيد افتراضياً آمناً عند أي نقص، فلا هجرة
/// تعرّض علامات المستخدم وآخر موضعه لأي خطر. بلا حساب وبلا خادم.
library;

import 'dart:convert';

import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// واجهة حفظ حالة الورد والختمة والحفظ.
abstract interface class WirdRepository {
  /// الحالة المحفوظة، أو افتراضية جديدة إن لم يحفظ شيء بعد.
  Future<WirdState> load();

  /// حفظ الحالة كاملة محلياً.
  Future<void> save(WirdState state);
}

/// تنفيذ SharedPreferences: JSON واحد بمفتاح مُصدَّر بإصدار.
final class SharedPreferencesWirdRepository implements WirdRepository {
  const SharedPreferencesWirdRepository();

  /// مفتاح الحالة في التفضيلات المحلية.
  static const String storageKey = 'hamish.wird.v1';

  /// مفتاح نسخة احتياطية إن وُجدت قيمة مشوّهة لا تُقرأ.
  static const String corruptBackupKey = 'hamish.wird.v1.corrupt';

  @override
  Future<WirdState> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return const WirdState();
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map) {
        return WirdState.fromJson(<String, Object?>{
          for (final MapEntry<Object?, Object?> entry in decoded.entries)
            if (entry.key is String) entry.key! as String: entry.value,
        });
      }
      throw const FormatException('wird state is not a JSON object');
    } on FormatException {
      // القيمة المشوّهة لا تُمحى: تنسخ مرة واحدة لمفتاح احتياطي
      // ويبدأ صاحبها من افتراضي آمن بدل انهيار الشاشة.
      if (prefs.getString(corruptBackupKey) == null) {
        await prefs.setString(corruptBackupKey, raw);
      }
      return const WirdState();
    }
  }

  @override
  Future<void> save(WirdState state) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(state.toJson()));
  }
}

/// تنفيذ في الذاكرة للاختبارات والمعاينة، لا يحفظ على القرص.
final class InMemoryWirdRepository implements WirdRepository {
  InMemoryWirdRepository([WirdState initial = const WirdState()])
      : _state = initial;

  WirdState _state;

  /// آخر حالة محفوظة، للفحص في الاختبارات.
  WirdState get current => _state;

  @override
  Future<WirdState> load() async => _state;

  @override
  Future<void> save(WirdState state) async {
    _state = state;
  }
}
