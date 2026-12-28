import 'dart:io';

import 'package:hamish_almushaf/core/data/arabic_search.dart';
import 'package:hamish_almushaf/core/data/models.dart';
import 'package:hamish_almushaf/core/data/quran_seed_manifest.dart';
import 'package:hamish_almushaf/core/data/seed_installer.dart';
import 'package:sqflite/sqflite.dart';

/// واجهة مستودع المصحف للقراءة فقط — TANZIL_SLICE.md §9.4.
///
/// آية اليوم قرار منتج عند المستدعي يختار معرفاً، والمستودع يعيد
/// الآية فقط. نص البحث البسيط لا يخرج من هذه الطبقة عرضاً أبداً.
abstract interface class QuranRepository {
  /// السور الـ114 بترتيب المصحف، مخزنة في الذاكرة بعد أول قراءة.
  Future<List<Surah>> surahs();

  /// سورة برقمها 1..114، وإلا [RangeError].
  Future<Surah> surah(int surahId);

  /// آيات سورة كاملة بترتيبها، بمدى معرف شامل من جدول السور.
  Future<List<Ayah>> ayahsInSurah(int surahId);

  /// آيات قسم تقسيم واحد، مثل جزء أو صفحة، بترتيب المصحف.
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index);

  /// آية بمعرفها الشامل 1..6236، وإلا [RangeError].
  Future<Ayah> ayahById(int ayahId);

  /// آية بمرجع سورة وآية بعد التحقق من نطاق السورة.
  Future<Ayah> ayahByRef(int surahId, int ayahNo);

  /// آيات مدى معرف شامل مغلق بترتيب المصحف.
  Future<List<Ayah>> ayahsRange(int fromId, int toId);

  /// بدايات أقسام تقسيم بمعرفات شاملة، مخزنة في الذاكرة.
  Future<List<int>> divisionStarts(DivisionKind kind);

  /// بحث عربي مطبّع بعبارة جزئية بترتيب المصحف، حتى [limit] نتيجة.
  Future<List<SearchHit>> search(String query, {int limit = 100});

  /// بيانات نسبة المصدر وإشعاري الحقوق لصفحة المصادر.
  Future<Map<String, String>> meta();

  /// إغلاق القاعدة ونسيان المخزنات. نداء لاحق يعيد الفتح.
  Future<void> close();
}

const String _ayahColumns =
    'id, surah_id, ayah_no, text_uthmani, juz, hizb_quarter, manzil, '
    'ruku, page, sajdah_type';

/// تنفيذ SQLite للقراءة فقط فوق قاعدة البذرة المستخرجة.
///
/// القاعدة تفتح مرة واحدة بمستقبل محفوظ يشاركه كل الشاشات، بلا
/// فتح وإغلاق لكل شاشة، وبنسخة غير مفردة حتى لا يبقى مقبض قديم
/// بعد إصلاح ذاتي يستبدل الملف.
final class SqliteQuranRepository implements QuranRepository {
  SqliteQuranRepository({
    required SeedInstaller installer,
    DatabaseFactory? databaseFactory,
  })  : _installer = installer,
        _databaseFactoryOverride = databaseFactory;

  /// مستودع التطبيق الحقيقي بمثبت البذرة الافتراضي.
  factory SqliteQuranRepository.app({DatabaseFactory? databaseFactory}) {
    return SqliteQuranRepository(
      installer: SeedInstaller.app(databaseFactory: databaseFactory),
      databaseFactory: databaseFactory,
    );
  }

  final SeedInstaller _installer;
  final DatabaseFactory? _databaseFactoryOverride;

  /// يحل مصنع قاعدة المنصة عند أول استعمال فعلي لا عند الإنشاء،
  /// فلا ينهار بناء الواجهة في بيئة بلا مصنع مهيأ.
  DatabaseFactory get _databaseFactory =>
      _databaseFactoryOverride ?? _platformDatabaseFactory();

