/// صفحة الواجهة الحية الكاملة لشاشة التلفاز أو هاتف آخر
/// في «هامش المصحف»: اليوم والمصحف والتلاوة والمحاضرات
/// والأذكار والمواقيت، تتزامن لحظياً مع الهاتف ببث أحداث
/// الخادم، وأزرارها تحكم راجع حقيقي: تشغيل التلاوة
/// والمحاضرة على مشغل الهاتف الواحد، وفتح الأقسام والسور
/// والأذكار على كل الشاشات المتصلة، وعدّ المسبحة المشتركة.
///
/// صوت المقطع نفسه يصل هذه الشاشة من خادم الهاتف المحلي
/// (/media برمز الاقتران) بعد ضغطة «الصوت على هذه الشاشة»
/// لأن المتصفحات تمنع الصوت التلقائي، ويتزامن موضعه
/// وسرعته وتشغيله مع الهاتف. فيديو المحاضرات يعرض بمشغل
/// يوتيوب الرسمي المضمن عند ضغط المستخدم وحده.
///
/// كل نص وارد من الهاتف يوضع بـtextContent وحده، فلا حقن
/// من عنوان مقطع أو محاضرة أبداً.
library;

/// صفحة الواجهة الحية الكاملة.
const String castingTvPage = r'''
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>هامش المصحف — الواجهة الحية</title>
<style>
*{box-sizing:border-box}
body{margin:0;min-height:100vh;background:#081711;color:#F5ECD7;
font-family:system-ui,"Segoe UI",sans-serif;padding:0 0 190px}
header{position:sticky;top:0;z-index:5;background:#0B2016;
border-bottom:2px solid #B59E6B;padding:14px 4vw}
.brand{font-size:clamp(22px,3vw,36px);font-weight:800;color:#DCC9A6}
.sub{font-size:clamp(14px,1.8vw,20px);color:#A7CAB7;margin-top:4px}
nav{display:flex;gap:10px;flex-wrap:wrap;margin-top:14px}
button{font:inherit;font-weight:700;cursor:pointer;border-radius:14px;
border:2px solid #B59E6B;background:#0E2419;color:#F5ECD7;
padding:12px 20px;min-height:56px;font-size:clamp(16px,2vw,24px)}
button:focus-visible,input:focus-visible,select:focus-visible{
outline:4px solid #DCC9A6;outline-offset:2px}
button.active{background:#1E5C3D;border-color:#1E5C3D}
button.primary{background:#1E5C3D;border-color:#1E5C3D}
button:disabled{opacity:.45;cursor:default}
main{padding:22px 4vw;max-width:1500px;margin:0 auto}
h1{font-size:clamp(34px,5vw,64px);margin:0 0 14px;line-height:1.3}
h2{font-size:clamp(24px,3.4vw,42px);margin:26px 0 12px;color:#DCC9A6}
p,.body{font-size:clamp(17px,2.2vw,26px);line-height:1.9;color:#EDE3CB}
.muted{color:#B9C9BC}
.card{background:#0E2419;border:1px solid #31543F;border-radius:18px;
padding:20px;margin:14px 0}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));
gap:12px}
.grid button{text-align:right;line-height:1.6}
.ayah{font-family:Georgia,"Traditional Arabic",serif;
font-size:clamp(26px,3.6vw,46px);line-height:2.1}
.ayah .no{color:#B59E6B;font-size:.62em}
.ayah.playing{background:#173D27;border-radius:14px;padding:6px 14px}
.dhikr{font-size:clamp(30px,4.4vw,58px);line-height:2;text-align:center}
.count{font-size:clamp(52px,8vw,110px);font-weight:800;text-align:center;
color:#DCC9A6}
input,select{font:inherit;font-size:clamp(16px,2vw,24px);padding:14px;
border-radius:14px;border:2px solid #B59E6B;background:#0E2419;color:#F5ECD7;
width:100%;margin:8px 0 16px}
.row{display:flex;gap:12px;flex-wrap:wrap;align-items:center}
.row>*{flex:0 1 auto}
.prayer{display:flex;justify-content:space-between;gap:16px;
font-size:clamp(22px,3vw,38px);padding:16px 20px;border-radius:16px;
background:#0E2419;border:1px solid #31543F;margin:10px 0}
.prayer.next{border-color:#B59E6B;background:#173D27}
#player{position:fixed;bottom:0;right:0;left:0;z-index:6;
background:#0B2016;border-top:2px solid #B59E6B;padding:12px 4vw}
#now{font-size:clamp(18px,2.4vw,30px);font-weight:800}
#status{color:#A7CAB7;font-size:clamp(14px,1.8vw,20px)}
.bar{height:12px;border-radius:999px;background:#1A3A28;overflow:hidden;
margin:10px 0 4px}
#fill{height:100%;width:0;background:#B59E6B}
.times{display:flex;justify-content:space-between;direction:ltr;color:#D3C7AF}
.controls{display:flex;gap:10px;flex-wrap:wrap;align-items:center;margin-top:8px}
.controls button{padding:10px 18px;min-height:52px}
#seek{flex:1 1 220px;width:auto;margin:0}
iframe{width:100%;aspect-ratio:16/9;border:0;border-radius:18px;background:#000}
.note{font-size:clamp(14px,1.7vw,19px);color:#B9C9BC;line-height:1.9}
a{color:#DCC9A6}
@media (max-width:700px){body{padding-bottom:250px}.grid{
grid-template-columns:repeat(auto-fill,minmax(160px,1fr))}}
</style>
</head>
<body>
<header>
<div class="brand">هامش المصحف — الواجهة الحية على شبكتك</div>
<div class="sub" id="conn">جارٍ الاتصال بالهاتف…</div>
<nav id="tabs" aria-label="أقسام الواجهة الحية"></nav>
<div class="row" style="margin-top:12px">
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
<div class="times"><span id="pos">0:00</span><span id="dur">0:00</span></div>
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
<audio id="tvAudio" preload="auto"></audio>
<script>
var token=new URLSearchParams(location.search).get('k')||'';
var state=null,content=null,contentVersion=-1;
var audioOn=false,audioTrackId='',seeking=false;
var reciterQuery='',lectureQuery='',selectedSheikhId='';
var sections=[['today','اليوم'],['mushaf','المصحف'],
['recitation','التلاوة'],['lectures','المحاضرات'],
['adhkar','الأذكار'],['prayer','المواقيت']];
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
function fmt(ms){
  if(!ms||ms<0){ms=0;}
  var s=Math.floor(ms/1000),h=Math.floor(s/3600),
      m=Math.floor((s%3600)/60),r=s%60;
  var mm=(h>0&&m<10?'0':'')+m,rr=(r<10?'0':'')+r;
  return (h>0?h+':':'')+mm+':'+rr;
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
function renderTabs(){
  var nav=document.getElementById('tabs');nav.textContent='';
  var current=state&&state.shared?state.shared.section:'today';
  sections.forEach(function(pair){
    var b=btn(pair[1],function(){
      cmd({action:'openSection',section:pair[0]});
    },pair[0]===current?'active':'');
    b.setAttribute('aria-current',pair[0]===current?'page':'false');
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
function renderToday(main){
  var t=content.today||{};
  sectionTitle(main,'اليوم');
  main.appendChild(el('p','',t.weekdayLabel||''));
  main.appendChild(el('p','muted',(t.hijriLabel||'')+
    (t.gregorianLabel?' · '+t.gregorianLabel:'')));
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
  var grid=el('div','grid');
  sections.slice(1).forEach(function(pair){
    grid.appendChild(btn('افتح '+pair[1],function(){
      cmd({action:'openSection',section:pair[0]});
    }));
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
    o.value=s.id;o.textContent=s.id+' — سورة '+s.name+
      ' ('+s.ayahCount+' آية)';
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
      var line=el('div','ayah'+(playing?' playing':''),a.text+' ');
      line.appendChild(el('span','no','﴿'+a.no+'﴾'));
      main.appendChild(line);
    });
  }
}
function renderRecitation(main){
  var r=content.recitation||{},shared=state.shared||{};
  sectionTitle(main,'التلاوة');
  main.appendChild(el('p','muted',
    'اختر قارئاً ثم سورة؛ تعمل على مشغل الهاتف ويصل صوتها هنا '+
    'إن فعلت صوت الشاشة.'));
  var search=document.createElement('input');
  search.type='search';search.placeholder='ابحث عن قارئ';
  search.value=reciterQuery;search.setAttribute('aria-label','بحث القراء');
  main.appendChild(search);
  var list=el('div','grid');main.appendChild(list);
  var surahBox=el('div','');main.appendChild(surahBox);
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
      var b=btn(no+' — سورة '+name,function(){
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
    }).slice(0,120);
    shown.forEach(function(reciter){
      list.appendChild(btn(reciter.name+'\n'+(reciter.riwayaLabel||''),
        function(){
          cmd({action:'openSection',section:'recitation',
            reciterId:reciter.id});
          drawSurahs(reciter);
        },reciter.id===shared.reciterId?'active':''));
    });
    if(!shown.length){list.appendChild(el('p','','لا قارئ بهذا البحث.'));}
  }
  search.addEventListener('input',function(){
    reciterQuery=this.value;drawList();
  });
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
  var search=document.createElement('input');
  search.type='search';search.placeholder='ابحث عن شيخ أو محاضرة';
  search.value=lectureQuery;search.setAttribute('aria-label','بحث المحاضرات');
  main.appendChild(search);
  var box=el('div','');main.appendChild(box);
  function draw(){
    box.textContent='';
    var q=lectureQuery.trim();
    (l.sheikhs||[]).forEach(function(sheikh){
      var lectures=(sheikh.lectures||[]).filter(function(x){
        return !q||sheikh.name.indexOf(q)>=0||x.title.indexOf(q)>=0;
      });
      if(!lectures.length){return;}
      if(q||sheikh.id===selectedSheikhId||
          lectures.some(function(x){return x.id===shared.lectureId;})){
        box.appendChild(el('h2','',sheikh.name));
        box.appendChild(el('p','muted',sheikh.tagline||''));
        lectures.forEach(function(lecture){
          var card=el('div','card');
          card.appendChild(el('p','',lecture.title));
          card.appendChild(el('p','muted',
            (lecture.kindLabel||'')+' · '+(lecture.sourceLabel||'')));
          card.appendChild(el('p','note',lecture.rightsNote||''));
          var row=el('div','row');lectureActions(lecture,row);
          card.appendChild(row);
          if(lecture.id===shared.lectureId&&l.episodes){
            if(l.episodesNote){
              card.appendChild(el('p','',l.episodesNote));
            }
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
      }else{
        box.appendChild(btn(sheikh.name+' — '+(sheikh.tagline||''),
          function(){selectedSheikhId=sheikh.id;draw();}));
      }
    });
  }
  search.addEventListener('input',function(){
    lectureQuery=this.value;draw();
  });
  if(!selectedSheikhId&&(l.sheikhs||[]).length){
    selectedSheikhId=l.sheikhs[0].id;
  }
  draw();
}
function renderAdhkar(main){
  var a=content.adhkar||{},shared=state.shared||{};
  sectionTitle(main,'الأذكار');
  var row=el('div','row');
  (a.categories||[]).forEach(function(cat){
    row.appendChild(btn(cat.name,function(){
      cmd({action:'openAdhkar',category:cat.id,index:0});
    },cat.id===shared.adhkarCategory?'active':''));
  });
  main.appendChild(row);
  var items=a.items||[];
  var index=Math.min(shared.adhkarIndex||0,Math.max(items.length-1,0));
  var item=items[index];
  if(item){
    var card=el('div','card');
    card.appendChild(el('p','muted',
      'الذكر '+(index+1)+' من '+items.length+' · يكرر '+item.repeatLabel));
    card.appendChild(el('div','dhikr',item.text));
    card.appendChild(el('div','count',''+(shared.adhkarCount||0)));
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
    var grid=el('div','grid');
    items.forEach(function(x,i){
      grid.appendChild(btn((i+1)+' — '+x.text.slice(0,60)+'…',function(){
        cmd({action:'openAdhkar',category:shared.adhkarCategory,index:i});
      },i===index?'active':''));
    });
    main.appendChild(grid);
  }else{
    main.appendChild(el('p','',a.note||'لا أذكار محملة الآن.'));
  }
}
function renderPrayer(main){
  var p=content.prayer||{};
  sectionTitle(main,'المواقيت');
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
    main.appendChild(el('p','',p.qiblaLabel));
  }
  tick();
}
function renderContent(){
  if(!content||!state){return;}
  renderTabs();
  var main=document.getElementById('main');
  main.textContent='';
  var section=state.shared?state.shared.section:'today';
  if(section==='mushaf'){renderMushaf(main);}
  else if(section==='recitation'){renderRecitation(main);}
  else if(section==='lectures'){renderLectures(main);}
  else if(section==='adhkar'){renderAdhkar(main);}
  else if(section==='prayer'){renderPrayer(main);}
  else{renderToday(main);}
  var note=el('p','note',
    'هذه واجهة حية على شبكة الواي فاي نفسها من هاتفك، ليست '+
    'Chromecast ولا AirPlay ولا مرآة شاشة. التحكم هنا يصل '+
    'مشغل الهاتف نفسه، والصوت يصلك منه عبر الشبكة المحلية.');
  main.appendChild(note);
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
    var oldSection=state&&state.shared?state.shared.section:null;
    var oldCount=state&&state.shared?state.shared.adhkarCount:null;
    state=next;
    document.getElementById('conn').textContent=
      'متصلة بالهاتف على شبكتك المحلية · تتزامن لحظياً';
    renderPlayer();
    if(state.contentVersion!==contentVersion){
      contentVersion=state.contentVersion;
      fetchContent();
    }else if(oldSection!==(state.shared||{}).section){
      renderContent();
    }else if(oldCount!==(state.shared||{}).adhkarCount&&
        (state.shared||{}).section==='adhkar'){
      renderContent();
    }else{
      renderTabs();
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
poll();
</script>
</body>
</html>
''';
