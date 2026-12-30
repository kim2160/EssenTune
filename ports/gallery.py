"""Build an offline Korean screen browser and contact sheet from matrix.py's RGB565 captures."""
from base64 import b64encode
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import json
from pathlib import Path
import re

from PIL import Image, ImageDraw, ImageFont

from native import HERE, SIZES

DIST = HERE.parent / "dist"
RADIOS = {
    "pa01": ("FlySky", "PA01", "PA01에서는 버튼과 휠만으로 모든 메뉴를 조작합니다."),
    "v15": ("HelloRadioSky", "V15", "RadioMaster TX16S 1세대와 MKII도 이 해상도를 사용합니다."),
    "gx15": ("RadioMaster", "GX15", "RadioMaster TX15와 Jumper T15·T22도 이 해상도를 사용합니다."),
    "tx16smk3": ("RadioMaster", "TX16S MK3", "TX16S 1세대·MKII와 해상도가 다릅니다."),
}
SECTIONS = {
    "기본 화면": {"home": "홈", "status": "기체 상태", "armed": "ARMED · 비행 정보", "design": "테마와 로고"},
    "추가 설정": {"more": "두 번째 홈", "rescue": "GPS Rescue · 복귀", "rescue-2": "GPS Rescue · 접근",
                "rescue-3": "GPS Rescue · 스로틀", "rescue-4": "GPS Rescue · 안전 설정",
                "gps-pids": "GPS PIDs · 스로틀", "gps-pids-2": "GPS PIDs · 속도와 요",
                "battery": "배터리", "failsafe": "Failsafe · 신호 손실", "failsafe-2": "Failsafe · 착륙",
                "receiver": "수신기 · 스틱", "receiver-2": "수신기 · 스무딩"},
    "PID 편집": {"pid-clean": "PID · 처음 읽은 값", "edit": "PID · 값 변경", "pid": "PID · Return Orig",
                 "review": "Change Review · 저장 전 확인", "pid-2": "PID · Control", "pid-3": "PID · TPA"},
    "기체 설정": {"profile": "프로필", "rate": "회전 속도", "rate-2": "스로틀", "rate-3": "Rate 방식", "tuning": "튜닝 · 게인",
                "tuning-2": "튜닝 · 밸런스", "tuning-3": "튜닝 · 필터", "vtx": "영상 송신기"},
    "필터": {"filter": "자이로 LPF", "filter-2": "D-term LPF", "filter-3": "동적 필터",
           "filter-4": "노치", "filter-5": "동적 노치", "filter-6": "RPM 필터"},
    "OSD": {("osd" if i==1 else f"osd-{i}"): f"OSD · 표시 항목 {i}" for i in range(1,5)},
    "백업과 복구": {"slots": "저장된 백업", "restore": "Original 복구 확인"},
    "오류와 잠금": {"error": "MSP 응답 시간 초과", "sd-error": "SD 백업 실패", "lost": "링크 끊김",
                "mismatch": "저장값 불일치", "interrupted": "쓰기 중단", "locked": "설정 잠금"},
}
STEMS = [stem for section in SECTIONS.values() for stem in section]


def frame(model, theme, stem):
    path = HERE / "out" / model / f"t{theme:02}-{stem}.raw"
    w, h = SIZES[model]
    data = path.read_bytes()
    if len(data) != 2*w*h:
        raise ValueError(f"Expected {w}x{h} RGB565 at {path}")
    return Image.frombytes("RGB", (w,h), data, "raw", "BGR;16")


def png(image):
    # Font antialiasing produces a small palette on most of these screens.
    # Keep indexed PNGs only if every single channel value is unchanged.
    if image.getcolors() is not None:
        indexed = image.quantize()
        if indexed.convert("RGB").tobytes() == image.tobytes():
            image = indexed
    stream = BytesIO()
    image.save(stream, "PNG", compress_level=3)
    return b64encode(stream.getvalue()).decode("ascii")


