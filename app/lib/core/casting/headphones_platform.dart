/// عقد السماعات ومخرج الصوت بين Dart وأندرويد الأصلي في
/// «هامش المصحف»، وحدوده الصادقة.
///
/// ما يعمل أصلاً بلا هذه القناة: أزرار إيربودز وسماعات
/// بلوتوث (ضغطة للتشغيل والإيقاف، وضغطتان للتالي بحسب
/// السماعة) تصل من أندرويد إلى جلسة وسائط المشغل الواحد
/// فتتحكم بالتلاوة، وحجم الصوت بأزرار الهاتف والسماعة.
///
/// ما تحتاجه هذه القناة من الأصلي حتى يظهر في قسم الأجهزة:
/// قراءة مخرج الصوت الحالي واسمه وحجم صوت الوسائط وضبطه
/// وفتح إعدادات بلوتوث. عقدها الكامل للمنفذ الأصلي:
///
/// - القناة: `app.hamishalmushaf.quran/casting`
/// - `getHeadphoneStatus` بلا وسائط، يعيد خريطة:
///   `connected` منطقي، `name` نص اسم السماعة كما يعرفه
///   أندرويد أو فارغ، `kindLabel` نص عربي لنوع المخرج،
///   `volumeFraction` عدد بين صفر وواحد من حجم STREAM_MUSIC
///   الحالي على أقصاه، `muted` منطقي، `batteryPercent`
///   عدد أو غائب إن لم تعلنه السماعة، `note` نص عربي.
///   المصدر الأصلي المتوقع: AudioManager.getDevices
///   لمخارج TYPE_BLUETOOTH_A2DP وTYPE_BLE_HEADSET
///   وTYPE_WIRED_HEADSET وTYPE_USB_HEADSET، واسم جهاز
///   بلوتوث يحتاج إذن BLUETOOTH_CONNECT من أندرويد 12
///   فبلا منحه يبقى الاسم فارغاً بصدق ولا يطلب إذن جديد
///   من هذه الشريحة.
/// - `setMediaVolume` بوسائط `{fraction: عدد}` يضبط حجم
///   STREAM_MUSIC ويرجع منطقياً بنجاح الضبط.
/// - `adjustMediaVolume` بوسائط `{steps: عدد صحيح}` يرفع
///   أو يخفض خطوات نظامية واحدة ويرجع منطقياً.
/// - `openBluetoothSettings` يفتح صفحة بلوتوث النظام
///   (Settings.ACTION_BLUETOOTH_SETTINGS) ويرجع منطقياً؛
///   الاقتران والتبديل بين السماعات هناك بيد المستخدم،
///   فلا اقتران من داخل التطبيق يدعى.
///
/// - `acquireMulticastLock` و`releaseMulticastLock` لقفل
///   بث Wi-Fi المتعدد أثناء الاكتشاف والبث وحدهما.
/// - `mediaStoreInfo {uri}` يعيد `{sizeBytes, mimeType}`،
///   و`readMediaStoreChunk {uri, offset, length}` يعيد
///   بايتات القطعة، لبث ملف منزّل من MediaStore إلى
///   الشاشة الأخرى وDLNA بلا نسخ الملف ولا إذن جديد.
///
/// القناة مسجلة أصلياً في MainActivity محروسة بعد أول إطار
/// كغيرها؛ وإن تعذرت على جهاز ما يرجع كل نداء هنا بحالة
/// «الجسر غير متاح» مكتوبة بصدق في الواجهة، ولا زر وهمي يعمل.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/casting/casting_models.dart';

/// واجهة السماعات التي يستهلكها متحكم الأجهزة، وتستبدل
/// بمحاكاة في الاختبارات.
abstract interface class HeadphonesPlatform {
  /// حالة السماعة ومخرج الصوت الآن.
  Future<HeadphoneStatus> status();

  /// ضبط حجم صوت الوسائط إلى نسبة بين صفر وواحد.
  Future<bool> setVolume(double fraction);

