"""Inject delays and repeated touches into the native EdgeTX save path."""
import argparse
from concurrent.futures import ThreadPoolExecutor

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, compile_board
from offline import run


def check(model, probe, release, script):
    for fm in ("true", "false"):
        scenario = f"local withFM={fm}\n" + script
        expected = run(model, probe, scenario)
        actual = run(model, release, scenario)
        assert expected and actual == expected, (model, fm, "Save LCD mismatch")
        w, h = SIZES[model]
        assert all(len(d) == w*h*2 for d in actual.values())
    print("PASS", model, "save timing, SD checks, interrupted saves, no replay, FM and MSP", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("-j", type=int, default=4)
    args = parser.parse_args()
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}",
                    EXPORTS[:-1] + ",fc=fc}").encode("ascii")
    script = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "save_timing.lua"))
    script = replace(script, "-- include peer", PEER)
    OUT.mkdir(exist_ok=True)
    for model in args.models:
        compile_board(model)
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = [pool.submit(check, m, probe, release, script) for m in dict.fromkeys(args.models)]
        for job in jobs:
            job.result()


if __name__ == "__main__":
    main()
