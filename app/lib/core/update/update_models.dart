/// نماذج تحديث «هامش المصحف» داخل التطبيق نفسه.
///
/// المصدر الرسمي الوحيد إصدارات المستودع العام نفسه الذي
/// تنشر منه النسخ الدائمة (GitHub Releases)، لكن المستخدم
/// لا يفتح GitHub ولا Google Play أبداً: الفحص والتنزيل
/// والتثبيت كلها داخل التطبيق، والتثبيت الأخير بمثبت
/// نظام Android وبإذن المستخدم وحده. لا يقبل إلا إصدار
/// أحدث فعلاً من المثبت، وملف APK واحد محدد، وبصمة
/// SHA-256 إن أعلنها المصدر، ثم يتحقق الأصلي قبل فتح
/// المثبت من اسم الحزمة ورقم البناء وتوقيع الشهادة
/// مطابقاً للمثبت حالياً.
library;

import 'package:flutter/foundation.dart' show immutable;

/// تفعيل التحديث الذاتي داخل التطبيق. نسخة Google Play
/// إن بنيت لاحقاً تبنى بهذا `false` لأن سياسة Play تمنع
/// التحديث الذاتي خارجها؛ نسخة الإصدارات الرسمية `true`.
const bool kInAppUpdateEnabled = true;

/// المستودع الرسمي الذي تنشر منه إصدارات التطبيق.
const String kUpdateRepository = 'hazembabiker-2004/hamish-almoshaf';

/// رابط فحص أحدث إصدار رسمي من واجهة GitHub العامة.
Uri get latestReleaseApiUri => Uri.https(
      'api.github.com',
      '/repos/$kUpdateRepository/releases/latest',
    );

/// مضيفات التنزيل المسموحة وحدها: واجهة GitHub ورابط
/// أصل الإصدار وتحويلاته الرسمية. أي مضيف آخر يرفض
/// ولو جاء في رد، فلا ينزّل التطبيق من مصدر مجهول.
const Set<String> kUpdateAllowedHosts = <String>{
  'api.github.com',
  'github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
};

/// هل الرابط HTTPS ومن مضيف رسمي مسموح؟
bool isAllowedUpdateUri(Uri uri) =>
    uri.scheme == 'https' && kUpdateAllowedHosts.contains(uri.host);

/// رقم إصدار دلالي `major.minor.patch` قابل للمقارنة.
/// يقبل وسم `v0.3.3` ورقم بناء `0.3.3+23` ويتجاهلهما
/// في المقارنة؛ رقم البناء يحسمه الأصلي من الحزمة نفسها.
@immutable
final class AppVersionNumber implements Comparable<AppVersionNumber> {
  const AppVersionNumber(this.major, this.minor, this.patch);

  /// تحليل صارم؛ `null` لأي صيغة غير مفهومة فلا تحديث.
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

/// أصل APK واحد في إصدار رسمي، ببصمته إن أعلنت.
final class UpdateAsset {
  const UpdateAsset({
    required this.name,
    required this.downloadUri,
    required this.sizeBytes,
    this.sha256,
  });

  final String name;
  final Uri downloadUri;
  final int sizeBytes;

  /// بصمة SHA-256 المعلنة من GitHub بصيغة سداسية صغيرة،
  /// أو `null` إن لم يعلنها المصدر؛ عندها يبقى تحقق
  /// التوقيع والحزمة ورقم البناء في الأصلي قبل التثبيت.
  final String? sha256;
}

/// أحدث إصدار رسمي منشور، جاهز للعرض والتنزيل.
final class AppUpdateRelease {
  const AppUpdateRelease({
    required this.version,
    required this.tagName,
    required this.asset,
    this.notes = '',
    this.publishedAt,
  });

  final AppVersionNumber version;
  final String tagName;
  final UpdateAsset asset;

  /// ملاحظات الإصدار كما نشرها صاحب التطبيق، تعرض كما هي.
  final String notes;
  final DateTime? publishedAt;

  /// هل هذا الإصدار أحدث فعلاً من [current]؟
  bool isNewerThan(AppVersionNumber current) => version > current;
}

/// نتيجة فحص التحديث كما حدثت فعلاً، بلا ادعاء.
sealed class UpdateCheckResult {
  const UpdateCheckResult();
}

/// يوجد إصدار أحدث جاهز للتنزيل داخل التطبيق.
final class UpdateAvailable extends UpdateCheckResult {
  const UpdateAvailable(this.release);

