# DOS

A Debian-inspired Unix-like operating system for CC:Tweaked. DOS boots on CraftOS and gives one console a Unix-style filesystem, DSH, cooperative jobs, accounts, services, applications and a package manager.

**1.0.0-dev.3 • development build**
Target [CC:Tweaked 1.116.1 for Fabric 1.20.1](https://modrinth.com/mod/cc-tweaked/version/CYNo3gyS) on an Advanced Computer. Lua 5.2 and the target Cobalt interpreter pass automated tests with simulated devices. Minecraft validation is open in [#1](https://github.com/spencezero12/DOS/issues/1). Use a disposable computer. No stable release has been published.

[Instalar y actualizar en español](docs/es.md) · [Desktop and media](docs/desktop.md) · [User guide](docs/user.md) · [Commands](docs/commands.md) · [Administration](docs/admin.md) · [Architecture and SDK](docs/developer.md) · [Tests](docs/validation.md)

[Performance measurements and profiles](docs/performance.md) · [Fabric and Discord studies](docs/extensions.md)

## Upgrade an existing system

On dev.1 back up the computer folder, run `sudo craftos` and download the following new installer from the CraftOS root. Enter the commands separately.

~~~sh
cd /
wget https://raw.githubusercontent.com/spencezero12/DOS/b4450933a93c0f5a19c522b6a6ae85cd1790a12e/install.lua dos-next.lua
dos-next update
~~~

Check the version and confirm the backup. On dev.2 and later, exit DDE with F12, run `dos-update check` and then `sudo dos-update` to follow develop. After a successful reboot use `sudo apt update` and `sudo apt upgrade`. See [recovery and trust boundaries](docs/admin.md).

## Fresh installation

In the root directory of a fresh CraftOS computer with HTTP enabled, download the reviewed development bootstrap. The URL below selects an immutable commit. The installer checks the payload before starting setup. Its own trust anchor is the downloaded file.

~~~sh
wget https://raw.githubusercontent.com/spencezero12/DOS/b4450933a93c0f5a19c522b6a6ae85cd1790a12e/install.lua dos-install.lua
dos-install
~~~

For offline use, run `python3 tools/build.py` from a checkout with Python 3.10+ on a desktop, then copy `dist/dos-offline.lua` to the computer and run `dos-offline`. Alternatively download the review artifact of a successful [workflow run](https://github.com/spencezero12/DOS/actions). The build includes the default package catalog. No extra Minecraft mod is required for DOS.

Set the hostname, choose English or Spanish, create an administrator and set two unique passwords. Setup changes `/startup.lua` only after confirmation, then reboots. The prior startup is backed up. Log in as the new administrator.

~~~sh
echo "Hello $USER" > note
cat note | grep Hello
sudo apt update
sudo apt install hello
hello
browser https://example.com
~~~

## Optional desktop

After login, use the default catalog to install all desktop components.

~~~sh
sudo apt update
sudo apt install dos-desktop-full
startx
~~~

F1 opens the launcher. On an upgraded Advanced Computer, select Settings → Profile → Performance. Use `dpx calibrate` in DSH to test input. F12 returns to the console. `dde --autostart on` enables per-user startup. `dde --monitor right` uses a connected Advanced Monitor. `dde --safe-mode` starts without the saved layout. Add a Speaker for audio. See [DDE, DPX and DAS](docs/desktop.md) for individual packages, controls and display limits.

The graphical browser reads static HTML and text. Photos previews and saves original images. The graphical Discord client uses a restricted bot session with explicit writes. Both DSH and the desktop support confirmed webhook posts without a bot. Read [the credential warning](SECURITY.md) first. Use `sudo craftos` to return to CraftOS and `sudo dos-uninstall` for removal.

## Project

The base remains usable without a network. The shell syntax, scheduler, package format, permissions and protocol are DOS-specific. CraftOS can bypass local account controls. Standard Linux binaries, a JavaScript engine, desktop Discord, voice and a general TCP stack are outside this runtime. Hardware compatibility and deployment risks are listed in the [development log](DEVELOPMENT.md).

See [CONTRIBUTING.md](CONTRIBUTING.md), [ROADMAP.md](ROADMAP.md) and the existing [GNU GPL v3 license](LICENSE).
