/// خادم الواجهة الحية الكاملة على الشبكة المحلية في
/// «هامش المصحف».
///
/// عند تشغيله من قسم الأجهزة يفتح خادم HTTP صغيراً على
/// واي فاي البيت وحده: صفحة عربية كبيرة لشاشة التلفاز أو
/// هاتف آخر فيها اليوم والمصحف والتلاوة والمحاضرات
/// والأذكار والمواقيت، تتحدث لحظياً ببث أحداث الخادم
/// (SSE)، وأزرارها تحكم راجع إلى المشغل الواحد والحالة
/// المشتركة. صوت المقطع نفسه يبث إلى الشاشة أو جهاز DLNA
/// من نقطة /media: الرابط البعيد يوكّل بترويسات مصدره،
/// والملف المحلي يقرأ نطاقياً، وملف MediaStore يقرأ عبر
/// الجسر الأصلي بقطع، فلا روابط مصدر ولا مسارات تخرج.
///
/// الرابط يحمل رمز اقتران عشوائياً يولد مع كل تشغيل، وبلا
/// الرمز لا محتوى ولا حالة ولا صوت ولا أمر. لا شيء يخرج
/// إلى الإنترنت من الخادم نفسه إلا جلب صوت المقطع البعيد
/// من مصدره الذي يشغله الهاتف أصلاً، وفيديو يوتيوب إن
/// ضغطه مستخدم الشاشة فيعرض بمشغله الرسمي من عنده.
///
/// بصدق: هذه صفحة متصفح حية وبث صوت محلي ودفع DLNA،
/// ليست Chromecast ولا AirPlay ولا مرآة لشاشة الهاتف.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart' show ByteData, rootBundle;
import 'package:hamish_almushaf/core/audio/audio_models.dart';
import 'package:hamish_almushaf/core/casting/casting_models.dart';
import 'package:hamish_almushaf/core/casting/tv_page.dart';

/// ينفذ أمر تحكم وصل من صفحة الواجهة الحية.
typedef CastingControlHandler = Future<void> Function(CastingCommand command);

/// قارئ ملف MediaStore عبر الجسر الأصلي لبثه نطاقياً.
typedef CastingMediaStoreInfo = Future<({int sizeBytes, String mimeType})?>
    Function(String uri);
typedef CastingMediaStoreChunk = Future<Uint8List?> Function(
  String uri, {
  required int offset,
  required int length,
});

/// خادم الواجهة الحية المحلي؛ نسخة واحدة يديرها متحكم
/// الأجهزة، وتشغيله وإيقافه بيد المستخدم وحده.
class CastingServer {
  CastingServer({
    required CastingControlHandler onControl,
    void Function(int viewers)? onViewersChanged,
    CastingMediaStoreInfo? mediaStoreInfo,
    CastingMediaStoreChunk? mediaStoreChunk,
    Random? random,
  })  : _onControl = onControl,
        _onViewersChanged = onViewersChanged,
        _mediaStoreInfo = mediaStoreInfo,
        _mediaStoreChunk = mediaStoreChunk,
        _random = random ?? Random.secure();

  /// المنفذ المفضل؛ إن كان مشغولاً يأخذ النظام منفذاً حراً
  /// ويظهر في الرابط كما هو، فلا فشل صامت ولا رابط كاذب.
  static const int preferredPort = 8765;

  static const String _tokenAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  final CastingControlHandler _onControl;
  final void Function(int viewers)? _onViewersChanged;
  final CastingMediaStoreInfo? _mediaStoreInfo;
  final CastingMediaStoreChunk? _mediaStoreChunk;
  final Random _random;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _requests;
  Timer? _heartbeat;
  final Set<HttpResponse> _eventClients = <HttpResponse>{};
  CastingLiveState _state = CastingLiveState.idle(DateTime.now());
  CastingSharedState _shared = const CastingSharedState();
  Map<String, Object?> _content = const <String, Object?>{};
  int _contentVersion = 0;
  AudioTrack? _track;
  String _token = '';
  int _port = 0;
  InternetAddress? _bindAddress;

