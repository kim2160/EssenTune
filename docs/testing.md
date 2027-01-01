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

The tests link small C++ drivers with the [EdgeTX 2.12.6](https://github.com/EdgeTX/edgetx/tree/d218bfefc2f8ab84aba8577e58529126fe724fa5) native test objects and run each scenario on a private virtual SD card. A simulated peer supplies responses for Betaflight 4.5.1, 2025.12.5, 2026.6.2 and 2026.12.2. It verifies MSP requests and values without running the FC firmware. The tests cannot establish physical RF reliability, real FC flash persistence or flight safety.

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
python ports/offline.py
python ports/reconnect_check.py
python ports/power_cycle.py
python ports/appearance_check.py
python ports/demo_check.py
python ports/demo_backend.py
python ports/scale_check.py
python ports/multiversion.py
python ports/restore_all.py
python ports/save_timing.py
python ports/version_controls.py
python ports/latency.py
python ports/filters.py
python ports/transfer.py
python tests/runner.py --all-themes
python tests/widget.py
```

- The matrix runs all 14 themes on ten boards, exercises wheel and button input, tests touch on nine boards and compares the standalone tool's LCD output with instrumented runs. A full run writes `dist/EssenTune-test-results.json`. Use `-j 2` to reduce concurrency.
- `python ports/offline.py --models t22` starts on a blank SD and checks the Pulse home, Status, all locked tiles, logo and theme persistence, then Rates after FM appears. With a second simulated model that has no FM sensor it checks the direct MSP route, including a verified Rates save, rejected ARM and failsafe states, arming during the SD backup, stale FM and missing replies. Omit `--models t22` for all targets. It compares 31 LCD captures per board with the unmodified Lua.
- [Navigation checks](../ports/navigation.lua) switch between Rates and Tuning 80 times while STATUS_EX is in flight. They simulate a busy CRSF transmit queue, a dropped poll during editing and save confirmation, a long UI pause and ARM during the Profiles read. A lost idle poll locks input until two fresh ID and disarm checks succeed. A failed check during save must leave the write count at zero.
- [Reconnect checks](../ports/reconnect_check.lua) delay or drop MSP 150 and 230, compare the draft before and after recovery, exercise cancellation, and check that identity changes, profile changes and late ARM or failsafe indications block editing. A second failure stops the retry. The ten boards compare 150 release LCD frames with instrumented runs.
- [Power cycle checks](../ports/power_cycle.lua) keep one running tool per test, with and without FM, and simulate receiver and FC power loss by dropping telemetry and outstanding peer data. They check 12 consecutive aircraft swaps, an immediate battery swap, loss during sync, recheck, an error, confirmation or save preparation, and interruption after a SET. The interrupted SET must never be repeated or followed by EEPROM_WRITE. The ten boards compare 80 LCD frames with the release build. These tests do not operate physical hardware.
- [Appearance tests](../ports/appearance_check.py) exercise all 14 themes on each board, including the page controls, instant wheel previews, touch selection and sliding where available, cancellation, SD persistence and focus on Start Demo.
- [Demo controls](../ports/demo_check.py) exercise 12 settings menus, five restore slots, exit, restart and interruption by a real-link event supplied by the simulator. The test monitors the CRSF queue and the virtual SD files. [Virtual FC tests](../ports/demo_backend.py) block radio and SD calls and check the API 1.49 demo's 136 editable fields plus VBAT Scale, profile separation and VTX channels.
- The 4.5.1 matrix checks 137 editable settings, including 38 on the second page with a supported ADC voltage meter. [Additional settings tests](../ports/extras.lua) check GPS Rescue, GPS PIDs, Battery, Failsafe and Receiver writes, unchanged bytes, readback and blocked changes.
- [VBAT Scale tests](../ports/scale_check.py) cover 80 combinations of board, API and FM availability. They compare 320 LCD frames, verify independent and combined writes (MSP 33 and 57), check that meter dividers are preserved, and cover unavailable meters, concurrent edits and readback errors.
- [OSD and rate changes](../ports/positions.lua) check coordinates, profile and type bits, cancellation, rate defaults, save and Previous restore. [Firmware guards](../ports/versions.lua) reject API 1.45 and 1.50, mismatched firmware, truncated payloads, battery profile changes, unsafe modes and unsupported values. The tests inject bad lengths and flight flags into MSP 230, a delayed response, and an explicit rejection requiring two separate GETs.
- [Firmware round trips](../ports/multiversion.lua) run the four APIs in one session with a shared UID and SD, with and without FM, on all ten simulator targets. The tests check SET payloads, one EEPROM_WRITE per confirmed job, fresh GETs, all five restore slots, independent file checksums and 1,040 pairs of LCD frames. [Run report](../dist/EssenTune-firmware-tests.json)
- [Full restore tests](../ports/restore_all.lua) compare all 13 setting groups and 18 SD OSD elements before and after restoration. They check profile switching, receiver binding data, slider recalculation and rejection of incompatible VTX tables and voltage dividers. The new `V2_` files use the `ACRO2` header and separate aircraft, firmware, PID, rate and supported battery profiles. Older files stay on the card and are ignored.
- [Version-specific controls](../ports/version_controls.lua) check wheel input on 560 combinations of firmware, board and theme, plus touch on 504 of them. These edit and cancel without writing.
- [Latency tests](../ports/latency.py) replay 224 T22 screens and command traces on a 50 ms clock, using default responses and an additional 100 ms per reply. Times exclude physical RF, CPU, SD and flash delays. The optional `--baseline` reads a local previous build from `ports/out/before-optimization.lua`.
- [Save timing tests](../ports/save_timing.lua) delay SET and EEPROM acknowledgements by 950 ms, interrupt FM updates during the flash wait and simulate a busy transmit queue. They check for a fresh UID and disarmed state after a slow SD write, block stale fragments, and verify that lost acknowledgements never trigger a second write. Touch tests repeat the Review and Save taps on overlapping controls.
- Preload tests check the initial page requests, a read-only preview, changes made by another client before editing, and the fresh **Orig** baseline. They also cover an unavailable optional page, a brief link loss, a battery change with the radio on, and a new UID without a detectable link gap.
- [Slow-link tests](../ports/slow.lua) delay Tuning, OSD and advanced PID reads by 1.1 seconds and status replies by 300 ms. The editor must wait for a fresh disarmed response. The same tests use a reordered VTX table, custom band names, a missing table and a table change between editing and saving. An indexed read uses CRSF 0x7A and the confirmed update uses the original numeric MSP 89 payload.
- The filter regression uses the unmodified `dist/ESSENTUNE.lua` and native CRSF queues. It saves all four dynamic low-pass limits at zero, reopens the tool and verifies Original and Previous restores byte for byte on every board.
- The transfer test moves the T22 virtual SD backups to the other boards and checks FC identity handling.
- The T22 tests cover detailed editing and error paths. The widget test counts Lua instructions per callback.

## Optional previews

The README uses T22 LCD captures. Run `ports/offline.py`, `ports/multiversion.py` and `ports/power_cycle.py` before `tests/display.ps1` to refresh the API 1.49 status and PID screens, the offline home and the reconnect screen. The theme sheet comes from `ports/themes.py`. Use the same build for all captures and test reports.

After the full checks, regenerate the radio gallery and T22 preview. [Demo captures](../ports/demo_preview.py) add four screens per theme to the T22 preview for a total of 64 per theme. Run that step before converting the raw LCD frames. The overview uses Segoe UI, Malgun Gothic and Consolas. Node.js runs the offline preview interaction checks.

```powershell
.\.venv\Scripts\python.exe ports/gallery.py
python ports/themes.py
python ports/demo_preview.py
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
