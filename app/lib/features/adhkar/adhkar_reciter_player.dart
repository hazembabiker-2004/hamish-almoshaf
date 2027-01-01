/// تشغيل قراء الأذكار وتنزيلهم: اختيار القارئ محفوظ على
/// الهاتف، والتشغيل بمشغل التطبيق نفسه داخل التطبيق
/// وخارجه بحالة واحدة، والتنزيل إلى مساحة التطبيق الخاصة
/// لمن يسمح مصدره وحده فيعمل بلا إنترنت بعدها، وبلا أي
/// ملف صوت مضمن في حزمة التطبيق.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/data/adhkar/dhikr.dart';
import 'package:hamish_almushaf/features/adhkar/adhkar_reciters.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مفتاح حفظ قارئ الأذكار المختار، وغيابه يعني نطق الهاتف.
const String kAdhkarReciterPrefKey = 'adhkar_reciter_id';

/// منصة تشغيل قراء الأذكار، قابلة للاستبدال في الاختبارات.
abstract interface class AdhkarReciterAudioPlatform {
  Stream<PlayerSnapshot> get states;

  Future<void> play(AudioTrack track, {List<AudioTrack>? queue});

  Future<void> stop();
}

final class _ServicePlatform implements AdhkarReciterAudioPlatform {
  @override
  Stream<PlayerSnapshot> get states => AudioPlayerService.instance.stateStream;

  @override
  Future<void> play(AudioTrack track, {List<AudioTrack>? queue}) =>
      AudioPlayerService.instance.playTrack(track, queue: queue);

  @override
  Future<void> stop() => AudioPlayerService.instance.stop();
}

/// مخزن تسجيلات قراء الأذكار المنزلة في مساحة التطبيق
/// الخاصة: تنزيل مرة واحدة بتحقق من بصمة MP3 وحجمه، ثم
/// تشغيل محلي بلا إنترنت، وحذف عند طلب المستخدم.
class AdhkarReciterStore {
  AdhkarReciterStore({
    Future<Directory> Function()? directoryProvider,
    HttpClient Function()? httpClientFactory,
  })  : _directoryProvider =
            directoryProvider ?? getApplicationSupportDirectory,
        _httpClientFactory = httpClientFactory ?? HttpClient.new;

  final Future<Directory> Function() _directoryProvider;
  final HttpClient Function() _httpClientFactory;

