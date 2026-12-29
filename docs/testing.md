# Build and test EdgeTX Betaflight Tuner for Color LCDs

Run the commands from the repository root. Building the Lua tool, widget and SD ZIP requires only the Python standard library. The project uses Python 3.12.

```powershell
python build.py
```

The builder compares each Lua file in the ZIP with its source in `dist/`. Rebuild after editing any Lua module.

## Storage compatibility

Keep the existing `/ACRO/` directory, both backup copies and `STYLE.TXT` when upgrading. EdgeTX stores the widget ID in each model, so the folder `/WIDGETS/ACRO/` and the internal ID remain unchanged. The widget picker shows **BF Telemetry** on EdgeTX 2.12.6. The four letters shown on the home screen are a separate user preference.

기존 백업과 로고를 유지하려면 `/ACRO/` 폴더와 그 안의 `STYLE.TXT`, 백업 사본 A와 B를 그대로 두세요. 조종기에 저장한 모델과의 호환성을 위해 위젯 폴더 경로도 `/WIDGETS/ACRO/`로 유지합니다. EdgeTX 2.12.6의 위젯 선택 메뉴에는 **BF Telemetry**로 표시됩니다.

## Windows simulator setup

The tests link small C++ drivers with the [EdgeTX 2.12.6](https://github.com/EdgeTX/edgetx/tree/d218bfefc2f8ab84aba8577e58529126fe724fa5) native test objects and run each scenario on a private virtual SD card. A simulated Betaflight 4.5.1 peer answers MSP requests. The tests cannot establish physical RF reliability, real FC flash persistence or flight safety.

Use a short checkout path without spaces, such as `C:\bftuner`. Install Git, Python 3.12, Visual Studio Build Tools with C++ headers and the Windows SDK, and LLVM-MinGW UCRT x64. Put the LLVM-MinGW `bin` directory on PATH so `clang` and `clang++` target `x86_64-w64-windows-gnu`. The reference environment used Clang 22.1.8 and MSVC 14.44 headers. The build script passes the compiler compatibility option to EdgeTX's host header parser.

```powershell
clang --version
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install "cmake>=3.31,<4" ninja libclang==18.1.1 lz4 Jinja2 pyelftools PyYAML Pillow
git clone --branch v2.12.6 --depth 1 --recurse-submodules https://github.com/EdgeTX/edgetx.git upstream/edgetx
python ports/native.py --build t22 pa01
python ports/matrix.py --models t22 pa01 --themes 12
```

The initial T22 build downloads [GoogleTest 1.14.0](https://github.com/EdgeTX/edgetx/blob/v2.12.6/cmake/FetchGtest.cmake). Later builds reuse that source when available. The `--build` option skips targets that already have a `gtests-radio.exe`. Keep the complete CMake and Ninja build directories because the test drivers need the compile flags and object files.

To reuse an existing SDK, set `$env:ACRO_SIM_ROOT` to the absolute path of the directory containing `.venv/`, `upstream/edgetx/` and `build/<board>-pc/`. The default is the checkout root. A checkout without local sources or a build directory also recognizes a prepared T22 workspace one directory above it.

## Full checks

```powershell
python ports/native.py --build v15 tx16s t15 t15pro t15h7 gx15 tx15 tx16smk3
python ports/matrix.py
python ports/filters.py
python ports/transfer.py
python tests/runner.py --all-themes
python tests/widget.py
```

- The matrix runs all 14 themes on ten boards, exercises wheel and button input, tests touch on nine boards and compares the packaged tool's LCD output with instrumented runs. A full run writes `dist/BF-Tuner-test-results.json`. Use `-j 2` to reduce concurrency.
- The filter regression uses the unmodified ZIP tool and native CRSF queues. It saves all four dynamic low-pass limits at zero, reopens the tool and verifies Original and Previous restores byte for byte on every board.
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
