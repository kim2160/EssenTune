"""Bundle the native T22 screenshots into one offline, read-only preview."""
import base64
import csv
import json
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
DEST = HERE.parent / "dist" / "EssenTune-Preview.html"
THEMES = ["Pulse", "Swiss", "Apex", "Orbit", "Terrain", "Blueprint", "Sorbet",
          "Alloy", "Dusk", "Black Dial", "Hot Pink", "V-Fin", "Brick", "Violet Sync"]
PAGES = ["홈", "Status", "Profiles", "Rates", "Tuning", "VTX", "OSD", "PIDs",
         "Filters", "Back up · 백업 슬롯", "Restore · 복구 슬롯", "외관 설정", "ARMED · 비행",
         "PIDs · Control", "PIDs · TPA", "Custom 1 · 저장 확인", "Custom 2 · 저장 확인",
         "Custom 3 · 저장 확인"]
RATE_TYPES = ["Betaflight", "RaceFlight", "KISS", "Actual", "Quick"]
# The simulator starts on Actual. Tapping the active option does not open a dialog.
DETAILS = {"rate-type": "Rates · Rate type",
           **{f"rate-{i}": f"Rates · {name} 변경 확인"
              for i, name in enumerate(RATE_TYPES) if name != "Actual"},
           "osd-position": "OSD · 위치 편집"}
MORE = {"more": "추가 설정", "m11-1": "GPS Rescue · Return", "m11-2": "GPS Rescue · Approach",
        "m11-3": "GPS Rescue · Throttle", "m11-4": "GPS Rescue · Read only",
        "m12-1": "GPS PIDs · Throttle", "m12-2": "GPS PIDs · Velocity",
        "m13-1": "Battery", "m14-1": "Failsafe · Stage 2", "m14-2": "Failsafe · Landing",
        "m15-1": "Receiver · Sticks", "m15-2": "Receiver · Smoothing"}
DEMOS = {"demo-home": "데모 · Nova 5", "demo-more": "데모 · 추가 설정",
         "demo-battery": "데모 · VBAT Scale", "demo-exit": "데모 · 종료 확인"}
EXAMPLES = {"orig": "Return Orig · 원래 값 비교", "edit": "PID 값 편집", "review-orig": "Change Review · 저장 전 확인",
            "rates-edit": "회전 속도", "throttle": "스로틀", "tuning-edit": "슬라이더",
            "filter-edit": "필터 선택", "osd-edit": "OSD 표시", "vtx-edit": "VTX 채널",
            "profile-edit": "프로필", "backup": "첫 수동 백업", "replace": "Custom 1 덮어쓰기",
            "restore-slots": "복구 슬롯 예시", "restore": "Original 복구 확인",
            "restore-previous": "Previous 복구 확인", "restore-custom1": "Custom 1 복구 확인",
            "lost": "연결 끊김"}
ERRORS = {"err-sd": "SD 자동 백업 실패", "err-uid": "연결 기체 변경",
          "err-timeout": "MSP 응답 시간 초과", "err-write": "FC 저장 결과 미확인",
          "err-interrupted": "FC 저장 중단", "err-input": "D min > D max 입력 오류",
          "err-locked": "설정 변경 잠금"}


def image(name):
    path = OUT / f"acro-{name}.png"
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", data[16:24]) != (480, 320):
        raise ValueError(f"Expected a native 480x320 PNG at {path}")
    return "data:image/png;base64," + base64.b64encode(data).decode("ascii")


def bundle():
    boxes = [[None] * 13 for _ in THEMES]
    with (OUT / "hits.csv").open(newline="") as f:
        for row in csv.reader(f):
            theme, i, x, y, w, h = map(int, row)
            if not (1 <= theme <= 14 and 0 <= i <= 12 and not boxes[theme-1][i]
                    and 0 <= x < x+w <= 480 and 0 <= y < y+h <= 320):
                raise ValueError(f"Invalid tap target {row}")
            boxes[theme-1][i] = [x, y, w, h]
    if any(None in row for row in boxes):
        raise ValueError("Incomplete hits.csv")
    screens = []
    extras = {**EXAMPLES, **ERRORS}
    for n in range(1, len(THEMES) + 1):
        names = [f"theme{n}", *(f"t{n}-m{i}" for i in range(1, 11)),
                 f"t{n}-design", f"t{n}-armed", f"t{n}-pid2", f"t{n}-pid3",
                 *(f"t{n}-custom{i}" for i in range(1, 4)),
                 *(f"t{n}-{name}" for name in DETAILS),
                 *(f"t{n}-{name}" for name in MORE),
                 *(f"t{n}-{name}" for name in DEMOS),
                 *(f"t{n}-{name}" for name in extras)]
        screens.append([image(name) for name in names])
    pages = PAGES + list(DETAILS.values()) + list(MORE.values()) + list(DEMOS.values())
    return dict(themes=THEMES, pages=pages, secondHome=len(PAGES)+len(DETAILS),
                demoHome=len(pages)-len(DEMOS),
                rateTypes=RATE_TYPES, details={name: i for i, name in enumerate(DETAILS, len(PAGES))},
                examples=list(extras.values()),
                errorStart=len(EXAMPLES), examplePages={name: i for i, name in enumerate(extras, len(pages))},
                boxes=boxes, screens=screens)


