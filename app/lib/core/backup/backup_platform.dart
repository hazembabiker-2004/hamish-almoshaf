/// عقد ملفات النسخة الاحتياطية في ذاكرة الهاتف العامة.
///
/// الملفات تعيش في `Download/هامش المصحف` ظاهرة في تطبيق
/// الملفات وتبقى بعد حذف التطبيق، مثل التلاوات المنزلة في
/// `Music/هامش المصحف`. التنفيذ الأصلي Kotlin خارج حدود هذه
/// الشريحة؛ العقد الدقيق له في README.md بجانب هذا الملف،
/// وجانب Dart هنا كامل ومختبر بمحاكاة القناة. حتى يصل التنفيذ
/// الأصلي، كل نداء يرمي [BackupPlatformException] برمز
/// `not_implemented` ورسالة صادقة، ولا يدّعي نجاحاً لم يحدث.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// خطأ تخزين ملف النسخة برسالة عربية تصلح للعرض كما هي.
@immutable
final class BackupPlatformException implements Exception {
  const BackupPlatformException(this.message, {required this.code});

  final String message;

  /// رمز ثابت: `not_implemented` أو رمز المنصة كما جاء.
  final String code;

  @override
  String toString() => 'BackupPlatformException($code): $message';
}

/// ملف نسخة محفوظ في الذاكرة العامة كما يعرفه النظام.
@immutable
final class BackupStoredFile {
  const BackupStoredFile({
    required this.id,
    required this.displayName,
    required this.sizeBytes,
    this.modifiedAtMs,
  });

  /// معرف النظام للملف، يعاد كما هو لقراءته؛ لا يفسر في Dart.
  final String id;

  /// اسم العرض، مثل `hamish-backup-20261228-162532.json`.
  final String displayName;

  final int sizeBytes;

  /// وقت آخر تعديل بالملي ثانية إن أعطاه النظام.
  final int? modifiedAtMs;

  @override
  bool operator ==(Object other) =>
      other is BackupStoredFile &&
      other.id == id &&
      other.displayName == displayName &&
      other.sizeBytes == sizeBytes &&
      other.modifiedAtMs == modifiedAtMs;

  @override
  int get hashCode => Object.hash(id, displayName, sizeBytes, modifiedAtMs);
}

/// ملف اختاره المستخدم بنفسه من منتقي ملفات النظام،
/// لنسخة جاءت من هاتف آخر أو مكان آخر.
@immutable
final class BackupPickedFile {
  const BackupPickedFile({required this.displayName, required this.bytes});

  final String displayName;
  final Uint8List bytes;
}

/// واجهة تخزين ملفات النسخة في الذاكرة العامة.
abstract interface class BackupFileStore {
  /// يكتب [bytes] باسم [fileName] في مجلد النسخ العام،
  /// ويعيد وصف الملف المحفوظ فعلاً.
  Future<BackupStoredFile> writeBackup({
    required String fileName,
    required Uint8List bytes,
  });

  /// ملفات النسخ الموجودة في المجلد العام، الأحدث أولاً.
  Future<List<BackupStoredFile>> listBackups();

  /// بايتات ملف محفوظ بمعرفه من [listBackups].
  Future<Uint8List> readBackup(String id);

  /// يفتح منتقي ملفات النظام ليختار المستخدم نسخة من أي
  /// مكان؛ فارغ إن ألغى الاختيار.
  Future<BackupPickedFile?> pickBackup();
}

