# Minecraft acceptance protocol

Status is pending for all physical devices. Run on Minecraft Java Edition 1.20.1 with Fabric and CC:Tweaked 1.116.1, starting on an Advanced Computer in a disposable world. Record the mod build, computer type and ID, terminal size, HTTP policy and free bytes. Preserve the original computer directory while the game is stopped. Credentials and private chat content must stay out of reports.

| Step | Action | Expected observation |
| --- | --- | --- |
| 1 | Create an unrelated text file and a harmless startup.lua that prints a marker. Run the [pinned install](../README.md). | Prompt, verified files and restart. The old program survives in the backup. |
| 2 | Try a wrong password, then the user password. Reboot again. | Bad credentials are rejected. The chosen language, hostname and home persist. |
| 3 | Run sysinfo, man grep and the DSH examples from the [guide](user.md). Attempt cat /etc/shadow and touch /etc/new as a normal user. | Pipes, redirects and status work. Both protected operations fail. |
| 4 | Run sleep 10 & twice, jobs, kill PID STOP, bg PID and fg PID. Type at the prompt while jobs run. | Separate PIDs, responsive prompt and correctly routed timers. |
| 5 | Use sudo apt update, sudo apt install hello, hello, dpkg -L hello, sudo apt upgrade and sudo apt remove hello. | Greeting appears, config survives, system package is retained. |
| 6 | Use nano, fm, top, logview and calendar. Save, reopen and resize. Exercise lua with the SDK sample. | Keyboard navigation and cursor restore. No spurious file changes. |
| 7 | Attach and detach a drive, modem and monitor. Use peripherals and mount. Test the two-computer procedure in [administration](admin.md). | Hotplug works and a small file matches on both hosts. No Rednet before opening. |
| 8 | Open the example browser page. Follow a link and go back. Save a file with F2, then try a denied address, offline operation and an existing target. | Clear errors and no partial or overwritten files. |
| 9 | Run the calibration sample. Open a small non-interlaced PNG on the terminal and monitor. Resize, quit, detach, repeat. | Aspect and colors are reasonable. Palette and scale restore. Record timings and device dimensions. |
| 10 | Only with a dedicated private test channel, read with a test bot and cancel a webhook send. If authorized, explicitly confirm one test post. Revoke credentials. | Readable last messages, cancellation sends nothing, no mentions or secrets in history. |
| 11 | Verify service netd status and root restart. Check a one-minute crontab entry writing date to a disposable log. | Service recovers, short job runs and logging stays bounded. |
| 12 | Back up, return to CraftOS, run startup verbose and startup single. Test an installer update, an interrupted download, a full disk and repair on separate copies. | Existing home and startup backup survive. Failures allow recovery. |
| 13 | Run sudo dos-uninstall, cancel, then repeat with full backup. Reboot. | Previous startup marker and unrelated file remain. Personal files survive in archive. |
| 14 | On another computer with HTTP off, transfer dos-offline.lua. Install, reboot and run the package example. | Same base and local catalog work without a network. |

## Evidence and release decision

Report only step numbers, device and version, pass/fail, redacted errors, free space and relevant timings. Add a screenshot only when it is safe and useful. Use [#1](https://github.com/spencezero12/DOS/issues/1), [#2](https://github.com/spencezero12/DOS/issues/2) and [#3](https://github.com/spencezero12/DOS/issues/3).

- [ ] Confirm boot, VFS, commands, DSH, users, scheduler, services and recovery on the target.
- [ ] Validate APT, DPKG, official catalog, dependencies, upgrades and rollback.
- [ ] Validate networking, peripherals, TUI, SDK, native apps, browser and image display.
- [ ] Check offline and pinned online distributions, repair, prior startup and uninstall.
- [ ] Review permission handling, password derivation, quotas, malformed input and power loss. Resolve critical defects.
- [ ] Repeat on Computer, both Turtles, both Pocket Computers and Advanced Monitor before assigning compatibility ratings.
- [ ] Rebuild twice. Verify checksums, package contents, license and all manuals against the release candidate.
- [ ] Freeze the release candidate, record in-game evidence and obtain explicit owner approval for main and stable publication.
