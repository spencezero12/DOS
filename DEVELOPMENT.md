# DOS development log

## Current checkpoint

1.0.0-dev.1 is a development snapshot. The numbered [roadmap](ROADMAP.md) lists acceptance gates. This snapshot integrates work across those gates and has no stable or release-candidate certification. The baseline was 4b312f7 with the README, .gitignore and the existing GNU GPL v3 license. Development is tracked in [PR 4](https://github.com/spencezero12/DOS/pull/4) against develop. Owner approval for main and publication is outstanding.

The [source payload](https://github.com/spencezero12/DOS/tree/69a411b975ae6b7a15024d45fffde23a157952fa) and [bootstrap](https://github.com/spencezero12/DOS/blob/98569a2be451c84745a0af46c265148a874e1b54/install.lua) have separate immutable pins. The bootstrap, source manifest and 34 payload files matched the verified checkout byte for byte through GitHub. No separate generated distribution is committed.

## Implemented and exercised

| Area | Evidence | Remaining checks |
| --- | --- | --- |
| Foundation and shell | Mocked full installation to login, foreground/background timer, sudo and CraftOS exit. Logical paths, combined permissions, links, shell quoting, pipes, conditional execution, redirects and jobs. | Verify real shell input, command edges, interrupted startup and constrained disks. |
| Accounts and services | Salted verifier vectors, users, groups, service toggles, temporary files, session data and scheduled jobs in source. | Audit credentials, service response under load, cron timing and interrupted account changes. |
| Packages | Local and inline JSON indexes, dependency and upgrade paths, config preservation, essential package guard, rollback and interrupted transaction fixture. | Test a trusted live HTTPS source, blocked requests, metadata corruption and tight quotas. |
| Internet and devices | Binary fixture downloads, HTML links and history, mocked bot reads and confirmed/cancelled webhook requests. Rednet size and replay checks. | Real modems, server policy, service permissions, webhook responses and device hotplug. |
| UI and images | Three PNG fixtures independently encoded with stored/fixed/dynamic DEFLATE, checksum failures, 51x19 blits, compact 26x10 mono and color, palette restore and SDK calibration. | Test external monitor at scale 0.5, all PNG modes, text encoding and larger images. |
| Distribution | Online bootstrap with simulated HTTP corruption/disconnect. Offline bundle, write failure, low disk, repair, backup, removal and foreign file preservation. | Real reboot, network installation, sudden power cuts and removal on an Advanced Computer. |

## Reproduce

From a checkout run python3 tools/check.py with Python 3.10+ and Lua 5.2 or texlua. Then use sh tools/cobalt.sh with Java 17+, curl, sha256sum and internet. The [verified run](https://github.com/spencezero12/DOS/actions/runs/49459850002) executed both interpreters, loaded the target release's ROM serialization code on Cobalt and generated review artifacts. No actual Minecraft client, game save or Discord account was used. Checks for all 109 registered names cover help and manual lookup. Behaviour tests cover selected command paths.

The base budget is 220000 bytes for bundled sources with a minimum file charge of 500 bytes. The payload measured 121651 bytes by that metric. The clean mock disk used 163394 bytes including metadata, directories, startup, prior startup and an unrelated fixture. The offline installer is 119766 bytes. These figures do not measure RAM or predict frame rate. Record real free space and timings in [the device protocol](docs/validation.md).

## Decisions, limits and next actions

- Keep source modules in src and store only seed configuration in rootfs. Virtual builtins avoid a separate on-disk file per command. No extra mod or network dependency is needed after offline installation.
- The scheduler is cooperative and event-based. Event delivery is not a guaranteed mailbox. Long CPU work can stall tasks. Shell output is buffered. Services have bounded restart attempts, without a preemptive watchdog.
- Rendering uses two inks per 2x3 cell and a whole-screen palette of up to 16. JPEG and WebP require the optional desktop helper. The browser reads static content. Discord access is manual. Spanish localization is partial.
- Devices remain unclassified pending real hardware tests. An Advanced Computer is the primary target. Computer, Turtle, Advanced Turtle, Pocket Computer, Advanced Pocket Computer and Advanced Monitor all require actual trials.
- Empty-array handling in the ROM serializer, essential package upgrade handling and combined directory permission checks were corrected and retested. No independent cryptographic audit or comprehensive failure review has occurred. Do not use the password scheme for sensitive data.
- Next, run [#1](https://github.com/spencezero12/DOS/issues/1) on a disposable world and [#2](https://github.com/spencezero12/DOS/issues/2) with controlled internet and peripherals. Complete [#3](https://github.com/spencezero12/DOS/issues/3) before freezing. Test each remaining acceptance item in docs/validation.md. Record results separately from simulated trials. Then consider the next prerelease gate.

## Expansion audit

The develop tree at 94dcd52 matched the local source tree. The main branch still held only the original commit. Both the baseline test suite and upstream workflows passed. Existing constraints include a single foreground terminal owner, an immediate-mode image renderer, a package index with inline files only, no in-session system upgrade, and no graphical or audio server. Reuse the scheduler, VFS, loader, image codecs and DSH. Keep optional trusted modules separate from user scripts. Development continues on feature/dde with one integration PR to develop.
