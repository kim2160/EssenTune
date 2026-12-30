"""Check the virtual aircraft and volatile snapshots on the native EdgeTX Lua VM."""
import argparse
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from native import SIZES, execute


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    args = parser.parse_args()
    code = replace(verified_bytes(TOOL).decode("ascii"),
                   "return {init=init,run=run}", "return {demo=demo,pages=pages}")
    scenario = read(HERE / "demo_backend.lua")
    out = HERE / "out"
    out.mkdir(exist_ok=True)
    for model in args.models:
        with TemporaryDirectory(dir=out) as temp:
            work = Path(temp)
            tool = work / TOOL.name
            tool.write_bytes(code.encode("ascii"))
            log = execute(model, tool, scenario, work)
            assert not (work / "sd" / "ACRO").exists(), "Demo touched the SD card"
            print(model, *(line for line in log.splitlines() if line.startswith("PASS ")))


if __name__ == "__main__":
    main()
