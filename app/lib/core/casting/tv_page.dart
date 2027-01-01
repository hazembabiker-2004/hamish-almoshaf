/// صفحة الواجهة الحية الكاملة لشاشة التلفاز أو هاتف آخر
/// في «هامش المصحف»: صفحات التطبيق التسع بهويته نفسها
/// (أخضر مسجدي وذهبي مطفي، اسم بالرقعة، آيات بالأميري،
/// واجهة ببليكس، دوائر وأبواب سفلية كما التطبيق):
/// اليوم والمصحف والقراء والأذكار وحصن المسلم كاملاً
/// والمواقيت والقبلة والمحاضرات وأسماء الله والأدعية
/// والورد والختمة والإعدادات عرضاً. لكل صفحة معلومة
/// بطل واحدة وخطوة تالية واضحة، بلا نصوص شبحية متراكبة
/// ولا بطاقات فارغة ولا ازدحام.
///
/// المشغل شريط صغير أنيق فوق الأبواب: تشغيل/إيقاف
/// وتالي/سابق واسم السورة والقارئ وخط تقدم رفيع،
/// ومساحته المحفوظة صغيرة فلا يقص المحتوى. الباقي
/// (الموضع والسرعات مرتبة في مكان واحد والتكرار ومؤقت
/// النوم وصوت الشاشة وحجمه) في لوحة تظهر من الأسفل
/// بضغطة «المزيد». الأرقام والأوقات معزولة الاتجاه
/// LTR فلا تنعكس، والمنزلقات بهوية التطبيق لا زرقاء
/// غريبة، ولا عنوان شبكة يظهر للمستخدم أبداً: رمز
/// اقتران واسم بسيط وحدهما.
///
/// تتزامن لحظياً مع الهاتف ببث أحداث الخادم مع تصحيح
/// فرق ساعة الشاشة عن ساعة الهاتف، والتنقل والتحكم
/// من الشاشة أو الهاتف يظهر عند الجميع. خطوط الهوية
/// نفسها تصل من خادم الهاتف المحلي برمز الاقتران، فلا
/// خط غريب ولا جلب من الإنترنت. صوت المقطع يصل بعد
/// ضغطة «الصوت على هذه الشاشة» لأن المتصفحات تمنع
/// الصوت التلقائي، وتلك الضغطة تفتح باب الصوت بصوت
/// صامت قصير فيعمل المقطع التالي وحده. فيديو المحاضرات
/// بمشغل يوتيوب الرسمي المضمن عند ضغط المستخدم وحده.
///
/// بصدق: ليست Chromecast ولا AirPlay ولا مرآة شاشة؛
/// صفحة حية على شبكة الواي فاي نفسها. كل نص وارد من
/// الهاتف يوضع بـtextContent وحده فلا حقن أبداً،
/// والأيقونات رسم ثابت من الصفحة نفسها.
library;

