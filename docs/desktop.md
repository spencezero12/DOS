# DDE, DPX and DAS

For step-by-step setup in Spanish, see [DOS en español](es.md). This page covers the optional desktop in 1.0.0-dev.3. Hardware validation is [pending](validation.md).

## Getting started

After a fresh installation or migration to dev.3, log in and run the following in DSH.

~~~sh
sudo apt update
sudo apt install dos-desktop-full
startx
~~~

The default `stable builtin` catalog has 22 entries, including [19 optional packages](../packages/desktop.json). The channel name is independent of pre-release status. `startdde` and `dde` launch the same session. To install fewer packages choose any set of names from the catalog. For example, `sudo apt install dde das` adds basic desktop applications and command-line audio. `sudo apt install dos-discord` adds the bot interface, core desktop and viewer. Install `dos-browser` for external links and `dos-media-player` for audio attachments.

Use `dde --help`, `dde --autostart on` or `dde --autostart off`. Use `dde --monitor right` with the actual peripheral name. It requests scale 0.5, accepts monitor taps and keeps keyboard input on the computer. Exit with F12. The previous palette and scale are restored if the device is still attached. The desktop needs at least 22 columns by 10 lines. A disconnected display returns to the shell. `dde --safe-mode` ignores saved settings, skips restoration and uses a plain background. `dde --reset-config` asks before replacing the profile. CraftOS `startup single` bypasses desktop login and prompts for the root password.

## Workflows

| Task | Controls |
| --- | --- |
| Navigate | Click DOS or F1 for the launcher. F2 opens Terminal, F3 Files, F4 Editor. Use F5 to cycle, F6 for three workspaces and F7 to tile. |
| Manage windows | Drag the title, drag the bottom-right corner to resize or release the title at an edge to snap on wide screens. Right-click a title for options. F8 minimizes, F9 maximizes, F10 closes, F11 toggles fullscreen, F12 leaves DDE. |
| Alternate shortcuts | Alt+Tab, Alt+F4, Ctrl+Alt+T, Ctrl+Alt+D and left Super depend on host key delivery. Remap menu and terminal keys in Settings. Use panel controls if the game consumes a key. Touch maps to a primary click. |
| Terminal | Use + for a tab. Each tab has its own working directory, variables, history and jobs. Drag over output and copy with Ctrl+C. Use Ctrl+V for the internal clipboard. Run interactive full-terminal tools, the Lua REPL and system upgrades in DSH after F12. |
| Files | Double-click or press Enter. Use Space for the menu. Select regular files to copy, cut, paste, rename or move to the home trash. Tree lists ancestors and direct subdirectories. Filtering is local to one directory. Trash requires space for a copy. Recursive moves are outside this build. |
| Editor | File handles tabs, search and replace, save as and undo. Ctrl+S, Ctrl+F, Ctrl+Z and Ctrl+Y are shortcuts. Drafts use `.draft-<window ID>` in the home. Save explicitly, since reopening with a different window ID can miss a draft. Text is byte-oriented with a 32 KiB per-tab cap. |
| Software | Sync, filter and select a package for details, dependencies or a confirmed transaction. Menu provides sources, installed packages, local DPKG files, logs and channel selection. Switching the primary source requires confirmation. |
| Settings | Select a theme, edit palette slots, change wallpaper and filtering per profile, choose the next screen and adjust shortcuts, sound, notifications, associations and boot. Network and Users are separate entries into Settings. Changes to the system require admin authentication. |
| Other programs | Use Processes for PIDs and termination, Devices for peripheral discovery, Performance for frame statistics, System log for recent messages and Text reader for files. Calculator accepts arithmetic. Calendar and Clock use UTC. Help lists the desktop keys. |

Each application has a cooperative process and an offscreen cell buffer. DWM owns the screen and composites visible windows in depth order. A failed window can display its own error. Right-click the title to force a stopped process closed. A non-yielding Lua loop can still stall the shared interpreter. No protected memory or guaranteed task deadline exists. A session is limited to 12 windows and restoration reads up to eight placements. The profile stores placement and preferences, excluding bot credentials, clipboard contents and open URLs.

## Graphics and output limits