  Future<Directory> _dir() async {
    final Directory base = await _directoryProvider();
    final Directory dir = Directory('${base.path}/adhkar_reciters');
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// ملف التسجيل المنزل إن وجد كاملاً على الهاتف.
  Future<File?> localFile(AdhkarReciter reciter, HisnDhikrRef ref) async {
    try {
      final Directory dir = await _dir();
      final File file = File('${dir.path}/${reciter.fileName(ref)}');
      if (file.existsSync() && file.lengthSync() >= 4096) {
        return file;
      }
    } on Object {
      // تعذر الوصول للمساحة لا يمنع الاستماع من المصدر.
    }
    return null;
  }

  /// عدد تسجيلات القارئ المنزلة فعلاً على الهاتف.
  Future<int> downloadedCount(AdhkarReciter reciter) async {
    int count = 0;
    for (final HisnDhikrRef ref in reciter.distinctRefs) {
      if (await localFile(reciter, ref) != null) {
        count++;
      }
    }
    return count;
  }

  /// تنزيل تسجيل واحد بتحقق: حالة 200 وحجم معقول وبصمة
  /// بداية MP3، وكتابة في ملف مؤقت ثم نقل، فلا يبقى ملف
  /// ناقص يدعي الاكتمال عند انقطاع الشبكة. [onProgress]
  /// يبلّغ بايتات هذا الملف وحجمه الكلي إن أعلنه المصدر
  /// لتقدم حي، و[waitWhilePaused] يوقف القراءة مؤقتاً عند
  /// إيقاف المستخدم دون قطع الاتصال، و[isCancelled] يلغي
  /// فيحذف المؤقت ويبقى ما اكتمل قبله على الهاتف.
  Future<void> download(
    AdhkarReciter reciter,
    HisnDhikrRef ref, {
    void Function(int bytes, int total)? onProgress,
    Future<void> Function()? waitWhilePaused,
    bool Function()? isCancelled,
  }) async {
    final Uri? uri = reciter.audioUri(ref);
    if (uri == null || !reciter.downloadAllowed) {
      throw StateError('لا تنزيل مسموحاً لهذا التسجيل من مصدره');
    }
    if (await localFile(reciter, ref) != null) {
      return;
    }
    final Directory dir = await _dir();
    final File part = File('${dir.path}/${reciter.fileName(ref)}.part');
    final HttpClient client = _httpClientFactory();
    try {
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'HamishAlMushaf');
      final HttpClientResponse response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('حالة التنزيل ${response.statusCode}', uri: uri);
      }
      final IOSink sink = part.openWrite();
      int bytes = 0;
      final int total = response.contentLength;
      final List<int> head = <int>[];
      try {
        await for (final List<int> chunk in response) {
          if (isCancelled?.call() ?? false) {
            throw const _DownloadCancelled();
          }
          // انتظار الإيقاف المؤقت داخل جسم القراءة يوقف
          // التدفق بضغط راجع، فلا يضيع ما وصل ولا ينقطع.
          await waitWhilePaused?.call();
          if (isCancelled?.call() ?? false) {
            throw const _DownloadCancelled();
          }
          bytes += chunk.length;
          if (head.length < 3) {
            head.addAll(chunk.take(3 - head.length));
          }
          sink.add(chunk);
          onProgress?.call(bytes, total);
        }
      } finally {
        await sink.close();
      }
      final bool mp3 = head.length >= 3 &&
          ((head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) ||
              (head[0] == 0xFF && (head[1] & 0xE0) == 0xE0));
      if (bytes < 4096 || !mp3) {
        throw const FormatException('الملف المنزل ليس MP3 كاملاً');
      }
      await part.rename('${dir.path}/${reciter.fileName(ref)}');
    } on Object {
      if (part.existsSync()) {
        part.deleteSync();
      }
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  /// حذف كل تسجيلات القارئ المنزلة من الهاتف.
  Future<void> deleteAll(AdhkarReciter reciter) async {
    final Directory dir = await _dir();
    for (final HisnDhikrRef ref in reciter.distinctRefs) {
      final File file = File('${dir.path}/${reciter.fileName(ref)}');
      if (file.existsSync()) {
        file.deleteSync();
      }
    }
  }
}

/// إلغاء تنزيل بطلب المستخدم، يميز عن فشل الشبكة فلا
/// يعدّ خطأ ولا يمحو ما نزل قبله.
final class _DownloadCancelled implements Exception {
  const _DownloadCancelled();
}

/// متحكم قراء الأذكار: الاختيار والتشغيل والتنزيل وحالة
/// كل ذلك للواجهة، بلا تداخل مع نطق الهاتف أو تلاوة
/// المصحف؛ إيقافه لا يمس صوتاً لم يبدأه هو.
final class AdhkarReciterController extends ChangeNotifier {
  AdhkarReciterController({
    AdhkarReciterAudioPlatform? platform,
    AdhkarReciterStore? store,
    this.onBeforePlay,
  })  : _platform = platform ?? _ServicePlatform(),
        _store = store ?? AdhkarReciterStore() {
    _subscription = _platform.states.listen(_onState);
  }

  final AdhkarReciterAudioPlatform _platform;
  final AdhkarReciterStore _store;

  /// يوقف نطق الهاتف قبل بدء القارئ فلا يتداخل صوتان.
  final Future<void> Function()? onBeforePlay;

  StreamSubscription<PlayerSnapshot>? _subscription;

  /// القارئ المختار، وnull يعني متحدثي نطق الهاتف.
  AdhkarReciter? selectedReciter;

  /// معرف الذكر الذي يقرأ الآن بصوت القارئ، و-2 للمعاينة.
  int? playingDhikrId;

  /// استماع مجموعة كاملة بصوت القارئ يعمل الآن.
  bool playingCategory = false;

  /// رسالة صادقة للمستخدم عن آخر إجراء.
  String? message;

  /// تنزيل كامل يعمل الآن وتقدمه.
  bool downloading = false;
  int downloadDone = 0;
  int downloadTotal = 0;

  /// التنزيل موقوف مؤقتاً بطلب المستخدم ويستأنف من مكانه.
  bool downloadPaused = false;