def bundle():
    src = HERE.parent / "src"
    theme_names = (src / "design.lua").read_text(encoding="utf8").split("local names={")[1].split("}")[0]
    names = re.findall(r'"([^"]+)"', theme_names)
    colors = re.findall(r"0x([0-9a-fA-F]{6})", (src / "palette.lua").read_text(encoding="utf8").split("local bg,")[0])
    if len(names)!=14 or len(colors)!=6*len(names):
        raise ValueError("Theme name / palette mismatch")
    themes = [[name,"#"+colors[6*i],"#"+colors[6*i+3]] for i,name in enumerate(names)]
    devices = []
    with ThreadPoolExecutor(max_workers=2) as pool:
        for model,(brand,name,caption) in RADIOS.items():
            def row(theme):
                return {stem:png(frame(model, theme, stem)) for stem in STEMS}
            images = list(pool.map(row, range(1,15)))
            devices.append(dict(name=name, brand=brand, caption=caption, size=SIZES[model], frames=images))
    return dict(devices=devices, sections=SECTIONS, themes=themes)


def overview():
    width = 1456
    # Keep the 480-pixel panels at their native resolution in the comparison.
    display = [480,480,480,560]
    heights = [round(w*SIZES[m][1]/SIZES[m][0]) for m,w in zip(RADIOS,display)]
    height = 162+sum(heights)+4*48+64
    page = Image.new("RGB",(width,height),"#F6F7F9")
    draw = ImageDraw.Draw(page)
    ink, soft, blue, line = "#13223C","#58677E","#2459DD","#CDD5E1"
    def text(x,y,s,size,face="segoeui",fill=ink,anchor="lm"):
        font = ImageFont.truetype(face+".ttf",size)
        draw.text((x,y),s,font=font,fill=fill,anchor=anchor)

    draw.rectangle((0,0,width,104),fill=ink)
    draw.rectangle((46,24,102,80),fill="#FFCE38")
    text(74,50,"ET",30,"segoeuib",anchor="mm")
    text(123,50,"EssenTune",39,"segoeuib","white")
    text(345,54,"조종기별 화면 비교",24,"malgunbd","#D5E3FE")
    text(1408,50,"THEME  12    /    V-FIN",21,"consolab","#FFCE38","rm")
    text(48,134,"조종기와 해상도",17,"malgunbd",soft)
    text(543,134,"홈",18,"malgunbd",soft,"mm")
    text(1124,134,"PID 변경 전후",18,"malgunbd",soft,"mm")
    y=162
    for i,((model,(brand,name,_)),w,h) in enumerate(zip(RADIOS.items(),display,heights)):
        draw.line((42,y,width-42,y),fill=line,width=1)
        mid = y+24+h//2
        text(48,mid-82,f"0{i+1}",18,"consolab",blue)
        text(48,mid-42,brand,19,"segoeui",soft)
        text(46,mid-8,name,34,"segoeuib")
        text(48,mid+35,"%d × %d" % SIZES[model],22,"consolab",blue)
        if i<3:
            related = ["버튼 · 휠","TX16S / MKII","T15 · T22 · TX15"][i]
            text(48,mid+77,related,16,"malgunbd" if i==0 else "segoeuib",soft)
        for cx,stem in ((543,"home"),(1124,"pid")):
            image = frame(model,12,stem)
            if image.size!=(w,h):
                image = image.resize((w,h),Image.Resampling.LANCZOS)
            x,top = cx-w//2,y+24
            draw.rounded_rectangle((x-6,top-6,x+w+5,top+h+5),7,fill="#0E1626")
            page.paste(image,(x,top))
        y += h+48
    draw.line((42,y,width-42,y),fill=line,width=1)
    text(48,y+30,"EdgeTX 시뮬레이터와 가상 FC로 캡처한 화면입니다. 비교를 위해 크기를 조정했습니다.",16,"malgun",soft)
    text(1408,y+30,"BETAFLIGHT  4.5.1    /    MSP  1.46",16,"consolab",soft,"rm")
    page.save(DIST / "EssenTune-Radios.png")


