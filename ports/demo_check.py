"""Exercise the offline aircraft on native EdgeTX with a private virtual SD."""
import argparse
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT
from native import SIZES, execute


def card_state(card):
    return {path.relative_to(card): (path.read_bytes(), path.stat().st_mtime_ns)
            for path in card.rglob("*") if path.is_file()}


def run(model, probe, scenario):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(probe)
        card = work / "sd" / "ACRO"
        card.mkdir(parents=True)
        (card / "STYLE.TXT").write_bytes(b"ACRO1 12 TEST")
        # Files deliberately occupy the demo UID and profile's real backup
        # paths. An accidental real read would report bad slots instead of empty.
        for suffix in ("_O", "_P", "", "_2", "_3"):
            for copy in ("A", "B"):
                path = card / f"V2_4E4F56412035202044454D4F_2026.12.2_P1R1B1{suffix}.{copy}"
                path.write_bytes(b"Physical backup sentinel " + path.name.encode("ascii"))
        before = card_state(card)
        execute(model, tool, scenario, work, installed_name=TOOL.name)
        assert card_state(card) == before, f"{model} modified real SD backups or preferences"
        frames = {p.stem: p.read_bytes() for p in work.glob("demo-*.raw")}
        assert set(frames) == {"demo-offline", "demo-home", "demo-status", "demo-slots",
                               "demo-review", "demo-exit", "demo-interrupt"}
        width, height = SIZES[model]
        for name, data in frames.items():
            assert len(data) == width * height * 2 and len(set(data)) > 8, (model, name)
        assert frames["demo-home"] != frames["demo-offline"]
        assert frames["demo-home"] != frames["demo-exit"]
        assert frames["demo-review"] != frames["demo-interrupt"]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    args = parser.parse_args()
    release = verified_bytes(TOOL).decode("ascii")
    exports = replace(EXPORTS, "backup=backup}", "backup=backup,badge=fc.badge}")
    probe = replace(release, "return {init=init,run=run}", exports).encode("ascii")
    scenario = read(HERE / "demo_check.lua")
    OUT.mkdir(exist_ok=True)
    for model in dict.fromkeys(args.models):
        run(model, probe, scenario)
        print("PASS", model, "demo 12 pages, five slots, SD and RF isolation, exit, restart, link interruption")


if __name__ == "__main__":
    main()