  /// كسر تقدم الملف الجاري تنزيله الآن (٠ إلى ١) لتقدم حي
  /// سلس بين ملف وملف، وصفر إن لم يعلن المصدر حجم الملف.
  double downloadCurrentFraction = 0;

  /// اكتمل التنزيل للتو بنجاح كامل: علامة اكتمال ناعمة في
  /// الواجهة، وتزول عند تبديل القارئ أو بدء تنزيل جديد.
  bool downloadJustCompleted = false;

  bool _downloadCancelRequested = false;

  /// عدد تسجيلات القارئ المختار المنزلة على الهاتف.
  int downloadedCount = 0;

  bool _active = false;
  bool _disposed = false;

  bool get isPlaying => playingDhikrId != null;

  /// إعلان صادق للمستخدم من المستدعي، كرجوع ذكر لا تسجيل
  /// له عند القارئ إلى نطق الهاتف.
  void showMessage(String text) {
    message = text;
    _emit();
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _onState(PlayerSnapshot state) {
    final String? trackId = state.track?.id;
    final bool ours = trackId != null && trackId.startsWith('adhkar:');
    if (!ours) {
      if (_active) {
        _active = false;
        playingDhikrId = null;
        playingCategory = false;
        _emit();
      }
      return;
    }
    _active = true;
    final int? dhikrId = int.tryParse(trackId.split(':').last);
    switch (state.status) {
      case PlaybackStatus.playing:
      case PlaybackStatus.loading:
      case PlaybackStatus.paused:
        if (playingDhikrId != dhikrId) {
          playingDhikrId = dhikrId;
          _emit();
        }
      case PlaybackStatus.completed:
      case PlaybackStatus.idle:
        _active = false;
        playingDhikrId = null;
        playingCategory = false;
        _emit();
      case PlaybackStatus.error:
        _active = false;
        playingDhikrId = null;
        playingCategory = false;
        message = 'تعذر تشغيل تسجيل القارئ، تحقق من اتصالك '
            'أو نزّل تسجيلاته للاستماع بلا إنترنت.';
        _emit();
    }
  }

  /// استعادة اختيار القارئ المحفوظ وعدد المنزل على الهاتف.
  Future<void> restore() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      selectedReciter = adhkarReciterById(
        prefs.getString(kAdhkarReciterPrefKey),
      );
    } on Object {
      selectedReciter = null;
    }
    await refreshDownloaded();
    _emit();
  }

  Future<void> refreshDownloaded() async {
    final AdhkarReciter? reciter = selectedReciter;
    downloadedCount =
        reciter == null ? 0 : await _store.downloadedCount(reciter);
    _emit();
  }

  /// اختيار قارئ حقيقي أو العودة لنطق الهاتف بـnull،
  /// يحفظ على الهاتف، واختيار القارئ يعاينه بذكر قصير.
  Future<void> selectReciter(AdhkarReciter? reciter) async {
    selectedReciter = reciter;
    message = null;
    downloadJustCompleted = false;
    _emit();
    unawaited(() async {
      try {
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        if (reciter == null) {
          await prefs.remove(kAdhkarReciterPrefKey);
        } else {
          await prefs.setString(kAdhkarReciterPrefKey, reciter.id);
        }
      } on Object {
        // الاختيار يعمل في الجلسة وإن تعذر حفظه.
      }
    }());
    await refreshDownloaded();
    if (reciter != null) {
      await _preview(reciter);
    }
  }

  Future<AudioTrack> _trackFor(
    AdhkarReciter reciter,
    Dhikr dhikr,
    HisnDhikrRef ref,
  ) async {
    final String id = 'adhkar:${reciter.id}:${dhikr.id}';
    final String title = dhikr.text.length <= 48
        ? dhikr.text
        : '${dhikr.text.substring(0, 48)}…';
    final File? local =
        reciter.downloadAllowed ? await _store.localFile(reciter, ref) : null;
    if (local != null) {
      return AudioTrack.localFile(
        id: id,
        title: title,
        uri: local.path,
        reciterName: reciter.name,
        reciterId: reciter.id,
      );
    }
    return AudioTrack.remote(
      id: id,
      title: title,
      uri: reciter.audioUri(ref)!.toString(),
      reciterName: reciter.name,
      reciterId: reciter.id,
    );
  }

