# EssenTune

Independent community project by kim2160 · December 2026 · GPL-3.0-only

[Source, setup guide and issue tracker](https://github.com/kim2160/EssenTune)

## Before use

This experimental build was tested in EdgeTX PC simulators with simulated
Betaflight 4.5.1, 2025.12.5, 2026.6.2 and 2026.12.2 responses.
Physical radio, RF link, flash persistence
and flight behavior remain unverified. Remove propellers, keep the aircraft
disarmed and back up all settings in Betaflight Configurator before use.
Verify settings in Configurator after a power cycle. Close Tools before arming.

Install ESSENTUNE.lua at /SCRIPTS/TOOLS/ESSENTUNE.lua on the radio.
The tool backs up editable PID, advanced PID, rate and filter values only.

## Origins and changes

This project started with the official [Betaflight TX Lua Scripts 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0)
as the reference for the set of controls and MSP over telemetry. Credit goes
to the [Betaflight TX Lua Scripts contributors](https://github.com/betaflight/betaflight-tx-lua-scripts)
for the original GPLv3 project.

The [MSP layouts](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c)
and [rate equations](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/fc/rc.c)
follow Betaflight 4.5.1 and the [later MSP formats](docs/msp-versions.ko.md)
in [2025.12.5](https://github.com/betaflight/betaflight/tree/2025.12.5/src/main),
[2026.6.2](https://github.com/betaflight/betaflight/tree/2026.6.2/src/main) and
[2026.12.2](https://github.com/betaflight/betaflight/tree/2026.12.2/src/main).
These sources credit the Cleanflight and Betaflight
projects and are licensed under GPL version 3 or later.

EssenTune adds its own color layouts, touch and wheel navigation, before/after
review, backup format, restore workflow and telemetry widget. Its test suite
uses the [EdgeTX 2.12.6](https://github.com/EdgeTX/edgetx/tree/v2.12.6)
simulator. EdgeTX firmware and linked simulator binaries are distributed
separately by their respective projects or built locally.

This community project is independent of Betaflight and EdgeTX. This software is
distributed under the GNU General Public License version 3, without warranty.
See the [complete license](https://github.com/kim2160/EssenTune/blob/main/LICENSE).
