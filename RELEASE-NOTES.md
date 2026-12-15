# DOS 1.0.0-dev.3

Development build for CC:Tweaked 1.116.1 on Minecraft 1.20.1 Fabric. Use a disposable Advanced Computer. Back up the computer folder with Minecraft stopped. In-game testing and owner review are pending.

## Install and migrate

On fresh CraftOS run the downloaded dos-installer.lua as `dos-installer` with HTTP, or `dos-offline` from the bundle. The standalone file named dos-offline-dev3.lua runs as `dos-offline-dev3`. For a dev.1 upgrade run `sudo craftos` first, then run the **new** installer with argument `update`. Check free space before confirming.

After login, run each command separately.

~~~sh
sudo apt update
sudo apt install dos-desktop-full
startx
~~~

F1 opens the launcher. F12 returns to DSH. Future builds on develop can be checked with `dos-update check` and staged through `sudo dos-update`. An update backs up the previous tree, replaces the core and refreshes installed native modules. Run `sudo apt update` after reboot. Use `startup single` from CraftOS for recovery.

## Changes

- Use Settings → Profile → Performance on the built-in screen. An upgrade keeps prior tuning as Custom. Run `dpx calibrate` in DSH to inspect the pointer.
- DFR reuses window layers and suppresses redundant draws. Frame targets and virtual dimensions are software settings.
- Browser 2 supports on-demand previews and cancelling a pending result. Photos and image add quality controls.
- Webhook posts require confirmation and a trusted private world. No personal account login is included.

Read the [measurements](https://github.com/spencezero12/DOS/blob/develop/docs/performance.md) before comparing with a real device.

See the [Spanish installation guide](https://github.com/spencezero12/DOS/blob/develop/docs/es.md), [desktop reference](https://github.com/spencezero12/DOS/blob/develop/docs/desktop.md) and [acceptance checklist](https://github.com/spencezero12/DOS/blob/develop/docs/validation.md).
