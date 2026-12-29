"""Capture the fourteen home screens with custom monograms on the T22 simulator."""
from pathlib import Path
import re
from tempfile import TemporaryDirectory
from zipfile import ZipFile

from bundle import ARCHIVE, HERE, TOOL, read
from matrix import OUT, PEER
from native import execute

LOGOS = "WAVE GRID RACE MOON PINE PLAN MINT IRON GLOW TIME PINK WING PLAY SYNC".split()


def main():
    script = read(HERE / "radio.lua").split("-- include release")[0] + PEER + """
nativeFM("AIR*")
tool.init()
for i=1,45 do
  now=now+5
  assert(tool.run(0)==0)
end
assert(requests==7 and #writes==0)
capture("home")
assert(tool.run(EVT_VIRTUAL_EXIT)==1)
"""
    with ZipFile(ARCHIVE) as z:
        assert z.read("SCRIPTS/TOOLS/TUNE.lua") == TOOL.read_bytes()
    output = OUT / "themes"
    output.mkdir(exist_ok=True, parents=True)
    names = read(HERE.parent / "src/design.lua").split("local names={")[1].split("}")[0]
    names = re.findall(r'"([^"]+)"', names)
    assert len(names) == len(LOGOS) == 14
    for index, logo in enumerate(LOGOS, 1):
        assert re.fullmatch("[A-Z]{4}", logo)
        with TemporaryDirectory(dir=OUT) as tmp:
            work = Path(tmp)
            card = work / "sd/ACRO"
            card.mkdir(parents=True)
            (card / "STYLE.TXT").write_bytes(f"ACRO1 {index} {logo}".encode("ascii"))
            execute("t22", TOOL, script, work)
            frame = (work / "home.raw").read_bytes()
            default = (OUT / "t22" / f"t{index:02}-home.raw").read_bytes()
            assert len(frame) == 480 * 320 * 2 and default != frame, logo
            (output / f"{index:02}.raw").write_bytes(frame)
    (output / "names.txt").write_text("\n".join(names), encoding="ascii")
    print("PASS 14 T22 home captures with four-letter logo examples")


if __name__ == "__main__":
    main()
