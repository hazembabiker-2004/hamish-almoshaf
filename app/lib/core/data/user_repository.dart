import 'dart:io';

import 'package:hamish_almushaf/core/data/data_exceptions.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_seed_manifest.dart';
import 'package:hamish_almushaf/core/data/seed_installer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// خطوة هجرة واحدة لقاعدة المستخدم من إصدار إلى الذي يليه.
typedef UserDbMigration = Future<void> Function(Database db);

/// واجهة قاعدة المستخدم المنفصلة — TANZIL_SLICE.md §9.6.
abstract interface class UserRepository {
  /// العلامات مرتبة بالأحدث تعديلاً.
  Future<List<Bookmark>> bookmarks();

  /// هل الآية معلّمة الآن.
  Future<bool> isBookmarked(int ayahId);

  /// تبديل علامة آية في معاملة واحدة. يعيد هل صارت معلّمة.
  Future<bool> toggleBookmark(int ayahId);

  /// وضع ملاحظة علامة موجودة أو مسحها بتمرير فارغ.
  Future<void> setBookmarkNote(int ayahId, String? note);

  /// آخر موضع قراءة محفوظ، أو فارغ إن لم يحفظ بعد.
  Future<LastPosition?> lastPosition();

  /// حفظ آخر موضع. الواجهة تؤجل النداء وتكرره عند إيقاف دورة
  /// الحياة، والمستودع يكتب فوراً عند كل نداء. [updatedAt]
  /// اختياري لاستعادة النسخ الاحتياطي بطابعه الأصلي؛ بلا تمرير
  /// يختم بوقت الكتابة.
  Future<void> saveLastPosition({
    required int ayahId,
    int? page,
    DateTime? updatedAt,
  });

  /// مسح آخر موضع قراءة، لاستعادة نسخة لا موضع فيها.
  Future<void> clearLastPosition();

  /// استبدال العلامات كلها دفعة واحدة داخل معاملة، بطوابعها
  /// الأصلية، لاستعادة النسخ الاحتياطي.
  Future<void> replaceBookmarks(List<Bookmark> bookmarks);

  /// تسجيل قراءة يوم: آخر آية ذلك اليوم وعدد آيات يضاف تراكمياً.
  Future<void> recordReading({
    required String day,
    required int ayahId,
    required int ayahsRead,
  });

  /// تقدم يوم واحد بصيغة YYYY-MM-DD، أو فارغ إن لم يسجل.
  Future<ReadingProgress?> readingProgressFor(String day);

  /// تقدم القراءة كله مرتباً باليوم تصاعدياً، لتصدير النسخ.
  Future<List<ReadingProgress>> allReadingProgress();

  /// وضع تقدم يوم بقيمة مطلقة تستبدل الموجود، لاستعادة النسخ؛
  /// بخلاف [recordReading] الذي يجمع تراكمياً.
  Future<void> setReadingProgress(ReadingProgress progress);

  /// إغلاق القاعدة. نداء لاحق يعيد الفتح.
  Future<void> close();
}

