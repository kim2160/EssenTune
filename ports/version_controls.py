"""Exercise version-specific controls on every native LCD and palette, with no SETs."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT, PEER
from native import SIZES, compile_board, execute


def run(model, theme, code, script):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        sd = work / "sd" / "ACRO"
        sd.mkdir(parents=True)
        (sd / "STYLE.TXT").write_bytes(f"ACRO1 {theme} ACRO".encode("ascii"))
        tool = work / TOOL.name
        tool.write_bytes(code)
        log = execute(model, tool, f"local testTheme={theme}\n" + script, work)
        assert len([line for line in log.splitlines() if line.startswith("PASS controls API")]) == 4
        assert {p.name for p in sd.iterdir()} == {"STYLE.TXT"}, "Unexpected backup during undo"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("--themes", type=int, nargs="+", choices=range(1, 15), default=list(range(1, 15)))
    parser.add_argument("-j", type=int, default=4)
    args = parser.parse_args()
    code = replace(verified_bytes(TOOL).decode("ascii"), "return {init=init,run=run}", EXPORTS)
    # Observe the final fitted strings while still sending them to EdgeTX's
    # own LCD renderer. Do not change the distribution or the radio's libs.
    anchor = "local function label(x,y,s,c,font)"
    code = replace(code, anchor, anchor + """
  if ui.view=="list" or ui.view=="status" or ui.view=="edit" then
    observeLabel(x,y,s,lcd.sizeText(s,font or 0))
  end""").encode("ascii")
    script = replace(read(HERE/"radio.lua"), "-- include release", read(HERE/"version_controls.lua"))
    script = replace(script, "-- include peer", PEER)
    script = replace(script, "-- include firmware_fixture", read(HERE/"firmware_fixture.lua"))
    models = list(dict.fromkeys(args.models))
    themes = list(dict.fromkeys(args.themes))
    for model in models:
        compile_board(model)
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = {(m, t): pool.submit(run, m, t, code, script) for m in models for t in themes}
        for (model, theme), job in jobs.items():
            try:
                job.result()
            except Exception as exc:
                for pending in jobs.values():
                    pending.cancel()
                raise RuntimeError(f"{model} theme {theme}: {exc}") from exc
            if theme == themes[-1]:
                print("PASS", model, len(themes), "themes x 4 APIs, wheel",
                      "+ touch" if model != "pa01" else "only", flush=True)
    print("PASS", len(jobs)*4, "firmware/theme/board combinations, no SETs")


if __name__ == "__main__":
    main()