HTML = r"""<!doctype html>
<html lang="ko"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>EssenTune · 조종기별 화면 비교</title>
<style>
*{box-sizing:border-box}
:root{--ink:#13223c;--blue:#1f51cb;--muted:#55667e;--line:#cdd5e1;--light:#e8efff}
body{margin:0;color:var(--ink);background:#f6f7f9;font:14px/1.5 system-ui,"Malgun Gothic",sans-serif;word-break:keep-all}
header{background:var(--ink);color:#fff}
.wrap{width:min(1260px,94%);margin:auto}
.row,header .wrap,.actions,.heading{display:flex;align-items:center;gap:10px}
.row,.heading{justify-content:space-between}
header .wrap{padding:17px 0;gap:14px}
h1,h2,h3,p,figure{margin:0}
h1{font-size:24px;letter-spacing:-1px}
.mark{display:grid;place-items:center;flex:none;width:40px;height:40px;background:#ffce38;color:var(--ink);font:900 20px/1 Arial,sans-serif;letter-spacing:-1px}
.title{color:#d7e2fa;font-weight:600;font-size:15px}
.meta,.count,.size,kbd{font:600 13px/1.4 Consolas,monospace;letter-spacing:.02em}
.meta{margin-left:auto;color:#ffce38}
main{padding:22px 0}
button,select{font:inherit;color:inherit;background:white;border:1px solid var(--line);border-radius:8px;cursor:pointer;min-height:40px;padding:6px 13px}
button:hover,select:hover{background:#edf1fa;border-color:#a1aec4}
button[aria-pressed=true]{border-color:var(--blue);background:var(--light);color:var(--blue);box-shadow:inset 0 0 0 1px var(--blue)}
:focus-visible{outline:3px solid #3769ff;outline-offset:3px}
#radios{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}
#radios button{display:grid;grid-template-columns:1fr auto;text-align:left;align-items:center;padding:10px 16px}
#radios small{grid-column:1/-1;color:var(--muted)}
#radios b{font-size:19px;letter-spacing:-.5px}
.size{font-size:14px}
#mapping{margin:10px 0 18px;color:var(--muted)}
.layout{display:grid;grid-template-columns:minmax(0,1fr) 331px;gap:26px}
.heading{padding-bottom:12px}
select{min-width:180px;font-weight:650;max-width:280px}
.arrow{font-size:23px;line-height:1;min-width:40px;padding:0}
.count{color:var(--muted)}
#native{font-weight:600}
#images{min-height:460px;padding:24px;display:grid;place-items:center;border:1px solid var(--line);border-radius:16px;
background:radial-gradient(#d5dce7 .9px,transparent 1px) center center/12px 12px,#edf0f5}
#images figure{margin:auto;width:min(100%,var(--fit))}
#images img{display:block;width:100%;height:auto;border-radius:2px;box-shadow:0 0 0 7px #101827,0 12px 32px #13223c30}
#images.native{overflow:auto;justify-items:start;grid-template-columns:max-content}
#images.native figure{width:var(--width);margin:auto}
#images.native{justify-content:safe center}
#images.compare{grid-template-columns:repeat(2,minmax(0,1fr));gap:22px 32px;align-items:start}
#images.compare figure{width:100%;margin:0}
figcaption{font-weight:650;display:flex;align-items:center;justify-content:space-between;margin-bottom:16px}
.hint{color:var(--muted);margin:10px 0;min-height:22px}
#quick{display:flex;flex-wrap:wrap;gap:6px}
#quick button{min-height:36px;padding:0 13px;font-size:13px}
h2{font-size:18px;letter-spacing:-.4px}
#themes{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}
#themes button{display:flex;align-items:center;gap:8px;text-align:left;font-size:13px;font-weight:600;padding:9px;line-height:1.2;min-height:52px}
.chip{display:grid;place-items:center;font:700 13px/1 Consolas,monospace;width:34px;height:31px;border-radius:5px;box-shadow:inset 0 0 0 1px #19253c1a}
.legend{border-top:1px solid var(--line);margin-top:17px;padding-top:13px;color:var(--muted);font-size:13px}
kbd{display:inline-block;border:1px solid var(--line);border-radius:4px;padding:1px 6px;background:white}
.legend p+p{margin-top:8px}
footer{border-top:1px solid var(--line);margin-top:22px;padding:14px 0 8px;color:var(--muted);font-size:13px}
footer b{color:var(--ink)}
@media(max-width:995px){
  .layout{grid-template-columns:minmax(0,1fr);gap:20px}
  #themes{grid-template-columns:repeat(4,minmax(0,1fr))}
  #radios button{padding:9px 10px}
  #radios .size{grid-column:1/-1}
  #images{min-height:260px}
}
@media(max-width:670px){
  .meta,.legend,.count{display:none}
  h1{font-size:21px}
  .title{font-size:13px}
  header .wrap{padding:11px 0;gap:9px}
  main{padding:12px 0}
  #radios{grid-template-columns:repeat(2,minmax(0,1fr));gap:6px}
  #radios button{padding:6px 9px}
  #radios b{font-size:16px}
  #radios .size{grid-column:auto;font-size:11px}
  #mapping,.hint{font-size:13px}
  .heading{flex-wrap:wrap;gap:6px}
  .actions{gap:5px}
  #images{padding:16px;min-height:0}
  #images.compare{grid-template-columns:1fr}
  #themes{grid-template-columns:repeat(2,minmax(0,1fr))}
  select{min-width:0;max-width:50vw}
}
@media(max-width:398px){
  #radios .size{grid-column:1/-1}
  header .wrap{display:grid;grid-template-columns:auto 1fr;gap:0 10px}
  .mark{grid-row:span 2}
}
</style></head>
<body>
<header><div class="wrap"><div class="mark" aria-hidden="true">ET</div>
<h1>EssenTune</h1><span class="title">조종기별 화면 비교</span>
<span class="meta">EDGETX &nbsp; / &nbsp; OFFLINE</span></div></header>
<main class="wrap">
<nav id="radios" aria-label="조종기 선택"></nav>
<p id="mapping"></p>
<div class="layout"><section aria-label="화면 미리보기">
<div class="heading">
<div class="actions"><button id="prev" class="arrow" aria-label="이전 화면">‹</button>
<select id="screen" aria-label="화면 선택"></select>
<button id="next" class="arrow" aria-label="다음 화면">›</button>
<span id="position" class="count"></span></div>
<div class="actions"><button id="native" title="원본 해상도로 보기">원본 크기</button>
<button id="compare">4종 비교</button></div>
</div>
<div id="images"></div>
<p aria-live="polite" id="hint" class="hint"></p>
<nav id="quick" aria-label="주요 화면 바로가기"></nav>
</section>
<aside><div class="heading"><h2>테마</h2>
<span id="themeID" class="count"></span></div>
<div id="themes" role="group" aria-label="테마 선택"></div>
<div class="legend"><p><kbd>←</kbd> <kbd>→</kbd> 화면 이동 &nbsp; <kbd>[</kbd> <kbd>]</kbd> 테마 변경</p>
<p>화면 선택 목록에서 설정, 복구, 오류 상황까지 확인할 수 있습니다.</p></div>
</aside></div>
<footer><b>오프라인 미리보기</b> &nbsp; EdgeTX 시뮬레이터에 가상 Betaflight 4.5.1 기체를 연결해 캡처했습니다.
이 파일은 조종기나 기체에 연결하지 않습니다. 표시된 수치는 테스트용입니다.<br>
<b>실기 확인 전</b> &nbsp; 프로펠러를 분리하고 ARM을 해제하세요. 저장한 값은 Betaflight Configurator에서 다시 확인하세요.</footer>
</main>
<script type="application/json" id="bundle">__BUNDLE__</script>
<script>
"use strict";
const $ = id => document.getElementById(id);
const {devices, sections, themes}=JSON.parse($("bundle").textContent);
$("bundle").remove();
const labels=Object.assign({},...Object.values(sections)), screens=Object.keys(labels);
const pad=n=>String(n).padStart(2,"0");
const quick={home:"홈",pid:"PID",edit:"값 변경",review:"저장 확인",slots:"백업",restore:"복구",armed:"ARMED",error:"오류",design:"외관"};
let model=0, theme=0, stem="home", mode="fit";
function add(parent,tag,text=""){
  const item=document.createElement(tag);
  item.textContent=text;
  parent.append(item);
  return item;
}
for(const [title,items] of Object.entries(sections)){
  const group=add($("screen"),"optgroup");
  group.label=title;
  for(const [key,name] of Object.entries(items)) add(group,"option",name).value=key;
}
devices.forEach((d,i)=>{
  const b=add($("radios"),"button");
  add(b,"small",d.brand);
  add(b,"b",d.name);
  add(b,"span",d.size.join(" × ")).className="size";
  b.onclick=()=>{model=i;if(mode==="compare")mode="fit";render()};
});
themes.forEach(([name,bg,accent],i)=>{
  const b=add($("themes"),"button");
  const c=add(b,"span",pad(i+1));
  c.className="chip";
  c.style.background=bg;
  c.style.color=accent;
  add(b,"span",name);
  b.onclick=()=>{theme=i;render()};
});
for(const [s,name] of Object.entries(quick)){
  add($("quick"),"button",name).onclick=()=>{stem=s;render()};
}
function pressed(b,active){b.setAttribute("aria-pressed",String(active))}
function select(id,index){Array.from($(id).children).forEach((b,i)=>pressed(b,i===index))}
function render(){
  const d=devices[model], all=mode==="compare";
  select("radios",all?-1:model);
  select("themes",theme);
  select("quick",Object.keys(quick).indexOf(stem));
  pressed($("native"),mode==="native");
  pressed($("compare"),all);
  $("mapping").textContent=all ? "같은 화면을 조종기별로 비교합니다. 위에서 모델을 선택하면 한 화면으로 돌아갑니다." : d.caption;
  $("screen").value=stem;
  $("position").textContent=pad(screens.indexOf(stem)+1)+" / "+screens.length;
  $("themeID").textContent=pad(theme+1)+" / "+themes.length;
  const box=$("images");
  box.className=mode;
  box.replaceChildren();
  for(const device of all ? devices : [d]){
    const [w,h]=device.size, figure=add(box,"figure");
    figure.style.setProperty("--fit",Math.round(470*w/h)+"px");
    figure.style.setProperty("--width",w+"px");
    if(all){
      const caption=add(figure,"figcaption",device.name);
      add(caption,"span",device.size.join(" × ")).className="size";
    }
    const img=add(figure,"img");
    img.alt=[device.name,themes[theme][0],labels[stem]].join(" · ");
    img.width=w;
    img.height=h;
    img.src="data:image/png;base64,"+device.frames[theme][stem];
  }
  box.scrollLeft=0;
  $("hint").textContent=[all?"4종 비교":d.brand+" "+d.name,themes[theme][0],labels[stem]].join("  /  ");
}
function shift(k){stem=screens[(screens.indexOf(stem)+k+screens.length)%screens.length];render()}
function rotate(k){theme=(theme+k+themes.length)%themes.length;render()}
$("screen").onchange=e=>{stem=e.target.value;render()};
$("prev").onclick=()=>shift(-1);
$("next").onclick=()=>shift(1);
for(const m of ["native","compare"]) $(m).onclick=()=>{mode=mode===m?"fit":m;render()};
document.addEventListener("keydown",e=>{
  if(e.altKey||e.ctrlKey||e.metaKey||e.target.tagName==="SELECT")return;
  if(e.key==="ArrowLeft")shift(-1);
  else if(e.key==="ArrowRight")shift(1);
  else if(e.key==="[")rotate(-1);
  else if(e.key==="]")rotate(1);
  else return;
  e.preventDefault();
});
render();
</script></body></html>
"""


if __name__=="__main__":
    DIST.mkdir(exist_ok=True)
    data = json.dumps(bundle(), ensure_ascii=False, separators=(",",":"))
    (DIST / "EssenTune-Radios.html").write_text(HTML.replace("__BUNDLE__", data), encoding="utf8")
    overview()
    print("Built EssenTune-Radios.html and EssenTune-Radios.png from", len(RADIOS)*14*len(STEMS), "native captures.")
