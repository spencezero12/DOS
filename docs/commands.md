# DOS commands

Use `man NAME` or `NAME --help` in DSH. Replace example paths, PIDs, device names and channel IDs. Administrative operations affect your installation.

| Usage | Behaviour | Example |
| --- | --- | --- |
| `alias NAME BODY` | Define a function with positional arguments or a word alias. | `alias ll 'ls -la'` |
| `apropos [COMMAND]` | List commands, open one entry or search descriptions. | `apropos directory` |
| `apt update\|upgrade\|list\|clean\|autoremove\|search\|show\|install\|reinstall\|remove\|purge [names]` | Refresh the selected index or manage packages. install --optional includes recommendations. | `apt install hello` |
| `audio devices\|status\|play FILE\|queue FILE\|stop\|pause\|resume\|volume N\|mute\|unmute\|device NAME\|test` | Control the optional DAS speaker server. | `audio status` |
| `bg [PID]` | Resume a job. fg waits and collects output. | `bg 7` |
| `browser URL` | Browse static HTML and text. Enter opens numbered links, F2 saves, Q goes back. | `browser https://example.com` |
| `calc EXPRESSION` | Evaluate quoted arithmetic using + - * / % ^ and parentheses. | `calc '(4+3)*5'` |
| `calendar [YEAR MONTH]` | Print Gregorian month. Defaults to current UTC. | `calendar 2026 12` |
| `cat [files]` | Concatenate files or stdin. | `cat notes` |
| `cd [DIR]` | Change the working directory. | `cd /tmp` |
| `chmod MODE PATH` | Set three octal permission digits. | `chmod 600 notes` |
| `chown USER PATH` | Change owner and primary group as root. | `chown sam notes` |
| `clear` | Clear terminal. | `clear` |
| `cp SRC DST` | Copy or move one regular file to a new name. | `cp notes copy` |
| `craftos` | Request controlled root exit. | `craftos` |
| `crontab` | Edit root tasks as PERIOD_MINUTES DSH_COMMAND. | `crontab` |
| `curl URL` | Return up to 256 KiB via HTTP GET. | `curl https://example.com` |
| `cut -d SEP -f N [FILE]` | Extract a field using a single delimiter. | `cut -d , -f 2 data.csv` |
| `date` | Show UTC time. | `date` |
| `dde [--safe-mode\|--monitor SIDE\|--reset-config\|--autostart on/off]` | Start the optional desktop. F1 menu, F12 return to DSH. | `dde --safe-mode` |
| `df` | Show free bytes and total disk capacity reported by CraftOS. | `df` |
| `discord read CHANNEL_ID \| send` | Read with a bot or send via webhook. Credentials are prompted and never saved. | `discord read CHANNEL_ID` |
| `diskutil` | Show free bytes and total disk capacity reported by CraftOS. | `diskutil` |
| `dmesg` | Read recent system log. | `dmesg` |
| `dos-uninstall` | Request controlled root exit. | `dos-uninstall` |
| `dos-update [check]` | Check develop or stage a verified update. The installer asks before replacing DOS. | `dos-update check` |
| `dosconfig` | Choose language or accent. | `dosconfig` |
| `dpkg -l \| -s\|-L\|-r NAME \| -i FILE.dospkg` | Manage local DOS packages. Dependencies must already be installed. | `dpkg -s hello` |
| `dpx [MONITOR\|calibrate]` | Show dimensions or check pointer mapping in DSH. Q exits. | `dpx` |
| `dsh FILE [args]` | Run a DSH script with $1 to $9. | `dsh demo.dsh sam` |
| `du [DIR] [NAME]` | Walk a tree without following links. find filters by substring. du counts bytes. | `du .` |
| `echo [words]` | Print arguments separated by spaces. | `echo 'Hello DOS'` |
| `env [KEY=value]` | Display variables or set one with export. | `env` |
| `export [KEY=value]` | Display variables or set one with export. | `export LANG=es` |
| `fg [PID]` | Resume a job. fg waits and collects output. | `fg 7` |
| `file PATH` | Describe file type or metadata. | `file notes` |
| `find [DIR] [NAME]` | Walk a tree without following links. find filters by substring. du counts bytes. | `find . note` |
| `fm [DIR]` | Browse directories and read files. Q exits. | `fm /home` |
| `fn NAME BODY` | Define a function with positional arguments or a word alias. | `fn greet 'echo Hello $1'` |
| `grep TEXT [FILE]` | Select lines containing literal text. | `grep error notes` |
| `groupadd NAME` | Remove a user without deleting home or manage a group. | `groupadd lab` |
| `groupdel NAME` | Remove a user without deleting home or manage a group. | `groupdel lab` |
| `head [-n COUNT] [FILE]` | First or last lines. Default 10. | `head -n 3 notes` |
| `help [COMMAND]` | List commands, open one entry or search descriptions. | `help apt` |
| `history` | Show recent DSH commands. | `history` |
| `hostname [NAME]` | Read or persist the system name. | `hostname miko` |
| `id` | Show identity or console session. | `id` |
| `if TEST THEN [ELSE]` | Run quoted commands conditionally. | `if 'grep hi notes' 'echo found' 'echo absent'` |
| `image PATH_OR_URL [MONITOR] [fast\|quality]` | View PNG, BMP, PPM or NFP. +/- zoom, arrows pan, F changes quality, Q closes. | `image photo.png right` |
| `ip` | Show local CC ID, modem, HTTP availability and DOS traffic counters. | `ip` |
| `jobs` | Show session jobs or all processes. | `jobs` |
| `kill PID [STOP\|CONT\|TERM]` | Send a logical signal. Default TERM. | `kill 7 STOP` |
| `less [FILE]` | Read pages with arrows and Q. | `less notes` |
| `ln -s TARGET LINK` | Create logical symlink. | `ln -s notes shortcut` |
| `login` | End the current console session. | `login` |
| `logout` | End the current console session. | `logout` |
| `logview` | Page through recent system messages. | `logview` |
| `ls [-lah] [DIR]` | List files. l shows mode and owner, a includes dot files, h scales sizes. | `ls -lah` |
| `lsdev [SIDE]` | List detected types and optionally methods. lsmod shows logical drivers. | `lsdev` |
| `lsmod [SIDE]` | List detected types and optionally methods. lsmod shows logical drivers. | `lsmod` |
| `lua [FILE]` | Run a DOS Lua file or open the expression REPL. Type exit to leave. | `lua hello.lua` |
| `man [COMMAND]` | List commands, open one entry or search descriptions. | `man wget` |
| `mkdir PATH ...` | Create directory, remove empty directory, ensure file exists or remove file. | `mkdir lab` |
| `monitor SIDE [TEXT]` | Query size or write one row on a monitor. | `monitor right Hello` |
| `more [FILE]` | Read pages with arrows and Q. | `more notes` |
| `mount [SIDE NAME]` | Map a disk read-only at /mnt/NAME for this boot. | `mount left data` |
| `mv SRC DST` | Copy or move one regular file to a new name. | `mv notes newname` |
| `nano FILE` | Edit text. F2 saves. F3 exits. | `nano notes` |
| `netctl status\|on\|off\|open SIDE\|close\|lookup HOST\|send ID TEXT\|put ID FILE\|receive [PATH]` | Root changes network policy and manages the shared Rednet inbox. Transfers are unauthenticated. | `netctl open left` |
| `netstat` | Show local CC ID, modem, HTTP availability and DOS traffic counters. | `netstat` |
| `nice PID ORDER` | Set event dispatch order (0 through 19). Lower runs first. | `nice 7 10` |
| `passwd [NAME]` | Set a new local password. | `passwd sam` |
| `peripherals [SIDE]` | List detected types and optionally methods. lsmod shows logical drivers. | `peripherals` |
| `ping URL` | Measure one HTTP GET in seconds. No ICMP. | `ping https://example.com` |
| `printf FORMAT [values]` | Format %s, %d, %% and backslash-n. | `printf '%s %d' DOS 1` |
| `ps` | Show session jobs or all processes. | `ps` |
| `pwd` | Print working directory. | `pwd` |
| `reboot` | Request controlled root exit. | `reboot` |
| `redstone SIDE [on\|off]` | Read input or change output as root. | `redstone back` |
| `repeat N BODY` | Repeat a quoted command up to 100 times. $i is the counter. | `repeat 3 'echo $i'` |
| `rm PATH ...` | Create directory, remove empty directory, ensure file exists or remove file. | `rm copy` |
| `rmdir PATH ...` | Create directory, remove empty directory, ensure file exists or remove file. | `rmdir lab` |
| `sed s/OLD/NEW/[g] [FILE]` | Literal substitution per line. | `sed s/a/b/g notes` |
| `service NAME ACTION` | Use start, stop, restart, status, enable or disable. | `service netd status` |
| `shutdown` | Request controlled root exit. | `shutdown` |
| `sleep SECONDS` | Suspend the current task. | `sleep 2` |
| `sort [FILE]` | Sort lines, collapse adjacent duplicates or count newlines, words and bytes. | `sort notes` |
| `startdde [--safe-mode\|--monitor SIDE\|--reset-config\|--autostart on/off]` | Start the optional desktop. F1 menu, F12 return to DSH. | `startdde` |
| `startx [--safe-mode\|--monitor SIDE\|--reset-config\|--autostart on/off]` | Start the optional desktop. F1 menu, F12 return to DSH. | `startx` |
| `stat PATH` | Describe file type or metadata. | `stat notes` |
| `su [USER]` | Enter a nested login shell. logout returns. | `su sam` |
| `sudo COMMAND [args]` | Run one command as root after authenticating. | `sudo apt update` |
| `sysinfo` | Show device, platform and disk information. | `sysinfo` |
| `tail [-n COUNT] [FILE]` | First or last lines. Default 10. | `tail -n 2 notes` |
| `tee FILE` | Save and repeat stdin. | `echo abc \| tee copy` |
| `top` | Live process table. Q exits. | `top` |
| `touch PATH ...` | Create directory, remove empty directory, ensure file exists or remove file. | `touch notes` |
| `tr FROM TO` | Translate bytes of stdin with equal-length sets. | `echo abc \| tr abc ABC` |
| `tree [DIR] [NAME]` | Walk a tree without following links. find filters by substring. du counts bytes. | `tree /home` |
| `turtle` | Show turtle fuel and selected slot. | `turtle` |
| `umount NAME` | Remove a DOS disk mapping. | `umount data` |
| `uname` | Print DOS and CraftOS versions. | `uname` |
| `uniq [FILE]` | Sort lines, collapse adjacent duplicates or count newlines, words and bytes. | `uniq notes` |
| `uptime` | Seconds since the computer started. | `uptime` |
| `useradd NAME` | Create a local account and home. | `useradd sam` |
| `userdel NAME` | Remove a user without deleting home or manage a group. | `userdel sam` |
| `usermod NAME GROUP\|+sudo\|-sudo` | Change primary group or sudo permission. | `usermod sam +sudo` |
| `users` | Show identity or console session. | `users` |
| `version` | Print DOS and CraftOS versions. | `version` |
| `wc [FILE]` | Sort lines, collapse adjacent duplicates or count newlines, words and bytes. | `wc notes` |
| `wget URL PATH` | Download a new file, up to 512 KiB. | `wget https://example.com page.html` |
| `whereis NAME` | Resolve DSH command path. | `whereis nano` |
| `which NAME` | Resolve DSH command path. | `which grep` |
| `who` | Show identity or console session. | `who` |
| `whoami` | Show identity or console session. | `whoami` |
