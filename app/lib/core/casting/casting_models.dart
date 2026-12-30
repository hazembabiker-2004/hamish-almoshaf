/// نماذج مزامنة الأجهزة في «هامش المصحف»: حالة التلاوة الحية
/// كما ترسل إلى صفحة الواجهة على الشبكة المحلية، والأجهزة
/// المكتشفة حول الهاتف، وحالة السماعات.
///
/// حدود صادقة تحكم هذه الشريحة كلها ولا تخفى في الواجهة:
/// البث صفحة ويب حية على شبكة الواي فاي نفسها يفتحها متصفح
/// التلفاز أو هاتف آخر، وليس Chromecast ولا AirPlay ولا مرآة
/// شاشة؛ فتلك تحتاج حزم Google Cast وتراخيصها ولا تدعي هنا.
/// والتحكم في صوت السماعة وتوجيهه بيد نظام أندرويد وسماعته،
/// لا يفرضه التطبيق على جهاز بلوتوث من عنده.
library;

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';

/// أمر تحكم يصل من صفحة الواجهة الحية أو من قسم الأجهزة،
/// وينفذ على المشغل الواحد نفسه فلا حالتين أبداً.
enum CastingAction {
  /// تشغيل أو إيقاف مؤقت بحسب الحالة الآن.
  togglePlayPause,

  /// المقطع التالي إن عرف.
  next,

  /// المقطع السابق أو أول الحالي.
  previous,

  /// رجوع عشر ثوانٍ داخل المقطع.
  seekBack,

  /// تقدم عشر ثوانٍ داخل المقطع.
  seekForward;

  /// اسم الأمر كما يعبر الشبكة المحلية في جسم POST.
  String get wireName => name;

  /// يقرأ اسم أمر وارداً من الشبكة، و`null` لغير المعروف
  /// فلا ينفذ شيء غريب وصل إلى الخادم المحلي.
  static CastingAction? fromWireName(Object? value) {
    for (final CastingAction action in CastingAction.values) {
      if (action.wireName == value) {
        return action;
      }
    }
    return null;
  }
}

/// لقطة التلاوة الحية كما تراها الأجهزة الأخرى لحظة بلحظة.
///
/// تبنى من [PlayerSnapshot] المشغل الواحد وحده، وتحمل وقت
/// بنائها حتى تستكمل صفحة الواجهة الموضع بين تحديثين بلا
/// قفزات، وتقف الاستكمال عند الإيقاف المؤقت.
@immutable
final class CastingLiveState {
  const CastingLiveState({
    required this.title,
    required this.surahAyahLabel,
    required this.reciterName,
    required this.status,
    required this.position,
    required this.duration,
    required this.speed,
    required this.hasNext,
    required this.hasPrevious,
    required this.updatedAt,
  });

  /// لا تلاوة بعد؛ الصفحة الحية تعرض دعوة هادئة للتشغيل.
  factory CastingLiveState.idle(DateTime now) {
    return CastingLiveState(
      title: 'هامش المصحف',
      surahAyahLabel: 'لا تلاوة تعمل الآن',
      reciterName: '',
      status: PlaybackStatus.idle,
      position: Duration.zero,
      duration: Duration.zero,
      speed: 1,
      hasNext: false,
      hasPrevious: false,
      updatedAt: now,
    );
  }

  /// يبني اللقطة من حالة المشغل الواحد الحقيقية.
  factory CastingLiveState.fromSnapshot(
    PlayerSnapshot snapshot, {
    required DateTime now,
  }) {
    final AudioTrack? track = snapshot.track;
    if (track == null) {
      return CastingLiveState.idle(now);
    }
    return CastingLiveState(
      title: track.title,
      surahAyahLabel: track.surahAyahLabel,
      reciterName: track.reciterName ?? '',
      status: snapshot.status,
      position: snapshot.position,
      duration: snapshot.duration,
      speed: snapshot.speed,
      hasNext: snapshot.hasNext,
      hasPrevious: snapshot.hasPrevious,
      updatedAt: now,
    );
  }

  /// عنوان المقطع كما في المشغل، مثل «سورة الإخلاص».
  final String title;

  /// وصف السورة والآية الجاهز للعرض الكبير على التلفاز.
  final String surahAyahLabel;

  /// اسم القارئ إن عرف، وفارغ إن لم يعرف فلا يخمن.
  final String reciterName;

  /// حالة التشغيل الحقيقية من المشغل الواحد.
  final PlaybackStatus status;

  /// موضع التشغيل عند [updatedAt].
  final Duration position;

  /// مدة المقطع، وصفر حتى تعرف.
  final Duration duration;

  /// سرعة التشغيل الحالية.
  final double speed;

  /// هل يعرف المشغل مقطعاً تالياً؟
  final bool hasNext;

