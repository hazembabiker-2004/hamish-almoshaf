import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hamish_almushaf/core/data/data.dart';
import 'package:sqflite/sqflite.dart';

import 'seed_fixture.dart';

void main() {
  final DatabaseFactory factory = initFfiFactory();
  final List<int>? assetBytes = realSeedAssetBytes();

  group('مستودع المصحف على بذرة Tanzil الحقيقية المولّدة', () {
    late Directory supportDir;
    late SqliteQuranRepository repository;

    setUp(() {
      if (assetBytes == null) {
        markTestSkipped(
          'أصل البذرة غير مولّد: شغّل tool/build_quran_seed.py '
          '--out assets/quran_seed.db.gz قبل الاختبار',
        );
      }
      supportDir = Directory.systemTemp.createTempSync('hamish_quran_test_');
      repository = SqliteQuranRepository(
        installer: SeedInstaller(
          supportDirectoryProvider: () async => supportDir,
          assetLoader: (String path) async => assetBytes!,
          databaseFactory: factory,
        ),
        databaseFactory: factory,
      );
    });

    tearDown(() async {
      await repository.close();
      supportDir.deleteSync(recursive: true);
    });

    test('السور 114 والفاتحة أولها والبقرة 286 آية', () async {
      final List<Surah> surahs = await repository.surahs();
      expect(surahs, hasLength(114));
      expect(surahs.first.nameAr, 'الفاتحة');
      expect(surahs.first.ayahCount, 7);
      expect(surahs[1].ayahCount, 286);
      expect(surahs[1].startAyahId, 8);
      expect(surahs.last.id, 114);
      expect(surahs.last.endAyahId, 6236);
      expect(await repository.surah(1), surahs.first);
    });

    test('آيات سورة ومرجع آية والنص العثماني حرفي', () async {
      final List<Ayah> fatiha = await repository.ayahsInSurah(1);
      expect(fatiha, hasLength(7));
      expect(fatiha.first.textUthmani, startsWith('بِسْمِ'));
      final Ayah ayah = await repository.ayahByRef(1, 5);
      expect(ayah.id, 5);
      expect(ayah, fatiha[4]);
      expect(await repository.ayahById(6236), isA<Ayah>());
    });

    test('نطاقات خارج الحدود RangeError', () async {
      await expectLater(repository.surah(0), throwsRangeError);
      await expectLater(repository.surah(115), throwsRangeError);
      await expectLater(repository.ayahById(0), throwsRangeError);
      await expectLater(repository.ayahById(6237), throwsRangeError);
      await expectLater(repository.ayahByRef(1, 8), throwsRangeError);
      await expectLater(repository.ayahsRange(10, 9), throwsRangeError);
      await expectLater(
        repository.ayahsInDivision(DivisionKind.page, 605),
        throwsRangeError,
      );
    });

    test('التقسيمات: بدايات ومدى قسم أخير', () async {
      final List<int> pages =
          await repository.divisionStarts(DivisionKind.page);
      expect(pages, hasLength(604));
      expect(pages.first, 1);
      expect(pages.last, 6222);
      final List<int> juzs = await repository.divisionStarts(DivisionKind.juz);
      expect(juzs, hasLength(30));
      expect(juzs.last, 5673);
      expect(
        await repository.divisionStarts(DivisionKind.hizbQuarter),
        hasLength(240),
      );
      expect(
          await repository.divisionStarts(DivisionKind.manzil), hasLength(7));
      expect(
          await repository.divisionStarts(DivisionKind.ruku), hasLength(556));

      final List<Ayah> lastPage =
          await repository.ayahsInDivision(DivisionKind.page, 604);
      expect(lastPage, hasLength(15));
      expect(lastPage.first.ref, '112:1');
      expect(lastPage.last.id, 6236);
      final List<Ayah> firstPage =
          await repository.ayahsInDivision(DivisionKind.page, 1);
      expect(firstPage.map((Ayah a) => a.id), <int>[1, 2, 3, 4, 5, 6, 7]);
    });

    test('سجدة واجبة مثبتة وآية بلا سجدة', () async {
      expect(
        (await repository.ayahByRef(32, 15)).sajdahType,
        SajdahType.obligatory,
      );
      expect((await repository.ayahByRef(1, 1)).sajdahType, isNull);
    });

    test('بحث المواضع المثبتة في §8 و«الرحمن» 159 آية', () async {
      final List<SearchHit> iyaka = await repository.search('اياك نعبد');
      expect(iyaka.map((SearchHit h) => h.ayah.ref), <String>['1:5']);

      final List<SearchHit> aqimu = await repository.search('اقيموا الصلاه');
      expect(
        aqimu.map((SearchHit h) => h.ayah.ref),
        <String>[
          '2:43',
          '2:83',
          '2:110',
          '4:77',
          '4:103',
          '6:72',
          '10:87',
          '22:78',
          '24:56',
          '30:31',
          '58:13',
          '73:20',
        ],
      );

      expect(
        await repository.search('الرحمن', limit: 200),
        hasLength(159),
      );
      expect(await repository.search('الرحمن'), hasLength(100));
      expect(await repository.search('ا'), isEmpty);
    });

    test('بيانات النسبة وإشعارا الحقوق من meta', () async {
      final Map<String, String> meta = await repository.meta();
      expect(meta['source'], 'Tanzil Project');
      expect(meta['attribution_ar'], contains('Tanzil'));
      expect(meta['copyright_notice_uthmani'], isNotEmpty);
      expect(meta['copyright_notice_simple_clean'], isNotEmpty);
      expect(meta['license'], contains('Creative Commons Attribution 3.0'));
    });

    test('القراءة فقط: بصمة الملف لا تتغير، والإغلاق يعيد الفتح', () async {
      await repository.surahs();
      final File file = File(
        '${supportDir.path}/quran/${QuranSeedManifest.installedFileName}',
      );
      final String before = sha256.convert(file.readAsBytesSync()).toString();
      expect(before, QuranSeedManifest.expectedDatabaseSha256);
      await repository.search('اياك نعبد');
      await repository.ayahsInSurah(2);
      expect(sha256.convert(file.readAsBytesSync()).toString(), before);

      await repository.close();
      expect(await repository.surah(1), isA<Surah>());
    });
  });
}
