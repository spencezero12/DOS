# Administration

Use a separate test world, back up the computer folder while the game is stopped, and check free bytes with df before upgrades. The full desktop used approximately 338–342 kB on simulated disks, excluding the installer file. Repair requires a second copy plus staging space. Keep capacity for the installer, logs and rollback. CraftOS remains the authoritative host.

## Updating from DOS

After backing up, leave the desktop with F12. Run `dos-update check` to inspect version and revision, then `sudo dos-update` to stage the current develop build. A first prompt authorizes downloading and leaving the session. The second confirms the staged setup. An update preserves home directories, accounts, settings and installed package records, refreshes installed official modules and discards stale index data. Run `sudo apt update` and `sudo apt upgrade` after reboot. Old backups accumulate. Store a verified copy outside the computer before freeing space.

The check parses two constants from the HTTPS develop bootstrap as data. That branch controls the source revision and expected digest. The staged setup code runs after the resulting ordered payload passes verification. This is repository trust without a separate signing key. Pinned bootstraps remain available for reproducible upgrades. A dev.1 system must first use `sudo craftos` and the new [bootstrap](../README.md) with `update` once.

## Boot and recovery

CraftOS runs /startup.lua, which enters the DOS loader. The loader initializes IO, the VFS, scheduling, accounts, drivers, networking, packages, TUI, shell commands and Init. Init starts wanted services and the console. Use sudo craftos for maintenance. From the host run startup normal, startup verbose, startup quiet, startup single or startup recovery. Single mode still asks for the root password and starts only the login dependency chain. Recovery leaves you in CraftOS. A broken boot file returns a diagnostic to CraftOS.

1. Copy /dos, /startup.lua and /dos-uninstall.lua before maintenance. Protect backups like the active disk. Do not mix backups from different computers.
2. Run dos-install update with the intended verified installer, or dos-offline update. This deploys the installer version, including downgrades if you select an older bootstrap. Confirm only after checking its revision. The prior tree moves to /dos-backup-TIMESTAMP.
3. Run dos-install repair or dos-offline repair to replace system sources, restore seed profile and APT sources, and reset malformed service enablement and package cache data. Restore damaged account records, metadata or the package database from a trusted backup first. A missing startup is recreated. Changed host startup or removal scripts stop repair to avoid overwriting unrelated edits.
4. A pending /dos-install.state triggers rollback on the next invocation. If power was lost before the journal was created, inspect and preserve /dos-stage before moving it out of the way. Preserve a leftover /dos-previous before retrying. Never delete a directory just because its name matches a staging path. Restore all three host items from the same backup if state is ambiguous.
5. If the runtime reports a failed package recovery, free disk space outside /dos, reboot, and let the journal restore files. Check the package list and logs. An unreadable journal requires trusted backup restoration.

To remove DOS run sudo dos-uninstall, or dos-uninstall from CraftOS. Type UNINSTALL only after selecting a backup option. The default archives the whole tree. The smaller option removes verified, unchanged runtime sources from the archive. Configuration, personal and unknown files stay under /dos-uninstalled-TIMESTAMP. A modified host startup stays in place. The original is in the archive as .startup-original if one existed. Standalone installer files remain yours.

## Accounts and access

The first administrator may invoke sudo. Root controls local names, groups, service settings and package transactions. Example root session follows.

~~~sh
useradd guest
groupadd students
usermod guest students
id
chmod 640 /home/guest/notes
chown guest /home/guest/notes
usermod guest +sudo
usermod guest -sudo
~~~

User names start with a lowercase letter and are at most 24 characters. A login has one primary group. Creation uses mode 700 for homes and directories, 600 for new files. Give traverse permission to share files in a private directory. /tmp allows shared creation but restricts removal to the owner and root. Removal of a user keeps their home, and new accounts receive a new UID. Archive an old home before reusing a name. Passwords and permissions are only meaningful within DOS.

The serialized tables /etc/passwd, /etc/shadow, /etc/group and /etc/sudoers are maintained by commands. Avoid editing them directly. /etc/profile accepts simple KEY=value assignments. hostname sets /etc/hostname. dosconfig stores language in /etc/lang and the selected accent lasts for the session.

