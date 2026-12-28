/// واجهة خدمة الصوت التي تربط بها واجهة القراء أزرارها، ومحوّلها
/// الحقيقي إلى محرك الصوت والتنزيل في `lib/core/audio`.
///
/// حالة مشغل واحدة فقط: [ReciterAudioGateway.playbackState] هي
/// مصدر الحقيقة الوحيد لشريط المشغل وصفحة القارئ ولوح تعلّم
/// التلاوة، فلا يتشغل موضعان معاً ولا تتناقض الحالات الظاهرة.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';

/// طلب تشغيل أو تنزيل واحد: سورة كاملة، أو آية واحدة في تعلّم التلاوة.
class AudioTrackRequest {
  const AudioTrackRequest({
    required this.reciterId,
    required this.reciterName,
    required this.surahNumber,
    required this.surahName,
    this.ayahNumber,
    this.audioUrl,
    this.downloadAllowed = false,
    this.downloadBlockReason,
    this.needsReferer = false,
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

  /// هل يجوز تنزيل هذه التلاوة إلى تخزين الهاتف العام بحقوقها؟
  final bool downloadAllowed;

  /// سبب منع التنزيل مكتوباً إن كان ممنوعاً (بث فقط بانتظار إذن).
  final String? downloadBlockReason;

  /// مصدره يشترط ترويسة Referer من IslamWeb ليعطي الصوت.
  final bool needsReferer;

  /// مفتاح ثابت يميز هذا الطلب في حالة المشغل وحالات التنزيل.
  String get key => ayahNumber == null
      ? '$reciterId:$surahNumber'
      : '$reciterId:$surahNumber:$ayahNumber';

  /// وصف عربي قصير لشريط المشغل.
  String get label => ayahNumber == null
      ? '$reciterName · سورة $surahName'
      : '$reciterName · سورة $surahName · الآية $ayahNumber';

  /// اسم الملف العربي في Music/هامش المصحف عند التنزيل، وبه
  /// يفحص وجود المنزّل قبل التشغيل فيُشغَّل من الهاتف نفسه.
  String get downloadFileName =>
      '$reciterName - ${surahNumber.toString().padLeft(3, '0')} '
      '$surahName.mp3';
}

/// حالة المشغل الواحدة الظاهرة في الواجهة.
enum AudioPlaybackStatus { idle, loading, playing, paused, unavailable, error }

/// لقطة حالة المشغل: ما يُشغَّل الآن وبأي حالة.
class AudioPlaybackState {
  const AudioPlaybackState({
    required this.status,
    this.request,
    this.message,
  });

  const AudioPlaybackState.idle()
      : status = AudioPlaybackStatus.idle,
        request = null,
        message = null;

  final AudioPlaybackStatus status;

  /// الطلب الحالي، و`null` عند الخمول التام.
  final AudioTrackRequest? request;

  /// رسالة عربية تظهر للمستخدم عند عدم التوفر أو الخطأ.
  final String? message;

  bool get isPlaying => status == AudioPlaybackStatus.playing;
  bool get isPaused => status == AudioPlaybackStatus.paused;

  /// هل هذا الطلب بعينه هو الحالي في المشغل؟
  bool isCurrent(AudioTrackRequest other) => request?.key == other.key;
}

/// حالة تنزيل سورة واحدة إلى تخزين الهاتف العام.
enum AudioDownloadStatus {
  notDownloaded,
  downloading,
  downloaded,
  unavailable,
  error,
}

/// لقطة حالة تنزيل واحدة مع تقدمها إن عُرف.
class AudioDownloadState {
  const AudioDownloadState({required this.status, this.progress});

  const AudioDownloadState.notDownloaded()
      : status = AudioDownloadStatus.notDownloaded,
        progress = null;

  final AudioDownloadStatus status;

  /// تقدم التنزيل 0..1 إن أبلغه التنفيذ.
  final double? progress;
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

  /// تنزيل سورة الطلب إلى تخزين الهاتف العام إن سمحت حقوقها.
  Future<void> download(AudioTrackRequest request);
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
/// - التنزيل باسم عربي إلى التخزين العام، ولا يبدأ أصلاً لمن
///   حقوقه بث فقط بانتظار إذن، مهما طلبته الواجهة.
/// - طلب آية واحدة يعلن بصدق أن ملفات آية بآية حزم كبيرة لم
///   تُفعّل بعد، ولا يشغّل سورة كاملة مدعياً أنها آية.
class CoreReciterAudioGateway implements ReciterAudioGateway {
  CoreReciterAudioGateway({
    AudioPlayerService? player,
    DownloadService? downloads,
  })  : _injectedPlayer = player,
        _injectedDownloads = downloads {
    if (player != null) {
      _listenToPlayer(player);
    }
  }

  final AudioPlayerService? _injectedPlayer;
  final DownloadService? _injectedDownloads;
  StreamSubscription<PlayerSnapshot>? _playerSubscription;
  final Map<String, AudioTrackRequest> _requestsByKey =
      <String, AudioTrackRequest>{};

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
    if (track == null || snapshot.status == PlaybackStatus.idle) {
      if (_playback.value.status != AudioPlaybackStatus.unavailable) {
        _playback.value = const AudioPlaybackState.idle();
      }
      return;
    }
    final AudioTrackRequest? request = _requestsByKey[track.id];
    if (request == null) {
      return;
    }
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
    );
  }

  void _setDownload(String key, AudioDownloadState state) {
    _downloadsState.value = <String, AudioDownloadState>{
      ..._downloadsState.value,
      key: state,
    };
  }

  AudioTrack _remoteTrack(AudioTrackRequest request) {
    return AudioTrack.remote(
      id: request.key,
      title: 'سورة ${request.surahName}',
      uri: request.audioUrl!,
      reciterName: request.reciterName,
      surahNumber: request.surahNumber,
      headers: request.needsReferer
          ? const <String, String>{
              'Referer': 'https://audio.islamweb.net/',
            }
          : const <String, String>{},
    );
  }

  /// مقطع الطلب: من المنزّل في التخزين العام إن وجد، وإلا رابط.
  Future<AudioTrack> _trackFor(AudioTrackRequest request) async {
    _requestsByKey[request.key] = request;
    if (request.downloadAllowed) {
      try {
        final DownloadedAudioFile? saved =
            await _downloads.findDownloaded(request.downloadFileName);
        if (saved != null) {
          _setDownload(
            request.key,
            const AudioDownloadState(
              status: AudioDownloadStatus.downloaded,
            ),
          );
          return saved.toTrack(
            id: request.key,
            title: 'سورة ${request.surahName}',
            reciterName: request.reciterName,
            surahNumber: request.surahNumber,
          );
        }
      } on Object {
        // تعذر فحص المنزّل لا يمنع التشغيل من المصدر.
      }
    }
    return _remoteTrack(request);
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
    if (request.ayahNumber != null) {
      _playback.value = AudioPlaybackState(
        status: AudioPlaybackStatus.unavailable,
        request: request,
        message: 'ملفات آية بآية في حزم المشروع الكبيرة '
            '(نحو 0.75–0.9GB للشيخ) ولم تُفعّل بعد؛ '
            'مصحفه سورة-سورة في قسم قراء السودان.',
      );
      return;
    }
    if (request.audioUrl == null) {
      _playback.value = AudioPlaybackState(
        status: AudioPlaybackStatus.unavailable,
        request: request,
        message: 'لا رابط تشغيل مثبت لهذه التلاوة بعد.',
      );
      return;
    }
    _requestsByKey[request.key] = request;
    _playback.value = AudioPlaybackState(
      status: AudioPlaybackStatus.loading,
      request: request,
    );
    _listenToPlayer(_player);
    try {
      final AudioTrack track = await _trackFor(request);
      await _player.playTrack(track, nextTrackProvider: _nextTrack);
    } on Object catch (error) {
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
    try {
      await _player.pause();
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> resume() async {
    _listenToPlayer(_player);
    try {
      await _player.resume();
    } on Object catch (error) {
      _reportError(error);
    }
  }

  @override
  Future<void> stop() async {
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
  Future<void> download(AudioTrackRequest request) async {
    // بوابة الحقوق قبل أي تنزيل: بث فقط يعني لا يبدأ التنزيل
    // أصلاً، وسببه مكتوب في صفحة القارئ وزرها المعطّل.
    if (!request.downloadAllowed || request.audioUrl == null) {
      _setDownload(
        request.key,
        const AudioDownloadState(status: AudioDownloadStatus.unavailable),
      );
      return;
    }
    try {
      final DownloadedAudioFile? saved =
          await _downloads.findDownloaded(request.downloadFileName);
      if (saved != null) {
        _setDownload(
          request.key,
          const AudioDownloadState(status: AudioDownloadStatus.downloaded),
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
    try {
      await for (final DownloadProgress progress in _downloads.download(
        url: Uri.parse(request.audioUrl!),
        fileName: request.downloadFileName,
        title: 'سورة ${request.surahName}',
        artist: request.reciterName,
      )) {
        _setDownload(
          request.key,
          AudioDownloadState(
            status: switch (progress.status) {
              DownloadStatus.downloading => AudioDownloadStatus.downloading,
              DownloadStatus.completed => AudioDownloadStatus.downloaded,
              DownloadStatus.cancelled ||
              DownloadStatus.error =>
                AudioDownloadStatus.error,
            },
            progress: progress.fraction,
          ),
        );
      }
    } on Object {
      _setDownload(
        request.key,
        const AudioDownloadState(status: AudioDownloadStatus.error),
      );
    }
  }

  /// تحرير اشتراك الحالة؛ تناديه الشاشة إن كانت هي من أنشأت
  /// المحوّل. خدمتا المحرك تعيشان عمر التطبيق ولا تُحرران هنا.
  void dispose() {
    unawaited(_playerSubscription?.cancel());
    _playback.dispose();
    _downloadsState.dispose();
  }
}
