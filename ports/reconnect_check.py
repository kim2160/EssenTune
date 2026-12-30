"""Exercise read-only reconnects over the native CRSF queues on clean virtual SD cards."""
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
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS)
    anchor = "local function label(x,y,s,c,font)"
    probe = replace(probe, anchor, anchor + "\n  observeReconnect(s)").encode("ascii")
    scenario = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "reconnect_check.lua"))
    scenario = replace(scenario, "-- include peer", PEER)
    names = {"draft", "retry", "resumed", "failed", "changed", "armed", "failsafe"}
    entries = {f"{stage}-{mode}" for stage in ("cold", "warm") for mode in ("late", "lost")}
    names.update(entries)
    names.update("unsafe-" + case for case in ("cold", "warm", "idle", "retry"))
    OUT.mkdir(exist_ok=True)
    for model in dict.fromkeys(args.models):
        expected = run(model, probe, scenario)
        actual = run(model, release, scenario)
        assert set(actual) == set(expected) == {f"offline-reconnect-{n}.raw" for n in names}
        width, height = SIZES[model]
        for name, data in actual.items():
            assert data == expected[name] and len(data) == width * height * 2, (model, name)
        assert len({actual[f"offline-reconnect-{n}.raw"] for n in entries}) == 1, model
        assert actual["offline-reconnect-draft.raw"] == actual["offline-reconnect-resumed.raw"], model
        assert actual["offline-reconnect-retry.raw"] != actual["offline-reconnect-failed.raw"], model
        print("PASS", model, "150/230 delays and drops, locked retry, preserved draft,",
              "bounded failure, UID/profile changes, late ARM and failsafe,", len(actual), "release LCD pairs")


if __name__ == "__main__":
    main()
