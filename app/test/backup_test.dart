/// اختبارات النسخ الاحتياطي والاستيراد: صيغة وبصمة وتحقق
/// صارم ورفض عبث، وخدمة تصدير واستيراد بمعاينة قبل أي
/// كتابة، وقناة الذاكرة العامة بمحاكاة، وشاشة بالتصميم
/// المعتمد. بلا حساب وبلا خادم في أي اختبار.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/backup/backup.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/user_repository.dart';
import 'package:hamish_almushaf/core/data/wird_models.dart';
import 'package:hamish_almushaf/core/data/wird_repository.dart';
import 'package:hamish_almushaf/core/notifications/notification_models.dart';
import 'package:hamish_almushaf/features/backup/backup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مستودع مستخدم في الذاكرة يحاكي واجهة قاعدة المستخدم.
final class FakeUserRepository implements UserRepository {
  FakeUserRepository({
    List<Bookmark> bookmarks = const <Bookmark>[],
    this.last,
    Map<String, ReadingProgress> reading = const <String, ReadingProgress>{},
  })  : _bookmarks = <int, Bookmark>{
          for (final Bookmark b in bookmarks) b.ayahId: b,
        },
        _reading = Map<String, ReadingProgress>.of(reading);

  final Map<int, Bookmark> _bookmarks;
  final Map<String, ReadingProgress> _reading;
  LastPosition? last;
  int writes = 0;

  @override
  Future<List<Bookmark>> bookmarks() async =>
      List<Bookmark>.unmodifiable(_bookmarks.values);

  @override
  Future<bool> isBookmarked(int ayahId) async => _bookmarks.containsKey(ayahId);

  @override
  Future<bool> toggleBookmark(int ayahId) async {
    writes++;
    if (_bookmarks.remove(ayahId) != null) {
      return false;
    }
    final DateTime now = DateTime.utc(2026, 12, 28);
    _bookmarks[ayahId] = Bookmark(
      ayahId: ayahId,
      note: null,
      createdAt: now,
      updatedAt: now,
    );
    return true;
  }

  @override
  Future<void> setBookmarkNote(int ayahId, String? note) async {
    writes++;
    final Bookmark? existing = _bookmarks[ayahId];
    if (existing == null) {
      throw StateError('لا علامة');
    }
    _bookmarks[ayahId] = Bookmark(
      ayahId: ayahId,
      note: note,
      createdAt: existing.createdAt,
      updatedAt: DateTime.utc(2026, 12, 28),
    );
  }

  @override
  Future<LastPosition?> lastPosition() async => last;

  @override
  Future<void> saveLastPosition({
    required int ayahId,
    int? page,
    DateTime? updatedAt,
  }) async {
    writes++;
    last = LastPosition(
      ayahId: ayahId,
      page: page,
      updatedAt: updatedAt ?? DateTime.utc(2026, 12, 28),
    );
  }

  @override
  Future<void> clearLastPosition() async {
    writes++;
    last = null;
  }

  @override
  Future<void> replaceBookmarks(List<Bookmark> bookmarks) async {
    writes++;
    _bookmarks
      ..clear()
      ..addEntries(
        bookmarks.map(
          (Bookmark b) => MapEntry<int, Bookmark>(b.ayahId, b),
        ),
      );
  }

  @override
  Future<void> recordReading({
    required String day,
    required int ayahId,
    required int ayahsRead,
  }) async {
    writes++;
    final ReadingProgress? existing = _reading[day];
    _reading[day] = ReadingProgress(
      day: day,
      ayahId: ayahId,
      ayahsRead: (existing?.ayahsRead ?? 0) + ayahsRead,
    );
  }

  @override
  Future<ReadingProgress?> readingProgressFor(String day) async =>
      _reading[day];

  @override
  Future<List<ReadingProgress>> allReadingProgress() async {
    final List<ReadingProgress> all = _reading.values.toList()
      ..sort((ReadingProgress a, ReadingProgress b) => a.day.compareTo(b.day));
    return List<ReadingProgress>.unmodifiable(all);
  }

