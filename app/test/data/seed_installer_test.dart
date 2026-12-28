import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_fixture.dart';

void main() {
  final DatabaseFactory factory = initFfiFactory();
  late Directory supportDir;
  late FixtureSeed seed;

  setUp(() async {
    supportDir = Directory.systemTemp.createTempSync('hamish_seed_test_');
    seed = await buildFixtureSeed(supportDir, factory);
  });

  tearDown(() {
    supportDir.deleteSync(recursive: true);
  });

  File installedFile() {
    return File(
      '${supportDir.path}/quran/${QuranSeedManifest.installedFileName}',
    );
  }

  test('استخراج أول تشغيل سليم وبصمة مطابقة', () async {
    int loads = 0;
    final SeedInstaller installer = fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
      onAssetLoad: () => loads++,
    );
    final File file = await installer.ensureInstalled();
    expect(file.path, installedFile().path);
    expect(sha256.convert(file.readAsBytesSync()).toString(), seed.sha256);
    expect(loads, 1);
    // نداء ثانٍ على المثبت نفسه يشارك المحاولة المحفوظة.
    await installer.ensureInstalled();
    expect(loads, 1);
  });

  test('قاعدة موجودة سليمة لا تستخرج من جديد', () async {
    await fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
    ).ensureInstalled();
    final SeedInstaller failingLoader = SeedInstaller(
      supportDirectoryProvider: () async => supportDir,
      assetLoader: (String path) async =>
          throw StateError('لا يجب أن يقرأ الأصل'),
      databaseFactory: factory,
      expectedDatabaseSha256: seed.sha256,
      expectedSurahCount: 2,
      expectedAyahCount: 3,
    );
    final File file = await failingLoader.ensureInstalled();
    expect(file.existsSync(), isTrue);
  });

  test('إصلاح ذاتي: قاعدة موجودة فاسدة تستبدل مرة وقاعدة المستخدم لا تمس',
      () async {
    await fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
    ).ensureInstalled();
    final File userDb = File('${supportDir.path}/user.db')
      ..writeAsStringSync('بيانات مستخدم');
    installedFile().writeAsBytesSync(<int>[1, 2, 3]);

    int loads = 0;
    final File file = await fixtureInstaller(
      supportDir: supportDir,
      factory: factory,
      seed: seed,
      onAssetLoad: () => loads++,
    ).ensureInstalled();
    expect(loads, 1);
    expect(sha256.convert(file.readAsBytesSync()).toString(), seed.sha256);
    expect(userDb.readAsStringSync(), 'بيانات مستخدم');
  });

  test('أصل مقطوع خطأ مكتوب النوع ولا ملف يترك', () async {
    final SeedInstaller installer = SeedInstaller(
      supportDirectoryProvider: () async => supportDir,
      assetLoader: (String path) async =>
          seed.assetBytes.sublist(0, seed.assetBytes.length ~/ 2),
      databaseFactory: factory,
      expectedDatabaseSha256: seed.sha256,
      expectedSurahCount: 2,
      expectedAyahCount: 3,
    );
    await expectLater(
      installer.ensureInstalled(),
      throwsA(isA<SeedCorruptException>()),
    );
    expect(installedFile().existsSync(), isFalse);
  });

  test('بصمة أصل مختلفة خطأ مكتوب النوع ولا ملف يترك', () async {
    final SeedInstaller installer = SeedInstaller(
      supportDirectoryProvider: () async => supportDir,
      assetLoader: (String path) async => seed.assetBytes,
      databaseFactory: factory,
      expectedDatabaseSha256: '0' * 64,
      expectedSurahCount: 2,
      expectedAyahCount: 3,
    );
    await expectLater(
      installer.ensureInstalled(),
      throwsA(isA<SeedCorruptException>()),
    );
    expect(installedFile().existsSync(), isFalse);
  });

  test('إصدار مختلف في الأصل المستخرج خطأ إصدار مكتوب النوع', () async {
    final FixtureSeed v2 =
        await buildFixtureSeed(supportDir, factory, userVersion: 2);
    final SeedInstaller installer = SeedInstaller(
      supportDirectoryProvider: () async => supportDir,
      assetLoader: (String path) async => v2.assetBytes,
      databaseFactory: factory,
      expectedDatabaseSha256: v2.sha256,
      expectedSurahCount: 2,
      expectedAyahCount: 3,
    );
    await expectLater(
      installer.ensureInstalled(),
      throwsA(isA<SeedVersionException>()),
    );
  });

  test('فساد ثانٍ بعد إعادة الاستخراج بلا حلقة: قراءة أصل واحدة', () async {
    installedFile()
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(<int>[9, 9, 9]);
    int loads = 0;
    final SeedInstaller installer = SeedInstaller(
      supportDirectoryProvider: () async => supportDir,
      assetLoader: (String path) async {
        loads++;
        return <int>[1, 2, 3];
      },
      databaseFactory: factory,
      expectedDatabaseSha256: seed.sha256,
      expectedSurahCount: 2,
      expectedAyahCount: 3,
    );
    await expectLater(
      installer.ensureInstalled(),
      throwsA(isA<SeedCorruptException>()),
    );
    expect(loads, 1);
  });
}
