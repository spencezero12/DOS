# DOS

A Debian-inspired Unix-like operating system for CC:Tweaked. DOS boots on CraftOS and gives one console a Unix-style filesystem, DSH, cooperative jobs, accounts, services, applications and a package manager.

**1.0.0-dev.1 • development build**
Target [CC:Tweaked 1.116.1 for Fabric 1.20.1](https://modrinth.com/mod/cc-tweaked/version/CYNo3gyS) on an Advanced Computer. Lua 5.2 and the target Cobalt interpreter pass automated tests with simulated devices. Minecraft validation is open in [#1](https://github.com/spencezero12/DOS/issues/1). Use a disposable computer. No stable release has been published.

[Español](docs/es.md) · [User guide](docs/user.md) · [Commands](docs/commands.md) · [Administration](docs/admin.md) · [Architecture and SDK](docs/developer.md) · [Tests](docs/validation.md)

## Try it

In the root directory of a fresh CraftOS computer with HTTP enabled, download the reviewed development bootstrap. The URL below selects an immutable commit. The installer checks the payload before starting setup. Its own trust anchor is the downloaded file.

~~~sh
wget https://raw.githubusercontent.com/spencezero12/DOS/98569a2be451c84745a0af46c265148a874e1b54/install.lua dos-install.lua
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

The browser is a static HTML and text reader. Use `image` to display PNGs on the terminal or a monitor. Discord supports bot reads and confirmed webhook posts. Read [the credential warning](SECURITY.md) first. Use `sudo craftos` to return to CraftOS and `sudo dos-uninstall` for removal.

## Project

The base remains usable without a network. The shell syntax, scheduler, package format, permissions and protocol are DOS-specific. CraftOS can bypass local account controls. Standard Linux binaries, a JavaScript engine, desktop Discord, voice and a general TCP stack are outside this runtime. Hardware compatibility and deployment risks are listed in the [development log](DEVELOPMENT.md).

See [CONTRIBUTING.md](CONTRIBUTING.md), [ROADMAP.md](ROADMAP.md) and the existing [GNU GPL v3 license](LICENSE).
