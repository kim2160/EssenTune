# EssenTune V1.2 Beta 2

**Essential tuning, right on your radio.**

Adjust Betaflight settings on a color EdgeTX radio with touch, the wheel or buttons. One Lua file covers four screen sizes and automatically detects MSP API 1.46–1.49.

[**Download ESSENTUNE.lua**](https://github.com/kim2160/EssenTune/releases/download/v1.2.0-beta.2/ESSENTUNE.lua) · [Release notes](https://github.com/kim2160/EssenTune/releases/tag/v1.2.0-beta.2) · [한국어 안내](README.ko.md) · [14 themes](#14-themes)

EssenTune started with the official [Betaflight TX Lua Scripts 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0). We used its settings and MSP communication as a starting point and built a new interface for color radios. You can compare all three axes, see the original value beside each edit, review changes together and keep a separate set of backups for each aircraft.

| Home · V-Fin | PID gains · V-Fin |
|:---:|:---:|
| ![Home with a custom WING monogram, telemetry and ten menu choices](docs/screenshots/home.png) | ![Roll P changed from 45 to 46 and Pitch I from 84 to 85, with the original values visible](docs/screenshots/pids.png) |

> [!WARNING]
> **Beta for bench testing.** Tests used EdgeTX 2.12.6 PC simulators and [simulated responses for four Betaflight versions](dist/EssenTune-firmware-tests.json). Physical radios, RF transmission, flash persistence and flight behavior remain unverified. Remove propellers, keep the aircraft disarmed and make a full backup in Betaflight Configurator. Exit the tool before arming.

## New in V1.2 Beta 2

- Fixed intermittent save errors when replies arrive late. EssenTune checks the aircraft ID and disarmed state again after the SD backup and filters rapid double taps on Review and Save.
- Back up and restore up to 13 setting groups, including VTX, SD OSD and Battery. **Create a fresh backup after upgrading from Beta 1.**

## Getting started

- [Practice with Nova 5](#practice-without-an-aircraft) from **Appearance → Start Demo**. Try edits, saves and restores without connecting an aircraft.
- [Open the second home page](#two-home-pages) for GPS Rescue, GPS PIDs, Battery, Failsafe and Receiver. Compatible ADC voltage sensors now expose **VBAT Scale**.
- [Leave the tool running between batteries](#reconnecting-and-switching-aircraft). When the link drops during setup, EssenTune clears previews and unsaved edits. If the link stays up but a status reply is late, it retries the check once.

## What you can change

- **PIDs and Rates** — Compare Roll, Pitch and Yaw, adjust feedforward and the D limits for your firmware, and preview rate and throttle curves.
- **Tuning and Filters** — Edit tuning sliders, gyro and D-term filters, notches and available RPM filter settings. Applying sliders can recalculate other values.
- **Profiles, OSD and VTX** — Activate an existing PID or rate profile in **Profiles**. Use **Rates** to edit the selected rate profile. In **OSD**, move and toggle 18 SD elements and choose the profiles that show each one. This does not switch the active OSD profile. Band letters and names come from the [FC's VTX table](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c#L2225-L2247). Select a band to see its name on smaller screens. If a name is unavailable, the radio shows its table index, such as `#5`. Changing the video channel or power can interrupt the video link.
- **Battery** — Set cell voltage thresholds and capacity. On an FC with a supported ADC voltage sensor, **VBAT Scale** calibrates the voltage reading across all battery profiles.
- **Appearance** — Preview 14 themes, customize the four-letter logo or start a practice session with a virtual aircraft.

| Rate preview · Hot Pink | Review before writing · Hot Pink |
|:---:|:---:|
| ![Rate coefficients and simulated roll response curve](docs/screenshots/rates.png) | ![Three PID edits with original and proposed values and a separate confirmation button](docs/screenshots/review.png) |

## Check compatibility

Use an ExpressLRS or Crossfire link that carries CRSF telemetry and MSP. Open **Status** to check the flight controller (FC) firmware and API detected by EssenTune.

| Betaflight | 4.5.x | 2025.12.x | 2026.6.x | 2026.12.x |
|---|---|---|---|---|
| MSP API | 1.46 | 1.47 | 1.48 | 1.49 |

Unsupported or mismatched firmware blocks editing. On API 1.49, EssenTune blocks GPS Rescue saves when AP hover is set to Auto to preserve the current value. [Compare firmware versions in Korean](docs/msp-versions.ko.md)

| EdgeTX display | Simulator targets and radio models | Controls |
|---|---|---|
| 320 × 240 | FlySky ProArt PA01 | Wheel and buttons |
| 480 × 320 | Jumper T22, T15, T15 H7, T15 Pro · RadioMaster TX15, GX15 | Touch, wheel and buttons |
| 480 × 272 | HelloRadioSky V15 · RadioMaster TX16S and TX16S Mark II | Touch, wheel and buttons |
| 800 × 480 | RadioMaster TX16S MK3 | Touch, wheel and buttons |

The same Lua file selects the layout at startup. TX16S and Mark II share a simulator target. On PA01, check which radio module is installed. An AFHDS 3 or 4-in-1 link alone cannot carry this tool's MSP requests.

[Compare the four display sizes](dist/EssenTune-Radios.png) · [Download the offline theme gallery](dist/EssenTune-Radios.html) · [Interactive T22 preview](dist/EssenTune-Preview.html)

The T22 preview includes 64 native EdgeTX simulator captures per theme. Save the HTML previews locally and open them in a browser. The previews use sample data and do not connect to a flight controller.

## Install and try it

1. Download [**ESSENTUNE.lua**](https://github.com/kim2160/EssenTune/releases/download/v1.2.0-beta.2/ESSENTUNE.lua) and copy it to `/SCRIPTS/TOOLS/ESSENTUNE.lua` on your radio’s SD card. This is the only file you need.
2. With the aircraft disarmed, use **Telemetry → Discover new sensors** in the model settings. Look for **FM**, the CRSF flight mode sensor.
3. Open **SYS → Tools → EssenTune**. Check the aircraft and the link in **Status**. A blank or unavailable craft name appears as `CRAFT_NAME`. Backups use the FC's unique ID.
4. Try **Back up → Custom 1** first. To edit a value, tap it or turn the wheel and press **ENT**. **Done** updates the draft. **Change Review → Save to FC** requests a write. Cancel remains the default.
5. Keep power and the radio link stable. After saving, power-cycle the FC and verify the settings in Configurator. If a write is interrupted or verification fails, check the aircraft before doing anything else. A command may already have taken effect.

### Practice without an aircraft

Leave the aircraft powered off. Tap the craft name or [**Appearance**](docs/screenshots/appearance.png), then **Start Demo**. With buttons, hold **ENT** on the home screen, release it, press **ENT** once to finish browsing themes, turn the wheel one step back and press **ENT**.

Look for **DEMO** and **Nova 5**. Try **Change Review → Save in Demo**, switch profiles or practice using all five backup slots. Settings, appearance changes and backups stay in memory. The demo stores slider positions without recalculating gains or simulating flight.

![Nova 5 demo on a T22 showing both home pages, VBAT Scale with its original value and the Exit Demo prompt](dist/EssenTune-Demo.png)

From the first home page, press **EXIT / RTN** or choose **Appearance → Exit Demo**. Select **Exit Demo** to clear the session or **Cancel** to keep practicing. A detected link connection, disconnection, arming or failsafe ends the session automatically. Demo changes never go to the real FC or the SD card.

### First launch and connection

The default theme is **Pulse**. With **NO LINK**, open **Status** to check the connection or tap **Appearance** to choose a theme and logo. Hold **ENT** to open Appearance on a button-only radio. Aircraft settings, backup and restore stay locked.

Leave the tool on its home screen to sync when the aircraft connects. If no FM sensor is configured, a stable link for 0.5 seconds starts a direct **MSP** check. Initial sync requires two disarmed replies with matching aircraft and profiles. With a configured FM sensor that has never reported a mode, selecting a setting requests a direct check. An expired FM signal never triggers an automatic fallback. Checks repeat while editing and before each write.

Initial sync preloads the first home page. Each subsequent visit checks aircraft ID, profiles and flight status, then reads the selected settings. **Profiles** uses the latest status reply directly. Previews stay read-only until live values arrive. **Orig** reflects the latest read.

### Two home pages

Tap `PAGE 1/2 >` at the bottom right to open the second home page and `< PAGE 2/2` at the bottom left to go back. The page number and large chevron share one touch area. You can also swipe horizontally or press PAGE.

![Pulse home pages with the next arrow on the right and the return arrow on the left](dist/EssenTune-Home.png)

**GPS Rescue**, **GPS PIDs**, **Battery**, **Failsafe** and **Receiver** load on demand. Backups include each of these groups when the FC supplies valid settings. Rescue sanity checks and arming without a GPS fix are read-only. The Stage 2 procedure is set separately in Failsafe. Choosing GPS Rescue there requires the FC to report the mode and a valid configuration. This check cannot verify a safe return. Receiver writes omit the ELRS binding UID. Power cycle after Battery, Failsafe and Receiver changes. [Official Lua comparison in Korean](docs/official-comparison.ko.md)

**Battery → VBAT Scale** appears as the fifth field only when the FC uses ADC voltage sensing and returns valid calibration data. The four other fields remain available without that data. On API 1.48 and 1.49 the cell thresholds and capacity apply to the active battery profile. **VBAT Scale affects every profile** and leaves the current sensor unchanged.

**Rates → Rate type** asks for confirmation before replacing the nine axis coefficients with the defaults from TX Lua for that type. Throttle settings stay intact. Switching back before saving restores the original coefficients.

**OSD** supports visibility and position for 18 SD elements. Tap the map, or press ENT then PAGE. Tap or drag on the grid, or switch axes with PAGE and move with the wheel. Press **Done** to stage the change and **Change Review** to review one element at a time. The grid shows anchors. PAL uses 30×16, NTSC and new AUTO placements use 30×13.

### Reconnecting and switching aircraft

| Link lost · NO LINK | Link still up · Reconnecting |
|:---:|:---:|
| ![Offline home with aircraft settings locked](docs/screenshots/offline.png) | ![A read-only check pauses editing while the FC confirms its identity and flight status](docs/screenshots/reconnect.png) |

You can leave EssenTune running on the radio between batteries or aircraft. During disarmed setup, **NO LINK** clears cached settings and unsaved edits and returns you to the offline home. When the next aircraft connects, EssenTune checks its identity and starts a fresh sync, even if it is the same aircraft. Settings stay locked if EssenTune detects arming, failsafe, an unknown flight state or an interrupted write.

Open [**Status**](docs/screenshots/status-api49.png) to check the build, firmware and API version. **NO FM** means the radio has a link but no fresh flight mode reading.

If the radio link stays up but an identity or status request times out during connection or menu entry, **Reconnecting...** indicates one read-only retry. During direct MSP editing, a status reply later than 750 ms also triggers this check. Editing pauses until two fresh checks confirm the same aircraft ID, profiles and disarmed state. Success returns you to your draft. **Cancel** discards the draft and returns home. A second failure shows the error. Save, backup and restore operations never resume automatically.

Direct checks are periodic and cannot detect every change between responses. Keep the propellers off, keep ARM off and exit the tool before flight. A successful readback does not verify that the settings survive a power cycle.

### Controls

| Action | Touch | Wheel and keys |
|---|---|---|
| Change page | Swipe or tap an arrow | PAGE + / − |
| Undo one draft value | Tap **Return Orig** | Hold ENT on that field |
| Review changes | Tap **Change Review** | Scroll past the first or last field, then press ENT |
| Change logo or theme | Tap the craft name | Hold ENT on the home screen |
| Back or exit | Tap Back or EXIT | EXIT / RTN |

## Backups and telemetry

| Five restore slots · Violet Sync | Read-only flight view · Violet Sync |
|:---:|:---:|
| ![Original, Previous and three saved Custom slots](docs/screenshots/backups.png) | ![Armed status, voltage, link quality, current, RSSI, altitude and speed](docs/screenshots/telemetry.png) |

**Orig** is the value read when the editor opened. **Original** is the snapshot taken before the first confirmed write attempt. **Previous** tracks the state before the latest write or restore attempt. **Custom 1–3** are manual snapshots. Each set belongs to one FC UID, exact firmware version, PID and rate profile pair, and active battery profile where supported. A manual backup reads the FC. Save your edits to the FC first if you want them in the backup.

**Upgrading from Beta 1?** Beta 2 uses the V2 backup format. Earlier files remain on the card but do not appear in Restore. Use **Back up → Custom 1** to save the current FC settings.

**Back up** reads up to 13 groups from the active configuration. These cover PIDs, advanced PID, rates and rate type, filters, tuning sliders, SD OSD positions and visibility, VTX settings, GPS Rescue, GPS PIDs, battery thresholds and capacity, ADC voltage scale, failsafe and receiver controls. The tool shows skipped groups. If an optional group becomes available later, Original records its first available value before a write and retains previously saved groups. Full reads can make saves slower. Keep a full Configurator backup for settings outside EssenTune.

**Restore** compares a slot with live values. Review every page before confirming. The tool rechecks the aircraft, active profiles and disarmed state and verifies the result after saving. It reapplies gains and filters after slider recalculation, verifies the VTX band and power rows, and excludes receiver binding data. A VTX change can interrupt video. Check the link and any power-cycle notice before flying.

Use **PAGE**, a swipe, or the bottom arrows in Restore to browse saved PID/rate pairs. Selecting a slot for another pair first asks to activate that pair. Reopen Restore and review the settings separately. Battery profiles stay separate. Keep both A and B files together when moving backups to another radio.

When the tool detects arming, failsafe, missing flight mode or link loss, it stops queuing configuration requests. This cannot prevent arming or recall commands already sent. [EdgeTX standalone tools](https://luadoc.edgetx.org/latest/api-overview/script-types/one-time-scripts/) pause other Lua scripts, and the color firmware also pauses home widget refresh. **Close Tools before flight.**

## 14 themes

Tap the craft name or hold **ENT** on the home screen to open **Appearance**. Tap or slide across the color strip, or turn the wheel for an instant preview. Press **ENT** to finish browsing with the wheel. Replace the default `ACRO` with any four letters from **A–Z**, then select **Save**. For example, `WING` displays **WI** above **NG**. The FC craft name stays the same. **Apply in Demo** lasts only until the demo ends.

Each home screen below uses a different sample logo. [Open the full-size comparison](docs/screenshots/themes.png).

![Fourteen T22 home screens in two columns. Pulse and Swiss, Apex and Orbit, Terrain and Blueprint, Sorbet and Alloy, Dusk and Black Dial, Hot Pink and V-Fin, Brick and Violet Sync.](docs/screenshots/themes.png)

## Build and verification

Run `python build.py` with Python 3.12 to build `dist/ESSENTUNE.lua`. The optional `--model-names` flag creates a second copy with the supported model names in its filename. See [simulator setup and tests](docs/testing.md) and [per-board results](dist/EssenTune-test-results.json).

The simulator suite covers 140 wheel/button combinations, 126 touch combinations and 1,260 screen comparisons across ten targets and 14 themes. [Firmware tests](dist/EssenTune-firmware-tests.json) exercise saves and all five restore slots across four API versions with and without FM.

[Extended restore tests](ports/restore_all.lua) cover all 13 groups, all 18 OSD elements, a receiver that was rebound after backup, slider recalculation, stale calibration data, changed VTX power tables and separate profile switching.

[Reconnection tests](ports/reconnect_check.lua) delay or drop MSP replies and check that drafts resume only after the aircraft, profiles and disarmed state match. [Power-cycle tests](ports/power_cycle.lua) simulate 12 consecutive aircraft swaps in one session and check that EssenTune never repeats an interrupted write. A [filter regression test](ports/filters.py) checks Original and Previous restores byte for byte after saving all four dynamic filter limits at zero.

## Credits and license

Thank you to the [Betaflight TX Lua Scripts](https://github.com/betaflight/betaflight-tx-lua-scripts), [Betaflight](https://github.com/betaflight/betaflight/tree/4.5.1), Cleanflight and [EdgeTX](https://github.com/EdgeTX/edgetx/tree/v2.12.6) contributors. The Betaflight Configurator PID, OSD and VTX screens informed how the controls are grouped.

EssenTune is an independent community project released under the [GNU GPL v3.0](LICENSE). See [NOTICE](NOTICE.md) for the original projects, source references and changes.