/// تنفيذ القناة الأصلية `app.hamishalmushaf.quran/backup`.
final class MethodChannelBackupFileStore implements BackupFileStore {
  MethodChannelBackupFileStore({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// اسم القناة حرفياً كما في عقد Kotlin.
  static const String channelName = 'app.hamishalmushaf.quran/backup';

  /// مجلد النسخ داخل Download العام.
  static const String folderName = 'هامش المصحف';

  final MethodChannel _channel;

  @override
  Future<BackupStoredFile> writeBackup({
    required String fileName,
    required Uint8List bytes,
  }) async {
    final Object? result = await _invoke<Object?>(
      'writeBackup',
      <String, Object?>{'fileName': fileName, 'bytes': bytes},
    );
    return _storedFileOf(result);
  }

  @override
  Future<List<BackupStoredFile>> listBackups() async {
    final Object? result = await _invoke<Object?>('listBackups');
    if (result is! List) {
      throw const BackupPlatformException(
        'تعذّرت قراءة قائمة النسخ المحفوظة.',
        code: 'invalid_platform_result',
      );
    }
    final List<BackupStoredFile> files = <BackupStoredFile>[
      for (final Object? item in result) _storedFileOf(item),
    ];
    files.sort((BackupStoredFile a, BackupStoredFile b) {
      final int byTime = (b.modifiedAtMs ?? 0).compareTo(a.modifiedAtMs ?? 0);
      return byTime != 0 ? byTime : b.displayName.compareTo(a.displayName);
    });
    return List<BackupStoredFile>.unmodifiable(files);
  }

  @override
  Future<Uint8List> readBackup(String id) async {
    final Object? result = await _invoke<Object?>(
      'readBackup',
      <String, Object?>{'id': id},
    );
    if (result is Uint8List) {
      return result;
    }
    throw const BackupPlatformException(
      'تعذّرت قراءة ملف النسخة المختار.',
      code: 'invalid_platform_result',
    );
  }

  @override
  Future<BackupPickedFile?> pickBackup() async {
    final Object? result = await _invoke<Object?>('pickBackup');
    if (result == null) {
      return null;
    }
    final Map<String, Object?> map = _mapOf(result);
    final Object? name = map['displayName'];
    final Object? bytes = map['bytes'];
    if (name is! String || name.isEmpty || bytes is! Uint8List) {
      throw const BackupPlatformException(
        'تعذّرت قراءة ملف النسخة المختار.',
        code: 'invalid_platform_result',
      );
    }
    return BackupPickedFile(displayName: name, bytes: bytes);
  }

  Future<T?> _invoke<T>(
    String method, [
    Map<String, Object?>? arguments,
  ]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      throw const BackupPlatformException(
        'حفظ النسخة في ذاكرة الهاتف العامة لم يكتمل ربطه '
        'في هذه النسخة بعد، فلم يحفظ شيء.',
        code: 'not_implemented',
      );
    } on PlatformException catch (error) {
      throw BackupPlatformException(
        error.message ?? 'تعذّر الوصول إلى ذاكرة الهاتف العامة.',
        code: error.code,
      );
    }
  }

  BackupStoredFile _storedFileOf(Object? raw) {
    final Map<String, Object?> map = _mapOf(raw);
    final Object? id = map['id'];
    final Object? name = map['displayName'];
    final Object? size = map['sizeBytes'];
    final Object? modified = map['modifiedAtMs'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        name.isEmpty ||
        size is! int ||
        size < 0 ||
        (modified != null && modified is! int)) {
      throw const BackupPlatformException(
        'وصف ملف النسخة من النظام غير سليم.',
        code: 'invalid_platform_result',
      );
    }
    return BackupStoredFile(
      id: id,
      displayName: name,
      sizeBytes: size,
      modifiedAtMs: modified as int?,
    );
  }

  Map<String, Object?> _mapOf(Object? raw) {
    if (raw is Map) {
      return <String, Object?>{
        for (final MapEntry<Object?, Object?> entry in raw.entries)
          if (entry.key is String) entry.key! as String: entry.value,
      };
    }
    throw const BackupPlatformException(
      'رد النظام عن ملف النسخة غير سليم.',
      code: 'invalid_platform_result',
    );
  }
}

/// مخزن في الذاكرة للاختبارات والمعاينة، يحاكي المجلد العام
/// بلا قرص؛ لا يستعمل في التطبيق.
final class InMemoryBackupFileStore implements BackupFileStore {
  InMemoryBackupFileStore([Map<String, Uint8List>? initial])
      : _files = <String, Uint8List>{...?initial};

  final Map<String, Uint8List> _files;
  int _counter = 0;

  /// ملف سيعيده [pickBackup]، وفارغ يعني إلغاء الاختيار.
  BackupPickedFile? pickedFile;

  @override
  Future<BackupStoredFile> writeBackup({
    required String fileName,
    required Uint8List bytes,
  }) async {
    _counter++;
    final String id = 'memory-$_counter';
    _files[id] = Uint8List.fromList(bytes);
    _names[id] = fileName;
    return BackupStoredFile(
      id: id,
      displayName: fileName,
      sizeBytes: bytes.length,
      modifiedAtMs: _counter,
    );
  }

  final Map<String, String> _names = <String, String>{};

  @override
  Future<List<BackupStoredFile>> listBackups() async {
    final List<BackupStoredFile> files = <BackupStoredFile>[
      for (final MapEntry<String, Uint8List> entry in _files.entries)
        BackupStoredFile(
          id: entry.key,
          displayName: _names[entry.key] ?? entry.key,
          sizeBytes: entry.value.length,
          modifiedAtMs: int.tryParse(entry.key.split('-').last),
        ),
    ];
    files.sort(
      (BackupStoredFile a, BackupStoredFile b) =>
          (b.modifiedAtMs ?? 0).compareTo(a.modifiedAtMs ?? 0),
    );
    return List<BackupStoredFile>.unmodifiable(files);
  }

  @override
  Future<Uint8List> readBackup(String id) async {
    final Uint8List? bytes = _files[id];
    if (bytes == null) {
      throw const BackupPlatformException(
        'ملف النسخة غير موجود.',
        code: 'not_found',
      );
    }
    return Uint8List.fromList(bytes);
  }

  @override
  Future<BackupPickedFile?> pickBackup() async => pickedFile;
}
