/// تنزيل سور قارئ كلها إلى تخزين الهاتف العام، متحكماً واحداً
/// يخدم صفحة القارئ وبطاقة الإعدادات معاً.
///
/// العمل تباعاً سورة سورة عبر بوابة الصوت نفسها، فكل سورة
/// تنزّل باسمها العربي إلى مجلد هامش المصحف في موسيقى
/// الهاتف كما تنزّل مفردة، وبحقوق مصدرها كما وثّقت في
/// الكتالوج. قبل البدء يفحص ما على الهاتف فعلاً: المنزّلة
/// أصلاً تتخطى وتظهر منزّلة بحجمها ولا تعاد أبداً، وخطأ
/// سورة لا يوقف الباقي.
///
/// الإيقاف المؤقت يلغي السورة الجارية وحدها فيحذف أثرها
/// الناقص، ولا يبدأ بعدها سورة؛ المنزّلة قبلها محفوظة على
/// الهاتف كما هي. الاستئناف يعيد الفحص ويتخطى المنزّلة
/// ويكمل من أول سورة ناقصة، فلا يعاد من الصفر إلا السورة
/// التي أوقفت أثناء تنزيلها وحدها، لأن التنزيل الأصلي لا
/// يحتفظ بجزء ناقص يستكمل منه. المتحكم يعيش عمر التطبيق،
/// فإغلاق صفحة القارئ أو الإعدادات لا يوقف التنزيل، وبعد
/// إغلاق التطبيق نفسه يكفي فتح البطاقة والاستئناف: الفحص
/// يجد المنزّلة ويكمل الباقي.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/features/reciters/audio_gateway.dart';
import 'package:hamish_almushaf/features/reciters/reciters_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة عمل تنزيل الكل في لحظة ما.
enum DownloadAllSurahsStatus {
  /// لا عمل جارٍ ولا موقوف لقارئ بعينه.
  idle,

  /// يفحص ما على الهاتف قبل أول سورة.
  checking,

  /// ينزّل الآن سورة بعد سورة.
  running,

  /// طلب الإيقاف وينتظر حسم السورة الجارية.
  pausing,

  /// موقوف بطلب المستخدم؛ المنزّلة محفوظة والباقي ينتظر.
  paused,

  /// سوره المتاحة كلها على الهاتف.
  completed,

  /// انتهت الجولة وبقيت سور تعذرت، تعاد وحدها عند الطلب.
  completedWithFailures,
}

/// لقطة عمل تنزيل الكل: قارئه وتقدمه الكلي والجاري، تصلح
/// للعرض كما هي في صفحة القارئ وبطاقة الإعدادات.
class DownloadAllSurahsState {
  const DownloadAllSurahsState({
    this.status = DownloadAllSurahsStatus.idle,
    this.reciterId,
    this.reciterName,
    this.totalSurahs = 0,
    this.downloadedCount = 0,
    this.failedCount = 0,
    this.currentSurahNumber,
    this.currentSurahName,
    this.currentFraction,
    this.currentReceivedBytes,
    this.currentTotalBytes,
    this.downloadedBytes = 0,
    this.message,
  });

  final DownloadAllSurahsStatus status;

  /// قارئ العمل واسمه، و`null` قبل أي عمل.
  final String? reciterId;
  final String? reciterName;

  /// سوره المتاحة كلها، والمنزّلة منها على الهاتف الآن
  /// (بما فيها ما نزّل قبل هذه الجولة)، والمتعذرة في الجولة.
  final int totalSurahs;
  final int downloadedCount;
  final int failedCount;

  /// السورة الجارية ورقمها ونسبة تنزيلها وحجمها إن أعلنه
  /// المصدر، وكلها `null` خارج الجري.
  final int? currentSurahNumber;
  final String? currentSurahName;
  final double? currentFraction;
  final int? currentReceivedBytes;
  final int? currentTotalBytes;

  /// مجموع أحجام المنزّلة على الهاتف بالبايت.
  final int downloadedBytes;