/// صفحة الواجهة الحية الكاملة بكل صفحات التطبيق.
const String castingTvPage = '''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>هامش المصحف — الواجهة الحية</title>
<style>
*{box-sizing:border-box}
:root{--bg:#081711;--paper:#0E2419;--card:#122B1E;--high:#1A3A28;
--ink:#F5ECD7;--muted:#D3C7AF;--gold:#DCC9A6;--goldb:#B59E6B;
--mosque:#A7CAB7;--btn:#1E5C3D;--line:#31543F;
--navH:104px;--playerH:78px}
html{scroll-behavior:smooth}
body{margin:0;min-height:100vh;background:var(--bg);color:var(--ink);
font-family:HamishPlex,system-ui,"Segoe UI",sans-serif;
padding:0 0 calc(var(--navH) + var(--playerH) + 30px)}
header{position:sticky;top:0;z-index:20;background:rgba(8,23,17,.97);
border-bottom:2px solid var(--goldb);padding:10px 4vw}
.brandRow{display:flex;align-items:center;gap:14px;flex-wrap:wrap}
.star{width:46px;height:46px;flex:0 0 auto;color:var(--goldb)}
.brand{font-family:HamishRuqaa,serif;font-size:clamp(28px,3.6vw,44px);
font-weight:700;color:var(--gold);line-height:1.5}
.sub{font-size:clamp(13px,1.5vw,17px);color:var(--mosque)}
.spacer{flex:1}
button{font:inherit;font-weight:700;cursor:pointer;border-radius:14px;
border:2px solid var(--goldb);background:var(--paper);color:var(--ink);
padding:10px 18px;min-height:52px;font-size:clamp(15px,1.8vw,21px)}
button:focus-visible,input:focus-visible,select:focus-visible{
outline:4px solid var(--gold);outline-offset:2px}
button.active{background:var(--btn);border-color:var(--gold)}
button.primary{background:var(--btn);border-color:var(--btn)}
button:disabled{opacity:.4;cursor:default}
main{padding:20px 4vw 8px;max-width:1500px;margin:0 auto}
h1{font-family:HamishRuqaa,serif;font-size:clamp(34px,4.6vw,58px);
margin:0;line-height:1.6;color:var(--gold);font-weight:700}
h2{font-size:clamp(22px,2.8vw,34px);margin:24px 0 10px;color:var(--gold)}
p,.body{font-size:clamp(16px,2vw,23px);line-height:1.9;color:#EDE3CB}
.muted{color:#B9C9BC}
.num{direction:ltr;unicode-bidi:isolate;display:inline-block}
.hero{border:2px solid var(--goldb);border-radius:22px;
background:linear-gradient(160deg,#173D27,var(--paper));
text-align:center;padding:26px 20px;margin:0 0 18px}
.hero .kicker{color:var(--mosque);font-size:clamp(14px,1.7vw,19px);
font-weight:700;letter-spacing:.02em}
.hero .big{font-family:HamishRuqaa,serif;
font-size:clamp(38px,5.6vw,70px);color:var(--gold);line-height:1.6}
.hero .clock{font-size:clamp(44px,7vw,88px);font-weight:800;
color:var(--gold);line-height:1.3}
.hero p{margin:6px 0}
.nextStep{display:flex;align-items:center;gap:10px;margin:18px 0 10px;
color:var(--mosque);font-weight:800;font-size:clamp(16px,2vw,22px)}
.nextStep:before{content:"";width:34px;height:3px;border-radius:99px;
background:var(--goldb);flex:0 0 auto}
.card{background:var(--card);border:1px solid var(--line);
border-radius:18px;padding:18px 20px;margin:12px 0}
.card h2{margin-top:0}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));
gap:10px}
.grid button{text-align:right;line-height:1.6;min-height:58px}
.circles{display:grid;grid-template-columns:repeat(auto-fill,minmax(164px,1fr));
gap:14px}
.circleBtn{display:flex;flex-direction:column;align-items:center;gap:8px;
padding:16px 10px;border-radius:22px;text-align:center;line-height:1.6;
background:var(--card)}
.medal{width:88px;height:88px;border-radius:50%;flex:0 0 auto;
border:2px solid var(--goldb);display:flex;align-items:center;
justify-content:center;text-align:center;padding:8px;
background:radial-gradient(circle at 50% 38%,#224631,var(--paper));
font-family:HamishRuqaa,serif;font-size:32px;color:var(--gold);line-height:1.4}
.medal.small{font-size:21px}
.circleBtn.active .medal{border-color:var(--gold);
box-shadow:0 0 0 6px rgba(220,201,166,.18)}
.ayah{font-family:HamishAmiri,Georgia,serif;
font-size:clamp(25px,3.4vw,42px);line-height:2.1}
.ayah .no{color:var(--goldb);font-size:.62em}
button.ayahBtn{display:block;width:100%;text-align:right;border:0;
background:transparent;padding:8px 14px;border-radius:14px;min-height:0}
button.ayahBtn.playing{background:var(--high)}
button.ayahBtn.selected{outline:2px solid var(--goldb)}
.dhikr{font-family:HamishAmiri,serif;
font-size:clamp(28px,4vw,50px);line-height:2;text-align:center}
.count{font-size:clamp(48px,7vw,96px);font-weight:800;text-align:center;
color:var(--gold);line-height:1.3}
input[type=search],select{font:inherit;font-size:clamp(16px,2vw,23px);
padding:14px;border-radius:14px;border:2px solid var(--goldb);
background:var(--paper);color:var(--ink);width:100%;margin:8px 0 16px}
.row{display:flex;gap:10px;flex-wrap:wrap;align-items:center}
.chips{display:flex;gap:8px;flex-wrap:nowrap;overflow-x:auto;
padding:4px 2px 12px;scrollbar-width:thin}
.chips button{flex:0 0 auto;border-radius:999px;min-height:52px}
.prayer{display:flex;justify-content:space-between;align-items:center;
gap:16px;font-size:clamp(21px,2.8vw,34px);padding:14px 20px;
border-radius:16px;background:var(--paper);border:1px solid var(--line);
margin:8px 0}
.prayer.next{border-color:var(--gold);background:#173D27}
.prayer .clock{font-weight:800;color:var(--gold)}
.progress{height:16px;border-radius:999px;background:var(--high);
overflow:hidden;margin:12px 0}
.progress>div{height:100%;background:var(--goldb);border-radius:999px}
.dots{display:flex;gap:8px;flex-wrap:wrap;margin:12px 0}
.dot{width:28px;height:28px;border-radius:50%;border:2px solid var(--goldb)}
.dot.on{background:var(--btn)}
.compassWrap{display:flex;gap:28px;flex-wrap:wrap;align-items:center}
.compass{position:relative;width:min(300px,78vw);aspect-ratio:1;
border-radius:50%;border:3px solid var(--goldb);flex:0 0 auto;
background:radial-gradient(circle,#173D27,var(--paper))}
.compass .north{position:absolute;top:10px;right:50%;
transform:translateX(50%);color:var(--gold);font-weight:800;
font-size:clamp(16px,2vw,22px)}
.needle{position:absolute;inset:0;transition:transform .6s ease}
.needle .shaft{position:absolute;bottom:50%;right:50%;width:6px;height:42%;
transform:translateX(50%);background:var(--gold);border-radius:999px}
.needle .kaaba{position:absolute;top:7%;right:50%;width:32px;height:32px;
transform:translateX(50%);background:#0B2016;border:3px solid var(--gold);
border-radius:6px}
.listRow{display:flex;align-items:center;gap:14px;flex-wrap:wrap;
background:var(--paper);border:1px solid var(--line);border-radius:16px;
padding:14px 18px;margin:8px 0}
.listRow .grow{flex:1;min-width:200px}
.listRow .title{font-size:clamp(17px,2.1vw,24px);font-weight:700}
.note{font-size:clamp(13px,1.6vw,18px);color:#B9C9BC;line-height:1.9}
a{color:var(--gold)}
iframe{width:100%;aspect-ratio:16/9;border:0;border-radius:18px;
background:#000;margin-top:12px}
input[type=range]{-webkit-appearance:none;appearance:none;direction:ltr;
width:100%;height:34px;background:transparent;cursor:pointer;
accent-color:#B59E6B;margin:0}
input[type=range]::-webkit-slider-runnable-track{height:10px;
border-radius:999px;background:var(--track,#1A3A28);
border:1px solid var(--line)}
input[type=range]::-webkit-slider-thumb{-webkit-appearance:none;
width:30px;height:30px;margin-top:-11px;border-radius:50%;
background:var(--gold);border:3px solid var(--btn);
box-shadow:0 2px 8px rgba(0,0,0,.45)}
input[type=range]::-moz-range-track{height:10px;border-radius:999px;
background:#1A3A28;border:1px solid var(--line)}
input[type=range]::-moz-range-progress{height:10px;border-radius:999px;
background:var(--goldb)}
input[type=range]::-moz-range-thumb{width:24px;height:24px;
border-radius:50%;background:var(--gold);border:3px solid var(--btn)}
#player{position:fixed;bottom:var(--navH);right:0;left:0;z-index:30;
height:var(--playerH);background:rgba(11,32,22,.98);
border-top:2px solid var(--goldb)}
#progressLine{position:absolute;top:-2px;right:0;left:0;height:4px;
background:var(--high);direction:ltr}
#progressFill{height:100%;width:0;background:var(--gold)}
.playerRow{display:flex;align-items:center;gap:10px;height:100%;
padding:8px 4vw}
.roundBtn{flex:0 0 auto;width:52px;height:52px;min-height:52px;
border-radius:50%;padding:0;display:flex;align-items:center;
justify-content:center}
.roundBtn svg{width:26px;height:26px}
#playBtn{width:60px;height:60px;min-height:60px;background:var(--btn);
border-color:var(--gold)}
#playBtn svg{width:30px;height:30px;color:var(--gold)}
.playerText{flex:1;min-width:0}
#now{font-size:clamp(16px,2.1vw,24px);font-weight:800;white-space:nowrap;
overflow:hidden;text-overflow:ellipsis}
#status{color:var(--mosque);font-size:clamp(12px,1.5vw,16px);
white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
#moreBtn{flex:0 0 auto;border-radius:999px;min-height:48px;
display:flex;align-items:center;gap:6px}
#moreBtn svg{width:20px;height:20px}
#doors{position:fixed;bottom:0;right:0;left:0;z-index:31;
height:var(--navH);background:#0B2016;border-top:2px solid var(--goldb);
display:flex;overflow-x:auto;overflow-y:hidden;scrollbar-width:none;
scroll-snap-type:x proximity;padding-bottom:env(safe-area-inset-bottom)}
#doors::-webkit-scrollbar{display:none}
.door{flex:1 0 118px;scroll-snap-align:center;border:0;border-radius:0;
background:transparent;display:flex;flex-direction:column;
align-items:center;justify-content:center;gap:4px;padding:8px 4px;
min-height:var(--navH);font-size:clamp(14px,1.6vw,19px);
color:var(--ink);position:relative;white-space:nowrap}
.door svg{width:38px;height:38px;color:var(--mosque);flex:0 0 auto}
.door .tick{position:absolute;top:0;width:48px;height:5px;
border-radius:999px;background:transparent}
.door.active{background:radial-gradient(circle at 50% 42%,
rgba(220,201,166,.22),transparent 70%)}
.door.active svg{color:var(--gold);transform:scale(1.18)}
.door.active .tick{background:var(--goldb)}
.door.active .doorLabel{font-weight:800;color:var(--gold)}
#sheetWrap{position:fixed;inset:0;z-index:40;display:none}
#sheetWrap.open{display:block}
#sheetBack{position:absolute;inset:0;background:rgba(0,0,0,.55)}
#sheet{position:absolute;right:0;left:0;bottom:0;max-height:88vh;
overflow-y:auto;background:#0B2016;border-top:3px solid var(--goldb);
border-radius:26px 26px 0 0;padding:18px 5vw
calc(22px + env(safe-area-inset-bottom));
animation:rise .28s ease}
@keyframes rise{from{transform:translateY(40px);opacity:.4}
to{transform:none;opacity:1}}
.sheetHead{display:flex;align-items:center;gap:12px}
.sheetHead .grow{flex:1;min-width:0}
#sheetNow{font-size:clamp(19px,2.6vw,30px);font-weight:800}
.times{display:flex;justify-content:space-between;direction:ltr;
color:var(--muted);font-size:clamp(15px,1.9vw,21px);font-weight:700}
.seg{display:flex;gap:0;border:2px solid var(--goldb);border-radius:16px;
overflow:hidden;flex-wrap:wrap}
.seg button{flex:1 1 0;border:0;border-radius:0;background:var(--paper);
min-height:56px;padding:10px 6px}
.seg button.active{background:var(--btn);color:var(--gold)}
.sheetLabel{color:var(--mosque);font-weight:800;margin:20px 0 8px;
font-size:clamp(15px,1.9vw,20px)}
.bigControls{display:flex;gap:10px;justify-content:center;
align-items:center;flex-wrap:wrap;margin-top:8px}
#toast{position:fixed;bottom:calc(var(--navH) + var(--playerH) + 18px);
right:50%;transform:translateX(50%);z-index:50;max-width:92vw;
background:#173D27;border:2px solid var(--goldb);color:var(--ink);
border-radius:16px;padding:12px 20px;font-size:clamp(14px,1.8vw,19px);
font-weight:700;display:none;text-align:center}
@media (max-width:700px){:root{--navH:96px;--playerH:74px}
.grid{grid-template-columns:repeat(auto-fill,minmax(158px,1fr))}
.circles{grid-template-columns:repeat(auto-fill,minmax(128px,1fr))}
.medal{width:70px;height:70px;font-size:26px}
.door{flex-basis:104px}.door svg{width:34px;height:34px}
#moreBtn .moreText{display:none}}
@media (prefers-reduced-motion:reduce){.needle{transition:none}
#sheet{animation:none}html{scroll-behavior:auto}}
</style>
</head>
<body>
<header>
<div class="brandRow">
<svg class="star" viewBox="0 0 100 100" aria-hidden="true"><g fill="none"
stroke="currentColor" stroke-width="4"><rect x="22" y="22" width="56"
height="56"/><rect x="22" y="22" width="56" height="56"
transform="rotate(45 50 50)"/><circle cx="50" cy="50" r="10"/></g></svg>
<div>
<div class="brand">هامش المصحف</div>
<div class="sub" id="conn">جارٍ الاتصال بالهاتف…</div>
</div>
<div class="spacer"></div>
<button type="button" id="audioToggle" class="primary">
الصوت على هذه الشاشة</button>
</div>
</header>
<main id="main"><p>جارٍ جلب محتوى الهاتف…</p></main>
<div id="player" aria-label="مشغل التلاوة">
<div id="progressLine"><div id="progressFill"></div></div>
<div class="playerRow">
<button type="button" class="roundBtn" data-action="previous"
aria-label="المقطع السابق" title="السابق">
<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
<path d="M6 5h2v14H6zM20 5v14L9 12z"/></svg></button>
<button type="button" class="roundBtn" id="playBtn"
data-action="togglePlayPause" aria-label="تشغيل أو إيقاف مؤقت">
<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
<path d="M8 5v14l11-7z"/></svg></button>
<button type="button" class="roundBtn" data-action="next"
aria-label="المقطع التالي" title="التالي">
<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
<path d="M16 5h2v14h-2zM4 5v14l11-7z"/></svg></button>
<div class="playerText">
<div id="now">لا تلاوة تعمل الآن</div>
<div id="status">اختر قارئاً وسورة من باب القراء</div>
</div>
<button type="button" id="moreBtn" aria-haspopup="dialog"
aria-expanded="false">
<span class="moreText">المزيد</span>
<svg viewBox="0 0 24 24" fill="none" stroke="currentColor"
stroke-width="2.4" stroke-linecap="round" aria-hidden="true">
<path d="m5 15 7-7 7 7"/></svg></button>
</div>
</div>
<nav id="doors" aria-label="أبواب هامش المصحف"></nav>
<div id="sheetWrap" role="dialog" aria-modal="true"
aria-label="لوحة تحكم المشغل">
<div id="sheetBack"></div>
<div id="sheet">
<div class="sheetHead">
<div class="grow">
<div id="sheetNow">لا تلاوة تعمل الآن</div>
<div class="note" id="sheetStatus"></div>
</div>
<button type="button" id="sheetClose">إغلاق</button>
</div>
<div class="sheetLabel">موضع التشغيل</div>
<input id="seek" type="range" min="0" max="1000" value="0" dir="ltr"
aria-label="موضع التشغيل">
<div class="times"><span class="num" id="pos" dir="ltr">٠:٠٠</span>
<span class="num" id="dur" dir="ltr">٠:٠٠</span></div>
<div class="bigControls">
<button type="button" data-action="seekBack">رجوع <span class="num"
dir="ltr">١٠</span> ثوانٍ</button>
<button type="button" id="sheetPlay" class="primary"
data-action="togglePlayPause">تشغيل</button>
<button type="button" data-action="seekForward">تقدم <span class="num"
dir="ltr">١٠</span> ثوانٍ</button>
</div>
<div class="sheetLabel">سرعة التشغيل</div>
<div class="seg" id="speedSeg" role="group" aria-label="سرعة التشغيل">
<button type="button" data-speed="0.75"><span class="num"
dir="ltr">٠٫٧٥×</span></button>
<button type="button" data-speed="1"><span class="num"
dir="ltr">١×</span></button>
<button type="button" data-speed="1.25"><span class="num"
dir="ltr">١٫٢٥×</span></button>
<button type="button" data-speed="1.5"><span class="num"
dir="ltr">١٫٥×</span></button>
<button type="button" data-speed="2"><span class="num"
dir="ltr">٢×</span></button>
</div>
<div class="sheetLabel">التكرار</div>
<div class="seg" role="group" aria-label="التكرار">
<button type="button" id="repeatOff">بلا تكرار</button>
<button type="button" id="repeatOn">تكرار المقطع الحالي</button>
</div>
<div class="sheetLabel">مؤقت النوم <span class="note"
id="sleepLeft"></span></div>
<div class="seg" id="sleepSeg" role="group" aria-label="مؤقت النوم">
<button type="button" data-sleep="0">إيقاف</button>
<button type="button" data-sleep="15"><span class="num"
dir="ltr">١٥</span> دقيقة</button>
<button type="button" data-sleep="30"><span class="num"
dir="ltr">٣٠</span> دقيقة</button>
<button type="button" data-sleep="45"><span class="num"
dir="ltr">٤٥</span> دقيقة</button>
<button type="button" data-sleep="60"><span class="num"
dir="ltr">٦٠</span> دقيقة</button>
</div>
<div class="sheetLabel">صوت هذه الشاشة</div>
<div class="row">
<button type="button" id="sheetAudio" class="primary">
الصوت على هذه الشاشة</button>
</div>
<p class="note" id="audioNote">الصوت يصلك من الهاتف عبر شبكتك
المحلية بعد ضغطة واحدة، لأن المتصفح يمنع الصوت التلقائي.
اخفض صوت الهاتف إن سمعته من الجهتين.</p>
<div class="sheetLabel">حجم صوت الشاشة</div>
<input id="tvVolume" type="range" min="0" max="100" value="100"
dir="ltr" aria-label="حجم صوت الشاشة">
</div>
</div>
<div id="toast" role="status"></div>
<audio id="tvAudio" preload="auto"></audio>
<script>
var token=new URLSearchParams(location.search).get('k')||'';
var state=null,content=null,contentVersion=-1,sharedKey='';
var audioOn=false,audioTrackId='',seeking=false,clockOffset=0;
var lastStateAt=0,doorsBuilt=false,currentSection='';
var reciterQuery='',lectureQuery='',namesQuery='',hisnQuery='';
var selectedSheikhId='',selectedNameId=0,hisnOpen=false;
var audioRetries=0,toastTimer=0;
var ICONS={
today:'<circle cx="12" cy="14" r="4"/><path d="M3 20h18M12 5V3M5.6 8.6 4.2 7.2M18.4 8.6l1.4-1.4"/>',
mushaf:'<path d="M12 5C9 3 5 3 4 4v15c1-1 5-1 8 1 3-2 7-2 8-1V4c-1-1-5-1-8 1Z"/><path d="M12 5v15"/>',
recitation:'<circle cx="12" cy="8" r="3.5"/><path d="M5 20c1-5 13-5 14 0"/>',
adhkar:'<circle cx="12" cy="11" r="7" stroke-dasharray="0.1 4.6" stroke-width="3.4" stroke-linecap="round"/><path d="M12 18v3"/>',
prayer:'<path d="M10 21V9l2-5 2 5v12"/><path d="M5 21h14M9 13h6"/>',
lectures:'<rect x="4" y="6" width="16" height="12" rx="2"/><path d="M10.5 9.5 15 12l-4.5 2.5Z"/>',
names:'<rect x="6" y="6" width="12" height="12"/><rect x="6" y="6" width="12" height="12" transform="rotate(45 12 12)"/>',
wird:'<circle cx="12" cy="12" r="8"/><path d="m8.5 12.5 2.5 2.5 4.5-5"/>',
settings:'<path d="M4 8h10M18 8h2M4 16h4M12 16h8"/><circle cx="16" cy="8" r="2"/><circle cx="10" cy="16" r="2"/>'};
var sections=[['today','اليوم'],['mushaf','المصحف'],
['recitation','القراء'],['adhkar','الأذكار'],['prayer','المواقيت'],
['lectures','المحاضرات'],['names','أسماء الله'],
['wird','الورد والختمة'],['settings','الإعدادات']];
function loadFonts(){
  if(!window.FontFace){return;}
  [['HamishRuqaa','ruqaa.ttf','700'],
   ['HamishAmiri','amiri.ttf','400'],
   ['HamishAmiri','amiri-bold.ttf','700'],
   ['HamishPlex','plex.ttf','400'],
   ['HamishPlex','plex-bold.ttf','700']].forEach(function(pair){
    try{
      var face=new FontFace(pair[0],
        'url(/fonts/'+pair[1]+'?k='+encodeURIComponent(token)+')',
        {weight:pair[2],display:'swap'});
      face.load().then(function(loaded){
        document.fonts.add(loaded);
      }).catch(function(){});
    }catch(e){}
  });
}
loadFonts();
function serverNow(){return Date.now()+clockOffset;}
function el(tag,cls,text){
  var node=document.createElement(tag);
  if(cls){node.className=cls;}
  if(text!=null){rich(node,text);}
  return node;
}
// أرقام وأوقات داخل جملة عربية تعزل LTR فلا تنعكس
// مجموعاتها: «٦:٠٥» و«١٢:٠٠» و«٠٫٧٥×» تبقى كما هي.
function rich(node,text){
  var s=String(text);
  var re=/[0-9٠-٩]+(?:[:٫.,/][0-9٠-٩]+)*[٪%°×]?/g;
  var last=0,match;
  while((match=re.exec(s))!==null){
    if(match.index>last){
      node.appendChild(document.createTextNode(s.slice(last,match.index)));
    }
    var span=document.createElement('span');
    span.className='num';span.dir='ltr';span.textContent=match[0];
    node.appendChild(span);
    last=match.index+match[0].length;
  }
  if(last<s.length){
    node.appendChild(document.createTextNode(s.slice(last)));
  }
}
function setRich(node,text){
  if(node.getAttribute('data-text')===String(text)){return;}
  node.setAttribute('data-text',String(text));
  node.textContent='';rich(node,text);
}
function btn(label,fn,cls){
  var b=el('button',cls||'',label);b.type='button';
  b.addEventListener('click',fn);return b;
}
function toast(text){
  var box=document.getElementById('toast');
  box.textContent=text;box.style.display='block';
  clearTimeout(toastTimer);
  toastTimer=setTimeout(function(){box.style.display='none';},4200);
}
function cmd(payload){
  fetch('/control?k='+encodeURIComponent(token),{
    method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify(payload)
  }).then(function(r){
    if(!r.ok){toast('لم يصل الأمر إلى الهاتف؛ حاول ثانية.');}
    setTimeout(poll,250);
  }).catch(function(){
    toast('انقطع الاتصال بالهاتف؛ تأكد من الواي فاي نفسه.');
  });
}
function toAr(value){
  return String(value).replace(/[0-9]/g,function(d){
    return '٠١٢٣٤٥٦٧٨٩'[d];
  });
}
function fmt(ms){
  if(!ms||ms<0){ms=0;}
  var s=Math.floor(ms/1000),h=Math.floor(s/3600),
      m=Math.floor((s%3600)/60),r=s%60;
  var mm=(h>0&&m<10?'0':'')+m,rr=(r<10?'0':'')+r;
  return toAr((h>0?h+':':'')+mm+':'+rr);
}
function livePos(){
  if(!state){return 0;}
  var pos=state.positionMs||0;
  if(state.playing&&!state.buffering&&state.updatedAtMs){
    pos=pos+(serverNow()-state.updatedAtMs)*(state.speed||1);
  }
  var dur=state.durationMs||0;
  if(dur>0&&pos>dur){pos=dur;}
  return pos;
}
function hero(kicker,big,sub,bigCls){
  var box=el('div','hero');
  if(kicker){box.appendChild(el('div','kicker',kicker));}
  if(big){box.appendChild(el('div',bigCls||'big',big));}
  if(sub){box.appendChild(el('p','muted',sub));}
  return box;
}
function nextStep(text){return el('div','nextStep',text);}
function emptyNote(text){return el('p','note',text);}
function buildDoors(){
  var nav=document.getElementById('doors');nav.textContent='';
  sections.forEach(function(pair){
    var b=el('button','door');
    b.type='button';b.setAttribute('data-section',pair[0]);
    b.setAttribute('aria-label',pair[1]);
    b.appendChild(el('span','tick'));
    var svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
    svg.setAttribute('viewBox','0 0 24 24');
    svg.setAttribute('fill','none');
    svg.setAttribute('stroke','currentColor');
    svg.setAttribute('stroke-width','1.8');
    svg.setAttribute('stroke-linecap','round');
    svg.setAttribute('stroke-linejoin','round');
    svg.setAttribute('aria-hidden','true');
    // أيقونات ثابتة من الصفحة نفسها، لا نص وارد من الهاتف.
    svg.innerHTML=ICONS[pair[0]]||'';
    b.appendChild(svg);
    b.appendChild(el('span','doorLabel',pair[1]));
    b.addEventListener('click',function(){
      if(pair[0]!=='adhkar'){hisnOpen=false;}
      cmd({action:'openSection',section:pair[0]});
    });
    nav.appendChild(b);
  });
  doorsBuilt=true;
}
// الأبواب تبنى مرة واحدة وتحدث حالتها فقط، فلا وميض
// ولا نصوص شبحية مع كل نبضة حالة من الهاتف.
function renderDoors(){
  if(!doorsBuilt){buildDoors();}
  var current=state&&state.shared?state.shared.section:'today';
  if(current===currentSection){return;}
  currentSection=current;
  var doors=document.querySelectorAll('#doors .door');
  for(var i=0;i<doors.length;i++){
    var active=doors[i].getAttribute('data-section')===current;
    doors[i].className='door'+(active?' active':'');
    doors[i].setAttribute('aria-current',active?'page':'false');
    if(active&&doors[i].scrollIntoView){
      doors[i].scrollIntoView({block:'nearest',inline:'center'});
    }
  }
}
function paintRange(input){
  var min=parseFloat(input.min)||0,max=parseFloat(input.max)||100;
  var pct=max>min?100*(parseFloat(input.value)-min)/(max-min):0;
  input.style.setProperty('--track',
    'linear-gradient(to right,#B59E6B '+pct+'%,#1A3A28 '+pct+'%)');
}
function renderPlayer(){
  if(!state){return;}
  var title=(state.surahAyah||state.title||'لا تلاوة تعمل الآن')+
    (state.reciter?' — '+state.reciter:'');
  setRich(document.getElementById('now'),title);
  setRich(document.getElementById('sheetNow'),title);
  var status=state.statusLabel||'';
  setRich(document.getElementById('status'),
    status||'اختر قارئاً وسورة من باب القراء');
  setRich(document.getElementById('sheetStatus'),status);
  var play=document.getElementById('playBtn');
  var icon=state.playing?
    '<path d="M7 5h4v14H7zM13 5h4v14h-4z"/>':
    '<path d="M8 5v14l11-7z"/>';
  if(play.getAttribute('data-icon')!==icon){
    play.setAttribute('data-icon',icon);
    play.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" '+
      'aria-hidden="true">'+icon+'</svg>';
    play.setAttribute('aria-label',
      state.playing?'إيقاف مؤقت':'تشغيل');
  }
  document.getElementById('sheetPlay').textContent=
    state.playing?'إيقاف مؤقت':'تشغيل';
  var speeds=document.querySelectorAll('#speedSeg button');
  for(var i=0;i<speeds.length;i++){
    var on=Math.abs(parseFloat(speeds[i].getAttribute('data-speed'))-
      (state.speed||1))<0.01;
    speeds[i].className=on?'active':'';
    speeds[i].setAttribute('aria-pressed',on?'true':'false');
  }
  document.getElementById('repeatOn').className=
    state.repeatTrack?'active':'';
  document.getElementById('repeatOff').className=
    state.repeatTrack?'':'active';
  tick();
  syncAudio();
}
function tick(){
  if(!state){return;}
  var pos=livePos(),dur=state.durationMs||0;
  document.getElementById('progressFill').style.width=
    (dur>0?(100*pos/dur):0)+'%';
  var posEl=document.getElementById('pos');
  var durEl=document.getElementById('dur');
  if(posEl.textContent!==fmt(pos)){posEl.textContent=fmt(pos);}
  if(durEl.textContent!==fmt(dur)){durEl.textContent=fmt(dur);}
  if(!seeking){
    var seek=document.getElementById('seek');
    var value=dur>0?Math.round(1000*pos/dur):0;
    if(parseInt(seek.value,10)!==value){
      seek.value=value;paintRange(seek);
    }
  }
  var cd=document.getElementById('countdown');
  if(cd&&content&&content.prayer&&content.prayer.next){
    var left=content.prayer.next.atMs-serverNow();
    var text=left>0?('متبقٍ على '+content.prayer.next.name+
      ': '+fmt(left)):'حان وقت '+content.prayer.next.name;
    setRich(cd,text);
  }
  var sleep=document.getElementById('sleepLeft');
  if(state.sleepEndsAtMs&&state.sleepEndsAtMs>serverNow()){
    setRich(sleep,'— يوقف بعد '+fmt(state.sleepEndsAtMs-serverNow()));
  }else if(sleep.textContent){
    sleep.textContent='';sleep.removeAttribute('data-text');
  }
  // مقطع آية داخل ملف سورة: لا نسمع ما بعد نهاية الآية
  // إن تأخر انتقال الهاتف لحظة.
  var audio=document.getElementById('tvAudio');
  if(audioOn&&state.clipEndMs>0&&!audio.paused&&
      audio.currentTime*1000>=state.clipEndMs){
    audio.pause();
  }
}
setInterval(tick,500);
function audioNote(text){
  document.getElementById('audioNote').textContent=text;
}
function syncAudio(){
  var audio=document.getElementById('tvAudio');
  if(!audioOn||!state){return;}
  if(!state.audioAvailable||!state.trackId){
    if(!audio.paused){audio.pause();}
    audioNote('لا مقطع يعمل الآن؛ شغل تلاوة أو محاضرة '+
      'وسيصل صوتها إلى هذه الشاشة وحده.');
    return;
  }
  if(audioTrackId!==state.trackId){
    audioTrackId=state.trackId;audioRetries=0;
    audio.src='/media?k='+encodeURIComponent(token)+
      '&track='+encodeURIComponent(state.trackId);
    audio.load();
  }
  audio.playbackRate=state.speed||1;
  var desired=((state.clipStartMs||0)+livePos())/1000;
  if(audio.readyState>=1&&Math.abs(audio.currentTime-desired)>1.5){
    try{audio.currentTime=desired;}catch(e){}
  }
  if(state.playing&&audio.paused){
    var p=audio.play();
    if(p&&p.catch){p.catch(function(){
      audioNote('منع المتصفح الصوت؛ اضغط «الصوت على هذه '+
        'الشاشة» مرة أخرى ليسمح به.');
    });}
  }else if(!state.playing&&!audio.paused){
    audio.pause();
  }
}
// ضغطة المستخدم تفتح باب الصوت بصوت صامت قصير، فيعمل
// المقطع الذي يبدأ بعدها وحده بلا ضغطة ثانية.
function unlockAudio(done){
  var audio=document.getElementById('tvAudio');
  try{
    audio.src='data:audio/wav;base64,'+
      'UklGRiQAAABXQVZFZm10IBAAAAABAAEARKwAAIhYAQACABAAZGF0YQAAAAA=';
    var p=audio.play();
    if(p&&p.then){
      p.then(function(){audio.pause();done();})
       .catch(function(){done();});
    }else{done();}
  }catch(e){done();}
}
function setAudioOn(on){
  audioOn=on;
  var label=on?'إيقاف صوت هذه الشاشة':'الصوت على هذه الشاشة';
  ['audioToggle','sheetAudio'].forEach(function(id){
    var b=document.getElementById(id);
    b.textContent=label;b.className=on?'active':'primary';
    b.setAttribute('aria-pressed',on?'true':'false');
  });
  var audio=document.getElementById('tvAudio');
  if(!on){
    audio.pause();audioTrackId='';audio.removeAttribute('src');
    audioNote('صوت الشاشة متوقف؛ اضغط «الصوت على هذه '+
      'الشاشة» ليصلك صوت التلاوة هنا.');
  }else{
    unlockAudio(function(){
      audioTrackId='';syncAudio();
      if(state&&state.trackId){
        audioNote('صوت هذه الشاشة يعمل الآن من هاتفك؛ '+
          'اخفض صوت الهاتف إن سمعته من الجهتين.');
      }
    });
  }
}
document.getElementById('audioToggle').addEventListener('click',
  function(){setAudioOn(!audioOn);});
document.getElementById('sheetAudio').addEventListener('click',
  function(){setAudioOn(!audioOn);});
var volume=document.getElementById('tvVolume');
volume.addEventListener('input',function(){
  document.getElementById('tvAudio').volume=this.value/100;
  paintRange(this);
});
paintRange(volume);paintRange(document.getElementById('seek'));
// بث انقطع أو تعثر: إعادة تحميل محدودة من الموضع نفسه
// بدل صمت دائم على الشاشة.
document.getElementById('tvAudio').addEventListener('error',function(){
  if(!audioOn||!state||!state.trackId||audioRetries>=3){return;}
  audioRetries++;
  var audio=this;
  setTimeout(function(){
    if(!audioOn){return;}
    audioTrackId='';
    audio.src='/media?k='+encodeURIComponent(token)+
      '&track='+encodeURIComponent(state.trackId)+
      '&r='+audioRetries;
    audioTrackId=state.trackId;
    audio.load();syncAudio();
  },1200*audioRetries);
  audioNote('تعثر وصول الصوت؛ جارٍ إعادة وصله من الهاتف…');
});
var actionButtons=document.querySelectorAll('button[data-action]');
for(var i=0;i<actionButtons.length;i++){
  actionButtons[i].addEventListener('click',function(){
    cmd({action:this.getAttribute('data-action')});
  });
}
var speedButtons=document.querySelectorAll('button[data-speed]');
for(var j=0;j<speedButtons.length;j++){
  speedButtons[j].addEventListener('click',function(){
    cmd({action:'setSpeed',
      value:parseFloat(this.getAttribute('data-speed'))});
  });
}
var sleepButtons=document.querySelectorAll('button[data-sleep]');
for(var k=0;k<sleepButtons.length;k++){
  sleepButtons[k].addEventListener('click',function(){
    var minutes=parseInt(this.getAttribute('data-sleep'),10);
    cmd({action:'setSleepTimer',value:minutes});
    toast(minutes>0?('سيوقف مؤقت النوم التلاوة بعد '+
      toAr(minutes)+' دقيقة.'):'ألغي مؤقت النوم.');
  });
}
document.getElementById('repeatOn').addEventListener('click',function(){
  cmd({action:'setRepeat',value:1});
  toast('سيكرر المقطع الحالي عند انتهائه.');
});
document.getElementById('repeatOff').addEventListener('click',function(){
  cmd({action:'setRepeat',value:0});
});
var seek=document.getElementById('seek');
seek.addEventListener('input',function(){
  seeking=true;paintRange(this);
  if(state&&state.durationMs>0){
    document.getElementById('pos').textContent=
      fmt(this.value/1000*state.durationMs);
  }
});
seek.addEventListener('change',function(){
  seeking=false;
  if(state&&state.durationMs>0){
    cmd({action:'seekTo',
      value:Math.round(this.value/1000*state.durationMs)});
  }
});
function openSheet(open){
  var wrap=document.getElementById('sheetWrap');
  wrap.className=open?'open':'';
  document.getElementById('moreBtn').setAttribute(
    'aria-expanded',open?'true':'false');
  if(open){tick();document.getElementById('sheetClose').focus();}
}
document.getElementById('moreBtn').addEventListener('click',function(){
  openSheet(true);
});
document.getElementById('sheetClose').addEventListener('click',function(){
  openSheet(false);
});
document.getElementById('sheetBack').addEventListener('click',function(){
  openSheet(false);
});
document.addEventListener('keydown',function(e){
  var tag=(e.target&&e.target.tagName)||'';
  if(e.key==='Escape'){openSheet(false);return;}
  if(tag==='INPUT'||tag==='SELECT'||tag==='TEXTAREA'){return;}
  if(e.code==='Space'&&tag!=='BUTTON'){
    e.preventDefault();cmd({action:'togglePlayPause'});
  }
});
function circleBtn(medalText,label,sub,fn,active,smallMedal){
  var b=el('button','circleBtn'+(active?' active':''));
  b.type='button';
  b.appendChild(el('span','medal'+(smallMedal?' small':''),medalText));
  b.appendChild(el('span','',label));
  if(sub){b.appendChild(el('span','note',sub));}
  b.addEventListener('click',fn);
  return b;
}
function searchBox(id,placeholder,label,value,onInput){
  var search=document.createElement('input');
  search.type='search';search.id=id;search.placeholder=placeholder;
  search.value=value;search.setAttribute('aria-label',label);
  search.addEventListener('input',function(){onInput(this.value);});
  return search;
}
function renderToday(main){
  var t=content.today||{};
  var next=t.nextPrayer;
  var box=hero('اليوم في هامش المصحف',t.weekdayLabel||'اليوم',
    (t.hijriLabel||'')+(t.gregorianLabel?' · '+t.gregorianLabel:''));
  if(next){
    var line=el('p','');
    line.appendChild(document.createTextNode(
      'الصلاة القادمة '+next.name+' — '));
    var clock=el('span','num',next.clock);clock.dir='ltr';
    line.appendChild(clock);
    box.appendChild(line);
    var cd=el('p','');cd.id='countdown';box.appendChild(cd);
  }
  main.appendChild(box);
  if(t.ayahOfDay){
    main.appendChild(nextStep('آية اليوم'));
    var card=el('div','card');
    card.appendChild(el('p','muted',t.ayahOfDay.refLabel||''));
    card.appendChild(el('div','ayah',t.ayahOfDay.text||''));
    main.appendChild(card);
  }
  if(t.dhikrOfTime){
    main.appendChild(nextStep(t.dhikrOfTime.title||'ذكر الوقت'));
    var dc=el('div','card');
    dc.appendChild(el('div','dhikr',t.dhikrOfTime.text||''));
    if(t.dhikrOfTime.sourceLine){
      dc.appendChild(el('p','muted',t.dhikrOfTime.sourceLine));
    }
    main.appendChild(dc);
  }
  main.appendChild(emptyNote(
    'اختر باباً من الأسفل: المصحف والقراء والأذكار '+
    'والمواقيت والمحاضرات، وكلها تتزامن مع هاتفك.'));
  tick();
}
function renderMushaf(main){
  var m=content.mushaf||{},shared=state.shared||{};
  var selected=m.selected;
  main.appendChild(hero('المصحف',
    selected?'سورة '+selected.name:'المصحف',
    selected?(selected.metaLabel||''):(m.note||'')));
  main.appendChild(nextStep('اختر سورة، ثم اضغط آية لتحديدها'));
  var select=document.createElement('select');
  select.setAttribute('aria-label','اختيار السورة');
  (m.surahs||[]).forEach(function(s){
    var o=document.createElement('option');
    o.value=s.id;o.textContent=toAr(s.id)+' — سورة '+s.name+
      ' ('+toAr(s.ayahCount)+' آية)';
    if(s.id===shared.surah){o.selected=true;}
    select.appendChild(o);
  });
  select.addEventListener('change',function(){
    cmd({action:'openSurah',surah:parseInt(this.value,10),ayah:1});
  });
  main.appendChild(select);
  var row=el('div','row');
  row.appendChild(btn('السورة السابقة',function(){
    if(shared.surah>1){
      cmd({action:'openSurah',surah:shared.surah-1,ayah:1});
    }
  }));
  row.appendChild(btn('السورة التالية',function(){
    if(shared.surah<114){
      cmd({action:'openSurah',surah:shared.surah+1,ayah:1});
    }
  }));
  main.appendChild(row);
  if(selected){
    (selected.ayahs||[]).forEach(function(a){
      var playing=state.surahNumber===selected.id&&
        state.ayahNumber===a.no&&state.playing;
      var line=el('button','ayah ayahBtn'+(playing?' playing':'')+
        (a.no===shared.ayah?' selected':''));
      line.type='button';
      line.appendChild(document.createTextNode(a.text+' '));
      var no=el('span','no','﴿'+toAr(a.no)+'﴾');no.dir='ltr';
      line.appendChild(no);
      line.addEventListener('click',function(){
        cmd({action:'openSurah',surah:selected.id,ayah:a.no});
      });
      main.appendChild(line);
    });
  }
}
function renderRecitation(main){
  var r=content.recitation||{},shared=state.shared||{};
  var selected=(r.reciters||[]).filter(function(x){
    return x.id===shared.reciterId;
  })[0]||(r.reciters||[])[0];
  main.appendChild(hero('القراء والتلاوة',
    selected?selected.name:'القراء',
    selected?(selected.riwayaLabel||''):''));
  main.appendChild(nextStep('ابحث عن قارئ واختره'));
  var list=el('div','circles');
  var surahBox=el('div','');
  function drawSurahs(reciter){
    surahBox.textContent='';
    if(!reciter){return;}
    surahBox.appendChild(nextStep(
      'اختر سورة بصوت '+reciter.name));
    var grid=el('div','grid');
    (r.surahNames||[]).forEach(function(name,idx){
      var no=idx+1;
      var playable=reciter.playableAll||
        (reciter.playableSurahs||[]).indexOf(no)>=0;
      var b=btn(toAr(no)+' — سورة '+name,function(){
        cmd({action:'playRecitation',reciterId:reciter.id,surah:no});
        if(!audioOn){
          toast('تعمل التلاوة على الهاتف؛ اضغط «الصوت على '+
            'هذه الشاشة» ليصلك صوتها هنا.');
        }
      },state.trackId===reciter.id+':'+no?'active':'');
      b.disabled=!playable;
      grid.appendChild(b);
    });
    surahBox.appendChild(grid);
  }
  function drawList(){
    list.textContent='';
    var q=reciterQuery.trim();
    var shown=(r.reciters||[]).filter(function(x){
      return !q||x.name.indexOf(q)>=0;
    }).slice(0,160);
    shown.forEach(function(reciter){
      list.appendChild(circleBtn(reciter.name.charAt(0),reciter.name,
        reciter.riwayaLabel||'',function(){
          cmd({action:'openSection',section:'recitation',
            reciterId:reciter.id});
          drawSurahs(reciter);
          surahBox.scrollIntoView({behavior:'smooth',block:'start'});
        },selected&&reciter.id===selected.id,false));
    });
    if(!shown.length){
      list.appendChild(emptyNote('لا قارئ بهذا البحث.'));
    }
  }
  main.appendChild(searchBox('reciterSearch','ابحث عن قارئ',
    'بحث القراء',reciterQuery,function(value){
      reciterQuery=value;drawList();
    }));
  main.appendChild(list);
  main.appendChild(surahBox);
  drawList();
  drawSurahs(selected);
}
function lectureActions(lecture,box){
  if(lecture.kind==='audio'){
    box.appendChild(btn('شغل المحاضرة صوتاً',function(){
      cmd({action:'playLecture',lectureId:lecture.id});
      if(!audioOn){
        toast('تعمل المحاضرة على الهاتف؛ اضغط «الصوت على '+
          'هذه الشاشة» ليصلك صوتها هنا.');
      }
    },'primary'));
  }else if(lecture.kind==='video'&&lecture.youtubeId){
    box.appendChild(btn('شغل الفيديو هنا',function(){
      showYoutube(box,'https://www.youtube-nocookie.com/embed/'+
        encodeURIComponent(lecture.youtubeId)+'?autoplay=1&rel=0');
    },'primary'));
  }else if(lecture.kind==='playlist'&&lecture.playlistId){
    box.appendChild(btn('شغل القائمة هنا',function(){
      showYoutube(box,'https://www.youtube-nocookie.com/embed/videoseries'+
        '?list='+encodeURIComponent(lecture.playlistId)+
        '&autoplay=1&rel=0');
    },'primary'));
  }else if(lecture.kind==='podcastFeed'||lecture.kind==='youtubeFeed'){
    box.appendChild(btn('اعرض الحلقات الحية',function(){
      cmd({action:'openLecture',lectureId:lecture.id});
    },'primary'));
  }
  if(lecture.watchUrl){
    var a=el('a','','افتح عند المصدر');a.href=lecture.watchUrl;
    a.target='_blank';a.rel='noopener';box.appendChild(a);
  }
}
function showYoutube(box,src){
  var old=box.querySelector('iframe');if(old){old.remove();}
  var frame=document.createElement('iframe');
  frame.src=src;frame.title='مشغل يوتيوب الرسمي';
  frame.allow='accelerometer; autoplay; encrypted-media; picture-in-picture';
  frame.allowFullscreen=true;
  box.appendChild(frame);
  frame.scrollIntoView({behavior:'smooth',block:'center'});
}
function renderLectures(main){
  var l=content.lectures||{},shared=state.shared||{};
  if(!selectedSheikhId&&(l.sheikhs||[]).length){
    var owner=(l.sheikhs||[]).filter(function(sheikh){
      return (sheikh.lectures||[]).some(function(x){
        return x.id===shared.lectureId;
      });
    })[0];
    selectedSheikhId=(owner||l.sheikhs[0]).id;
  }
  var current=(l.sheikhs||[]).filter(function(x){
    return x.id===selectedSheikhId;
  })[0];
  main.appendChild(hero('المحاضرات',
    current?current.name:'المحاضرات',
    current?(current.tagline||''):''));
  main.appendChild(nextStep('ابحث عن شيخ واختره'));
  var sheikhGrid=el('div','circles');
  var box=el('div','');
  function drawSheikhs(){
    sheikhGrid.textContent='';
    var q=lectureQuery.trim();
    (l.sheikhs||[]).forEach(function(sheikh){
      var match=!q||sheikh.name.indexOf(q)>=0||
        (sheikh.lectures||[]).some(function(x){
          return x.title.indexOf(q)>=0;
        });
      if(!match){return;}
      sheikhGrid.appendChild(circleBtn(sheikh.name.charAt(0),
        sheikh.name,sheikh.tagline||'',function(){
          selectedSheikhId=sheikh.id;drawSheikhs();drawLectures();
          box.scrollIntoView({behavior:'smooth',block:'start'});
        },sheikh.id===selectedSheikhId,false));
    });
    if(!sheikhGrid.children.length){
      sheikhGrid.appendChild(emptyNote('لا شيخ أو محاضرة بهذا البحث.'));
    }
  }
  function drawLectures(){
    box.textContent='';
    var q=lectureQuery.trim();
    var sheikh=(l.sheikhs||[]).filter(function(x){
      return x.id===selectedSheikhId;
    })[0];
    if(!sheikh){return;}
    box.appendChild(nextStep('اختر محاضرة لتشغيلها'));
    var shown=0;
    (sheikh.lectures||[]).forEach(function(lecture){
      if(q&&sheikh.name.indexOf(q)<0&&
          lecture.title.indexOf(q)<0){return;}
      shown++;
      var row=el('div','listRow');
      var grow=el('div','grow');
      grow.appendChild(el('div','title',lecture.title));
      var meta=[lecture.kindLabel,lecture.sourceLabel]
        .filter(Boolean).join(' · ');
      if(meta){grow.appendChild(el('div','note',meta));}
      row.appendChild(grow);
      var actions=el('div','row');lectureActions(lecture,actions);
      row.appendChild(actions);
      box.appendChild(row);
      if(lecture.id===shared.lectureId&&l.episodes){
        if(l.episodesNote){
          box.appendChild(emptyNote(l.episodesNote));
        }
        (l.episodes||[]).forEach(function(ep){
          var epRow=el('div','listRow');
          var epGrow=el('div','grow');
          epGrow.appendChild(el('div','title',ep.title));
          var epMeta=[ep.durationLabel,ep.publishedLabel]
            .filter(Boolean).join(' · ');
          if(epMeta){epGrow.appendChild(el('div','note',epMeta));}
          epRow.appendChild(epGrow);
          if(ep.videoId){
            epRow.appendChild(btn('شغل الفيديو هنا',function(){
              showYoutube(epRow,
                'https://www.youtube-nocookie.com/embed/'+
                encodeURIComponent(ep.videoId)+'?autoplay=1&rel=0');
            },'primary'));
          }else{
            epRow.appendChild(btn('شغل الحلقة صوتاً',function(){
              cmd({action:'playEpisode',lectureId:lecture.id,
                episodeId:ep.id});
            },'primary'));
          }
          box.appendChild(epRow);
        });
      }
    });
    if(!shown){box.appendChild(emptyNote('لا محاضرة بهذا البحث.'));}
  }
  main.appendChild(searchBox('lectureSearch',
    'ابحث عن شيخ أو محاضرة','بحث المحاضرات',lectureQuery,
    function(value){
      lectureQuery=value;drawSheikhs();drawLectures();
    }));
  main.appendChild(sheikhGrid);
  main.appendChild(box);
  drawSheikhs();
  drawLectures();
}
function renderAdhkar(main){
  var a=content.adhkar||{},shared=state.shared||{};
  var inHisn=hisnOpen||(shared.hisnChapter||-1)>=0;
  var items=a.items||[];
  var index=Math.min(shared.adhkarIndex||0,
    Math.max(items.length-1,0));
  var item=items[index];
  if(inHisn){
    main.appendChild(hero('الأذكار','حصن المسلم كاملاً',
      a.hisnAttribution||''));
  }else if(item){
    var box=hero('الأذكار اليومية · الذكر '+toAr(index+1)+
      ' من '+toAr(items.length)+' · يكرر '+item.repeatLabel,
      '','');
    box.appendChild(el('div','dhikr',item.text));
    var count=el('div','count num',toAr(shared.adhkarCount||0));
    count.dir='ltr';box.appendChild(count);
    var controls=el('div','row');
    controls.style.justifyContent='center';
    controls.appendChild(btn('سبح',function(){
      cmd({action:'countDhikr'});
    },'primary'));
    controls.appendChild(btn('تصفير',function(){
      cmd({action:'resetDhikr'});
    }));
    box.appendChild(controls);
    if(item.sourceLine){
      box.appendChild(el('p','muted',item.sourceLine));
    }
    main.appendChild(box);
  }else{
    main.appendChild(hero('الأذكار','الأذكار',
      a.note||'لا أذكار محملة الآن.'));
  }
  var modeRow=el('div','chips');
  modeRow.appendChild(btn('الأذكار اليومية',function(){
    hisnOpen=false;
    if((shared.hisnChapter||-1)>=0){cmd({action:'openHisn',index:0});}
    else{renderContent(true);}
  },inHisn?'':'active'));
  modeRow.appendChild(btn('حصن المسلم كاملاً',function(){
    hisnOpen=true;renderContent(true);
  },inHisn?'active':''));
  main.appendChild(modeRow);
  if(inHisn){renderHisn(main,a,shared);return;}
  main.appendChild(nextStep('اختر فئة أذكار'));
  var chips=el('div','chips');
  (a.categories||[]).forEach(function(cat){
    chips.appendChild(btn(cat.name,function(){
      cmd({action:'openAdhkar',category:cat.id,index:0});
    },cat.id===shared.adhkarCategory?'active':''));
  });
  main.appendChild(chips);
  if(item){
    var nav=el('div','row');
    nav.appendChild(btn('الذكر السابق',function(){
      if(index>0){cmd({action:'openAdhkar',
        category:shared.adhkarCategory,index:index-1});}
    }));
    nav.appendChild(btn('الذكر التالي',function(){
      if(index<items.length-1){cmd({action:'openAdhkar',
        category:shared.adhkarCategory,index:index+1});}
    }));
    main.appendChild(nav);
    main.appendChild(nextStep('أو اختر ذكراً من القائمة'));
    var list=el('div','grid');
    items.forEach(function(x,i){
      list.appendChild(btn(toAr(i+1)+' — '+x.text.slice(0,60)+'…',
        function(){
          cmd({action:'openAdhkar',
            category:shared.adhkarCategory,index:i});
        },i===index?'active':''));
    });
    main.appendChild(list);
  }
}
function renderHisn(main,a,shared){
  if(a.hisnSelected&&(shared.hisnChapter||-1)>=0){
    var chapter=a.hisnSelected;
    main.appendChild(btn('رجوع إلى أبواب حصن المسلم',function(){
      hisnOpen=true;cmd({action:'openHisn',index:0});
    }));
    main.appendChild(el('h2','',
      (chapter.number>0?toAr(chapter.number)+' — ':'')+chapter.title));
    (chapter.paragraphs||[]).forEach(function(paragraph){
      var card=el('div','card');
      card.appendChild(el('div','dhikr',paragraph));
      main.appendChild(card);
    });
    var nav=el('div','row');
    if(chapter.number>0){
      nav.appendChild(btn('الباب السابق',function(){
        cmd({action:'openHisn',index:chapter.number});
      }));
    }
    if(chapter.number<132){
      nav.appendChild(btn('الباب التالي',function(){
        cmd({action:'openHisn',index:chapter.number+2});
      }));
    }
    main.appendChild(nav);
    return;
  }
  main.appendChild(nextStep('ابحث في أبواب حصن المسلم واختر باباً'));
  var grid=el('div','circles');
  function drawChapters(){
    grid.textContent='';
    var q=hisnQuery.trim();
    (a.hisnChapters||[]).forEach(function(chapter){
      if(q&&chapter.title.indexOf(q)<0){return;}
      grid.appendChild(circleBtn(
        chapter.number===0?'م':toAr(chapter.number),chapter.title,
        toAr(chapter.paragraphCount)+' نصاً',function(){
          hisnOpen=true;
          cmd({action:'openHisn',index:chapter.number+1});
        },false,false));
    });
    if(!grid.children.length){
      grid.appendChild(emptyNote('لا باب بهذا الاسم في حصن المسلم.'));
    }
  }
  main.appendChild(searchBox('hisnSearch','ابحث في أبواب حصن المسلم',
    'بحث حصن المسلم',hisnQuery,function(value){
      hisnQuery=value;drawChapters();
    }));
  main.appendChild(grid);
  drawChapters();
}
function renderNames(main){
  var n=content.names||{},shared=state.shared||{};
  var detail=el('div','');
  function drawDetail(name){
    detail.textContent='';
    var card=hero('اسم من أسماء الله الحسنى',name.name,name.meaning);
    card.appendChild(el('p','muted',name.source+' · '+name.grade));
    detail.appendChild(card);
  }
  var first=(n.names||[])[0];
  var chosen=(n.names||[]).filter(function(x){
    return x.id===selectedNameId;
  })[0]||first;
  if(n.names&&chosen){
    drawDetail(chosen);
    main.appendChild(detail);
  }else{
    main.appendChild(hero('أسماء الله الحسنى والأدعية',
      n.categoryLabel||'أسماء الله',
      n.note&&!n.categories?n.note:'اختر فئة ثم نصاً لقراءته.'));
    main.appendChild(detail);
  }
  if(!n.categories){return;}
  main.appendChild(nextStep('اختر فئة'));
  var row=el('div','chips');
  (n.categories||[]).forEach(function(cat){
    row.appendChild(btn(cat.name,function(){
      selectedNameId=0;
      cmd({action:'openNames',category:cat.id});
    },cat.id===(shared.namesCategory||'names')?'active':''));
  });
  main.appendChild(row);
  var box=el('div','');
  function draw(){
    box.textContent='';
    var q=namesQuery.trim();
    if(n.names){
      var grid=el('div','circles');
      n.names.forEach(function(name){
        if(q&&name.name.indexOf(q)<0&&
            name.meaning.indexOf(q)<0){return;}
        grid.appendChild(circleBtn(name.name,toAr(name.id),
          '',function(){
            selectedNameId=name.id;drawDetail(name);draw();
            detail.scrollIntoView({behavior:'smooth',block:'start'});
          },name.id===(selectedNameId||(chosen?chosen.id:0)),true));
      });
      if(!grid.children.length){
        grid.appendChild(emptyNote('لا اسم بهذا البحث.'));
      }
      box.appendChild(grid);
    }else{
      var shown=0;
      (n.duas||[]).forEach(function(dua){
        if(q&&dua.title.indexOf(q)<0&&dua.text.indexOf(q)<0){return;}
        shown++;
        var card=el('div','card');
        card.appendChild(el('h2','',dua.title));
        card.appendChild(el('div','dhikr',dua.text));
        card.appendChild(el('p','muted',
          dua.source+' · '+dua.grade+' · يكرر '+dua.repeatLabel));
        box.appendChild(card);
      });
      if(!shown){box.appendChild(emptyNote('لا نص بهذا البحث.'));}
    }
  }
  main.appendChild(searchBox('namesSearch','ابحث في الأسماء والأدعية',
    'بحث الأسماء',namesQuery,function(value){
      namesQuery=value;draw();
    }));
  main.appendChild(box);
  draw();
  if(n.note&&n.categories){
    main.appendChild(emptyNote(n.note));
  }
  (n.attribution||[]).forEach(function(note){
    if(!note.title&&!note.text){return;}
    var row2=el('div','listRow');
    var grow=el('div','grow');
    if(note.title){grow.appendChild(el('div','title',note.title));}
    if(note.text){grow.appendChild(el('div','note',note.text));}
    row2.appendChild(grow);
    main.appendChild(row2);
  });
}
function renderPrayer(main){
  var p=content.prayer||{};
  if(p.next){
    var box=hero('المواقيت والقبلة · '+(p.cityLabel||''),
      'الصلاة القادمة '+p.next.name,'');
    var clock=el('div','clock num',p.next.clock);clock.dir='ltr';
    box.appendChild(clock);
    var cd=el('p','');cd.id='countdown';box.appendChild(cd);
    if(p.methodLabel){
      box.appendChild(el('p','muted','طريقة الحساب: '+p.methodLabel));
    }
    main.appendChild(box);
  }else{
    main.appendChild(hero('المواقيت والقبلة','المواقيت',
      p.note||'اختر مدينة المواقيت من هاتفك فتظهر هنا.'));
  }
  if((p.entries||[]).length){
    main.appendChild(nextStep('مواقيت اليوم'));
    (p.entries||[]).forEach(function(entry){
      var row=el('div','prayer'+(p.next&&entry.name===p.next.name&&
        entry.atMs===p.next.atMs?' next':''));
      row.appendChild(el('span','',entry.name));
      var clock=el('span','clock num',entry.clock);clock.dir='ltr';
      row.appendChild(clock);
      main.appendChild(row);
    });
  }
  if(p.qiblaLabel){
    main.appendChild(nextStep('اتجاه القبلة'));
    var wrap=el('div','compassWrap');
    var compass=el('div','compass');
    compass.setAttribute('role','img');
    compass.setAttribute('aria-label',p.qiblaLabel);
    compass.appendChild(el('span','north','الشمال'));
    var needle=el('div','needle');
    needle.appendChild(el('span','shaft'));
    needle.appendChild(el('span','kaaba'));
    if(typeof p.qiblaDegrees==='number'){
      needle.style.transform='rotate('+p.qiblaDegrees+'deg)';
    }
    compass.appendChild(needle);
    wrap.appendChild(compass);
    var info=el('div','');
    info.appendChild(el('p','',p.qiblaLabel));
    if(p.qiblaDistanceLabel){
      info.appendChild(el('p','muted',
        'المسافة إلى الكعبة المشرفة نحو '+p.qiblaDistanceLabel));
    }
    info.appendChild(emptyNote(
      'البوصلة ثابتة على اتجاه مدينتك المحفوظة، لا تتبع '+
      'دوران هذه الشاشة؛ وجه نفسك نحو علامة الكعبة.'));
    wrap.appendChild(info);
    main.appendChild(wrap);
  }
  tick();
}
function progressBar(fraction){
  var bar=el('div','progress');
  var fill=el('div','');
  var pct=Math.max(0,Math.min(1,fraction||0))*100;
  fill.style.width=pct+'%';
  bar.appendChild(fill);
  bar.setAttribute('role','progressbar');
  bar.setAttribute('aria-valuenow',String(Math.round(pct)));
  bar.setAttribute('aria-valuemin','0');
  bar.setAttribute('aria-valuemax','100');
  return bar;
}
function renderWird(main){
  var w=content.wird||{};
  if(w.note&&!w.goalLabel){
    main.appendChild(hero('الورد والختمة','الورد والختمة',w.note));
    return;
  }
  var box=hero('ورد اليوم',w.doneLabel||'الورد',w.goalLabel||'');
  box.appendChild(progressBar(w.goal>0?w.done/w.goal:0));
  if(w.positionLabel){box.appendChild(el('p','',w.positionLabel));}
  if(w.completionsLabel){
    box.appendChild(el('p','muted',w.completionsLabel));
  }
  main.appendChild(box);
  main.appendChild(nextStep('حضورك آخر ثمانية وعشرين يوماً'));
  var presenceCard=el('div','card');
  if(w.presenceLabel){
    presenceCard.appendChild(el('p','',w.presenceLabel));
  }
  var dots=el('div','dots');
  (w.presence||[]).forEach(function(present){
    dots.appendChild(el('span','dot'+(present?' on':'')));
  });
  presenceCard.appendChild(dots);
  presenceCard.appendChild(emptyNote(
    'كل دائرة يوم، والممتلئة يوم حضرت فيه بشيء من القرآن.'));
  main.appendChild(presenceCard);
  main.appendChild(nextStep('الختمة'));
  var khatma=el('div','card');
  if(w.khatmaLabel){khatma.appendChild(el('p','',w.khatmaLabel));}
  khatma.appendChild(progressBar(w.khatmaProgress||0));
  [w.khatmaPositionLabel,w.khatmaDailyLabel,
   w.khatmaCompletedLabel].forEach(function(line){
    if(line){khatma.appendChild(el('p','muted',line));}
  });
  main.appendChild(khatma);
  if((w.hifz||[]).length){
    main.appendChild(nextStep('الحفظ'));
    w.hifz.forEach(function(item){
      var row=el('div','listRow');
      var grow=el('div','grow');
      grow.appendChild(el('div','title',item.label));
      grow.appendChild(el('div','note',
        item.masteryLabel+' · '+item.reviewLabel));
      row.appendChild(grow);
      main.appendChild(row);
    });
  }
  if(w.note){main.appendChild(emptyNote(w.note));}
}
function renderSettings(main){
  var s=content.settings||{};
  main.appendChild(hero('الإعدادات','إعدادات هاتفك',
    'تعرض هنا كما هي على هاتفك وتتزامن معه؛ تغييرها من الهاتف.'));
  main.appendChild(nextStep('حالة التطبيق الآن'));
  var shown=0;
  (s.rows||[]).forEach(function(rowData){
    if(!rowData.title&&!rowData.value){return;}
    shown++;
    var row=el('div','listRow');
    var grow=el('div','grow');
    grow.appendChild(el('div','title',rowData.title));
    if(rowData.note){
      grow.appendChild(el('div','note',rowData.note));
    }
    row.appendChild(grow);
    if(rowData.value){
      row.appendChild(el('div','title',rowData.value));
    }
    main.appendChild(row);
  });
  if(!shown){
    main.appendChild(emptyNote('لا إعدادات معروضة الآن.'));
  }
  if(s.note){main.appendChild(emptyNote(s.note));}
}
var renderedKey='';
function renderContent(force){
  if(!content||!state){return;}
  renderDoors();
  var section=state.shared?state.shared.section:'today';
  var key=section+'|'+JSON.stringify(state.shared||{})+'|'+
    JSON.stringify(content[section]||null);
  // محتوى لم يتغير لا يعاد بناؤه: لا وميض ولا فقدان
  // بحث يكتب ولا فيديو يعمل يقطع مع كل تجديد دوري.
  if(!force&&key===renderedKey){return;}
  if(!force&&document.querySelector('main iframe')&&
      renderedKey.indexOf(section+'|')===0){
    return;
  }
  renderedKey=key;
  var main=document.getElementById('main');
  var active=document.activeElement;
  var focusId=active&&active.id?active.id:'';
  var focusValue=focusId?active.value:'';
  var sameSection=main.getAttribute('data-section')===section;
  var scrollY=sameSection?(window.scrollY||0):0;
  main.textContent='';
  main.setAttribute('data-section',section);
  if(section==='mushaf'){renderMushaf(main);}
  else if(section==='recitation'){renderRecitation(main);}
  else if(section==='lectures'){renderLectures(main);}
  else if(section==='adhkar'){renderAdhkar(main);}
  else if(section==='prayer'){renderPrayer(main);}
  else if(section==='names'){renderNames(main);}
  else if(section==='wird'){renderWird(main);}
  else if(section==='settings'){renderSettings(main);}
  else{renderToday(main);}
  main.appendChild(emptyNote(
    'واجهة حية من هاتفك على شبكة الواي فاي نفسها، '+
    'تتزامن لحظياً معه ومع كل شاشة متصلة.'));
  if(focusId){
    var restored=document.getElementById(focusId);
    if(restored){
      restored.value=focusValue;restored.focus();
      try{
        restored.setSelectionRange(focusValue.length,
          focusValue.length);
      }catch(e){}
    }
  }
  window.scrollTo(0,scrollY);
}
function fetchContent(){
  fetch('/content.json?k='+encodeURIComponent(token))
    .then(function(r){return r.json();})
    .then(function(data){content=data;renderContent(false);})
    .catch(function(){});
}
function apply(data){
  try{
    var next=JSON.parse(data);
    state=next;lastStateAt=Date.now();
    if(next.serverNowMs){
      clockOffset=next.serverNowMs-Date.now();
    }
    var conn=document.getElementById('conn');
    var connText='متصلة بالهاتف · تتزامن لحظياً';
    if(conn.textContent!==connText){conn.textContent=connText;}
    renderDoors();
    renderPlayer();
    var nextSharedKey=JSON.stringify(state.shared||{});
    if(state.contentVersion!==contentVersion){
      contentVersion=state.contentVersion;
      sharedKey=nextSharedKey;
      fetchContent();
    }else if(nextSharedKey!==sharedKey){
      sharedKey=nextSharedKey;
      renderContent(false);
    }
  }catch(e){}
}
function poll(){
  fetch('/state.json?k='+encodeURIComponent(token))
    .then(function(r){return r.text();}).then(apply).catch(function(){
      document.getElementById('conn').textContent=
        'انقطع الاتصال بالهاتف؛ تأكد أن الواجهة الحية تعمل '+
        'وأن الجهازين على الواي فاي نفسه.';
    });
}
if(window.EventSource){
  var source=new EventSource('/events?k='+encodeURIComponent(token));
  source.addEventListener('state',function(e){apply(e.data);});
  source.onerror=function(){poll();};
}else{
  poll();setInterval(poll,2000);
}
// حارس مزامنة: بث أحداث صامت على متصفح تلفاز لا يترك
// الشاشة على حالة قديمة؛ بلا حالة جديدة عشر ثوانٍ
// يجلب الحال مباشرة.
setInterval(function(){
  if(Date.now()-lastStateAt>10000){poll();}
},5000);
buildDoors();
renderDoors();
poll();
</script>
</body>
</html>
''';
