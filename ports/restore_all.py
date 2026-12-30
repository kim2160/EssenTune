"""Round-trip all supported backup groups through native EdgeTX and a mock FC."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, compile_board, execute


def run(model, code, scenario):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(code)
        log = execute(model, tool, scenario, work)
        w, h = SIZES[model]
        frames = {}
        for api in range(46, 50):
            assert f"PASS restore-all API 1.{api} " in log, log
            for slot in (1, 2, 3):
                path = work / f"api{api}-restore{slot}.raw"
                data = path.read_bytes()
                assert len(data) == w*h*2 and len(set(data)) > 8, (model, path)
                frames[path.stem] = sha256(data).digest()
        return frames


def check(model, release, probe, scenario):
    for fm in ("false", "true"):
        script = f"local withFM={fm}\n" + scenario
        expected = run(model, probe, script)
        actual = run(model, release, script)
        assert expected == actual, (model, fm, "Restore screen mismatch")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("-j", type=int, default=3)
    args = parser.parse_args()
    models = list(dict.fromkeys(args.models))
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    script = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "restore_all.lua"))
    script = replace(script, "-- include peer", PEER)
    script = replace(script, "-- include firmware_fixture", read(HERE / "firmware_fixture.lua"))
    OUT.mkdir(exist_ok=True)
    for model in models:
        compile_board(model)
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = {m: pool.submit(check, m, release, probe, script) for m in models}
        for model, job in jobs.items():
            job.result()
            print("PASS", model, "all groups, 18 OSD anchors, Original, Custom 1, Previous,",
                  "slider recalculation and stale scale/power/profile checks, 4 APIs with and without FM", flush=True)


if __name__ == "__main__":
    main()
