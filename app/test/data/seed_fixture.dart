import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// أدوات اختبارات طبقة البيانات: قاعدة بذرة مصغرة بنفس مخطط البذرة
/// الحقيقية، وموقع أصل البذرة الحقيقي إن ولّد قبل الاختبار.

/// تهيئة SQLite على المضيف مرة واحدة لكل ملف اختبار.
DatabaseFactory initFfiFactory() {
  sqfliteFfiInit();
  return databaseFactoryFfi;
}

/// قاعدة بذرة مصغرة: سورتان و3 آيات، بصمتها وأصلها المضغوط.
final class FixtureSeed {
  const FixtureSeed({
    required this.databaseBytes,
    required this.assetBytes,
    required this.sha256,
  });

  final List<int> databaseBytes;
  final List<int> assetBytes;
  final String sha256;
}

/// بناء قاعدة البذرة المصغرة في [dir] بالإصدار والمعرف المطلوبين.
Future<FixtureSeed> buildFixtureSeed(
  Directory dir,
  DatabaseFactory factory, {
  int userVersion = 1,
  int applicationId = QuranSeedManifest.applicationId,
}) async {
  final String path = '${dir.path}/fixture_seed.db';
  final Database db = await factory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: userVersion,
      singleInstance: false,
      onCreate: (Database db, int version) async {
        await db.execute(
          'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL) '
          'WITHOUT ROWID',
        );
        await db.execute('''
CREATE TABLE surahs (
  id INTEGER PRIMARY KEY, ayah_count INTEGER NOT NULL,
  start_ayah_id INTEGER NOT NULL,
  name_ar TEXT NOT NULL, name_translit TEXT NOT NULL, name_en TEXT NOT NULL,
  revelation_type TEXT NOT NULL CHECK (revelation_type IN ('Meccan','Medinan')),
  revelation_order INTEGER NOT NULL, ruku_count INTEGER NOT NULL)''');
        await db.execute('''
CREATE TABLE ayahs (
  id INTEGER PRIMARY KEY,
  surah_id INTEGER NOT NULL REFERENCES surahs(id),
  ayah_no INTEGER NOT NULL,
  text_uthmani TEXT NOT NULL,
  search_text TEXT NOT NULL,
  juz INTEGER NOT NULL, hizb_quarter INTEGER NOT NULL,
  manzil INTEGER NOT NULL, ruku INTEGER NOT NULL, page INTEGER NOT NULL,
  sajdah_type TEXT CHECK (sajdah_type IN ('recommended','obligatory')))''');
        await db.execute('''
CREATE TABLE divisions (
  kind TEXT NOT NULL, idx INTEGER NOT NULL, start_ayah_id INTEGER NOT NULL,
  PRIMARY KEY (kind, idx)) WITHOUT ROWID''');
        await db.insert('meta', <String, Object?>{
          'key': 'schema_version',
          'value': '$userVersion',
        });
        await db.insert('meta', <String, Object?>{
          'key': 'attribution_ar',
          'value': 'نسبة اختبارية',
        });
        await db.insert('surahs', <String, Object?>{
          'id': 1,
          'ayah_count': 2,
          'start_ayah_id': 1,
          'name_ar': 'الأولى',
          'name_translit': 'First',
          'name_en': 'The First',
          'revelation_type': 'Meccan',
          'revelation_order': 1,
          'ruku_count': 1,
        });
        await db.insert('surahs', <String, Object?>{
          'id': 2,
          'ayah_count': 1,
          'start_ayah_id': 3,
          'name_ar': 'الثانية',
          'name_translit': 'Second',
          'name_en': 'The Second',
          'revelation_type': 'Medinan',
          'revelation_order': 2,
          'ruku_count': 1,
        });
        const List<(int, int, int, String, String)> ayahs =
            <(int, int, int, String, String)>[
          (1, 1, 1, 'عثماني-١', 'بسم الله الرحمن الرحيم'),
          (2, 1, 2, 'عثماني-٢', 'اياك نعبد واياك نستعين'),
          (3, 2, 1, 'عثماني-٣', 'ذلك الكتاب لا ريب فيه'),
        ];
        for (final (
              int id,
              int surahId,
              int ayahNo,
              String uthmani,
              String searchText
            ) in ayahs) {
          await db.insert('ayahs', <String, Object?>{
            'id': id,
            'surah_id': surahId,
            'ayah_no': ayahNo,
            'text_uthmani': uthmani,
            'search_text': searchText,
            'juz': 1,
            'hizb_quarter': 1,
            'manzil': 1,
            'ruku': 1,
            'page': 1,
            'sajdah_type': null,
          });
        }
        for (final DivisionKind kind in DivisionKind.values) {
          await db.insert('divisions', <String, Object?>{
            'kind': kind.databaseKind,
            'idx': 1,
            'start_ayah_id': 1,
          });
        }
      },
    ),
  );
  await db.execute('PRAGMA application_id = $applicationId');
  await db.close();
  final List<int> databaseBytes = File(path).readAsBytesSync();
  return FixtureSeed(
    databaseBytes: databaseBytes,
    assetBytes: gzip.encode(databaseBytes),
    sha256: sha256.convert(databaseBytes).toString(),
  );
}

/// مثبت بذرة اختباري على مجلد مؤقت وأصل مصغر.
SeedInstaller fixtureInstaller({
  required Directory supportDir,
  required DatabaseFactory factory,
  required FixtureSeed seed,
  void Function()? onAssetLoad,
}) {
  return SeedInstaller(
    supportDirectoryProvider: () async => supportDir,
    assetLoader: (String path) async {
      onAssetLoad?.call();
      return seed.assetBytes;
    },
    databaseFactory: factory,
    expectedDatabaseSha256: seed.sha256,
    expectedSurahCount: 2,
    expectedAyahCount: 3,
  );
}

/// بايتات أصل البذرة الحقيقي إن ولّد قبل الاختبار، وإلا فارغ.
///
/// خطوة البناء تولّد الأصل إلى `assets/` قبل `flutter test` كما في
/// TANZIL_SLICE.md §9.3، ومجلد التحضير المحلي بديل عند التطوير.
/// القاعدة لا تلتزم في Git أبداً، فغياب الأصل يعني تجاوز اختبارات
/// البذرة الحقيقية بسبب معلن لا نجاحاً صامتاً.
List<int>? realSeedAssetBytes() {
  for (final String path in <String>[
    'assets/quran_seed.db.gz',
    '../data-staging/quran_seed.db.gz',
  ]) {
    final File file = File(path);
    if (file.existsSync()) {
      return file.readAsBytesSync();
    }
  }
  return null;
}
