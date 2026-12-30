/// مصدر ملف الآية المفرد السريع لتعلّم التلاوة: جلب آية
/// واحدة فقط بطلب Range من داخل حزمة إصدار المصدر الرسمية
/// نفسها، بلا تنزيل الحزمة ولا قصّ ولا تعديل في التلاوة.
///
/// لماذا: بث مقطع الآية من ملف السورة الكامل على archive.org
/// كان يتعطل خاصة عند عبد الحليم حسين؛ ملفات سوره تبدأ بوسم
/// ID3 فيه صورة مضمنة نحو 1.56MB قبل أول صوت ومعدلها نحو
/// 259kbps VBR بلا Xing، والبقرة وحدها 246MB، فينتظر
/// المشغل الأصلي الوسم كله ثم يقفز داخل ملف ضخم على اتصال
/// بطيء حتى مهلات التجهيز والقفز. أما حزم إصدار v1.0 في
/// مشروع «تلاوات سودانية آية بآية» (`<mirrorId>-ayah-mp3.zip`)
/// فملفات آياتها المفردة مخزنة بلا ضغط (method 0) بمعدل نحو
/// 64kbps، وGitHub يرد على طلبات Range بـ206، فيجلب ملف
/// الآية وحده (متوسطه نحو 125KB، والفاتحة 1 عند عبد الحليم
/// 48,273 بايتاً و2:255 ‏462,052) ويخزن في ذاكرة التطبيق
/// المؤقتة ويشغّل محلياً فوراً، وتكراره والعودة إليه من
/// الذاكرة بلا شبكة. فحص حي 2026-12-30: حزم المشايخ
/// الثلاثة كلها 6,348 ملفاً مخزناً بلا ضغط، وعينات
/// 001001/002255/114006 عند عبد الحليم ردت 206 ومددها
/// طابقت توقيتات المصدر (5.96 و57.68 و7.49 ثانية).
///
/// الفهرس: الدليل المركزي للحزمة (نحو 394KB) يجلب مرة
/// واحدة من ذيلها ويخزن محلياً، ويجهز مسبقاً عند فتح لوح
/// المعلّم فلا يحجب أول آية. كل ملف آية يتحقق من اسمه
/// وحجمه وبصمة CRC32 في الدليل قبل حفظه، فلا يشغّل بايت
/// غريب مكان تلاوة. أي تعذر هنا يرجع بالبوابة إلى بث
/// المقطع الحي من archive.org كما كان، فهذا مصدر أسرع
/// أول لا نقطة فشل وحيدة. الترخيص والنسبة كما هما في
/// ayah_mirror.dart: CC BY-NC-ND 4.0، ملف المصدر نفسه
/// بايتاً ببايت بلا أي تعديل.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:path_provider/path_provider.dart';

/// يجلب بايتات نطاق مغلق `[start, end]` من رابط، أو يرمي.
/// قابل للاستبدال في الاختبارات بلا شبكة.
typedef AyahRangeFetcher = Future<Uint8List> Function(
  Uri url,
  int start,
  int end,
);

/// يجلب حجم ملف بعيد بطلب HEAD، أو يرمي.
typedef AyahSizeFetcher = Future<int> Function(Uri url);

/// مجلد ذاكرة التطبيق المؤقتة، قابل للاستبدال في الاختبارات.
typedef AyahCacheDirProvider = Future<Directory> Function();

/// مدخل ملف آية واحد في الدليل المركزي للحزمة.
class AyahZipEntry {
  const AyahZipEntry({
    required this.size,
    required this.crc32,
    required this.localHeaderOffset,
  });

  /// حجم ملف الآية بالبايت (مخزن بلا ضغط فهو نفسه في الحزمة).
  final int size;

  /// بصمة CRC32 لملف الآية كما في دليل الحزمة.
  final int crc32;

  /// موضع ترويسة الملف المحلية داخل الحزمة.
  final int localHeaderOffset;
}

/// فهرس حزمة شيخ محلل ومتحقق منه: 6,348 مدخلاً بمفاتيح
/// `SSSAAA` (والآية 0 بسملة حيث توجد).
class AyahZipIndex {
  const AyahZipIndex(this.entries);

  final Map<String, AyahZipEntry> entries;

