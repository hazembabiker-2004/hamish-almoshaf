/// واجهة خدمة الصوت التي تربط بها واجهة القراء أزرارها، ومحوّلها
/// الحقيقي إلى محرك الصوت والتنزيل في `lib/core/audio`.
///
/// حالة مشغل واحدة فقط: [ReciterAudioGateway.playbackState] هي
/// مصدر الحقيقة الوحيد لشريط المشغل وصفحة القارئ ولوح تعلّم
/// التلاوة، فلا يتشغل موضعان معاً ولا تتناقض الحالات الظاهرة.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/ayah_mirror.dart';
import 'package:hamish_almushaf/features/reciters/ayah_zip_source.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// طلب تشغيل أو تنزيل واحد: سورة كاملة، أو آية واحدة في تعلّم التلاوة.
class AudioTrackRequest {
  const AudioTrackRequest({
    required this.reciterId,
    required this.reciterName,
    required this.surahNumber,
    required this.surahName,
    this.ayahNumber,
    this.audioUrl,
    this.fallbackAudioUrl,
    this.downloadAllowed = false,
    this.downloadBlockReason,
    this.needsReferer = false,
    this.ayahTeacher,
    this.photoAsset,
    this.portraitSeed = 0,
  });

  /// طلب سورة لقارئ من الكتالوج، برابطه وحقوقه كما وثّقت.
  factory AudioTrackRequest.forReciter(Reciter reciter, int surahNumber) {
    return AudioTrackRequest(
      reciterId: reciter.id,
      reciterName: reciter.name,
      surahNumber: surahNumber,
      surahName: kSurahNames[surahNumber - 1],
      audioUrl: reciter.surahAudioUrl(surahNumber),
      downloadAllowed: reciter.downloadAllowed,
      downloadBlockReason: reciter.downloadAllowed ? null : reciter.rightsNote,
      needsReferer: reciter.needsReferer,
      photoAsset: reciter.photoAsset,
      portraitSeed: reciter.portraitSeed,
    );
  }

  /// طلب آية واحدة لشيخ آية بآية: ملفها المفرد من حزمة
  /// إصدار المصدر v1.0 أولاً، فإن تعذر فبث حي لمقطعها من
  /// ملف السورة الكامل على archive.org بتوقيتات المصدر
  /// نفسه. الآية 0 هي البسملة حيث توجد. تنزيلها مسموح
  /// بترخيص المصدر CC BY-NC-ND 4.0: ملف المصدر نفسه
  /// بايتاً ببايت إلى ذاكرة الهاتف العامة بلا قص ولا
  /// تعديل وبالنسبة، فيظهر منزّلاً ويشغّل بلا إنترنت.
  /// يرمي [ArgumentError] إن لم يكن القارئ من المشايخ
  /// الثلاثة أو الآية غير موجودة.
  factory AudioTrackRequest.forTeacherAyah(
    Reciter teacher,
    int surahNumber,
    int ayahNumber,
  ) {
    final AyahTeacher? ayahTeacher = teacher.ayahTeacher;
    if (ayahTeacher == null) {
      throw ArgumentError.value(
        teacher.id,
        'teacher',
        'ليس من مشايخ آية بآية الثلاثة',
      );
    }
    // تحقق وجود السورة والآية أو البسملة قبل تركيب أي رابط.
    AyahAudioMirror.fileName(surahNumber, ayahNumber);
    return AudioTrackRequest(
      reciterId: teacher.id,
      reciterName: teacher.name,
      surahNumber: surahNumber,
      surahName: kSurahNames[surahNumber - 1],
      ayahNumber: ayahNumber,
      audioUrl: surahFileUrl(ayahTeacher, surahNumber),
      downloadAllowed: true,
      ayahTeacher: ayahTeacher,
      photoAsset: teacher.photoAsset,
      portraitSeed: teacher.portraitSeed,
    );
  }

  final String reciterId;
  final String reciterName;
  final int surahNumber;
  final String surahName;

  /// رقم الآية في درس تعلّم التلاوة، و`null` لتشغيل السورة كاملة.
  final int? ayahNumber;

  /// رابط الملف المتحقق منه على نمط مصدر القارئ، أو `null` إن
  /// لم يثبت رابط مباشر فلا تشغيل ولا تنزيل ولا ادعاء.
  final String? audioUrl;

  /// رابط بديل للملف نفسه يجرب إن تعذر الأساسي، أو `null` بلا
  /// بديل. طلب الآية الحية بلا بديل ملف؛ بديله في توقيتاته
  /// (jsDelivr) لا في ملف السورة.
  final String? fallbackAudioUrl;

  /// هل يجوز تنزيل هذه التلاوة إلى تخزين الهاتف العام بحقوقها؟
  final bool downloadAllowed;

  /// سبب منع التنزيل مكتوباً إن كان ممنوعاً. سور الكتالوج
  /// وآيات مشايخ آية بآية كلها مسموحة التنزيل بأمر حازم
  /// 2026-12-30 وبتراخيص مصادرها؛ المنع لطلب بلا سماح
  /// صريح في طلبه وحده.
  final String? downloadBlockReason;

  /// مصدره يشترط ترويسة Referer من IslamWeb ليعطي الصوت.
  final bool needsReferer;

  /// شيخ آية بآية صاحب الطلب إن كان طلب آية حية، به تجلب
  /// البوابة توقيتاته وتبني مقطع الآية؛ `null` لطلب سورة.
  final AyahTeacher? ayahTeacher;

  /// صورة القارئ الحقيقية المرخصة المحلية إن وجدت، تعرض في
  /// شريط المشغل ولوحه وتسلم للأصلي عملاً فنياً لإشعار
  /// التحكم وشاشة القفل والودجت؛ `null` يعني البورتريه
  /// المرسوم داخل التطبيق وأيقونة التطبيق خارجه، فلا صورة
  /// مولدة تقدم على أنها الشيخ.
  final String? photoAsset;

  /// بذرة البورتريه المرسوم عند غياب الصورة المرخصة.
  final int portraitSeed;

  /// مفتاح ثابت يميز هذا الطلب في حالة المشغل وحالات التنزيل.
  String get key => ayahNumber == null
      ? '$reciterId:$surahNumber'
      : '$reciterId:$surahNumber:$ayahNumber';

  /// هل هذا طلب بسملة مفردة (الآية 0)؟
  bool get isBasmala => ayahNumber == 0;

  /// ترويسات مصدره للتشغيل والتنزيل معاً: Referer من
  /// IslamWeb لما يشترطه مصدره وإلا ردّ صفحة لا صوتاً،
  /// فلا ينزّل وضاح صفحة على أنها سورة.
  Map<String, String> get sourceHeaders => needsReferer
      ? const <String, String>{'Referer': 'https://audio.islamweb.net/'}
      : const <String, String>{};

  /// وصف عربي قصير لشريط المشغل.
  String get label => ayahNumber == null
      ? '$reciterName · سورة $surahName'
      : isBasmala
          ? '$reciterName · سورة $surahName · البسملة'
          : '$reciterName · سورة $surahName · الآية $ayahNumber';

