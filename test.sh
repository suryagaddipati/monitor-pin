#!/bin/bash
set -eu
cd "$(dirname "$0")"
swiftc -module-cache-path "${TMPDIR:-/tmp}/monitor-pin-test-cache" \
    DisplayMap.swift DisplayInput.swift Tests/main.swift -o "${TMPDIR:-/tmp}/monitor-pin-tests"
"${TMPDIR:-/tmp}/monitor-pin-tests"
