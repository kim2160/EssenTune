"""Exercise Battery and VBAT Scale independently against the native CRSF peer."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, compile_board, execute


def run(model, code, script):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(code)
        log = execute(model, tool, script, work)
        for api in range(46, 50):
            assert f"PASS scale API 1.{api} " in log, log
        w, h = SIZES[model]
        frames = {}
        for frame in work.glob("*.raw"):
            data = frame.read_bytes()
            assert len(data) == w*h*2
            frames[frame.stem] = sha256(data).digest()
        assert len(frames) == 16
        for api in range(46, 50):
            assert frames[f"v{api}-enabled"] != frames[f"v{api}-missing"]
        return frames


def check(model, release, probe, script):
    for fm in ("true", "false"):
        scenario = f"local withFM={fm}\n" + script
        expected = run(model, probe, scenario)
        actual = run(model, release, scenario)
        assert actual == expected, (model, fm, "Battery LCD mismatch")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("-j", type=int, default=4)
    args = parser.parse_args()
    models = list(dict.fromkeys(args.models))
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    script = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "scale_check.lua"))
    script = replace(script, "-- include peer", PEER)
    script = replace(script, "-- include firmware_fixture", read(HERE / "firmware_fixture.lua"))
    for model in models:
        compile_board(model)
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = {m: pool.submit(check, m, release, probe, script) for m in models}
        for model, job in jobs.items():
            job.result()
            print("PASS", model, "wheel", "+ touch" if model != "pa01" else "only",
                  "4 APIs, FM + MSP only, write checks, unsupported meters and stale data", flush=True)
    print("PASS", len(models)*8, "battery scenarios,", len(models)*32, "matching release LCD frames")


if __name__ == "__main__":
    main()
