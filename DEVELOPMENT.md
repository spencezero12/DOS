# DOS development log

## Current checkpoint · 1.0.0-dev.3

The [payload](https://github.com/spencezero12/DOS/tree/3fe858cedd42002982b980fc38fc92f505d38a6f) and [bootstrap](https://github.com/spencezero12/DOS/blob/b4450933a93c0f5a19c522b6a6ae85cd1790a12e/install.lua) are pinned separately. The dev.2 recovery point on develop is ed42cd4dcabd94086f893438a1517e033ad74a28. Keep main and stable publication gated on owner approval and in-game validation.

- G1. A follow-up transcript check caught a rollback-space error after the initial PR. The installer had already migrated every package. APT now skips the journal only for an empty upgrade. The regression rejects shell errors and checks rollback protection when a real upgrade lacks space. Local migration from archived dev.2 through `dos-update check`, `sudo dos-update` and APT passed on simulated storage. Both dev.1 installer paths and cancellation also passed. Base files cost 159,024 bytes with minimum charges. The standalone installer uses 296,350 bytes.
- G2–G5. [Benchmarks, method and limitations](docs/performance.md) cover 51×19 input, desktop layers, adaptive rendering, PNGs, disk and pending HTTP. New tests compare incremental and full frames, force load and recovery, verify all binary sextants and restore image palettes on interruption.
- G6–G11. Browser and webhook requests used fixtures only. Static markup and a limited style subset are supported. Live Discord, real input and display timing are unverified. [DOS Connect and DPX Extended](docs/extensions.md) are studies only.
- G12. Repeat the [acceptance protocol](docs/validation.md) with the actual computer and a world backup. Do not infer client FPS from software timings.

## Previous checkpoint · 1.0.0-dev.2

[PR 5](https://github.com/spencezero12/DOS/pull/5) targets develop with an optional graphical stack, downloadable modules and a system updater. The [source revision](https://github.com/spencezero12/DOS/tree/8774c5a74113cb0d4ddfb7ccc9d64dab2aedaf38) and [verified installer](https://github.com/spencezero12/DOS/blob/45117bf6f5dac3eadd47dade3e547dc266ee6afb/install.lua) are separate. The installer, source manifest, 37 base files and 17 module files all matched the checked-out bytes on GitHub. Neither a stable release nor a main merge is authorized.

### Results

The [CI run on the pinned build](https://github.com/spencezero12/DOS/actions/runs/49627539685) passed Lua 5.2, Cobalt 0.9.6 with target ROM serialization and DFPWM, package validation and distribution checksums. Local texlua tests also passed. All 115 commands have help and manual coverage. Device behavior and Discord use synthetic fixtures. No live Discord posts or game sessions were performed.

| Gates | Tested behavior | Open validation |
| --- | --- | --- |
| G1 | A reviewed dev.1 offline installer migrated to dev.2 using both the online fixture and offline media, preserving the initial startup, accounts, user file and hello. Cancelling left the original installation active. | Reboot and failure recovery with an actual old world. |
| G2 | Two identical 51×19 test frames submitted 1,938 cells in the prior renderer and 969 through DPX. A local edit changed one cell. This CI run measured 54.0 ms and 33.6 ms respectively for the two render calls with simulated output. | Repeat visual and timing comparisons in Minecraft. Physical pixel count depends on the client. |
| G3–G6 | Start, desktop launch, pointer moves, resize, maximize, minimize, tiling, switching workspaces, clipboard, app failure, graphical DSH, editing, Files, APT, settings, wallpaper, monitor touch and return to DSH. | Check the compact layout and actual shortcuts, drafts, desktop login, peripheral removal and long sessions. |
| G7 | PCM and WAV streaming, DFPWM via the ROM codec, saturation, waveform and spectrum, background work, volume, pause, backpressure and reconnection. | Test real Speaker latency, throttling, hotplug and consecutive tracks. |
| G8–G9 | Mocked bot identity and channel permissions, async reads, confirmation and cancellation, attachment preview, rate limiting, sound queue, token lifetime, browser navigation and byte-preserving image downloads. | Verify current Discord permissions in a private authorized test channel and real server HTTP policy. |
| G10–G11 | Graphical SDK and Studio package, individual installs, metapackage, quota checks, offline aliases, package removal, online/offline layout changes, corrupted downloads, rollback, saved preferences and recovery. | Review storage pressure, interrupted power, scheduler starvation and unsigned update trust. |
| G12 | [Hardware protocol](docs/validation.md) ready. | Pending actual Fabric testing and independent owner review. No release recommendation yet. |

### Resource findings and reproduction

The initial offline desktop copied modules twice. The full 1 MB migration simulation ran out of rollback space when both installers and the previous tree were kept. Exposing verified modules through the read-only VFS reduced the simulated clean full desktop from 460,942 to 341,130 bytes. The online fixture used 338,128 bytes. These clean tests exclude media retained by the user. With both installer files and the backup retained, the dev.1 migration fixture used about 907 kB offline. The installed sizes are estimates and depend on the host and accounts.

The build reports 152,432 bytes for base inputs including minimum file charges. The optional sources use 15,197 bytes for graphics, 35,052 bytes for desktop, 10,950 bytes for audio and 60,729 bytes for applications. The complete offline installer uses 273,534 bytes. See [operational limits](docs/desktop.md) and [update recovery](docs/admin.md).

~~~sh
python3 tools/check.py
sh tools/cobalt.sh
texlua tests/migrate.lua /path/to/reviewed-dev1-offline.lua online
texlua tests/migrate.lua /path/to/reviewed-dev1-offline.lua offline
~~~

Migration tests execute the old bundle as code. Use only a known archived dev.1 file. No network requests leave the mocked Lua tests. The Cobalt runner downloads its test runtime from the pinned upstreams. The previous findings are retained below as historical context.

## Previous checkpoint

1.0.0-dev.1 is a development snapshot. The numbered [roadmap](ROADMAP.md) lists acceptance gates. This snapshot integrates work across those gates and has no stable or release-candidate certification. The baseline was 4b312f7 with the README, .gitignore and the existing GNU GPL v3 license. Development is tracked in [PR 4](https://github.com/spencezero12/DOS/pull/4) against develop. Owner approval for main and publication is outstanding.

The [source payload](https://github.com/spencezero12/DOS/tree/69a411b975ae6b7a15024d45fffde23a157952fa) and [bootstrap](https://github.com/spencezero12/DOS/blob/98569a2be451c84745a0af46c265148a874e1b54/install.lua) have separate immutable pins. The bootstrap, source manifest and 34 payload files matched the verified checkout byte for byte through GitHub. No separate generated distribution is committed.

## dev.1 implementation and evidence

| Area | Evidence | Remaining checks |
| --- | --- | --- |
| Foundation and shell | Mocked full installation to login, foreground/background timer, sudo and CraftOS exit. Logical paths, combined permissions, links, shell quoting, pipes, conditional execution, redirects and jobs. | Verify real shell input, command edges, interrupted startup and constrained disks. |
| Accounts and services | Salted verifier vectors, users, groups, service toggles, temporary files, session data and scheduled jobs in source. | Audit credentials, service response under load, cron timing and interrupted account changes. |
| Packages | Local and inline JSON indexes, dependency and upgrade paths, config preservation, essential package guard, rollback and interrupted transaction fixture. | Test a trusted live HTTPS source, blocked requests, metadata corruption and tight quotas. |
| Internet and devices | Binary fixture downloads, HTML links and history, mocked bot reads and confirmed/cancelled webhook requests. Rednet size and replay checks. | Real modems, server policy, service permissions, webhook responses and device hotplug. |
| UI and images | Three PNG fixtures independently encoded with stored/fixed/dynamic DEFLATE, checksum failures, 51x19 blits, compact 26x10 mono and color, palette restore and SDK calibration. | Test external monitor at scale 0.5, all PNG modes, text encoding and larger images. |
| Distribution | Online bootstrap with simulated HTTP corruption/disconnect. Offline bundle, write failure, low disk, repair, backup, removal and foreign file preservation. | Real reboot, network installation, sudden power cuts and removal on an Advanced Computer. |

## dev.1 reproduction

From a checkout run python3 tools/check.py with Python 3.10+ and Lua 5.2 or texlua. Then use sh tools/cobalt.sh with Java 17+, curl, sha256sum and internet. The [verified run](https://github.com/spencezero12/DOS/actions/runs/49459850002) executed both interpreters, loaded the target release's ROM serialization code on Cobalt and generated review artifacts. No actual Minecraft client, game save or Discord account was used. Checks for all 109 registered names cover help and manual lookup. Behaviour tests cover selected command paths.

The base budget is 220000 bytes for bundled sources with a minimum file charge of 500 bytes. The payload measured 121651 bytes by that metric. The clean mock disk used 163394 bytes including metadata, directories, startup, prior startup and an unrelated fixture. The offline installer is 119766 bytes. These figures do not measure RAM or predict frame rate. Record real free space and timings in [the device protocol](docs/validation.md).

## dev.1 limitations at handoff

- Keep source modules in src and store only seed configuration in rootfs. Virtual builtins avoid a separate on-disk file per command. No extra mod or network dependency is needed after offline installation.
- The scheduler is cooperative and event-based. Event delivery is not a guaranteed mailbox. Long CPU work can stall tasks. Shell output is buffered. Services have bounded restart attempts, without a preemptive watchdog.
- Rendering uses two inks per 2x3 cell and a whole-screen palette of up to 16. JPEG and WebP require the optional desktop helper. The browser reads static content. Discord access is manual. Spanish localization is partial.
- Devices remain unclassified pending real hardware tests. An Advanced Computer is the primary target. Computer, Turtle, Advanced Turtle, Pocket Computer, Advanced Pocket Computer and Advanced Monitor all require actual trials.
- Empty-array handling in the ROM serializer, essential package upgrade handling and combined directory permission checks were corrected and retested. No independent cryptographic audit or comprehensive failure review has occurred. Do not use the password scheme for sensitive data.
- Next, run [#1](https://github.com/spencezero12/DOS/issues/1) on a disposable world and [#2](https://github.com/spencezero12/DOS/issues/2) with controlled internet and peripherals. Complete [#3](https://github.com/spencezero12/DOS/issues/3) before freezing. Test each remaining acceptance item in docs/validation.md. Record results separately from simulated trials. Then consider the next prerelease gate.

## Expansion audit

The develop tree at 94dcd52 matched the local source tree. The main branch still held only the original commit. Both the baseline test suite and upstream workflows passed. Existing constraints include a single foreground terminal owner, an immediate-mode image renderer, a package index with inline files only, no in-session system upgrade, and no graphical or audio server. Reuse the scheduler, VFS, loader, image codecs and DSH. Keep optional trusted modules separate from user scripts. Development continues on feature/dde with one integration PR to develop.
