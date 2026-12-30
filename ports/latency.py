"""Measure virtual T22 warmup, live page opens and a confirmed Rates save."""
import argparse
from collections import Counter
from hashlib import sha256
from pathlib import Path
import re
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace
from matrix import EXPORTS, OUT, PEER
from multiversion import VERSIONS
from native import execute


def run(code, scenario):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(code)
        log = execute("t22", tool, scenario, work)
        rows = re.findall(r"BENCH (\w+) (\d+) (\d+) (\S+)", log)
        frames = {p.stem: p.read_bytes() for p in work.glob("*.raw")}
        assert len(rows) == 14 and all(row[0] in frames for row in rows), log
        assert all(len(data) == 480*320*2 for data in frames.values())
        return rows, frames


def measure(release, probe, script, api, fm, extra):
    scenario = f"local api,withFM,extraMS={api},{str(fm).lower()},{extra}\n" + script
    expected, lcd = run(probe, scenario)
    schedule = ",".join(row[1] for row in expected)
    rows, frames = run(release, "local schedule={" + schedule + "}\n" + scenario)
    assert rows == expected, (api, fm, extra, rows, expected)
    for name in lcd:
        assert frames[name] == lcd[name], (api, fm, extra, name, "LCD mismatch")
        assert frames[f"before-{name}"] != frames[name], (api, fm, extra, name, "early transition")
    return {name: (int(ms), tuple(ops.split(","))) for name, _, ms, ops in rows}


def describe(ops):
    counts = Counter(op[1:] for op in ops if op.startswith("G"))
    reads = " ".join(k if n == 1 else f"{k}x{n}" for k, n in counts.items())
    writes = [op[1:] for op in ops if op.startswith("W")]
    return f"{sum(counts.values()):2} GET  {reads}" + ("  WRITE " + " ".join(writes) if writes else "")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", action="store_true", help="Use ports/out/before-optimization.lua")
    args = parser.parse_args()
    path = OUT / "before-optimization.lua" if args.baseline else TOOL
    release = path.read_bytes()
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    script = replace(read(HERE / "radio.lua"), "-- include release", read(HERE / "latency.lua"))
    script = replace(script, "-- include peer", PEER)
    script = replace(script, "-- include firmware_fixture", read(HERE / "firmware_fixture.lua"))
    OUT.mkdir(exist_ok=True)
    print(path.name, sha256(release).hexdigest())
    print("Native T22, simulated 50 ms ticks. No real RF, CPU, SD or flash latency.")
    print("Times in ms. Warmup from init, others from ENTER. MSP 230(...) counts as one GET.")
    print("  ".join(f"1.{api} = {version}" for api, version in VERSIONS.items()))
    for fm in (True, False):
        for extra in (0, 100):
            print("\n%s, +%d ms per reply" % ("FM" if fm else "No FM", extra), flush=True)
            results = {api: measure(release, probe, script, api, fm, extra) for api in VERSIONS}
            print("Phase        " + "".join(f"  1.{api}" for api in results) + "  Requests")
            for phase in results[min(results)]:
                times = "".join(f"{data[phase][0]:6}" for data in results.values())
                groups = {}
                for api, data in results.items():
                    groups.setdefault(data[phase][1], []).append(str(api))
                ops = " | ".join(("/".join(apis) + ": " if len(groups)>1 else "") + describe(trace)
                                 for trace, apis in groups.items())
                print(f"{phase:13}{times}  {ops}")
    print("PASS release replay matched all 224 ready screens and request traces.")


if __name__ == "__main__":
    main()
