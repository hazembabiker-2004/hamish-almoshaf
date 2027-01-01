/// نماذج مزامنة الأجهزة في «هامش المصحف»: حالة التلاوة الحية
/// كما ترسل إلى صفحة الواجهة على الشبكة المحلية، والأجهزة
/// المكتشفة حول الهاتف، وحالة السماعات.
///
/// حدود صادقة تحكم هذه الشريحة كلها ولا تخفى في الواجهة:
/// البث صفحة ويب حية كاملة على شبكة الواي فاي نفسها يفتحها
/// متصفح التلفاز أو هاتف آخر، مع بث صوت المقطع نفسه إليها
/// عبر خادم الهاتف المحلي، ودفع وسائط DLNA/UPnP للأجهزة
/// التي تعلن AVTransport. ليست Chromecast ولا AirPlay ولا
/// مرآة شاشة؛ فتلك تحتاج حزم أصحابها وتراخيصها ولا تدعي
/// هنا. والتحكم في صوت السماعة وتوجيهه بيد نظام أندرويد
/// وسماعته، لا يفرضه التطبيق على جهاز بلوتوث من عنده.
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
  seekForward,

  /// نقل الموضع إلى قيمة مرسلة بالملي ثانية.
  seekTo,

  /// ضبط سرعة التشغيل إلى قيمة مرسلة.
  setSpeed,

  /// تكرار المقطع الحالي: قيمة ١ تشغيل وصفر إيقاف.
  /// ينفذه متحكم الأجهزة على المشغل الواحد عند انتهاء
  /// المقطع، فلا وضع تكرار مدعى بلا تنفيذ.
  setRepeat,

  /// مؤقت نوم يوقف التلاوة بعد دقائق مرسلة، وصفر يلغيه.
  setSleepTimer,

  /// فتح قسم من أقسام الواجهة الحية على كل الشاشات.
  openSection,

  /// فتح سورة في المصحف الحي.
  openSurah,

  /// اختيار فئة أذكار وذكر داخلها.
  openAdhkar,

  /// عدّ ذكر واحد في المسبحة المشتركة.
  countDhikr,

  /// تصفير عدّ الذكر الحالي.
  resetDhikr,

  /// اختيار محاضرة في قسم المحاضرات الحي.
  openLecture,

  /// فتح باب من «حصن المسلم» أو قائمة أبوابه؛ `index`
  /// صفر للقائمة، وبعده رقم الباب زائد واحد (المقدمة ١).
  openHisn,

  /// اختيار فئة أسماء الله والأدعية والرقية.
  openNames,

  /// تشغيل سورة لقارئ من كتالوج التطبيق على المشغل الواحد.
  playRecitation,

  /// تشغيل محاضرة صوتية من الكتالوج على المشغل الواحد.
  playLecture,

  /// تشغيل حلقة بودكاست جلبت من رابطها الرسمي وعرضت حياً.
  playEpisode;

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

/// قسم من أقسام الواجهة الحية الكاملة على الشاشة الأخرى.
enum CastingSectionKind {
  today('اليوم'),
  mushaf('المصحف'),
  recitation('القراء'),
  adhkar('الأذكار'),
  prayer('المواقيت'),
  lectures('المحاضرات'),
  names('أسماء الله'),
  wird('الورد والختمة'),
  settings('الإعدادات');

  const CastingSectionKind(this.labelAr);

  /// الاسم العربي المعروض في تبويبات الشاشة الأخرى والهاتف.
  final String labelAr;

  static CastingSectionKind? fromWireName(Object? value) {
    for (final CastingSectionKind section in CastingSectionKind.values) {
      if (section.name == value) {
        return section;
      }
    }
    return null;
  }
}

/// أمر تحكم كامل يصل من الشاشة الأخرى أو قسم الأجهزة،
/// بمعاملات محدودة ومحققة قبل أي تنفيذ.
@immutable
final class CastingCommand {
  const CastingCommand(
    this.action, {
    this.section,
    this.surahNumber,
    this.ayahNumber,
    this.reciterId,
    this.lectureId,
    this.episodeId,
    this.category,
    this.index,
    this.value,
  });

