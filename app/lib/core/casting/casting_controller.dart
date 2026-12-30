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
import 'package:hamish_almushaf/core/casting/headphones_platform.dart';

/// ينفذ أمر تحكم على المشغل؛ الافتراضي المشغل الواحد،
/// ويستبدل في الاختبارات.
typedef CastingPlayerControl = Future<void> Function(CastingAction action);

/// متحكم الأجهزة والمزامنة، يعلم قسم الأجهزة بكل تغيير.
class CastingController extends ChangeNotifier {
  CastingController({
    CastingServer? server,
    DeviceDiscovery? discovery,
    HeadphonesPlatform? headphones,
    Stream<PlayerSnapshot>? playerStates,
    PlayerSnapshot Function()? playerSnapshot,
    CastingPlayerControl? playerControl,
  })  : _discovery = discovery ?? const DeviceDiscovery(),
        _headphones = headphones ?? MethodChannelHeadphonesPlatform(),
        _playerStates = playerStates,
        _playerSnapshot = playerSnapshot,
        _playerControl = playerControl {
    _server = server ??
        CastingServer(
          onControl: control,
          onViewersChanged: (int viewers) {
            _viewers = viewers;
            notifyListeners();
          },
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
  late final CastingServer _server;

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

  void _applySnapshot(PlayerSnapshot snapshot) {
    final CastingLiveState next =
        CastingLiveState.fromSnapshot(snapshot, now: DateTime.now());
    final bool changed = next != _liveState;
    _liveState = next;
    _server.updateState(next);
    if (changed) {
      notifyListeners();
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
      _urls = await _server.start();
      _server.updateState(_liveState);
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
    await _server.stop();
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
      final DiscoveryResult result = await _discovery.discover();
      _devices = result.devices;
      _discoveryNote = result.note;
    } on Object {
      _devices = const <DiscoveredDevice>[];
      _discoveryNote = 'تعذر اكتشاف أجهزة الشبكة الآن. تأكد أن '
          'الهاتف على واي فاي البيت نفسه، ثم حاول ثانية.';
    } finally {
      _discovering = false;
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

  /// ينفذ أمر تحكم من قسم الأجهزة أو من صفحة الواجهة
  /// الحية على المشغل الواحد نفسه.
  Future<void> control(CastingAction action) async {
    final CastingPlayerControl? injected = _playerControl;
    if (injected != null) {
      await injected(action);
      return;
    }
    final AudioPlayerService player = AudioPlayerService.instance;
    switch (action) {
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
    }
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
    unawaited(_playerSubscription?.cancel() ?? Future<void>.value());
    unawaited(_server.stop());
    super.dispose();
  }
}
