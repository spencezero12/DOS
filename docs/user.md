# Using DOS

Start with the [installation instructions](../README.md). A new installation includes root and one administrator with a separate home. Password prompts are masked. Use dedicated, low-value passwords. A server operator can read virtual disks and inspect traffic. On your first login run the following.

~~~sh
sysinfo
pwd
ls -lah
man grep
echo "Welcome $USER" > notes
echo redstone >> notes
cat < notes | sort | tee sorted
grep redstone sorted && echo found
~~~

## DSH

The prompt uses the PS1 variable. Profile settings are literal KEY=value lines. Tab completes command names and current directory entries. History is written every eight commands and on a clean session exit. It retains 80 entries. Lines beginning with whitespace, URLs and Discord commands are skipped. Never paste a password at the command prompt.

Words accept single quotes for literal text, double quotes for expansion and backslash for one escaped character. Supported expansions include $NAME, $1 through $9, $? and simple unquoted * or ? in the last path component. No command substitution, brace expansion, here documents or POSIX shell grammar. Pipelines use buffered strings, up to 512 KiB per stage. Redirects support <, > and >>. Operators include a semicolon for sequencing, && and || for status tests and & for background work. Status 0 indicates success, 1 a command error or failed match, 2 a parse or depth error. Logical TERM gives 143.

~~~sh
export LABEL=mine
alias ll 'ls -la'
fn greet 'echo "$1 from $LABEL"'
greet Alex
if 'grep mine notes' 'echo found' 'echo absent'
repeat 3 'echo $i'
sleep 2 &
jobs
fg
~~~

Use one statement per line in a DSH file and put comments on their own line. Run it with dsh FILE arguments. The loop limit is 100 and call depth is limited to 12. Background jobs collect output until fg. Use kill PID STOP, bg PID and fg PID for control. Avoid interactive applications in background jobs. A program which never yields can stall the computer.

## Console apps

| App | Controls |
| --- | --- |
| nano FILE | Arrows, Home, End, Enter, Backspace, F2 to save, F3 to exit |
| fm | Arrows or click, Enter to browse, Q to quit |
| more, less, logview | Arrows, Page Up, Page Down, mouse wheel, Q |
| top | Refreshes once per second. Q closes it. |
| dosconfig | Choose language as root or select a session accent. Spanish covers key session messages. |
| lua | Run expressions and statements. Type exit to return. |
| calc, calendar, sysinfo, diskutil | Use the [reference](commands.md) for arguments. |

## Internet

The game server must allow the destination. Check netctl status. The DOS switch can be changed by root with netctl on or off. That switch cannot override server policy. Only visit trusted pages. The browser strips tags, recognizes basic links and image URLs and ignores scripts. It offers no forms, CSS layout, cookies, sign-in or JavaScript.

~~~sh
browser https://example.com
browser https://raw.githubusercontent.com/spencezero12/DOS/develop/examples/start.html
~~~

Use the arrows to scroll. Press Enter and type a number to follow a link. Q goes back or exits. F2 asks for a number and a new filename. Use 0 for the current page. History stores up to 20 URLs and reloads pages when going back. A page may be at most 256 KiB. Direct binary downloads via wget and image accept up to 512 KiB. Existing destinations are refused. Use single quotes around query strings containing &. A failed transfer must leave the destination absent.

~~~sh
wget 'https://example.org/your-file.png' local.png
image local.png
peripherals
image local.png right
~~~

Replace the example URL with a direct image URL and right with the peripheral name. A local alternative is to copy [pixels.lua](../examples/pixels.lua) into your DOS home, run lua pixels.lua and then image pixels.ppm. For an attached monitor the viewer temporarily uses scale 0.5. Press Q on the computer to return. The previous palette and scale are restored while the device is present.

### Image limits

A 51 by 19 terminal can represent 102 by 57 sample positions. Each character is a block of 2 by 3 positions and can use only two inks. The complete color display shares up to 16 palette entries. Larger monitors increase the sample count. DOS uses area sampling, palette selection by median cut, local two-color clustering and a sextant glyph per cell. Fine lettering and detailed gradients lose information. Monochrome uses two shades.

The decoder accepts non-interlaced PNG in 8-bit gray, RGB, indexed, gray-alpha and RGBA, plus 1/2/4-bit gray and indexed PNG. It verifies chunk CRCs and zlib checksums. Alpha is composited against black. BMP support covers uncompressed bottom-up 24/32-bit data. P6 PPM expects max value 255 without comments. NFP uses standard color digits. Limits are 4096 per axis, 1,048,576 source pixels and 512 KiB file size. Large files may take several seconds. Downloaded JPEG, WebP and GIF files can be converted on a desktop with Pillow.

~~~sh
python3 -m venv .venv
.venv/bin/python -m pip install Pillow
.venv/bin/python tools/convert.py source.jpg ready.png --cols 51 --lines 19
~~~

## Discord in DSH

Only use an isolated test computer whose server operator you trust. See [the API](https://docs.discord.com/developers/resources/message) and [webhook documentation](https://docs.discord.com/developers/resources/webhook). No personal account tokens.

1. Give a dedicated test bot access to a private test channel, including View Channel and Read Message History. Message Content access may be required to obtain text. Use the minimum permissions for the test.
2. Run discord read CHANNEL_ID with the numeric ID. Enter the bot token only at the masked prompt. Up to ten recent messages appear. Q closes the viewer.
3. For a test post, use discord send. Enter an incoming channel webhook URL at the masked prompt. Type the message. Answer y only if it should be delivered. Mentions are disabled. Any other answer cancels.
4. Revoke the test credentials after testing. On HTTP 429 wait before retrying. After a lost response check the channel before retrying to avoid duplicates.

Never put credentials in a command, package, saved file, bug report or screenshot. The console client is manual and stateless. For the periodic graphical client see [the desktop guide](desktop.md). No streaming feed, DMs, voice or user account automation.
