/// متحكم مزامنة الأجهزة في «هامش المصحف»: يجمع خادم
/// الواجهة الحية واكتشاف الشبكة وحالة السماعات حول المشغل
/// الواحد، فكل جهاز آخر يرى التلاوة نفسها ويتحكم بها نفسها.
///
/// نسخة واحدة تعيش عمر التطبيق: بدء البث من قسم الأجهزة
/// يستمر بعد مغادرة الإعدادات حتى يوقفه المستخدم أو يغلق
/// التطبيق، ولا يبدأ شيء وحده أبداً. أوامر صفحة الواجهة
/// الحية تنفذ على [AudioPlayerService.instance] نفسه الذي
/// تشغل منه الشاشات وإشعار التحكم وأزرار السماعة.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/audio/audio_player_service.dart';
import 'package:hamish_almushaf/core/casting/casting_models.dart';
import 'package:hamish_almushaf/core/casting/casting_server.dart';
import 'package:hamish_almushaf/core/casting/device_discovery.dart';
import 'package:hamish_almushaf/core/casting/dlna_client.dart';
import 'package:hamish_almushaf/core/casting/headphones_platform.dart';

/// ينفذ أمر تحكم على المشغل؛ الافتراضي المشغل الواحد،
/// ويستبدل في الاختبارات.
typedef CastingPlayerControl = Future<void> Function(CastingAction action);

/// يبني محتوى أقسام الواجهة الحية من مصادر التطبيق.
typedef CastingContentProvider = Future<Map<String, Object?>> Function(
    CastingSharedState shared);

/// ينفذ أمر تشغيل من الكتالوجات؛ يعيد هل عرفه.
typedef CastingCatalogControl = Future<bool> Function(CastingCommand command);

/// متحكم الأجهزة والمزامنة، يعلم قسم الأجهزة بكل تغيير.
class CastingController extends ChangeNotifier {
  CastingController({
    CastingServer? server,
    DeviceDiscovery? discovery,
    HeadphonesPlatform? headphones,
    Stream<PlayerSnapshot>? playerStates,
    PlayerSnapshot Function()? playerSnapshot,
    CastingPlayerControl? playerControl,
    CastingContentProvider? contentProvider,
    CastingCatalogControl? catalogControl,
    DlnaClient? dlnaClient,
  })  : _discovery = discovery ?? const DeviceDiscovery(),
        _headphones = headphones ?? MethodChannelHeadphonesPlatform(),
        _playerStates = playerStates,
        _playerSnapshot = playerSnapshot,
        _playerControl = playerControl,
        _contentProvider = contentProvider,
        _catalogControl = catalogControl,
        _dlna = dlnaClient ?? const DlnaClient() {
    _server = server ??
        CastingServer(
          onControl: handleCommand,
          onViewersChanged: (int viewers) {
            _viewers = viewers;
            notifyListeners();
          },
          mediaStoreInfo: _headphones.mediaStoreInfo,
          mediaStoreChunk: _headphones.readMediaStoreChunk,
        );
  }

  static CastingController? _instance;

  /// النسخة الوحيدة في التطبيق، تنشأ عند أول فتح لقسم
  /// الأجهزة فلا خادم ولا اكتشاف قبل طلب المستخدم.
  static CastingController get instance {
    return _instance ??= CastingController();
  }

  final DeviceDiscovery _discovery;
  final HeadphonesPlatform _headphones;
  final Stream<PlayerSnapshot>? _playerStates;
  final PlayerSnapshot Function()? _playerSnapshot;
  final CastingPlayerControl? _playerControl;
  CastingContentProvider? _contentProvider;
  CastingCatalogControl? _catalogControl;
  final DlnaClient _dlna;
  late final CastingServer _server;

  CastingSharedState _shared = const CastingSharedState();
  Timer? _contentTimer;

  /// تكرار المقطع الحالي ومؤقت النوم: يضبطان من لوحة
  /// المشغل على الشاشة الأخرى وينفذان هنا على المشغل
  /// الواحد، فيعملان ولو أغلقت صفحة الشاشة.
  bool _repeatTrack = false;
  Timer? _sleepTimer;
  int _sleepEndsAtMs = 0;
  bool _repeatFiring = false;
  bool _contentRefreshing = false;
  bool _contentDirty = false;
  String? _dlnaMessage;
  String? _dlnaDeviceName;
  bool _dlnaBusy = false;