  /// يقرأ أمراً وارداً من الشبكة؛ أي قيمة خارج حدودها
  /// ترفض الأمر كله فلا ينفذ نصف أمر غريب.
  static CastingCommand? fromJson(Object? decoded) {
    if (decoded is! Map) {
      return null;
    }
    final Map<Object?, Object?> map = decoded.cast<Object?, Object?>();
    final CastingAction? action = CastingAction.fromWireName(map['action']);
    if (action == null) {
      return null;
    }
    int? boundedInt(String key, int min, int max) {
      final Object? raw = map[key];
      if (raw == null) {
        return null;
      }
      if (raw is! num || raw != raw.roundToDouble()) {
        return -1;
      }
      final int value = raw.toInt();
      return value >= min && value <= max ? value : -1;
    }

    String? boundedText(String key, int maxLength) {
      final Object? raw = map[key];
      if (raw == null) {
        return null;
      }
      if (raw is! String || raw.isEmpty || raw.length > maxLength) {
        return '';
      }
      return raw;
    }

    final int? surah = boundedInt('surah', 1, 114);
    final int? ayah = boundedInt('ayah', 1, 286);
    final int? index = boundedInt('index', 0, 100000);
    final String? reciterId = boundedText('reciterId', 120);
    final String? lectureId = boundedText('lectureId', 160);
    final String? episodeId = boundedText('episodeId', 200);
    final String? category = boundedText('category', 40);
    final Object? rawValue = map['value'];
    final double? value = rawValue is num ? rawValue.toDouble() : null;
    if (surah == -1 ||
        ayah == -1 ||
        index == -1 ||
        reciterId == '' ||
        lectureId == '' ||
        episodeId == '' ||
        category == '' ||
        (rawValue != null && value == null)) {
      return null;
    }
    final CastingSectionKind? section =
        CastingSectionKind.fromWireName(map['section']);
    if (map['section'] != null && section == null) {
      return null;
    }
    return CastingCommand(
      action,
      section: section,
      surahNumber: surah,
      ayahNumber: ayah,
      reciterId: reciterId,
      lectureId: lectureId,
      episodeId: episodeId,
      category: category,
      index: index,
      value: value,
    );
  }

  final CastingAction action;
  final CastingSectionKind? section;
  final int? surahNumber;
  final int? ayahNumber;
  final String? reciterId;
  final String? lectureId;
  final String? episodeId;
  final String? category;
  final int? index;

  /// قيمة رقمية: موضع بالملي ثانية أو سرعة تشغيل.
  final double? value;
}

/// حالة الواجهة الحية المشتركة بين الهاتف وكل شاشة متصلة:
/// القسم المفتوح وموضع المصحف والأذكار والمحاضرة المختارة.
/// تغييرها من أي شاشة يبث فوراً إلى الباقيات.
@immutable
final class CastingSharedState {
  const CastingSharedState({
    this.section = CastingSectionKind.today,
    this.surahNumber = 1,
    this.ayahNumber = 1,
    this.adhkarCategory = 'morning',
    this.adhkarIndex = 0,
    this.adhkarCount = 0,
    this.lectureId,
    this.reciterId,
    this.hisnChapter = -1,
    this.namesCategory = 'names',
  });

  final CastingSectionKind section;
  final int surahNumber;
  final int ayahNumber;
  final String adhkarCategory;
  final int adhkarIndex;
  final int adhkarCount;
  final String? lectureId;
  final String? reciterId;

  /// باب «حصن المسلم» المفتوح: ‎-1 لقائمة الأبواب،
  /// وصفر للمقدمة، ثم 1..132 للأبواب بترتيب المؤلف.
  final int hisnChapter;

  /// فئة أسماء الله والأدعية المفتوحة بقيمتها في الأصل.
  final String namesCategory;

