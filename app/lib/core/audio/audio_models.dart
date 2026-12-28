/// نماذج محرك الصوت والتنزيل في «هامش المصحف».
///
/// لا نصوص واجهة هنا إلا رسائل خطأ عربية عامة تصلح للعرض كما هي،
/// ولا أي إشارة لحالة الشبكة في أي نص.
library;

import 'package:flutter/foundation.dart';

/// مصدر المقطع الصوتي الذي سيشغّله المشغل.
enum AudioSourceKind {
  /// رابط مباشر يجلبه المشغل الأصلي وقت التشغيل.
  remote,

  /// ملف على مسار مطلق في ذاكرة الهاتف العامة.
  localFile,

  /// عنصر في مكتبة وسائط الهاتف بمعرّف `content://`.
  mediaStore,
}

/// مقطع واحد قابل للتشغيل: سورة كاملة أو آية واحدة لقارئ واحد.
///
/// [id] مفتاح ثابت يختاره المستدعي (مثل `alafasy-112` أو
/// `alafasy-2-255`) ويستعمل لمطابقة الحالة والانتقال التلقائي.
///
/// مقطع الآية الحي يحمل [clipStart] و[clipEnd] معاً: بداية الآية
/// ونهايتها داخل ملف السورة الكامل، فيقفز المشغل الأصلي إلى
/// البداية ويقف عند النهاية كأنه انتهى المقطع، والتكرار قفز
/// للبداية من جديد. موضع الحالة ومدتها عندها داخل المقطع وحده
/// (صفر حتى طول الآية) لا داخل ملف السورة. بلا مقطع يشغّل
/// الملف كله كما كان.
@immutable
final class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.title,
    required this.uri,
    required this.kind,
    this.reciterName,
    this.surahNumber,
    this.ayahNumber,
    this.clipStart,
    this.clipEnd,
    this.headers = const <String, String>{},
  });

  /// مقطع من رابط مباشر، مثل روابط mp3quran CDN المتحقق منها
  /// في RECITERS_CATALOG.md.
  const AudioTrack.remote({
    required this.id,
    required this.title,
    required this.uri,
    this.reciterName,
    this.surahNumber,
    this.ayahNumber,
    this.clipStart,
    this.clipEnd,
    this.headers = const <String, String>{},
  }) : kind = AudioSourceKind.remote;

  /// مقطع من ملف منزل على مسار مطلق في الذاكرة العامة.
  const AudioTrack.localFile({
    required this.id,
    required this.title,
    required this.uri,
    this.reciterName,
    this.surahNumber,
    this.ayahNumber,
    this.clipStart,
    this.clipEnd,
  })  : kind = AudioSourceKind.localFile,
        headers = const <String, String>{};

  /// مقطع من مكتبة وسائط الهاتف بمعرّف `content://`.
  const AudioTrack.mediaStore({
    required this.id,
    required this.title,
    required this.uri,
    this.reciterName,
    this.surahNumber,
    this.ayahNumber,
    this.clipStart,
    this.clipEnd,
  })  : kind = AudioSourceKind.mediaStore,
        headers = const <String, String>{};

  /// مفتاح ثابت للمقطع عند المستدعي.
  final String id;

  /// عنوان يعرض للمستخدم، مثل «سورة الإخلاص».
  final String title;

  /// الرابط أو المسار المطلق أو معرّف `content://` بحسب [kind].
  final String uri;

  /// نوع المصدر.
  final AudioSourceKind kind;

  /// اسم القارئ إن عرف.
  final String? reciterName;

  /// رقم السورة 1..114 إن كان المقطع سورة أو آية منها.
  final int? surahNumber;

  /// رقم الآية داخل السورة إن كان المقطع آية واحدة.
  final int? ayahNumber;

  /// ترويسات HTTP للرابط المباشر عند حاجة المصدر إليها، مثل
  /// Referer الذي يشترطه IslamWeb وإلا ردّ صفحة لا صوتاً.
  final Map<String, String> headers;

  /// بداية المقطع داخل الملف، و[clipEnd] نهايته؛ يضبطان معاً
  /// لمقطع آية حي أو يغيبان معاً لتشغيل الملف كله. تتحقق خدمة
  /// المشغل أن النهاية بعد البداية قبل أي تحميل.
  final Duration? clipStart;
  final Duration? clipEnd;

  /// هل هذا مقطع مقصوص ببداية ونهاية داخل ملفه؟
  bool get hasClip => clipStart != null && clipEnd != null;

  /// طول المقطع المقصوص، أو `null` لملف يشغّل كله.
  Duration? get clipDuration => hasClip ? clipEnd! - clipStart! : null;

  @override
  bool operator ==(Object other) =>
      other is AudioTrack &&
      other.id == id &&
      other.uri == uri &&
      other.kind == kind &&
      other.clipStart == clipStart &&
      other.clipEnd == clipEnd;

  @override
  int get hashCode => Object.hash(id, uri, kind, clipStart, clipEnd);

  @override
  String toString() => 'AudioTrack($id, $kind)';
}

