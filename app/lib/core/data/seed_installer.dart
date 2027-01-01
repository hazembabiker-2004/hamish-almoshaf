import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/data/data_exceptions.dart';
import 'package:hamish_almushaf/core/data/quran_seed_manifest.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// مزود مجلد دعم التطبيق، قابل للاستبدال في الاختبارات.
typedef SupportDirectoryProvider = Future<Directory> Function();

/// محمّل بايتات أصل البذرة المضغوط، قابل للاستبدال في الاختبارات.
typedef SeedAssetLoader = Future<List<int>> Function(String assetPath);

/// مثبت قاعدة بذرة المصحف: استخراج أول تشغيل والتحقق والإصلاح
/// الذاتي — TANZIL_SLICE.md §9.3.
///
/// الهدف `<applicationSupport>/quran/quran_seed_v1.db`. القاعدة
/// الموجودة تتحقق بصمتها الكاملة وإصدارها وعدداها عند كل إقلاع
/// بارد؛ فإن غابت أو فسدت استخرجت من الأصل المضغوط مرة واحدة
/// وكتبت مؤقتاً في المجلد نفسه وبصمت ثم أعيدت تسميتها ذرياً
/// وتحققت من جديد. فساد ثانٍ بعد إعادة الاستخراج خطأ مكتوب النوع
/// بلا حلقة إعادة، وقاعدة المستخدم لا تمس في أي حال: هذا المثبت
/// لا يكتب خارج مجلد `quran/` الفرعي أبداً.
final class SeedInstaller {
  SeedInstaller({
    required SupportDirectoryProvider supportDirectoryProvider,
    required SeedAssetLoader assetLoader,
    DatabaseFactory? databaseFactory,
    this.assetPath = QuranSeedManifest.assetPath,
    this.installedFileName = QuranSeedManifest.installedFileName,
    this.expectedDatabaseSha256 = QuranSeedManifest.expectedDatabaseSha256,
    this.schemaVersion = QuranSeedManifest.schemaVersion,
    this.applicationId = QuranSeedManifest.applicationId,
    this.expectedSurahCount = QuranSeedManifest.surahCount,
    this.expectedAyahCount = QuranSeedManifest.ayahCount,
  })  : _supportDirectoryProvider = supportDirectoryProvider,
        _assetLoader = assetLoader,
        _databaseFactoryOverride = databaseFactory;

  /// مثبت التطبيق الحقيقي: مجلد دعم التطبيق وأصل الحزمة وSQLite
  /// المنصة عبر sqflite.
  factory SeedInstaller.app({DatabaseFactory? databaseFactory}) {
    return SeedInstaller(
      supportDirectoryProvider: getApplicationSupportDirectory,
      assetLoader: (String path) async {
        final ByteData data = await rootBundle.load(path);
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      },
      databaseFactory: databaseFactory,
    );
  }

  final SupportDirectoryProvider _supportDirectoryProvider;
  final SeedAssetLoader _assetLoader;
  final DatabaseFactory? _databaseFactoryOverride;

  /// يحل مصنع قاعدة المنصة عند أول استعمال فعلي لا عند الإنشاء،
  /// فلا ينهار بناء الواجهة في بيئة بلا مصنع مهيأ.
  DatabaseFactory get _databaseFactory =>
      _databaseFactoryOverride ?? _platformDatabaseFactory();

  /// مسار أصل البذرة المضغوط.
  final String assetPath;

  /// اسم ملف القاعدة المستخرجة بإصداره.
  final String installedFileName;

  /// بصمة SHA-256 المتوقعة للقاعدة الخام.
  final String expectedDatabaseSha256;

  /// إصدار مخطط البذرة المتوقع.
  final int schemaVersion;

  /// معرف تطبيق قاعدة البذرة المتوقع.
  final int applicationId;

  /// عدد السور المتوقع في قاعدة سليمة.
  final int expectedSurahCount;

  /// عدد الآيات المتوقع في قاعدة سليمة.
  final int expectedAyahCount;

  Future<File>? _ensureFuture;

