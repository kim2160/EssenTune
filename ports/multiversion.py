"""Simulate four Betaflight releases on one EdgeTX SD with production and instrumented Lua."""
import argparse
import hashlib
import json
import re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from struct import unpack_from
from tempfile import TemporaryDirectory
from zlib import adler32

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, execute


VERSIONS = {46: "4.5.1", 47: "2025.12.5", 48: "2026.6.2", 49: "2026.12.2"}
UID = "010203040506070881C9330A"
RECORDS = {112, 94, 111, 92, 140, 84, 88, 137, 138, 135, 136, 32, 56, 75, 44}


def snapshot(sd, key):
    """Inspect the real virtual-SD copies without using the Lua backup decoder."""
    candidates = []
    for suffix in (".A", ".B"):
        path = sd / (key + suffix)
        if not path.is_file():
            continue
        data = path.read_bytes()
        header = f"ACRO2:{key}:".encode("ascii")
        assert data.startswith(header), path
        assert adler32(data[:-4]) == unpack_from("<I", data, len(data)-4)[0], path
        rev, count = unpack_from("<IB", data, len(header))
        offset = len(header)+5
        records = {}
        for _ in range(count):
            cmd, size = unpack_from("<HH", data, offset)
            records[cmd] = data[offset+4:offset+4+size]
            offset += 4+size
        assert offset == len(data)-4 and count == len(RECORDS) and set(records) == RECORDS, path
        assert len(records[44]) == 32, "Receiver UID must not be archived"
        assert records[137][0] == records[88][1] and records[138][0] == records[88][3]
        candidates.append((rev, records))
    assert candidates, f"Missing snapshot {key}"
    return max(candidates, key=lambda pair: pair[0])


def check_card(sd, apis):
    # Check every version again *after* the final peer has disconnected.
    for api in apis:
        base = f"V2_{UID}_{VERSIONS[api]}_P1R1" + ("B1" if api>=48 else "")
        for index, suffix in enumerate(("_O", "", "_2", "_3", "_P")):
            key = base + suffix
            revision, records = snapshot(sd, key)
            if suffix != "_P":
                assert revision == 1, key
            # Each Custom adds a change. After the last save, Previous is
            # back to the tuning restored by Original.
            assert records[112][0] == api-1 + (index in (1, 2, 3)), key
            assert records[94][32] == 120 + (index in (1, 2, 3)), key
            assert records[111][0] == api-39 + (index in (2, 3)), key
            assert records[92][20] == 250 + (index == 3), key
            if api >= 47:
                assert records[111][23:] == bytes([api-2]), key
            if api >= 48:
                assert records[92][49:] == bytes([50, 0, 244, 1, 100, 80, 70]), key


def run(model, code, scenario, apis):
    with TemporaryDirectory(dir=OUT) as workdir:
        work = Path(workdir)
        tool = work / TOOL.name
        tool.write_bytes(code)
        log = execute(model, tool, scenario, work)
        totals = {int(k): int(v) for k,v in re.findall(
            r"PASS [\d.]+ API 1\.(\d+) [\w-]+, 12 pages, (\d+) verified write commands", log)}
        assert set(totals) == set(apis) and min(totals.values()) > 0, log
        check_card(work / "sd" / "ACRO", apis)
        frames = {p.stem: p.read_bytes() for p in work.glob("api*.raw")}
        w, h = SIZES[model]
        for name, data in frames.items():
            assert len(data) == 2*w*h and len(set(data)) > 8, (model, name)
        assert len(frames) == len(apis)*13, (model, sorted(frames))
        return frames, totals


def check(model, release, probe, script, apis):
    results = {}
    for mode in ("false", "true"):
        scenario = f"local withFM={mode}\n" + script
        expected, counts = run(model, probe, scenario, apis)
        actual, checked = run(model, release, scenario, apis)
        assert counts == checked
        assert actual.keys() == expected.keys(), model
        for name in expected:
            assert actual[name] == expected[name], (model, name, "release screen mismatch")
        results["FM" if mode == "true" else "MSP-only"] = {
            "writes_including_eeprom_by_api": {"1."+str(k): checked[k] for k in apis},
            "matching_frames": len(actual)}
        if mode == "true" and model == "t22":
            folder = OUT / model
            folder.mkdir(exist_ok=True)
            for name, data in actual.items():
                (folder / (name+".raw")).write_bytes(data)
        print("PASS", model, "FM" if mode == "true" else "MSP-only", len(apis),
              "firmware versions, 12 settings pages, 5 restores per version,",
              len(actual), "LCD pairs, isolated SD snapshots", flush=True)
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("--apis", nargs="+", type=int, choices=VERSIONS, default=list(VERSIONS))
    parser.add_argument("-j", type=int, default=3)
    args = parser.parse_args()
    apis = list(dict.fromkeys(args.apis))
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    script = replace(read(HERE/"radio.lua"), "-- include release", read(HERE/"multiversion.lua"))
    script = replace(script, "-- include peer", PEER)
    script = replace(script, "-- include firmware_fixture", read(HERE/"firmware_fixture.lua"))
    script = "local versions={" + ",".join(map(str, apis)) + "}\n" + script
    OUT.mkdir(exist_ok=True)
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = {m: pool.submit(check, m, release, probe, script, apis) for m in dict.fromkeys(args.models)}
        results = {m: job.result() for m, job in jobs.items()}
    if set(results)==set(SIZES) and apis==list(VERSIONS):
        report = {
            "environment": "EdgeTX 2.12.6 PC simulators, mock CRSF peer and virtual SD. No physical FC, RF or flash.",
            "tool_sha256": hashlib.sha256(release).hexdigest(),
            "versions_in_connection_order": {"1."+str(k): VERSIONS[k] for k in apis},
            "pages_per_version": 12,
            "restored_slots_per_version": ["Original", "Previous", "Custom 1", "Custom 2", "Custom 3"],
            "snapshot_msp_ids": sorted(RECORDS),
            "boards": results
        }
        path = TOOL.with_name("EssenTune-firmware-tests.json")
        path.write_text(json.dumps(report, indent=2)+"\n", encoding="utf-8")
        print("Report", path)


if __name__ == "__main__":
    main()