  Future<void> _preview(AdhkarReciter reciter) async {
    // «سبحان الله وبحمده» ذكر قصير عند القارئين معاً.
    const Dhikr preview = Dhikr(
      id: -2,
      category: AdhkarCategory.morning,
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      repeat: 1,
      source: 'متفق عليه',
      grade: 'صحيح',
    );
    await onBeforePlay?.call();
    try {
      await _platform.play(
        await _trackFor(reciter, preview, const HisnDhikrRef(91)),
      );
      playingDhikrId = -2;
      playingCategory = false;
      _active = true;
      _emit();
    } on Object {
      message = 'تعذرت معاينة القارئ الآن، تحقق من اتصالك.';
      _emit();
    }
  }

  /// تشغيل ذكر واحد بصوت القارئ المختار أو إيقافه إن كان
  /// يعمل. يعيد false إن لم يغط القارئ هذا الذكر فيتولى
  /// نطق الهاتف بإعلان صادق من المستدعي.
  Future<bool> toggleDhikr(Dhikr dhikr) async {
    final AdhkarReciter? reciter = selectedReciter;
    if (reciter == null) {
      return false;
    }
    if (playingDhikrId == dhikr.id && !playingCategory) {
      await stop();
      return true;
    }
    final HisnDhikrRef? ref = kDhikrHisnRefs[dhikr.id];
    if (ref == null || reciter.audioUri(ref) == null) {
      return false;
    }
    await onBeforePlay?.call();
    message = ref.combinedMuawwidhat
        ? 'هذا التسجيل يجمع الإخلاص والفلق والناس كما في '
            'حصن المسلم.'
        : null;
    try {
      await _platform.play(await _trackFor(reciter, dhikr, ref));
      playingDhikrId = dhikr.id;
      playingCategory = false;
      _active = true;
    } on Object {
      playingDhikrId = null;
      message = 'تعذر تشغيل تسجيل القارئ، تحقق من اتصالك '
          'أو نزّل تسجيلاته للاستماع بلا إنترنت.';
    }
    _emit();
    return true;
  }

  /// استماع مجموعة كاملة بالترتيب بصوت القارئ: ما غطاه
  /// تسجيله يشغل متتابعاً، وما لم يغطه يعلن عدده بصدق ولا
  /// يقفز صامتاً. يعيد عدد الأذكار المشغلة، وصفر يعني أن
  /// لا تسجيل لأي منها فيتولى نطق الهاتف.
  Future<int> playCategory(List<Dhikr> items) async {
    final AdhkarReciter? reciter = selectedReciter;
    if (reciter == null) {
      return 0;
    }
    if (playingCategory) {
      await stop();
      return -1;
    }
    final List<AudioTrack> queue = <AudioTrack>[];
    int skipped = 0;
    for (final Dhikr dhikr in items) {
      final HisnDhikrRef? ref = kDhikrHisnRefs[dhikr.id];
      if (ref == null || reciter.audioUri(ref) == null) {
        skipped++;
        continue;
      }
      queue.add(await _trackFor(reciter, dhikr, ref));
    }
    if (queue.isEmpty) {
      return 0;
    }
    await onBeforePlay?.call();
    message = skipped == 0
        ? null
        : 'بصوت ${reciter.name} ${queue.length} من '
            '${items.length}، والباقي لا تسجيل له عنده بعد '
            'فيقرأ بنطق الهاتف من زر كل ذكر.';
    try {
      await _platform.play(queue.first, queue: queue);
      playingDhikrId = int.tryParse(queue.first.id.split(':').last);
      playingCategory = true;
      _active = true;
    } on Object {
      playingDhikrId = null;
      playingCategory = false;
      message = 'تعذر تشغيل تسجيلات القارئ، تحقق من اتصالك.';
    }
    _emit();
    return queue.length;
  }

  /// إيقاف صوت القارئ وحده إن كان هو العامل.
  Future<void> stop() async {
    if (!_active && playingDhikrId == null) {
      return;
    }
    _active = false;
    playingDhikrId = null;
    playingCategory = false;
    _emit();
    try {
      await _platform.stop();
    } on Object {
      // الحالة أخليت للواجهة ولو تعذر الإغلاق على الأصلي.
    }
  }

