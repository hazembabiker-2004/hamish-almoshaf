import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_fixture.dart';

void main() {
  final DatabaseFactory factory = initFfiFactory();
  late Directory supportDir;
  late DateTime now;
  late SqliteUserRepository repository;

  SqliteUserRepository makeRepository({
    int schemaVersion = 1,
    Map<int, UserDbMigration> migrations = const <int, UserDbMigration>{},
  }) {
    return SqliteUserRepository(
      supportDirectoryProvider: () async => supportDir,
      databaseFactory: factory,
      clock: () => now,
      schemaVersion: schemaVersion,
      migrations: migrations,
    );
  }

  setUp(() {
    supportDir = Directory.systemTemp.createTempSync('hamish_user_test_');
    now = DateTime.utc(2026, 12, 28, 12);
    repository = makeRepository();
  });

  tearDown(() async {
    await repository.close();
    supportDir.deleteSync(recursive: true);
  });

  test('علامة تبديل وملاحظة وترتيب الأحدث', () async {
    expect(await repository.bookmarks(), isEmpty);
    expect(await repository.toggleBookmark(5), isTrue);
    now = now.add(const Duration(minutes: 1));
    expect(await repository.toggleBookmark(8), isTrue);
    expect(await repository.isBookmarked(5), isTrue);

    now = now.add(const Duration(minutes: 1));
    await repository.setBookmarkNote(5, 'موضع تأمل');
    final List<Bookmark> bookmarks = await repository.bookmarks();
    expect(bookmarks.map((Bookmark b) => b.ayahId), <int>[5, 8]);
    expect(bookmarks.first.note, 'موضع تأمل');

    await repository.setBookmarkNote(5, null);
    expect((await repository.bookmarks()).last.note, isNull);

    expect(await repository.toggleBookmark(5), isFalse);
    expect(await repository.isBookmarked(5), isFalse);
    expect(await repository.bookmarks(), hasLength(1));
  });

  test('ملاحظة بلا علامة وحدود التحقق', () async {
    await expectLater(
      repository.setBookmarkNote(5, 'بلا علامة'),
      throwsA(isA<UserDbException>()),
    );
    await repository.toggleBookmark(5);
    await expectLater(
      repository.setBookmarkNote(5, 'ح' * 2001),
      throwsArgumentError,
    );
    await expectLater(repository.toggleBookmark(0), throwsRangeError);
    await expectLater(repository.toggleBookmark(6237), throwsRangeError);
  });

  test('آخر موضع يحفظ ويستبدل', () async {
    expect(await repository.lastPosition(), isNull);
    await repository.saveLastPosition(ayahId: 5, page: 1);
    LastPosition? position = await repository.lastPosition();
    expect(position?.ayahId, 5);
    expect(position?.page, 1);

    now = now.add(const Duration(hours: 1));
    await repository.saveLastPosition(ayahId: 262);
    position = await repository.lastPosition();
    expect(position?.ayahId, 262);
    expect(position?.page, isNull);

    await expectLater(
      repository.saveLastPosition(ayahId: 5, page: 605),
      throwsRangeError,
    );
  });

  test('تقدم يوم تراكمي وتحقق التاريخ', () async {
    expect(await repository.readingProgressFor('2026-12-28'), isNull);
    await repository.recordReading(
      day: '2026-12-28',
      ayahId: 7,
      ayahsRead: 7,
    );
    await repository.recordReading(
      day: '2026-12-28',
      ayahId: 20,
      ayahsRead: 13,
    );
    final ReadingProgress? progress =
        await repository.readingProgressFor('2026-12-28');
    expect(progress?.ayahId, 20);
    expect(progress?.ayahsRead, 20);

    await expectLater(
      repository.recordReading(day: '28-12-2026', ayahId: 1, ayahsRead: 1),
      throwsArgumentError,
    );
    await expectLater(
      repository.recordReading(day: '2026-02-30', ayahId: 1, ayahsRead: 1),
      throwsArgumentError,
    );
    await expectLater(
      repository.recordReading(day: '2026-12-28', ayahId: 1, ayahsRead: -1),
      throwsArgumentError,
    );
  });

  test('البيانات تبقى بعد إغلاق وإعادة فتح', () async {
    await repository.toggleBookmark(5);
    await repository.saveLastPosition(ayahId: 5, page: 1);
    await repository.close();

    repository = makeRepository();
    expect(await repository.isBookmarked(5), isTrue);
    expect((await repository.lastPosition())?.ayahId, 5);
  });

  test('إعادة استخراج البذرة لا تمس قاعدة المستخدم', () async {
    await repository.toggleBookmark(5);
    await repository.saveLastPosition(ayahId: 5, page: 1);
    await repository.close();

    final FixtureSeed seed = await buildFixtureSeed(supportDir, factory);
    final SeedInstaller installer = fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
    );
    final File installed = await installer.ensureInstalled();
    installed.writeAsBytesSync(<int>[0]);
    await fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
    ).ensureInstalled();

    repository = makeRepository();
    expect(await repository.isBookmarked(5), isTrue);
    expect((await repository.lastPosition())?.ayahId, 5);
  });

  test('هجرة إصدار تجريبية مع نسخة احتياطية وحفظ البيانات', () async {
    await repository.toggleBookmark(5);
    await repository.close();

    repository = makeRepository(
      schemaVersion: 2,
      migrations: <int, UserDbMigration>{
        1: (Database db) =>
            db.execute('CREATE TABLE extra (id INTEGER PRIMARY KEY)'),
      },
    );
    expect(await repository.isBookmarked(5), isTrue);
    expect(
      File('${supportDir.path}/user.db.bak-v1').existsSync(),
      isTrue,
    );
    await repository.close();

    // فتح بإصدار أقدم من المخزن خطأ مكتوب النوع والبيانات محفوظة.
    repository = makeRepository();
    await expectLater(
      repository.bookmarks(),
      throwsA(isA<UserDbException>()),
    );
    expect(File('${supportDir.path}/user.db').existsSync(), isTrue);
  });
}
