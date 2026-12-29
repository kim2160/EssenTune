"""Package PA01 simulator LCD captures as an offline, read-only comparison."""
import base64
import json
import struct
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEST = HERE.parent / "dist" / "PA01-Preview.html"
THEMES = [
    ("Pulse", "펄스", "#56e8ce"),
    ("Swiss", "스위스", "#ff886a"),
    ("Apex", "에이펙스", "#d1ff2b"),
    ("Orbit", "오빗", "#ffb5db"),
    ("Terrain", "테레인", "#ade1c0"),
    ("Blueprint", "블루프린트", "#76f8fd"),
    ("Sorbet", "소르베", "#ffc096"),
    ("Alloy", "알로이", "#ff995e"),
    ("Dusk", "더스크", "#ffab81"),
    ("Black Dial", "블랙 다이얼", "#ffc16c"),
    ("Hot Pink", "핫 핑크", "#ff75b7"),
    ("V-Fin", "브이핀", "#ffce38"),
    ("Brick", "브릭", "#ffdc57"),
    ("Violet Sync", "바이올렛 싱크", "#b1ff3a"),
]
SCREENS = ("home", "pid", "detail", "review")


def png(theme, page):
    path = HERE / "out" / f"t{theme}-{page}.png"
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", data[16:24]) != (320, 240):
        raise ValueError(f"Expected a 320x240 PA01 LCD capture at {path}")
    return "data:image/png;base64," + base64.b64encode(data).decode("ascii")


def bundle():
    return [
        dict(name=name, ko=ko, color=color, frames=[png(i, page) for page in SCREENS])
        for i, (name, ko, color) in enumerate(THEMES, 1)
    ]


