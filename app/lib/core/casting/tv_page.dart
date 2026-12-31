/// صفحة الواجهة الحية الكاملة لشاشة التلفاز أو هاتف آخر
/// في «هامش المصحف»: كل صفحات التطبيق التسع بهويته نفسها
/// (أخضر مسجدي وذهبي مطفي واسم بالرقعة ودوائر وأبواب
/// سفلية كما التطبيق): اليوم والمصحف والقراء والأذكار
/// وحصن المسلم كاملاً والمواقيت والقبلة والمحاضرات
/// وأسماء الله والأدعية والورد والختمة والإعدادات عرضاً.
///
/// تتزامن لحظياً مع الهاتف ببث أحداث الخادم: التنقل بين
/// الصفحات ومواضعها من الشاشة أو من الهاتف يظهر عند
/// الجميع، وأزرارها تحكم راجع حقيقي على مشغل الهاتف
/// الواحد. خطوط الهوية نفسها (رقعة وأميري وبليكس) تصل
/// الشاشة من خادم الهاتف المحلي برمز الاقتران، فلا خط
/// غريب ولا جلب من الإنترنت. صوت المقطع يصل بعد ضغطة
/// «الصوت على هذه الشاشة» لأن المتصفحات تمنع الصوت
/// التلقائي، وفيديو المحاضرات بمشغل يوتيوب الرسمي
/// المضمن عند ضغط المستخدم وحده.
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
--mosque:#A7CAB7;--btn:#1E5C3D;--line:#31543F}
body{margin:0;min-height:100vh;background:var(--bg);color:var(--ink);
font-family:HamishPlex,system-ui,"Segoe UI",sans-serif;
padding:0 0 320px;
background-image:radial-gradient(rgba(181,158,107,.07) 1.5px,transparent 1.6px);
background-size:44px 44px}
header{position:sticky;top:0;z-index:5;background:rgba(11,32,22,.97);
border-bottom:2px solid var(--goldb);padding:12px 4vw}
.brandRow{display:flex;align-items:center;gap:16px;flex-wrap:wrap}
.star{width:52px;height:52px;flex:0 0 auto;color:var(--goldb)}
.brand{font-family:HamishRuqaa,serif;font-size:clamp(30px,4.4vw,52px);
font-weight:700;color:var(--gold);line-height:1.5}
.sub{font-size:clamp(14px,1.8vw,20px);color:var(--mosque)}
.audioRow{display:flex;gap:12px;flex-wrap:wrap;align-items:center;margin-top:8px}
button{font:inherit;font-weight:700;cursor:pointer;border-radius:14px;
border:2px solid var(--goldb);background:var(--paper);color:var(--ink);
padding:12px 20px;min-height:56px;font-size:clamp(16px,2vw,24px)}
button:focus-visible,input:focus-visible,select:focus-visible{
outline:4px solid var(--gold);outline-offset:2px}
button.active{background:var(--btn);border-color:var(--btn)}
button.primary{background:var(--btn);border-color:var(--btn)}
button:disabled{opacity:.45;cursor:default}
main{padding:22px 4vw;max-width:1560px;margin:0 auto}
h1{font-family:HamishRuqaa,serif;font-size:clamp(36px,5vw,64px);
margin:0 0 14px;line-height:1.6;color:var(--gold);font-weight:700}
h2{font-size:clamp(24px,3.4vw,42px);margin:26px 0 12px;color:var(--gold)}
p,.body{font-size:clamp(17px,2.2vw,26px);line-height:1.9;color:#EDE3CB}
.muted{color:#B9C9BC}
.card{background:var(--card);border:1px solid var(--line);
border-radius:18px;padding:20px;margin:14px 0}
.hero{border:2px solid var(--goldb);background:linear-gradient(160deg,
#173D27,var(--paper));text-align:center;padding:28px 20px}
.hero .day{font-family:HamishRuqaa,serif;font-size:clamp(40px,6vw,76px);
color:var(--gold);line-height:1.6}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));
gap:12px}
.grid button{text-align:right;line-height:1.6}
.circles{display:grid;grid-template-columns:repeat(auto-fill,minmax(168px,1fr));
gap:14px}
.circleBtn{display:flex;flex-direction:column;align-items:center;gap:10px;
padding:18px 10px;border-radius:22px;text-align:center;line-height:1.6}
.medal{width:92px;height:92px;border-radius:50%;flex:0 0 auto;
border:2px solid var(--goldb);display:flex;align-items:center;
justify-content:center;text-align:center;padding:8px;
background:radial-gradient(circle at 50% 38%,#224631,var(--paper));
font-family:HamishRuqaa,serif;font-size:34px;color:var(--gold);line-height:1.4}
.medal.small{font-size:22px}
.circleBtn.active .medal{border-color:var(--gold);
box-shadow:0 0 0 6px rgba(220,201,166,.18)}
.ayah{font-family:HamishAmiri,Georgia,serif;
font-size:clamp(26px,3.6vw,46px);line-height:2.1}
.ayah .no{color:var(--goldb);font-size:.62em}
button.ayahBtn{display:block;width:100%;text-align:right;border:0;
background:transparent;padding:8px 14px;border-radius:14px;min-height:0}
button.ayahBtn.playing{background:var(--high)}
button.ayahBtn.selected{outline:2px solid var(--goldb)}
.dhikr{font-family:HamishAmiri,serif;
font-size:clamp(30px,4.4vw,58px);line-height:2;text-align:center}
.count{font-size:clamp(52px,8vw,110px);font-weight:800;text-align:center;
color:var(--gold)}
input,select{font:inherit;font-size:clamp(16px,2vw,24px);padding:14px;
border-radius:14px;border:2px solid var(--goldb);background:var(--paper);
color:var(--ink);width:100%;margin:8px 0 16px}
.row{display:flex;gap:12px;flex-wrap:wrap;align-items:center}
.prayer{display:flex;justify-content:space-between;gap:16px;
font-size:clamp(22px,3vw,38px);padding:16px 20px;border-radius:16px;
background:var(--paper);border:1px solid var(--line);margin:10px 0}
.prayer.next{border-color:var(--goldb);background:#173D27}
.progress{height:18px;border-radius:999px;background:var(--high);
overflow:hidden;margin:12px 0}
.progress>div{height:100%;background:var(--goldb);border-radius:999px}
.dots{display:flex;gap:8px;flex-wrap:wrap;margin:14px 0}
.dot{width:30px;height:30px;border-radius:50%;border:2px solid var(--goldb)}
.dot.on{background:var(--btn)}
.compassWrap{display:flex;gap:28px;flex-wrap:wrap;align-items:center}
.compass{position:relative;width:min(340px,80vw);aspect-ratio:1;
border-radius:50%;border:3px solid var(--goldb);flex:0 0 auto;
background:radial-gradient(circle,#173D27,var(--paper))}
.compass .north{position:absolute;top:10px;right:50%;
transform:translateX(50%);color:var(--gold);font-weight:800;
font-size:clamp(17px,2vw,24px)}
.needle{position:absolute;inset:0;transition:transform .6s ease}
.needle .shaft{position:absolute;bottom:50%;right:50%;width:6px;height:42%;
transform:translateX(50%);background:var(--gold);border-radius:999px}
.needle .kaaba{position:absolute;top:7%;right:50%;width:34px;height:34px;
transform:translateX(50%);background:#0B2016;border:3px solid var(--gold);
border-radius:6px}
#player{position:fixed;bottom:92px;right:0;left:0;z-index:6;
background:rgba(11,32,22,.98);border-top:2px solid var(--goldb);
padding:10px 4vw}
#now{font-size:clamp(18px,2.4vw,30px);font-weight:800}
#status{color:var(--mosque);font-size:clamp(14px,1.8vw,20px)}
.bar{height:12px;border-radius:999px;background:var(--high);
overflow:hidden;margin:8px 0 4px}
#fill{height:100%;width:0;background:var(--goldb)}
.times{display:flex;justify-content:space-between;color:var(--muted)}
.controls{display:flex;gap:10px;flex-wrap:wrap;align-items:center;margin-top:6px}
.controls button{padding:10px 18px;min-height:52px}
#seek{flex:1 1 220px;width:auto;margin:0}
#doors{position:fixed;bottom:0;right:0;left:0;z-index:7;height:92px;
background:#0B2016;border-top:2px solid var(--goldb);
display:flex;overflow-x:auto;overflow-y:hidden}
.door{flex:1 0 104px;border:0;border-radius:0;background:transparent;
display:flex;flex-direction:column;align-items:center;justify-content:center;
gap:2px;padding:6px 4px;min-height:92px;font-size:clamp(14px,1.6vw,20px);
color:var(--ink);position:relative}
.door svg{width:34px;height:34px;color:var(--mosque)}
.door .tick{position:absolute;top:0;width:44px;height:5px;
border-radius:999px;background:transparent}
.door.active{background:radial-gradient(circle at 50% 42%,
rgba(220,201,166,.22),transparent 68%)}
.door.active svg{color:var(--gold);transform:scale(1.25)}
.door.active .tick{background:var(--goldb)}
.door.active .doorLabel{font-weight:800;color:var(--gold)}
iframe{width:100%;aspect-ratio:16/9;border:0;border-radius:18px;background:#000}
.note{font-size:clamp(14px,1.7vw,19px);color:#B9C9BC;line-height:1.9}
a{color:var(--gold)}
@media (max-width:700px){body{padding-bottom:420px}
.grid{grid-template-columns:repeat(auto-fill,minmax(160px,1fr))}
.circles{grid-template-columns:repeat(auto-fill,minmax(128px,1fr))}
.medal{width:72px;height:72px;font-size:28px}
#player{bottom:84px}#doors{height:84px}.door{min-height:84px;flex-basis:92px}}
@media (prefers-reduced-motion:reduce){.needle{transition:none}}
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
</div>
<div class="audioRow">
<button type="button" id="audioToggle" class="primary">
الصوت على هذه الشاشة</button>
<label class="body">حجم صوت الشاشة
<input id="tvVolume" type="range" min="0" max="100" value="100"
style="width:180px;vertical-align:middle" aria-label="حجم صوت الشاشة"></label>
<span class="note" id="audioNote">الصوت يصلك من الهاتف عبر شبكتك
المحلية؛ اخفض صوت الهاتف إن سمعته من الجهتين.</span>
</div>
</header>
<main id="main"><p>جارٍ جلب محتوى الهاتف…</p></main>
<div id="player">
<div id="now">لا تلاوة تعمل الآن</div>
<div id="status"></div>
<div class="bar"><div id="fill"></div></div>
<div class="times"><span id="pos">٠:٠٠</span><span id="dur">٠:٠٠</span></div>
<div class="controls">
<button type="button" data-action="previous">السابق</button>
<button type="button" data-action="seekBack">رجوع ١٠ ثوانٍ</button>
<button type="button" id="play" class="primary"
data-action="togglePlayPause">تشغيل</button>
<button type="button" data-action="seekForward">تقدم ١٠ ثوانٍ</button>
<button type="button" data-action="next">التالي</button>
<input id="seek" type="range" min="0" max="1000" value="0"
aria-label="موضع التشغيل">
<button type="button" data-speed="0.75">٠٫٧٥×</button>
<button type="button" data-speed="1">١×</button>
<button type="button" data-speed="1.25">١٫٢٥×</button>
<button type="button" data-speed="1.5">١٫٥×</button>
<button type="button" data-speed="2">٢×</button>
</div>
</div>
<nav id="doors" aria-label="أبواب هامش المصحف"></nav>
<audio id="tvAudio" preload="auto"></audio>
<script>
var token=new URLSearchParams(location.search).get('k')||'';
var state=null,content=null,contentVersion=-1,sharedKey='';
var audioOn=false,audioTrackId='',seeking=false;
var reciterQuery='',lectureQuery='',namesQuery='',hisnQuery='';
var selectedSheikhId='',selectedNameId=0,hisnOpen=false;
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
  [['HamishRuqaa','ruqaa.ttf'],['HamishAmiri','amiri.ttf'],
   ['HamishPlex','plex.ttf']].forEach(function(pair){
    try{
      var face=new FontFace(pair[0],
        'url(/fonts/'+pair[1]+'?k='+encodeURIComponent(token)+')');
      face.load().then(function(loaded){
        document.fonts.add(loaded);
      }).catch(function(){});
    }catch(e){}
  });
}
loadFonts();
function el(tag,cls,text){
  var node=document.createElement(tag);
  if(cls){node.className=cls;}
  if(text!=null){node.textContent=text;}
  return node;
}
function btn(label,fn,cls){
  var b=el('button',cls||'',label);b.type='button';
  b.addEventListener('click',fn);return b;
}
function cmd(payload){
  fetch('/control?k='+encodeURIComponent(token),{
    method:'POST',headers:{'Content-Type':'application/json'},
    body:JSON.stringify(payload)
  }).then(function(){setTimeout(poll,250);}).catch(function(){});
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
    pos=pos+(Date.now()-state.updatedAtMs)*(state.speed||1);
  }
  var dur=state.durationMs||0;
  if(dur>0&&pos>dur){pos=dur;}
  return pos;
}
function renderDoors(){
  var nav=document.getElementById('doors');nav.textContent='';
  var current=state&&state.shared?state.shared.section:'today';
  sections.forEach(function(pair){
    var b=el('button','door'+(pair[0]===current?' active':''));
    b.type='button';
    b.setAttribute('aria-current',pair[0]===current?'page':'false');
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
}
function renderPlayer(){
  if(!state){return;}
  document.getElementById('now').textContent=
    (state.surahAyah||state.title||'')+
    (state.reciter?' — '+state.reciter:'');
  document.getElementById('status').textContent=state.statusLabel||'';
  document.getElementById('play').textContent=
    state.playing?'إيقاف مؤقت':'تشغيل';
  tick();
  syncAudio();
}
function tick(){
  if(!state){return;}
  var pos=livePos(),dur=state.durationMs||0;
  document.getElementById('pos').textContent=fmt(pos);
  document.getElementById('dur').textContent=fmt(dur);
  document.getElementById('fill').style.width=
    (dur>0?(100*pos/dur):0)+'%';
  if(!seeking){
    document.getElementById('seek').value=
      dur>0?Math.round(1000*pos/dur):0;
  }
  var cd=document.getElementById('countdown');
  if(cd&&content&&content.prayer&&content.prayer.next){
    var left=content.prayer.next.atMs-Date.now();
    cd.textContent=left>0?('متبقٍ على '+content.prayer.next.name+
      ': '+fmt(left)):'حان وقت '+content.prayer.next.name;
  }
}
setInterval(tick,500);
function syncAudio(){
  var audio=document.getElementById('tvAudio');
  var note=document.getElementById('audioNote');
  if(!audioOn||!state){return;}
  if(!state.audioAvailable||!state.trackId){
    if(!audio.paused){audio.pause();}
    note.textContent='لا مقطع يعمل الآن؛ شغل تلاوة أو محاضرة '+
      'وسيصل صوتها إلى هذه الشاشة.';
    return;
  }
  if(audioTrackId!==state.trackId){
    audioTrackId=state.trackId;
    audio.src='/media?k='+encodeURIComponent(token)+
      '&track='+encodeURIComponent(state.trackId);
    audio.load();
  }
  audio.playbackRate=state.speed||1;
  var desired=((state.clipStartMs||0)+livePos())/1000;
  if(audio.readyState>=1&&Math.abs(audio.currentTime-desired)>2.5){
    try{audio.currentTime=desired;}catch(e){}
  }
  if(state.playing){
    var p=audio.play();
    if(p&&p.catch){p.catch(function(){
      note.textContent='اضغط «الصوت على هذه الشاشة» مرة أخرى '+
        'ليسمح المتصفح بالصوت.';
    });}
  }else if(!audio.paused){
    audio.pause();
  }
}
document.getElementById('audioToggle').addEventListener('click',function(){
  audioOn=!audioOn;
  this.textContent=audioOn?'إيقاف صوت هذه الشاشة':'الصوت على هذه الشاشة';
  this.className=audioOn?'active':'primary';
  var audio=document.getElementById('tvAudio');
  if(!audioOn){audio.pause();audioTrackId='';audio.removeAttribute('src');}
  else{syncAudio();}
});
document.getElementById('tvVolume').addEventListener('input',function(){
  document.getElementById('tvAudio').volume=this.value/100;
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
    cmd({action:'setSpeed',value:parseFloat(this.getAttribute('data-speed'))});
  });
}
var seek=document.getElementById('seek');
seek.addEventListener('input',function(){seeking=true;});
seek.addEventListener('change',function(){
  seeking=false;
  if(state&&state.durationMs>0){
    cmd({action:'seekTo',value:Math.round(this.value/1000*state.durationMs)});
  }
});
document.addEventListener('keydown',function(e){
  var tag=(e.target&&e.target.tagName)||'';
  if(tag==='INPUT'||tag==='SELECT'||tag==='TEXTAREA'){return;}
  if(e.code==='Space'&&tag!=='BUTTON'){
    e.preventDefault();cmd({action:'togglePlayPause'});
  }
});
function sectionTitle(main,text){main.appendChild(el('h1','',text));}
function circleBtn(medalText,label,sub,fn,active,smallMedal){
  var b=el('button','circleBtn'+(active?' active':''));
  b.type='button';
  b.appendChild(el('span','medal'+(smallMedal?' small':''),medalText));
  b.appendChild(el('span','',label));
  if(sub){b.appendChild(el('span','note',sub));}
  b.addEventListener('click',fn);
  return b;
}
function searchBox(placeholder,label,value,onInput){
  var search=document.createElement('input');
  search.type='search';search.placeholder=placeholder;
  search.value=value;search.setAttribute('aria-label',label);
  search.addEventListener('input',function(){onInput(this.value);});
  return search;
}
function renderToday(main){
  var t=content.today||{};
  var hero=el('div','card hero');
  hero.appendChild(el('div','day',t.weekdayLabel||'اليوم'));
  hero.appendChild(el('p','muted',(t.hijriLabel||'')+
    (t.gregorianLabel?' · '+t.gregorianLabel:'')));
  main.appendChild(hero);
  if(t.ayahOfDay){
    var card=el('div','card');
    card.appendChild(el('h2','','آية اليوم'));
    card.appendChild(el('p','muted',t.ayahOfDay.refLabel||''));
    card.appendChild(el('div','ayah',t.ayahOfDay.text||''));
    main.appendChild(card);
  }
  if(t.nextPrayer){
    var pc=el('div','card');
    pc.appendChild(el('h2','','الصلاة القادمة'));
    pc.appendChild(el('p','',t.nextPrayer.name+' — '+t.nextPrayer.clock));
    var cd=el('p','');cd.id='countdown';pc.appendChild(cd);
    main.appendChild(pc);
  }
  if(t.dhikrOfTime){
    var dc=el('div','card');
    dc.appendChild(el('h2','',t.dhikrOfTime.title||'ذكر الوقت'));
    dc.appendChild(el('div','dhikr',t.dhikrOfTime.text||''));
    dc.appendChild(el('p','muted',t.dhikrOfTime.sourceLine||''));
    main.appendChild(dc);
  }
  main.appendChild(el('h2','','أبواب هامش المصحف'));
  var grid=el('div','circles');
  sections.slice(1).forEach(function(pair){
    grid.appendChild(circleBtn(pair[1].charAt(0),pair[1],'',function(){
      cmd({action:'openSection',section:pair[0]});
    },false,false));
  });
  main.appendChild(grid);
}
function renderMushaf(main){
  var m=content.mushaf||{},shared=state.shared||{};
  sectionTitle(main,'المصحف');
  if(m.note){main.appendChild(el('p','',m.note));}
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
    if(shared.surah>1){cmd({action:'openSurah',surah:shared.surah-1,ayah:1});}
  }));
  row.appendChild(btn('السورة التالية',function(){
    if(shared.surah<114){cmd({action:'openSurah',surah:shared.surah+1,ayah:1});}
  }));
  main.appendChild(row);
  if(m.selected){
    main.appendChild(el('h2','','سورة '+m.selected.name));
    main.appendChild(el('p','muted',m.selected.metaLabel||''));
    (m.selected.ayahs||[]).forEach(function(a){
      var playing=state.surahNumber===m.selected.id&&
        state.ayahNumber===a.no&&state.playing;
      var line=el('button','ayah ayahBtn'+(playing?' playing':'')+
        (a.no===shared.ayah?' selected':''));
      line.type='button';
      line.appendChild(document.createTextNode(a.text+' '));
      line.appendChild(el('span','no','﴿'+toAr(a.no)+'﴾'));
      line.addEventListener('click',function(){
        cmd({action:'openSurah',surah:m.selected.id,ayah:a.no});
      });
      main.appendChild(line);
    });
  }
}
function renderRecitation(main){
  var r=content.recitation||{},shared=state.shared||{};
  sectionTitle(main,'القراء والتلاوة');
  main.appendChild(el('p','muted',
    'اختر قارئاً ثم سورة؛ تعمل على مشغل الهاتف ويصل صوتها هنا '+
    'إن فعلت صوت الشاشة.'));
  var list=el('div','circles');
  var surahBox=el('div','');
  function drawSurahs(reciter){
    surahBox.textContent='';
    if(!reciter){return;}
    surahBox.appendChild(el('h2','','سور '+reciter.name));
    surahBox.appendChild(el('p','muted',reciter.riwayaLabel||''));
    var grid=el('div','grid');
    (r.surahNames||[]).forEach(function(name,idx){
      var no=idx+1;
      var playable=reciter.playableAll||
        (reciter.playableSurahs||[]).indexOf(no)>=0;
      var b=btn(toAr(no)+' — سورة '+name,function(){
        cmd({action:'playRecitation',reciterId:reciter.id,surah:no});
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
        },reciter.id===shared.reciterId,false));
    });
    if(!shown.length){list.appendChild(el('p','','لا قارئ بهذا البحث.'));}
  }
  main.appendChild(searchBox('ابحث عن قارئ','بحث القراء',reciterQuery,
    function(value){reciterQuery=value;drawList();}));
  main.appendChild(list);
  main.appendChild(surahBox);
  drawList();
  var selected=(r.reciters||[]).filter(function(x){
    return x.id===shared.reciterId;
  })[0]||(r.reciters||[])[0];
  drawSurahs(selected);
}
function lectureActions(lecture,box){
  if(lecture.kind==='audio'){
    box.appendChild(btn('شغل المحاضرة صوتاً',function(){
      cmd({action:'playLecture',lectureId:lecture.id});
    },'primary'));
  }else if(lecture.kind==='video'&&lecture.youtubeId){
    box.appendChild(btn('شغل الفيديو هنا بمشغل يوتيوب الرسمي',function(){
      showYoutube(box,'https://www.youtube-nocookie.com/embed/'+
        encodeURIComponent(lecture.youtubeId)+'?autoplay=1&rel=0');
    },'primary'));
  }else if(lecture.kind==='playlist'&&lecture.playlistId){
    box.appendChild(btn('شغل القائمة هنا بمشغل يوتيوب الرسمي',function(){
      showYoutube(box,'https://www.youtube-nocookie.com/embed/videoseries'+
        '?list='+encodeURIComponent(lecture.playlistId)+'&autoplay=1&rel=0');
    },'primary'));
  }else if(lecture.kind==='podcastFeed'||lecture.kind==='youtubeFeed'){
    box.appendChild(btn('اعرض الحلقات الحية من المصدر',function(){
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
}
function renderLectures(main){
  var l=content.lectures||{},shared=state.shared||{};
  sectionTitle(main,'المحاضرات');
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
      sheikhGrid.appendChild(circleBtn(sheikh.name.charAt(0),sheikh.name,
        sheikh.tagline||'',function(){
          selectedSheikhId=sheikh.id;drawSheikhs();drawLectures();
        },sheikh.id===selectedSheikhId,false));
    });
    if(!sheikhGrid.children.length){
      sheikhGrid.appendChild(el('p','','لا شيخ أو محاضرة بهذا البحث.'));
    }
  }
  function drawLectures(){
    box.textContent='';
    var q=lectureQuery.trim();
    var sheikh=(l.sheikhs||[]).filter(function(x){
      return x.id===selectedSheikhId;
    })[0];
    if(!sheikh){return;}
    box.appendChild(el('h2','',sheikh.name));
    box.appendChild(el('p','muted',sheikh.tagline||''));
    (sheikh.lectures||[]).forEach(function(lecture){
      if(q&&sheikh.name.indexOf(q)<0&&lecture.title.indexOf(q)<0){return;}
      var card=el('div','card');
      card.appendChild(el('p','',lecture.title));
      card.appendChild(el('p','muted',
        (lecture.kindLabel||'')+' · '+(lecture.sourceLabel||'')));
      card.appendChild(el('p','note',lecture.rightsNote||''));
      var row=el('div','row');lectureActions(lecture,row);
      card.appendChild(row);
      if(lecture.id===shared.lectureId&&l.episodes){
        if(l.episodesNote){card.appendChild(el('p','',l.episodesNote));}
        (l.episodes||[]).forEach(function(ep){
          var epCard=el('div','card');
          epCard.appendChild(el('p','',ep.title));
          epCard.appendChild(el('p','muted',
            [ep.durationLabel,ep.publishedLabel].filter(Boolean).join(' · ')));
          if(ep.videoId){
            epCard.appendChild(btn('شغل الفيديو هنا',function(){
              showYoutube(epCard,
                'https://www.youtube-nocookie.com/embed/'+
                encodeURIComponent(ep.videoId)+'?autoplay=1&rel=0');
            },'primary'));
          }else{
            epCard.appendChild(btn('شغل الحلقة صوتاً',function(){
              cmd({action:'playEpisode',lectureId:lecture.id,
                episodeId:ep.id});
            },'primary'));
          }
          card.appendChild(epCard);
        });
      }
      box.appendChild(card);
    });
  }
  main.appendChild(searchBox('ابحث عن شيخ أو محاضرة','بحث المحاضرات',
    lectureQuery,function(value){
      lectureQuery=value;drawSheikhs();drawLectures();
    }));
  main.appendChild(sheikhGrid);
  main.appendChild(box);
  if(!selectedSheikhId&&(l.sheikhs||[]).length){
    var owner=(l.sheikhs||[]).filter(function(sheikh){
      return (sheikh.lectures||[]).some(function(x){
        return x.id===shared.lectureId;
      });
    })[0];
    selectedSheikhId=(owner||l.sheikhs[0]).id;
  }
  drawSheikhs();
  drawLectures();
}
function renderAdhkar(main){
  var a=content.adhkar||{},shared=state.shared||{};
  sectionTitle(main,'الأذكار');
  var modeRow=el('div','row');
  var inHisn=hisnOpen||(shared.hisnChapter||-1)>=0;
  modeRow.appendChild(btn('الأذكار اليومية',function(){
    hisnOpen=false;
    if((shared.hisnChapter||-1)>=0){cmd({action:'openHisn',index:0});}
    else{renderContent();}
  },inHisn?'':'active'));
  modeRow.appendChild(btn('حصن المسلم كاملاً',function(){
    hisnOpen=true;renderContent();
  },inHisn?'active':''));
  main.appendChild(modeRow);
  if(inHisn){renderHisn(main,a,shared);return;}
  var grid=el('div','circles');
  (a.categories||[]).forEach(function(cat){
    grid.appendChild(circleBtn(cat.name.charAt(0),cat.name,'',function(){
      cmd({action:'openAdhkar',category:cat.id,index:0});
    },cat.id===shared.adhkarCategory,false));
  });
  main.appendChild(grid);
  var items=a.items||[];
  var index=Math.min(shared.adhkarIndex||0,Math.max(items.length-1,0));
  var item=items[index];
  if(item){
    var card=el('div','card');
    card.appendChild(el('p','muted',
      'الذكر '+toAr(index+1)+' من '+toAr(items.length)+
      ' · يكرر '+item.repeatLabel));
    card.appendChild(el('div','dhikr',item.text));
    card.appendChild(el('div','count',toAr(shared.adhkarCount||0)));
    var controls=el('div','row');
    controls.style.justifyContent='center';
    controls.appendChild(btn('سبح',function(){
      cmd({action:'countDhikr'});
    },'primary'));
    controls.appendChild(btn('تصفير',function(){
      cmd({action:'resetDhikr'});
    }));
    controls.appendChild(btn('الذكر السابق',function(){
      if(index>0){cmd({action:'openAdhkar',
        category:shared.adhkarCategory,index:index-1});}
    }));
    controls.appendChild(btn('الذكر التالي',function(){
      if(index<items.length-1){cmd({action:'openAdhkar',
        category:shared.adhkarCategory,index:index+1});}
    }));
    card.appendChild(controls);
    card.appendChild(el('p','muted',item.sourceLine||''));
    main.appendChild(card);
    var list=el('div','grid');
    items.forEach(function(x,i){
      list.appendChild(btn(toAr(i+1)+' — '+x.text.slice(0,60)+'…',function(){
        cmd({action:'openAdhkar',category:shared.adhkarCategory,index:i});
      },i===index?'active':''));
    });
    main.appendChild(list);
  }else{
    main.appendChild(el('p','',a.note||'لا أذكار محملة الآن.'));
  }
}
function renderHisn(main,a,shared){
  main.appendChild(el('h2','','حصن المسلم كاملاً'));
  main.appendChild(el('p','muted',a.hisnAttribution||''));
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
      grid.appendChild(el('p','','لا باب بهذا الاسم في حصن المسلم.'));
    }
  }
  main.appendChild(searchBox('ابحث في أبواب حصن المسلم',
    'بحث حصن المسلم',hisnQuery,function(value){
      hisnQuery=value;drawChapters();
    }));
  main.appendChild(grid);
  drawChapters();
}
function renderNames(main){
  var n=content.names||{},shared=state.shared||{};
  sectionTitle(main,'أسماء الله الحسنى والأدعية');
  if(n.note&&!n.categories){
    main.appendChild(el('p','',n.note));return;
  }
  var row=el('div','row');
  (n.categories||[]).forEach(function(cat){
    row.appendChild(btn(cat.name,function(){
      selectedNameId=0;
      cmd({action:'openNames',category:cat.id});
    },cat.id===(shared.namesCategory||'names')?'active':''));
  });
  main.appendChild(row);
  var detail=el('div','');
  var box=el('div','');
  function draw(){
    box.textContent='';
    var q=namesQuery.trim();
    if(n.names){
      var grid=el('div','circles');
      n.names.forEach(function(name){
        if(q&&name.name.indexOf(q)<0&&name.meaning.indexOf(q)<0){return;}
        grid.appendChild(circleBtn(name.name,toAr(name.id),
          '',function(){
            selectedNameId=name.id;drawDetail(name);
            detail.scrollIntoView({behavior:'smooth',block:'start'});
          },name.id===selectedNameId,true));
      });
      if(!grid.children.length){
        grid.appendChild(el('p','','لا اسم بهذا البحث.'));
      }
      box.appendChild(grid);
    }else{
      (n.duas||[]).forEach(function(dua){
        if(q&&dua.title.indexOf(q)<0&&dua.text.indexOf(q)<0){return;}
        var card=el('div','card');
        card.appendChild(el('h2','',dua.title));
        card.appendChild(el('div','dhikr',dua.text));
        card.appendChild(el('p','muted',
          dua.source+' · '+dua.grade+' · يكرر '+dua.repeatLabel));
        box.appendChild(card);
      });
      if(!box.children.length){
        box.appendChild(el('p','','لا نص بهذا البحث.'));
      }
    }
  }
  function drawDetail(name){
    detail.textContent='';
    var card=el('div','card hero');
    card.appendChild(el('div','day',name.name));
    card.appendChild(el('p','',name.meaning));
    card.appendChild(el('p','muted',name.source+' · '+name.grade));
    detail.appendChild(card);
  }
  main.appendChild(searchBox('ابحث في الأسماء والأدعية','بحث الأسماء',
    namesQuery,function(value){namesQuery=value;draw();}));
  main.appendChild(detail);
  main.appendChild(box);
  draw();
  if(n.note){main.appendChild(el('p','note',n.note));}
  (n.attribution||[]).forEach(function(note){
    var card=el('div','card');
    card.appendChild(el('h2','',note.title));
    card.appendChild(el('p','note',note.text));
    main.appendChild(card);
  });
}
function renderPrayer(main){
  var p=content.prayer||{};
  sectionTitle(main,'المواقيت والقبلة');
  if(p.note){main.appendChild(el('p','',p.note));}
  main.appendChild(el('p','muted',(p.cityLabel||'')+
    (p.methodLabel?' · '+p.methodLabel:'')));
  if(p.next){
    var cd=el('h2','');cd.id='countdown';main.appendChild(cd);
  }
  (p.entries||[]).forEach(function(entry){
    var row=el('div','prayer'+(p.next&&entry.name===p.next.name&&
      entry.atMs===p.next.atMs?' next':''));
    row.appendChild(el('span','',entry.name));
    row.appendChild(el('span','',entry.clock));
    main.appendChild(row);
  });
  if(p.qiblaLabel){
    main.appendChild(el('h2','','اتجاه القبلة'));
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
    info.appendChild(el('p','note',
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
  sectionTitle(main,'الورد والختمة');
  if(w.note&&!w.goalLabel){main.appendChild(el('p','',w.note));return;}
  var card=el('div','card');
  card.appendChild(el('h2','','ورد اليوم'));
  card.appendChild(el('p','',w.doneLabel||''));
  card.appendChild(progressBar(w.goal>0?w.done/w.goal:0));
  card.appendChild(el('p','muted',w.goalLabel||''));
  card.appendChild(el('p','',w.positionLabel||''));
  card.appendChild(el('p','muted',w.completionsLabel||''));
  main.appendChild(card);
  var presenceCard=el('div','card');
  presenceCard.appendChild(el('h2','','الحضور'));
  presenceCard.appendChild(el('p','',w.presenceLabel||''));
  var dots=el('div','dots');
  (w.presence||[]).forEach(function(present){
    dots.appendChild(el('span','dot'+(present?' on':'')));
  });
  presenceCard.appendChild(dots);
  presenceCard.appendChild(el('p','note',
    'كل دائرة يوم من آخر ثمانية وعشرين يوماً، والممتلئة '+
    'يوم حضرت فيه بشيء من القرآن.'));
  main.appendChild(presenceCard);
  var khatma=el('div','card');
  khatma.appendChild(el('h2','','الختمة'));
  khatma.appendChild(el('p','',w.khatmaLabel||''));
  khatma.appendChild(progressBar(w.khatmaProgress||0));
  khatma.appendChild(el('p','',w.khatmaPositionLabel||''));
  khatma.appendChild(el('p','muted',w.khatmaDailyLabel||''));
  khatma.appendChild(el('p','muted',w.khatmaCompletedLabel||''));
  main.appendChild(khatma);
  if((w.hifz||[]).length){
    main.appendChild(el('h2','','الحفظ'));
    w.hifz.forEach(function(item){
      var itemCard=el('div','card');
      itemCard.appendChild(el('p','',item.label));
      itemCard.appendChild(el('p','muted',
        item.masteryLabel+' · '+item.reviewLabel));
      main.appendChild(itemCard);
    });
  }
  if(w.note){main.appendChild(el('p','note',w.note));}
}
function renderSettings(main){
  var s=content.settings||{};
  sectionTitle(main,'الإعدادات');
  (s.rows||[]).forEach(function(rowData){
    var card=el('div','card');
    card.appendChild(el('h2','',rowData.title));
    card.appendChild(el('p','',rowData.value));
    card.appendChild(el('p','muted',rowData.note||''));
    main.appendChild(card);
  });
  if(s.note){main.appendChild(el('p','note',s.note));}
}
function renderContent(){
  if(!content||!state){return;}
  renderDoors();
  var main=document.getElementById('main');
  var scrollY=window.scrollY||0;
  main.textContent='';
  var section=state.shared?state.shared.section:'today';
  if(section==='mushaf'){renderMushaf(main);}
  else if(section==='recitation'){renderRecitation(main);}
  else if(section==='lectures'){renderLectures(main);}
  else if(section==='adhkar'){renderAdhkar(main);}
  else if(section==='prayer'){renderPrayer(main);}
  else if(section==='names'){renderNames(main);}
  else if(section==='wird'){renderWird(main);}
  else if(section==='settings'){renderSettings(main);}
  else{renderToday(main);}
  var note=el('p','note',
    'هذه واجهة حية على شبكة الواي فاي نفسها من هاتفك، ليست '+
    'Chromecast ولا AirPlay ولا مرآة شاشة. التنقل والتحكم '+
    'هنا يصلان هاتفك نفسه ويتزامنان مع كل شاشة متصلة، '+
    'والصوت يصلك منه عبر الشبكة المحلية.');
  main.appendChild(note);
  if(scrollY>0){window.scrollTo(0,scrollY);}
}
function fetchContent(){
  fetch('/content.json?k='+encodeURIComponent(token))
    .then(function(r){return r.json();})
    .then(function(data){content=data;renderContent();})
    .catch(function(){});
}
function apply(data){
  try{
    var next=JSON.parse(data);
    state=next;
    document.getElementById('conn').textContent=
      'متصلة بالهاتف على شبكتك المحلية · تتزامن لحظياً';
    renderPlayer();
    var nextSharedKey=JSON.stringify(state.shared||{});
    if(state.contentVersion!==contentVersion){
      contentVersion=state.contentVersion;
      sharedKey=nextSharedKey;
      fetchContent();
    }else if(nextSharedKey!==sharedKey){
      sharedKey=nextSharedKey;
      renderContent();
    }else{
      renderDoors();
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
renderDoors();
poll();
</script>
</body>
</html>
''';
