"""Build the universal Lua and its reproducible SD archive."""
import argparse
from pathlib import Path
from shutil import copyfile
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from ports.bundle import ARCHIVE, MODEL_NAME, TOOL, WIDGET, read, universal

ROOT = Path(__file__).resolve().parent


def write(file, text):
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_bytes((text + "\n").encode("ascii"))
    print(file, file.stat().st_size, "bytes")


def archive(file, tool, widget):
    files = {
        "SCRIPTS/TOOLS/TUNE.lua": tool,
        "WIDGETS/ACRO/main.lua": widget,
        "BF-Tuner-Docs/LICENSE.txt": ROOT / "LICENSE",
        "BF-Tuner-Docs/NOTICE.md": ROOT / "NOTICE.md",
    }
    with ZipFile(file, "w") as z:
        for name, source in files.items():
            # ZipInfo defaults to a fixed epoch instead of the checkout time.
            info = ZipInfo(name)
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, source.read_bytes(), compress_type=ZIP_DEFLATED)
    with ZipFile(file) as z:
        assert z.testzip() is None and set(z.namelist()) == set(files)
        for name, source in files.items():
            assert z.read(name) == source.read_bytes()
    print(file, file.stat().st_size, "bytes")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model-names", action="store_true",
                        help="Also export long names listing LCD sizes and supported radios")
    args = parser.parse_args()
    write(TOOL, universal())
    write(WIDGET, "local tele={}\n"+read(ROOT/"src"/"telemetry.lua")+"\n\n"+read(ROOT/"src"/"widget.lua"))
    archive(ARCHIVE, TOOL, WIDGET)
    if args.model_names:
        for source in (TOOL, ARCHIVE):
            target = source.with_name(MODEL_NAME + source.suffix)
            copyfile(source, target)
            print(target)