  /// يحلل الدليل المركزي من بايتات ذيل الحزمة وحدها إن
  /// احتوته كاملاً، وإلا يعيد موضع الدليل وحجمه ليجلب
  /// بنطاقه الدقيق. يرمي [FormatException] لأي بنية غريبة.
  static ({AyahZipIndex? index, int cdOffset, int cdSize}) parseTail(
    Uint8List tail,
    int zipSize,
  ) {
    final int eocd = _findEndOfCentralDirectory(tail);
    if (eocd < 0) {
      throw const FormatException('لا نهاية دليل مركزي في ذيل الحزمة');
    }
    final ByteData view = ByteData.sublistView(tail);
    final int count = view.getUint16(eocd + 10, Endian.little);
    final int cdSize = view.getUint32(eocd + 12, Endian.little);
    final int cdOffset = view.getUint32(eocd + 16, Endian.little);
    if (count != AyahAudioMirror.filesPerTeacher ||
        cdOffset + cdSize > zipSize) {
      throw const FormatException('دليل الحزمة لا يطابق 6,348 ملفاً');
    }
    final int tailBase = zipSize - tail.length;
    final int cdInTail = cdOffset - tailBase;
    if (cdInTail < 0 || cdInTail + cdSize > tail.length) {
      return (index: null, cdOffset: cdOffset, cdSize: cdSize);
    }
    return (
      index: parseCentralDirectory(
        Uint8List.sublistView(tail, cdInTail, cdInTail + cdSize),
      ),
      cdOffset: cdOffset,
      cdSize: cdSize,
    );
  }

  /// يحلل بايتات الدليل المركزي نفسه ويتحقق: 6,348 ملفاً
  /// مخزناً بلا ضغط بأسماء `SSSAAA.mp3` وحدها، فلا فهرس
  /// لحزمة غريبة أو مضغوطة يدّعى أنه يعمل.
  static AyahZipIndex parseCentralDirectory(Uint8List cd) {
    final ByteData view = ByteData.sublistView(cd);
    final Map<String, AyahZipEntry> entries = <String, AyahZipEntry>{};
    int offset = 0;
    while (offset + 46 <= cd.length) {
      if (view.getUint32(offset, Endian.little) != 0x02014b50) {
        throw const FormatException('توقيع دليل مركزي فاسد');
      }
      final int method = view.getUint16(offset + 10, Endian.little);
      final int crc = view.getUint32(offset + 16, Endian.little);
      final int compressed = view.getUint32(offset + 20, Endian.little);
      final int size = view.getUint32(offset + 24, Endian.little);
      final int nameLength = view.getUint16(offset + 28, Endian.little);
      final int extraLength = view.getUint16(offset + 30, Endian.little);
      final int commentLength = view.getUint16(offset + 32, Endian.little);
      final int localOffset = view.getUint32(offset + 42, Endian.little);
      final int nameStart = offset + 46;
      if (nameStart + nameLength > cd.length) {
        throw const FormatException('اسم ملف في الدليل يتجاوز الدليل');
      }
      final String name = utf8.decode(
        Uint8List.sublistView(cd, nameStart, nameStart + nameLength),
      );
      final RegExpMatch? match = RegExp(r'/(\d{6})\.mp3$').firstMatch(name);
      if (method != 0 || compressed != size || match == null) {
        throw FormatException('ملف حزمة غير مخزن أو غريب الاسم: $name');
      }
      final String key = match.group(1)!;
      if (entries.containsKey(key)) {
        throw FormatException('ملف آية مكرر في الدليل: $key');
      }
      entries[key] = AyahZipEntry(
        size: size,
        crc32: crc,
        localHeaderOffset: localOffset,
      );
      offset = nameStart + nameLength + extraLength + commentLength;
    }
    if (entries.length != AyahAudioMirror.filesPerTeacher) {
      throw FormatException(
        'مداخل الدليل ${entries.length} لا 6,348',
      );
    }
    return AyahZipIndex(entries);
  }

  static int _findEndOfCentralDirectory(Uint8List tail) {
    // توقيع EOCD ‏PK\x05\x06 في آخر 22 بايتاً زائد التعليق.
    for (int i = tail.length - 22; i >= 0; i--) {
      if (tail[i] == 0x50 &&
          tail[i + 1] == 0x4b &&
          tail[i + 2] == 0x05 &&
          tail[i + 3] == 0x06) {
        return i;
      }
    }
    return -1;
  }
}

