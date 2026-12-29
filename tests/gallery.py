"""Bundle the native T22 screenshots into one offline, read-only preview."""
import base64
import csv
import json
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
DEST = HERE.parent / "dist" / "BF-Tuner-Preview.html"
THEMES = ["Pulse", "Swiss", "Apex", "Orbit", "Terrain", "Blueprint", "Sorbet",
          "Alloy", "Dusk", "Black Dial", "Hot Pink", "V-Fin", "Brick", "Violet Sync"]
PAGES = ["홈", "Status", "Profiles", "Rates", "Tuning", "VTX", "OSD", "PIDs",
         "Filters", "Back up · 백업 슬롯", "Restore · 복구 슬롯", "외관 설정", "ARMED · 비행",
         "PIDs · Control", "PIDs · TPA", "Custom 1 · 저장 확인", "Custom 2 · 저장 확인",
         "Custom 3 · 저장 확인"]
EXAMPLES = {"orig": "Orig 원래 값 비교", "edit": "PID 값 편집", "review-orig": "저장 전 확인",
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
                 *(f"t{n}-{name}" for name in extras)]
        screens.append([image(name) for name in names])
    return dict(themes=THEMES, pages=PAGES, examples=list(extras.values()), errorStart=len(EXAMPLES),
                examplePages={name: i for i, name in enumerate(extras, len(PAGES))},
                boxes=boxes, screens=screens)


HTML = r"""<!doctype html>
<html lang="ko"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Betaflight Tuner · T22 화면 미리보기</title>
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
.arrow{width:38px;padding:0;font-size:23px}
#current{font-size:17px;font-weight:700;min-width:126px;text-align:center}
#number{color:var(--pink);margin-right:7px}
#menu{width:194px}
#home{color:var(--pink)}
.bar{margin-bottom:14px}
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
<header><div class="group"><div class="logo" aria-hidden="true">BF</div><h1>Betaflight <span>Tuner</span></h1></div>
<div class="meta">T22 SIMULATOR &nbsp; / &nbsp; 480 × 320</div></header>
<div class="layout"><section aria-label="화면 미리보기">
<div class="bar">
<div class="group"><button id="prev" class="arrow" aria-label="이전 테마">‹</button>
<div id="current"><span id="number" class="idx" style="display:inline"></span><span id="name"></span></div>
<button id="next" class="arrow" aria-label="다음 테마">›</button></div>
<div class="group"><button id="home">홈</button><select id="menu" aria-label="미리보기 화면"></select>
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
const {themes,pages,examples,errorStart,examplePages:ex,boxes,screens}=__DATA__;
const el=id=>document.getElementById(id);
const menu=el('menu'), labels=pages.concat(examples), pid=[7,13,14];
const slots=['Original','Previous','Custom 1','Custom 2','Custom 3'];
const restoreList=ex['restore-slots'], restoreDialogs=[ex.restore,ex['restore-previous'],ex['restore-custom1']];
const backupDialogs=[15,16,17,ex.backup,ex.replace];
const num=n=>String(n+1).padStart(2,'0');
let t, p;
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
options('메뉴와 설정',pages,0);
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
  el('fly').setAttribute('aria-pressed','false');
  more.forEach(b=>b.setAttribute('aria-pressed','false'));
  menu.value='';
  el('reopen').focus({preventScroll:true});
}
function movePID(dir){
  show(t,pid[(pid.indexOf(p)+dir+pid.length)%pid.length]);
}
function backPage(){
  return backupDialogs.includes(p)?9:restoreDialogs.includes(p)?restoreList:0;
}
function show(theme,page){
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
    hint='기체명은 외관 설정, 로고는 다음 테마, EXIT는 도구 종료입니다.';
  }else if(pid.includes(p)){
    hit([10,7,72,39],'홈으로 돌아가기',home);
    hit([246,7,44,39],'이전 PID 그룹',()=>movePID(-1));
    hit([426,7,44,39],'다음 PID 그룹',()=>movePID(1));
    hint=labels[p]+'　상단 화살표나 Page Up·Down으로 PID 그룹을 전환하세요.';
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
el('prev').onclick=()=>show(t-1,p);
el('next').onclick=()=>show(t+1,p);
el('home').onclick=()=>show(t,0);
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
    case 'PageUp':case 'PageDown':
      if(!pid.includes(p))return;
      movePID(e.key==='PageUp'?-1:1);break;
    case 'Escape':
      if(e.repeat)break;
      if(!el('stopped').hidden)el('reopen').click();
      else if(!p||p===12||p===ex.lost)stop();
      else show(t,backPage());
      break;
    case 'Home':show(t,0);break;
    default:return;
  }
  e.preventDefault();
});
const requested=Number(/^#theme=(\d+)$/.exec(location.hash)?.[1]);
show(requested>=1&&requested<=themes.length?requested-1:10,0);
</script></body></html>"""

if __name__ == "__main__":
    data = bundle()
    # Keep README screenshots identical to the T22 simulator captures.
    docs = HERE.parent / "docs" / "screenshots"
    docs.mkdir(exist_ok=True, parents=True)
    for name, screen in {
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
