/// نماذج تحديث «هامش المصحف» عبر Google Play وحده.
///
/// بقرار حازم ألغي المحدّث الداخلي المباشر وإذن التثبيت
/// حالياً لكي لا تحصل مشاكل: لا تنزيل APK ذاتياً، ولا
/// مثبت نظام، ولا فحص GitHub للتنزيل، ولا تحديث ذاتي
/// خارج Google Play أبداً. التحديث التلقائي داخل
/// التطبيق يكون بـGoogle Play In-App Updates الرسمي
/// وحده (مرن للبسيط، فوري للكبير)، وكل إصدار كبيراً
/// أو صغيراً ينشر في GitHub أيضاً كما هو، وإشعار
/// Firebase بميزة قادمة يبقى إعلاناً بالميزة وحده.
///
/// إن لم يرفع التطبيق إلى Google Play بعد، أو لم تثبّت
/// هذه النسخة منه، فلا تحديث ذاتياً ويقال ذلك بصدق في
/// الواجهة؛ Play وحده يحسم توفر إصدار أحدث لهذه النسخة.
library;

import 'package:flutter/foundation.dart' show immutable;

/// رقم إصدار دلالي `major.minor.patch` قابل للمقارنة.
/// يستعمل لعرض النسخة المثبتة ولمقارنة إعلان الميزة
/// القادمة بها؛ حسم توفر التحديث نفسه لـGoogle Play.
@immutable
final class AppVersionNumber implements Comparable<AppVersionNumber> {
  const AppVersionNumber(this.major, this.minor, this.patch);

  /// تحليل صارم؛ `null` لأي صيغة غير مفهومة.
  static AppVersionNumber? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    String text = raw.trim();
    if (text.startsWith('v') || text.startsWith('V')) {
      text = text.substring(1);
    }
    text = text.split('+').first.split('-').first;
    final List<String> parts = text.split('.');
    if (parts.length != 3) {
      return null;
    }
    final List<int> numbers = <int>[];
    for (final String part in parts) {
      final int? value = int.tryParse(part);
      if (value == null || value < 0 || part.isEmpty) {
        return null;
      }
      numbers.add(value);
    }
    return AppVersionNumber(numbers[0], numbers[1], numbers[2]);
  }

  final int major;
  final int minor;
  final int patch;

  @override
  int compareTo(AppVersionNumber other) {
    if (major != other.major) {
      return major.compareTo(other.major);
    }
    if (minor != other.minor) {
      return minor.compareTo(other.minor);
    }
    return patch.compareTo(other.patch);
  }

  bool operator >(AppVersionNumber other) => compareTo(other) > 0;
  bool operator <(AppVersionNumber other) => compareTo(other) < 0;
  bool operator >=(AppVersionNumber other) => compareTo(other) >= 0;
  bool operator <=(AppVersionNumber other) => compareTo(other) <= 0;

  @override
  bool operator ==(Object other) =>
      other is AppVersionNumber &&
      major == other.major &&
      minor == other.minor &&
      patch == other.patch;

  @override
  int get hashCode => Object.hash(major, minor, patch);

  @override
  String toString() => '$major.$minor.$patch';
}

/// تصنيف الإصدار كما يعلنه إشعار Firebase بالميزة:
/// البسيط تحديث مرن ينزّل في الخلفية داخل التطبيق،
/// والكبير تحديث فوري بواجهة Play كاملة. بلا تصنيف
/// معلن يعامل بسيطاً مرناً، فلا يحبس المستخدم بلا داعٍ.
enum UpdateKind {
  /// تحديث بسيط: Play مرناً بلا إغلاق التطبيق.
  minor,

  /// ميزة كبيرة: Play فورياً بواجهته الكاملة.
  major,
}

/// تدفق Google Play In-App Updates الرسمي المختار.
enum PlayUpdateFlow {
  /// مرن: ينزّل في الخلفية والمستخدم يواصل استعماله،
  /// ثم يطلب منه إعادة التشغيل عند اكتمال التنزيل.
  flexible,

  /// فوري: واجهة Play كاملة حتى يكتمل التحديث
  /// ويعاد تشغيل التطبيق.
  immediate,
}

/// توفر التحديث كما يحسمه Google Play وحده لهذه النسخة.
enum PlayUpdateAvailability {
  /// إصدار أحدث متاح في Play لهذه النسخة فعلاً.
  available,

  /// لا إصدار أحدث متاحاً في Play لهذه النسخة الآن.
  notAvailable,

  /// تحديث بدأه المستخدم ولم يكتمل بعد؛ يستأنف أو
  /// يكمل من هنا بحسب حالته.
  inProgress,

  /// تعذر حسم Play الآن: التطبيق لم يرفع إليه بعد، أو
  /// هذه النسخة لم تثبّت منه، أو خدمته غير متاحة.
  /// لا يدعى عندها أن النسخة هي الأحدث.
  unknown,
}

/// حالة تثبيت تحديث Play الجاري كما يعلنها Play.
enum PlayInstallStatus {
  unknown,
  pending,
  downloading,
  downloaded,
  installing,
  installed,
  failed,
  canceled,
  requiresUiIntent,
}

