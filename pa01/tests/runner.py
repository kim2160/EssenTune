"""Exercise the unchanged PA01 SD tool on EdgeTX's native PA01 target."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "ports"))
from native import link_fixture

OUT = HERE / "out"
EXE = OUT / "acro-pa01-tests.exe"


def compile_fixture():
    link_fixture("pa01", HERE / "runner.cpp", EXE)


def run(tool, scenario):
    test = scenario.read_text(encoding="utf-8-sig")
    for name in ("peer", "pages"):
        marker = "-- include " + name
        if marker in test:
            fragment = HERE.parents[1] / "tests" / (name + ".lua")
            test = test.replace(marker, fragment.read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory(prefix="pa01-sim-", dir=OUT) as temp:
        work = Path(temp)
        sd = work / "sd" / "SCRIPTS" / "TOOLS"
        sd.mkdir(parents=True)
        shutil.copyfile(tool, sd / "PADEMO.lua")
        (work / "scenarios.lua").write_text(test, encoding="utf-8")
        subprocess.run([str(EXE), "--verbose", "--gtest_filter=Acro.Scenarios"], cwd=work, check=True)
        if scenario.name=="scenarios.lua":
            pairs=set()
            for theme in range(1,15):
                def frame(name):
                    return (work / f"t{theme}-{name}.raw").read_bytes()
                for before, after in (("home","return"),("base","cancel"),("base","reset")):
                    if frame(before)!=frame(after):
                        raise AssertionError(f"Theme {theme}: {after} should match {before}")
                if len({frame(n) for n in ("home","pid","base","detail","review")})!=5:
                    raise AssertionError(f"Theme {theme}: duplicate states")
                pairs.add((frame("home"),frame("pid")))
            assert len(pairs)==14
            print("PASS 14 distinct screen pairs, 42 exact cancel/reset/return checks")
        OUT.mkdir(exist_ok=True)
        for frame in work.glob("*.raw"):
            if frame.stat().st_size != 320 * 240 * 2:
                raise ValueError(f"Unexpected PA01 framebuffer size for {frame.name}")
            shutil.copyfile(frame, OUT / frame.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tool", type=Path, default=HERE.parent / "dist" / "PADEMO.lua")
    parser.add_argument("--scenario", type=Path, default=HERE / "scenarios.lua")
    args = parser.parse_args()
    compile_fixture()
    run(args.tool, args.scenario)
