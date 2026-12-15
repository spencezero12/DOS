# DOS 1.0.0-dev.2

Development build for CC:Tweaked 1.116.1 on Minecraft 1.20.1 Fabric. Use a disposable Advanced Computer. Back up the computer folder with Minecraft stopped. In-game testing and owner review are pending.

## Install and migrate

On fresh CraftOS run the downloaded dos-installer.lua as `dos-installer` with HTTP, or `dos-offline` from the bundle. The standalone file named dos-offline-dev2.lua runs as `dos-offline-dev2`. For a dev.1 upgrade run `sudo craftos` first, then run the **new** installer with argument `update`. Check free space before confirming.

After login, run each command separately.

~~~sh
sudo apt update
sudo apt install dos-desktop-full
startx
~~~

F1 opens the launcher. F12 returns to DSH. Future builds on develop can be checked with `dos-update check` and staged through `sudo dos-update`. An update backs up the previous tree, replaces the core and refreshes installed native modules. Run `sudo apt update` after reboot. Use `startup single` from CraftOS for recovery.

## Changes

- Added an optional desktop with a compositor, virtual desktops, per-user settings, file manager, editor, terminal and Software Center.
- Added DPX surfaces, scaling, adaptive standalone palettes, dithering and differential presentation. The standard terminal has six semigraphic positions per character, two colors per character and a common palette.
- Added a Speaker mixer and media controls. Optional PC tools convert images and audio.
- Added a static graphical browser and an authorized Discord bot interface. Use a trusted private world and restricted test bot only. Never enter personal tokens. Live Discord tests, voice, JavaScript and an extra Fabric renderer remain outside this build.
- Added SDK examples, optional package delivery and installation, network and UI simulations.

See the [Spanish installation guide](https://github.com/spencezero12/DOS/blob/develop/docs/es.md), [desktop reference](https://github.com/spencezero12/DOS/blob/develop/docs/desktop.md) and [acceptance checklist](https://github.com/spencezero12/DOS/blob/develop/docs/validation.md).
