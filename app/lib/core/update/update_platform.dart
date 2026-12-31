/// عقد منصة تحديث Google Play الأصلي: معلومات النسخة
/// المثبتة ومصدر تثبيتها، وفحص Play In-App Updates
/// الرسمي، وبدء تدفقه المرن أو الفوري، وإكمال المرن
/// بعد تنزيله، وإعلان الميزة القادمة من Firebase.
///
/// التنفيذ في Kotlin:
/// android/.../quran/update/AppUpdateChannelHandler.kt
/// لا تنزيل APK ولا مثبت نظام ولا إذن تثبيت هنا أبداً؛
/// التنزيل والتثبيت عند Google Play وحده داخل التطبيق.
library;

import 'package:flutter/services.dart';
import 'package:hamish_almushaf/core/update/update_models.dart';

/// معلومات النسخة المثبتة فعلاً كما يقرؤها النظام.
final class InstalledAppInfo {
  const InstalledAppInfo({
    required this.versionName,
    required this.versionCode,
    required this.packageName,
    this.installerPackage = '',
  });

  final String versionName;
  final int versionCode;
  final String packageName;

  /// حزمة المثبّت الذي جاءت منه هذه النسخة، إن عرفت.
  final String installerPackage;

  /// هل ثبّتت هذه النسخة من Google Play فعلاً؟ تدفق
  /// Play In-App Updates يعمل لنسخ Play وحدها، فغيرها
  /// يقال له ذلك بصدق ولا يوعد بتحديث تلقائي.
  bool get installedFromPlay => installerPackage == 'com.android.vending';
}