Use `dpx` or `dpx right` to query a device. The terminal's character size and palette are exposed by [CC:Tweaked](https://tweaked.cc/module/term.html). The [monitor](https://tweaked.cc/peripheral/monitor.html) also accepts supported text scales. A 51×19 display provides 969 cells. A sextant glyph selects foreground and background across six samples, giving 102×57 addressable positions. Each cell still has two inks, with at most 16 palette entries across the color display. The Minecraft client controls the final physical pixels. Camera distance, scaling, contrast and source detail affect perceived clarity. DOS cannot report the physical pixel count on a player's monitor.

| DPX mode | Logical drawing space |
| --- | --- |
| native | Twice the columns by three times the lines |
| low | 128×96 |
| standard | 256×192 |
| high | 320×240 |
| extended | 640×480 |
| ultra | 800×600 |

DPX stores 24-bit RGB rows and a dirty region. It clips drawing and supports alpha, sprites, masks, gradients, a 3×5 uppercase bitmap font and anti-aliased lines. Ordinary UI text uses native characters for legibility. Select a virtual mode in Settings for backgrounds. The renderer preserves the output aspect ratio inside that logical box. Choose a larger mode only if it improves a repeated comparison on the same target. Applications can create exact logical surfaces. The viewer resamples the decoded original directly to its window. Try area sampling for downscaling images, bilinear for smooth enlargement or nearest for pixel art. Ordered and Floyd–Steinberg dithering are optional. Error diffusion can affect neighboring rows, so that mode recomputes them. The UI keeps a stable palette. A standalone adaptive renderer can derive a palette on first presentation.

Use Photos → URL or Open. Save writes the source bytes to a new file even when preview is unavailable. Use the wheel or + and - for 2×, 4× and 8× inspection, arrows to pan and Home to reset. Wall sets a saved local file as wallpaper. Fit offers center, fit, fill, stretch and tile. Built-in skies and gradients are generated locally. Choose one per workspace or enable the one-minute rotation. Animated GIF decoding is outside this build. The [image limits and Pillow converter](user.md) apply.

See [DFR profiles and measurements](performance.md). Performance reports presentation frequency, composition, last background conversion, changed cells, calls, submission time and time from input handling to presentation. These are software measurements. GPU timing, physical display latency and RAM usage are unavailable. Targets of 10, 15, 20, 30 and 60 pace deferred work. Immediate input can trigger earlier presentation. The scheduler and device determine actual performance. Idle windows skip timer updates unless they request them. Compare two identical static frames and a one-cell edit with `lua5.2 tests/dpx.lua`. The baseline submits 1,938 cells, DPX submits 969, and a one-cell edit in this fixture submits one. This measures traffic on synthetic devices. It cannot establish a general speedup or an increase in physical resolution.

## Audio

