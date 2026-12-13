#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="Monitor Pin.app"
mkdir -p "$app/Contents/MacOS"
mkdir -p "$app/Contents/Helpers" "$app/Contents/Resources"
clang -Os -fmodules -Ivendor/m1ddc/headers vendor/m1ddc/sources/*.m -framework CoreDisplay -o "$app/Contents/Helpers/m1ddc"
codesign --force --sign - "$app/Contents/Helpers/m1ddc"
cp vendor/m1ddc/LICENSE "$app/Contents/Resources/m1ddc-LICENSE"
cp Info.plist "$app/Contents/"
swiftc -Osize -module-cache-path "${TMPDIR:-/tmp}/monitor-pin-cache" MonitorPin.swift DisplayInput.swift DisplayMap.swift DeskPanel.swift PinShortcut.swift -o "$app/Contents/MacOS/MonitorPin"
codesign --force --sign - "$app"
