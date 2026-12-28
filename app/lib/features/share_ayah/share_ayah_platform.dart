/// عقد منصة حفظ صورة الآية ومشاركتها وتنفيذه بـ MethodChannel.
///
/// لا توجد في التطبيق قناة أصلية جاهزة لحفظ صورة في ذاكرة الهاتف
/// العامة أو لمشاركتها، فقنوات الصوت والتنزيل الموجودة خاصة
/// بالملفات الصوتية في Music. هذا الملف ينفذ جانب Dart كاملاً
/// ويوثق العقد الدقيق الذي ينفذه كود Kotlin في MainActivity عند
/// الربط (التفاصيل في CONTRACT.md بجانب هذا الملف):
///
/// القناة: `app.hamishalmushaf.quran/share_ayah`
///
/// 1. `saveImage` — الوسائط: `fileName` نص، و`pngBytes` بايتات
///    PNG، و`mimeType` وهو `image/png`. يحفظ الصورة في ذاكرة
///    الهاتف العامة تحت `Pictures/هامش المصحف` عبر MediaStore
///    Images في Android 10 فأحدث بلا إذن تخزين، وعلى الأقدم في
///    المجلد العام نفسه مع مسح وسائط. يرجع خريطة فيها `uri`
///    و`displayPath` و`sizeBytes`.
/// 2. `shareImage` — الوسائط: `fileName` و`pngBytes` و`mimeType`
///    و`chooserTitle` و`text`. يكتب الصورة في ذاكرة التطبيق
///    المؤقتة ويفتح مشاركة أصلية ACTION_SEND بنوع image/png
///    ومعرف FileProvider ونص النسبة مرافقاً. يرجع true عند فتح
///    نافذة اختيار التطبيق.
///
/// أخطاء المنصة تصل PlatformException برموز ثابتة: permission_denied
/// وsave_failed وshare_failed وinvalid_arguments، وتترجم هنا إلى
/// رسائل عربية صادقة تعرض كما هي. غياب التنفيذ الأصلي بعد يظهر
/// MissingPluginException فيترجم إلى رسالة صريحة بأن الحفظ
/// والمشاركة غير متاحين بعد على هذا الجهاز، فلا يدعى نجاح لم يحدث.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// اسم قناة MethodChannel حرفياً كما يجب أن يسجل في Kotlin.
abstract final class ShareAyahChannel {
  /// اسم القناة المشترك بين Dart وKotlin.
  static const String name = 'app.hamishalmushaf.quran/share_ayah';

  /// طريقة حفظ الصورة في ذاكرة الهاتف العامة.
  static const String saveImage = 'saveImage';

  /// طريقة فتح المشاركة الأصلية بالصورة.
  static const String shareImage = 'shareImage';

  /// نوع ملف صورة الآية دائماً.
  static const String pngMimeType = 'image/png';
}

/// نتيجة حفظ صورة الآية في ذاكرة الهاتف العامة.
@immutable
final class ShareAyahSaveResult {
  const ShareAyahSaveResult({
    required this.uri,
    required this.displayPath,
    required this.sizeBytes,
  });

  /// معرف الصورة المحفوظة كما أعادته المنصة، مثل content://...
  final String uri;

  /// موضع الصورة مكتوباً للمستخدم، مثل Pictures/هامش المصحف.
  final String displayPath;

  /// حجم ملف PNG المحفوظ بالبايت.
  final int sizeBytes;
}

/// خطأ حفظ صورة الآية أو مشاركتها برسالة عربية تصلح للعرض كما هي.
final class ShareAyahException implements Exception {
  const ShareAyahException(this.message, {required this.code});

  /// الرسالة العربية الصادقة التي تعرض للمستخدم.
  final String message;

  /// رمز ثابت للتشخيص: permission_denied أو save_failed أو
  /// share_failed أو invalid_arguments أو capture_failed أو
  /// missing_plugin أو unknown.
  final String code;

  @override
  String toString() => 'ShareAyahException($code): $message';
}

/// عقد حفظ صورة الآية ومشاركتها، يحقن في الاختبار بتنفيذ وهمي.
abstract interface class ShareAyahPlatform {
  /// يحفظ بايتات PNG في ذاكرة الهاتف العامة باسم [fileName].
  Future<ShareAyahSaveResult> saveImage({
    required String fileName,
    required Uint8List pngBytes,
  });