/// تنفيذ `user.db` المنفصلة فيزيائياً عن قاعدة البذرة.
///
/// تنشأ فارغة على الجهاز في مجلد دعم التطبيق، لا تشحن ولا تمسها
/// تحديثات البذرة أبداً. لا مفتاح أجنبي عبر قاعدتين: سلامة معرف
/// الآية بقيد النطاق في المخطط وتحقق المستودع قبل الكتابة.
/// الهجرات خطوة خطوة بـ`user_version` داخل معاملة الفتح، مع نسخة
/// احتياطية `user.db.bak-v<old>` قبلها، ولا حذف عند فشل هجرة.
final class SqliteUserRepository implements UserRepository {
  SqliteUserRepository({
    required SupportDirectoryProvider supportDirectoryProvider,
    DatabaseFactory? databaseFactory,
    DateTime Function()? clock,
    this.schemaVersion = 1,
    this.migrations = const <int, UserDbMigration>{},
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _databaseFactoryOverride = databaseFactory,
        _clock = clock ?? DateTime.now;

  /// مستودع التطبيق الحقيقي في مجلد دعم التطبيق.
  factory SqliteUserRepository.app({DatabaseFactory? databaseFactory}) {
    return SqliteUserRepository(
      supportDirectoryProvider: getApplicationSupportDirectory,
      databaseFactory: databaseFactory,
    );
  }

  /// إصدار مخطط قاعدة المستخدم الحالي.
  final int schemaVersion;

  /// خطوات الهجرة بمفتاح إصدار البدء، للإصدارات المستقبلية.
  final Map<int, UserDbMigration> migrations;

  final SupportDirectoryProvider _supportDirectoryProvider;
  final DatabaseFactory? _databaseFactoryOverride;

  /// يحل مصنع قاعدة المنصة عند أول استعمال فعلي لا عند الإنشاء،
  /// فلا ينهار بناء الواجهة في بيئة بلا مصنع مهيأ.
  DatabaseFactory get _databaseFactory =>
      _databaseFactoryOverride ?? _platformDatabaseFactory();
  final DateTime Function() _clock;

  Future<Database>? _databaseFuture;
  String? _databasePath;

  Future<Database> _database() {
    final Future<Database>? existing = _databaseFuture;
    if (existing != null) {
      return existing;
    }
    final Future<Database> future = _open();
    _databaseFuture = future;
    return future.catchError((Object error, StackTrace stackTrace) {
      if (identical(_databaseFuture, future)) {
        _databaseFuture = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<Database> _open() async {
    final Directory support = await _supportDirectoryProvider();
    support.createSync(recursive: true);
    final String path = '${support.path}/user.db';
    _databasePath = path;
    try {
      return await _databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: schemaVersion,
          singleInstance: false,
          onConfigure: (Database db) async {
            await db.execute('PRAGMA foreign_keys = ON');
            await db.rawQuery('PRAGMA journal_mode = WAL');
          },
          onCreate: (Database db, int version) async {
            await _createSchema(db);
          },
          onUpgrade: _upgrade,
          onDowngrade: (Database db, int oldVersion, int newVersion) {
            throw UserDbException(
              'قاعدة المستخدم بإصدار $oldVersion أحدث من المدعوم '
              '$newVersion، وبياناتها محفوظة كما هي',
            );
          },
        ),
      );
    } on HamishDataException {
      rethrow;
    } on Object catch (error) {
      throw UserDbException('تعذر فتح قاعدة المستخدم', cause: error);
    }
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
CREATE TABLE bookmarks (
  ayah_id INTEGER PRIMARY KEY CHECK (ayah_id BETWEEN 1 AND 6236),
  note TEXT CHECK (note IS NULL OR length(note) <= 2000),
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL)''');
    await db.execute('''
CREATE TABLE last_position (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  ayah_id INTEGER NOT NULL CHECK (ayah_id BETWEEN 1 AND 6236),
  page INTEGER CHECK (page IS NULL OR page BETWEEN 1 AND 604),
  updated_at INTEGER NOT NULL)''');
    await db.execute('''
CREATE TABLE reading_progress (
  day TEXT PRIMARY KEY,
  ayah_id INTEGER NOT NULL CHECK (ayah_id BETWEEN 1 AND 6236),
  ayahs_read INTEGER NOT NULL DEFAULT 0 CHECK (ayahs_read >= 0))''');
  }

  Future<void> _upgrade(Database db, int oldVersion, int newVersion) async {
    final String? path = _databasePath;
    if (path != null && File(path).existsSync()) {
      // نسخة احتياطية قبل أي هجرة، تبقى حتى لو فشلت الهجرة.
      File(path).copySync('$path.bak-v$oldVersion');
    }
    for (int version = oldVersion; version < newVersion; version++) {
      final UserDbMigration? step = migrations[version];
      if (step == null) {
        throw UserDbException(
          'لا خطوة هجرة لقاعدة المستخدم من الإصدار $version، '
          'وبياناتها محفوظة كما هي',
        );
      }
      await step(db);
    }
  }

  int _nowMs() => _clock().toUtc().millisecondsSinceEpoch;

  void _checkAyahId(int ayahId) {
    RangeError.checkValueInInterval(
        ayahId, 1, QuranSeedManifest.ayahCount, 'ayahId');
  }

  void _checkDay(String day) {
    final RegExpMatch? match =
        RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(day);
    if (match == null) {
      throw ArgumentError.value(day, 'day', 'الصيغة المطلوبة YYYY-MM-DD');
    }
    final int year = int.parse(match.group(1)!);
    final int month = int.parse(match.group(2)!);
    final int dayOfMonth = int.parse(match.group(3)!);
    final DateTime parsed = DateTime.utc(year, month, dayOfMonth);
    if (parsed.year != year ||
        parsed.month != month ||
        parsed.day != dayOfMonth) {
      throw ArgumentError.value(day, 'day', 'تاريخ غير موجود');
    }
  }

  Future<T> _guard<T>(Future<T> Function(Database db) action) async {
    final Database db = await _database();
    try {
      return await action(db);
    } on HamishDataException {
      rethrow;
    } on DatabaseException catch (error) {
      throw UserDbException('فشلت عملية قاعدة المستخدم', cause: error);
    }
  }

  @override
  Future<List<Bookmark>> bookmarks() {
    return _guard((Database db) async {
      final List<Map<String, Object?>> rows = await db.query(
        'bookmarks',
        orderBy: 'updated_at DESC, created_at DESC, ayah_id DESC',
      );
      return List<Bookmark>.unmodifiable(rows.map(Bookmark.fromRow));
    });
  }

  @override
  Future<bool> isBookmarked(int ayahId) async {
    _checkAyahId(ayahId);
    return _guard((Database db) async {
      final List<Map<String, Object?>> rows = await db.query(
        'bookmarks',
        columns: <String>['ayah_id'],
        where: 'ayah_id = ?',
        whereArgs: <Object?>[ayahId],
      );
      return rows.isNotEmpty;
    });
  }

  @override
  Future<bool> toggleBookmark(int ayahId) async {
    _checkAyahId(ayahId);
    return _guard((Database db) {
      return db.transaction((Transaction txn) async {
        final List<Map<String, Object?>> rows = await txn.query(
          'bookmarks',
          columns: <String>['ayah_id'],
          where: 'ayah_id = ?',
          whereArgs: <Object?>[ayahId],
        );
        if (rows.isNotEmpty) {
          await txn.delete(
            'bookmarks',
            where: 'ayah_id = ?',
            whereArgs: <Object?>[ayahId],
          );
          return false;
        }
        final int now = _nowMs();
        await txn.insert('bookmarks', <String, Object?>{
          'ayah_id': ayahId,
          'note': null,
          'created_at': now,
          'updated_at': now,
        });
        return true;
      });
    });
  }

  @override
  Future<void> setBookmarkNote(int ayahId, String? note) async {
    _checkAyahId(ayahId);
    if (note != null && note.length > 2000) {
      throw ArgumentError.value(
          note.length, 'note', 'ملاحظة العلامة حتى 2000 حرف');
    }
    final int updated = await _guard((Database db) {
      return db.update(
        'bookmarks',
        <String, Object?>{'note': note, 'updated_at': _nowMs()},
        where: 'ayah_id = ?',
        whereArgs: <Object?>[ayahId],
      );
    });
    if (updated == 0) {
      throw const UserDbException('لا علامة على هذه الآية لوضع ملاحظة عليها');
    }
  }

  @override
  Future<LastPosition?> lastPosition() {
    return _guard((Database db) async {
      final List<Map<String, Object?>> rows =
          await db.query('last_position', where: 'id = 1');
      return rows.isEmpty ? null : LastPosition.fromRow(rows.single);
    });
  }

  @override
  Future<void> saveLastPosition({
    required int ayahId,
    int? page,
    DateTime? updatedAt,
  }) async {
    _checkAyahId(ayahId);
    if (page != null) {
      RangeError.checkValueInInterval(page, 1, 604, 'page');
    }
    await _guard((Database db) {
      return db.insert(
        'last_position',
        <String, Object?>{
          'id': 1,
          'ayah_id': ayahId,
          'page': page,
          'updated_at': updatedAt?.toUtc().millisecondsSinceEpoch ?? _nowMs(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> clearLastPosition() async {
    await _guard((Database db) {
      return db.delete('last_position', where: 'id = 1');
    });
  }

  @override
  Future<void> replaceBookmarks(List<Bookmark> bookmarks) async {
    final Set<int> seen = <int>{};
    for (final Bookmark bookmark in bookmarks) {
      _checkAyahId(bookmark.ayahId);
      if (!seen.add(bookmark.ayahId)) {
        throw ArgumentError.value(
          bookmark.ayahId,
          'bookmarks',
          'علامة مكررة على الآية نفسها',
        );
      }
      final String? note = bookmark.note;
      if (note != null && note.length > 2000) {
        throw ArgumentError.value(
          note.length,
          'bookmarks',
          'ملاحظة العلامة حتى 2000 حرف',
        );
      }
    }
    await _guard((Database db) {
      return db.transaction((Transaction txn) async {
        await txn.delete('bookmarks');
        for (final Bookmark bookmark in bookmarks) {
          await txn.insert('bookmarks', <String, Object?>{
            'ayah_id': bookmark.ayahId,
            'note': bookmark.note,
            'created_at': bookmark.createdAt.toUtc().millisecondsSinceEpoch,
            'updated_at': bookmark.updatedAt.toUtc().millisecondsSinceEpoch,
          });
        }
      });
    });
  }

  @override
  Future<void> recordReading({
    required String day,
    required int ayahId,
    required int ayahsRead,
  }) async {
    _checkDay(day);
    _checkAyahId(ayahId);
    if (ayahsRead < 0) {
      throw ArgumentError.value(ayahsRead, 'ayahsRead', 'لا يكون سالباً');
    }
    await _guard((Database db) {
      return db.rawInsert(
        'INSERT INTO reading_progress (day, ayah_id, ayahs_read) '
        'VALUES (?, ?, ?) '
        'ON CONFLICT(day) DO UPDATE SET ayah_id = excluded.ayah_id, '
        'ayahs_read = ayahs_read + excluded.ayahs_read',
        <Object?>[day, ayahId, ayahsRead],
      );
    });
  }

  @override
  Future<ReadingProgress?> readingProgressFor(String day) async {
    _checkDay(day);
    return _guard((Database db) async {
      final List<Map<String, Object?>> rows = await db.query(
        'reading_progress',
        where: 'day = ?',
        whereArgs: <Object?>[day],
      );
      return rows.isEmpty ? null : ReadingProgress.fromRow(rows.single);
    });
  }

  @override
  Future<List<ReadingProgress>> allReadingProgress() {
    return _guard((Database db) async {
      final List<Map<String, Object?>> rows = await db.query(
        'reading_progress',
        orderBy: 'day ASC',
      );
      return List<ReadingProgress>.unmodifiable(
        rows.map(ReadingProgress.fromRow),
      );
    });
  }

  @override
  Future<void> setReadingProgress(ReadingProgress progress) async {
    _checkDay(progress.day);
    _checkAyahId(progress.ayahId);
    if (progress.ayahsRead < 0) {
      throw ArgumentError.value(
        progress.ayahsRead,
        'progress.ayahsRead',
        'لا يكون سالباً',
      );
    }
    await _guard((Database db) {
      return db.insert(
        'reading_progress',
        <String, Object?>{
          'day': progress.day,
          'ayah_id': progress.ayahId,
          'ayahs_read': progress.ayahsRead,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  @override
  Future<void> close() async {
    final Future<Database>? future = _databaseFuture;
    _databaseFuture = null;
    if (future != null) {
      final Database db = await future;
      await db.close();
    }
  }
}

DatabaseFactory _platformDatabaseFactory() => databaseFactory;