  /// تقدم التنزيل الكلي كسراً واحداً سلساً (٠ إلى ١):
  /// الملفات المكتملة وكسر الملف الجاري معاً.
  double get downloadFraction {
    if (downloadTotal == 0) {
      return 0;
    }
    return ((downloadDone + downloadCurrentFraction) / downloadTotal)
        .clamp(0.0, 1.0);
  }

  /// إيقاف التنزيل مؤقتاً: يقف في مكانه داخل الملف الجاري
  /// ولا يفقد ما نزل، ويستأنف بزر الاستئناف.
  void pauseDownload() {
    if (!downloading || downloadPaused) {
      return;
    }
    downloadPaused = true;
    _emit();
  }

  /// استئناف تنزيل موقوف من مكانه نفسه.
  void resumeDownload() {
    if (!downloading || !downloadPaused) {
      return;
    }
    downloadPaused = false;
    _emit();
  }

  /// إلغاء التنزيل الجاري: ما اكتمل يبقى على الهاتف،
  /// والملف الجاري يحذف مؤقته، ويكمل المستخدم متى شاء
  /// من زر التنزيل فيتخطى ما نزل.
  void cancelDownload() {
    if (!downloading) {
      return;
    }
    _downloadCancelRequested = true;
    downloadPaused = false;
    _emit();
  }

  Future<void> _waitWhilePaused() async {
    while (downloadPaused && !_downloadCancelRequested && !_disposed) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }

  /// تنزيل كل تسجيلات القارئ المختار لأذكار التطبيق
  /// للاستعمال بلا إنترنت، حيث يسمح مصدره وحده، بتقدم
  /// حي سلس وإيقاف مؤقت واستئناف وإلغاء، وعدّ صادق لما
  /// نجح وما تعذر، وعلامة اكتمال عند النجاح الكامل.
  Future<void> downloadAll() async {
    final AdhkarReciter? reciter = selectedReciter;
    if (reciter == null || !reciter.downloadAllowed || downloading) {
      return;
    }
    final List<HisnDhikrRef> refs = reciter.distinctRefs;
    downloading = true;
    downloadPaused = false;
    downloadJustCompleted = false;
    _downloadCancelRequested = false;
    downloadDone = 0;
    downloadTotal = refs.length;
    downloadCurrentFraction = 0;
    message = null;
    _emit();
    int failed = 0;
    bool cancelled = false;
    for (final HisnDhikrRef ref in refs) {
      if (_downloadCancelRequested) {
        cancelled = true;
        break;
      }
      await _waitWhilePaused();
      if (_downloadCancelRequested) {
        cancelled = true;
        break;
      }
      downloadCurrentFraction = 0;
      try {
        await _store.download(
          reciter,
          ref,
          onProgress: (int bytes, int total) {
            downloadCurrentFraction =
                total > 0 ? (bytes / total).clamp(0.0, 1.0) : 0;
            _emit();
          },
          waitWhilePaused: _waitWhilePaused,
          isCancelled: () => _downloadCancelRequested,
        );
      } on _DownloadCancelled {
        cancelled = true;
        break;
      } on Object {
        failed++;
      }
      downloadDone++;
      downloadCurrentFraction = 0;
      _emit();
    }
    downloading = false;
    downloadPaused = false;
    downloadCurrentFraction = 0;
    await refreshDownloaded();
    if (cancelled) {
      message = 'أوقفنا التنزيل، وما نزل يبقى على هاتفك. '
          'أكمل متى شئت من زر التنزيل.';
    } else if (failed == 0) {
      downloadJustCompleted = true;
      message = 'اكتمل تنزيل تسجيلات ${reciter.name}، تعمل الآن '
          'بلا إنترنت.';
    } else {
      message = 'نزل ${refs.length - failed} من ${refs.length}، '
          'وتعذر $failed، أعد التنزيل عند عودة الاتصال.';
    }
    _emit();
  }

  /// حذف تسجيلات القارئ المختار المنزلة من الهاتف.
  Future<void> deleteDownloads() async {
    final AdhkarReciter? reciter = selectedReciter;
    if (reciter == null || downloading) {
      return;
    }
    await _store.deleteAll(reciter);
    downloadJustCompleted = false;
    await refreshDownloaded();
    message = 'حذفت تسجيلات ${reciter.name} المنزلة من هاتفك.';
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    if (_active) {
      unawaited(_platform.stop());
    }
    super.dispose();
  }
}
