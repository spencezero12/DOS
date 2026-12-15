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

The installer builds the logical FHS at /dos. Physical /dos/home/sam becomes /home/sam. Internal dot paths at the host installation root are reserved. /dos/.system holds the version, immutable module sources, boot helpers and built-in package catalogs. The build uses one source copy. rootfs holds only seed configuration. /bin is populated from the command registry without hundreds of 500-byte minimum allocations. /sbin/init points to the Lua implementation. Device, process and system views include /dev/null, /proc/uptime, /proc/version and /sys/hostname. Disk mappings are read-only. Logical links and owner/mode records are stored in /dos/.metadata. Symbolic links resolve within the DOS namespace with a depth bound. The physical startup loader and removal utility are the two host entry points.

Startup enters src/boot/main.lua. A shared context D binds modules, keeping the scheduler in process, access control in filesystem and security, and service management in services. Command groups register small functions through D.cmd. Separate top-level kernel binaries and duplicate rootfs program copies would consume space without improving isolation. Optional image and PNG code is loaded on demand.

A task owns a PID, PPID, user, working directory, environment, state, logical tick counter and job result. A single dispatcher consumes host events. The foreground task owns input. Managed timers, in-flight HTTP events and IPC route to their owners. Device events can be observed by several waiting tasks. A bounded internal queue wakes new processes and delivers directed messages. Signal handling supports STOP, CONT and TERM. nice changes dispatch order only. Foreground builtins run inside the console coroutine. Background pipelines get separate tasks. Pending IPC is event-based and can be lost when a receiver waits for a different filter. Programs must yield. There is no preemptive multitasking, memory protection, virtual memory, hardware privilege or binary compatibility with Linux.

A device adapter records actual names, peripheral types and methods. Hotplug refreshes discovery. Printers, speakers and inventories are discoverable through this interface. Dedicated printing, audio and inventory applications are not part of this build. To add a driver, gate calls by device type and method, use peripheral and peripheral_detach events and add missing-device tests. Never assume a fixed terminal size.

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

Start from a catalog object with your own metadata and payload. Validate and install locally in a disposable computer. Submit the reviewed object to testing with its dependency, conflict, configuration and removal tests. A channel promotion requires review. Keep stable, testing and unstable separate. The resolver stages a plan, rejects ownership conflicts and cycles and journals old file contents plus status before committing. No maintenance scripts execute. System updates use the installer.

## Build and pin

The root manifest lists source paths. The distribution manifest records their hashes. Add or remove paths when changing the layout. Use Python 3.10+, Lua 5.2 with luac or texlua with texluac. Run python3 tools/check.py and inspect dist/SHA256SUMS. The optional Cobalt pass uses a JDK 17+, curl and sha256sum via sh tools/cobalt.sh. The pinned ROM components and Cobalt JAR are test inputs only. Never include them in a release.

Commit payload changes first. On the same verified tree run python3 tools/build.py --pin COMMIT_SHA with that full commit ID. Commit the revised install.lua separately. The source revision must be reachable before inviting users to download. The bootstrap includes a verifier because fetching an unverified hash implementation would undermine the check. Cross-check its constants against the module and use the corruption tests. Update the guide to the reviewed bootstrap commit after verification. The workflow only produces review artifacts. It has no release credentials.