  /// رسالة عربية صالحة للعرض تصف الحالة أو نتيجتها.
  final String? message;

  /// هل العمل جارٍ الآن فلا يبدأ عمل آخر؟
  bool get isActive =>
      status == DownloadAllSurahsStatus.checking ||
      status == DownloadAllSurahsStatus.running ||
      status == DownloadAllSurahsStatus.pausing;

  /// هل هذا العمل لقارئ بعينه؟
  bool isFor(String id) => reciterId == id;

  /// تقدم اكتمال سوره على الهاتف 0..1، فيه كسر السورة
  /// الجارية، فلا يقفز الرقم عند اكتمال كل سورة وحدها.
  double get overallFraction {
    if (totalSurahs <= 0) {
      return 0;
    }
    final double current =
        status == DownloadAllSurahsStatus.running ? currentFraction ?? 0 : 0;
    return ((downloadedCount + current) / totalSurahs).clamp(0, 1).toDouble();
  }

  /// نسبة الاكتمال عدداً صحيحاً للعرض.
  int get percent => (overallFraction * 100).round();

  /// الحجم التقريبي الكلي بالبايت من متوسط المنزّلة، و`null`
  /// قبل ثلاث سور منزّلة فلا يخمّن من سورة واحدة. تقريبي
  /// فعلاً: أطوال السور تتفاوت كثيراً.
  int? get estimatedTotalBytes {
    if (downloadedCount < 3 || downloadedBytes <= 0 || totalSurahs <= 0) {
      return null;
    }
    return (downloadedBytes / downloadedCount * totalSurahs).round();
  }
}

/// ملخص سور قارئ على الهاتف من حالات التنزيل نفسها، لعرض
/// التقدم ولو لم يبدأ عمل تنزيل كل في هذه الجلسة.
class ReciterDownloadSummary {
  const ReciterDownloadSummary({
    required this.totalSurahs,
    required this.downloadedCount,
    required this.downloadingCount,
    required this.checkingCount,
    required this.downloadedBytes,
  });

  final int totalSurahs;
  final int downloadedCount;
  final int downloadingCount;
  final int checkingCount;
  final int downloadedBytes;

  bool get allDownloaded => totalSurahs > 0 && downloadedCount >= totalSurahs;

  double get fraction => totalSurahs <= 0
      ? 0
      : (downloadedCount / totalSurahs).clamp(0, 1).toDouble();

  int get percent => (fraction * 100).round();

  /// الحجم التقريبي الكلي كما في [DownloadAllSurahsState].
  int? get estimatedTotalBytes {
    if (downloadedCount < 3 || downloadedBytes <= 0 || totalSurahs <= 0) {
      return null;
    }
    return (downloadedBytes / downloadedCount * totalSurahs).round();
  }
}

/// يلخص حالات تنزيل سور [reciter] المتاحة من خريطة البوابة.
ReciterDownloadSummary summarizeReciterDownloads(
  Reciter reciter,
  Map<String, AudioDownloadState> downloads,
) {
  int downloaded = 0;
  int downloading = 0;
  int checking = 0;
  int bytes = 0;
  for (final int surah in reciter.playableSurahs) {
    final AudioDownloadState? state =
        downloads[AudioTrackRequest.forReciter(reciter, surah).key];
    switch (state?.status) {
      case AudioDownloadStatus.downloaded:
        downloaded++;
        bytes += state?.sizeBytes ?? 0;
      case AudioDownloadStatus.downloading:
        downloading++;
      case AudioDownloadStatus.checking:
        checking++;
      case null:
        checking++;
      case AudioDownloadStatus.notDownloaded ||
            AudioDownloadStatus.unavailable ||
            AudioDownloadStatus.error:
        break;
    }
  }
  return ReciterDownloadSummary(
    totalSurahs: reciter.playableSurahs.length,
    downloadedCount: downloaded,
    downloadingCount: downloading,
    checkingCount: checking,
    downloadedBytes: bytes,
  );
}