  /// ضمان وجود قاعدة بذرة سليمة وإعادة ملفها.
  ///
  /// النداءات المتزامنة تشارك محاولة واحدة محفوظة. عند الفشل
  /// ينسى الحفظ، فتستطيع الواجهة إعادة المحاولة بنداء جديد —
  /// وكل محاولة إعادة استخراج واحدة على الأكثر.
  Future<File> ensureInstalled() {
    final Future<File>? existing = _ensureFuture;
    if (existing != null) {
      return existing;
    }
    final Future<File> future = _ensureInstalled();
    _ensureFuture = future;
    return future.catchError((Object error, StackTrace stackTrace) {
      if (identical(_ensureFuture, future)) {
        _ensureFuture = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    });
  }

  Future<File> _ensureInstalled() async {
    final Directory support = await _supportDirectoryProvider();
    final Directory seedDir = Directory('${support.path}/quran');
    seedDir.createSync(recursive: true);
    final File target = File('${seedDir.path}/$installedFileName');

    if (target.existsSync()) {
      try {
        await _verifyHash(target);
        await _verifyDatabase(target);
        return target;
      } on HamishDataException {
        // قاعدة موجودة فاسدة أو مختلفة الإصدار: إصلاح ذاتي
        // بإعادة استخراج واحدة أدناه، بلا حلقة.
      }
    }
    await _extract(seedDir, target);
    await _verifyDatabase(target);
    return target;
  }

  Future<void> _extract(Directory seedDir, File target) async {
    final List<int> assetBytes;
    try {
      assetBytes = await _assetLoader(assetPath);
    } on Object catch (error) {
      throw SeedCorruptException('تعذر قراءة أصل بذرة المصحف', cause: error);
    }
    final List<int> databaseBytes;
    try {
      databaseBytes = gzip.decode(assetBytes);
    } on Object catch (error) {
      throw SeedCorruptException('أصل بذرة المصحف تالف', cause: error);
    }
    final String digest = sha256.convert(databaseBytes).toString();
    if (digest != expectedDatabaseSha256) {
      throw const SeedCorruptException(
          'بصمة قاعدة بذرة المصحف لا تطابق المثبت');
    }
    final File temp = File('${seedDir.path}/$installedFileName.tmp');
    if (temp.existsSync()) {
      temp.deleteSync();
    }
    temp.writeAsBytesSync(databaseBytes, flush: true);
    try {
      await _verifyHash(temp);
      try {
        temp.renameSync(target.path);
      } on FileSystemException {
        // منصات لا تستبدل بالتسمية: حذف القديم الفاسد ثم التسمية.
        if (target.existsSync()) {
          target.deleteSync();
        }
        temp.renameSync(target.path);
      }
    } on Object {
      if (temp.existsSync()) {
        temp.deleteSync();
      }
      rethrow;
    }
  }

  /// بصمة القاعدة في isolate خلفي: قراءة نحو ٢٫٥MB
  /// وحساب SHA-256 لا يعلقان خيط الواجهة عند فتح اليوم.
  Future<void> _verifyHash(File file) async {
    final String digest = await compute(_sha256OfFile, file.path);
    if (digest != expectedDatabaseSha256) {
      throw const SeedCorruptException(
          'بصمة قاعدة بذرة المصحف لا تطابق المثبت');
    }
  }

  Future<void> _verifyDatabase(File file) async {
    final Database db;
    try {
      db = await _databaseFactory.openDatabase(
        file.path,
        options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
      );
    } on Object catch (error) {
      throw SeedCorruptException('تعذر فتح قاعدة بذرة المصحف', cause: error);
    }
    try {
      final int userVersion = await _pragmaInt(db, 'user_version');
      final int appId = await _pragmaInt(db, 'application_id');
      if (userVersion != schemaVersion || appId != applicationId) {
        throw SeedVersionException(
          'إصدار قاعدة البذرة $userVersion ومعرفها $appId '
          'لا يطابقان المثبت $schemaVersion و$applicationId',
        );
      }
      final List<Map<String, Object?>> counts = await db.rawQuery(
        'SELECT (SELECT COUNT(*) FROM surahs) AS surahs, '
        '(SELECT COUNT(*) FROM ayahs) AS ayahs',
      );
      final int surahs = counts.single['surahs']! as int;
      final int ayahs = counts.single['ayahs']! as int;
      if (surahs != expectedSurahCount || ayahs != expectedAyahCount) {
        throw SeedCorruptException(
          'أعداد قاعدة البذرة $surahs سورة و$ayahs آية '
          'لا تطابق المثبت $expectedSurahCount و$expectedAyahCount',
        );
      }
      final List<Map<String, Object?>> meta = await db.query(
        'meta',
        columns: <String>['value'],
        where: 'key = ?',
        whereArgs: <Object?>['schema_version'],
      );
      if (meta.isNotEmpty && meta.single['value'] != '$schemaVersion') {
        throw SeedVersionException(
          'إصدار مخطط البذرة في meta هو ${meta.single['value']} '
          'لا المثبت $schemaVersion',
        );
      }
    } on HamishDataException {
      rethrow;
    } on Object catch (error) {
      throw SeedCorruptException('قاعدة بذرة المصحف تالفة', cause: error);
    } finally {
      await db.close();
    }
  }

  Future<int> _pragmaInt(Database db, String pragma) async {
    final List<Map<String, Object?>> rows = await db.rawQuery('PRAGMA $pragma');
    return rows.single.values.single! as int;
  }
}

DatabaseFactory _platformDatabaseFactory() => databaseFactory;

/// يعمل في isolate خلفي عبر compute.
String _sha256OfFile(String path) =>
    sha256.convert(File(path).readAsBytesSync()).toString();
