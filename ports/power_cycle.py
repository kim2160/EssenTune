"""Verify radio-on power cycles using a simulated FC and native EdgeTX LCD and CRSF."""
import argparse
from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES
from offline import run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    args = parser.parse_args()
    release = verified_bytes(TOOL)
    exports = replace(EXPORTS, "ui=ui", "ui=ui,fc=fc")
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", exports).encode("ascii")
    body = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "power_cycle.lua"))
    body = replace(body, "-- include peer", PEER)
    OUT.mkdir(exist_ok=True)
    for model in args.models:
        for mode in ("direct", "fm"):
            test = "local withFM=" + ("true" if mode == "fm" else "false") + "\n" + body
            expected = run(model, probe, test)
            actual = run(model, release, test)
            assert expected == actual and len(actual) == 4
            folder = OUT / model
            folder.mkdir(exist_ok=True)
            w, h = SIZES[model]
            for name, data in actual.items():
                assert len(data) == w*h*2
                (folder / name.replace("power-", "power-"+mode+"-")).write_bytes(data)
            print("PASS", model, mode, "power off/on, 12 consecutive aircraft swaps,",
                  "interrupted save locked, no replay, 4 matching LCD frames")


if __name__ == "__main__":
    main()
