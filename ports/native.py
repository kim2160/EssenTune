"""Run EssenTune on native Windows EdgeTX simulators. See docs/testing.md for setup."""
import argparse
from functools import lru_cache
import json
import os
from pathlib import Path
import shutil
import subprocess


HERE = Path(__file__).resolve().parent


def simulator_root():
    """Prefer the checkout, or reuse a prepared SDK in the enclosing workspace."""
    override = os.environ.get("ESSENTUNE_SIM_ROOT") or os.environ.get("ACRO_SIM_ROOT")
    if override:
        return Path(override).resolve()
    root = HERE.parent
    if (root / "upstream/edgetx").is_dir() or (root / "build").is_dir():
        return root
    if ((root.parent / "upstream/edgetx").is_dir()
            and (root.parent / "build/t22-pc/build.ninja").is_file()):
        return root.parent
    return root


BUILD = simulator_root() / "build"
SIZES = {
    "pa01": (320, 240),
    "v15": (480, 272), "tx16s": (480, 272),
    "t15": (480, 320), "t15pro": (480, 320), "t15h7": (480, 320),
    "t22": (480, 320), "gx15": (480, 320), "tx15": (480, 320),
    "tx16smk3": (800, 480),
}


def build_board(model: str):
    """Build a missing simulator. Leave already built targets alone."""
    name = model.lower()
    if name not in SIZES:
        raise ValueError(f"Unsupported simulator target: {model}")
    target = BUILD / f"{name}-pc"
    if (target / "gtests-radio.exe").exists():
        return
    root = BUILD.parent
    venv = root / ".venv"
    source = root / "upstream" / "edgetx"
    gtest = BUILD / "t22-pc" / "_deps" / "googletest-src"
    # The first build fetches the GoogleTest version pinned by EdgeTX.
    cache = ([f"-DFETCHCONTENT_SOURCE_DIR_GOOGLETEST={gtest}"]
             if name != "t22" and (gtest / "CMakeLists.txt").exists() else [])
    cmake = venv / "Scripts" / "cmake.exe"
    if not cmake.is_file() or not (source / "CMakeLists.txt").is_file():
        raise RuntimeError(f"Prepare .venv and upstream/edgetx in {root} per docs/testing.md.")
    env = {**os.environ, "VIRTUAL_ENV": str(venv), "PYTHONUTF8": "1",
           "EDGETX_VERSION_TAG": "v2.12.6", "CC": "clang", "CXX": "clang++"}
    env["PATH"] = os.pathsep.join((str(cmake.parent),
                                    str(venv / "Lib/site-packages/clang/native"), env["PATH"]))
    device = name.upper()
    board = (["-DPCB=X10", f"-DPCBREV={device}"] if name in ("t15", "tx16s")
             else [f"-DPCB={device}"])
    subprocess.run([
        cmake, "-S", source, "-B", target, "-G", "Ninja", *board,
        "-DCMAKE_BUILD_TYPE=Release", "-DEdgeTX_SUPERBUILD=OFF", "-DNATIVE_BUILD=ON",
        "-DDISABLE_COMPANION=ON", "-DTESTS_ASAN=OFF", "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON",
        f"-DCMAKE_TOOLCHAIN_FILE={source}/cmake/toolchain/native.cmake",
        f"-DPython3_EXECUTABLE={venv}/Scripts/python.exe",
        "-DCMAKE_CXX_FLAGS_RELEASE=-O1 -g0 -DNDEBUG -mno-ms-bitfields",
        "-DCMAKE_C_FLAGS_RELEASE=-O1 -g0 -DNDEBUG -mno-ms-bitfields",
        "-DSYSROOT_ARG=-D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH",
        *cache, "-Wno-dev"
    ], cwd=root, env=env, check=True)
    subprocess.run([cmake, "--build", target, "--target", "gtests-radio", "--parallel", "6"],
                   cwd=root, env=env, check=True)
    compile_board.cache_clear()