/// حالة المشغل الواحد في لحظة ما.
enum PlaybackStatus {
  /// لا مقطع محمّل، أو أوقف التشغيل وعاد لأول المقطع.
  idle,

  /// المقطع يحمّل أو ينتظر بياناته قبل بدء الصوت.
  loading,

  /// الصوت يعمل الآن.
  playing,

  /// الصوت متوقف مؤقتاً في موضعه.
  paused,

  /// انتهى المقطع ولم يوجد مقطع تالٍ.
  completed,

  /// تعذّر تشغيل المقطع؛ التفصيل في [PlayerSnapshot.errorMessage].
  error,
}

/// لقطة حالة المشغل الكاملة التي تبثها الخدمة للشاشات.
final class PlayerSnapshot {
  const PlayerSnapshot({
    required this.status,
    required this.track,
    required this.position,
    required this.duration,
    required this.speed,
    this.errorMessage,
    this.hasNext = false,
    this.hasPrevious = false,
  });

  /// الحالة الابتدائية قبل أي تشغيل.
  static const PlayerSnapshot initial = PlayerSnapshot(
    status: PlaybackStatus.idle,
    track: null,
    position: Duration.zero,
    duration: Duration.zero,
    speed: 1,
  );

  /// حالة التشغيل الحالية.
  final PlaybackStatus status;

  /// المقطع الحالي إن وجد.
  final AudioTrack? track;

  /// موضع التشغيل الحالي داخل المقطع.
  final Duration position;

  /// مدة المقطع الكلية، وصفر حتى تعرف من المشغل الأصلي.
  final Duration duration;

  /// سرعة التشغيل الحالية بين 0.5 و2.
  final double speed;

  /// رسالة خطأ عربية صالحة للعرض عند [PlaybackStatus.error].
  final String? errorMessage;

  /// هل يوجد مقطع تالٍ معروف ينتقل إليه زر التالي في الواجهة
  /// وإشعار التحكم معاً، من قائمة أو رد نداء التالي؟
  final bool hasNext;

  /// هل يوجد مقطع سابق معروف يرجع إليه زر السابق، من قائمة
  /// أو رد نداء السابق أو سجل ما شغّل في هذه الجلسة؟
  final bool hasPrevious;

  /// نسبة التقدم 0..1، وصفر إن لم تعرف المدة بعد.
  double get progress {
    if (duration <= Duration.zero) {
      return 0;
    }
    final double value = position.inMilliseconds / duration.inMilliseconds;
    return value.clamp(0, 1).toDouble();
  }

  /// هل الصوت يعمل الآن؟
  bool get isPlaying => status == PlaybackStatus.playing;

  @override
  String toString() =>
      'PlayerSnapshot($status, ${track?.id}, $position/$duration, x$speed)';
}

/// حالة تنزيل واحد.
enum DownloadStatus {
  /// التنزيل جارٍ وتتقدم بايتاته.
  downloading,

  /// اكتمل التنزيل وحفظ الملف في الذاكرة العامة.
  completed,