  @override
  Future<void> setReadingProgress(ReadingProgress progress) async {
    writes++;
    _reading[progress.day] = progress;
  }

  @override
  Future<void> close() async {}
}

BackupData sampleData() {
  return BackupData(
    bookmarks: <Bookmark>[
      Bookmark(
        ayahId: 255,
        note: 'آية الكرسي',
        createdAt: DateTime.utc(2026, 12, 20, 10),
        updatedAt: DateTime.utc(2026, 12, 21, 10),
      ),
      Bookmark(
        ayahId: 6236,
        note: null,
        createdAt: DateTime.utc(2026, 12, 22),
        updatedAt: DateTime.utc(2026, 12, 22),
      ),
    ],
    lastPosition: LastPosition(
      ayahId: 300,
      page: 49,
      updatedAt: DateTime.utc(2026, 12, 28, 9),
    ),
    wird: const WirdState(
      daily: DailyWird(
        unit: WirdUnit.pages,
        goalAyahs: 30,
        goalPages: 4,
        positionAyahId: 500,
        positionPage: 80,
        completions: 2,
      ),
      days: <String, WirdDayRecord>{
        '2026-12-28': WirdDayRecord(wirdPages: 4, hifzReviews: 3),
      },
      khatma: KhatmaPlan(
        totalDays: 60,
        startDayKey: '2026-12-01',
        positionAyahId: 2000,
        completedKhatmas: 1,
      ),
      hifz: <HifzItem>[
        HifzItem(
          id: 'hifz-1',
          surahId: 2,
          fromAyah: 255,
          ayahCount: 3,
          mastery: HifzMastery.reviewing,
          reviewCount: 5,
          lastReviewedDayKey: '2026-12-27',
          createdDayKey: '2026-12-10',
        ),
      ],
    ),
    settings: const BackupSettings(
      prayerCity: 'الخرطوم|السودان',
      prayerMethod: 'egyptian',
      prayerAsrFactor: 2,
      notifications: NotificationSettings(
        prayerEnabled: true,
        prayerReminderMinutesBefore: 10,
        wirdTime: DayTime(21, 30),
      ),
    ),
  );
}

