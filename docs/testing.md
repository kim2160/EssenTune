# Build and test EssenTune

Run the commands from the repository root. Building the Lua tool requires only the Python standard library. The project uses Python 3.12.

```powershell
python build.py
```

Rebuild `dist/ESSENTUNE.lua` after editing any Lua module. The simulator checks the generated Lua against its sources before running.

## Storage compatibility

EssenTune stores backup copies A and B and the appearance file `STYLE.TXT` in `/ACRO/` on the SD card. The optional widget uses the folder `/WIDGETS/ACRO/` and appears as **EssenTune** in the EdgeTX 2.12.6 widget picker. Changing the four-letter logo does not change either path.

EssenTune은 SD 카드의 `/ACRO/` 폴더에 백업 사본 A와 B, 외관 설정 파일 `STYLE.TXT`를 저장합니다. 선택 사항인 위젯은 `/WIDGETS/ACRO/` 경로를 사용하며 EdgeTX 2.12.6 위젯 선택 메뉴에 **EssenTune**으로 표시됩니다. 네 글자 로고를 바꿔도 두 경로는 그대로입니다.

## Windows simulator setup

The tests link small C++ drivers with the [EdgeTX 2.12.6](https://github.com/EdgeTX/edgetx/tree/d218bfefc2f8ab84aba8577e58529126fe724fa5) native test objects and run each scenario on a private virtual SD card. A simulated Betaflight 4.5.1 peer answers MSP requests. The tests cannot establish physical RF reliability, real FC flash persistence or flight safety.

Use a short checkout path without spaces, such as `C:\EssenTune`. Install Git, Python 3.12, Visual Studio Build Tools with C++ headers and the Windows SDK, and LLVM-MinGW UCRT x64. Put the LLVM-MinGW `bin` directory on PATH so `clang` and `clang++` target `x86_64-w64-windows-gnu`. The reference environment used Clang 22.1.8 and MSVC 14.44 headers. The build script passes the compiler compatibility option to EdgeTX's host header parser.

```powershell
clang --version
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install "cmake>=3.31,<4" ninja libclang==18.1.1 lz4 Jinja2 pyelftools PyYAML Pillow
git clone --branch v2.12.6 --depth 1 --recurse-submodules https://github.com/EdgeTX/edgetx.git upstream/edgetx
python ports/native.py --build t22 pa01
python ports/matrix.py --models t22 pa01 --themes 12
```

The initial T22 build downloads [GoogleTest 1.14.0](https://github.com/EdgeTX/edgetx/blob/v2.12.6/cmake/FetchGtest.cmake). Later builds reuse that source when available. The `--build` option skips targets that already have a `gtests-radio.exe`. Keep the complete CMake and Ninja build directories because the test drivers need the compile flags and object files.

To reuse an existing SDK, set `$env:ESSENTUNE_SIM_ROOT` to the absolute path of the directory containing `.venv/`, `upstream/edgetx/` and `build/<board>-pc/`. The default is the checkout root. A checkout without local sources or a build directory also recognizes a prepared T22 workspace one directory above it.

## Full checks

```powershell
python ports/native.py --build v15 tx16s t15 t15pro t15h7 gx15 tx15 tx16smk3
python ports/matrix.py
python ports/filters.py
python ports/transfer.py
python tests/runner.py --all-themes
python tests/widget.py
```

- The matrix runs all 14 themes on ten boards, exercises wheel and button input, tests touch on nine boards and compares the standalone tool's LCD output with instrumented runs. A full run writes `dist/EssenTune-test-results.json`. Use `-j 2` to reduce concurrency.
- The filter regression uses the unmodified `dist/ESSENTUNE.lua` and native CRSF queues. It saves all four dynamic low-pass limits at zero, reopens the tool and verifies Original and Previous restores byte for byte on every board.
- The transfer test moves the T22 virtual SD backups to the other boards and checks FC identity handling.
- The T22 tests cover detailed editing and error paths. The widget test counts Lua instructions per callback.

## Optional previews

After the full checks, regenerate the radio gallery and T22 preview. The overview uses Segoe UI, Malgun Gothic and Consolas. Node.js runs the offline preview interaction checks.

```powershell
.\.venv\Scripts\python.exe ports/gallery.py
python ports/themes.py
.\tests\display.ps1
python tests/gallery.py
node tests/gallery_test.js
```

The earlier PA01 offline demo has a separate preview suite.

```powershell
python pa01/build.py
python pa01/tests/runner.py
.\pa01\tests\display.ps1
python pa01/tests/gallery.py
```