  /// هل الخادم يعمل الآن؟
  bool get isRunning => _server != null;

  /// رمز الاقتران الحالي، وفارغ قبل أول تشغيل.
  String get token => _token;

  /// منفذ الخادم الفعلي بعد التشغيل.
  int get port => _port;

  /// عدد صفحات الواجهة المفتوحة الآن على أجهزة أخرى.
  int get viewers => _eventClients.length;

  /// آخر حالة معروضة على الأجهزة الأخرى.
  CastingLiveState get state => _state;

  /// الحالة المشتركة الحالية بين الشاشات.
  CastingSharedState get shared => _shared;

  /// رقم نسخة المحتوى؛ تبدله يعلم الشاشات أن تجلب
  /// /content.json من جديد.
  int get contentVersion => _contentVersion;

  /// يشغل الخادم على كل عناوين الهاتف المحلية، أو على
  /// [address] وحده إن أعطي (للاختبارات على الحلقة المحلية).
  Future<List<String>> start({InternetAddress? address, int? port}) async {
    if (isRunning) {
      return urls();
    }
    _token = _generateToken();
    final InternetAddress bindAddress = address ?? InternetAddress.anyIPv4;
    try {
      _server = await HttpServer.bind(bindAddress, port ?? preferredPort);
    } on SocketException {
      _server = await HttpServer.bind(bindAddress, 0);
    }
    _port = _server!.port;
    _bindAddress = bindAddress;
    _requests = _server!.listen(
      (HttpRequest request) => unawaited(_handle(request)),
      onError: (Object _) {},
    );
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (Timer _) {
      _broadcastComment();
    });
    return urls();
  }

  /// يوقف الخادم ويغلق كل الصفحات المتصلة، ويموت رمز
  /// الاقتران معه فلا يعمل الرابط القديم بعد الإيقاف.
  Future<void> stop() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    for (final HttpResponse client in _eventClients.toList()) {
      try {
        await client.close();
      } on Object {
        // صفحة أغلقت من جهازها؛ الإيقاف يكمل على أي حال.
      }
    }
    _eventClients.clear();
    _notifyViewers();
    await _requests?.cancel();
    _requests = null;
    await _server?.close(force: true);
    _server = null;
    _token = '';
    _port = 0;
    _bindAddress = null;
  }

  /// روابط فتح الواجهة الحية برمز الاقتران، واحداً لكل
  /// عنوان محلي للهاتف على شبكته.
  Future<List<String>> urls() async {
    if (!isRunning) {
      return const <String>[];
    }
    final InternetAddress? bound = _bindAddress;
    final List<String> addresses =
        bound != null && bound.address != InternetAddress.anyIPv4.address
            ? <String>[bound.address]
            : await localAddresses();
    return <String>[
      for (final String address in addresses)
        'http://$address:$_port/?k=$_token',
    ];
  }

  /// رابط بث صوت المقطع الحالي لجهاز DLNA بعينه: يختار
  /// عنوان الهاتف على شبكة الجهاز الفرعية نفسها إن عرف،
  /// وإلا أول عنوان محلي حقيقي. `null` بلا بث أو مقطع.
  Future<String?> mediaUrlFor(String deviceAddress) async {
    final AudioTrack? track = _track;
    if (!isRunning || track == null) {
      return null;
    }
    final List<String> addresses = await localAddresses();
    String chosen = addresses.first;
    final List<String> deviceParts = deviceAddress.split('.');
    if (deviceParts.length == 4) {
      for (final String address in addresses) {
        final List<String> parts = address.split('.');
        if (parts.length == 4 &&
            parts[0] == deviceParts[0] &&
            parts[1] == deviceParts[1] &&
            parts[2] == deviceParts[2]) {
          chosen = address;
          break;
        }
      }
    }
    return 'http://$chosen:$_port/media?k=$_token'
        '&track=${Uri.encodeQueryComponent(track.id)}';
  }

  /// نوع MIME المتوقع لصوت المقطع الحالي، لبيانات DLNA.
  String get currentMimeType => _mimeFor(_track?.uri ?? '');

  /// عناوين الهاتف على الشبكة المحلية، بلا حلقة محلية إلا
  /// إن لم يوجد غيرها.
  static Future<List<String>> localAddresses() async {
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final List<String> addresses = <String>[
        for (final NetworkInterface interface in interfaces)
          for (final InternetAddress address in interface.addresses)
            address.address,
      ];
      if (addresses.isNotEmpty) {
        return addresses;
      }
    } on Object {
      // بلا قائمة واجهات يبقى رابط الحلقة وحده.
    }
    return const <String>['127.0.0.1'];
  }

  /// يحدث حالة التشغيل والمقطع القابل للبث ويدفعها فوراً.
  void updateState(CastingLiveState state, {AudioTrack? track}) {
    _state = state;
    _track = track;
    _broadcastState();
  }

  /// يحدث الحالة المشتركة بين الشاشات ويدفعها فوراً.
  void updateShared(CastingSharedState shared) {
    _shared = shared;
    _broadcastState();
  }

  /// يحدث محتوى الأقسام ويرفع رقم نسخته فتجلبها الشاشات.
  void updateContent(Map<String, Object?> content) {
    _content = content;
    _contentVersion++;
    _broadcastState();
  }

  Map<String, Object?> _stateJson() {
    return <String, Object?>{
      ..._state.toJson(),
      'shared': _shared.toJson(),
      'contentVersion': _contentVersion,
      'serverNowMs': DateTime.now().millisecondsSinceEpoch,
    };
  }

  void _broadcastState() {
    if (!isRunning || _eventClients.isEmpty) {
      return;
    }
    final String payload =
        'event: state\ndata: ${jsonEncode(_stateJson())}\n\n';
    for (final HttpResponse client in _eventClients.toList()) {
      try {
        client.write(payload);
        unawaited(client.flush().catchError((Object _) => client));
      } on Object {
        _eventClients.remove(client);
        _notifyViewers();
      }
    }
  }

  String _generateToken() {
    return List<String>.generate(
      8,
      (int _) => _tokenAlphabet[_random.nextInt(_tokenAlphabet.length)],
    ).join();
  }

  bool _authorized(HttpRequest request) {
    return _token.isNotEmpty && request.uri.queryParameters['k'] == _token;
  }

  void _notifyViewers() {
    _onViewersChanged?.call(viewers);
  }

  void _broadcastComment() {
    for (final HttpResponse client in _eventClients.toList()) {
      try {
        client.write(': نبض\n\n');
        unawaited(client.flush().catchError((Object _) => client));
      } on Object {
        _eventClients.remove(client);
        _notifyViewers();
      }
    }
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final String path = request.uri.path;
      if (path == '/' || path == '/index.html') {
        await _servePage(request);
      } else if (path == '/state.json') {
        await _serveJson(request, _stateJson());
      } else if (path == '/content.json') {
        await _serveJson(request, _content);
      } else if (path == '/events') {
        await _serveEvents(request);
      } else if (path == '/control') {
        await _serveControl(request);
      } else if (path == '/media') {
        await _serveMedia(request);
      } else if (path.startsWith('/fonts/')) {
        await _serveFont(request);
      } else {
        await _reply(request, HttpStatus.notFound, 'لا صفحة هنا');
      }
    } on Object {
      try {
        await _reply(
          request,
          HttpStatus.internalServerError,
          'تعذر إتمام الطلب',
        );
      } on Object {
        // الاتصال انقطع من جهة الجهاز الآخر.
      }
    }
  }

  Future<void> _servePage(HttpRequest request) async {
    if (!_authorized(request)) {
      await _replyHtml(request, HttpStatus.ok, _tokenEntryPage);
      return;
    }
    await _replyHtml(request, HttpStatus.ok, castingTvPage);
  }

  Future<void> _serveJson(
    HttpRequest request,
    Map<String, Object?> data,
  ) async {
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    final HttpResponse response = request.response;
    response.headers
      ..contentType = ContentType.json
      ..set(HttpHeaders.cacheControlHeader, 'no-store');
    response.write(jsonEncode(data));
    await response.close();
  }

  Future<void> _serveEvents(HttpRequest request) async {
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    final HttpResponse response = request.response;
    response.bufferOutput = false;
    response.headers
      ..contentType = ContentType('text', 'event-stream', charset: 'utf-8')
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set(HttpHeaders.connectionHeader, 'keep-alive')
      ..set('X-Accel-Buffering', 'no');
    response.write('event: state\ndata: ${jsonEncode(_stateJson())}\n\n');
    await response.flush();
    _eventClients.add(response);
    _notifyViewers();
    try {
      await response.done;
    } on Object {
      // أغلقت الصفحة من جهازها.
    } finally {
      _eventClients.remove(response);
      _notifyViewers();
    }
  }

  Future<void> _serveControl(HttpRequest request) async {
    if (request.method != 'POST') {
      await _reply(request, HttpStatus.methodNotAllowed, 'التحكم بـPOST فقط');
      return;
    }
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    // جسم صغير محدد؛ أمر ضخم من الشبكة يرفض ولا يقرأ كله.
    final BytesBuilder builder = BytesBuilder();
    await for (final List<int> chunk in request) {
      builder.add(chunk);
      if (builder.length > 8192) {
        await _reply(request, HttpStatus.requestEntityTooLarge, 'أمر كبير');
        return;
      }
    }
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(builder.toBytes()));
    } on FormatException {
      decoded = null;
    }
    final CastingCommand? command = CastingCommand.fromJson(decoded);
    if (command == null) {
      await _reply(request, HttpStatus.badRequest, 'أمر تحكم غير معروف');
      return;
    }
    await _onControl(command);
    await _reply(request, HttpStatus.ok, 'تم');
  }

  /// بث صوت المقطع الحالي نطاقياً إلى الشاشة أو DLNA.
  /// معرف مقطع غير الحالي يرفض، فلا يبث إلا ما يعمل الآن
  /// وبطلب حامل رمز الاقتران وحده.
  Future<void> _serveMedia(HttpRequest request) async {
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    final AudioTrack? track = _track;
    if (track == null || request.uri.queryParameters['track'] != track.id) {
      await _reply(request, HttpStatus.notFound, 'لا مقطع يعمل الآن');
      return;
    }
    if (request.method != 'GET' && request.method != 'HEAD') {
      await _reply(request, HttpStatus.methodNotAllowed, 'GET فقط');
      return;
    }
    switch (track.kind) {
      case AudioSourceKind.remote:
        await _serveRemote(request, track);
      case AudioSourceKind.localFile:
        await _serveFile(request, track);
      case AudioSourceKind.mediaStore:
        await _serveMediaStore(request, track);
    }
  }

  Future<void> _serveRemote(HttpRequest request, AudioTrack track) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final HttpClientRequest upstream =
          await client.getUrl(Uri.parse(track.uri));
      upstream.followRedirects = true;
      upstream.maxRedirects = 8;
      track.headers.forEach(upstream.headers.set);
      final String? range = request.headers.value(HttpHeaders.rangeHeader);
      if (range != null) {
        upstream.headers.set(HttpHeaders.rangeHeader, range);
      }
      final HttpClientResponse source = await upstream.close();
      final HttpResponse response = request.response;
      response.headers
        ..set(HttpHeaders.acceptRangesHeader, 'bytes')
        ..set(HttpHeaders.cacheControlHeader, 'no-store')
        ..contentType = source.headers.contentType ??
            ContentType.parse(_mimeFor(track.uri));
      // مصادر كثيرة تتجاهل نطاق البايتات وتعيد الملف كاملاً
      // بـ200؛ متصفح تلفاز يطلب موضعاً فيفشل أو يبدأ من
      // الصفر. هنا يقص البث عندنا: نتخطى ما قبل النطاق
      // ونقف عند آخره ونرد 206 صادقة بنطاقها.
      final ({int start, int end})? wanted =
          range == null || source.statusCode != HttpStatus.ok
              ? null
              : _parseRange(range, source.contentLength);
      if (wanted != null && source.contentLength > 0) {
        response.statusCode = HttpStatus.partialContent;
        response.headers
          ..set(
            HttpHeaders.contentRangeHeader,
            'bytes ${wanted.start}-${wanted.end}/${source.contentLength}',
          )
          ..contentLength = wanted.end - wanted.start + 1;
      } else {
        response.statusCode = source.statusCode;
        final String? contentRange =
            source.headers.value(HttpHeaders.contentRangeHeader);
        if (contentRange != null) {
          response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
        }
        if (source.contentLength >= 0) {
          response.headers.contentLength = source.contentLength;
        }
      }
      if (request.method == 'HEAD') {
        // لا نسحب الملف كله لطلب رأس؛ نلغي البث فوراً.
        final StreamSubscription<List<int>> sub =
            source.listen((List<int> _) {});
        await sub.cancel();
        await response.close();
        return;
      }
      if (wanted != null && source.contentLength > 0) {
        await response.addStream(
          _sliceBytes(source, wanted.start, wanted.end),
        );
      } else {
        await response.addStream(source);
      }
      await response.close();
    } on Object {
      try {
        await _reply(
          request,
          HttpStatus.badGateway,
          'تعذر جلب صوت المقطع من مصدره الآن',
        );
      } on Object {
        // الشاشة أغلقت البث.
      }
    } finally {
      client.close(force: true);
    }
  }

  /// قص بث وارد إلى بايتات [start]..[end] شاملة الطرفين،
  /// بتخطي ما قبل البداية وقطع ما بعد النهاية، فيصل
  /// متصفح الشاشة نطاقه الذي طلبه ولو تجاهله المصدر.
  Stream<List<int>> _sliceBytes(
    Stream<List<int>> source,
    int start,
    int end,
  ) async* {
    int seen = 0;
    await for (final List<int> chunk in source) {
      final int chunkStart = seen;
      final int chunkEnd = seen + chunk.length - 1;
      seen += chunk.length;
      if (chunkEnd < start) {
        continue;
      }
      if (chunkStart > end) {
        break;
      }
      final int from = start > chunkStart ? start - chunkStart : 0;
      final int to = end < chunkEnd ? end - chunkStart + 1 : chunk.length;
      yield chunk.sublist(from, to);
      if (chunkEnd >= end) {
        break;
      }
    }
  }

  Future<void> _serveFile(HttpRequest request, AudioTrack track) async {
    final File file = File(track.uri);
    final int length;
    try {
      length = file.lengthSync();
    } on FileSystemException {
      await _reply(request, HttpStatus.notFound, 'ملف المقطع غير موجود');
      return;
    }
    final ({int start, int end})? range = _parseRange(
      request.headers.value(HttpHeaders.rangeHeader),
      length,
    );
    final HttpResponse response = request.response;
    _setRangeHeaders(response, range, length, _mimeFor(track.uri));
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }
    final int start = range?.start ?? 0;
    final int end = range?.end ?? length - 1;
    if (length > 0) {
      await response.addStream(file.openRead(start, end + 1));
    }
    await response.close();
  }

  Future<void> _serveMediaStore(
    HttpRequest request,
    AudioTrack track,
  ) async {
    final CastingMediaStoreInfo? infoReader = _mediaStoreInfo;
    final CastingMediaStoreChunk? chunkReader = _mediaStoreChunk;
    final ({int sizeBytes, String mimeType})? info =
        infoReader == null ? null : await infoReader(track.uri);
    if (info == null || chunkReader == null) {
      await _reply(
        request,
        HttpStatus.notImplemented,
        'تعذر قراءة الملف المنزل لبثه الآن',
      );
      return;
    }
    final int length = info.sizeBytes;
    final ({int start, int end})? range = _parseRange(
      request.headers.value(HttpHeaders.rangeHeader),
      length,
    );
    final HttpResponse response = request.response;
    _setRangeHeaders(response, range, length, info.mimeType);
    if (request.method == 'HEAD') {
      await response.close();
      return;
    }
    int offset = range?.start ?? 0;
    final int end = range?.end ?? length - 1;
    const int chunkSize = 256 * 1024;
    while (offset <= end) {
      final int wanted = min(chunkSize, end - offset + 1);
      final Uint8List? chunk = await chunkReader(
        track.uri,
        offset: offset,
        length: wanted,
      );
      if (chunk == null || chunk.isEmpty) {
        break;
      }
      response.add(chunk);
      await response.flush();
      offset += chunk.length;
    }
    await response.close();
  }

  void _setRangeHeaders(
    HttpResponse response,
    ({int start, int end})? range,
    int length,
    String mimeType,
  ) {
    response.headers
      ..set(HttpHeaders.acceptRangesHeader, 'bytes')
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..contentType = ContentType.parse(mimeType);
    if (range == null) {
      response.statusCode = HttpStatus.ok;
      response.headers.contentLength = length;
    } else {
      response.statusCode = HttpStatus.partialContent;
      response.headers
        ..set(
          HttpHeaders.contentRangeHeader,
          'bytes ${range.start}-${range.end}/$length',
        )
        ..contentLength = range.end - range.start + 1;
    }
  }

  /// نطاق بايتات واحد بصيغة HTTP، أو `null` لطلب الكل.
  static ({int start, int end})? parseRange(String? header, int length) {
    return _parseRange(header, length);
  }

  static ({int start, int end})? _parseRange(String? header, int length) {
    if (header == null || length <= 0) {
      return null;
    }
    final RegExpMatch? match =
        RegExp(r'^bytes=(\d*)-(\d*)$').firstMatch(header.trim());
    if (match == null) {
      return null;
    }
    final String startText = match.group(1) ?? '';
    final String endText = match.group(2) ?? '';
    if (startText.isEmpty && endText.isEmpty) {
      return null;
    }
    if (startText.isEmpty) {
      final int suffix = int.parse(endText);
      if (suffix <= 0) {
        return null;
      }
      return (start: max(0, length - suffix), end: length - 1);
    }
    final int start = int.parse(startText);
    if (start >= length) {
      return (start: length - 1, end: length - 1);
    }
    final int end =
        endText.isEmpty ? length - 1 : min(int.parse(endText), length - 1);
    return (start: start, end: max(start, end));
  }

  static String _mimeFor(String uri) {
    final String lower = uri.toLowerCase();
    if (lower.contains('.m4a') || lower.contains('.mp4')) {
      return 'audio/mp4';
    }
    if (lower.contains('.ogg') || lower.contains('.opus')) {
      return 'audio/ogg';
    }
    if (lower.contains('.wav')) {
      return 'audio/wav';
    }
    if (lower.contains('.aac')) {
      return 'audio/aac';
    }
    if (lower.contains('.flac')) {
      return 'audio/flac';
    }
    return 'audio/mpeg';
  }

  /// خطوط الهوية نفسها من حزمة التطبيق: رقعة الاسم
  /// وأميري الآيات وبليكس الواجهة، تصل الشاشة من الهاتف
  /// على شبكته المحلية برمز الاقتران، فلا خط غريب ولا
  /// جلب من الإنترنت. القائمة مغلقة بأسماء ثابتة.
  static const Map<String, String> _fontAssets = <String, String>{
    'ruqaa.ttf': 'assets/fonts/ArefRuqaa-Bold.ttf',
    'amiri.ttf': 'assets/fonts/Amiri-Regular.ttf',
    'amiri-bold.ttf': 'assets/fonts/Amiri-Bold.ttf',
    'plex.ttf': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'plex-bold.ttf': 'assets/fonts/IBMPlexSansArabic-Bold.ttf',
  };

  Future<void> _serveFont(HttpRequest request) async {
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    final String? asset = _fontAssets[request.uri.pathSegments.last];
    if (asset == null) {
      await _reply(request, HttpStatus.notFound, 'لا خط هنا');
      return;
    }
    final ByteData data = await rootBundle.load(asset);
    final HttpResponse response = request.response;
    response.headers
      ..contentType = ContentType('font', 'ttf')
      ..set(HttpHeaders.cacheControlHeader, 'private, max-age=86400')
      ..contentLength = data.lengthInBytes;
    response
        .add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    await response.close();
  }

  Future<void> _reply(HttpRequest request, int status, String text) async {
    final HttpResponse response = request.response;
    response.statusCode = status;
    response.headers
      ..contentType = ContentType.text
      ..set(HttpHeaders.cacheControlHeader, 'no-store');
    response.write(text);
    await response.close();
  }

  Future<void> _replyHtml(
    HttpRequest request,
    int status,
    String html,
  ) async {
    final HttpResponse response = request.response;
    response.statusCode = status;
    response.headers
      ..contentType = ContentType.html
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set(
        'Content-Security-Policy',
        "default-src 'none'; style-src 'unsafe-inline'; "
            "script-src 'unsafe-inline'; connect-src 'self'; "
            "font-src 'self'; "
            // data: لصوت صامت قصير يفتح به متصفح الشاشة
            // باب الصوت بضغطة المستخدم قبل وصول المقطع.
            "media-src 'self' data:; img-src 'self' data:; "
            'frame-src https://www.youtube-nocookie.com '
            'https://www.youtube.com',
      );
    response.write(html);
    await response.close();
  }
}

