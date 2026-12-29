# EdgeTX Betaflight Tuner for Color LCDs

Independent community project by kim2160 · December 2026 · GPL-3.0-only

[Source, setup guide and issue tracker](https://github.com/kim2160/edgetx_betaflight_tuner_colorlcd)

## Before use

This experimental build was tested in EdgeTX PC simulators with a simulated
Betaflight 4.5.1 flight controller. Physical radio, RF link, flash persistence
and flight behavior remain unverified. Remove propellers, keep the aircraft
disarmed and back up all settings in Betaflight Configurator before use.
Verify settings in Configurator after a power cycle. Close Tools before arming.

Copy only the SCRIPTS and WIDGETS directories to the radio's active storage.
The optional BF Telemetry widget is read-only. Keep your existing backup files.
The tool backs up editable PID, advanced PID, rate and filter values only.

## Origins and changes

This project started with the official [Betaflight TX Lua Scripts 1.8.0](https://github.com/betaflight/betaflight-tx-lua-scripts/releases/tag/1.8.0)
as the reference for the set of controls and MSP over telemetry. Credit goes
to the [Betaflight TX Lua Scripts contributors](https://github.com/betaflight/betaflight-tx-lua-scripts)
for the original GPLv3 project.

The [MSP layouts](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/msp/msp.c)
and [rate equations](https://github.com/betaflight/betaflight/blob/4.5.1/src/main/fc/rc.c)
follow Betaflight 4.5.1. These sources credit the Cleanflight and Betaflight
projects and are licensed under GPL version 3 or later.

The tuner adds its own color layouts, touch and wheel navigation, before/after
review, backup format, restore workflow and telemetry widget. Its test suite
uses the [EdgeTX 2.12.6](https://github.com/EdgeTX/edgetx/tree/v2.12.6)
simulator. EdgeTX firmware and linked simulator binaries are distributed
separately by their respective projects or built locally.

This community project is independent of Betaflight and EdgeTX. This software is
distributed under the GNU General Public License version 3, without warranty.
The complete license is in LICENSE in the source tree and BF-Tuner-Docs/LICENSE.txt
in the SD archive.
