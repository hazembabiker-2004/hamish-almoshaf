/// خادم الواجهة الحية على الشبكة المحلية في «هامش المصحف».
///
/// عند تشغيله من قسم الأجهزة يفتح خادم HTTP صغيراً على واي فاي
/// البيت وحده: صفحة عربية كبيرة لشاشة التلفاز أو هاتف آخر
/// تعرض التلاوة العاملة الآن وتتحدث لحظياً ببث أحداث الخادم
/// (SSE)، وفيها أزرار تحكم ترجع إلى المشغل الواحد نفسه.
/// الرابط يحمل رمز اقتران عشوائياً يولد مع كل تشغيل، وبلا
/// الرمز لا تعرض الحالة ولا ينفذ أي أمر، فلا يتحكم بالتلاوة
/// كل من على الشبكة. لا شيء يخرج إلى الإنترنت: الخادم على
/// عنوان الهاتف المحلي، ويقف بإيقافه أو بإغلاق التطبيق.
///
/// بصدق: هذه صفحة متصفح حية، ليست Chromecast ولا AirPlay
/// ولا مرآة لشاشة الهاتف، ولا ترسل صوت التلاوة إلى التلفاز؛
/// الصوت يبقى حيث يشغله أندرويد (الهاتف أو سماعته)، والصفحة
/// تعرض الحالة وتتحكم بها فقط.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:hamish_almushaf/core/casting/casting_models.dart';

/// ينفذ أمر تحكم وصل من صفحة الواجهة الحية على المشغل.
typedef CastingControlHandler = Future<void> Function(CastingAction action);

/// خادم الواجهة الحية المحلي؛ نسخة واحدة يديرها متحكم
/// الأجهزة، وتشغيله وإيقافه بيد المستخدم وحده.
class CastingServer {
  CastingServer({
    required CastingControlHandler onControl,
    void Function(int viewers)? onViewersChanged,
    Random? random,
  })  : _onControl = onControl,
        _onViewersChanged = onViewersChanged,
        _random = random ?? Random.secure();

  /// المنفذ المفضل؛ إن كان مشغولاً يأخذ النظام منفذاً حراً
  /// ويظهر في الرابط كما هو، فلا فشل صامت ولا رابط كاذب.
  static const int preferredPort = 8765;

  static const String _tokenAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  final CastingControlHandler _onControl;
  final void Function(int viewers)? _onViewersChanged;
  final Random _random;

  HttpServer? _server;
  StreamSubscription<HttpRequest>? _requests;
  Timer? _heartbeat;
  final Set<HttpResponse> _eventClients = <HttpResponse>{};
  CastingLiveState _state = CastingLiveState.idle(DateTime.now());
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

  /// يشغل الخادم على كل عناوين الهاتف المحلية، أو على
  /// [address] وحده إن أعطي (للاختبارات على الحلقة المحلية).
  ///
  /// يعيد روابط الفتح الجاهزة برمز الاقتران لكل عنوان محلي
  /// حقيقي؛ إن لم يكن الهاتف على شبكة محلية أعيد رابط
  /// الحلقة المحلية وحده ليقال ذلك بصدق في الواجهة.
  Future<List<String>> start({InternetAddress? address, int? port}) async {
    if (isRunning) {
      return urls();
    }
    _token = _generateToken();
    final InternetAddress bindAddress = address ?? InternetAddress.anyIPv4;
    try {
      _server = await HttpServer.bind(bindAddress, port ?? preferredPort);
    } on SocketException {
      // المنفذ المفضل مشغول على هذا الهاتف؛ منفذ حر من
      // النظام خير من فشل، والرابط يعرض المنفذ الفعلي.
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

  /// يوقف الخادم ويغلق كل صفحات الواجهة المتصلة، ويموت
  /// رمز الاقتران معه فلا يعمل الرابط القديم بعد الإيقاف.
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
      // بلا قائمة واجهات يبقى رابط الحلقة وحده، وتقول
      // الواجهة إن الهاتف ليس على شبكة محلية الآن.
    }
    return const <String>['127.0.0.1'];
  }