  CastingSharedState copyWith({
    CastingSectionKind? section,
    int? surahNumber,
    int? ayahNumber,
    String? adhkarCategory,
    int? adhkarIndex,
    int? adhkarCount,
    String? lectureId,
    String? reciterId,
    int? hisnChapter,
    String? namesCategory,
    bool clearLecture = false,
  }) {
    return CastingSharedState(
      section: section ?? this.section,
      surahNumber: surahNumber ?? this.surahNumber,
      ayahNumber: ayahNumber ?? this.ayahNumber,
      adhkarCategory: adhkarCategory ?? this.adhkarCategory,
      adhkarIndex: adhkarIndex ?? this.adhkarIndex,
      adhkarCount: adhkarCount ?? this.adhkarCount,
      lectureId: clearLecture ? null : lectureId ?? this.lectureId,
      reciterId: reciterId ?? this.reciterId,
      hisnChapter: hisnChapter ?? this.hisnChapter,
      namesCategory: namesCategory ?? this.namesCategory,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'section': section.name,
        'surah': surahNumber,
        'ayah': ayahNumber,
        'adhkarCategory': adhkarCategory,
        'adhkarIndex': adhkarIndex,
        'adhkarCount': adhkarCount,
        'lectureId': lectureId,
        'reciterId': reciterId,
        'hisnChapter': hisnChapter,
        'namesCategory': namesCategory,
      };

  @override
  bool operator ==(Object other) =>
      other is CastingSharedState &&
      other.section == section &&
      other.surahNumber == surahNumber &&
      other.ayahNumber == ayahNumber &&
      other.adhkarCategory == adhkarCategory &&
      other.adhkarIndex == adhkarIndex &&
      other.adhkarCount == adhkarCount &&
      other.lectureId == lectureId &&
      other.reciterId == reciterId &&
      other.hisnChapter == hisnChapter &&
      other.namesCategory == namesCategory;

  @override
  int get hashCode => Object.hash(
        section,
        surahNumber,
        ayahNumber,
        adhkarCategory,
        adhkarIndex,
        adhkarCount,
        lectureId,
        reciterId,
        hisnChapter,
        namesCategory,
      );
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
    this.trackId = '',
    this.audioAvailable = false,
    this.clipStartMs = 0,
    this.clipEndMs = 0,
    this.buffering = false,
    this.surahNumber,
    this.ayahNumber,
    this.repeatTrack = false,
    this.sleepEndsAtMs = 0,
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
      trackId: track.id,
      // كل مصادر المشغل تبث للشاشة عبر خادم الهاتف:
      // الرابط يوكّل، والملف المحلي يقرأ، وMediaStore
      // يقرأ عبر الجسر الأصلي بقطع نطاقية.
      audioAvailable: true,
      clipStartMs: track.clipStart?.inMilliseconds ?? 0,
      clipEndMs: track.clipEnd?.inMilliseconds ?? 0,
      buffering: snapshot.buffering,
      surahNumber: track.surahNumber,
      ayahNumber: track.ayahNumber,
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

  /// معرف المقطع الحالي؛ به تعرف الشاشة أن الصوت تبدل
  /// فتعيد تحميل بثه، وفارغ بلا مقطع.
  final String trackId;

  /// هل يمكن بث صوت هذا المقطع إلى الشاشة الأخرى عبر
  /// خادم الهاتف المحلي الآن؟
  final bool audioAvailable;

  /// بداية مقطع الآية داخل ملفه بالملي ثانية، وصفر لملف كامل.
  final int clipStartMs;

  /// نهاية مقطع الآية داخل ملفه بالملي ثانية، وصفر لملف كامل.
  final int clipEndMs;

  /// الصوت يحمل بياناته الآن فلا يستكمل موضعه على الشاشة.
  final bool buffering;

  /// سورة المقطع وآيته إن كان تلاوة، لتظليلهما في المصحف الحي.
  final int? surahNumber;
  final int? ayahNumber;

  /// تكرار المقطع الحالي عند انتهائه، كما ضبط من الشاشة
  /// أو الهاتف؛ ينفذه متحكم الأجهزة على المشغل الواحد.
  final bool repeatTrack;

  /// لحظة انتهاء مؤقت النوم بالملي ثانية على ساعة الهاتف،
  /// وصفر بلا مؤقت. الشاشة تحسب المتبقي بتصحيح فرق
  /// ساعتها عن ساعة الهاتف فلا ينعكس ولا يختلف.
  final int sleepEndsAtMs;

  /// نسخة بحقول مستبدلة؛ يستعملها المتحكم لدمج التكرار
  /// ومؤقت النوم في لقطة المشغل قبل بثها للشاشات.
  CastingLiveState copyWith({
    bool? repeatTrack,
    int? sleepEndsAtMs,
  }) {
    return CastingLiveState(
      title: title,
      surahAyahLabel: surahAyahLabel,
      reciterName: reciterName,
      status: status,
      position: position,
      duration: duration,
      speed: speed,
      hasNext: hasNext,
      hasPrevious: hasPrevious,
      updatedAt: updatedAt,
      trackId: trackId,
      audioAvailable: audioAvailable,
      clipStartMs: clipStartMs,
      clipEndMs: clipEndMs,
      buffering: buffering,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      repeatTrack: repeatTrack ?? this.repeatTrack,
      sleepEndsAtMs: sleepEndsAtMs ?? this.sleepEndsAtMs,
    );
  }

  /// هل المقطع الحالي محاضرة صوتية لا تلاوة؟
  bool get isLecture => trackId.startsWith('lecture:');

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
  String get statusLabel {
    final String what = isLecture ? 'المحاضرة' : 'التلاوة';
    return switch (status) {
      PlaybackStatus.playing => '$what تعمل الآن',
      PlaybackStatus.paused => '$what متوقفة مؤقتاً',
      PlaybackStatus.loading => '$what تحمل الآن',
      PlaybackStatus.completed => 'انتهت $what',
      PlaybackStatus.error => 'تعذر تشغيل $what',
      PlaybackStatus.idle => 'لا تلاوة تعمل الآن',
    };
  }

  /// صيغة الشبكة المحلية: JSON صغير بلا أي بيانات خاصة،
  /// لا روابط مصدر ولا مسارات ملفات ولا حسابات؛ الصوت نفسه
  /// يطلب من نقطة /media برمز الاقتران ومعرف المقطع وحده.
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
      'trackId': trackId,
      'audioAvailable': audioAvailable,
      'clipStartMs': clipStartMs,
      'clipEndMs': clipEndMs,
      'buffering': buffering,
      'surahNumber': surahNumber,
      'ayahNumber': ayahNumber,
      'isLecture': isLecture,
      'repeatTrack': repeatTrack,
      'sleepEndsAtMs': sleepEndsAtMs,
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
      other.hasPrevious == hasPrevious &&
      other.trackId == trackId &&
      other.buffering == buffering &&
      other.repeatTrack == repeatTrack &&
      other.sleepEndsAtMs == sleepEndsAtMs;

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
        trackId,
        buffering,
        repeatTrack,
        sleepEndsAtMs,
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
    this.avTransportControlUrl,
    this.avTransportServiceType,
    this.renderingControlUrl,
    this.renderingServiceType,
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

  /// رابط وصف الجهاز إن أعلنه SSDP، ومنه تستخرج خدمات
  /// DLNA عند الاكتشاف.
  final String? location;

  /// رابط تحكم AVTransport في جهاز DLNA إن أعلنه وصف
  /// الجهاز، وبه تدفع الوسائط إليه وتشغل وتوقف.
  final String? avTransportControlUrl;

  /// نوع خدمة AVTransport كما أعلنه الجهاز حرفياً.
  final String? avTransportServiceType;

  /// رابط تحكم RenderingControl لضبط حجم صوت الجهاز.
  final String? renderingControlUrl;

  /// نوع خدمة RenderingControl كما أعلنه الجهاز حرفياً.
  final String? renderingServiceType;

  /// هل يقبل هذا الجهاز دفع وسائط DLNA فعلاً؟ لا يدعى
  /// ذلك إلا برابط تحكم معلن في وصف الجهاز نفسه.
  bool get supportsDlna =>
      avTransportControlUrl != null && avTransportControlUrl!.isNotEmpty;

  /// نسخة بمعلومات DLNA واسم ودود من وصف الجهاز.
  DiscoveredDevice withDescription({
    String? friendlyName,
    String? avTransportControlUrl,
    String? avTransportServiceType,
    String? renderingControlUrl,
    String? renderingServiceType,
  }) {
    return DiscoveredDevice(
      name: friendlyName ?? name,
      address: address,
      kind: kind,
      service: service,
      port: port,
      location: location,
      avTransportControlUrl:
          avTransportControlUrl ?? this.avTransportControlUrl,
      avTransportServiceType:
          avTransportServiceType ?? this.avTransportServiceType,
      renderingControlUrl: renderingControlUrl ?? this.renderingControlUrl,
      renderingServiceType: renderingServiceType ?? this.renderingServiceType,
    );
  }

  /// دمج ردين للجهاز نفسه، مع إبقاء أي قدرة DLNA معلنة.
  DiscoveredDevice mergedWith(DiscoveredDevice other) {
    return DiscoveredDevice(
      name: name.length >= other.name.length ? name : other.name,
      address: address,
      kind: kind.index <= other.kind.index ? kind : other.kind,
      service: supportsDlna ? service : other.service,
      port: port ?? other.port,
      location: location ?? other.location,
      avTransportControlUrl:
          avTransportControlUrl ?? other.avTransportControlUrl,
      avTransportServiceType:
          avTransportServiceType ?? other.avTransportServiceType,
      renderingControlUrl: renderingControlUrl ?? other.renderingControlUrl,
      renderingServiceType: renderingServiceType ?? other.renderingServiceType,
    );
  }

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
