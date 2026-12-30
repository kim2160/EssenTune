"""Verify offline appearance, native PAGE labels and SD persistence on all LCDs."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

from bundle import HERE, TOOL, read, replace, verified_bytes
from matrix import EXPORTS, OUT
from native import SIZES, compile_board, execute


def run(model, theme, code, script):
    with TemporaryDirectory(dir=OUT) as tmp:
        work = Path(tmp)
        tool = work / TOOL.name
        tool.write_bytes(code)
        sd = work / "sd" / "ACRO"
        style = sd / "STYLE.TXT"
        initial = f"ACRO1 {theme} ACRO".encode("ascii")
        # Pulse uses an empty card. Other themes start with a saved choice.
        if theme != 1:
            sd.mkdir(parents=True)
            style.write_bytes(initial)
            timestamp = style.stat().st_mtime_ns

        # Stop after cancel to catch writes even if a later Save would mask them.
        execute(model, tool, f"local testTheme,cancelOnly={theme},true\n" + script, work)
        if theme == 1:
            assert not style.exists()
        else:
            assert style.read_bytes() == initial and style.stat().st_mtime_ns == timestamp

        execute(model, tool, f"local testTheme,cancelOnly={theme},false\n" + script, work)
        touch = model != "pa01"
        final_theme = theme if touch else theme % 14 + 1
        assert style.read_bytes() == f"ACRO1 {final_theme} BDSP".encode("ascii")
        assert list(sd.iterdir()) == [style]

        w, h = SIZES[model]
        lcd = {}
        for frame in work.glob("*.raw"):
            data = frame.read_bytes()
            assert len(data) == w*h*2
            lcd[frame.stem] = sha256(data).digest()
        assert lcd["home"] == lcd["canceled"] != lcd["more"]
        assert lcd["browse"] != lcd["wheel"]
        assert lcd["saved"] == lcd["reloaded"] != lcd["home"]
        if touch:
            assert lcd["browse"] == lcd["old-left"] == lcd["old-right"]
            assert lcd["home"] == lcd["tap-canceled"]
            assert lcd["tap-saved"] == lcd["tap-reloaded"] != lcd["saved"]
        return lcd


def check(model, theme, release, probe, script):
    expected = run(model, theme, probe, script)
    rendered = run(model, theme, release, script)
    assert rendered == expected, [k for k in expected if expected[k] != rendered.get(k)]
    return len(rendered)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--models", nargs="+", choices=SIZES, default=list(SIZES))
    parser.add_argument("--themes", nargs="+", type=int, choices=range(1, 15), default=list(range(1, 15)))
    parser.add_argument("-j", type=int, default=4)
    args = parser.parse_args()
    models, themes = list(dict.fromkeys(args.models)), list(dict.fromkeys(args.themes))
    release = verified_bytes(TOOL)
    code = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS)
    anchor = "local function label(x,y,s,c,font)"
    probe = replace(code, anchor, anchor + """
  observeAppearance(x,y,tostring(s),font or 0,lcd.sizeText(s,font or 0))""").encode("ascii")
    script = read(HERE / "appearance_check.lua")
    for model in models:
        compile_board(model)
    total = 0
    with ThreadPoolExecutor(max_workers=args.j) as pool:
        jobs = {(m, t): pool.submit(check, m, t, release, probe, script) for m in models for t in themes}
        for (model, theme), job in jobs.items():
            try:
                total += job.result()
            except Exception as exc:
                for other in jobs.values():
                    other.cancel()
                raise RuntimeError(f"{model} theme {theme}: {exc}") from exc
            if theme == themes[-1]:
                print("PASS", model, len(themes), "themes, PAGE, wheel",
                      "+ swatches and slides" if model != "pa01" else "only", flush=True)
    print("PASS", len(jobs), "offline combinations,", total, "matching release LCD frames")


if __name__ == "__main__":
    main()
