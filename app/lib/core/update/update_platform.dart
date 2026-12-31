/// عقد منصة التحديث الأصلي: معلومات المثبت، وإذن
/// التثبيت من هذا التطبيق، وفتح مثبت نظام Android بعد
/// تحقق الأصلي من الحزمة ورقم البناء وتوقيع الشهادة.
///
/// التنفيذ في Kotlin:
/// android/.../quran/update/AppUpdateChannelHandler.kt
/// لا تثبيت صامتاً أبداً؛ مثبت النظام يعرض التحديث
/// والمستخدم وحده يؤكد أو يلغي.
library;

import 'package:flutter/services.dart';

/// معلومات النسخة المثبتة فعلاً كما يقرؤها النظام.
final class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionName,
    required this.versionCode,
    required this.packageName,
    this.signingSha256,
  });

  final String versionName;
  final int versionCode;
  final String packageName;

  /// بصمة شهادة توقيع المثبت SHA-256 إن قرئت.
  final String? signingSha256;
}

/// حصيلة طلب التثبيت كما حدثت فعلاً.
enum UpdateInstallOutcome {
  /// فتح مثبت النظام؛ تأكيد المستخدم عنده.
  installerOpened,

  /// إذن «تثبيت تطبيقات غير معروفة» لهذا التطبيق
  /// غير ممنوح بعد؛ تفتح صفحته في إعدادات النظام
  /// بضغط المستخدم وحده.
  installPermissionNeeded,

  /// الملف ليس حزمة هذا التطبيق أو ليس أحدث أو توقيعه
  /// لا يطابق المثبت؛ رفض قبل فتح المثبت أصلاً.
  rejected,

  /// تعذر فتح المثبت لسبب آخر في النظام.
  failed,
}

/// نتيجة طلب التثبيت مع سبب بسيط عند الرفض أو الفشل.
final class UpdateInstallResult {
  const UpdateInstallResult(this.outcome, {this.messageAr = ''});

  final UpdateInstallOutcome outcome;
  final String messageAr;
}

/// منصة التحديث عبر MethodChannel الأصلي.
final class AppUpdatePlatform {
  AppUpdatePlatform({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// اسم القناة حرفياً كما في Kotlin.
  static const String channelName = 'app.hamishalmushaf.quran/app_update';

  final MethodChannel _channel;

  /// معلومات المثبت، أو `null` عند غياب القناة في بناء
  /// أو تعذر القراءة؛ عندها يستعمل إصدار pubspec المعلن.
  Future<InstalledAppInfo?> installedInfo() async {
    try {
      final Map<Object?, Object?>? map =
          await _channel.invokeMapMethod<Object?, Object?>('installedInfo');
      if (map == null) {
        return null;
      }
      String text(String key) {
        final Object? value = map[key];
        return value is String ? value : '';
      }

      final Object? code = map['versionCode'];
      final String signing = text('signingSha256');
      return InstalledAppInfo(
        versionName: text('versionName'),
        versionCode: code is int ? code : 0,
        packageName: text('packageName'),
        signingSha256: signing.isEmpty ? null : signing,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// مجلد التحديثات الخاص الذي يقبله الأصلي وحده
  /// لملف التثبيت، أو `null` عند غياب القناة.
  Future<String?> updatesDirectory() async {
    try {
      return await _channel.invokeMethod<String>('updatesDirectory');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// هل يسمح النظام لهذا التطبيق بطلب التثبيت؟
  /// قبل Android 8 لا إذن خاصاً أصلاً فيعيد `true`.
  Future<bool> canRequestInstalls() async {
    try {
      return await _channel.invokeMethod<bool>('canRequestInstalls') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// يفتح صفحة إذن التثبيت لهذا التطبيق في إعدادات
  /// النظام، بضغط المستخدم وحده لا تلقائياً أبداً.
  Future<bool> openInstallPermissionSettings() async {
    try {
      return await _channel.invokeMethod<bool>(
            'openInstallPermissionSettings',
          ) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// يتحقق الأصلي من الملف المنزّل (حزمة هذا التطبيق،
  /// رقم بناء أعلى من المثبت، توقيع مطابق للمثبت) ثم
  /// يفتح مثبت النظام عليه. لا يثبّت شيئاً بنفسه.
  Future<UpdateInstallResult> installApk(String filePath) async {
    try {
      final Map<Object?, Object?>? map =
          await _channel.invokeMapMethod<Object?, Object?>(
        'installApk',
        <String, Object?>{'path': filePath},
      );
      final Object? rawOutcome = map?['outcome'];
      final Object? rawMessage = map?['message'];
      final String outcome = rawOutcome is String ? rawOutcome : 'failed';
      final String message = rawMessage is String ? rawMessage : '';
      return UpdateInstallResult(
        switch (outcome) {
          'installerOpened' => UpdateInstallOutcome.installerOpened,
          'installPermissionNeeded' =>
            UpdateInstallOutcome.installPermissionNeeded,
          'rejected' => UpdateInstallOutcome.rejected,
          _ => UpdateInstallOutcome.failed,
        },
        messageAr: message,
      );
    } on MissingPluginException {
      return const UpdateInstallResult(
        UpdateInstallOutcome.failed,
        messageAr: 'التثبيت من داخل التطبيق غير متاح في هذا البناء.',
      );
    } on PlatformException {
      return const UpdateInstallResult(
        UpdateInstallOutcome.failed,
        messageAr: 'تعذر فتح مثبت النظام الآن. حاول مرة أخرى.',
      );
    }
  }
}
