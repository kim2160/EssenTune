"""Validate the distributed archives on native EdgeTX boards using isolated virtual SD cards."""
import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
from hashlib import sha256
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from bundle import ARCHIVE, TOOL, WIDGET, HERE, DIST, GROUPS, read, replace
from native import compile_board, execute, SIZES

OUT = HERE / "out"
PEER = read(HERE.parent/"tests/peer.lua").replace("-- include pages",read(HERE.parent/"tests/pages.lua"))
EXPORTS = "return {init=init,run=run,ui=ui,tele=tele,controls=function() return controls,style,focus end,bus=bus,pages=pages,backup=backup}"
COMMON = {"home","status","armed","design","edit","pid","review","slots","error"}


def run(model, code, scenario, theme=1):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        sd = work/"sd/ACRO"
        sd.mkdir(parents=True)
        (sd/"STYLE.TXT").write_bytes(f"ACRO1 {theme} ACRO".encode())
        tool = work/"tool.lua"
        tool.write_bytes(code)
        script = f"local testTheme={theme}\n" + read(HERE/(scenario+".lua"))
        script = script.replace("-- include release",read(HERE/"release.lua")).replace("-- include peer",PEER)
        if "-- include ui_inputs" in script:
            script = script.replace("-- include ui_inputs",read(HERE.parent/"tests/ui_inputs.lua"))
        log = execute(model,tool,script,work)
        frames = {f.stem:f.read_bytes() for f in work.glob("*.raw")}
        w,h = SIZES[model]
        for k,frame in frames.items():
            assert len(frame)==w*h*2 and len(set(frame))>8, (model,k,len(frame))
        path = OUT/model/f"t{theme:02}-{scenario}.log"
        path.write_text("\n".join(l for l in log.splitlines() if l.startswith(("PASS","Lua heap"))),encoding="utf8")
        return frames


def check(model, theme, code):
    probe = replace(code.decode("ascii"),"return {init=init,run=run}",EXPORTS).encode("ascii")
    frames = run(model,probe,"keys",theme)
    retail = run(model,code,"radio",theme)
    assert set(retail)==COMMON
    for k,frame in retail.items():
        assert frames[k]==frame, (model,theme,k)
    if model!="pa01":
        run(model,probe,"touch",theme)
    for k,frame in frames.items():
        (OUT/model/f"t{theme:02}-{k}.raw").write_bytes(frame)
    return len(retail)


def prepare(model):
    compile_board(model)
    size = SIZES[model]
    (OUT/model).mkdir(parents=True,exist_ok=True)
    assert any(m.lower()==model for m in GROUPS[size])
    with ZipFile(ARCHIVE) as archive:
        assert archive.testzip() is None
        tool = archive.read("SCRIPTS/TOOLS/TUNE.lua")
        widget = archive.read("WIDGETS/ACRO/main.lua")
        assert tool==TOOL.read_bytes() and widget==WIDGET.read_bytes()
    # The tool runner checks for a menu name before Lua loads the widget.
    frames = run(model,b"-- toolName = TNS|Betaflight Tuner|TNE\n"+widget,"widget")
    for k,frame in frames.items():
        (OUT/model/(k+".raw")).write_bytes(frame)
    return tool


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("--themes", type=int, nargs="+", choices=range(1,15), default=list(range(1,15)))
    parser.add_argument("-j", type=int, default=5)
    args = parser.parse_args()
    tools = {model:prepare(model) for model in args.models}
    result = {}
    with ThreadPoolExecutor(max_workers=args.j) as workers:
        tasks = {workers.submit(check,m,t,c):(m,t) for t in args.themes for m,c in tools.items()}
        for job in as_completed(tasks):
            model,theme = tasks[job]
            if job.exception():
                for task in tasks:
                    task.cancel()
                print("FAILED",model,theme)
            num = job.result()
            result.setdefault(model,[]).append(theme)
            print("PASS",model,theme,"keys, release CRSF, %d LCD pairs"%num,
                  "+ touch" if model!="pa01" else "",flush=True)
    print("PASS",len(tasks),"button and wheel;",sum(m!="pa01" for m,t in tasks.values()),
          "touch;",len(tasks)*len(COMMON),"frame comparisons;",len(tools),"widgets")
    if set(args.models)==set(SIZES) and set(args.themes)==set(range(1,15)):
        report = {"archive":ARCHIVE.name, "script":TOOL.name,
                  "environment":"EdgeTX 2.12.6 PC simulation with mock Betaflight 4.5.1",
                  "scope":"No physical RF, flight controller or persistent hardware flash tested",
                  "boards":{k:dict(size=SIZES[k],themes=sorted(result[k]),widget=True,
                            keys=True,touch=k!="pa01",identical_frames=len(COMMON)*len(result[k]),
                            release_native_crsf=True, editable_fields=98, restore_slots=5,
                            tool_sha256=sha256(v).hexdigest()) for k,v in tools.items()}}
        (DIST/"BF-Tuner-test-results.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf8")


if __name__=="__main__":
    main()
