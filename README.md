# EdgeTX Betaflight Tuner for Color LCDs

[한국어 안내](README.ko.md) · [Releases](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases) · [Download ZIP](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases/download/v0.1.0-beta.1/BF-Tuner.zip) · [Download TUNE.lua](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/releases/download/v0.1.0-beta.1/TUNE.lua) · [14 themes](#14-themes)

This project started with the official [Betaflight TX Lua Scripts 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0). We used its settings and MSP communication as a starting point and built a new interface for color radios. You can compare all three axes, see the original value beside each edit, review changes together and keep a separate set of backups for each aircraft.

| Home · V-Fin | PID gains · V-Fin |
|:---:|:---:|
| ![Home with a custom WING monogram, telemetry and ten menu choices](docs/screenshots/home.png) | ![Roll P changed from 45 to 46 and Pitch I from 84 to 85, with the original values visible](docs/screenshots/pids.png) |

> [!WARNING]
> **Experimental build for bench testing.** Tests used EdgeTX 2.12.6 PC simulators and a simulated Betaflight 4.5.1 flight controller. Physical radios, RF transmission, flash persistence and flight behavior remain unverified. Remove propellers, keep the aircraft disarmed and make a full backup in Betaflight Configurator. Exit the tool before arming.

## What you can change

- **PIDs and Rates** — Compare Roll, Pitch and Yaw, adjust feedforward and D min, and preview rate and throttle curves.
- **Tuning and Filters** — Edit tuning sliders, gyro and D-term filters, notches and available RPM filter settings. Applying sliders can recalculate other values.
- **Profiles, OSD and VTX** — Select a PID or rate profile, toggle visibility for 18 SD OSD elements, and adjust a configured VTX by table index. Changing the video channel or power can interrupt the video link.
- **Appearance** — Choose a theme and customize the four letters in the corner of the home screen.

| Rate preview · Hot Pink | Review before writing · Hot Pink |
|:---:|:---:|
| ![Rate coefficients and simulated roll response curve](docs/screenshots/rates.png) | ![Three PID edits with original and proposed values and a separate confirmation button](docs/screenshots/review.png) |

## Check compatibility

The tool requires **Betaflight 4.5.x, MSP API 1.46** and an ExpressLRS or Crossfire link that carries CRSF telemetry and MSP. Other firmware versions are rejected. A supported screen size alone cannot establish a connection.

| EdgeTX display | Simulator targets and radio models | Controls |
|---|---|---|
| 320 × 240 | FlySky ProArt PA01 | Wheel and buttons |
| 480 × 320 | Jumper T22, T15, T15 H7, T15 Pro · RadioMaster TX15, GX15 | Touch, wheel and buttons |
| 480 × 272 | HelloRadioSky V15 · RadioMaster TX16S and TX16S Mark II | Touch, wheel and buttons |
| 800 × 480 | RadioMaster TX16S MK3 | Touch, wheel and buttons |

The same Lua file selects the layout at startup. TX16S and Mark II share a simulator target. On PA01, check which radio module is installed. An AFHDS 3 or 4-in-1 link alone cannot carry this tool's MSP requests.

[Compare the four display sizes](dist/BF-Tuner-Radios.png) · [Download the offline theme gallery](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/raw/refs/heads/main/dist/BF-Tuner-Radios.html) · [Interactive T22 preview](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd/raw/refs/heads/main/dist/BF-Tuner-Preview.html)

The screenshots are native EdgeTX simulator captures with sample data. Save the HTML previews locally and open them in a browser. They use captured screens and do not connect to a flight controller.

## Install and try it

1. Unzip [BF-Tuner.zip](dist/BF-Tuner.zip). Merge `SCRIPTS` and `WIDGETS` into the root of the radio's active storage. Keep your [existing settings and backups](docs/testing.md#storage-compatibility). For the tool alone, install [TUNE.lua](dist/TUNE.lua) at `/SCRIPTS/TOOLS/TUNE.lua`. Keep only one copy.
2. With the aircraft disarmed, discover telemetry sensors in the model's **Telemetry** menu. Check for **FM**. The tool waits for a stable disarmed flight mode before displaying settings.
3. Open **SYS → Tools → Betaflight Tuner**. Check the aircraft and the link in **Status**. A blank or unavailable craft name appears as `CRAFT_NAME`. Backups use the FC's unique ID.
4. Try **Back up → Custom 1** first. To edit a value, tap it or turn the wheel and press **ENT**. **Done** updates the draft. **Review → Save to FC** requests a write. Cancel remains the default.
5. Keep power and the radio link stable. After saving, power-cycle the FC and verify the settings in Configurator. If a write is interrupted or verification fails, check the aircraft before doing anything else. A command may already have taken effect.

| Action | Touch | Wheel and keys |
|---|---|---|
| Change page | Swipe or tap an arrow | PAGE + / − |
| Undo one draft value | Tap **Orig** | Hold ENT on that field |
| Review changes | Tap **Review** | Scroll past the first or last field, then press ENT |
| Change logo or theme | Tap the craft name | Hold ENT on the home screen |
| Back or exit | Tap Back or EXIT | EXIT / RTN |

## Backups and telemetry

| Five restore slots · Violet Sync | Read-only flight view · Violet Sync |
|:---:|:---:|
| ![Original, Previous and three saved Custom slots](docs/screenshots/backups.png) | ![Armed status, voltage, link quality, current, RSSI, altitude and speed](docs/screenshots/telemetry.png) |

**Orig** is the value read when the editor opened. **Original** is the snapshot taken before the first confirmed write attempt. **Previous** tracks the state before the latest write or restore attempt. **Custom 1–3** are manual snapshots. Each set belongs to one FC UID, firmware version and PID/rate profile pair.

Only editable **PID, advanced PID, rate and filter values** can be restored. Keep a full Configurator backup for slider positions, profile selection, OSD, VTX and other FC settings. Keep both the A and B files together when moving backups to another radio.

When the tool detects arming, failsafe, missing flight mode or link loss, it stops queuing configuration requests. This cannot prevent arming or recall commands already sent. [EdgeTX standalone tools](https://luadoc.edgetx.org/latest/api-overview/script-types/one-time-scripts/) pause other Lua scripts, and the color firmware also pauses home widget refresh. **Close Tools before flight.** For passive telemetry, add the optional **BF Telemetry** widget to a home screen. It uses the EdgeTX model name and sends no MSP requests.

## 14 themes

Tap the craft name or hold **ENT** on the home screen to open **Appearance**. Choose a theme, replace the default `ACRO` with any four letters from **A–Z**, then select **Save**. For example, `WING` displays **WI** above **NG**. This changes only the logo on the radio. The FC craft name stays the same.

Each home screen below uses a different sample logo. [Open the full-size comparison](docs/screenshots/themes.png).

![Fourteen T22 home screens in two columns. Pulse and Swiss, Apex and Orbit, Terrain and Blueprint, Sorbet and Alloy, Dusk and Black Dial, Hot Pink and V-Fin, Brick and Violet Sync.](docs/screenshots/themes.png)

## Build and verification

Run `python build.py` with Python 3.12 to assemble the two Lua files and SD archive. The optional `--model-names` flag also exports copies with all supported models in the filenames. See [simulator setup and tests](docs/testing.md) and [per-board results](dist/BF-Tuner-test-results.json).

The simulator suite covers 140 wheel/button combinations, 126 touch combinations and 1,260 screen comparisons. A [regression test](ports/filters.py) saves all four dynamic filter limits at zero, reopens the tool and checks both Original and Previous restores byte for byte.

## Credits and license

Thank you to the [Betaflight TX Lua Scripts](https://github.com/betaflight/betaflight-tx-lua-scripts), [Betaflight](https://github.com/betaflight/betaflight/tree/4.5.1), Cleanflight and [EdgeTX](https://github.com/EdgeTX/edgetx/tree/v2.12.6) contributors. The Betaflight Configurator PID, OSD and VTX screens informed how the controls are grouped.

Betaflight Tuner is an independent community project released under the [GNU GPL v3.0](LICENSE). See [NOTICE](NOTICE.md) for the original projects, source references and changes.