  /// هل يعرف المشغل مقطعاً سابقاً؟
  final bool hasPrevious;

  /// وقت بناء اللقطة على ساعة الهاتف.
  final DateTime updatedAt;

  /// هل الصوت يعمل الآن؟
  bool get isPlaying => status == PlaybackStatus.playing;

  /// نسبة التقدم عند لحظة اللقطة، بين صفر وواحد.
  double get progress {
    if (duration <= Duration.zero) {
      return 0;
    }
    final double value = position.inMilliseconds / duration.inMilliseconds;
    return value.clamp(0, 1).toDouble();
  }

  /// وصف عربي قصير للحالة يعرض على الجهاز الآخر كما هو.
  String get statusLabel => switch (status) {
        PlaybackStatus.playing => 'التلاوة تعمل الآن',
        PlaybackStatus.paused => 'التلاوة متوقفة مؤقتاً',
        PlaybackStatus.loading => 'التلاوة تحمل الآن',
        PlaybackStatus.completed => 'انتهت التلاوة',
        PlaybackStatus.error => 'تعذر تشغيل التلاوة',
        PlaybackStatus.idle => 'لا تلاوة تعمل الآن',
      };

  /// صيغة الشبكة المحلية: JSON صغير بلا أي بيانات خاصة،
  /// لا روابط صوت ولا مسارات ملفات ولا حسابات.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'title': title,
      'surahAyah': surahAyahLabel,
      'reciter': reciterName,
      'status': status.name,
      'statusLabel': statusLabel,
      'playing': isPlaying,
      'positionMs': position.inMilliseconds,
      'durationMs': duration.inMilliseconds,
      'speed': speed,
      'hasNext': hasNext,
      'hasPrevious': hasPrevious,
      'updatedAtMs': updatedAt.millisecondsSinceEpoch,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is CastingLiveState &&
      other.title == title &&
      other.surahAyahLabel == surahAyahLabel &&
      other.reciterName == reciterName &&
      other.status == status &&
      other.position == position &&
      other.duration == duration &&
      other.speed == speed &&
      other.hasNext == hasNext &&
      other.hasPrevious == hasPrevious;

  @override
  int get hashCode => Object.hash(
        title,
        surahAyahLabel,
        reciterName,
        status,
        position,
        duration,
        speed,
        hasNext,
        hasPrevious,
      );
}

/// نوع الجهاز المكتشف على الشبكة المحلية، بتصنيف صادق من
/// خدمته المعلنة لا من تخمين اسمه وحده.
enum DiscoveredDeviceKind {
  /// تلفاز أو جهاز عرض: Chromecast أو DIAL أو MediaRenderer.
  television,

  /// سماعة شبكية أو مستقبل صوت: AirPlay صوتي أو RAOP.
  speaker,

  /// جهاز يعلن صفحة ويب محلية بلا نوع أوضح.
  webDevice,

  /// خدمة معلنة لم تصنف بأدق من هذا.
  unknown;

  /// الاسم العربي المعروض بجانب الجهاز.
  String get label => switch (this) {
        DiscoveredDeviceKind.television => 'تلفاز أو جهاز عرض',
        DiscoveredDeviceKind.speaker => 'سماعة أو مستقبل صوت',
        DiscoveredDeviceKind.webDevice => 'جهاز بصفحة محلية',
        DiscoveredDeviceKind.unknown => 'جهاز على الشبكة',
      };
}

/// جهاز واحد ظهر في اكتشاف الشبكة المحلية (SSDP أو mDNS).
@immutable
final class DiscoveredDevice {
  const DiscoveredDevice({
    required this.name,
    required this.address,
    required this.kind,
    required this.service,
    this.port,
    this.location,
  });

  /// اسم الجهاز كما أعلنه هو، لا كما نتمنى.
  final String name;

  /// عنوانه على الشبكة المحلية.
  final String address;

  /// تصنيفه من خدمته المعلنة.
  final DiscoveredDeviceKind kind;

  /// الخدمة التي ظهر بها، مثل `_googlecast._tcp` أو
  /// `urn:schemas-upnp-org:device:MediaRenderer:1`.
  final String service;

  /// منفذ خدمته إن أعلنه.
  final int? port;

  /// رابط وصف الجهاز إن أعلنه SSDP، للعرض والتشخيص فقط.
  final String? location;

  /// مفتاح إزالة التكرار: الجهاز نفسه قد يرد على أكثر من
  /// استعلام فيظهر مرة واحدة.
  String get dedupeKey => '$address|${name.toLowerCase()}|$service';

  @override
  bool operator ==(Object other) =>
      other is DiscoveredDevice && other.dedupeKey == dedupeKey;

  @override
  int get hashCode => dedupeKey.hashCode;

