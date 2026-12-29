#!/bin/bash
# Runs the tests. Works with full Xcode and with Command Line Tools only, where Swift Testing
# is installed but not on the default search path. Extra arguments go to `swift test`.
set -euo pipefail
cd "$(dirname "$0")/.."
flags=()
dev="$(xcode-select -p)"
if [[ "$dev" == *CommandLineTools* ]]; then
    fw="$dev/Library/Developer/Frameworks"
    lib="$dev/Library/Developer/usr/lib"
    flags=(-Xswiftc -F -Xswiftc "$fw" -Xlinker -F -Xlinker "$fw"
           -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$lib")
fi
exec swift test ${flags[@]+"${flags[@]}"} "$@"