/// CRC32 قياسي (IEEE) للتحقق من بايتات ملف الآية المجلبة
/// مقابل بصمة دليل الحزمة قبل حفظها وتشغيلها.
int ayahCrc32(List<int> bytes) {
  int crc = 0xffffffff;
  for (final int byte in bytes) {
    crc ^= byte;
    for (int bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return (crc ^ 0xffffffff) & 0xffffffff;
}

/// مصدر ملفات الآية المفردة من حزم إصدار المصدر v1.0:
/// فهرس يجلب مرة ويخزن، وملف آية يجلب بنطاقه ويخزن،
/// وتجهيز مسبق للفهرس والآية التالية. كل تعذر يرمي
/// [AyahZipException] فترجع البوابة لبث المقطع الحي.
class AyahZipSource {
  AyahZipSource({
    AyahRangeFetcher? rangeFetcher,
    AyahSizeFetcher? sizeFetcher,
    AyahCacheDirProvider? cacheDirProvider,
  })  : _rangeFetcher = rangeFetcher ?? _fetchRange,
        _sizeFetcher = sizeFetcher ?? _fetchSize,
        _cacheDirProvider = cacheDirProvider ?? getApplicationCacheDirectory;

  final AyahRangeFetcher _rangeFetcher;
  final AyahSizeFetcher _sizeFetcher;
  final AyahCacheDirProvider _cacheDirProvider;
  final Map<AyahTeacher, AyahZipIndex> _indexes = <AyahTeacher, AyahZipIndex>{};
  final Map<String, Future<File>> _inFlight = <String, Future<File>>{};

  /// سقف ذاكرة ملفات الآيات المؤقتة؛ الأقدم يحذف أولاً
  /// فلا تمتلئ ذاكرة الهاتف بمصحف آية آية كامل.
  static const int cacheCapBytes = 256 * 1024 * 1024;

  /// رابط حزمة آيات الشيخ في إصدار المصدر المثبت v1.0.
  static Uri zipUrl(AyahTeacher teacher) => Uri.parse(
        'https://github.com/Dafa-Alla/sudanese-reciters-ayah-by-ayah'
        '/releases/download/v1.0/${teacher.mirrorId}-ayah-mp3.zip',
      );

  /// مفتاح ملف الآية `SSSAAA`؛ الآية 0 بسملة حيث توجد.
  /// يرمي [ArgumentError] لآية غير موجودة قبل أي طلب.
  static String ayahKey(int surahNumber, int ayahNumber) {
    final String fileName = AyahAudioMirror.fileName(surahNumber, ayahNumber);
    return fileName.substring(0, 6);
  }

  /// يجهز فهرس حزمة الشيخ مسبقاً بلا حجب ولا خطأ ظاهر:
  /// ينادى عند فتح لوح المعلّم، وفشله يترك البث الحي كما هو.
  Future<void> warmIndex(AyahTeacher teacher) async {
    try {
      await _index(teacher);
    } on Object {
      // التجهيز المسبق اختياري؛ التشغيل يجرب من جديد أو يرجع للبث.
    }
  }

  /// يجهز ملف آية مسبقاً (الآية التالية أثناء تشغيل
  /// الحالية) بلا حجب ولا خطأ ظاهر.
  Future<void> prefetch(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) async {
    try {
      await ayahFile(teacher, surahNumber, ayahNumber);
    } on Object {
      // التجهيز المسبق اختياري؛ التشغيل يجرب من جديد أو يرجع للبث.
    }
  }

  /// ملف الآية المفرد محلياً جاهزاً للتشغيل: من الذاكرة
  /// المؤقتة إن وجد، وإلا بنطاقه وحده من حزمة المصدر مع
  /// التحقق من حجمه وبصمته قبل حفظه. طلبان لآية واحدة
  /// يتشاركان جلباً واحداً.
  Future<File> ayahFile(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) {
    final String key = ayahKey(surahNumber, ayahNumber);
    final String flightKey = '${teacher.mirrorId}/$key';
    return _inFlight.putIfAbsent(flightKey, () async {
      try {
        return await _ayahFile(teacher, key);
      } finally {
        _inFlight.remove(flightKey)?.ignore();
      }
    });
  }

  Future<File> _ayahFile(AyahTeacher teacher, String key) async {
    final Directory cache = await _cacheDirProvider();
    final Directory dir = Directory(
      '${cache.path}/ayah_zip/${teacher.mirrorId}',
    );
    final File file = File('${dir.path}/$key.mp3');
    if (file.existsSync() && file.lengthSync() > 1024) {
      // مخزن متحقق منه عند جلبه؛ يشغّل فوراً ولو بلا شبكة.
      return file;
    }
    final AyahZipIndex index = await _index(teacher);
    final AyahZipEntry? entry = index.entries[key];
    if (entry == null) {
      throw AyahZipException('لا ملف آية $key في حزمة ${teacher.mirrorId}');
    }
    final Uint8List mp3 = await _fetchEntry(teacher, key, entry);
    if (mp3.length != entry.size || ayahCrc32(mp3) != entry.crc32) {
      throw AyahZipException('بايتات آية $key لا تطابق بصمة الحزمة');
    }
    await dir.create(recursive: true);
    final File temp = File('${file.path}.part');
    await temp.writeAsBytes(mp3, flush: true);
    await temp.rename(file.path);
    unawaited(_prune(cache, keep: file.path));
    return file;
  }

  /// يجلب ترويسة الملف المحلية وبياناته بنطاق واحد غالباً
  /// (الترويسة 30 بايتاً والاسم 16 والحقل الإضافي صفر في
  /// الحزم المفحوصة)، ويتحقق من التوقيع والاسم والطريقة
  /// قبل إرجاع بايتات mp3 وحدها.
  Future<Uint8List> _fetchEntry(
    AyahTeacher teacher,
    String key,
    AyahZipEntry entry,
  ) async {
    final int start = entry.localHeaderOffset;
    // هامش 64 بايتاً لحقل إضافي محتمل؛ إن تجاوزه جلبت
    // البيانات وحدها بنطاقها الدقيق بعد قراءة الترويسة.
    final Uint8List chunk = await _rangeFetcher(
      zipUrl(teacher),
      start,
      start + 30 + 16 + 64 + entry.size - 1,
    );
    if (chunk.length < 30) {
      throw const AyahZipException('ترويسة ملف الآية ناقصة');
    }
    final ByteData view = ByteData.sublistView(chunk);
    if (view.getUint32(0, Endian.little) != 0x04034b50) {
      throw const AyahZipException('توقيع ملف الآية في الحزمة فاسد');
    }
    final int method = view.getUint16(8, Endian.little);
    final int nameLength = view.getUint16(26, Endian.little);
    final int extraLength = view.getUint16(28, Endian.little);
    final int dataStart = 30 + nameLength + extraLength;
    if (method != 0 || dataStart > chunk.length) {
      throw const AyahZipException('ملف الآية ليس مخزناً بلا ضغط');
    }
    final String name = utf8.decode(
      Uint8List.sublistView(chunk, 30, 30 + nameLength),
    );
    if (!name.endsWith('/$key.mp3')) {
      throw AyahZipException('اسم ملف الآية $name لا يطابق $key');
    }
    if (dataStart + entry.size <= chunk.length) {
      return Uint8List.sublistView(chunk, dataStart, dataStart + entry.size);
    }
    return _rangeFetcher(
      zipUrl(teacher),
      start + dataStart,
      start + dataStart + entry.size - 1,
    );
  }

  /// فهرس الحزمة: من الذاكرة، أو مخزناً محلياً متحققاً منه،
  /// أو بجلب ذيل الحزمة مرة واحدة ثم حفظه. الإصدار مثبت
  /// v1.0 فلا يتغير الفهرس تحت المخزن.
  Future<AyahZipIndex> _index(AyahTeacher teacher) async {
    final AyahZipIndex? cached = _indexes[teacher];
    if (cached != null) {
      return cached;
    }
    final Directory cache = await _cacheDirProvider();
    final File indexFile = File(
      '${cache.path}/ayah_zip/${teacher.mirrorId}-index-v1.json',
    );
    try {
      if (indexFile.existsSync()) {
        final AyahZipIndex stored = _decodeIndex(
          await indexFile.readAsString(),
        );
        _indexes[teacher] = stored;
        return stored;
      }
    } on Object {
      // فهرس مخزن فاسد لا يستعمل؛ يجلب من الحزمة ويستبدل.
    }
    final Uri url = zipUrl(teacher);
    final int zipSize = await _sizeFetcher(url);
    final int tailLength = zipSize < 512 * 1024 ? zipSize : 512 * 1024;
    final Uint8List tail = await _rangeFetcher(
      url,
      zipSize - tailLength,
      zipSize - 1,
    );
    final ({AyahZipIndex? index, int cdOffset, int cdSize}) parsed =
        AyahZipIndex.parseTail(tail, zipSize);
    final AyahZipIndex index = parsed.index ??
        AyahZipIndex.parseCentralDirectory(
          await _rangeFetcher(
            url,
            parsed.cdOffset,
            parsed.cdOffset + parsed.cdSize - 1,
          ),
        );
    _indexes[teacher] = index;
    try {
      await indexFile.parent.create(recursive: true);
      await indexFile.writeAsString(_encodeIndex(index), flush: true);
    } on Object {
      // تعذر حفظ الفهرس لا يمنع التشغيل؛ يجلب مرة أخرى عند الحاجة.
    }
    return index;
  }

  String _encodeIndex(AyahZipIndex index) => jsonEncode(<String, Object?>{
        for (final MapEntry<String, AyahZipEntry> entry
            in index.entries.entries)
          entry.key: <int>[
            entry.value.size,
            entry.value.crc32,
            entry.value.localHeaderOffset,
          ],
      });

  AyahZipIndex _decodeIndex(String text) {
    final Object? decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic> ||
        decoded.length != AyahAudioMirror.filesPerTeacher) {
      throw const FormatException('فهرس مخزن لا يطابق 6,348 ملفاً');
    }
    final Map<String, AyahZipEntry> entries = <String, AyahZipEntry>{};
    for (final MapEntry<String, dynamic> entry in decoded.entries) {
      final Object? raw = entry.value;
      if (raw is! List<dynamic> || raw.length != 3) {
        throw const FormatException('مدخل فهرس مخزن فاسد');
      }
      entries[entry.key] = AyahZipEntry(
        size: (raw[0] as num).toInt(),
        crc32: (raw[1] as num).toInt(),
        localHeaderOffset: (raw[2] as num).toInt(),
      );
    }
    return AyahZipIndex(entries);
  }

  /// يحذف أقدم ملفات الآيات عند تجاوز سقف الذاكرة المؤقتة،
  /// مبقياً ملف الآية الجارية. فشله لا يمس التشغيل.
  Future<void> _prune(Directory cache, {required String keep}) async {
    try {
      final Directory root = Directory('${cache.path}/ayah_zip');
      if (!root.existsSync()) {
        return;
      }
      final List<File> files = <File>[];
      int total = 0;
      await for (final FileSystemEntity entity in root.list(recursive: true)) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          files.add(entity);
          total += entity.lengthSync();
        }
      }
      if (total <= cacheCapBytes) {
        return;
      }
      final List<({File file, DateTime modified, int size})> dated =
          <({File file, DateTime modified, int size})>[];
      for (final File file in files) {
        final FileStat stat = file.statSync();
        dated.add((file: file, modified: stat.modified, size: stat.size));
      }
      dated.sort(
        (({File file, DateTime modified, int size}) a,
                ({File file, DateTime modified, int size}) b) =>
            a.modified.compareTo(b.modified),
      );
      for (final ({File file, DateTime modified, int size}) item in dated) {
        if (total <= cacheCapBytes) {
          break;
        }
        if (item.file.path == keep) {
          continue;
        }
        await item.file.delete();
        total -= item.size;
      }
    } on Object {
      // تنظيف الذاكرة المؤقتة لا يوقف تلاوة أبداً.
    }
  }
}

