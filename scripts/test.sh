#!/bin/bash
# Runs the unit tests. With only the Command Line Tools installed, SwiftPM
# does not find the Testing framework by itself, so point it there.
set -euo pipefail
cd "$(dirname "$0")/.."
flags=()
dev="$(xcode-select -p)"
if [[ "$dev" == */CommandLineTools ]]; then
    fw="$dev/Library/Developer/Frameworks"
    lib="$dev/Library/Developer/usr/lib"
    flags=(-Xswiftc -F -Xswiftc "$fw" -Xlinker -F -Xlinker "$fw"
           -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$lib")
fi
exec swift test ${flags[@]+"${flags[@]}"} "$@"