  /// عنوان المقطع في المشغل وبيانات الملف المنزّل الوصفية.
  String get trackTitle => ayahNumber == null
      ? 'سورة $surahName'
      : isBasmala
          ? 'سورة $surahName · البسملة'
          : 'سورة $surahName · الآية $ayahNumber';

  /// اسم الملف العربي في Music/هامش المصحف عند التنزيل، وبه
  /// يفحص وجود المنزّل قبل التشغيل فيُشغَّل من الهاتف نفسه.
  /// ملف الآية يحمل رقمها SSSAAA فلا يلتبس بملف السورة ولا
  /// بآية أخرى من السورة نفسها.
  String get downloadFileName {
    final String surah = surahNumber.toString().padLeft(3, '0');
    if (ayahNumber == null) {
      return '$reciterName - $surah $surahName.mp3';
    }
    final String ayah = ayahNumber!.toString().padLeft(3, '0');
    final String what = isBasmala ? 'البسملة' : 'الآية $ayahNumber';
    return '$reciterName - $surah$ayah $surahName $what.mp3';
  }
}

/// حالة المشغل الواحدة الظاهرة في الواجهة.
enum AudioPlaybackStatus { idle, loading, playing, paused, unavailable, error }

/// لقطة حالة المشغل: ما يُشغَّل الآن وبأي حالة.
class AudioPlaybackState {
  const AudioPlaybackState({
    required this.status,
    this.request,
    this.message,
    this.completed = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1,
    this.hasNext = false,
    this.hasPrevious = false,
    this.buffering = false,
  });

  const AudioPlaybackState.idle()
      : status = AudioPlaybackStatus.idle,
        request = null,
        message = null,
        completed = false,
        position = Duration.zero,
        duration = Duration.zero,
        speed = 1,
        hasNext = false,
        hasPrevious = false,
        buffering = false;

  final AudioPlaybackStatus status;

  /// الطلب الحالي، و`null` عند الخمول التام.
  final AudioTrackRequest? request;

  /// رسالة عربية تظهر للمستخدم عند عدم التوفر أو الخطأ.
  final String? message;

  /// انتهى المقطع فعلاً ووصل المشغل لنهايته؛ به يقود لوح
  /// تعلّم التلاوة تكرار الآية، لا بمؤقت كلمات تقديري.
  final bool completed;

  /// موضع التشغيل داخل المقطع الحالي: داخل الآية وحدها
  /// لمقطع آية حي، وداخل ملف السورة لتشغيل سورة كاملة.
  /// به تتابع الواجهة الكلمة والآية ويتحرك شريط التقدم.
  final Duration position;

  /// مدة المقطع الحالي، وصفر حتى تعرف من المشغل.
  final Duration duration;

  /// سرعة التشغيل الحالية.
  final double speed;

  /// هل يعرف المشغل مقطعاً تالياً أو سابقاً لزرّي التحكم؟
  final bool hasNext;
  final bool hasPrevious;

  /// الصوت في حالة تشغيل لكن بياناته توقفت مؤقتاً؛ موضعه لا
  /// يتقدم فعلاً فتقف المتابعة والتقدم عنده حتى يعود.
  final bool buffering;

  /// كسر التقدم 0..1، وصفر إن لم تعرف المدة بعد.
  double get progress {
    if (duration <= Duration.zero) {
      return 0;
    }
    final double value = position.inMilliseconds / duration.inMilliseconds;
    return value.clamp(0, 1).toDouble();
  }

  bool get isPlaying => status == AudioPlaybackStatus.playing;
  bool get isPaused => status == AudioPlaybackStatus.paused;

  /// هل هذا الطلب بعينه هو الحالي في المشغل؟
  bool isCurrent(AudioTrackRequest other) => request?.key == other.key;
}

/// حالة تنزيل واحدة إلى تخزين الهاتف العام.
enum AudioDownloadStatus {
  /// يفحص وجود الملف على الهاتف الآن، فلا يدّعى غيابه قبل الفحص.
  checking,
  notDownloaded,
  downloading,
  downloaded,
  unavailable,
  error,
}

/// لقطة حالة تنزيل واحدة مع تقدمها وحجم ملفها إن عُرفا.
class AudioDownloadState {
  const AudioDownloadState({
    required this.status,
    this.progress,
    this.message,
    this.sizeBytes,
    this.receivedBytes,
    this.totalBytes,
  });

  const AudioDownloadState.notDownloaded()
      : status = AudioDownloadStatus.notDownloaded,
        progress = null,
        message = null,
        sizeBytes = null,
        receivedBytes = null,
        totalBytes = null;

  final AudioDownloadStatus status;

  /// تقدم التنزيل 0..1 إن أبلغه التنفيذ.
  final double? progress;

  /// سبب مكتوب عند عدم التوفر أو الخطأ، تعرضه الواجهة كما هو.
  final String? message;

  /// حجم الملف المنزّل على الهاتف بالبايت عند [downloaded]،
  /// لتعرضه الواجهة ومجموع إدارة التنزيلات بلا تخمين.
  final int? sizeBytes;

  /// المستلم حتى الآن والحجم الكلي بالبايت أثناء التنزيل،
  /// إن أعلنهما المصدر، لعرض تقدم السورة الجارية بحجمها
  /// لا بنسبتها وحدها في تنزيل الكل.
  final int? receivedBytes;
  final int? totalBytes;

  bool get isDownloaded => status == AudioDownloadStatus.downloaded;
  bool get isDownloading => status == AudioDownloadStatus.downloading;
}

/// حجم ملف منزّل بصيغة عربية قصيرة لإدارة التنزيلات:
/// بايت أو كيلوبايت أو ميغابايت برقم واحد بعد الفاصلة.
String formatDownloadSize(int bytes) {
  if (bytes < 1024) {
    return '$bytes بايت';
  }
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} كيلوبايت';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميغابايت';
}

/// يجلب نص توقيتات شيخ من رابط واحد، أو يرمي عند التعذر.
typedef AyahTimingsFetcher = Future<String> Function(Uri url);

/// تخزين محلي لنص توقيتات كل شيخ بعد جلبها مرة واحدة.
abstract interface class AyahTimingsStore {
  /// النص المخزن للشيخ، أو `null` إن لم يجلب بعد.
  Future<String?> read(AyahTeacher teacher);

  /// يحفظ نص توقيتات الشيخ المتحقق منه.
  Future<void> write(AyahTeacher teacher, String jsonText);
}

/// تخزين التوقيتات في SharedPreferences بمفتاح مصدّر لكل شيخ؛
/// النص 141–144KB فيبقى بعد إغلاق التطبيق ولا يجلب إلا مرة.
final class SharedPreferencesAyahTimingsStore implements AyahTimingsStore {
  const SharedPreferencesAyahTimingsStore();

  static String _key(AyahTeacher teacher) =>
      'ayah_timings_v1_${teacher.mirrorId}';

  @override
  Future<String?> read(AyahTeacher teacher) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key(teacher));
  }

  @override
  Future<void> write(AyahTeacher teacher, String jsonText) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(teacher), jsonText);
  }
}