  StreamSubscription<PlayerSnapshot>? _playerSubscription;
  CastingLiveState _liveState = CastingLiveState.idle(DateTime.now());
  List<String> _urls = const <String>[];
  int _viewers = 0;
  bool _starting = false;
  String? _serverError;

  List<DiscoveredDevice> _devices = const <DiscoveredDevice>[];
  bool _discovering = false;
  String? _discoveryNote;

  HeadphoneStatus? _headphoneStatus;
  bool _headphonesLoading = false;

  /// هل الواجهة الحية تبث الآن على الشبكة المحلية؟
  bool get isBroadcasting => _server.isRunning;

  /// هل بدء البث جارٍ الآن؟
  bool get isStarting => _starting;

  /// روابط فتح الواجهة الحية برمز الاقتران، فارغة بلا بث.
  List<String> get urls => _urls;

  /// رمز الاقتران الحالي يكتبه مستخدم التلفاز إن فتح
  /// العنوان بلا الرابط الكامل.
  String get pairingCode => _server.token;

  /// عدد الأجهزة التي تعرض الواجهة الحية الآن.
  int get viewers => _viewers;

  /// آخر خطأ بدء بث بصيغة عربية تعرض كما هي، أو `null`.
  String? get serverError => _serverError;

  /// حالة التلاوة الحية كما تراها الأجهزة الأخرى.
  CastingLiveState get liveState => _liveState;

  /// الحالة المشتركة: قسم الشاشات ومواضعها الآن.
  CastingSharedState get sharedState => _shared;

  /// هل تكرار المقطع الحالي مضبوط الآن؟
  bool get repeatTrack => _repeatTrack;

  /// لحظة انتهاء مؤقت النوم بالملي ثانية، وصفر بلا مؤقت.
  int get sleepEndsAtMs => _sleepEndsAtMs;

  /// آخر نتيجة دفع أو تحكم DLNA بصيغة عربية، أو `null`.
  String? get dlnaMessage => _dlnaMessage;

  /// الجهاز الذي يعمل عليه DLNA الآن إن دفع إليه.
  String? get dlnaDeviceName => _dlnaDeviceName;

  /// هل أمر DLNA جارٍ الآن؟
  bool get isDlnaBusy => _dlnaBusy;

  /// أجهزة الشبكة المكتشفة في آخر جولة.
  List<DiscoveredDevice> get devices => _devices;

  /// هل جولة اكتشاف جارية الآن؟
  bool get isDiscovering => _discovering;

  /// ملاحظة آخر جولة اكتشاف الصادقة، أو `null` قبل أول جولة.
  String? get discoveryNote => _discoveryNote;

  /// حالة السماعات الأخيرة، أو `null` قبل أول قراءة.
  HeadphoneStatus? get headphoneStatus => _headphoneStatus;

  /// هل قراءة حالة السماعات جارية الآن؟
  bool get isHeadphonesLoading => _headphonesLoading;

  PlayerSnapshot get _snapshot =>
      _playerSnapshot?.call() ?? AudioPlayerService.instance.snapshot;

  Stream<PlayerSnapshot> get _states =>
      _playerStates ?? AudioPlayerService.instance.stateStream;

  /// يبدأ سماع حالة المشغل لعرضها في قسم الأجهزة ودفعها
  /// إلى الواجهة الحية؛ ينادى عند فتح القسم، ويبقى السماع
  /// ما دام البث يعمل ولو غادر المستخدم الإعدادات.
  void ensureListening() {
    if (_playerSubscription != null) {
      return;
    }
    _applySnapshot(_snapshot);
    _playerSubscription = _states.listen(_applySnapshot);
  }

  /// ربط مزود المحتوى ومنفذ أوامر الكتالوجات من قسم
  /// الأجهزة، مرة واحدة عمر التطبيق.
  void attachContent({
    required CastingContentProvider provider,
    required CastingCatalogControl catalogControl,
  }) {
    _contentProvider ??= provider;
    _catalogControl ??= catalogControl;
    if (isBroadcasting) {
      unawaited(refreshContent());
    }
  }

