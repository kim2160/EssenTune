"""Move a T22 virtual SD to every other target. Use the unchanged shipping tools."""
from shutil import copytree
from tempfile import TemporaryDirectory
from pathlib import Path
from zipfile import ZipFile

from bundle import ARCHIVE, TOOL, HERE, read
from matrix import OUT, PEER, SIZES, execute


def scenario(model, name, work):
    # Use the standalone download. The matrix loads the same tool from the ZIP.
    with ZipFile(ARCHIVE) as z:
        assert TOOL.read_bytes()==z.read("SCRIPTS/TOOLS/TUNE.lua")
    test = read(HERE/"radio.lua").replace("-- include release",read(HERE/(name+".lua")))
    log = execute(model,TOOL,test.replace("-- include peer",PEER),work,installed_name=TOOL.name)
    print(model,*(line for line in log.splitlines() if line.startswith("PASS ")))


if __name__=="__main__":
    OUT.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=OUT) as tmp:
        root = Path(tmp)
        scenario("t22","release",root)
        card = root/"sd/ACRO"
        assert len(list(card.glob("*_O.*")))==2 and not (card/"STYLE.TXT").exists()
        for model in SIZES:
            if model=="t22":
                continue
            work = root/model
            copy = work/"sd/ACRO"
            copytree(card,copy)
            scenario(model,"transfer",work)
            for f in card.glob("*_O.*"):
                assert f.read_bytes()==(copy/f.name).read_bytes()