  /// يفتح المشاركة الأصلية ببايتات PNG ونص [text] مرافقاً،
  /// ويرجع true عند فتح نافذة اختيار التطبيق.
  Future<bool> shareImage({
    required String fileName,
    required Uint8List pngBytes,
    required String chooserTitle,
    required String text,
  });
}

/// تنفيذ العقد عبر قناة MethodChannel الأصلية الموثقة أعلاه.
final class MethodChannelShareAyahPlatform implements ShareAyahPlatform {
  /// ينشئ التنفيذ بقناته الافتراضية، أو بقناة محقونة للاختبار.
  MethodChannelShareAyahPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(ShareAyahChannel.name);

  final MethodChannel _channel;

  @override
  Future<ShareAyahSaveResult> saveImage({
    required String fileName,
    required Uint8List pngBytes,
  }) {
    _validate(fileName, pngBytes);
    return _guard<ShareAyahSaveResult>(() async {
      final Object? result = await _channel.invokeMethod<Object?>(
        ShareAyahChannel.saveImage,
        <String, Object?>{
          'fileName': fileName,
          'pngBytes': pngBytes,
          'mimeType': ShareAyahChannel.pngMimeType,
        },
      );
      final Map<String, Object?> map = _asMap(result);
      final String uri = _asString(map['uri']);
      if (uri.isEmpty) {
        throw const ShareAyahException(
          'تعذّر حفظ الصورة في ذاكرة الهاتف، حاول مرة أخرى.',
          code: 'save_failed',
        );
      }
      return ShareAyahSaveResult(
        uri: uri,
        displayPath: _asString(map['displayPath']),
        sizeBytes: _asInt(map['sizeBytes']),
      );
    });
  }

  @override
  Future<bool> shareImage({
    required String fileName,
    required Uint8List pngBytes,
    required String chooserTitle,
    required String text,
  }) {
    _validate(fileName, pngBytes);
    return _guard<bool>(() async {
      final bool? opened = await _channel.invokeMethod<bool>(
        ShareAyahChannel.shareImage,
        <String, Object?>{
          'fileName': fileName,
          'pngBytes': pngBytes,
          'mimeType': ShareAyahChannel.pngMimeType,
          'chooserTitle': chooserTitle,
          'text': text,
        },
      );
      return opened ?? false;
    });
  }

  void _validate(String fileName, Uint8List pngBytes) {
    if (fileName.trim().isEmpty || pngBytes.isEmpty) {
      throw const ShareAyahException(
        'الصورة غير جاهزة بعد، حاول مرة أخرى.',
        code: 'invalid_arguments',
      );
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ShareAyahException {
      rethrow;
    } on PlatformException catch (error) {
      throw ShareAyahException(
        _messageForCode(error.code),
        code: error.code,
      );
    } on MissingPluginException {
      throw const ShareAyahException(
        'حفظ الصورة ومشاركتها غير متاحين بعد على هذا الجهاز.',
        code: 'missing_plugin',
      );
    }
  }

  String _messageForCode(String code) {
    return switch (code) {
      'permission_denied' =>
        'لم يمنح الإذن اللازم لحفظ الصورة في ذاكرة الهاتف.',
      'save_failed' => 'تعذّر حفظ الصورة في ذاكرة الهاتف، حاول مرة أخرى.',
      'share_failed' => 'تعذّرت مشاركة الصورة، حاول مرة أخرى.',
      'invalid_arguments' => 'الصورة غير جاهزة بعد، حاول مرة أخرى.',
      _ => 'حدث خطأ غير متوقع، حاول مرة أخرى.',
    };
  }

  Map<String, Object?> _asMap(Object? value) {
    if (value is Map<Object?, Object?>) {
      return value.map(
        (Object? key, Object? entry) =>
            MapEntry<String, Object?>(key.toString(), entry),
      );
    }
    return const <String, Object?>{};
  }

  String _asString(Object? value) => value is String ? value : '';

  int _asInt(Object? value) => value is num ? value.toInt() : 0;
}