HTML = r"""<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Betaflight Tuner · FlySky PA01 테마 비교</title>
<style>
*{box-sizing:border-box}
:root{color-scheme:dark;--accent:#ffce38;--muted:#a0abba;--line:#2b323c;--shell:#14191f;--ink:#f4f6fa}
body{margin:0;background:#0c0f14;color:var(--ink);font:14px/1.5 system-ui,"Malgun Gothic",sans-serif;word-break:keep-all}
main{width:min(1304px,94%);margin:auto;padding:22px 0 36px}
h1,h2,figure,p{margin:0}
button,a{color:inherit;font:inherit}
button{cursor:pointer;border:0;background:transparent;padding:0}
:focus-visible{outline:3px solid var(--accent);outline-offset:3px}
.mono,kbd{font:600 12px/1.35 ui-monospace,Consolas,monospace;letter-spacing:.035em}
header,.tools,.group,.bar,.head,.foot,figcaption,.tile-title{display:flex;align-items:center;gap:12px}
header,.tools,.bar,.foot,.head,figcaption{justify-content:space-between}
header{padding-bottom:17px;border-bottom:1px solid var(--line)}
.logo{display:grid;place-items:center;flex:none;width:36px;height:36px;background:var(--accent);color:#10141c;font:900 18px/1 Arial,sans-serif;letter-spacing:-1px}
h1{font-size:18px;letter-spacing:-.5px}
h1 span{display:inline-block;margin-left:10px;padding-left:14px;border-left:1px solid #47505e;color:#bac3d0;font-weight:550}
.meta,.foot,.head p,.tile-title small,figcaption{color:var(--muted)}
.meta,.head p,.foot{font-size:13px}
.tools{margin:22px 0 14px;gap:16px;flex-wrap:wrap}
.name{font-size:clamp(24px,2.45vw,32px);line-height:1.1;letter-spacing:-.9px}
#num{color:var(--accent);font-size:16px}
#ko{font-weight:500;color:var(--muted)}
.step{gap:5px}
.step button,.jump{height:38px;border:1px solid #343c48;border-radius:7px;display:grid;place-items:center}
.step button{width:38px}
.step svg{width:18px;height:18px;fill:none;stroke:currentColor;stroke-width:1.8}
.step button:hover,.jump:hover{border-color:var(--accent);color:var(--accent)}
.jump{padding:0 12px;text-decoration:none;font-weight:600;font-size:13px}
#modes{display:flex;background:var(--shell);padding:4px;border-radius:8px;gap:4px}
#modes button{height:34px;font-size:13px;font-weight:650;padding:0 15px;color:#bfc8d5;border-radius:5px}
#modes button:hover{color:white;background:#242c37}
#modes button[aria-pressed=true]{background:var(--accent);color:#11151b}
.screens,.pair{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:24px}
figcaption{padding:0 1px 8px;font-size:13px}
figcaption strong{color:#dce2ec;font-weight:600}
figcaption .mono{font-size:11px;letter-spacing:.1em}
img{width:100%;height:auto;display:block;aspect-ratio:4/3;background:#090c10}
figure img{box-shadow:0 0 0 1px #ffffff22,0 12px 30px #0003;image-rendering:pixelated}
.foot{padding:16px 0 24px;border-bottom:1px solid var(--line)}
.shortcuts{display:flex;align-items:center;gap:4px;white-space:nowrap}
kbd{min-width:21px;padding:1px 4px;text-align:center;color:#cfdae8;border:1px solid #39414d;border-radius:4px}
.shortcuts span{margin:0 10px 0 2px;font-size:12px}
#all{scroll-margin-top:12px}
.head{margin:24px 0 14px}
.head h2{font-size:18px;letter-spacing:-.45px}
.head h2 span{color:var(--accent);margin-left:4px}
#cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,325px),1fr));gap:14px}
.tile{border:1px solid var(--line);padding:11px;border-radius:10px;background:var(--shell);text-align:left}
.tile:hover{border-color:#697683}
.tile[aria-pressed=true]{border-color:var(--accent);box-shadow:inset 0 0 0 1px var(--accent)}
.tile[aria-pressed=true] .tile-title{color:var(--accent)}
.tile-title{gap:8px;font-weight:650;margin:0 1px 10px}
.tile-title .mono{color:var(--tint)}
.tile-title small{font-size:12px;font-weight:450}
.tile-title:after{content:"↗";margin-left:auto;color:var(--muted)}
.tile[aria-pressed=true] .tile-title:after{content:"✓";color:var(--accent)}
.pair{gap:5px}
@media(max-width:890px){
  .shortcuts{display:none}.screens{gap:12px}.tools{gap:12px}.meta span{display:none}
  #modes button{padding:0 11px}.jump{display:none}.head{align-items:baseline}
}
@media(max-width:690px){
  main{width:min(92%,500px);padding-top:14px}.meta{font-size:11px}
  h1{font-size:16px;white-space:nowrap}h1 span{display:block;margin:0;padding:0;border:0;font-size:12px}
  .meta{text-align:right}.meta b{display:block}
  .tools{margin:14px 0}.tools>.group{justify-content:space-between;width:100%}.jump{display:grid}
  #modes{flex:1}#modes button{flex:1;padding:0 3px}
  .screens{grid-template-columns:1fr;gap:14px}.foot{padding:13px 0 18px}
  .head{display:block;margin:18px 0 10px}.head p{margin-top:3px}
  .name{font-size:22px}.name+#ko{display:none}
}
</style>
</head>
<body>
<main>
<header>
  <div class="group"><div aria-hidden="true" class="logo">BF</div><h1>Betaflight Tuner<span>FlySky PA01</span></h1></div>
  <div class="meta"><b class="mono">320 × 240</b>　버튼 · 휠<span> 전용</span></div>
</header>
<section id="focus" aria-label="선택한 테마 비교">
  <div class="tools">
    <div class="group">
      <div class="group step">
        <button id="prev" aria-label="이전 테마"><svg viewBox="0 0 20 20"><path d="M13 3 6 10 13 17"/></svg></button>
        <button id="next" aria-label="다음 테마"><svg viewBox="0 0 20 20"><path d="m7 3 7 7-7 7"/></svg></button>
      </div>
      <div class="group" aria-live="polite"><span class="mono" id="num"></span><h2 class="name" id="name"></h2><span id="ko"></span></div>
    </div>
    <div class="group">
      <div id="modes" role="group" aria-label="PID 화면 선택">
        <button>PID 조절</button><button>상세 편집</button><button>저장 전 확인</button>
      </div>
      <a class="jump" href="#all">전체 보기 ↓</a>
    </div>
  </div>
  <div class="screens">
    <figure><figcaption><strong>메인 화면</strong><span class="mono">HOME</span></figcaption>
      <img id="home" width="320" height="240" alt="메인 화면"></figure>
    <figure><figcaption><strong id="caption" aria-live="polite"></strong><span class="mono" id="page"></span></figcaption>
      <img id="pid" width="320" height="240" alt="PID 조절"></figure>
  </div>
  <div class="foot">
    <p>EdgeTX 시뮬레이터에서 캡처한 화면입니다. 기체에 연결하거나 실제 설정을 변경하지 않습니다.</p>
    <div class="shortcuts"><kbd>←</kbd><kbd>→</kbd><span>테마</span><kbd>1</kbd><kbd>2</kbd><kbd>3</kbd><span>PID 화면</span></div>
  </div>
</section>
<section id="all" aria-labelledby="listTitle">
  <div class="head">
    <h2 id="listTitle">전체 테마 <span class="mono">14</span></h2>
    <p>메인과 PID 조절 화면을 함께 비교하세요. 선택하면 위에서 크게 볼 수 있습니다.</p>
  </div>
  <div id="cards"></div>
</section>
</main>
<script>
'use strict';
const data=__DATA__;
const el=id=>document.getElementById(id);
const modes=Array.from(el('modes').children);
const num=i=>String(i+1).padStart(2,'0');
let current=11, mode=0;
const cards=data.map((d,i)=>{
  const b=document.createElement('button');
  b.className='tile';
  b.style.setProperty('--tint',d.color);
  b.setAttribute('aria-label',num(i)+' '+d.name+' '+d.ko);
  b.innerHTML='<span class="tile-title"><span class="mono">'+num(i)+'</span>'+d.name+
    '<small>'+d.ko+'</small></span><span class="pair"><img alt=""><img alt=""></span>';
  b.querySelectorAll('img').forEach((img,k)=>img.src=d.frames[k]);
  b.onclick=()=>{
    show(i,0);
    el('prev').focus({preventScroll:true});
    window.scrollTo(0,0);
  };
  el('cards').append(b);
  return b;
});
function show(i,which){
  current=(i+data.length)%data.length;
  mode=which;
  const d=data[current], caption=modes[mode].textContent;
  document.documentElement.style.setProperty('--accent',d.color);
  el('num').textContent=num(current);
  el('name').textContent=d.name;
  el('ko').textContent=d.ko;
  el('home').src=d.frames[0];
  el('home').alt=d.name+' 메인 화면';
  el('pid').src=d.frames[mode+1];
  el('pid').alt=d.name+' '+caption;
  el('caption').textContent=caption;
  el('page').textContent=['PID','EDIT','REVIEW'][mode];
  modes.forEach((b,k)=>b.setAttribute('aria-pressed',String(k===mode)));
  cards.forEach((b,k)=>b.setAttribute('aria-pressed',String(k===current)));
}
el('prev').onclick=()=>show(current-1,mode);
el('next').onclick=()=>show(current+1,mode);
modes.forEach((b,k)=>b.onclick=()=>show(current,k));
document.addEventListener('keydown',e=>{
  if(e.ctrlKey||e.metaKey||e.altKey||e.shiftKey)return;
  if(e.key==='ArrowLeft'||e.key==='ArrowRight')show(current+(e.key==='ArrowRight'?1:-1),mode);
  else if(/^[123]$/.test(e.key))show(current,Number(e.key)-1);
  else return;
  e.preventDefault();
  if(el('focus').getBoundingClientRect().top<0)window.scrollTo(0,0);
});
const requested=Number(/^#theme=(\d+)$/.exec(location.hash)?.[1]);
show(requested>=1&&requested<=data.length?requested-1:11,0);
</script>
</body></html>"""


if __name__ == "__main__":
    frames = bundle()
    DEST.parent.mkdir(parents=True, exist_ok=True)
    data = json.dumps(frames, ensure_ascii=False, separators=(",", ":"))
    DEST.write_text(HTML.replace("__DATA__", data), encoding="utf-8")
    print(f"{DEST.name}: {len(frames)} themes, {len(frames) * len(SCREENS)} screens, {DEST.stat().st_size:,} bytes")