  @override
  String toString() => 'DiscoveredDevice($name, $address, $service)';
}

/// نتيجة جولة اكتشاف واحدة: الأجهزة وما يقال بصدق عنها.
@immutable
final class DiscoveryResult {
  const DiscoveryResult({required this.devices, required this.note});

  /// الأجهزة المكتشفة مرتبة: التلفاز ثم السماعات ثم الباقي.
  final List<DiscoveredDevice> devices;

  /// ملاحظة عربية صادقة: ماذا وجد، أو لماذا قد لا يظهر شيء
  /// رغم وجود أجهزة (عزل عملاء الواي فاي مثلاً).
  final String note;
}

/// حالة السماعات ومخرج الصوت كما يعلنها أندرويد عبر القناة
/// الأصلية، أو غياب تلك القناة بصدق.
///
/// إيربودز وسماعات بلوتوث تدار من إعدادات أندرويد نفسها:
/// الاقتران والتبديل وبطارية كل سماعة ليست بيد تطبيق عادي،
/// وأزرار السماعة (ضغطة للتشغيل والإيقاف ونحوها) تصل إلى
/// جلسة وسائط المشغل من النظام أصلاً فتعمل بلا قناة جديدة.
@immutable
final class HeadphoneStatus {
  const HeadphoneStatus({
    required this.bridgeAvailable,
    required this.connected,
    required this.name,
    required this.kindLabel,
    required this.volumeFraction,
    required this.muted,
    required this.batteryPercent,
    required this.note,
  });

  /// القناة الأصلية غير مسجلة بعد في هذه النسخة؛ أزرار
  /// المشغل وحدها تعمل، وحجم الصوت من أزرار الهاتف والسماعة.
  factory HeadphoneStatus.bridgeUnavailable() {
    return const HeadphoneStatus(
      bridgeAvailable: false,
      connected: false,
      name: '',
      kindLabel: '',
      volumeFraction: null,
      muted: false,
      batteryPercent: null,
      note: 'قراءة حالة السماعة وضبط حجم الصوت من داخل التطبيق '
          'يحتاجان جسر أندرويد الأصلي، وهو غير مسجل في هذه '
          'النسخة بعد. أزرار سماعتك نفسها تعمل مع التلاوة عبر '
          'جلسة وسائط أندرويد، وحجم الصوت من أزرار الهاتف '
          'والسماعة، والاقتران والتبديل من إعدادات بلوتوث.',
    );
  }

  /// يقرأ رد القناة الأصلية بتسامح: كل حقل ناقص يبقى
  /// مجهولاً ولا يخمن، فلا بطارية مدعاة ولا اسم مخترع.
  factory HeadphoneStatus.fromChannelMap(Map<Object?, Object?> map) {
    final Object? rawVolume = map['volumeFraction'];
    final Object? rawBattery = map['batteryPercent'];
    return HeadphoneStatus(
      bridgeAvailable: true,
      connected: map['connected'] == true,
      name: map['name'] is String ? map['name']! as String : '',
      kindLabel: map['kindLabel'] is String ? map['kindLabel']! as String : '',
      volumeFraction:
          rawVolume is num ? rawVolume.toDouble().clamp(0, 1).toDouble() : null,
      muted: map['muted'] == true,
      batteryPercent:
          rawBattery is num ? rawBattery.round().clamp(0, 100) : null,
      note: map['note'] is String ? map['note']! as String : '',
    );
  }

  /// هل ردت القناة الأصلية أصلاً؟
  final bool bridgeAvailable;

  /// هل توجد سماعة أو مخرج صوت خارجي متصل الآن؟
  final bool connected;

  /// اسم السماعة كما يعرفه أندرويد، وفارغ إن لم يعرف.
  final String name;

  /// نوع المخرج عربياً: بلوتوث أو سلكية أو USB ونحوها.
  final String kindLabel;

  /// حجم صوت الوسائط الحالي بين صفر وواحد إن عرف.
  final double? volumeFraction;

  /// هل صوت الوسائط مكتوم الآن؟
  final bool muted;

  /// بطارية السماعة إن أعلنها أندرويد، وإلا `null` بصدق؛
  /// إيربودز لا تعلن بطاريتها لتطبيقات أندرويد عادة.
  final int? batteryPercent;

  /// ملاحظة عربية صادقة تعرض كما هي.
  final String note;

  /// عنوان قصير يعرض أعلى بطاقة السماعات.
  String get headline {
    if (!bridgeAvailable) {
      return 'السماعات تعمل بأزرارها مع التلاوة';
    }
    if (!connected) {
      return 'لا سماعة متصلة الآن';
    }
    return name.isEmpty ? 'سماعة متصلة الآن' : name;
  }
}
