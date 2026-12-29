"""Run ESSENTUNE.lua scenarios on the local, headless EdgeTX T22 native test build."""
import argparse
import csv
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "ports"))
from native import link_fixture

OUT = HERE / "out"
EXE = OUT / "acro-tests.exe"


def compile_fixture():
    link_fixture("t22", HERE / "runner.cpp", EXE)


def run(tool, scenario, release=False, theme=None):
    source = tool.read_text(encoding="utf-8-sig")
    marker = "return {init=init,run=run}"
    replacement = ("return {init=init,run=run,ui=ui,tele=tele,"
                   "controls=function() return controls,style,focus end,"
                   "bus=bus,pages=pages,backup=backup}")
    if marker not in source:
        raise SystemExit(f"No test insertion point in {tool}: expected {marker}")
    with tempfile.TemporaryDirectory(prefix="sim-",dir=OUT) as temp:
        work = Path(temp).resolve()
        if work.parent != OUT.resolve():
            raise SystemExit("Unexpected simulator directory")
        sd = work / "sd" / "SCRIPTS" / "TOOLS"
        sd.mkdir(parents=True)
        if release:
            shutil.copyfile(tool, sd / "ESSENTUNE.lua")
        else:
            (sd / "ESSENTUNE.lua").write_text(source.replace(marker,replacement,1),encoding="utf-8")
        test = scenario.read_text(encoding="utf-8-sig")
        if theme:
            # Give each process a private card. The installed tool loads the
            # selected palette via its normal settings path, even after init().
            config = work / "sd" / "ACRO"
            config.mkdir()
            (config/"STYLE.TXT").write_bytes(f"ACRO1 {theme} ACRO".encode("ascii"))
            test = f"local testTheme={theme}\n" + test
            if release:
                with (OUT/"hits.csv").open(newline="") as f:
                    hits = [f"[{i}]={{{x+w//2},{y+h//2}}}" for row in csv.reader(f)
                            for n,i,x,y,w,h in [map(int,row)] if n==theme]
                assert len(hits)==13
                test = "local homeHits={" + ",".join(hits) + "}\n" + test
        for fragment in ("peer", "pages", "transport", "backup", "ui_inputs"):
            marker = "-- include "+fragment
            if marker in test:
                test = test.replace(marker, (HERE/(fragment+".lua")).read_text(encoding="utf8"))
        (work / "scenarios.lua").write_text(test,encoding="utf-8")
        result = subprocess.run([str(EXE), "--verbose", "--gtest_filter=Acro.Scenarios"],cwd=work,
                                stdout=subprocess.PIPE if theme else None, stderr=subprocess.STDOUT)
        if result.returncode and theme:
            print(result.stdout[-2500:].decode("utf-8",errors="replace"))
            return result.returncode
        for frame in work.glob("*.raw"):
            if not theme or theme==11:
                shutil.copyfile(frame, OUT / frame.name)
            if theme and not re.match(r"acro-(?:theme\d+\.|[tg]\d+-)",frame.name):
                prefix, name = frame.name.split("-",1)
                dest = OUT/f"{prefix}-t{theme}-{name}"
                if release:
                    expected = {"cycle.raw":"home.raw","status.raw":"m1.raw","list.raw":"m7.raw"}.get(name,name)
                    if frame.read_bytes() != (OUT/f"acro-t{theme}-{expected}").read_bytes():
                        raise AssertionError(f"Theme {theme}: release capture mismatch: {name}")
                else:
                    shutil.copyfile(frame,dest)
        if (work/"sd"/"hits.csv").exists():
            shutil.copyfile(work/"sd"/"hits.csv", OUT/"hits.csv")
        return result.returncode


if __name__ == "__main__":
    from bundle import TOOL
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tool",type=Path,default=TOOL)
    parser.add_argument("--scenario",type=Path,default=HERE / "scenarios.lua")
    parser.add_argument("--release",action="store_true",help="Run the unmodified release Lua tool")
    parser.add_argument("--all-themes",action="store_true",help="Run all UI and release checks for each theme")
    args = parser.parse_args()
    OUT.mkdir(exist_ok=True)
    compile_fixture()
    if args.all_themes:
        # The default theme run also records the actual hit boxes for every home.
        for theme in [11,12,*range(1,11),13,14]:
            print(f"Theme {theme:02d}",flush=True)
            for release in (False,True):
                code = run(args.tool,HERE/"release.lua" if release else args.scenario,release,theme)
                if code:
                    raise SystemExit(code)
            print("PASS controls, saves, restores, errors, and release LCD comparison",flush=True)
        raise SystemExit(0)
    raise SystemExit(run(args.tool, HERE/"release.lua" if args.release else args.scenario,args.release))