  /// يحدث الحالة المعروضة ويدفعها فوراً لكل صفحة مفتوحة.
  void updateState(CastingLiveState state) {
    _state = state;
    if (!isRunning || _eventClients.isEmpty) {
      return;
    }
    final String payload = 'event: state\ndata: ${jsonEncode(state.toJson())}'
        '\n\n';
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
        await _serveState(request);
      } else if (path == '/events') {
        await _serveEvents(request);
      } else if (path == '/control') {
        await _serveControl(request);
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
        // الاتصال انقطع من جهة الجهاز الآخر؛ لا شيء يفعل.
      }
    }
  }

  Future<void> _servePage(HttpRequest request) async {
    if (!_authorized(request)) {
      // بلا رمز لا حالة ولا تحكم؛ صفحة إدخال الرمز وحدها،
      // حتى يفتح التلفاز العنوان القصير ثم يكتب الرمز.
      await _replyHtml(request, HttpStatus.ok, _tokenEntryPage);
      return;
    }
    await _replyHtml(request, HttpStatus.ok, _livePage);
  }

  Future<void> _serveState(HttpRequest request) async {
    if (!_authorized(request)) {
      await _reply(request, HttpStatus.forbidden, 'رمز الاقتران غير صحيح');
      return;
    }
    final HttpResponse response = request.response;
    response.headers
      ..contentType = ContentType.json
      ..set(HttpHeaders.cacheControlHeader, 'no-store')
      ..set('Access-Control-Allow-Origin', '*');
    response.write(jsonEncode(_state.toJson()));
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
    response.write('event: state\ndata: ${jsonEncode(_state.toJson())}\n\n');
    await response.flush();
    _eventClients.add(response);
    _notifyViewers();
    try {
      await response.done;
    } on Object {
      // أغلقت الصفحة من جهازها؛ التنظيف تحت على أي حال.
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
    final String body = await utf8.decoder.bind(request).join();
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      decoded = null;
    }
    final CastingAction? action = decoded is Map<String, Object?>
        ? CastingAction.fromWireName(decoded['action'])
        : null;
    if (action == null) {
      await _reply(request, HttpStatus.badRequest, 'أمر تحكم غير معروف');
      return;
    }
    await _onControl(action);
    await _reply(request, HttpStatus.ok, 'تم');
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
            "script-src 'unsafe-inline'; connect-src 'self'",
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
body{margin:0;min-height:100vh;display:flex;align-items:center;
justify-content:center;background:#081711;color:#F5ECD7;
font-family:system-ui,sans-serif;text-align:center;padding:24px}
.card{max-width:480px;width:100%}
h1{font-size:34px;margin:0 0 10px}
p{font-size:19px;line-height:1.8;color:#D3C7AF}
input{width:100%;box-sizing:border-box;font-size:28px;letter-spacing:4px;
text-align:center;padding:16px;border-radius:14px;border:2px solid #B59E6B;
background:#0E2419;color:#F5ECD7;text-transform:uppercase}
button{width:100%;margin-top:14px;font-size:22px;font-weight:700;
padding:16px;border:0;border-radius:14px;background:#1E5C3D;color:#F5ECD7;
cursor:pointer}
</style>
</head>
<body>
<div class="card">
<h1>هامش المصحف</h1>
<p>اكتب رمز الاقتران الظاهر في قسم الأجهزة والمزامنة على الهاتف،
لترى التلاوة الحية هنا على هذا الجهاز.</p>
<input id="code" autocomplete="off" autocapitalize="characters"
placeholder="رمز الاقتران" aria-label="رمز الاقتران">
<button id="open" type="button">افتح الواجهة الحية</button>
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

/// صفحة الواجهة الحية لشاشة التلفاز أو هاتف آخر: حالة
/// التلاوة كبيرة واضحة من بعيد، تتحدث ببث الأحداث لحظة
/// بلحظة، وأزرارها تتحكم بالمشغل على الهاتف. كل نص وارد
/// يوضع بـtextContent وحده فلا حقن من عنوان مقطع أبداً.
const String _livePage = '''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>هامش المصحف — الواجهة الحية</title>
<style>
*{box-sizing:border-box}
body{margin:0;min-height:100vh;background:#081711;color:#F5ECD7;
font-family:system-ui,sans-serif;display:flex;flex-direction:column;
align-items:center;justify-content:center;text-align:center;
padding:4vh 5vw;gap:2.2vh}
.brand{font-size:clamp(18px,2.4vw,28px);color:#DCC9A6;letter-spacing:1px}
#surah{font-size:clamp(42px,8vw,110px);font-weight:800;line-height:1.25}
#title{font-size:clamp(24px,4vw,52px);color:#F5ECD7}
#reciter{font-size:clamp(20px,3.2vw,40px);color:#A7CAB7}
#status{font-size:clamp(17px,2.4vw,30px);color:#D3C7AF}
.bar{width:min(920px,92vw);height:14px;border-radius:999px;
background:#1A3A28;overflow:hidden}
#fill{height:100%;width:0;background:#B59E6B;border-radius:999px;
transition:width .5s linear}
.times{width:min(920px,92vw);display:flex;justify-content:space-between;
font-size:clamp(16px,2.2vw,28px);color:#D3C7AF;direction:ltr}
.controls{display:flex;gap:14px;flex-wrap:wrap;justify-content:center}
button{font-size:clamp(18px,2.6vw,30px);font-weight:700;cursor:pointer;
padding:16px 26px;border-radius:16px;border:2px solid #B59E6B;
background:#0E2419;color:#F5ECD7;min-height:64px;min-width:64px}
button:focus-visible{outline:4px solid #DCC9A6;outline-offset:2px}
#play{background:#1E5C3D;border-color:#1E5C3D;padding:16px 44px}
.note{font-size:clamp(14px,1.8vw,20px);color:#D3C7AF;line-height:1.8;
max-width:920px}
</style>
</head>
<body>
<div class="brand">هامش المصحف — الواجهة الحية على شبكتك</div>
<div id="surah">لا تلاوة تعمل الآن</div>
<div id="title"></div>
<div id="reciter"></div>
<div id="status">جارٍ الاتصال بالهاتف…</div>
<div class="bar" role="progressbar" aria-label="تقدم التلاوة">
<div id="fill"></div>
</div>
<div class="times"><span id="pos">0:00</span><span id="dur">0:00</span></div>
<div class="controls">
<button type="button" data-action="previous">السابق</button>
<button type="button" data-action="seekBack">رجوع ١٠ ثوانٍ</button>
<button type="button" id="play" data-action="togglePlayPause">تشغيل / إيقاف</button>
<button type="button" data-action="seekForward">تقدم ١٠ ثوانٍ</button>
<button type="button" data-action="next">التالي</button>
</div>
<div class="note">هذه الصفحة تعرض التلاوة العاملة على الهاتف وتتحكم بها
من هنا، على شبكة الواي فاي نفسها فقط. صوت التلاوة يبقى على الهاتف
أو سماعته كما اخترته في أندرويد.</div>
<script>
var token=new URLSearchParams(location.search).get('k')||'';
var state=null;
function fmt(ms){
  if(!ms||ms<0){ms=0;}
  var s=Math.floor(ms/1000);
  var m=Math.floor(s/60);
  var r=s%60;
  return m+':'+(r<10?'0':'')+r;
}
function render(){
  if(!state){return;}
  document.getElementById('surah').textContent=state.surahAyah||'';
  document.getElementById('title').textContent=state.title||'';
  document.getElementById('reciter').textContent=
    state.reciter?('بصوت '+state.reciter):'';
  document.getElementById('status').textContent=state.statusLabel||'';
  document.getElementById('play').textContent=
    state.playing?'إيقاف مؤقت':'تشغيل';
  tick();
}
function tick(){
  if(!state){return;}
  var pos=state.positionMs||0;
  if(state.playing&&state.updatedAtMs){
    pos=pos+(Date.now()-state.updatedAtMs)*(state.speed||1);
  }
  var dur=state.durationMs||0;
  if(dur>0&&pos>dur){pos=dur;}
  document.getElementById('pos').textContent=fmt(pos);
  document.getElementById('dur').textContent=fmt(dur);
  document.getElementById('fill').style.width=
    (dur>0?(100*pos/dur):0)+'%';
}
setInterval(tick,500);
function apply(data){
  try{state=JSON.parse(data);render();}catch(e){}
}
function poll(){
  fetch('/state.json?k='+encodeURIComponent(token))
    .then(function(r){return r.text();})
    .then(apply)
    .catch(function(){});
}
if(window.EventSource){
  var source=new EventSource('/events?k='+encodeURIComponent(token));
  source.addEventListener('state',function(e){apply(e.data);});
  source.onerror=function(){poll();};
}else{
  poll();
  setInterval(poll,2000);
}
var buttons=document.querySelectorAll('button[data-action]');
for(var i=0;i<buttons.length;i++){
  buttons[i].addEventListener('click',function(){
    var action=this.getAttribute('data-action');
    fetch('/control?k='+encodeURIComponent(token),{
      method:'POST',
      headers:{'Content-Type':'application/json'},
      body:JSON.stringify({action:action})
    }).then(function(){setTimeout(poll,300);}).catch(function(){});
  });
}
</script>
</body>
</html>
''';