def link_fixture(model: str, source: Path, exe: Path) -> Path:
    """Use the board's native color LCD flags and link the capture harness."""
    board = BUILD / f"{model}-pc"
    ninja = board / "build.ninja"
    db = board / "compile_commands.json"
    if not (ninja.exists() and db.exists() and (board/"gtests-radio.exe").exists()):
        raise RuntimeError(f"Missing simulator in {board}. Run python ports/native.py --build {model}.")
    exe.parent.mkdir(exist_ok=True, parents=True)
    objects = []
    for line in ninja.read_text(encoding="utf-8").splitlines():
        if line.startswith("build gtests-radio.exe: "):
            objects = [p for p in line.split(" | ")[0].split()[3:]
                       if not p.endswith(("/sd_test.cpp.obj", "/interactive.cpp.obj", "/display_test.cpp.obj"))]
        elif objects and line.strip().startswith("LINK_LIBRARIES ="):
            libraries = line.split(" = ", 1)[1]
            break
    else:
        raise RuntimeError(f"Missing gtests-radio link information for {model}")
    deps = [source, Path(__file__), db, ninja, board / "radio/src/tests/libgtests-radio-lib.a"]
    deps.extend(board / obj for obj in objects)
    if exe.exists() and exe.stat().st_mtime_ns >= max(p.stat().st_mtime_ns for p in deps):
        return exe
    entry = next(cmd for cmd in json.loads(db.read_text(encoding="utf-8"))
                 if cmd["file"].endswith("colorlcd.cpp") and "gtests-radio.dir" in cmd["command"])
    flags = entry["command"].split(" -o ")[0]
    if f"-DRADIO_{model.upper()}" not in flags.split():
        raise RuntimeError(f"{board} was configured for another board")
    obj, rsp = exe.with_suffix(".obj"), exe.with_suffix(".rsp")
    width, height = SIZES[model]
    defs = f"-DACRO_LCD_W={width} -DACRO_LCD_H={height}"
    subprocess.run(f'{flags} {defs} -o "{obj}" -c "{source}"', cwd=board, check=True)
    rsp.write_text("\n".join(objects) + f'\n"{obj.as_posix()}"\n{libraries}\n', encoding="utf-8")
    compiler = flags.split(" -")[0].strip('"')
    subprocess.run([compiler, "@" + str(rsp), "-o", str(exe)], cwd=board, check=True)
    return exe


@lru_cache(maxsize=None)
def compile_board(model: str) -> Path:
    model = model.lower()
    return link_fixture(model, HERE / "native.cpp", HERE / "out" / "bin" / f"acro-{model}.exe")


def execute(model: str, tool: Path, test: str, work: Path, installed_name="ESSENTUNE.lua") -> str:
    """Run verbatim Lua on the caller's private SD. Frames remain in work."""
    exe = compile_board(model)
    work = Path(work).resolve()
    tools = work / "sd" / "SCRIPTS" / "TOOLS"
    tools.mkdir(exist_ok=True, parents=True)
    if Path(installed_name).name != installed_name or not installed_name.endswith(".lua"):
        raise ValueError("Expected an SD tool filename")
    target = tools / installed_name
    if Path(tool).resolve() != target:
        shutil.copyfile(tool, target)
    (work / "scenarios.lua").write_text(test, encoding="utf-8")
    proc = subprocess.run([str(exe), "--verbose", "--gtest_filter=Acro.Scenarios"],
                          env={**os.environ,"ACRO_TEST_TOOL":installed_name},
                          cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          encoding="utf-8", errors="replace", timeout=120)
    if proc.returncode or "[  PASSED  ] 1 test." not in proc.stdout:
        raise RuntimeError(f"{model} test failed ({proc.returncode}):\n{proc.stdout[-3500:]}")
    return proc.stdout


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", action="store_true", help="Build missing native EdgeTX targets first")
    parser.add_argument("model", nargs="+", choices=list(SIZES), type=str.lower)
    args = parser.parse_args()
    for model in args.model:
        if args.build:
            build_board(model)
        print(compile_board(model))