  Future<Database>? _databaseFuture;
  Future<List<Surah>>? _surahsFuture;
  Future<Map<String, String>>? _metaFuture;
  Future<ArabicSearchIndex>? _searchIndexFuture;
  final Map<DivisionKind, Future<List<int>>> _divisionStartsFutures =
      <DivisionKind, Future<List<int>>>{};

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
    final File file = await _installer.ensureInstalled();
    return _databaseFactory.openDatabase(
      file.path,
      options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
    );
  }

  @override
  Future<List<Surah>> surahs() {
    return _surahsFuture ??=
        _loadSurahs().catchError((Object error, StackTrace stackTrace) {
      _surahsFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<List<Surah>> _loadSurahs() async {
    final Database db = await _database();
    final List<Map<String, Object?>> rows =
        await db.query('surahs', orderBy: 'id');
    return List<Surah>.unmodifiable(rows.map(Surah.fromRow));
  }

  @override
  Future<Surah> surah(int surahId) async {
    RangeError.checkValueInInterval(
        surahId, 1, QuranSeedManifest.surahCount, 'surahId');
    final List<Surah> all = await surahs();
    return all[surahId - 1];
  }

  @override
  Future<List<Ayah>> ayahsInSurah(int surahId) async {
    final Surah surah = await this.surah(surahId);
    return ayahsRange(surah.startAyahId, surah.endAyahId);
  }

  @override
  Future<List<Ayah>> ayahsInDivision(DivisionKind kind, int index) async {
    RangeError.checkValueInInterval(index, 1, kind.count, 'index');
    final List<int> starts = await divisionStarts(kind);
    final int fromId = starts[index - 1];
    final int toId =
        index < kind.count ? starts[index] - 1 : QuranSeedManifest.ayahCount;
    return ayahsRange(fromId, toId);
  }

  @override
  Future<Ayah> ayahById(int ayahId) async {
    RangeError.checkValueInInterval(
        ayahId, 1, QuranSeedManifest.ayahCount, 'ayahId');
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT $_ayahColumns FROM ayahs WHERE id = ?',
      <Object?>[ayahId],
    );
    return Ayah.fromRow(rows.single);
  }

  @override
  Future<Ayah> ayahByRef(int surahId, int ayahNo) async {
    final Surah surah = await this.surah(surahId);
    RangeError.checkValueInInterval(ayahNo, 1, surah.ayahCount, 'ayahNo');
    return ayahById(surah.startAyahId + ayahNo - 1);
  }

  @override
  Future<List<Ayah>> ayahsRange(int fromId, int toId) async {
    RangeError.checkValueInInterval(
        fromId, 1, QuranSeedManifest.ayahCount, 'fromId');
    RangeError.checkValueInInterval(
        toId, fromId, QuranSeedManifest.ayahCount, 'toId');
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT $_ayahColumns FROM ayahs WHERE id BETWEEN ? AND ? ORDER BY id',
      <Object?>[fromId, toId],
    );
    return List<Ayah>.unmodifiable(rows.map(Ayah.fromRow));
  }

  @override
  Future<List<int>> divisionStarts(DivisionKind kind) {
    return _divisionStartsFutures.putIfAbsent(
      kind,
      () => _loadDivisionStarts(kind)
          .catchError((Object error, StackTrace stackTrace) {
        _divisionStartsFutures.remove(kind);
        Error.throwWithStackTrace(error, stackTrace);
      }),
    );
  }

  Future<List<int>> _loadDivisionStarts(DivisionKind kind) async {
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.query(
      'divisions',
      columns: <String>['start_ayah_id'],
      where: 'kind = ?',
      whereArgs: <Object?>[kind.databaseKind],
      orderBy: 'idx',
    );
    return List<int>.unmodifiable(
      rows.map((Map<String, Object?> row) => row['start_ayah_id']! as int),
    );
  }

  @override
  Future<List<SearchHit>> search(String query, {int limit = 100}) async {
    final ArabicSearchIndex index = await _searchIndex();
    final List<ArabicSearchMatch> matches = index.search(query, limit: limit);
    if (matches.isEmpty) {
      return const <SearchHit>[];
    }
    final Database db = await _database();
    final String placeholders =
        List<String>.filled(matches.length, '?').join(', ');
    final List<Map<String, Object?>> rows = await db.rawQuery(
      'SELECT $_ayahColumns FROM ayahs WHERE id IN ($placeholders)',
      matches.map((ArabicSearchMatch match) => match.ayahId).toList(),
    );
    final Map<int, Ayah> byId = <int, Ayah>{
      for (final Map<String, Object?> row in rows)
        row['id']! as int: Ayah.fromRow(row),
    };
    return List<SearchHit>.unmodifiable(
      matches.map(
        (ArabicSearchMatch match) => SearchHit(
          ayah: byId[match.ayahId]!,
          matchStart: match.matchStart,
          matchEnd: match.matchEnd,
        ),
      ),
    );
  }

  Future<ArabicSearchIndex> _searchIndex() {
    return _searchIndexFuture ??=
        _loadSearchIndex().catchError((Object error, StackTrace stackTrace) {
      _searchIndexFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<ArabicSearchIndex> _loadSearchIndex() async {
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.query(
      'ayahs',
      columns: <String>['id', 'search_text'],
      orderBy: 'id',
    );
    return ArabicSearchIndex.fromSearchTexts(
      rows.map(
        (Map<String, Object?> row) => (
          ayahId: row['id']! as int,
          searchText: row['search_text']! as String,
        ),
      ),
    );
  }

  @override
  Future<Map<String, String>> meta() {
    return _metaFuture ??=
        _loadMeta().catchError((Object error, StackTrace stackTrace) {
      _metaFuture = null;
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<Map<String, String>> _loadMeta() async {
    final Database db = await _database();
    final List<Map<String, Object?>> rows = await db.query('meta');
    return Map<String, String>.unmodifiable(<String, String>{
      for (final Map<String, Object?> row in rows)
        row['key']! as String: row['value']! as String,
    });
  }

  @override
  Future<void> close() async {
    final Future<Database>? future = _databaseFuture;
    _databaseFuture = null;
    _surahsFuture = null;
    _metaFuture = null;
    _searchIndexFuture = null;
    _divisionStartsFutures.clear();
    if (future != null) {
      final Database db = await future;
      await db.close();
    }
  }
}

DatabaseFactory _platformDatabaseFactory() => databaseFactory;