  void _applySnapshot(PlayerSnapshot snapshot) {
    final CastingLiveState next =
        CastingLiveState.fromSnapshot(snapshot, now: DateTime.now()).copyWith(
      repeatTrack: _repeatTrack,
      sleepEndsAtMs: _sleepEndsAtMs,
    );
    final bool changed = next != _liveState;
    _liveState = next;
    _server.updateState(next, track: snapshot.track);
    if (changed) {
      notifyListeners();
    }
    _maybeRepeat(snapshot);
  }

  /// تنفيذ تكرار المقطع: عند انتهائه يعاد من بدايته على
  /// المشغل الواحد نفسه. علم الإطلاق يمنع تكرار التنفيذ
  /// مع لقطات انتهاء متتالية حتى يعود التشغيل.
  void _maybeRepeat(PlayerSnapshot snapshot) {
    if (snapshot.status == PlaybackStatus.playing) {
      // المشغل ينتقل لتاليه وحده عند الانتهاء إن عرفه،
      // فلا تصل حالة «انتهى» أصلاً؛ التكرار يسبق النهاية
      // بجزء ثانية ويعيد من البداية قبل الانتقال.
      final Duration remaining = snapshot.duration - snapshot.position;
      if (_repeatFiring && snapshot.position < snapshot.duration ~/ 2) {
        _repeatFiring = false;
      }
      if (_repeatTrack &&
          !_repeatFiring &&
          snapshot.track != null &&
          snapshot.duration >= const Duration(seconds: 3) &&
          remaining <= const Duration(milliseconds: 700) &&
          remaining > Duration.zero) {
        _repeatFiring = true;
        unawaited(() async {
          final CastingPlayerControl? injected = _playerControl;
          if (injected != null) {
            await injected(CastingAction.seekBack);
            return;
          }
          await AudioPlayerService.instance.seek(Duration.zero);
        }());
      }
      return;
    }
    if (!_repeatTrack ||
        _repeatFiring ||
        snapshot.status != PlaybackStatus.completed ||
        snapshot.track == null) {
      return;
    }
    _repeatFiring = true;
    unawaited(() async {
      final CastingPlayerControl? injected = _playerControl;
      if (injected != null) {
        await injected(CastingAction.seekBack);
        await injected(CastingAction.togglePlayPause);
        return;
      }
      final AudioPlayerService player = AudioPlayerService.instance;
      await player.seek(Duration.zero);
      await player.resume();
    }());
  }

  /// ضبط التكرار أو مؤقت النوم من الشاشة أو قسم الأجهزة،
  /// وبثهما فوراً فتراهما كل الشاشات متزامنتين.
  void _setRepeatSleep(CastingCommand command) {
    final double? value = command.value;
    if (value == null || !value.isFinite) {
      return;
    }
    if (command.action == CastingAction.setRepeat) {
      _repeatTrack = value >= 1;
      _repeatFiring = false;
    } else {
      _sleepTimer?.cancel();
      _sleepTimer = null;
      final int minutes = value.round().clamp(0, 240);
      if (minutes <= 0) {
        _sleepEndsAtMs = 0;
      } else {
        final Duration span = Duration(minutes: minutes);
        _sleepEndsAtMs = DateTime.now().add(span).millisecondsSinceEpoch;
        _sleepTimer = Timer(span, () {
          _sleepEndsAtMs = 0;
          _sleepTimer = null;
          final CastingPlayerControl? injected = _playerControl;
          if (injected != null) {
            if (_liveState.isPlaying) {
              unawaited(injected(CastingAction.togglePlayPause));
            }
          } else {
            unawaited(AudioPlayerService.instance.pause());
          }
          _applySnapshot(_snapshot);
        });
      }
    }
    _applySnapshot(_snapshot);
  }

  /// تجديد محتوى الأقسام ودفعه للشاشات؛ التغييرات
  /// المتقاربة تجمع فلا يبنى المحتوى مرتين معاً.
  Future<void> refreshContent() async {
    final CastingContentProvider? provider = _contentProvider;
    if (provider == null) {
      return;
    }
    if (_contentRefreshing) {
      _contentDirty = true;
      return;
    }
    _contentRefreshing = true;
    try {
      do {
        _contentDirty = false;
        final Map<String, Object?> content = await provider(_shared);
        _server.updateContent(content);
      } while (_contentDirty);
    } on Object {
      // المحتوى السابق يبقى على الشاشات؛ التجديد التالي
      // الدوري يحاول ثانية بلا إسقاط البث.
    } finally {
      _contentRefreshing = false;
    }
  }