  final AppUpdateRelease release;
}

/// المثبت هو الأحدث، أو الأحدث المنشور ليس أحدث منه.
final class UpdateUpToDate extends UpdateCheckResult {
  const UpdateUpToDate(this.currentVersion);

  final AppVersionNumber currentVersion;
}

/// تعذر الفحص الآن (شبكة أو رد غير مفهوم)؛ لا رسالة
/// خطأ مخيفة، ويعاد الفحص لاحقاً أو بضغط المستخدم.
final class UpdateCheckFailed extends UpdateCheckResult {
  const UpdateCheckFailed(this.reasonAr);

  /// سبب بسيط صادق يعرض للمستخدم عند فحصه اليدوي.
  final String reasonAr;
}

/// يحلل رد «أحدث إصدار» من واجهة GitHub إلى إصدار قابل
/// للتنزيل، أو `null` إن كان مسودة أو تجريبياً أو بلا
/// APK صالح أو برابط خارج المضيفات الرسمية.
///
/// اختيار الملف: APK ‏arm64 أولاً كما تنشر النسخ، وإلا
/// APK وحيد؛ تعدد ملفات APK بلا arm64 يرفض حتى لا
/// ينزّل ملف معمارية خاطئة أو ملفاً غير مقصود.
AppUpdateRelease? parseLatestReleaseJson(Object? json) {
  if (json is! Map) {
    return null;
  }
  if (json['draft'] == true || json['prerelease'] == true) {
    return null;
  }
  final Object? rawTag = json['tag_name'];
  final String tag = rawTag is String ? rawTag : '';
  final AppVersionNumber? version = AppVersionNumber.tryParse(tag);
  if (version == null) {
    return null;
  }
  final Object? rawAssets = json['assets'];
  if (rawAssets is! List) {
    return null;
  }
  final List<UpdateAsset> apks = <UpdateAsset>[];
  for (final Object? raw in rawAssets) {
    if (raw is! Map) {
      continue;
    }
    final Object? rawName = raw['name'];
    final String name = rawName is String ? rawName : '';
    if (!name.toLowerCase().endsWith('.apk')) {
      continue;
    }
    final Object? rawUrl = raw['browser_download_url'];
    final String url = rawUrl is String ? rawUrl : '';
    final Uri? uri = Uri.tryParse(url);
    if (uri == null || !isAllowedUpdateUri(uri)) {
      continue;
    }
    final Object? rawSize = raw['size'];
    final int size = rawSize is int ? rawSize : 0;
    if (size <= 0) {
      continue;
    }
    apks.add(
      UpdateAsset(
        name: name,
        downloadUri: uri,
        sizeBytes: size,
        sha256: _parseDigest(raw['digest']),
      ),
    );
  }
  if (apks.isEmpty) {
    return null;
  }
  UpdateAsset? chosen;
  for (final UpdateAsset asset in apks) {
    if (asset.name.toLowerCase().contains('arm64')) {
      chosen = asset;
      break;
    }
  }
  chosen ??= apks.length == 1 ? apks.single : null;
  if (chosen == null) {
    return null;
  }
  return AppUpdateRelease(
    version: version,
    tagName: tag,
    asset: chosen,
    notes: _textOf(json['body']).trim(),
    publishedAt: DateTime.tryParse(_textOf(json['published_at'])),
  );
}

/// بصمة `sha256:<hex>` من GitHub إلى hex صغير وحده،
/// وأي صيغة أخرى تعامل كأنها غير معلنة.
String? _parseDigest(Object? raw) {
  if (raw is! String) {
    return null;
  }
  final String text = raw.trim().toLowerCase();
  if (!text.startsWith('sha256:')) {
    return null;
  }
  final String hex = text.substring('sha256:'.length);
  if (hex.length != 64 || !RegExp(r'^[0-9a-f]+$').hasMatch(hex)) {
    return null;
  }
  return hex;
}

/// حجم مقروء بالعربية البسيطة لعرضه قبل التنزيل وأثناءه.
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

String _textOf(Object? value) => value is String ? value : '';
