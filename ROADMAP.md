# Release gates

These are validation targets. A row requires the preceding gates. Features may land early. P0 blocks the next release, P1 blocks the release candidate.

| Target | Priority | Acceptance test |
| --- | --- | --- |
| 0.1.0 Foundation | P0 | Boot, log and round-trip a virtual file without altering host data. |
| 0.2.0 Command line | P0 | Combine DSH quoting, history, variables, pipes and redirections. |
| 0.3.0 Processes | P0 | Exercise concurrent jobs, private IPC, signal filtering and timeouts. |
| 0.4.0 Multiuser | P0 | Switch accounts, verify access denials, password vectors and sudo. |
| 0.5.0 Packages | P0 | Resolve dependencies and preserve configuration across failures. |
| 0.6.0 Networking | P1 | Test real modems, hotplug, denied HTTP and binary transfers. |
| 0.7.0 Applications | P1 | Manage services and exercise every terminal app, browser, Discord and pixel viewer on small screens. |
| 0.8.0 Distribution | P0 | Verify online/offline install, SDK example, repair and safe uninstall. |
| 0.9.0 Integration | P0 | Review privileges, resource use and regression matrix. |
| 1.0.0-alpha | P0 | Integrate all essentials and resolve architectural blockers. |
| 1.0.0-beta | P0 | Verify daily use on Advanced Computer, finalize documentation and the device matrix. |
| 1.0.0-rc.1 | P0 | Freeze features. Reproduce artifacts, retest in Minecraft, resolve critical bugs. |
| 1.0.0 | P0 | Complete checklist in docs/validation.md, obtain approval for main and publication. |

## Optional desktop expansion

Continue the 1.0.0 stabilization track. Do not promote on simulated results alone. The following gates build on the existing console.

| Gate | Validation |
| --- | --- |
| G1 | Verify the baseline and safe migration from dev.1. Separate core updates from optional APT modules. |
| G2 | Check DPX raster primitives, filters, clipping, palette and differential presentation. Measure against the previous viewer. |
| G3 | Test DWM focus, overlapping surfaces, input ownership and failed workers. |
| G4 | Exercise DGTK layouts, fields, lists and dialogs on compact screens. |
| G5 | Start DDE, switch workspaces and restore the console and preferences. |
| G6 | Perform actual file, editor, terminal, settings and software transactions. |
| G7 | Test DAS samples, mixing, backpressure and speaker reconnection. |
| G8 | Validate Discord with fixtures before any authorized private-channel tests. |
| G9 | Verify browser history, static markup and downloads. |
| G10 | Install a complete desktop or selected modules through APT and test SDK examples. |
| G11 | Repeat builds and check tight quotas, interrupted transfers and rollback. |
| G12 | Run the real Fabric and peripherals matrix, record limitations and request separate release approval. |

### dev.3 decision

Prioritize [in-world pointer, display and migration tests](docs/performance.md) before another graphics iteration. Review [the optional host and renderer studies](docs/extensions.md) separately. G12 remains open.

### dev.2 decision

[PR 5](https://github.com/spencezero12/DOS/pull/5) implements work across G1–G11. Read the [evidence and gaps](DEVELOPMENT.md) per gate. G12 remains open pending [in-game acceptance](docs/validation.md), including real Speaker, Advanced Monitor and privately authorized Discord testing. Prioritize migration, input and recovery before additional features. Reassess the first stable version after this evidence is recorded. The separate Fabric renderer is a design study only.
