#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="Monitor Pin.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
swiftc -Osize -module-cache-path "${TMPDIR:-/tmp}/monitor-pin-cache" MonitorPin.swift -o "$app/Contents/MacOS/MonitorPin"
codesign --force --sign - "$app"