[Speaker](https://tweaked.cc/peripheral/speaker.html) output accepts signed 8-bit mono at 48 kHz. DAS uses blocks of at most 24,576 samples, a four-channel saturating mixer, notification priority and a queue of up to 16 tracks. A rejected block is retained until `speaker_audio_empty`. Disconnecting a Speaker causes a device rescan. Playback position counts samples accepted by the Speaker, so a pause cannot recall a block already accepted. Multiple system clients share one output. The display analyzes the actual mixed samples with 16 Goertzel bands and a waveform.

~~~sh
audio devices
audio device left
audio test
audio volume 50
audio play sample.dfpwm
audio queue next.wav
audio pause
audio resume
audio status
audio mute
audio unmute
audio stop
~~~

Replace left and the filenames. Music → Menu opens local files and HTTP URLs, scans a folder, controls queue, repeat and shuffle and looks for a local `cover.png`. Mixer controls the same server. Files use [CC's DFPWM decoder](https://tweaked.cc/library/cc.audio.dfpwm.html), signed 8-bit mono PCM at 48 kHz or uncompressed WAV with 8/16 bits, one or two channels and 8–96 kHz. Local sources are read by block. Remote sources are buffered up to 512 KiB. The [Spanish guide](es.md) includes conversion commands for Linux and Windows. For a short conversion on a PC with FFmpeg use `python3 tools/audio.py input.mp3 output.dfpwm --seconds 30`.

## Browser and Discord

Browser 2 caches the wrapped layout. Select an image number to load one inline preview per tab and select it again to open Photos. Escape discards a pending result and prevents a file write. The network call may continue until timeout. Go opens an address, Tab opens the menu, Links enumerates resources and Save downloads one to a new filename. The reader supports links, on-demand images, headings, paragraphs, lists, row and cell breaks, common Latin-1 entities, limited UTF-8 conversion, inline named text and background colors, logical heading sizes, margins, alignment and a simple border marker. It strips scripts and stylesheets. Logical zoom changes wrapping. It has no CSS cascade, DOM, JavaScript, form submission, cookie jar or website login. A script interpreter would need code isolation, CPU limits and a separate DOM and event model. Network requests use the [host HTTP API](https://tweaked.cc/module/http.html). Follow the server's policy.

Webhook sends one explicitly confirmed post without a bot. The webhook URL is secret and must only be entered on a trusted server. See [integration boundaries](extensions.md). Reading channels uses a dedicated bot with temporary credentials. Restrict a test bot to a private channel. See [setup instructions](es.md), [permissions](https://docs.discord.com/developers/topics/permissions), [message content](https://docs.discord.com/developers/resources/message) and [rate limits](https://docs.discord.com/developers/topics/rate-limits). Connect via Menu. Choose a server and a channel. The client checks the bot identity and computes View Channel and Read Message History across roles and overwrites for ordinary guild text and announcement channels. Discord makes the final authorization decision. The list is limited to the first 100 guilds and bounded API responses. The client retains 80 messages and fetches 20 at a time. There can be gaps in busy channels. Use Old and Sync. Use Find for local search. Select a message for reply, common reactions, custom avatar, links or attachment controls. Some glyphs use text approximations. A post requires confirmation, suppresses mentions and identifies the bot. A selected reaction operation acts immediately as that bot. No failed write is automatically retried.

A separate task polls the selected channel every 5–45 seconds under normal operation. It backs off on failure up to 120 seconds and honors longer server cooldowns. Network wait leaves input available. The [Gateway](https://docs.discord.com/developers/events/gateway) requires timely heartbeats, ACK handling, sessions, sequences, intents, reconnect limits and resume support. A cooperative game interpreter can stall during world pauses and expensive redraws. This build uses REST until sustained Gateway reliability can be demonstrated. The native client works directly with the official API. There is no external bridge, personal-account automation, DM support, live voice or microphone capture. A future approved voice experiment would require a separate authenticated service with voice transport, negotiated encryption and audio decoding, plus latency tests and output on DAS. Supported file attachments can already be opened with Music.

## Resource budgets

| Resource | Bound or observed footprint |
| --- | --- |
| Base | Build guard of 220,000 bytes with minimum file charges. Run `df` on the actual computer before any update. |
| Optional sources | DPX ≤32 kB, desktop ≤75 kB, DAS ≤30 kB, applications ≤145 kB enforced by the build script. |
| Drawing | Created surfaces up to 480,000 samples, 2,048 per axis. 800×600 needs 1,440,000 RGB bytes before Lua overhead. |
| Caches | Background 120,000 estimated cell bytes, browser 131,072 estimated page bytes per window. Active tabs and decoded images take additional space. |
| Downloads | Text presentation up to 256 KiB, downloads and opened remote images or audio up to 512 KiB. Browser checks content after receiving up to 512 KiB. |
| Media | Source images up to 1,048,576 samples. Local audio streams up to 16 MiB, subject to available media. Normal VFS writes are limited to 512 KiB. |

## DPX Extended design study

The virtual `extended` preset works on stock CC:Tweaked. A separate experimental Fabric extension would require owner approval. The proposed Java peripheral for Fabric 1.20.1 would advertise dimensions, supported formats and quotas. Lua would submit bounded RGB rectangles with a frame ID. The server would check ownership, rate, dimensions, payload length and viewer proximity. It would coalesce updates and transmit them only to authorized clients tracking the display. The client would upload a texture on the Minecraft render thread, discard stale frames and return cursor coordinates mapped from the display plane. A bounded queue and full-frame resynchronization would handle skipped updates. An absent capability would fall back to the native DPX output. No mod is part of this change. Multi-monitor tiling would also require per-device clipping, local palettes and coordinate transforms. The current desktop owns one display at a time.