/// متحكم تنزيل الكل الواحد؛ احصل عليه من
/// [DownloadAllSurahsController.instance] فيعيش العمل بعد
/// إغلاق أي صفحة، وتراه صفحة القارئ وبطاقة الإعدادات معاً.
final class DownloadAllSurahsController {
  DownloadAllSurahsController._();

  /// نسخة اختبار معزولة، لا تستعمل في التطبيق.
  @visibleForTesting
  DownloadAllSurahsController.forTesting() : this._();

  static final DownloadAllSurahsController instance =
      DownloadAllSurahsController._();

  /// مفتاح آخر قارئ اختير لتنزيل الكل، لتفتح البطاقة عليه.
  static const String lastReciterPrefsKey =
      'download_all_surahs_last_reciter_id_v1';

  final ValueNotifier<DownloadAllSurahsState> _state =
      ValueNotifier<DownloadAllSurahsState>(const DownloadAllSurahsState());

  /// لقطة العمل الحالية، تتحدث مع كل تقدم.
  ValueListenable<DownloadAllSurahsState> get state => _state;

  ReciterAudioGateway? _gateway;
  ReciterAudioGateway? _listenedGateway;
  Reciter? _reciter;
  AudioTrackRequest? _currentRequest;
  bool _pauseRequested = false;
  int _failedCount = 0;
  int _runToken = 0;
  DateTime _lastPublish = DateTime.fromMillisecondsSinceEpoch(0);
  int _lastPublishedDownloaded = -1;

  /// هل العمل الجاري أو الموقوف يستعمل هذه البوابة؟ بها لا
  /// تحرر بطاقة أنشأت بوابتها بنفسها وبوابتها ما زالت تعمل.
  bool usesGateway(ReciterAudioGateway gateway) =>
      identical(_gateway, gateway) &&
      _state.value.status != DownloadAllSurahsStatus.idle;