/// صفحة إدخال رمز الاقتران: تفتح بلا رمز فلا تعرض شيئاً
/// من الحالة، وتعيد التوجيه بالرمز الذي كتبه المستخدم.
const String _tokenEntryPage = '''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>هامش المصحف — رمز الاقتران</title>
<style>
*{box-sizing:border-box}
body{margin:0;min-height:100vh;display:flex;align-items:center;
justify-content:center;background:#081711;color:#F5ECD7;
font-family:system-ui,"Segoe UI",sans-serif;text-align:center;
padding:24px}
.card{max-width:520px;width:100%;background:#0E2419;
border:2px solid #B59E6B;border-radius:24px;padding:36px 28px}
.star{width:64px;height:64px;color:#B59E6B}
h1{font-size:clamp(30px,6vw,44px);margin:10px 0 6px;color:#DCC9A6}
p{font-size:19px;line-height:1.9;color:#D3C7AF;margin:0 0 20px}
input{width:100%;font-size:32px;letter-spacing:6px;font-weight:700;
direction:ltr;unicode-bidi:isolate;
text-align:center;padding:18px;border-radius:16px;
border:2px solid #B59E6B;background:#122B1E;color:#F5ECD7;
text-transform:uppercase}
input:focus-visible,button:focus-visible{outline:4px solid #DCC9A6;
outline-offset:2px}
button{width:100%;margin-top:16px;font-size:22px;font-weight:800;
min-height:64px;padding:16px;border:2px solid #1E5C3D;
border-radius:16px;background:#1E5C3D;color:#F5ECD7;cursor:pointer}
.step{font-size:16px;color:#A7CAB7;margin-top:18px}
</style>
</head>
<body>
<div class="card">
<svg class="star" viewBox="0 0 100 100" aria-hidden="true"><g fill="none"
stroke="currentColor" stroke-width="4"><rect x="22" y="22" width="56"
height="56"/><rect x="22" y="22" width="56" height="56"
transform="rotate(45 50 50)"/><circle cx="50" cy="50" r="10"/></g></svg>
<h1>هامش المصحف</h1>
<p>اكتب رمز الاقتران الظاهر في قسم الأجهزة والمزامنة على هاتفك،
فتفتح الواجهة الحية كاملة هنا على هذه الشاشة.</p>
<input id="code" autocomplete="off" autocapitalize="characters"
dir="ltr" placeholder="رمز الاقتران" aria-label="رمز الاقتران">
<button id="open" type="button">افتح الواجهة الحية</button>
<p class="step">الخطوة التالية: بعد الفتح اضغط «الصوت على هذه
الشاشة» مرة واحدة ليصلك صوت التلاوة هنا.</p>
</div>
<script>
function go(){
  var code=document.getElementById('code').value.trim().toUpperCase();
  if(code){location.search='?k='+encodeURIComponent(code);}
}
document.getElementById('open').addEventListener('click',go);
document.getElementById('code').addEventListener('keydown',function(e){
  if(e.key==='Enter'){go();}
});
</script>
</body>
</html>
''';