/// جالب التوقيتات الحقيقي: HTTPS بلا مفاتيح، مهلة محدودة،
/// وسقف حجم فلا يقبل ملفاً غريباً مكان التوقيتات.
Future<String> _fetchTimingsText(Uri url) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..userAgent = 'HamishAlMushaf/0.1.0';
  try {
    final HttpClientRequest request =
        await client.getUrl(url).timeout(const Duration(seconds: 20));
    final HttpClientResponse response =
        await request.close().timeout(const Duration(seconds: 20));
    if (response.statusCode != HttpStatus.ok) {
      throw AudioException(
        'تعذّر جلب توقيتات الآية الآن، حاول مرة أخرى.',
        code: 'ayah_timings_http_${response.statusCode}',
      );
    }
    final List<int> bytes = <int>[];
    await for (final List<int> chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length > 1024 * 1024) {
        throw const AudioException(
          'تعذّر جلب توقيتات الآية الآن، حاول مرة أخرى.',
          code: 'ayah_timings_too_large',
        );
      }
    }
    return utf8.decode(bytes);
  } finally {
    client.close(force: true);
  }
}

/// توقيتات المشايخ الثلاثة: تجلب مرة واحدة من وسم v1.0
/// (raw أساسي وjsDelivr بديل)، تتحقق 114/6,236/112 قبل
/// الاستعمال، تخزن محلياً، وتبقى في الذاكرة عمر البوابة.
/// المخزن الفاسد أو القديم لا يستعمل؛ يجلب من جديد ويستبدل.
class AyahTimingsRepository {
  AyahTimingsRepository({
    AyahTimingsFetcher? fetcher,
    AyahTimingsStore? store,
  })  : _fetcher = fetcher ?? _fetchTimingsText,
        _store = store ?? const SharedPreferencesAyahTimingsStore();

  final AyahTimingsFetcher _fetcher;
  final AyahTimingsStore _store;
  final Map<AyahTeacher, AyahTimings> _cache = <AyahTeacher, AyahTimings>{};
  final Map<AyahTeacher, Future<AyahTimings>> _inFlight =
      <AyahTeacher, Future<AyahTimings>>{};

  /// مقطع آية واحدة لشيخ، بجلب توقيتاته إن لم تكن حاضرة.
  Future<AyahSegment> segment(
    AyahTeacher teacher,
    int surahNumber,
    int ayahNumber,
  ) async {
    final AyahTimings timings = await load(teacher);
    return timings.segment(surahNumber, ayahNumber);
  }

  /// توقيتات الشيخ متحققاً منها، من الذاكرة أو التخزين المحلي
  /// أو الجلب مرة واحدة. طلبان متزامنان يتشاركان جلباً واحداً.
  Future<AyahTimings> load(AyahTeacher teacher) {
    final AyahTimings? cached = _cache[teacher];
    if (cached != null) {
      return Future<AyahTimings>.value(cached);
    }
    return _inFlight.putIfAbsent(teacher, () async {
      try {
        return await _load(teacher);
      } finally {
        _inFlight.remove(teacher)?.ignore();
      }
    });
  }

  Future<AyahTimings> _load(AyahTeacher teacher) async {
    try {
      final String? stored = await _store.read(teacher);
      if (stored != null) {
        try {
          final AyahTimings timings = AyahTimings.parse(teacher, stored);
          _cache[teacher] = timings;
          return timings;
        } on FormatException {
          // مخزن فاسد أو لنسخة أخرى: لا يستعمل، ويستبدل بجلب
          // متحقق منه تحت.
        }
      }
    } on Object {
      // تعذر قراءة التخزين المحلي لا يمنع الجلب.
    }
    for (final String url in timingsUrls(teacher)) {
      try {
        final String text = await _fetcher(Uri.parse(url));
        final AyahTimings timings = AyahTimings.parse(teacher, text);
        _cache[teacher] = timings;
        try {
          await _store.write(teacher, text);
        } on Object {
          // تعذر الحفظ لا يمنع البث؛ تجلب مرة أخرى عند الحاجة.
        }
        return timings;
      } on Object {
        // الأساسي تعذر أو فسد: يجرب البديل للبايتات نفسها.
        continue;
      }
    }
    throw const AudioException(
      'تعذّر جلب توقيتات الآية الآن، حاول مرة أخرى.',
      code: 'ayah_timings_unavailable',
    );
  }
}

/// عقد خدمة الصوت كما تحتاجه واجهة القراء، لا أكثر.
abstract interface class ReciterAudioGateway {
  /// حالة المشغل الواحدة؛ كل الواجهات تسمعها ولا حالة محلية موازية.
  ValueListenable<AudioPlaybackState> get playbackState;

  /// حالات التنزيل بمفتاح [AudioTrackRequest.key].
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates;

  /// تشغيل الطلب، مستبدلاً ما قبله في المشغل الواحد.
  Future<void> play(AudioTrackRequest request);

  /// إيقاف مؤقت لما يُشغَّل الآن.
  Future<void> pause();

  /// استئناف ما أُوقف مؤقتاً.
  Future<void> resume();

  /// إيقاف كامل وإخلاء المشغل.
  Future<void> stop();

  /// سرعة المشغل الفعلية (1 طبيعية)؛ تضبطها أزرار سرعة
  /// تعلّم التلاوة وتبقى للمقاطع التالية حتى تغيّر.
  Future<void> setSpeed(double speed);

  /// نقل موضع التشغيل داخل المقطع الحالي (الآية أو السورة).
  Future<void> seek(Duration position);

  /// المقطع التالي المعروف عند المشغل: سورة تالية لقارئ،
  /// ولا تالي لآية درس حتى لا يقطع الترديد.
  Future<void> next();

  /// المقطع السابق: آية سابقة في الدرس أو سورة سابقة.
  Future<void> previous();

  /// توقيتات آية بآية لشيخ من الثلاثة متحققاً منها، لمتابعة
  /// الآية الجارية داخل سورة كاملة؛ `null` إن تعذر جلبها
  /// فلا متابعة مدّعاة بلا توقيتات.
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher);

  /// تنزيل طلب السورة أو الآية إلى تخزين الهاتف العام.
  /// سور القراء كلهم مسموحة بأمر حازم 2026-12-30، وآية
  /// شيخ آية بآية تنزّل ملف مصدرها نفسه بايتاً ببايت
  /// بترخيصه CC BY-NC-ND 4.0 مع النسبة وبلا تعديل.
  Future<void> download(AudioTrackRequest request);
}

/// إدارة التنزيلات فوق بوابة الصوت: فحص ما على الهاتف فعلاً
/// عند فتح صفحة القارئ فتظهر السور المنزّلة منزّلة بحجمها
/// ولو نزّلت في جلسة سابقة، وإلغاء الجاري، وحذف المنزّل.
/// عقد منفصل حتى لا تنكسر محاكاة البوابة في اختبارات غيرها.
abstract interface class ReciterDownloadManager {
  /// يفحص ملفات الطلبات في Music/هامش المصحف ويحدّث
  /// [ReciterAudioGateway.downloadStates]: منزّلة بحجمها إن
  /// وجدت، وغير منزّلة إن غابت، ولا يمس جارياً تنزيله.
  Future<void> refreshDownloadedStates(
    Iterable<AudioTrackRequest> requests,
  );

