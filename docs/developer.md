# Architecture and SDK

## Target

The reference [Fabric build CYNo3gyS](https://modrinth.com/mod/cc-tweaked/version/CYNo3gyS) corresponds to [CC:Tweaked 1.116.1 for 1.20.1](https://github.com/cc-tweaked/CC-Tweaked/tree/018ce7c8a5cab989204d8dfd8c00cb2daae523e2). Its build specifies Cobalt 0.9.6. DOS uses the [CC Lua subset](https://tweaked.cc/reference/feature_compat.html), yielding protected calls, bit32, table.pack/unpack and environment-aware text-only load. No native Lua extensions are required in Minecraft.

| Interface | Use |
| --- | --- |
| [fs](https://tweaked.cc/module/fs.html), [os](https://tweaked.cc/module/os.html) | Binary reads and writes, space checks, directory moves, computer IDs, uptime, epoch, timers and events |
| [term](https://tweaked.cc/module/term.html), [monitor](https://tweaked.cc/peripheral/monitor.html) | Dynamic dimensions, color detection, palette, blit, cursor and scale |
| [peripheral](https://tweaked.cc/module/peripheral.html), [disk](https://tweaked.cc/module/disk.html) | Name, type and method discovery, drive attachment |
| [http](https://tweaked.cc/module/http.html), [rednet](https://tweaked.cc/module/rednet.html) | GET and POST with timeout and redirect controls, modem messages |
| [textutils](https://tweaked.cc/module/textutils.html) | Compact local tables and package JSON. Fresh tables for empty arrays avoid repeated-reference serialization errors. |
| [redstone](https://tweaked.cc/module/redstone.html), [turtle](https://tweaked.cc/module/turtle.html) | Digital I/O and optional turtle status |

## Runtime boundaries

The installer builds the logical FHS at /dos. Physical /dos/home/sam becomes /home/sam. Internal dot paths at the host installation root are reserved. /dos/.system holds the version, immutable module sources, boot helpers and built-in package catalogs. The online base retrieves installed modules on demand. Offline builds use a shared read-only module store. rootfs holds only seed configuration. /bin is populated from the command registry without hundreds of 500-byte minimum allocations. /sbin/init points to the Lua implementation. Device, process and system views include /dev/null, /proc/uptime, /proc/version and /sys/hostname. Disk mappings are read-only. Logical links and owner/mode records are stored in /dos/.metadata. Symbolic links resolve within the DOS namespace with a depth bound. The physical startup loader and removal utility are the two host entry points.

Startup enters src/boot/main.lua. A shared context D binds modules, keeping the scheduler in process, access control in filesystem and security, and service management in services. Command groups register small functions through D.cmd. Separate top-level kernel binaries and duplicate rootfs program copies would consume space without improving isolation. Optional image and PNG code is loaded on demand.

A task owns a PID, PPID, user, working directory, environment, state, logical tick counter and job result. A single dispatcher consumes host events. The foreground task owns input. Managed timers, in-flight HTTP events and IPC route to their owners. Device events can be observed by several waiting tasks. A bounded internal queue wakes new processes and delivers directed messages. Signal handling supports STOP, CONT and TERM. nice changes dispatch order only. Foreground builtins run inside the console coroutine. Background pipelines get separate tasks. Pending IPC is event-based and can be lost when a receiver waits for a different filter. Programs must yield. There is no preemptive multitasking, memory protection, virtual memory, hardware privilege or binary compatibility with Linux.

A device adapter records actual names, peripheral types and methods. Hotplug refreshes discovery. Printers, speakers and inventories are discoverable through this interface. DAS manages optional speaker playback. Printing and inventory management remain future work. To add a driver, gate calls by device type and method, use peripheral and peripheral_detach events and add missing-device tests. Never assume a fixed terminal size.

## Write an app

Copy [hello.lua](../sdk/hello.lua) into the DOS home and invoke lua hello.lua. For a command, prepend a line containing #!dos-lua, install it at /usr/bin/NAME in a package or make a local file executable with chmod 700. A bare command file without the marker is DSH. Use ./NAME for a local executable. The input arguments are in arg and piped bytes in stdin. print appends to buffered output. Returning a number sets the exit status. Text-mode Lua only. Conventional CraftOS programs requiring unrestricted fs, shell or host globals need an explicit port. Use CraftOS directly for trusted host programs.

~~~lua
#!dos-lua
local file = arg[1] or "note"
dos.fs.write(file, stdin)
print(dos.users.name, #dos.fs.read(file))
return 0
~~~

| SDK | Contract |
| --- | --- |
| dos.process | pid and ppid. send(pid, string) queues up to 4096 bytes for the same UID or root. |
| dos.events | sleep(seconds) yields. receive() waits for IPC and returns sender ID and bytes. |
| dos.fs | read(path), write(path, bytes, append), list(path), stat(path), exists(path), mkdir(path) and temp(). Temporary names are reclaimed on normal task/session exit. |
| dos.term | size() returns character columns and rows. |
| dos.tui | page(title, text) and menu(title, labels) in foreground. A menu returns a one-based index or nil. |
| dos.net | get(url) gives bounded bytes, subject to DOS and host policy. |
| dos.users | name, uid and gid of the caller. |
| dos.config | get(key) reads an environment variable. |
| dos.services | status(name) returns a status line. |
| dos.devices | list() returns detected names. |
| dos.packages | list() reads the installed record table. |
| dos.log | Call dos.log(message) with non-sensitive text. |

Runtime errors propagate to DSH. Treat the API as experimental until version 1.0. Run tests and confirm integration behaviour before relying on a contract.

## Packages and publishing

A .dospkg is one UTF-8 JSON object. The stable [catalog](../repository/stable/Packages.json) contains complete examples. The package name starts with a lowercase ASCII letter and may contain lowercase letters, digits and hyphens. Version is three numeric fields of up to four digits each. Architecture is cc. Maintainer, License and Description are strings. Depends, Recommends and Conflicts are arrays of package names. Dependencies are by name. Version constraints are not interpreted.

Files maps approved absolute names to text contents. The allowed destinations are single filenames under /usr/bin, /usr/share and /etc/opt. No traversal, install hooks, links or arbitrary root paths. At most 64 files, 32768 bytes each, 65536 bytes total. Installed-Size is the sum of UTF-8 bytes. For SHA256 concatenate sorted paths, each followed by a zero byte, the decimal byte length, another zero byte and the exact content. Metadata is outside that checksum. The index specifies Channel and a Packages array.

~~~sh
python3 tools/package.py metadata.json my-command.dospkg
python3 tools/check.py
~~~

Start from a catalog object with your own metadata and payload. Validate and install locally in a disposable computer. Submit the reviewed object to testing with its dependency, conflict, configuration and removal tests. A channel promotion requires review. Keep stable, testing and unstable separate. The resolver stages a plan, rejects ownership conflicts and cycles and journals old file contents plus status before committing. No maintenance scripts execute. System updates use `dos-update` or the pinned installer. See [the desktop reference](desktop.md) for the optional packages.

## Build and pin

The root manifest lists source paths. The distribution manifest records their hashes. After changing the layout, editing native package code or updating `packages/desktop.json`, run `python3 tools/catalog.py` to regenerate the base manifest, optional list and trusted package digests. Use Python 3.10+, Lua 5.2 with luac or texlua with texluac. Run python3 tools/check.py and inspect dist/SHA256SUMS. The optional Cobalt pass uses a JDK 17+, curl and sha256sum via sh tools/cobalt.sh. The pinned ROM components and Cobalt JAR are test inputs only. Never include them in a release.

Commit payload changes first. On the same verified tree run python3 tools/build.py --pin COMMIT_SHA with that full commit ID. Commit the revised install.lua separately. The source revision must be reachable before inviting users to download. The bootstrap includes a verifier because fetching an unverified hash implementation would undermine the check. Cross-check its constants against the module and use the corruption tests. Update the guide to the reviewed bootstrap commit after verification. The workflow only produces review artifacts. It has no release credentials.

## Desktop and multimedia SDK

The `dos` object is prebound inside a DOS application. Install `dos-desktop-full` to exercise every interface. Inside DDE open Terminal and run `lua studio.lua` after copying the [working Studio example](../sdk/desktop/studio.lua) into the home directory. It creates a window, draws a landscape, selects an image or audio file, controls sound and copies status. Run [sky.lua](../sdk/desktop/sky.lua) the same way to create a P6 wallpaper. It refuses to overwrite `sky.ppm`. A minimal window needs only a callback.

~~~lua
local s=dos.gfx.createSurface(128,96)
s:clear(0x191820)
s:fillRect(15,10,95,76,0x302b39)
s:circle(64,48,20,0x9278b5,true)
s:text(49,45,"HELLO",0xeeeeee)
dos.window.open("Greeting",function(ui)
    ui:image(1,2,s,ui.w,ui.h-1)
    ui:button(1,1,"Hello",function()
        dos.notifications.show("Hello from DDE",true)
    end)
end)
~~~

| Interface | Contract |
| --- | --- |
| `dos.gfx` | `createSurface(w,h,rgb)` creates a packed surface. Coordinates start at one. `present(s)` presents a foreground DSH surface outside DDE. Inside DDE use `ui:image`. |
| Surface | `:clear`, `:clip`, `:getPixel`, `:setPixel(x,y,rgb,alpha)`, `:drawLine(x1,y1,x2,y2,rgb,aa)`, `:fillRect`, `:drawRect`, `:circle`, `:ellipse`, `:polygon`, `:curve`, `:gradient`, `:text`, `:sprite`, `:fit`, `:release`. Alpha ranges from 0 to 1. The [engine](../src/graphics/dpx.lua) defines argument order and limits. |
| `dos.display` | `size(mode)` returns cols, lines, width, height, virtualWidth and virtualHeight. Width and height count sextant positions. |
| `dos.window` | `open(title,draw,event)` returns a window ID. The optional callback receives event name, key or button, local x/y, double-click flag and modifiers. Each window has a task. Use callbacks for controls instead of nested host input. |
| `dos.gui` | `layout(kind,x,y,w,h,count,columns)` returns rectangles for row, column or grid. Position widgets absolutely with x,y. The drawing facade provides `ui.w`, `ui.h` and methods `:label`, `:button`, `:check`, `:progress`, `:list`, `:icon`, `:table`, `:tabs`, `:colors`, `:image`, `:ask`, `:menu`, `:pick` and `:close`. Ink strings use hexadecimal blit digits. |
| `dos.image` | `load(path)` and `decode(bytes)` return a surface. Original bytes can be read with `dos.fs.read`. |
| `dos.input` | `key("enter")` returns the platform key code. Handle key, char, paste and pointer events in the window callback. |
| `dos.clipboard` | `get()` and `set(text)` share up to 4,096 text bytes with other desktop clients. Keep secrets out. |
| `dos.notifications` | `show(text,sound)` posts to the active session. Sound depends on DAS, preferences and a Speaker. |
| `dos.desktop` | `workspace()` returns a number. `wallpaper(path)` validates a local image and changes the current workspace. |
| `dos.audio` | `local track=dos.audio.open(path)` then `track.setVolume(0.5)`, `track.play()` and `track.stop()`. Volume is 0–1 per SDK channel. DAS owns the output. |
| `dos.media` | `status()` returns the device, playback and volume status. |

`python3 tools/build.py` creates `dist/studio.dospkg` from the example. Transfer it to the DOS home, install `dde` and `das` first, run `sudo dpkg -i studio.dospkg` in DSH and launch `studio` from the graphical terminal. The demo runs in the existing application environment. This is also how to package your own command with `tools/package.py`, a `#!dos-lua` header and the ordinary Files map. Never include a private credential.

Native modules have a different trust boundary. Only the base catalog's approved paths, module digests and package hashes can load through `D.ext`. A metapackage has dependencies and an empty payload. The online installer pins a source revision and APT retrieves selected modules when needed. Offline setup preloads 17 module sources. APT verifies their bytes and exposes read-only files under `/usr/share` through the VFS while installed. Removal drops these logical files and retains the immutable sources for offline reinstall. Boot and repair can migrate between layouts. Ordinary applications cannot turn a new package name into a native extension by setting a source field.