  /// ألغي التنزيل بطلب المستخدم ولم يبق ملف ناقص.
  cancelled,

  /// تعذّر التنزيل؛ التفصيل في [DownloadProgress.errorMessage].
  error,
}

/// ملف صوتي محفوظ في ذاكرة الهاتف العامة الظاهرة، يبقى بعد حذف
/// التطبيق لأنه في مجلد Music العام لا في مساحة التطبيق الخاصة.
@immutable
final class DownloadedAudioFile {
  const DownloadedAudioFile({
    required this.fileName,
    required this.uri,
    required this.sizeBytes,
    required this.kind,
  });

  /// اسم الملف كما هو محفوظ، مثل `العفاسي - 112 الإخلاص.mp3`.
  final String fileName;

  /// معرّف `content://` على Android 10 فأحدث، أو المسار المطلق
  /// على الأقدم.
  final String uri;

  /// حجم الملف بالبايت.
  final int sizeBytes;

  /// [AudioSourceKind.mediaStore] أو [AudioSourceKind.localFile].
  final AudioSourceKind kind;

  /// يحوّل الملف المحفوظ إلى مقطع جاهز للتشغيل من الذاكرة.
  AudioTrack toTrack({
    required String id,
    required String title,
    String? reciterName,
    int? surahNumber,
    int? ayahNumber,
    Duration? clipStart,
    Duration? clipEnd,
  }) {
    return AudioTrack(
      id: id,
      title: title,
      uri: uri,
      kind: kind,
      reciterName: reciterName,
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
      clipStart: clipStart,
      clipEnd: clipEnd,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DownloadedAudioFile &&
      other.fileName == fileName &&
      other.uri == uri &&
      other.sizeBytes == sizeBytes &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(fileName, uri, sizeBytes, kind);

  @override
  String toString() => 'DownloadedAudioFile($fileName, $sizeBytes)';
}

/// تقدم تنزيل واحد في لحظة ما، يبث حتى حالة نهائية واحدة:
/// مكتمل أو ملغي أو خطأ.
final class DownloadProgress {
  const DownloadProgress({
    required this.downloadId,
    required this.fileName,
    required this.receivedBytes,
    required this.totalBytes,
    required this.status,
    this.file,
    this.errorMessage,
  });

  /// معرّف التنزيل، وهو اسم الملف نفسه بعد تنظيفه.
  final String downloadId;

  /// اسم الملف الهدف في مجلد Music/هامش المصحف.
  final String fileName;

  /// البايتات المستلمة حتى الآن.
  final int receivedBytes;

  /// الحجم الكلي إن أعلنه المصدر، وإلا `null`.
  final int? totalBytes;

  /// حالة التنزيل الحالية.
  final DownloadStatus status;

  /// الملف المحفوظ عند [DownloadStatus.completed].
  final DownloadedAudioFile? file;

  /// رسالة خطأ عربية صالحة للعرض عند [DownloadStatus.error].
  final String? errorMessage;

  /// نسبة التقدم 0..1 إن عرف الحجم الكلي، وإلا `null` ليعرض
  /// مؤشر غير محدد النسبة.
  double? get fraction {
    final int? total = totalBytes;
    if (total == null || total <= 0) {
      return status == DownloadStatus.completed ? 1 : null;
    }
    return (receivedBytes / total).clamp(0, 1).toDouble();
  }

  /// هل وصل التنزيل لحالة نهائية؟
  bool get isFinished => status != DownloadStatus.downloading;

  @override
  String toString() =>
      'DownloadProgress($fileName, $status, $receivedBytes/$totalBytes)';
}

/// خطأ محرك الصوت أو التنزيل برسالة عربية صالحة للعرض كما هي.
final class AudioException implements Exception {
  const AudioException(this.message, {this.code});

  /// رسالة عربية عامة للمستخدم، بلا تفاصيل تقنية.
  final String message;

  /// رمز تقني ثابت للتشخيص والسجلات، لا يعرض للمستخدم.
  final String? code;

  @override
  String toString() => 'AudioException($code): $message';
}