  /// يبدأ بث الواجهة الحية على شبكة الواي فاي المحلية.
  Future<void> startBroadcast() async {
    if (isBroadcasting || _starting) {
      return;
    }
    ensureListening();
    _starting = true;
    _serverError = null;
    notifyListeners();
    try {
      unawaited(_headphones.acquireMulticastLock());
      _urls = await _server.start();
      _server.updateShared(_shared);
      _applySnapshot(_snapshot);
      unawaited(refreshContent());
      // المواقيت والعد التنازلي وآية اليوم تتجدد دورياً
      // ما دام البث يعمل، فلا تبقى شاشة على أمس.
      _contentTimer?.cancel();
      _contentTimer = Timer.periodic(
        const Duration(seconds: 30),
        (Timer _) => unawaited(refreshContent()),
      );
    } on Object {
      _urls = const <String>[];
      _serverError = 'تعذر بدء الواجهة الحية على هذا الهاتف الآن. '
          'تأكد أن الواي فاي يعمل، ثم حاول ثانية.';
    } finally {
      _starting = false;
      notifyListeners();
    }
  }

  /// يوقف البث فوراً ويميت رابط الاقتران القديم.
  Future<void> stopBroadcast() async {
    _contentTimer?.cancel();
    _contentTimer = null;
    await _server.stop();
    unawaited(_headphones.releaseMulticastLock());
    _urls = const <String>[];
    _viewers = 0;
    notifyListeners();
  }

  /// جولة اكتشاف أجهزة الشبكة المحلية عند طلب المستخدم.
  Future<void> discoverDevices() async {
    if (_discovering) {
      return;
    }
    _discovering = true;
    notifyListeners();
    try {
      unawaited(_headphones.acquireMulticastLock());
      final DiscoveryResult result = await _discovery.discover();
      _devices = result.devices;
      _discoveryNote = result.note;
    } on Object {
      _devices = const <DiscoveredDevice>[];
      _discoveryNote = 'تعذر اكتشاف أجهزة الشبكة الآن. تأكد أن '
          'الهاتف على واي فاي البيت نفسه، ثم حاول ثانية.';
    } finally {
      if (!isBroadcasting) {
        unawaited(_headphones.releaseMulticastLock());
      }
      _discovering = false;
      notifyListeners();
    }
  }

  /// دفع صوت المقطع الحالي إلى جهاز DLNA وتشغيله عنده.
  /// يبدأ البث المحلي أولاً إن لم يعمل، لأن الجهاز يجلب
  /// الصوت من خادم الهاتف نفسه.
  Future<void> pushToDlna(DiscoveredDevice device) async {
    if (_dlnaBusy) {
      return;
    }
    _dlnaBusy = true;
    notifyListeners();
    try {
      if (!isBroadcasting) {
        await startBroadcast();
      }
      final String? mediaUrl = await _server.mediaUrlFor(device.address);
      if (mediaUrl == null) {
        _dlnaMessage = 'شغل تلاوة أو محاضرة أولاً، ثم ادفع '
            'صوتها إلى ${device.name}.';
        return;
      }
      final DlnaResult result = await _dlna.pushAndPlay(
        device,
        mediaUrl: mediaUrl,
        title: _liveState.title,
        artist: _liveState.reciterName,
        mimeType: _server.currentMimeType,
        startAt: _liveState.position +
            (_liveState.clipStartMs > 0
                ? Duration(milliseconds: _liveState.clipStartMs)
                : Duration.zero),
      );
      _dlnaMessage = result.message;
      _dlnaDeviceName = result.ok ? device.name : _dlnaDeviceName;
    } finally {
      _dlnaBusy = false;
      notifyListeners();
    }
  }