  /// آخر قارئ اختير لتنزيل الكل في جلسة سابقة، أو `null`.
  static Future<String?> loadLastReciterId() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      return prefs.getString(lastReciterPrefsKey);
    } on Object {
      return null;
    }
  }

  /// يحفظ آخر قارئ اختير، فتفتح البطاقة عليه المرة التالية.
  static Future<void> saveLastReciterId(String reciterId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance()
          .timeout(const Duration(milliseconds: 300));
      await prefs.setString(lastReciterPrefsKey, reciterId);
    } on Object {
      // تعذر الحفظ لا يمنع التنزيل؛ الاختيار يعمل في الجلسة.
    }
  }

  /// يبدأ تنزيل سور [reciter] كلها أو يستأنفه من حيث وقف:
  /// يفحص الهاتف، يتخطى المنزّلة بحجمها، وينزّل الناقصة
  /// تباعاً إلى تخزين الهاتف العام. يعيد هل بدأ فعلاً؛ عمل
  /// جارٍ الآن لأي قارئ يمنع بدء ثانٍ فلا تتزاحم التنزيلات.
  Future<bool> startOrResume({
    required ReciterAudioGateway gateway,
    required Reciter reciter,
  }) async {
    if (_state.value.isActive) {
      return false;
    }
    if (!reciter.downloadAllowed || reciter.playableSurahs.isEmpty) {
      return false;
    }
    final int token = ++_runToken;
    _pauseRequested = false;
    _failedCount = 0;
    _currentRequest = null;
    _gateway = gateway;
    _reciter = reciter;
    _listenedGateway?.downloadStates.removeListener(_onDownloadStates);
    _listenedGateway = gateway;
    gateway.downloadStates.addListener(_onDownloadStates);
    unawaited(saveLastReciterId(reciter.id));
    _publish(
      DownloadAllSurahsStatus.checking,
      message: 'جارٍ فحص السور المنزّلة على هاتفك…',
      force: true,
    );
    unawaited(_run(token, gateway, reciter));
    return true;
  }

  /// يستأنف عملاً موقوفاً أو ناقصاً؛ هو [startOrResume] نفسه،
  /// فالاستئناف فحص وتخطي منزّل وإكمال ناقص، لا حالة خاصة.
  Future<bool> resume({
    required ReciterAudioGateway gateway,
    required Reciter reciter,
  }) {
    return startOrResume(gateway: gateway, reciter: reciter);
  }

  /// يوقف العمل مؤقتاً: يلغي السورة الجارية وحدها ويحذف
  /// أثرها الناقص، ولا يبدأ بعدها سورة. المنزّلة محفوظة،
  /// والاستئناف يكمل من أول ناقصة. يعيد هل كان عمل جارٍ.
  Future<bool> pause() async {
    if (!_state.value.isActive) {
      return false;
    }
    _pauseRequested = true;
    _publish(
      DownloadAllSurahsStatus.pausing,
      message: 'جارٍ إيقاف التنزيل…',
      force: true,
    );
    final ReciterAudioGateway? gateway = _gateway;
    final ReciterDownloadManager? manager = gateway is ReciterDownloadManager
        ? gateway! as ReciterDownloadManager
        : null;
    final AudioTrackRequest? current = _currentRequest;
    if (manager != null && current != null) {
      // التنزيل قد يكون في فحصه المسبق قبل وصوله الأصلي،
      // فالإلغاء يعاد قليلاً حتى يمسك الجارية فعلاً، ولا
      // ينتظر اكتمال سورة طويلة ليقف.
      final int token = _runToken;
      for (int attempt = 0; attempt < 25; attempt++) {
        if (token != _runToken || !_pauseRequested) {
          break;
        }
        final bool cancelled = await manager.cancelDownload(current);
        if (cancelled || !identical(_currentRequest, current)) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
    }
    return true;
  }

  Future<void> _run(
    int token,
    ReciterAudioGateway gateway,
    Reciter reciter,
  ) async {
    final ReciterDownloadManager? manager = gateway is ReciterDownloadManager
        ? gateway as ReciterDownloadManager
        : null;
    if (manager != null) {
      try {
        await manager.refreshDownloadedStates(
          reciter.playableSurahs.map(
            (int surah) => AudioTrackRequest.forReciter(reciter, surah),
          ),
        );
      } on Object {
        // تعذر الفحص الجماعي لا يمنع الجولة؛ تنزيل كل سورة
        // يفحص وجودها بنفسه قبل جلبها.
      }
    }
    if (token != _runToken) {
      return;
    }
    if (_pauseRequested) {
      _finishPaused();
      return;
    }
    _publish(DownloadAllSurahsStatus.running, force: true);
    for (final int surah in reciter.playableSurahs) {
      if (token != _runToken) {
        return;
      }
      if (_pauseRequested) {
        _finishPaused();
        return;
      }
      final AudioTrackRequest request =
          AudioTrackRequest.forReciter(reciter, surah);
      final AudioDownloadState? existing =
          gateway.downloadStates.value[request.key];
      if (existing?.status == AudioDownloadStatus.downloaded) {
        continue;
      }
      if (!request.downloadAllowed || request.audioUrl == null) {
        _failedCount++;
        _publish(DownloadAllSurahsStatus.running);
        continue;
      }
      _currentRequest = request;
      _publish(DownloadAllSurahsStatus.running, force: true);
      try {
        await gateway.download(request);
      } on Object {
        // بوابة ترمي بدل حالة خطأ: تعد السورة متعذرة ويكمل.
      }
      _currentRequest = null;
      if (token != _runToken) {
        return;
      }
      final AudioDownloadState? after =
          gateway.downloadStates.value[request.key];
      switch (after?.status) {
        case AudioDownloadStatus.downloaded:
          _publish(DownloadAllSurahsStatus.running, force: true);
        case AudioDownloadStatus.notDownloaded:
          // ألغيت الجارية: إيقافنا أو إلغاء المستخدم لها من
          // صفها، فالعمل كله يقف مؤقتاً احتراماً لطلبه،
          // والمنزّلة قبلها محفوظة للاستئناف.
          _pauseRequested = true;
          _finishPaused();
          return;
        case AudioDownloadStatus.error ||
              AudioDownloadStatus.unavailable ||
              AudioDownloadStatus.checking ||
              AudioDownloadStatus.downloading ||
              null:
          _failedCount++;
          _publish(DownloadAllSurahsStatus.running, force: true);
      }
    }
    if (token != _runToken) {
      return;
    }
    final ReciterDownloadSummary summary =
        summarizeReciterDownloads(reciter, gateway.downloadStates.value);
    if (summary.allDownloaded) {
      _publish(
        DownloadAllSurahsStatus.completed,
        message: 'اكتملت سوره كلها (${summary.totalSurahs}) '
            'في مجلد هامش المصحف بموسيقى هاتفك.',
        force: true,
      );
    } else {
      _publish(
        DownloadAllSurahsStatus.completedWithFailures,
        message: 'نزّلت ${summary.downloadedCount} من '
            '${summary.totalSurahs} سورة، وتعذرت $_failedCount؛ '
            'أعد المحاولة فتكمل الناقصة وحدها.',
        force: true,
      );
    }
  }

  void _finishPaused() {
    final Reciter? reciter = _reciter;
    final ReciterAudioGateway? gateway = _gateway;
    final int downloaded = reciter == null || gateway == null
        ? _state.value.downloadedCount
        : summarizeReciterDownloads(reciter, gateway.downloadStates.value)
            .downloadedCount;
    _publish(
      DownloadAllSurahsStatus.paused,
      message: 'موقوف مؤقتاً؛ المنزّلة $downloaded سورة محفوظة '
          'على هاتفك، والاستئناف يكمل من حيث وقف.',
      force: true,
    );
  }

  /// تقدم السورة الجارية من خريطة البوابة، مروّضاً فلا
  /// يعاد بناء الواجهة مع كل بايت: عند تغير عدد المنزّلة
  /// أو كل مئة ملي ثانية أيهما أسبق، والحركة الناعمة في
  /// الواجهة تصل بين اللقطات.
  void _onDownloadStates() {
    final Reciter? reciter = _reciter;
    final ReciterAudioGateway? gateway = _gateway;
    if (reciter == null || gateway == null) {
      return;
    }
    final DownloadAllSurahsStatus status = _state.value.status;
    if (status == DownloadAllSurahsStatus.idle) {
      return;
    }
    final ReciterDownloadSummary summary =
        summarizeReciterDownloads(reciter, gateway.downloadStates.value);
    final DateTime now = DateTime.now();
    if (summary.downloadedCount == _lastPublishedDownloaded &&
        now.difference(_lastPublish) < const Duration(milliseconds: 100)) {
      return;
    }
    _publish(status, message: _state.value.message);
  }

  void _publish(
    DownloadAllSurahsStatus status, {
    String? message,
    bool force = false,
  }) {
    final Reciter? reciter = _reciter;
    final ReciterAudioGateway? gateway = _gateway;
    if (reciter == null || gateway == null) {
      return;
    }
    final ReciterDownloadSummary summary =
        summarizeReciterDownloads(reciter, gateway.downloadStates.value);
    final AudioTrackRequest? current = _currentRequest;
    final AudioDownloadState? currentState =
        current == null ? null : gateway.downloadStates.value[current.key];
    final bool running = status == DownloadAllSurahsStatus.running ||
        status == DownloadAllSurahsStatus.pausing;
    _lastPublish = DateTime.now();
    _lastPublishedDownloaded = summary.downloadedCount;
    _state.value = DownloadAllSurahsState(
      status: status,
      reciterId: reciter.id,
      reciterName: reciter.name,
      totalSurahs: summary.totalSurahs,
      downloadedCount: summary.downloadedCount,
      failedCount: _failedCount,
      currentSurahNumber: running ? current?.surahNumber : null,
      currentSurahName: running ? current?.surahName : null,
      currentFraction: running ? currentState?.progress : null,
      currentReceivedBytes: running ? currentState?.receivedBytes : null,
      currentTotalBytes: running ? currentState?.totalBytes : null,
      downloadedBytes: summary.downloadedBytes,
      message: message ?? (force ? null : _state.value.message),
    );
  }
}
