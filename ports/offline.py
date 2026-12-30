"""Exercise the first launch on empty virtual SD cards, then connect to a mock FC."""
import argparse
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, execute


def run(model, code, script):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(code)
        execute(model, tool, script, work, installed_name=TOOL.name)
        return {f.name: f.read_bytes() for f in work.glob("offline-*.raw")}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    args = parser.parse_args()
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    script = replace(read(HERE / "offline.lua"), "-- include peer", PEER)
    direct = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "direct.lua"))
    direct = replace(direct, "-- include peer", PEER)
    slow = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "slow.lua"))
    slow = replace(slow, "-- include peer", PEER)
    nav = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "navigation.lua"))
    nav = replace(nav, "-- include peer", PEER)
    extras = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "extras.lua"))
    extras = replace(extras, "-- include peer", PEER)
    positions = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "positions.lua"))
    positions = replace(positions, "-- include peer", PEER)
    versions = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "versions.lua"))
    versions = replace(versions, "-- include peer", PEER)
    versions = replace(versions, "-- include firmware_fixture", read(HERE / "firmware_fixture.lua"))
    OUT.mkdir(exist_ok=True)
    for model in args.models:
        expected = run(model, probe, script)
        actual = run(model, release, script)
        for code, frames in ((probe, expected), (release, actual)):
            frames.update(run(model, code, direct))
            frames.update(run(model, code, slow))
            frames.update(run(model, code, nav))
            frames.update(run(model, code, extras))
            frames.update(run(model, code, positions))
            frames.update(run(model, code, versions))
        assert set(actual) == set(expected) == {
            "offline-home.raw", "offline-status.raw", "offline-locked.raw",
            "offline-no-fm.raw", "offline-rates.raw", "offline-edit.raw",
            "offline-msp.raw", "offline-verified.raw", "offline-missing.raw",
            "offline-slow-tuning.raw", "offline-slow-osd.raw", "offline-slow-pids.raw",
            "offline-vtx-custom.raw",
            "offline-loading.raw", "offline-preview.raw",
            "offline-repeat.raw", "offline-recheck.raw", "offline-poll-failed.raw",
            "offline-more.raw", "offline-rescue.raw", "offline-gps-pids.raw",
            "offline-battery.raw", "offline-failsafe.raw", "offline-receiver.raw",
            "offline-position.raw", "offline-rate-type.raw",
            "offline-unsupported.raw",
            "offline-api46.raw", "offline-api47.raw", "offline-api48.raw", "offline-api49.raw",
        }
        w, h = SIZES[model]
        dest = OUT / model
        dest.mkdir(exist_ok=True)
        for name, frame in actual.items():
            assert len(frame) == 2*w*h and len(set(frame)) > 8, (model, name)
            assert frame == expected[name], (model, name, "release screen mismatch")
            (dest / name).write_bytes(frame)
        print("PASS", model, "clean SD, offline controls, appearance, FM + MSP Rates, flight lock,",
              len(actual), "release screen comparisons")


if __name__ == "__main__":
    main()