  /// تحكم DLNA بجهاز دفع إليه: تشغيل أو إيقاف أو حجم صوت.
  Future<void> dlnaControl(
    DiscoveredDevice device,
    String action, {
    double? volume,
  }) async {
    if (_dlnaBusy) {
      return;
    }
    _dlnaBusy = true;
    notifyListeners();
    try {
      final DlnaResult result = switch (action) {
        'play' => await _dlna.play(device),
        'pause' => await _dlna.pause(device),
        'stop' => await _dlna.stop(device),
        'seek' => await _dlna.seekTo(device, _liveState.position),
        'volume' => await _dlna.setVolume(device, volume ?? 0.5),
        _ => const DlnaResult(ok: false, message: 'أمر غير معروف.'),
      };
      _dlnaMessage = result.message;
      if (action == 'stop' && result.ok) {
        _dlnaDeviceName = null;
      }
    } finally {
      _dlnaBusy = false;
      notifyListeners();
    }
  }

  /// يقرأ حالة السماعات ومخرج الصوت الآن.
  Future<void> refreshHeadphones() async {
    if (_headphonesLoading) {
      return;
    }
    _headphonesLoading = true;
    notifyListeners();
    try {
      _headphoneStatus = await _headphones.status();
    } finally {
      _headphonesLoading = false;
      notifyListeners();
    }
  }

  /// ضبط حجم صوت الوسائط من قسم الأجهزة إن رد الجسر
  /// الأصلي؛ بلا جسر لا يدعى ضبط لم يحدث.
  Future<bool> setVolume(double fraction) async {
    final bool done = await _headphones.setVolume(fraction);
    if (done) {
      await refreshHeadphones();
    }
    return done;
  }

  /// رفع حجم الصوت أو خفضه خطوة نظامية واحدة.
  Future<bool> adjustVolume(int steps) async {
    final bool done = await _headphones.adjustVolume(steps);
    if (done) {
      await refreshHeadphones();
    }
    return done;
  }

  /// فتح إعدادات بلوتوث النظام للاقتران والتبديل؛ بلا جسر
  /// أصلي يرجع `false` وتقول الواجهة الطريق اليدوي بصدق.
  Future<bool> openBluetoothSettings() {
    return _headphones.openBluetoothSettings();
  }

  /// ينفذ أمراً من قسم الأجهزة أو الشاشة الأخرى: تحكم
  /// بالمشغل الواحد، أو تغيير الحالة المشتركة فيبث لكل
  /// الشاشات، أو تشغيل من الكتالوجات.
  Future<void> handleCommand(CastingCommand command) async {
    switch (command.action) {
      case CastingAction.openSection:
        final CastingSectionKind? section = command.section;
        if (section != null) {
          _setShared(
            _shared.copyWith(
              section: section,
              reciterId: command.reciterId,
            ),
            // صفحات تقرأ حالة الهاتف لحظة فتحها: الورد
            // والإعدادات والأسماء تجدد محتواها فوراً فلا
            // تعرض الشاشة لقطة قديمة من قبل تغيير على الهاتف.
            refresh: section == CastingSectionKind.names ||
                section == CastingSectionKind.wird ||
                section == CastingSectionKind.settings,
          );
        }
      case CastingAction.openSurah:
        final int? surah = command.surahNumber;
        if (surah != null) {
          _setShared(
              _shared.copyWith(
                section: CastingSectionKind.mushaf,
                surahNumber: surah,
                ayahNumber: command.ayahNumber ?? 1,
              ),
              refresh: true);
        }
      case CastingAction.openAdhkar:
        _setShared(
            _shared.copyWith(
              section: CastingSectionKind.adhkar,
              adhkarCategory: command.category ?? _shared.adhkarCategory,
              adhkarIndex: command.index ?? 0,
              adhkarCount: 0,
              hisnChapter: -1,
            ),
            refresh: true);
      case CastingAction.countDhikr:
        _setShared(
          _shared.copyWith(adhkarCount: _shared.adhkarCount + 1),
        );
      case CastingAction.resetDhikr:
        _setShared(_shared.copyWith(adhkarCount: 0));
      case CastingAction.openLecture:
        _setShared(
            _shared.copyWith(
              section: CastingSectionKind.lectures,
              lectureId: command.lectureId,
            ),
            refresh: true);
      case CastingAction.openHisn:
        final int encoded = command.index ?? 0;
        if (encoded >= 0 && encoded <= 133) {
          _setShared(
            _shared.copyWith(
              section: CastingSectionKind.adhkar,
              hisnChapter: encoded - 1,
            ),
            refresh: true,
          );
        }
      case CastingAction.openNames:
        _setShared(
          _shared.copyWith(
            section: CastingSectionKind.names,
            namesCategory: command.category ?? _shared.namesCategory,
          ),
          refresh: true,
        );
      case CastingAction.playRecitation:
      case CastingAction.playLecture:
      case CastingAction.playEpisode:
        final CastingCatalogControl? catalog = _catalogControl;
        if (catalog != null) {
          final bool handled = await catalog(command);
          if (handled && command.action == CastingAction.playRecitation) {
            _setShared(_shared.copyWith(
              section: CastingSectionKind.recitation,
              reciterId: command.reciterId,
              surahNumber: command.surahNumber,
            ));
          }
        }
      case CastingAction.setRepeat:
      case CastingAction.setSleepTimer:
        _setRepeatSleep(command);
      case CastingAction.togglePlayPause:
      case CastingAction.next:
      case CastingAction.previous:
      case CastingAction.seekBack:
      case CastingAction.seekForward:
      case CastingAction.seekTo:
      case CastingAction.setSpeed:
        await _playerCommand(command);
    }
  }