/// حالة تحديث Google Play كما قرئت فعلاً من Play،
/// بلا أي مصدر آخر وبلا ادعاء فوق ما أعلنه.
final class PlayUpdateState {
  const PlayUpdateState({
    required this.availability,
    this.availableVersionCode = 0,
    this.updatePriority = 0,
    this.stalenessDays,
    this.flexibleAllowed = false,
    this.immediateAllowed = false,
    this.installStatus = PlayInstallStatus.unknown,
    this.bytesDownloaded = 0,
    this.totalBytesToDownload = 0,
  });

  /// تعذر الحسم؛ الحالة الصادقة قبل رفع Play أو خارجها.
  static const PlayUpdateState unknown = PlayUpdateState(
    availability: PlayUpdateAvailability.unknown,
  );

  final PlayUpdateAvailability availability;

  /// رقم بناء الإصدار المتاح في Play، وصفر إن لم يعلن.
  final int availableVersionCode;

  /// أولوية الإصدار في Play من 0 إلى 5؛ العالية فورية.
  final int updatePriority;

  /// أيام منذ عرف الجهاز بالتحديث، أو `null` إن جهلت.
  final int? stalenessDays;

  /// هل يسمح Play بالتدفق المرن لهذا التحديث؟
  final bool flexibleAllowed;

  /// هل يسمح Play بالتدفق الفوري لهذا التحديث؟
  final bool immediateAllowed;

  /// حالة التثبيت الجاري إن وجد.
  final PlayInstallStatus installStatus;

  /// ما نزّله Play حتى الآن في التدفق المرن.
  final int bytesDownloaded;

  /// حجم تنزيل Play الكلي إن أعلنه، وصفر إن جهل.
  final int totalBytesToDownload;

  bool get updateAvailable => availability == PlayUpdateAvailability.available;

  bool get downloaded => installStatus == PlayInstallStatus.downloaded;

  bool get downloading =>
      installStatus == PlayInstallStatus.downloading ||
      installStatus == PlayInstallStatus.pending;

  /// نسبة تنزيل Play المرن 0..1، وصفر إن جهل الحجم.
  double get downloadFraction => totalBytesToDownload <= 0
      ? 0
      : (bytesDownloaded / totalBytesToDownload).clamp(0, 1);

  /// هل يسمح Play بالتدفق [flow] لهذا التحديث؟
  bool allows(PlayUpdateFlow flow) => switch (flow) {
        PlayUpdateFlow.flexible => flexibleAllowed,
        PlayUpdateFlow.immediate => immediateAllowed,
      };
}

/// إعلان ميزة قادمة وصل بإشعار Firebase على موضوع
/// التحديثات؛ إعلان وحده لا ينزّل ولا يثبّت شيئاً،
/// والتحديث نفسه من Google Play وحده عند توفره فيه.
final class FeatureAnnouncement {
  const FeatureAnnouncement({
    required this.version,
    required this.kind,
    required this.featureAr,
    required this.playUploaded,
  });

  /// إصدار الميزة المعلن، إن فهم رقمه.
  final AppVersionNumber? version;

  /// تصنيف الإصدار: بسيط مرن أو كبير فوري.
  final UpdateKind kind;

  /// اسم الميزة كما يعلن للمستخدم.
  final String featureAr;

  /// هل أعلن الإشعار أن الإصدار رفع إلى Google Play؟
  /// إعلان الإشعار وحده لا يحسم؛ Play يحسم عند الفحص.
  final bool playUploaded;

  /// هل الميزة أحدث فعلاً من النسخة المثبتة [current]؟
  bool isNewerThan(AppVersionNumber current) =>
      version != null && version! > current;
}

/// حصيلة بدء تدفق تحديث Play كما حدثت فعلاً.
enum PlayUpdateOutcome {
  /// قبل المستخدم تدفق Play وبدأ؛ المرن يكمل في
  /// الخلفية، والفوري بواجهة Play حتى يعاد التشغيل.
  started,

  /// ألغى المستخدم تدفق Play أو رفضه؛ لا شيء تغير.
  cancelled,

  /// لا إصدار أحدث في Play الآن، فلم يبدأ شيء.
  notAvailable,

  /// Play لا يسمح بهذا التدفق لهذا التحديث الآن.
  notAllowed,

  /// تعذر بدء تدفق Play الآن؛ لا تحديث ذاتي بديلاً.
  failed,
}

/// نتيجة بدء تدفق Play مع التدفق الفعلي وسبب بسيط.
final class PlayUpdateStartResult {
  const PlayUpdateStartResult(
    this.outcome, {
    this.flow,
    this.messageAr = '',
  });

  final PlayUpdateOutcome outcome;

  /// التدفق الذي بدأ أو حاول فعلاً، إن عرف.
  final PlayUpdateFlow? flow;

  /// سبب بسيط صادق يعرض عند التعذر.
  final String messageAr;
}

/// حجم مقروء بالعربية البسيطة لعرض تقدم تنزيل Play.
String formatUpdateSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes بايت';
  }
  final double kb = bytes / 1024;
  if (kb < 1024) {
    return '${kb.toStringAsFixed(0)} كيلوبايت';
  }
  final double mb = kb / 1024;
  return '${mb.toStringAsFixed(1)} ميجابايت';
}
