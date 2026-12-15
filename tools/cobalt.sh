#!/bin/sh
# Run after tools/check.py. External inputs are contained in ignored dist.
set -eu
url=https://maven.squiddev.cc/cc/tweaked/cobalt/0.9.6/cobalt-0.9.6.jar
rom=https://raw.githubusercontent.com/cc-tweaked/CC-Tweaked/018ce7c8a5cab989204d8dfd8c00cb2daae523e2/projects/core/src/main/resources/data/computercraft/lua/rom
fetch_file() {
    curl --fail --silent --show-error --proto '=https' --retry 2 --max-time 45 "$1" -o "$2"
}
fetch_file "$url" dist/test-cobalt.jar
printf '%s  dist/test-cobalt.jar\n' "774034d31b10192ca5fafdb551a525c57c6553b9c5b53b17e774fd8ff2f4b300" | sha256sum --check -
fetch_file "$rom/apis/textutils.lua" dist/test-textutils.lua
fetch_file "$rom/modules/main/cc/expect.lua" dist/test-expect.lua
fetch_file "$rom/modules/main/cc/strings.lua" dist/test-strings.lua
fetch_file "$rom/modules/main/cc/audio/dfpwm.lua" dist/test-dfpwm.lua
java -Xmx512m -cp dist/test-cobalt.jar tests/CobaltCheck.java crypto core images online integration dpx audio desktop