void expectBackupCode(Uint8List bytes, String code) {
  expect(
    () => BackupFormat.decode(bytes),
    throwsA(
      isA<BackupException>().having(
        (BackupException e) => e.code,
        'code',
        code,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('صيغة النسخة وبصمتها', () {
    test('ترميز وفك بلا فقد للعلامات والموضع والورد والإعدادات', () {
      final BackupData data = sampleData();
      final Uint8List bytes = BackupFormat.encode(
        data,
        exportedAt: DateTime.utc(2026, 12, 28, 16, 25, 32),
      );
      final BackupPreview preview = BackupFormat.decode(bytes);
      expect(preview.formatVersion, BackupFormat.currentVersion);
      expect(preview.exportedAt, DateTime.utc(2026, 12, 28, 16, 25, 32));
      expect(preview.checksumHex, BackupFormat.checksumHexOf(data));
      expect(preview.data.bookmarks, data.bookmarks);
      expect(preview.data.lastPosition, data.lastPosition);
      expect(preview.data.readingProgress, isNull, reason: 'غير مشمول');
      expect(preview.data.wird.daily.unit, WirdUnit.pages);
      expect(preview.data.wird.daily.positionPage, 80);
      expect(preview.data.wird.khatma.positionAyahId, 2000);
      expect(preview.data.wird.hifz.single.mastery, HifzMastery.reviewing);
      expect(
        preview.data.wird.days['2026-12-28']?.hifzReviews,
        3,
      );
      expect(preview.data.settings, data.settings);
      expect(preview.summary.bookmarkCount, 2);
      expect(preview.summary.bookmarkNotesCount, 1);
      expect(preview.summary.hasSettings, isTrue);
    });

    test('عبث بالمحتوى بعد التصدير ترفضه البصمة', () {
      final Uint8List bytes = BackupFormat.encode(
        sampleData(),
        exportedAt: DateTime.utc(2026, 12, 28),
      );
      final String text = utf8.decode(bytes).replaceFirst('255', '256');
      expectBackupCode(
        Uint8List.fromList(utf8.encode(text)),
        'checksum_mismatch',
      );
    });

    test('ملف ليس نسخة وإصدار أحدث وفارغ ومشوّه كلها مرفوضة', () {
      expectBackupCode(Uint8List(0), 'empty_file');
      expectBackupCode(
        Uint8List.fromList(utf8.encode('ليس JSON')),
        'invalid_json',
      );
      expectBackupCode(
        Uint8List.fromList(utf8.encode('{"format":"other"}')),
        'wrong_format',
      );
      final Uint8List bytes = BackupFormat.encode(
        sampleData(),
        exportedAt: DateTime.utc(2026, 12, 28),
      );
      final Map<String, Object?> envelope =
          (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>();
      envelope['version'] = BackupFormat.currentVersion + 1;
      expectBackupCode(
        Uint8List.fromList(utf8.encode(jsonEncode(envelope))),
        'version_too_new',
      );
      envelope['version'] = BackupFormat.currentVersion;
      envelope['extra'] = true;
      expectBackupCode(
        Uint8List.fromList(utf8.encode(jsonEncode(envelope))),
        'unknown_field',
      );
    });

    test('قيم خارج النطاق ترفض ولو صحت بصمتها', () {
      Uint8List encode(BackupData data) => BackupFormat.encode(
            data,
            exportedAt: DateTime.utc(2026, 12, 28),
          );
      final BackupData base = sampleData();
      BackupData withBookmarks(List<Bookmark> bookmarks) => BackupData(
            bookmarks: bookmarks,
            lastPosition: base.lastPosition,
            wird: base.wird,
            settings: base.settings,
          );
      final DateTime stamp = DateTime.utc(2026);
      expectBackupCode(
        encode(
          withBookmarks(<Bookmark>[
            Bookmark(
              ayahId: 7000,
              note: null,
              createdAt: stamp,
              updatedAt: stamp,
            ),
          ]),
        ),
        'value_out_of_range',
      );
      expectBackupCode(
        encode(
          withBookmarks(<Bookmark>[
            Bookmark(
              ayahId: 10,
              note: null,
              createdAt: stamp,
              updatedAt: stamp,
            ),
            Bookmark(
              ayahId: 10,
              note: 'مكررة',
              createdAt: stamp,
              updatedAt: stamp,
            ),
          ]),
        ),
        'duplicate_bookmark',
      );
      expectBackupCode(
        encode(
          withBookmarks(<Bookmark>[
            Bookmark(
              ayahId: 10,
              note: 'ح' * 2001,
              createdAt: stamp,
              updatedAt: stamp,
            ),
          ]),
        ),
        'invalid_bookmark_note',
      );
      expectBackupCode(
        encode(
          BackupData(
            bookmarks: base.bookmarks,
            lastPosition: base.lastPosition,
            wird: const WirdState(daily: DailyWird(goalAyahs: 0)),
            settings: base.settings,
          ),
        ),
        'value_out_of_range',
      );
      expectBackupCode(
        encode(
          BackupData(
            bookmarks: base.bookmarks,
            lastPosition: base.lastPosition,
            wird: base.wird,
            settings: const BackupSettings(prayerMethod: 'طريقة مخترعة'),
          ),
        ),
        'invalid_prayer_method',
      );
      expectBackupCode(
        encode(
          BackupData(
            bookmarks: base.bookmarks,
            lastPosition: base.lastPosition,
            wird: const WirdState(
              hifz: <HifzItem>[
                HifzItem(
                  id: 'x',
                  surahId: 2,
                  fromAyah: 286,
                  ayahCount: 5,
                  createdDayKey: '2026-12-01',
                ),
              ],
            ),
            settings: base.settings,
          ),
        ),
        'hifz_range_too_long',
      );
    });
  });

  group('خدمة التصدير والاستيراد', () {
    test('تصدير للذاكرة العامة ثم استيراد لهاتف فارغ', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'hamish_prayer_city': 'الخرطوم|السودان',
        'hamish_prayer_method': 'egyptian',
        'hamish_prayer_asr_factor': 2,
        BackupService.notificationsSettingsKey: jsonEncode(
          const NotificationSettings(prayerEnabled: true).toJson(),
        ),
      });
      final BackupData sample = sampleData();
      final InMemoryBackupFileStore store = InMemoryBackupFileStore();
      final BackupService source = BackupService(
        userRepository: FakeUserRepository(
          bookmarks: sample.bookmarks,
          last: sample.lastPosition,
        ),
        wirdRepository: InMemoryWirdRepository(sample.wird),
        fileStore: store,
        clock: () => DateTime(2026, 12, 28, 16, 25, 32),
      );
      final BackupExportResult exported = await source.exportToPublicStorage();
      expect(
        exported.file.displayName,
        'hamish-backup-20261228-162532.json',
      );
      expect(exported.summary.bookmarkCount, 2);
      expect((await source.listBackups()).single.id, exported.file.id);

      // هاتف جديد فارغ وإعدادات فارغة.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FakeUserRepository targetUser = FakeUserRepository();
      final InMemoryWirdRepository targetWird = InMemoryWirdRepository();
      final BackupService target = BackupService(
        userRepository: targetUser,
        wirdRepository: targetWird,
        fileStore: store,
      );
      final BackupPreview preview =
          await target.previewStored(exported.file.id);
      expect(targetUser.writes, 0, reason: 'المعاينة لا تكتب');
      expect(targetWird.current.hifz, isEmpty, reason: 'المعاينة لا تكتب');

      final BackupImportResult result = await target.applyImport(preview);
      expect(result.bookmarksAdded, 2);
      expect(result.bookmarksRemoved, 0);
      expect(result.lastPositionApplied, isTrue);
      expect(result.settingsApplied, isTrue);
      final List<Bookmark> restored = await targetUser.bookmarks();
      expect(restored.map((Bookmark b) => b.ayahId),
          containsAll(<int>[255, 6236]));
      expect(
        restored.firstWhere((Bookmark b) => b.ayahId == 255).note,
        'آية الكرسي',
      );
      expect((await targetUser.lastPosition())?.ayahId, 300);
      expect(targetWird.current.khatma.positionAyahId, 2000);
      expect(targetWird.current.hifz.single.id, 'hifz-1');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('hamish_prayer_city'), 'الخرطوم|السودان');
      expect(prefs.getInt('hamish_prayer_asr_factor'), 2);
      expect(
        prefs.getString(BackupService.notificationsSettingsKey),
        contains('"prayerEnabled":true'),
      );
    });

    test('الاستيراد يستبدل: زائد يحذف وملاحظة تحدث', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final DateTime stamp = DateTime.utc(2026, 12, 1);
      final FakeUserRepository user = FakeUserRepository(
        bookmarks: <Bookmark>[
          Bookmark(
            ayahId: 255,
            note: 'قديمة',
            createdAt: stamp,
            updatedAt: stamp,
          ),
          Bookmark(
            ayahId: 999,
            note: null,
            createdAt: stamp,
            updatedAt: stamp,
          ),
        ],
        last: LastPosition(ayahId: 100, page: 20, updatedAt: stamp),
      );
      final BackupService service = BackupService(
        userRepository: user,
        wirdRepository: InMemoryWirdRepository(),
        fileStore: InMemoryBackupFileStore(),
      );
      final BackupData data = sampleData();
      final BackupPreview preview = service.previewBytes(
        BackupFormat.encode(data, exportedAt: DateTime.utc(2026, 12, 28)),
      );
      final BackupImportResult result = await service.applyImport(preview);
      expect(result.bookmarksAdded, 1, reason: '6236 جديدة');
      expect(result.bookmarksRemoved, 1, reason: '999 ليست في النسخة');
      expect(result.bookmarkNotesUpdated, 1);
      final List<Bookmark> after = await user.bookmarks();
      expect(after.map((Bookmark b) => b.ayahId).toSet(), <int>{255, 6236});
      expect(
        after.firstWhere((Bookmark b) => b.ayahId == 255).note,
        'آية الكرسي',
      );
    });

    test('نسخة بلا آخر موضع تبقي موضع الهاتف وتقول ذلك', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FakeUserRepository user = FakeUserRepository(
        last: LastPosition(
          ayahId: 100,
          page: 20,
          updatedAt: DateTime.utc(2026, 12, 1),
        ),
      );
      final BackupService service = BackupService(
        userRepository: user,
        wirdRepository: InMemoryWirdRepository(),
        fileStore: InMemoryBackupFileStore(),
      );
      final BackupData sample = sampleData();
      final BackupPreview preview = service.previewBytes(
        BackupFormat.encode(
          BackupData(
            bookmarks: sample.bookmarks,
            lastPosition: null,
            wird: sample.wird,
            settings: const BackupSettings(),
          ),
          exportedAt: DateTime.utc(2026, 12, 28),
        ),
      );
      final BackupImportResult result = await service.applyImport(preview);
      expect(result.lastPositionApplied, isFalse);
      expect(result.lastPositionKeptBecauseBackupEmpty, isTrue);
      expect((await user.lastPosition())?.ayahId, 100);
      expect(result.settingsApplied, isFalse);
    });

    test('تقدم قراءة مشمول: الجديد يكتب والموجود يترك', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FakeUserRepository user = FakeUserRepository(
        reading: const <String, ReadingProgress>{
          '2026-12-27':
              ReadingProgress(day: '2026-12-27', ayahId: 50, ayahsRead: 10),
        },
      );
      final BackupService service = BackupService(
        userRepository: user,
        wirdRepository: InMemoryWirdRepository(),
        fileStore: InMemoryBackupFileStore(),
      );
      final BackupData sample = sampleData();
      final BackupPreview preview = service.previewBytes(
        BackupFormat.encode(
          BackupData(
            bookmarks: sample.bookmarks,
            lastPosition: sample.lastPosition,
            wird: sample.wird,
            settings: sample.settings,
            readingProgress: const <ReadingProgress>[
              ReadingProgress(
                day: '2026-12-27',
                ayahId: 60,
                ayahsRead: 99,
              ),
              ReadingProgress(
                day: '2026-12-28',
                ayahId: 120,
                ayahsRead: 40,
              ),
            ],
          ),
          exportedAt: DateTime.utc(2026, 12, 28),
        ),
      );
      expect(preview.summary.readingProgressDays, 2);
      final BackupImportResult result = await service.applyImport(preview);
      expect(result.readingDaysApplied, 1);
      expect(result.readingDaysSkippedExisting, 1);
      expect((await user.readingProgressFor('2026-12-27'))?.ayahsRead, 10);
      expect((await user.readingProgressFor('2026-12-28'))?.ayahsRead, 40);
    });

    test('معاينة ملف معبوث ترفض ولا تكتب حرفاً', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final FakeUserRepository user = FakeUserRepository();
      final InMemoryWirdRepository wird = InMemoryWirdRepository();
      final BackupService service = BackupService(
        userRepository: user,
        wirdRepository: wird,
        fileStore: InMemoryBackupFileStore(),
      );
      final Uint8List bytes = BackupFormat.encode(
        sampleData(),
        exportedAt: DateTime.utc(2026, 12, 28),
      );
      final String tampered =
          utf8.decode(bytes).replaceFirst('الخرطوم', 'أم درمان');
      expect(
        () => service.previewBytes(Uint8List.fromList(utf8.encode(tampered))),
        throwsA(isA<BackupException>()),
      );
      expect(user.writes, 0);
      expect(wird.current.hifz, isEmpty);
    });
  });

  group('قناة الذاكرة العامة', () {
    const MethodChannel channel =
        MethodChannel(MethodChannelBackupFileStore.channelName);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('كتابة وقائمة وقراءة واختيار بعقد القناة', () async {
      final List<MethodCall> calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
        calls.add(call);
        return switch (call.method) {
          'writeBackup' => <String, Object?>{
              'id': 'content://backup/1',
              'displayName': 'hamish-backup-x.json',
              'sizeBytes': 123,
              'modifiedAtMs': 456,
            },
          'listBackups' => <Object?>[
              <String, Object?>{
                'id': 'content://backup/1',
                'displayName': 'hamish-backup-x.json',
                'sizeBytes': 123,
                'modifiedAtMs': 456,
              },
            ],
          'readBackup' => Uint8List.fromList(<int>[1, 2, 3]),
          'pickBackup' => <String, Object?>{
              'displayName': 'chosen.json',
              'bytes': Uint8List.fromList(<int>[4, 5]),
            },
          _ => null,
        };
      });
      final MethodChannelBackupFileStore store = MethodChannelBackupFileStore();
      final BackupStoredFile written = await store.writeBackup(
        fileName: 'hamish-backup-x.json',
        bytes: Uint8List.fromList(<int>[1]),
      );
      expect(written.id, 'content://backup/1');
      expect((await store.listBackups()).single.sizeBytes, 123);
      expect(await store.readBackup(written.id), <int>[1, 2, 3]);
      final BackupPickedFile? picked = await store.pickBackup();
      expect(picked?.displayName, 'chosen.json');
      expect(
        calls.map((MethodCall c) => c.method),
        <String>['writeBackup', 'listBackups', 'readBackup', 'pickBackup'],
      );
    });

    test('بلا تنفيذ أصلي بعد: خطأ صادق لا نجاح مدّعى', () async {
      final MethodChannelBackupFileStore store = MethodChannelBackupFileStore();
      await expectLater(
        store.listBackups(),
        throwsA(
          isA<BackupPlatformException>().having(
            (BackupPlatformException e) => e.code,
            'code',
            'not_implemented',
          ),
        ),
      );
    });
  });

  group('شاشة النسخ الاحتياطي', () {
    Future<BackupService> pumpScreen(
      WidgetTester tester, {
      required FakeUserRepository user,
      required InMemoryWirdRepository wird,
      required InMemoryBackupFileStore store,
      Size size = const Size(400, 900),
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final BackupService service = BackupService(
        userRepository: user,
        wirdRepository: wird,
        fileStore: store,
        clock: () => DateTime(2026, 12, 28, 16, 25, 32),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: BackupScreen(onBack: () {}, service: service),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('تصدير ثم معاينة وتأكيد استيراد من القائمة',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final BackupData sample = sampleData();
      final FakeUserRepository user = FakeUserRepository(
        bookmarks: sample.bookmarks,
        last: sample.lastPosition,
      );
      final InMemoryBackupFileStore store = InMemoryBackupFileStore();
      await pumpScreen(
        tester,
        user: user,
        wird: InMemoryWirdRepository(sample.wird),
        store: store,
      );
      expect(find.text('النسخ الاحتياطي'), findsOneWidget);
      expect(find.text('لا نسخ محفوظة في ذاكرة الهاتف العامة بعد.'),
          findsOneWidget);

      await tester.tap(find.text('احفظ نسخة احتياطية الآن'));
      await tester.pumpAndSettle();
      expect(find.textContaining('حفظت نسختك'), findsOneWidget);
      expect(
        find.text('hamish-backup-20261228-162532.json'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.text('hamish-backup-20261228-162532.json'),
      );
      await tester.tap(find.text('hamish-backup-20261228-162532.json'));
      await tester.pumpAndSettle();
      expect(find.textContaining('معاينة النسخة'), findsOneWidget);
      expect(find.textContaining('لم يكتب شيء بعد'), findsOneWidget);
      expect(find.text('تأكيد الاستيراد والاستبدال'), findsOneWidget);

      await tester.ensureVisible(find.text('إلغاء'));
      await tester.tap(find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(find.textContaining('معاينة النسخة'), findsNothing);
    });

    testWidgets('شاشة ضيقة 320 بلا فيض', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await pumpScreen(
        tester,
        user: FakeUserRepository(),
        wird: InMemoryWirdRepository(),
        store: InMemoryBackupFileStore(),
        size: const Size(320, 800),
      );
      expect(find.text('احفظ نسخة احتياطية الآن'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