  /// يلغي تنزيل الطلب الجاري ويحذف أثره الناقص؛ يعيد هل
  /// وجد تنزيلاً جارياً أصلاً. ترجع حالته غير منزّلة لا خطأ.
  Future<bool> cancelDownload(AudioTrackRequest request);

  /// يحذف ملف الطلب المنزّل من تخزين الهاتف العام ويرجع
  /// حالته غير منزّلة؛ يعيد هل حذف فعلاً.
  Future<bool> deleteDownload(AudioTrackRequest request);
}

/// المحوّل الحقيقي: يربط واجهة القراء بـ[AudioPlayerService]
/// و[DownloadService] من `lib/core/audio`.
///
/// - التشغيل من الملف المنزّل في Music/هامش المصحف إن وجد،
///   وإلا من رابط المصدر المتحقق منه، بترويسة Referer لما
///   يشترطها مصدره (وضاح عند IslamWeb).
/// - عند انتهاء السورة ينتقل تلقائياً إلى السورة التالية
///   المتاحة عند القارئ نفسه في قائمته الفعلية، فيتخطى غياب
///   المختارات ولا يقف عند سورة لا ملف لها.
/// - التنزيل باسم عربي إلى التخزين العام لكل قراء الكتالوج
///   بأمر حازم 2026-12-30، بترويسات مصدره عند حاجته،
///   وإدارته: فحص المنزّل عند فتح الصفحة وإلغاء وحذف.
/// - طلب آية واحدة يشغّل ملفها المنزّل في التخزين العام
///   أولاً إن وجد، وإلا ملفها المفرد من حزمة إصدار المصدر
///   v1.0، فإن تعذر فمقطعها الحي من ملف السورة الكامل على
///   archive.org بتوقيتات المصدر: تجلب التوقيتات مرة (raw
///   ثم jsDelivr بديلاً) وتخزن محلياً وتتحقق 114/6,236/112،
///   ويقفز المشغل لبداية الآية ويقف عند نهايتها، وتكرار
///   الآية نفسها قفز لبدايتها بلا إعادة تحميل. لا يشغّل
///   سورة كاملة مدعياً أنها آية، وتنزيل الآية يصدّر ملف
///   المصدر نفسه بايتاً ببايت إلى التخزين العام.
class CoreReciterAudioGateway
    implements ReciterAudioGateway, ReciterDownloadManager {
  CoreReciterAudioGateway({
    AudioPlayerService? player,
    DownloadService? downloads,
    AyahTimingsRepository? timings,
    AyahZipSource? ayahZip,
  })  : _injectedPlayer = player,
        _injectedDownloads = downloads,
        _timings = timings ?? AyahTimingsRepository(),
        _ayahZip = ayahZip ?? AyahZipSource() {
    // استماع دائم للمشغل الواحد من الإنشاء: شريط المشغل في
    // كل الشاشات والمصحف يريان ما بدأ من أي باب أو من
    // إشعار التحكم، لا ما بدأ من هذه البوابة وحدها.
    _listenToPlayer(_player);
  }

  final AudioPlayerService? _injectedPlayer;
  final DownloadService? _injectedDownloads;
  final AyahTimingsRepository _timings;
  final AyahZipSource _ayahZip;
  StreamSubscription<PlayerSnapshot>? _playerSubscription;
  final Map<String, AudioTrackRequest> _requestsByKey =
      <String, AudioTrackRequest>{};

  /// طلب تشغيل يجهز (توقيتات أو فحص ملف) ولم يصل المشغل بعد؛
  /// إيقاف مؤقت أو كامل أو طلب أحدث يلغيه فلا يبدأ صوت ألغاه
  /// المستخدم، واستئنافه يعيد تشغيله هو لا مقطعاً قبله.
  int _playToken = 0;
  AudioTrackRequest? _pendingRequest;

  /// تنزيلات آيات ألغيت أثناء جلب ملفها من حزمة المصدر
  /// قبل بدء حفظها العام، فلا تحفظ بعد إلغائها.
  final Set<String> _cancelledAyahDownloads = <String>{};

  final ValueNotifier<AudioPlaybackState> _playback =
      ValueNotifier<AudioPlaybackState>(const AudioPlaybackState.idle());
  final ValueNotifier<Map<String, AudioDownloadState>> _downloadsState =
      ValueNotifier<Map<String, AudioDownloadState>>(
    const <String, AudioDownloadState>{},
  );

  AudioPlayerService get _player =>
      _injectedPlayer ?? AudioPlayerService.instance;
  DownloadService get _downloads =>
      _injectedDownloads ?? DownloadService.instance;

  @override
  ValueListenable<AudioPlaybackState> get playbackState => _playback;

  @override
  ValueListenable<Map<String, AudioDownloadState>> get downloadStates =>
      _downloadsState;

  void _listenToPlayer(AudioPlayerService player) {
    _playerSubscription ??= player.stateStream.listen(_onPlayerSnapshot);
  }

  void _onPlayerSnapshot(PlayerSnapshot snapshot) {
    final AudioTrack? track = snapshot.track;
    // طلب جديد يجهز أو أوقف أثناء تجهيزه: أحداث المقطع قبله
    // (نبض موضعه مثلاً) لا ترجع الشاشات إليه فوق الطلب
    // الجديد، فلا تتناقض الواجهة مع ما ضغطه المستخدم.
    final AudioTrackRequest? pending = _pendingRequest;
    if (pending != null && track?.id != pending.key) {
      return;
    }
    if (track == null || snapshot.status == PlaybackStatus.idle) {
      if (_playback.value.status != AudioPlaybackStatus.unavailable) {
        _playback.value = const AudioPlaybackState.idle();
      }
      return;
    }
    final AudioTrackRequest? request =
        _requestsByKey[track.id] ?? _requestFromTrack(track);
    if (request == null) {
      return;
    }
    _requestsByKey[track.id] = request;
    if (_pendingRequest?.key == track.id &&
        snapshot.status != PlaybackStatus.loading) {
      _pendingRequest = null;
    }
    // مقطع بدأ من إشعار التحكم أو استعيد بعد إغلاق التطبيق
    // بلا ردّي نداء في هذه الجلسة: تربطهما البوابة بلا
    // مقاطعة صوته فيعمل التالي والسابق والانتقال التلقائي.
    _player.attachTrackProviders(
      nextTrackProvider: _nextTrack,
      previousTrackProvider: _previousTrack,
    );
    _playback.value = AudioPlaybackState(
      status: switch (snapshot.status) {
        PlaybackStatus.loading => AudioPlaybackStatus.loading,
        PlaybackStatus.playing => AudioPlaybackStatus.playing,
        // انتهت آخر سورة متاحة: تبقى ظاهرة متوقفة ليستأنفها.
        PlaybackStatus.paused ||
        PlaybackStatus.completed =>
          AudioPlaybackStatus.paused,
        PlaybackStatus.error => AudioPlaybackStatus.error,
        PlaybackStatus.idle => AudioPlaybackStatus.idle,
      },
      request: request,
      message: snapshot.errorMessage,
      completed: snapshot.status == PlaybackStatus.completed,
      position: snapshot.position,
      duration: snapshot.duration,
      speed: snapshot.speed,
      hasNext: snapshot.hasNext,
      hasPrevious: snapshot.hasPrevious,
      buffering: snapshot.buffering,
    );
  }

  /// طلب مقطع بدأ من بوابة أخرى أو من إشعار التحكم: يبنى
  /// من مفتاح المقطع وبياناته وكتالوج القراء، فتظهر صورته
  /// وسورته وآيته في كل الشاشات ولو لم تبدأه هذه البوابة.
  AudioTrackRequest? _requestFromTrack(AudioTrack track) {
    final List<String> parts = track.id.split(':');
    if (parts.length < 2) {
      return null;
    }
    final int? surah = int.tryParse(parts[1]);
    final int? ayah = parts.length > 2 ? int.tryParse(parts[2]) : null;
    if (surah == null || surah < 1 || surah > 114) {
      return null;
    }
    final Reciter? reciter = reciterById(parts[0]);
    if (reciter == null) {
      return AudioTrackRequest(
        reciterId: parts[0],
        reciterName: track.reciterName ?? 'تلاوة',
        surahNumber: surah,
        surahName: kSurahNames[surah - 1],
        ayahNumber: ayah,
        audioUrl: track.uri,
      );
    }
    if (ayah != null && reciter.ayahTeacher != null) {
      try {
        return AudioTrackRequest.forTeacherAyah(reciter, surah, ayah);
      } on ArgumentError {
        return null;
      }
    }
    return AudioTrackRequest.forReciter(reciter, surah);
  }

  void _setDownload(String key, AudioDownloadState state) {
    _downloadsState.value = <String, AudioDownloadState>{
      ..._downloadsState.value,
      key: state,
    };
  }

  AudioTrack _remoteTrack(AudioTrackRequest request, {String? url}) {
    return AudioTrack.remote(
      id: request.key,
      title: request.trackTitle,
      uri: url ?? request.audioUrl!,
      reciterName: request.reciterName,
      surahNumber: request.surahNumber,
      ayahNumber: request.ayahNumber,
      reciterId: request.reciterId,
      reciterPhotoAsset: request.photoAsset,
      surahName: request.surahName,
      // سور عبد الحليم حسين تبدأ بوسم ID3 نحو 1.56MB قبل
      // أول صوت؛ تجاوزه في المحرك يختصر بدء التشغيل على
      // الاتصال البطيء بلا تغيير في التلاوة أو التتبع.
      skipId3: request.reciterId == 'abdul-halim-hussein',
      headers: request.sourceHeaders,
    );
  }

  /// مقطع الآية الحي جاهزاً للمحرك: ملف السورة الكامل وقص
  /// الآية داخله، فيقفز المشغل لبدايتها ويقف عند نهايتها.
  AudioTrack _segmentTrack(AudioTrackRequest request, AyahSegment segment) {
    return AudioTrack.remote(
      id: request.key,
      title: request.trackTitle,
      uri: segment.surahUrl,
      reciterName: request.reciterName,
      surahNumber: request.surahNumber,
      ayahNumber: request.ayahNumber,
      clipStart: segment.start,
      clipEnd: segment.end,
      // بديل المقطع لعبد الحليم يتجاوز وسم ID3 الضخم قبل
      // أول صوت، فلا يعود الانتظار الذي أصلح بملف الآية.
      skipId3: segment.teacher == AyahTeacher.halim,
      reciterId: request.reciterId,
      reciterPhotoAsset: request.photoAsset,
      surahName: request.surahName,
    );
  }

  /// مقطع آية المعلّم: ملف الآية المفرد من حزمة إصدار
  /// المصدر أولاً (نحو 64kbps ويخزن محلياً فيبدأ فوراً
  /// ويكرر من الذاكرة)، فإن تعذر فمقطعها الحي من ملف
  /// السورة الكامل بتوقيتات المصدر كما كان. الموضع والمدة
  /// داخل الآية وحدها في الحالين فلا ينكسر تتبع الكلمة
  /// ولا التكرار ولا الانتقال.
  Future<AudioTrack> _teacherTrack(AudioTrackRequest request) async {
    final AyahTeacher teacher = request.ayahTeacher!;
    // المنزّلة في ذاكرة الهاتف العامة أولاً: تشغّل بلا
    // إنترنت ولو حذفت ذاكرة التطبيق المؤقتة، وفحصها لا
    // يحجب بدء الصوت إن تأخر كما في فحص السور.
    try {
      final DownloadedAudioFile? saved =
          await _downloads.findDownloaded(request.downloadFileName).timeout(
                const Duration(milliseconds: 700),
                onTimeout: () => null,
              );
      if (saved != null) {
        _setDownload(
          request.key,
          AudioDownloadState(
            status: AudioDownloadStatus.downloaded,
            sizeBytes: saved.sizeBytes,
          ),
        );
        return saved.toTrack(
          id: request.key,
          title: request.trackTitle,
          reciterName: request.reciterName,
          reciterId: request.reciterId,
          reciterPhotoAsset: request.photoAsset,
          surahNumber: request.surahNumber,
          surahName: request.surahName,
          ayahNumber: request.ayahNumber,
        );
      }
    } on Object {
      // تعذر فحص المنزّلة لا يمنع التشغيل من المصدر.
    }
    try {
      final File file = await _ayahZip
          .ayahFile(teacher, request.surahNumber, request.ayahNumber!)
          .timeout(const Duration(seconds: 35));
      return AudioTrack.localFile(
        id: request.key,
        title: request.trackTitle,
        uri: file.path,
        reciterName: request.reciterName,
        surahNumber: request.surahNumber,
        ayahNumber: request.ayahNumber,
        reciterId: request.reciterId,
        reciterPhotoAsset: request.photoAsset,
        surahName: request.surahName,
      );
    } on Object {
      // تعذر ملف الآية المفرد أو تأخره: بث المقطع الحي بديلاً
      // بتوقيتات متحقق منها؛ بلا توقيت لا بث ولا ادعاء، ولا
      // يشغّل ملف السورة كاملاً مكان الآية أبداً.
      final AyahSegment segment = await _timings.segment(
        teacher,
        request.surahNumber,
        request.ayahNumber!,
      );
      return _segmentTrack(request, segment);
    }
  }

  /// يجهز ملف الآية التالية في الدرس أثناء تشغيل الحالية،
  /// فلا ينتظر الطالب الشبكة عند انتقاله إليها.
  void _prefetchNextAyah(AudioTrackRequest request) {
    final AyahTeacher? teacher = request.ayahTeacher;
    final int? ayah = request.ayahNumber;
    if (teacher == null || ayah == null) {
      return;
    }
    final int next = ayah + 1;
    if (next >= 1 && next <= kSurahAyahCounts[request.surahNumber - 1]) {
      unawaited(_ayahZip.prefetch(teacher, request.surahNumber, next));
    }
  }

  /// مقطع الطلب: من المنزّل في التخزين العام إن وجد، وإلا رابط.
  Future<AudioTrack> _trackFor(AudioTrackRequest request) async {
    _requestsByKey[request.key] = request;
    if (request.downloadAllowed) {
      try {
        // فحص المنزّل لا يحجب بدء الصوت: إن تأخر فحص
        // MediaStore عن ٧٠٠ms بثّ من المصدر مباشرة، فالتشغيل
        // الفوري أولى من توفير بيانات مرة واحدة.
        final DownloadedAudioFile? saved =
            await _downloads.findDownloaded(request.downloadFileName).timeout(
                  const Duration(milliseconds: 700),
                  onTimeout: () => null,
                );
        if (saved != null) {
          _setDownload(
            request.key,
            AudioDownloadState(
              status: AudioDownloadStatus.downloaded,
              sizeBytes: saved.sizeBytes,
            ),
          );
          return saved.toTrack(
            id: request.key,
            title: request.trackTitle,
            reciterName: request.reciterName,
            reciterId: request.reciterId,
            reciterPhotoAsset: request.photoAsset,
            surahNumber: request.surahNumber,
            surahName: request.surahName,
            ayahNumber: request.ayahNumber,
          );
        }
      } on Object {
        // تعذر فحص المنزّل لا يمنع التشغيل من المصدر.
      }
    }
    return _remoteTrack(request);
  }

  /// المقطع السابق لزر السابق وإشعار المشغل: آية سابقة في
  /// الدرس نفسه، أو سورة سابقة متاحة عند القارئ. التالي لآية
  /// مفردة لا يربط هنا عمداً: تقدم الدرس وتكراره بيد الطالب
  /// وانتهاء الصوت، لا انتقال تلقائي يقطع الترديد.
  Future<AudioTrack?> _previousTrack(AudioTrack current) async {
    final AudioTrackRequest? request = _requestsByKey[current.id];
    if (request == null) {
      return null;
    }
    final int? ayah = request.ayahNumber;
    if (ayah != null) {
      final Reciter? teacher = reciterById(request.reciterId);
      if (teacher == null || ayah <= 1) {
        return null;
      }
      final AudioTrackRequest previous = AudioTrackRequest.forTeacherAyah(
        teacher,
        request.surahNumber,
        ayah - 1,
      );
      _requestsByKey[previous.key] = previous;
      return _teacherTrack(previous);
    }
    final Reciter? reciter = reciterById(request.reciterId);
    if (reciter == null) {
      return null;
    }
    int? previousSurah;
    for (int surah = request.surahNumber - 1; surah >= 1; surah--) {
      if (reciter.playableSurahs.contains(surah)) {
        previousSurah = surah;
        break;
      }
    }
    if (previousSurah == null) {
      return null;
    }
    return _trackFor(
      AudioTrackRequest.forReciter(reciter, previousSurah),
    );
  }

  /// السورة التالية المتاحة عند القارئ نفسه بعد المنتهية.
  Future<AudioTrack?> _nextTrack(AudioTrack finished) async {
    final AudioTrackRequest? current = _requestsByKey[finished.id];
    if (current == null || current.ayahNumber != null) {
      return null;
    }
    final Reciter? reciter = reciterById(current.reciterId);
    final int? nextSurah = reciter?.nextSurahAfter(current.surahNumber);
    if (reciter == null || nextSurah == null) {
      return null;
    }
    return _trackFor(AudioTrackRequest.forReciter(reciter, nextSurah));
  }

  @override
  Future<void> play(AudioTrackRequest request) async {
    final int token = ++_playToken;
    _pendingRequest = request;
    if (request.audioUrl == null) {
      _pendingRequest = null;
      _playback.value = AudioPlaybackState(
        status: AudioPlaybackStatus.unavailable,
        request: request,
        message: request.ayahNumber == null
            ? 'لا رابط تشغيل مثبت لهذه التلاوة بعد.'
            : 'لا رابط لهذه الآية بعد؛ تبثّ الآية مقطعاً حياً '
                'من ملف السورة بتوقيتات المصدر.',
      );
      return;
    }
    // تكرار الآية نفسها وهي محمّلة: قفز لبدايتها داخل المقطع
    // بلا إعادة تحميل ملف السورة، واستئناف إن كانت واقفة عند
    // نهايتها أو موقوفة مؤقتاً.
    final AudioPlaybackState current = _playback.value;
    // الطلب نفسه يجهز أصلاً: ضغطة ثانية لا تعيد تحميله.
    if (current.isCurrent(request) &&
        current.status == AudioPlaybackStatus.loading) {
      return;
    }
    if (request.ayahNumber != null &&
        current.isCurrent(request) &&
        _player.currentTrack?.id == request.key &&
        (current.isPlaying || current.isPaused)) {
      try {
        await _player.seek(Duration.zero);
        if (current.isPaused) {
          await _player.resume();
        }
      } on Object catch (error) {
        if (token == _playToken) {
          _pendingRequest = null;
          _reportError(error);
        }
      }
      return;
    }
    _requestsByKey[request.key] = request;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.loading,
      request: request,
    );
    _listenToPlayer(_player);
    // مقطع جديد طلب: صوت السابق يقف فوراً فلا يعمل خلف شاشة
    // تحميل الجديد، لكن إيقافه لا يحجب تجهيز الجديد: أمر
    // الإيقاف يرسل أولاً فيصل الأصلي قبل تحميل الجديد
    // بترتيب القناة نفسه، والتجهيز (توقيتات أو فحص ملف)
    // يمضي بموازاته فيبدأ الصوت الجديد أبكر ما يمكن.
    if (_player.currentTrack != null &&
        _player.currentTrack!.id != request.key &&
        (_player.snapshot.status == PlaybackStatus.playing ||
            _player.snapshot.status == PlaybackStatus.loading)) {
      unawaited(_player.pause().catchError((Object _) {}));
    }
    try {
      final AudioTrack track;
      final AyahTeacher? ayahTeacher = request.ayahTeacher;
      if (ayahTeacher != null && request.ayahNumber != null) {
        track = await _teacherTrack(request);
      } else {
        track = await _trackFor(request);
      }
      // أوقف المستخدم أو طلب أحدث أثناء جلب التوقيتات أو فحص
      // الملف: لا يبدأ هذا الصوت بعد إلغائه.
      if (token != _playToken) {
        return;
      }
      try {
        await _player.playTrack(
          track,
          nextTrackProvider: _nextTrack,
          previousTrackProvider: _previousTrack,
        );
        _prefetchNextAyah(request);
      } on Object {
        // تعذر الأساسي: يجرب بديل الملف نفسه مرة واحدة إن وجد
        // وكان المشغّل من الرابط لا من ملف منزّل على الهاتف.
        final String? fallback = request.fallbackAudioUrl;
        if (token != _playToken ||
            fallback == null ||
            fallback == request.audioUrl ||
            track.uri != request.audioUrl) {
          rethrow;
        }
        await _player.playTrack(
          _remoteTrack(request, url: fallback),
          nextTrackProvider: _nextTrack,
          previousTrackProvider: _previousTrack,
        );
      }
    } on Object catch (error) {
      if (token != _playToken) {
        return;
      }
      _pendingRequest = null;
      _playback.value = AudioPlaybackState(
        status: AudioPlaybackStatus.error,
        request: request,
        message: error is AudioException
            ? error.message
            : 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
      );
    }
  }

  @override
  Future<void> pause() async {
    // يلغي طلب تشغيل ما زال يجهز قبل وصوله المشغل، فلا يبدأ
    // بعد الإيقاف؛ يبقى طلبه معروفاً ليستأنف هو عند الطلب.
    _playToken++;
    final AudioPlaybackState current = _playback.value;
    final bool preparing = _pendingRequest != null &&
        _player.currentTrack?.id != _pendingRequest!.key;
    try {
      await _player.pause();
    } on Object catch (error) {
      _reportError(error);
      return;
    }
    if (preparing && current.request != null) {
      _playback.value = AudioPlaybackState(
        status: AudioPlaybackStatus.paused,
        request: current.request,
        position: current.position,
        duration: current.duration,
        speed: current.speed,
        hasNext: current.hasNext,
        hasPrevious: current.hasPrevious,
      );
    }
  }

  @override
  Future<void> resume() async {
    _listenToPlayer(_player);
    if (_playback.value.status == AudioPlaybackStatus.unavailable) {
      return;
    }
    // طلب أوقف أثناء تجهيزه ولم يصل المشغل: استئنافه تشغيله
    // هو، لا استئناف مقطع قبله ما زال في المشغل.
    final AudioTrackRequest? pending = _pendingRequest;
    if (pending != null && _player.currentTrack?.id != pending.key) {
      await play(pending);
      return;
    }
    try {
      await _player.resume();
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> stop() async {
    _playToken++;
    _pendingRequest = null;
    try {
      await _player.stop();
    } on Object {
      // الإيقاف يخلي الواجهة ولو تعذر على المحرك.
    }
    _playback.value = const AudioPlaybackState.idle();
  }

  void _reportError(Object error) {
    final AudioTrackRequest? request = _playback.value.request;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.error,
      request: request,
      message: error is AudioException
          ? error.message
          : 'تعذّر تشغيل التلاوة، حاول مرة أخرى.',
    );
  }

  @override
  Future<void> setSpeed(double speed) async {
    try {
      await _player.setSpeed(speed);
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> next() async {
    try {
      await _player.next();
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> previous() async {
    try {
      await _player.previous();
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<AyahTimings?> ayahTimings(AyahTeacher teacher) async {
    // لوح المعلّم ينادي هذا عند فتحه: فهرس حزمة الآيات
    // يجهز بموازاة التوقيتات فلا يحجب أول آية عند التشغيل.
    unawaited(_ayahZip.warmIndex(teacher));
    try {
      return await _timings.load(teacher);
    } on Object {
      return null;
    }
  }

  @override
  Future<void> download(AudioTrackRequest request) async {
    // آية شيخ آية بآية: ملف المصدر نفسه من حزمة إصداره
    // v1.0 بنطاقه وحده وبصمته المتحقق منها، يصدّر بايتاً
    // ببايت إلى ذاكرة الهاتف العامة بترخيصه CC BY-NC-ND
    // 4.0 مع النسبة وبلا قص ولا تعديل، فيظهر منزّلاً
    // ويشغّل بعدها بلا إنترنت. لا نقدّم سورة كاملة على
    // أنها آية ولا نقصّ التلاوة أبداً.
    if (request.ayahNumber != null && request.ayahTeacher != null) {
      await _downloadTeacherAyah(request);
      return;
    }
    // سور الكتالوج كلها مسموحة؛ المنع هنا لطلب بلا رابط
    // مثبت أو بلا سماح صريح في طلبه، وسببه مكتوب.
    if (!request.downloadAllowed || request.audioUrl == null) {
      _setDownload(
        request.key,
        AudioDownloadState(
          status: AudioDownloadStatus.unavailable,
          message: request.downloadBlockReason,
        ),
      );
      return;
    }
    try {
      final DownloadedAudioFile? saved =
          await _downloads.findDownloaded(request.downloadFileName);
      if (saved != null) {
        _setDownload(
          request.key,
          AudioDownloadState(
            status: AudioDownloadStatus.downloaded,
            sizeBytes: saved.sizeBytes,
          ),
        );
        return;
      }
    } on Object {
      // يمضي التنزيل ولو تعذر الفحص المسبق.
    }
    _setDownload(
      request.key,
      const AudioDownloadState(status: AudioDownloadStatus.downloading),
    );
    // الأساسي أولاً ثم بديل الملف نفسه إن تعذر، وحالة الخطأ
    // لا تعلن إلا بعد فشل المحاولتين.
    final List<String> urls = <String>[
      request.audioUrl!,
      if (request.fallbackAudioUrl != null &&
          request.fallbackAudioUrl != request.audioUrl)
        request.fallbackAudioUrl!,
    ];
    for (int attempt = 0; attempt < urls.length; attempt++) {
      final bool lastAttempt = attempt == urls.length - 1;
      bool completed = false;
      try {
        await for (final DownloadProgress progress in _downloads.download(
          url: Uri.parse(urls[attempt]),
          fileName: request.downloadFileName,
          title: request.trackTitle,
          artist: request.reciterName,
          headers: request.sourceHeaders,
        )) {
          if (progress.status == DownloadStatus.completed) {
            completed = true;
          }
          if (!lastAttempt &&
              (progress.status == DownloadStatus.error ||
                  progress.status == DownloadStatus.cancelled)) {
            continue;
          }
          _setDownload(
            request.key,
            AudioDownloadState(
              status: switch (progress.status) {
                DownloadStatus.downloading => AudioDownloadStatus.downloading,
                DownloadStatus.completed => AudioDownloadStatus.downloaded,
                // الإلغاء بطلب المستخدم ليس خطأ: ترجع السورة
                // غير منزّلة وجاهزة لتنزيل جديد.
                DownloadStatus.cancelled => AudioDownloadStatus.notDownloaded,
                DownloadStatus.error => AudioDownloadStatus.error,
              },
              progress: progress.fraction,
              sizeBytes: progress.file?.sizeBytes,
              receivedBytes: progress.receivedBytes,
              totalBytes: progress.totalBytes,
            ),
          );
        }
      } on Object {
        if (lastAttempt) {
          _setDownload(
            request.key,
            const AudioDownloadState(status: AudioDownloadStatus.error),
          );
        }
      }
      if (completed) {
        return;
      }
    }
  }

  /// تنزيل آية واحدة إلى ذاكرة الهاتف العامة: موجودة
  /// أصلاً تظهر منزّلة بحجمها بلا إعادة جلب، وإلا يجلب
  /// ملفها المفرد من حزمة مصدرها ويتحقق من بصمته ثم
  /// يحفظ كما هو باسم عربي في Music/هامش المصحف،
  /// بتقدم وإلغاء وحذف كتنزيل السور تماماً.
  Future<void> _downloadTeacherAyah(AudioTrackRequest request) async {
    if (!request.downloadAllowed) {
      _setDownload(
        request.key,
        AudioDownloadState(
          status: AudioDownloadStatus.unavailable,
          message: request.downloadBlockReason,
        ),
      );
      return;
    }
    try {
      final DownloadedAudioFile? saved =
          await _downloads.findDownloaded(request.downloadFileName);
      if (saved != null) {
        _setDownload(
          request.key,
          AudioDownloadState(
            status: AudioDownloadStatus.downloaded,
            sizeBytes: saved.sizeBytes,
          ),
        );
        return;
      }
    } on Object {
      // يمضي التنزيل ولو تعذر الفحص المسبق.
    }
    _cancelledAyahDownloads.remove(request.key);
    _setDownload(
      request.key,
      const AudioDownloadState(status: AudioDownloadStatus.downloading),
    );
    try {
      final File file = await _ayahZip.ayahFile(
        request.ayahTeacher!,
        request.surahNumber,
        request.ayahNumber!,
      );
      if (_cancelledAyahDownloads.remove(request.key)) {
        _setDownload(
          request.key,
          const AudioDownloadState.notDownloaded(),
        );
        return;
      }
      await for (final DownloadProgress progress in _downloads.saveLocalFile(
        sourcePath: file.path,
        fileName: request.downloadFileName,
        title: request.trackTitle,
        artist: request.reciterName,
      )) {
        _setDownload(
          request.key,
          AudioDownloadState(
            status: switch (progress.status) {
              DownloadStatus.downloading => AudioDownloadStatus.downloading,
              DownloadStatus.completed => AudioDownloadStatus.downloaded,
              DownloadStatus.cancelled => AudioDownloadStatus.notDownloaded,
              DownloadStatus.error => AudioDownloadStatus.error,
            },
            progress: progress.fraction,
            sizeBytes: progress.file?.sizeBytes,
            receivedBytes: progress.receivedBytes,
            totalBytes: progress.totalBytes,
            message: progress.status == DownloadStatus.error
                ? 'تعذّر تنزيل الآية إلى هاتفك الآن، حاول مرة أخرى.'
                : null,
          ),
        );
      }
    } on Object {
      // تعذر جلب ملف الآية من حزمة مصدره: خطأ صادق برسالة
      // عربية، والبث والتكرار يعملان كما هما.
      if (_downloadsState.value[request.key]?.status ==
          AudioDownloadStatus.downloading) {
        _setDownload(
          request.key,
          const AudioDownloadState(
            status: AudioDownloadStatus.error,
            message: 'تعذّر تنزيل الآية إلى هاتفك الآن، '
                'تحقق من الإنترنت وحاول مرة أخرى.',
          ),
        );
      }
    }
  }

  @override
  Future<void> refreshDownloadedStates(
    Iterable<AudioTrackRequest> requests,
  ) async {
    final List<AudioTrackRequest> pending = <AudioTrackRequest>[
      for (final AudioTrackRequest request in requests)
        if (_downloadsState.value[request.key]?.status !=
            AudioDownloadStatus.downloading)
          request,
    ];
    if (pending.isEmpty) {
      return;
    }
    // أول فحص لسورة يظهر «يفحص» فلا تدّعى غير منزّلة قبل
    // معرفة ما على الهاتف؛ إعادة الفحص صامتة بلا وميض.
    final Map<String, AudioDownloadState> checking =
        <String, AudioDownloadState>{..._downloadsState.value};
    bool marked = false;
    for (final AudioTrackRequest request in pending) {
      if (!checking.containsKey(request.key)) {
        checking[request.key] = const AudioDownloadState(
          status: AudioDownloadStatus.checking,
        );
        marked = true;
      }
    }
    if (marked) {
      _downloadsState.value = checking;
    }
    // دفعات متوازية محدودة: 114 فحص MediaStore تباعاً بطيئة،
    // وكلها دفعة واحدة تثقل القناة؛ 24 في المرة توازن بينهما.
    const int chunkSize = 24;
    for (int start = 0; start < pending.length; start += chunkSize) {
      final List<AudioTrackRequest> chunk = pending.sublist(
        start,
        start + chunkSize > pending.length ? pending.length : start + chunkSize,
      );
      final List<DownloadedAudioFile?> found = await Future.wait<
          DownloadedAudioFile?>(<Future<DownloadedAudioFile?>>[
        for (final AudioTrackRequest request in chunk)
          _downloads
              .findDownloaded(request.downloadFileName)
              .then<DownloadedAudioFile?>(
                (DownloadedAudioFile? file) => file,
                onError: (Object _) => null,
              ),
      ]);
      final Map<String, AudioDownloadState> next = <String, AudioDownloadState>{
        ..._downloadsState.value
      };
      for (int i = 0; i < chunk.length; i++) {
        final AudioTrackRequest request = chunk[i];
        // بدأ تنزيلها أثناء الفحص: حالته الجارية أولى.
        if (next[request.key]?.status == AudioDownloadStatus.downloading) {
          continue;
        }
        final DownloadedAudioFile? file = found[i];
        next[request.key] = file == null
            ? const AudioDownloadState.notDownloaded()
            : AudioDownloadState(
                status: AudioDownloadStatus.downloaded,
                sizeBytes: file.sizeBytes,
              );
      }
      _downloadsState.value = next;
    }
  }

  @override
  Future<bool> cancelDownload(AudioTrackRequest request) async {
    // آية ما زالت تجلب من حزمة مصدرها ولم يبدأ حفظها العام:
    // إلغاؤها يمنع حفظها عند وصول ملفها.
    if (request.ayahNumber != null &&
        _downloadsState.value[request.key]?.status ==
            AudioDownloadStatus.downloading &&
        !_downloads.isDownloading(request.downloadFileName)) {
      _cancelledAyahDownloads.add(request.key);
      _setDownload(
        request.key,
        const AudioDownloadState.notDownloaded(),
      );
      return true;
    }
    final bool cancelled = await _downloads.cancel(request.downloadFileName);
    if (cancelled &&
        _downloadsState.value[request.key]?.status ==
            AudioDownloadStatus.downloading) {
      // بث التنزيل نفسه سيؤكد الإلغاء؛ هذه الحالة الفورية
      // حتى لا يبقى الزر «جارٍ» بعد ضغط الإلغاء.
      _setDownload(
        request.key,
        const AudioDownloadState.notDownloaded(),
      );
    }
    return cancelled;
  }

  @override
  Future<bool> deleteDownload(AudioTrackRequest request) async {
    if (_downloadsState.value[request.key]?.status ==
        AudioDownloadStatus.downloading) {
      return false;
    }
    bool deleted = false;
    try {
      deleted = await _downloads.deleteDownloaded(request.downloadFileName);
    } on Object {
      deleted = false;
    }
    if (deleted) {
      _setDownload(
        request.key,
        const AudioDownloadState.notDownloaded(),
      );
    } else {
      // قد يكون حذف من خارج التطبيق أو يحتاج تأكيد نظام:
      // يعاد الفحص فتظهر الحالة الحقيقية لا المدّعاة.
      await refreshDownloadedStates(<AudioTrackRequest>[request]);
    }
    return deleted;
  }

  /// تحرير اشتراك الحالة؛ تناديه الشاشة إن كانت هي من أنشأت
  /// المحوّل. خدمتا المحرك تعيشان عمر التطبيق ولا تُحرران هنا.
  void dispose() {
    unawaited(_playerSubscription?.cancel());
    _playback.dispose();
    _downloadsState.dispose();
  }
}