HTML = r"""<!doctype html>
<html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>EssenTune · T22 화면 미리보기</title>
<style>
*{box-sizing:border-box}
:root{color-scheme:dark;--pink:#ff85bd;--line:#303036;--soft:#aaaab6}
body{margin:0;background:#111114;color:#faf9fb;font:14px/1.5 system-ui,"Malgun Gothic",sans-serif;word-break:keep-all}
main{width:min(1320px,95%);margin:0 auto;padding:24px 0}
header,.bar,.group,.caption{display:flex;align-items:center;gap:8px}
header,.bar,.caption{justify-content:space-between}
header{padding-bottom:18px;margin-bottom:22px;border-bottom:1px solid var(--line)}
h1,h2,p{margin:0}
h1{font-size:22px;letter-spacing:-.8px;font-weight:800}
h1 span{font-weight:450;color:var(--pink)}
h2,.meta,kbd,.idx{font:600 12px/1.4 ui-monospace,Consolas,monospace;letter-spacing:.06em;color:var(--soft)}
.meta{font-size:11px}
.logo{display:grid;place-items:center;flex:none;width:36px;height:36px;background:var(--pink);color:#180815;font:900 18px/1 Arial,sans-serif;letter-spacing:-1px;margin-right:4px}
.layout{display:grid;grid-template-columns:minmax(0,1fr) 328px;gap:clamp(20px,3vw,40px)}
button,select{cursor:pointer;border:1px solid var(--line);background:#1d1d22;color:inherit;border-radius:9px;min-height:40px;font:inherit;padding:0 12px}
button:hover,select:hover{background:#2b2b31;border-color:#686873}
:focus-visible{outline:3px solid var(--pink);outline-offset:2px}
button[aria-pressed=true]{background:#321e2b;border-color:var(--pink);color:var(--pink)}
#current{font-size:17px;font-weight:700;min-width:126px;text-align:center}
#number{color:var(--pink);margin-right:7px}
#menu{width:clamp(144px,15vw,194px)}
#home{color:var(--pink)}
.bar{margin-bottom:14px;flex-wrap:wrap}
.bar button{white-space:nowrap}
.stage{position:relative;width:min(100%,960px);margin:auto;box-shadow:0 12px 30px #0004;isolation:isolate}
#screen{width:100%;height:auto;display:block;image-rendering:pixelated}
#targets{position:absolute;inset:0}
#targets button{position:absolute;padding:0;min-height:0;border:0;border-radius:4px;background:none}
#targets button:hover,#targets button:focus-visible{background:#fff2;outline:2px solid white;outline-offset:-3px;box-shadow:inset 0 0 0 4px #0006}
#stopped:not([hidden]){position:absolute;inset:0;display:grid;place-content:center;justify-items:center;gap:14px;background:#18171c;border:1px solid var(--line)}
#stopped strong{font-size:clamp(17px,3vw,26px)}
#reopen{background:var(--pink);color:#180815;font-weight:700;padding:0 24px;border:0}
.caption{color:var(--soft);font-size:13px;margin-top:12px;gap:12px}
.caption span{white-space:nowrap}
h2{display:flex;align-items:center;justify-content:space-between;height:40px;margin-bottom:14px}
h2 span{font:650 15px system-ui,sans-serif;letter-spacing:0;color:#f0eff5}
#themes{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}
#themes button{display:flex;align-items:center;gap:9px;text-align:left;padding:9px 7px;font-size:13px;font-weight:600;line-height:1.4}
.idx{display:block;font-size:11px}
#themes img{width:60px;border-radius:4px}
.examples{border-top:1px solid var(--line);padding-top:16px;margin-top:22px;display:flex;align-items:center;gap:7px;flex-wrap:wrap}
.examples strong{color:var(--pink);font-size:13px;margin-right:6px}
.examples button{font-size:13px;min-height:35px}
#errors strong{color:#ffac87}
footer{margin-top:18px;color:var(--soft);font-size:13px}
kbd{padding:2px 5px;border:1px solid #414149;border-radius:4px}
@media(max-width:1010px){
.layout{display:block}main{max-width:850px}aside{margin-top:16px}
#themes{grid-template-columns:repeat(7,minmax(0,1fr))}
#themes button{display:block;padding:6px;font-size:12px}
#themes img{width:100%}
.idx{display:inline;margin-right:4px}
h2{margin-bottom:4px}
}
@media(max-width:700px){
main{padding:14px 0;width:94%}header{margin-bottom:13px;padding-bottom:12px}
h1{font-size:19px;white-space:nowrap}.meta{font-size:10px;text-align:right}.caption span{display:none}
#themes{grid-template-columns:repeat(4,minmax(0,1fr));gap:5px}
.bar{flex-wrap:wrap;gap:9px;margin-bottom:10px}
.group{gap:5px}.bar .group{flex:1 1 255px;justify-content:space-between}
#menu{flex:1;width:110px;min-width:0}.idx{display:none}
.examples{margin-top:12px}.examples strong{width:100%}
}
</style></head><body>
<main>
<header><div class="group"><div class="logo" aria-hidden="true">ET</div><h1>Essen<span>Tune</span></h1></div>
<div class="meta">T22 SIMULATOR &nbsp; / &nbsp; 480 × 320</div></header>
<div class="layout"><section aria-label="화면 미리보기">
<div class="bar">
<div id="current"><span id="number" class="idx" style="display:inline"></span><span id="name"></span></div>
<div class="group"><button id="home">홈</button><button id="settings">추가 설정</button>
<select id="menu" aria-label="미리보기 화면"></select>
<button id="fly">ARMED</button></div></div>
<div class="stage"><img id="screen" width="480" height="320" alt=""><div id="targets"></div>
<div id="stopped" hidden><strong>도구를 종료했습니다.</strong><button id="reopen">다시 열기</button></div></div>
<div class="caption"><p id="hint" role="status"></p><span><kbd>←</kbd> <kbd>→</kbd> 테마　<kbd>↑</kbd> <kbd>↓</kbd> 화면　<kbd>Esc</kbd> 뒤로</span></div>
</section>
<aside><h2><span>테마 선택</span>14 THEMES</h2><div id="themes"></div></aside></div>
<div class="examples" id="extras"><strong>기능 예시</strong></div>
<div class="examples" id="errors"><strong>오류 예시</strong></div>
<footer>EdgeTX T22 시뮬레이터에서 캡처한 화면입니다. 기체와 통신하거나 설정을 변경·저장하지 않습니다.</footer>
</main>
<script>
'use strict';
const {themes,pages,secondHome,demoHome,rateTypes,details,examples,errorStart,examplePages:ex,boxes,screens}=__DATA__;
const demoMore=demoHome+1, demoBattery=demoHome+2, demoExit=demoHome+3;
const nextPage=[316,260,164,60], previousPage=[0,277,225,43];
const el=id=>document.getElementById(id);
const menu=el('menu'), labels=pages.concat(examples), pid=[7,13,14];
const typePicker=details['rate-type'], position=details['osd-position'];
const rates=[3,ex.throttle,typePicker];
const rateDialogs=rateTypes.map((_,i)=>details['rate-'+i]);
const settings=[
  ['GPS Rescue',4],['GPS PIDs',2],['Battery',1],['Failsafe',2],['Receiver',2]
].map(([name,count])=>{
  const first=pages.findIndex(s=>s===name||s.startsWith(name+' · '));
  return {name,group:Array.from({length:count},(_,i)=>first+i)};
});
const activeSettings=page=>settings.find(s=>s.group.includes(page));
const pageGroup=page=>pid.includes(page)?pid:rates.includes(page)?rates:activeSettings(page)?.group;
const slots=['Original','Previous','Custom 1','Custom 2','Custom 3'];
const restoreList=ex['restore-slots'], restoreDialogs=[ex.restore,ex['restore-previous'],ex['restore-custom1']];
const backupDialogs=[15,16,17,ex.backup,ex.replace];
const num=n=>String(n+1).padStart(2,'0');
let t, p, appearanceBase;
function button(parent,title,action){
  const b=document.createElement('button');
  b.textContent=title;
  b.onclick=action;
  parent.append(b);
  return b;
}
function options(label,names,base){
  const group=document.createElement('optgroup');
  group.label=label;
  names.forEach((s,i)=>group.append(new Option(s,base+i)));
  menu.append(group);
}
options('메뉴와 설정',pages.slice(0,secondHome),0);
options('두 번째 홈',pages.slice(secondHome,demoHome),secondHome);
options('데모 모드',pages.slice(demoHome),demoHome);
options('기능 예시',examples.slice(0,errorStart),pages.length);
options('오류 예시',examples.slice(errorStart),pages.length+errorStart);
const cards=themes.map((s,i)=>{
  const b=button(el('themes'),'',()=>show(i,p));
  b.innerHTML='<img src="'+screens[i][0]+'" alt=""><span><span class="idx">'+num(i)+'</span>'+s+'</span>';
  return b;
});
const more=examples.map((s,i)=>button(el(i<errorStart?'extras':'errors'),s,()=>show(t,pages.length+i)));
function hit([x,y,w,h],label,action){
  const b=button(el('targets'),'',action);
  b.setAttribute('aria-label',label);
  b.title=label;
  if(t===13&&h===97)b.style.clipPath='polygon(50% 0,100% 22%,100% 78%,50% 100%,0 78%,0 22%)';
  Object.assign(b.style,{left:x/480*100+'%',top:y/320*100+'%',width:w/480*100+'%',height:h/320*100+'%'});
}
function stop(){
  p=0;
  el('targets').replaceChildren();
  el('screen').setAttribute('aria-hidden','true');
  el('stopped').hidden=false;
  el('hint').textContent='다시 열기를 누르면 선택한 테마의 홈 화면으로 돌아갑니다.';
  el('home').setAttribute('aria-pressed','false');
  el('settings').setAttribute('aria-pressed','false');
  el('fly').setAttribute('aria-pressed','false');
  more.forEach(b=>b.setAttribute('aria-pressed','false'));
  menu.value='';
  el('reopen').focus({preventScroll:true});
}
function moveGroup(group,dir){
  show(t,group[(group.indexOf(p)+dir+group.length)%group.length]);
}
function backPage(){
  if(p===demoHome)return demoExit;
  if(p===demoExit||p===demoMore)return demoHome;
  if(p===demoBattery)return demoMore;
  if(activeSettings(p))return secondHome;
  if(rateDialogs.includes(p))return typePicker;
  if(p===position)return 6;
  return backupDialogs.includes(p)?9:restoreDialogs.includes(p)?restoreList:0;
}
function show(theme,page){
  if(page===11&&p!==11)appearanceBase=t;
  if(page>=demoHome&&page<=demoExit&&!(p>=demoHome&&p<=demoExit)&&p!==11)appearanceBase=t;
  el('stopped').hidden=true;
  el('screen').removeAttribute('aria-hidden');
  t=(theme+themes.length)%themes.length;
  p=page<screens[t].length?page:0;
  el('screen').src=screens[t][p];
  el('screen').alt=themes[t]+' · '+labels[p];
  el('number').textContent=num(t);
  el('name').textContent=themes[t];
  menu.value=String(p);
  const pressed=(b,on)=>b.setAttribute('aria-pressed',String(on));
  cards.forEach((b,i)=>pressed(b,t===i));
  more.forEach((b,i)=>pressed(b,p===pages.length+i));
  pressed(el('home'),p===0);
  const section=activeSettings(p);
  pressed(el('settings'),p===secondHome||!!section);
  pressed(el('fly'),p===12);
  el('targets').replaceChildren();
  const home=()=>show(t,0);
  let hint=themes[t]+' · '+labels[p]+'　화면을 누르면 홈으로 돌아갑니다.';
  if(!p){
    const b=boxes[t];
    hit(b[0],'로고 · 다음 테마',()=>show(t+1,0));
    hit(b[11],'기체 이름 · 외관 설정',()=>show(t,11));
    hit(b[12],'EXIT · 도구 종료',stop);
    for(let i=1;i<=10;i++)hit(b[i],pages[i],()=>show(t,i));
    hit(nextPage,pages[secondHome],()=>show(t,secondHome));
    hint='오른쪽 아래 페이지 번호로 추가 설정을, 기체명으로 외관 설정과 데모를 열 수 있습니다.';
  }else if(p===11){
    const cancel=()=>show(appearanceBase,0);
    hit([10,9,77,39],'홈으로 돌아가기',cancel);
    hit([315,7,155,42],'Start Demo',()=>show(t,demoHome));
    themes.forEach((name,i)=>hit([10+i*33,120,i===13?31:33,46],name,()=>show(i,11)));
    hit([10,267,152,44],'Cancel',cancel);
    hit([170,267,140,44],'Default',()=>show(0,11));
    hit([318,267,152,44],'Save',home);
    hint='색상표에서 테마를 고르세요. Start Demo를 누르면 가상 기체의 화면을 볼 수 있습니다.';
  }else if(p===demoHome){
    hit(boxes[t][12],'EXIT · 데모 종료',()=>show(t,demoExit));
    hit(nextPage,pages[demoMore],()=>show(t,demoMore));
    hint='데모 화면 예시입니다. 오른쪽 아래에서 두 번째 페이지를 열거나 EXIT로 종료해 보세요.';
  }else if(p===demoMore){
    const goBack=()=>show(t,demoHome);
    hit([5,4,91,48],'데모 홈',goBack);
    hit(previousPage,'PAGE · 데모 홈',goBack);
    hit([10,131,224,65],'Battery',()=>show(t,demoBattery));
    hint='Battery를 누르면 전압 보정값을 바꾼 예시를 볼 수 있습니다.';
  }else if(p===demoBattery){
    hit([10,7,72,39],'데모 추가 설정으로 돌아가기',()=>show(t,demoMore));
    hint='VBAT Scale을 110에서 111로 변경한 예시입니다. Back으로 돌아가세요.';
  }else if(p===demoExit){
    hit([10,267,226,45],'Cancel',()=>show(t,demoHome));
    hit([245,267,225,45],'Exit Demo',()=>show(appearanceBase,0));
    hint='Exit Demo를 누르면 데모를 시작하기 전의 테마로 돌아갑니다.';
  }else if(p===secondHome){
    hit([5,4,91,48],'홈으로 돌아가기',home);
    hit(previousPage,'PAGE · 홈으로 돌아가기',home);
    settings.forEach(({name,group},i)=>{
      hit([10+i%2*236,58+Math.floor(i/2)*73,i===4?460:224,65],name,()=>show(t,group[0]));
    });
    hint='확인할 설정을 선택하세요. Home 또는 Page Up으로 첫 화면에 돌아갑니다.';
  }else if(pageGroup(p)){
    const group=pageGroup(p);
    const name=section?section.name:group===rates?'Rates':'PID';
    hit([10,7,72,39],section?'추가 설정으로 돌아가기':'홈으로 돌아가기',()=>show(t,backPage()));
    if(group.length>1){
      hit([246,7,44,39],'이전 '+name+' 그룹',()=>moveGroup(group,-1));
      hit([426,7,44,39],'다음 '+name+' 그룹',()=>moveGroup(group,1));
      hint=labels[p]+'　상단 화살표나 Page Up·Down으로 그룹을 전환하세요.';
    }else hint=labels[p]+'　Back 또는 Esc를 누르면 추가 설정으로 돌아갑니다.';
    if(p===typePicker){
      rateTypes.forEach((type,i)=>{
        hit([10+i%3*156,82+Math.floor(i/3)*60,148,52],type,()=>{
          if(rateDialogs[i]!==undefined)show(t,rateDialogs[i]);
          else el('hint').textContent=type+'은 현재 선택한 방식입니다.';
        });
      });
      hint='현재 방식은 Actual입니다. 다른 방식을 누르면 변경 확인 화면을 볼 수 있습니다.';
    }
  }else if(rateDialogs.includes(p)){
    hit([0,0,480,320],'Rate type으로 돌아가기',()=>show(t,typePicker));
    hint='변경 확인 화면입니다. 화면을 누르면 설정을 바꾸지 않고 방식 선택으로 돌아갑니다.';
  }else if(p===6){
    hit([10,7,72,39],'Back · 홈으로 돌아가기',home);
    hit([246,79,224,112],labels[position],()=>show(t,position));
    hint='오른쪽 배치도를 누르면 배터리 표시의 위치 편집 화면을 볼 수 있습니다.';
  }else if(p===position){
    hit([0,0,480,320],'OSD로 돌아가기',()=>show(t,6));
    hint='위치 편집 예시입니다. 화면을 누르면 변경 없이 OSD로 돌아갑니다.';
  }else if(p===9||p===10||p===restoreList){
    hit([10,9,77,39],'Back · 홈으로 돌아가기',home);
    const saving=p===9;
    slots.forEach((name,i)=>{
      if(saving&&i<2)return;
      const dest=saving?backupDialogs[i-2]:p===restoreList?restoreDialogs[i]:null;
      hit([10,60+i*48,460,44],name+(saving?' 저장 확인':dest?' 복구 확인':' · 비어 있음'),()=>{
        if(dest)show(t,dest);
        else el('hint').textContent=name+' 슬롯에 백업이 없습니다. 하단 ‘복구 슬롯 예시’에서 복구 과정을 확인하세요.';
      });
    });
    hint=saving?'Custom 1~3 중 하나를 눌러 저장 확인 화면을 볼 수 있습니다.'
      :p===restoreList?'Original은 최초 변경 전, Previous는 직전 변경 전, Custom 1은 직접 백업한 값입니다.'
      :'아직 백업이 없는 기체입니다. 하단 ‘복구 슬롯 예시’를 누르면 백업이 있는 화면으로 전환됩니다.';
  }else if(backupDialogs.includes(p)||restoreDialogs.includes(p)){
    hit([0,0,480,320],'슬롯 목록으로 돌아가기',()=>show(t,backPage()));
    hint=(p===ex.replace?'기존 Custom 1 백업을 교체하기 전 확인 화면입니다. ':labels[p]+' 예시입니다. ')
      +'화면을 누르면 변경 없이 슬롯 목록으로 돌아갑니다.';
  }else if(p===1||p===12||p===ex.lost){
    hit([382,272,97,48],p===1?'Back · 홈으로 돌아가기':'EXIT · 도구 종료',p===1?home:stop);
    hint=p===1?'Back을 누르면 홈으로 돌아갑니다.':'Exit를 누르면 도구가 종료됩니다.';
  }else{
    hit([0,0,480,320],'홈으로 돌아가기',home);
  }
  el('hint').textContent=hint;
}
el('reopen').onclick=()=>{show(t,0);el('home').focus({preventScroll:true})};
el('home').onclick=()=>show(t,0);
el('settings').onclick=()=>show(t,secondHome);
el('fly').onclick=()=>show(t,12);
menu.onchange=()=>{show(t,Number(menu.value));menu.blur()};
document.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.metaKey||e.altKey||e.target===menu)return;
  const n=screens[t].length;
  switch(e.key){
    case 'ArrowLeft':show(t-1,p);break;
    case 'ArrowRight':show(t+1,p);break;
    case 'ArrowUp':show(t,(p+n-1)%n);break;
    case 'ArrowDown':show(t,(p+1)%n);break;
    case 'PageUp':case 'PageDown':{
      if(!p||p===secondHome){show(t,p?0:secondHome);break}
      if(p===demoHome||p===demoMore){show(t,p===demoHome?demoMore:demoHome);break}
      const group=pageGroup(p);
      if(!group||group.length<2)return;
      moveGroup(group,e.key==='PageUp'?-1:1);break;
    }
    case 'Escape':
      if(e.repeat)break;
      if(!el('stopped').hidden)el('reopen').click();
      else if(p===11)show(appearanceBase,0);
      else if(!p||p===12||p===ex.lost)stop();
      else show(t,backPage());
      break;
    case 'Home':show(t,0);break;
    default:return;
  }
  e.preventDefault();
});
const requested=Number(/^#theme=(\d+)$/.exec(location.hash)?.[1]);
show(requested>=1&&requested<=themes.length?requested-1:0,0);
</script></body></html>"""

if __name__ == "__main__":
    data = bundle()
    # Keep README screenshots identical to the T22 simulator captures.
    docs = HERE.parent / "docs" / "screenshots"
    docs.mkdir(exist_ok=True, parents=True)
    for name, screen in {
        "appearance": "t1-design",
        "pids": "t12-orig",
        "rates": "t11-rates-edit", "review": "t11-review-orig",
        "backups": "t14-full-slots", "telemetry": "t14-armed",
    }.items():
        (docs / (name + ".png")).write_bytes((OUT / f"acro-{screen}.png").read_bytes())
    (docs / "home.png").write_bytes((OUT / "vfin-custom.png").read_bytes())
    DEST.parent.mkdir(exist_ok=True)
    DEST.write_text(HTML.replace("__DATA__", json.dumps(data, ensure_ascii=False, separators=(",", ":"))),
                    encoding="utf-8")
    print(f"{DEST.name}: {sum(map(len, data['screens']))} screens, {DEST.stat().st_size:,} bytes")