## Services

The service registry is in src/services/manager.lua. /etc/services is a reference list. /etc/rc.d/enabled stores boot policy. Use service NAME status, start, stop, restart, enable or disable. Enablement applies to the next boot. Required dependencies start automatically. Stop dependents first. Login stays active. End a session with logout.

| Unit | Responsibility | Depends on |
| --- | --- | --- |
| syslogd | Flush batched log messages every 10 seconds | Init |
| devd | Scan peripherals and process attach/detach events | syslogd |
| netd | Optional Rednet inbox and modem reconnects | devd |
| crond | Start root DSH tasks at minute intervals from boot | syslogd |
| login | Authenticate the foreground console | syslogd |

Init checks for exited services every three seconds and attempts at most three automatic restarts per unit per boot. There is no preemption of a stuck Lua loop. Inspect dmesg or logview. The log is limited to 12 KiB. Use crontab as root to enter one interval and command per line, for example the following.

~~~sh
15 date >> /var/log/clock
~~~

Cron jobs run as root, may overlap and are intended for trusted, short, noninteractive commands. Monitor disk space. The HTTP client uses the game HTTP API independently of the Rednet supervisor.

## Connectivity

Internet tools require CC:Tweaked HTTP and server permission. Access to private destinations can be blocked by the server. Respect those restrictions. netctl on and off persist a DOS preference. Web queries time out after 12 seconds per request. The browser follows at most four redirects, refuses HTTPS downgrades and never follows authenticated redirects. wget refuses overwrites. ping times an HTTP GET. ip and netstat report a CC computer ID and counters.

For Rednet, attach a wired or wireless modem to each computer, assign distinct hostnames and run as root. Replace left, otherhost and 17 with the actual side, name and ID.

~~~sh
netctl open left
netctl lookup otherhost
netctl send 17 "hello"
netctl put 17 notes
netctl receive
netctl receive newfile
netctl close
~~~

The receiver runs receive without a path for text, or with a new destination for a file. Files are never executed. Close the modem to clear the saved side. The dos/1 protocol uses a numeric request ID, a kind and a data string. hello/here resolves a host, text/file queues a payload and ack confirms receipt into RAM. A four-second timeout, 8192-byte message cap, eight-entry shared inbox and 64 recent message keys limit resource use. Duplicates are suppressed only within that window. Senders can be forged. The protocol has no encryption or authenticated remote console.

Use peripherals SIDE for method discovery. mount left data maps the disk in a drive read-only at /mnt/data. umount data removes the mapping. Mappings are session state. After an abrupt reboot an empty mount directory may require rmdir. lsmod reports detected peripheral types. monitor, redstone and turtle support only the operations listed in [the manual](commands.md).

## Packages

The default stable source is the built-in mirror of repository/stable/Packages.json. Run sudo apt update before the first install. apt list shows the selected cache. dpkg -l shows installed records. The stable catalog contains greetings, hello and today. No experimental catalog is mixed in. testing and unstable are initially empty.

To add a trusted source, edit /etc/apt/sources.list or a .list file in /etc/apt/sources.list.d. Each line is a channel and either builtin, an absolute logical file path or an HTTPS URL for a complete index. Choose exactly one channel in /etc/apt/channel. Replace the builtin line when pointing to the same catalog over HTTPS. Avoid duplicate versions. A channel mismatch aborts refresh. To restore offline operation select stable and use only the following line.

~~~text
stable builtin
~~~

~~~sh
sudo apt update
apt search hello
apt show hello
sudo apt install --optional hello
dpkg -L hello
sudo apt reinstall hello
sudo apt upgrade
sudo apt remove hello
sudo apt autoremove
sudo apt purge greetings
sudo apt clean
~~~

The package data store is /var/lib/apt/status, cache is /var/cache/apt/index and history is /var/log/apt/history. The essential dos-base is upgraded with the system installer. Package changes keep existing configuration under /etc/opt until purge. dpkg -i FILE installs one local JSON package with dependencies already present. Only use packages and sources you trust. See [SECURITY.md](../SECURITY.md).