  void _setShared(CastingSharedState next, {bool refresh = false}) {
    if (next == _shared && !refresh) {
      return;
    }
    _shared = next;
    _server.updateShared(next);
    notifyListeners();
    if (refresh) {
      unawaited(refreshContent());
    }
  }

  /// فتح قسم على الشاشات من الهاتف نفسه.
  void openSection(CastingSectionKind section) {
    unawaited(handleCommand(
      CastingCommand(CastingAction.openSection, section: section),
    ));
  }

  Future<void> _playerCommand(CastingCommand command) async {
    final CastingPlayerControl? injected = _playerControl;
    if (injected != null) {
      await injected(command.action);
      return;
    }
    final AudioPlayerService player = AudioPlayerService.instance;
    switch (command.action) {
      case CastingAction.togglePlayPause:
        await player.togglePlayPause();
      case CastingAction.next:
        await player.next();
      case CastingAction.previous:
        await player.previous();
      case CastingAction.seekBack:
        await player.seek(
          _clampedSeek(player.snapshot, const Duration(seconds: -10)),
        );
      case CastingAction.seekForward:
        await player.seek(
          _clampedSeek(player.snapshot, const Duration(seconds: 10)),
        );
      case CastingAction.seekTo:
        final double? value = command.value;
        if (value != null) {
          await player.seek(
            _clampedSeek(
              player.snapshot,
              Duration(milliseconds: value.round()) - player.snapshot.position,
            ),
          );
        }
      case CastingAction.setSpeed:
        final double? value = command.value;
        if (value != null) {
          await player.setSpeed(value.clamp(0.5, 2).toDouble());
        }
      case CastingAction.openSection:
      case CastingAction.openSurah:
      case CastingAction.openAdhkar:
      case CastingAction.countDhikr:
      case CastingAction.resetDhikr:
      case CastingAction.openLecture:
      case CastingAction.openHisn:
        final int encoded = command.index ?? 0;
        if (encoded >= 0 && encoded <= 133) {
          _setShared(
            _shared.copyWith(
              section: CastingSectionKind.adhkar,
              hisnChapter: encoded - 1,
            ),
            refresh: true,
          );
        }
      case CastingAction.openNames:
        _setShared(
          _shared.copyWith(
            section: CastingSectionKind.names,
            namesCategory: command.category ?? _shared.namesCategory,
          ),
          refresh: true,
        );
      case CastingAction.playRecitation:
      case CastingAction.playLecture:
      case CastingAction.playEpisode:
      case CastingAction.setRepeat:
      case CastingAction.setSleepTimer:
        break;
    }
  }

  /// توافق قسم الأجهزة الحالي: أمر مشغل بلا معاملات.
  Future<void> control(CastingAction action) {
    return handleCommand(CastingCommand(action));
  }

  Duration _clampedSeek(PlayerSnapshot snapshot, Duration delta) {
    Duration target = snapshot.position + delta;
    if (target < Duration.zero) {
      target = Duration.zero;
    }
    if (snapshot.duration > Duration.zero && target > snapshot.duration) {
      target = snapshot.duration;
    }
    return target;
  }

  @override
  void dispose() {
    _contentTimer?.cancel();
    _sleepTimer?.cancel();
    unawaited(_playerSubscription?.cancel() ?? Future<void>.value());
    unawaited(_server.stop());
    super.dispose();
  }
}