  /// رفع حجم الصوت أو خفضه خطوات نظامية؛ السالب خفض.
  Future<bool> adjustVolume(int steps);

  /// فتح صفحة بلوتوث في إعدادات أندرويد للاقتران والتبديل.
  Future<bool> openBluetoothSettings();

  /// إمساك قفل البث المتعدد Wi-Fi أثناء الاكتشاف والبث،
  /// فبعض الهواتف ترشح حزم SSDP وmDNS بدونه. يحرر عند
  /// إيقاف البث وانتهاء الاكتشاف.
  Future<bool> acquireMulticastLock();

  /// تحرير قفل البث المتعدد.
  Future<bool> releaseMulticastLock();

  /// معلومات ملف MediaStore: الحجم ونوع MIME، أو `null`.
  Future<({int sizeBytes, String mimeType})?> mediaStoreInfo(String uri);

  /// قراءة قطعة من ملف MediaStore عند إزاحة، لبثه نطاقياً
  /// إلى الشاشة الأخرى أو جهاز DLNA. `null` عند التعذر.
  Future<Uint8List?> readMediaStoreChunk(
    String uri, {
    required int offset,
    required int length,
  });
}

/// تنفيذ العقد عبر MethodChannel الأصلي، بغياب صادق عند
/// عدم تسجيل القناة بعد.
final class MethodChannelHeadphonesPlatform implements HeadphonesPlatform {
  MethodChannelHeadphonesPlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// اسم القناة الأصلية كما يسجلها المنفذ الأصلي حرفياً.
  static const String channelName = 'app.hamishalmushaf.quran/casting';

  final MethodChannel _channel;

  @override
  Future<HeadphoneStatus> status() async {
    try {
      final Map<Object?, Object?>? reply =
          await _channel.invokeMapMethod<Object?, Object?>(
        'getHeadphoneStatus',
      );
      if (reply == null) {
        return HeadphoneStatus.bridgeUnavailable();
      }
      return HeadphoneStatus.fromChannelMap(reply);
    } on MissingPluginException {
      return HeadphoneStatus.bridgeUnavailable();
    } on PlatformException {
      return HeadphoneStatus.bridgeUnavailable();
    }
  }

  @override
  Future<bool> setVolume(double fraction) async {
    return _invokeBool('setMediaVolume', <String, Object?>{
      'fraction': fraction.clamp(0, 1).toDouble(),
    });
  }

  @override
  Future<bool> adjustVolume(int steps) async {
    return _invokeBool('adjustMediaVolume', <String, Object?>{
      'steps': steps,
    });
  }

  @override
  Future<bool> openBluetoothSettings() async {
    return _invokeBool('openBluetoothSettings', null);
  }

  @override
  Future<bool> acquireMulticastLock() {
    return _invokeBool('acquireMulticastLock', null);
  }

  @override
  Future<bool> releaseMulticastLock() {
    return _invokeBool('releaseMulticastLock', null);
  }

  @override
  Future<({int sizeBytes, String mimeType})?> mediaStoreInfo(
    String uri,
  ) async {
    try {
      final Map<Object?, Object?>? reply =
          await _channel.invokeMapMethod<Object?, Object?>(
        'mediaStoreInfo',
        <String, Object?>{'uri': uri},
      );
      final Object? size = reply?['sizeBytes'];
      if (size is! num || size < 0) {
        return null;
      }
      final Object? mime = reply?['mimeType'];
      return (
        sizeBytes: size.toInt(),
        mimeType: mime is String && mime.isNotEmpty ? mime : 'audio/mpeg',
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Uint8List?> readMediaStoreChunk(
    String uri, {
    required int offset,
    required int length,
  }) async {
    try {
      return await _channel.invokeMethod<Uint8List>(
        'readMediaStoreChunk',
        <String, Object?>{'uri': uri, 'offset': offset, 'length': length},
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> _invokeBool(String method, Map<String, Object?>? args) async {
    try {
      final bool? reply = await _channel.invokeMethod<bool>(method, args);
      return reply ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