/// منصة تحديث Google Play عبر MethodChannel الأصلي.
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
      return InstalledAppInfo(
        versionName: text('versionName'),
        versionCode: code is int ? code : 0,
        packageName: text('packageName'),
        installerPackage: text('installerPackage'),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// يلغي أي فحص خلفي ذاتي مجدول من بناء سابق (فحص
  /// GitHub الدوري الملغي بقرار حازم) حتى لا يبقى يعمل
  /// بعد هذا البناء. يستدعى عند فتح التطبيق، وتعذره
  /// صامت ولا يكسر شيئاً.
  Future<bool> cancelLegacySelfUpdate() async {
    try {
      return await _channel.invokeMethod<bool>('cancelLegacySelfUpdate') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// يفحص Google Play وحده عن إصدار أحدث لهذه النسخة
  /// وحالة تحديث جارٍ إن وجد. قبل رفع التطبيق إلى Play
  /// أو لنسخة لم تثبّت منه يعيد حالة غير محسومة بصدق،
  /// فلا يدعى أن النسخة هي الأحدث ولا يفحص مصدر آخر.
  Future<PlayUpdateState> checkPlayUpdate() async {
    try {
      final Map<Object?, Object?>? map =
          await _channel.invokeMapMethod<Object?, Object?>('checkPlayUpdate');
      if (map == null) {
        return PlayUpdateState.unknown;
      }
      int number(String key) {
        final Object? value = map[key];
        return value is int ? value : 0;
      }

      final int staleness = number('stalenessDays');
      return PlayUpdateState(
        availability: switch (map['availability']) {
          'available' => PlayUpdateAvailability.available,
          'notAvailable' => PlayUpdateAvailability.notAvailable,
          'inProgress' => PlayUpdateAvailability.inProgress,
          _ => PlayUpdateAvailability.unknown,
        },
        availableVersionCode: number('availableVersionCode'),
        updatePriority: number('updatePriority'),
        stalenessDays: staleness < 0 ? null : staleness,
        flexibleAllowed: map['flexibleAllowed'] == true,
        immediateAllowed: map['immediateAllowed'] == true,
        installStatus: switch (map['installStatus']) {
          'pending' => PlayInstallStatus.pending,
          'downloading' => PlayInstallStatus.downloading,
          'downloaded' => PlayInstallStatus.downloaded,
          'installing' => PlayInstallStatus.installing,
          'installed' => PlayInstallStatus.installed,
          'failed' => PlayInstallStatus.failed,
          'canceled' => PlayInstallStatus.canceled,
          'requiresUiIntent' => PlayInstallStatus.requiresUiIntent,
          _ => PlayInstallStatus.unknown,
        },
        bytesDownloaded: number('bytesDownloaded'),
        totalBytesToDownload: number('totalBytesToDownload'),
      );
    } on MissingPluginException {
      return PlayUpdateState.unknown;
    } on PlatformException {
      return PlayUpdateState.unknown;
    }
  }

  /// يبدأ تدفق Google Play الرسمي [flow] داخل التطبيق:
  /// المرن ينزّل في الخلفية بمواصلة الاستعمال، والفوري
  /// بواجهة Play الكاملة. الأصلي يعيد فحص Play لحظتها
  /// لأن كل معلومة تحديث تستعمل مرة واحدة، ولا يبدأ
  /// تدفقاً لا يسمح به Play لهذا التحديث.
  Future<PlayUpdateStartResult> startPlayUpdate(PlayUpdateFlow flow) async {
    try {
      final Map<Object?, Object?>? map =
          await _channel.invokeMapMethod<Object?, Object?>(
        'startPlayUpdate',
        <String, Object?>{'flow': flow.name},
      );
      final Object? rawMessage = map?['message'];
      return PlayUpdateStartResult(
        switch (map?['outcome']) {
          'started' => PlayUpdateOutcome.started,
          'cancelled' => PlayUpdateOutcome.cancelled,
          'notAvailable' => PlayUpdateOutcome.notAvailable,
          'notAllowed' => PlayUpdateOutcome.notAllowed,
          _ => PlayUpdateOutcome.failed,
        },
        flow: switch (map?['flow']) {
          'flexible' => PlayUpdateFlow.flexible,
          'immediate' => PlayUpdateFlow.immediate,
          _ => flow,
        },
        messageAr: rawMessage is String ? rawMessage : '',
      );
    } on MissingPluginException {
      return PlayUpdateStartResult(
        PlayUpdateOutcome.failed,
        flow: flow,
        messageAr: 'تحديث Google Play غير متاح في هذا البناء.',
      );
    } on PlatformException {
      return PlayUpdateStartResult(
        PlayUpdateOutcome.failed,
        flow: flow,
        messageAr: 'تعذر بدء تحديث Google Play الآن. حاول مرة أخرى.',
      );
    }
  }

  /// يكمل تحديث Play المرن بعد اكتمال تنزيله: يعيد
  /// Play تشغيل التطبيق ويثبّت الإصدار الجديد. لا
  /// يستدعى إلا بضغط المستخدم بعد إعلانه الجاهزية.
  Future<bool> completePlayUpdate() async {
    try {
      return await _channel.invokeMethod<bool>('completePlayUpdate') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// أحدث إعلان ميزة قادمة وصل بإشعار Firebase وحفظه
  /// الأصلي، أو `null` إن لم يصل إعلان. إعلان وحده:
  /// لا ينزّل ولا يثبّت، والتحديث من Google Play وحده.
  Future<FeatureAnnouncement?> featureAnnouncement() async {
    try {
      final Map<Object?, Object?>? map = await _channel
          .invokeMapMethod<Object?, Object?>('featureAnnouncement');
      if (map == null) {
        return null;
      }
      final Object? rawVersion = map['version'];
      final Object? rawFeature = map['featureAr'];
      final String feature = rawFeature is String ? rawFeature.trim() : '';
      final AppVersionNumber? version =
          AppVersionNumber.tryParse(rawVersion is String ? rawVersion : null);
      if (feature.isEmpty && version == null) {
        return null;
      }
      return FeatureAnnouncement(
        version: version,
        kind: map['kind'] == 'major' ? UpdateKind.major : UpdateKind.minor,
        featureAr: feature,
        playUploaded: map['playUploaded'] == true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
