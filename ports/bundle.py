"""Build one EdgeTX tool. Only the selected set of renderers is initialized."""
from pathlib import Path
from runpy import run_path

HERE = Path(__file__).resolve().parent
PA = HERE.parent / "pa01"
DIST = HERE.parent / "dist"


def read(file):
    return file.read_text(encoding="utf8").rstrip()


def replace(text, key, value):
    if text.count(key) != 1:
        raise ValueError(f"Expected one source anchor: {key}")
    return text.replace(key, value)


# Short public names work in deep Windows checkouts. Optional descriptive
# copies can still be generated for local model libraries.
GROUPS = {
    (320,240): ("PA01",),
    (480,320): ("T22", "T15", "T15H7", "T15Pro", "TX15", "GX15"),
    (480,272): ("V15", "TX16S", "TX16SMKII"),
    (800,480): ("TX16SMK3",),
}
MODEL_NAME = "EssenTune_" + "_".join("%dx%d_" % size + "_".join(models) for size, models in GROUPS.items())
TOOL = DIST / "ESSENTUNE.lua"
WIDGET = DIST/"WIDGETS"/"ACRO"/"main.lua"


def scripts(root, names):
    return "\n\n".join(read(root/(name+".lua")) for name in names.split())


def universal():
    src = HERE.parent/"src"
    # PA01 uses a smaller glyph raster and a wheel-first layout. Branches
    # share the controller, SD format, focus model and all event handling.
    art = run_path(str(PA/"build.py"))["art"]
    return "\n\n".join([
        read(src/"header.lua"),
        read(HERE/"viewport.lua"),
        scripts(src, "common telemetry transport pages backup demo controller curves palette navigation design"),
        "local draw\nif compactLCD then",
        "art = {\n" + "\n".join(art) + "\n}",
        scripts(PA, "header home appearance live_views"),
        "else",
        scripts(src, "themes screens panels appearance"),
        "end",
        read(src/"main.lua"),
    ])


def build_bytes(file):
    if file == TOOL:
        source = universal()
    elif file == WIDGET:
        source = "local tele={}\n" + scripts(HERE.parent / "src", "telemetry widget")
    else:
        raise ValueError(f"Unknown Lua target: {file}")
    return (source + "\n").encode("ascii")


def verified_bytes(file):
    """Run tests against the actual download and reject stale generated files."""
    code = file.read_bytes()
    if code != build_bytes(file):
        raise RuntimeError(f"{file} differs from source. Run python build.py first.")
    return code
