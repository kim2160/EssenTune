"""Build the standalone EdgeTX tool and the optional home widget."""
import argparse
from shutil import copyfile
from ports.bundle import MODEL_NAME, TOOL, WIDGET, build_bytes


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model-names", action="store_true",
                        help="Also export the tool with LCD sizes and radio names in the filename")
    args = parser.parse_args()
    for file in (TOOL, WIDGET):
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(build_bytes(file))
        print(file, file.stat().st_size, "bytes")
    if args.model_names:
        target = TOOL.with_name(MODEL_NAME + TOOL.suffix)
        copyfile(TOOL, target)
        print(target)