/// تعذر مصدر ملف الآية المفرد؛ البوابة ترجع منه إلى بث
/// مقطع الآية الحي من archive.org فلا يقف الدرس.
class AyahZipException implements Exception {
  const AyahZipException(this.message);

  final String message;

  @override
  String toString() => 'AyahZipException: $message';
}

/// جالب نطاق حقيقي: HTTPS يتبع تحويل GitHub إلى مخزن
/// الإصدار، مهلات محدودة، ولا يقبل إلا 206 بالحجم المطلوب
/// نفسه فلا يقبل الحزمة كلها مكان آية واحدة أبداً.
Future<Uint8List> _fetchRange(Uri url, int start, int end) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'HamishAlMushaf/0.1.0';
  try {
    final HttpClientRequest request =
        await client.getUrl(url).timeout(const Duration(seconds: 15));
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.partialContent) {
      await response.drain<void>();
      throw AyahZipException(
        'مصدر الآية رد ${response.statusCode} لا نطاقاً جزئياً',
      );
    }
    final BytesBuilder builder = BytesBuilder(copy: false);
    await for (final List<int> chunk in response.timeout(
      const Duration(seconds: 30),
    )) {
      builder.add(chunk);
      if (builder.length > end - start + 1) {
        throw const AyahZipException('نطاق الآية تجاوز حجمه المطلوب');
      }
    }
    final Uint8List bytes = builder.takeBytes();
    if (bytes.length != end - start + 1) {
      throw const AyahZipException('نطاق الآية ناقص عن حجمه المطلوب');
    }
    return bytes;
  } finally {
    client.close(force: true);
  }
}

/// حجم الحزمة بطلب HEAD يتبع التحويل، بمهلة محدودة.
Future<int> _fetchSize(Uri url) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..userAgent = 'HamishAlMushaf/0.1.0';
  try {
    final HttpClientRequest request =
        await client.headUrl(url).timeout(const Duration(seconds: 15));
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 15));
    await response.drain<void>();
    final int size = response.contentLength;
    if (response.statusCode != HttpStatus.ok || size <= 0) {
      throw AyahZipException('حجم حزمة الآية غير معروف: $size');
    }
    return size;
  } finally {
    client.close(force: true);
  }
}
