/// اختبارات الحفظ المحلي للورد والختمة والحفظ.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const SharedPreferencesWirdRepository repository =
      SharedPreferencesWirdRepository();

  test('بلا حفظ سابق تعود حالة افتراضية جاهزة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final WirdState state = await repository.load();
    expect(state.daily.goalAyahs, 20);
    expect(state.khatma.totalDays, 30);
    expect(state.hifz, isEmpty);
  });

  test('حفظ وقراءة من التفضيلات المحلية بلا فقد', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final WirdState state = const WirdState().recordWirdReading(
      DateTime(2026, 12, 28),
      20,
    );
    await repository.save(state);
    final WirdState restored = await repository.load();
    expect(restored.daily.positionAyahId, 21);
    expect(restored.wirdDoneToday(DateTime(2026, 12, 28)), 20);
  });

  test('قيمة مشوّهة لا تنهار ولا تمحى بل تنسخ احتياطياً', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      SharedPreferencesWirdRepository.storageKey: '{ليس JSON',
    });
    final WirdState state = await repository.load();
    expect(state.daily.goalAyahs, 20, reason: 'افتراضي آمن');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString(SharedPreferencesWirdRepository.corruptBackupKey),
      '{ليس JSON',
    );
    expect(
      prefs.getString(SharedPreferencesWirdRepository.storageKey),
      '{ليس JSON',
      reason: 'الأصل باقٍ حتى يكتب حفظ جديد فوقه',
    );
  });

  test('مستودع الذاكرة يحفظ آخر حالة للاختبارات والمعاينة', () async {
    final InMemoryWirdRepository memory = InMemoryWirdRepository();
    const WirdState state = WirdState(
      khatma: KhatmaPlan(totalDays: 7),
    );
    await memory.save(state);
    expect((await memory.load()).khatma.totalDays, 7);
    expect(memory.current.khatma.totalDays, 7);
  });
}
