# Repository Guidelines

## Project Structure

Monitor Pin is a Swift menu bar app for macOS.

- `MonitorPin.swift` — app entry point, `Display`/`rememberPositions` (pure read + explicit persistence), `Pin` delegate (menu bar icon, display pin/restore, desk-mode flow).
- `DisplayMap.swift` — pure layout-position naming (`layoutPositions`).
- `DisplayInput.swift` — `DeskMode` presets, `DisplayInput` (m1ddc helper invocation, pure `parseList`), local-host detection.
- `DeskPanel.swift` — SwiftUI popover UI.
- `PinShortcut.swift` — ⌃⌥⌘P hot key.
- `Tests/main.swift` — dependency-free checks for the pure logic; `test.sh` builds and runs them.
- `build.sh` — compiles sources plus `vendor/m1ddc` and ad-hoc signs `Monitor Pin.app/` (gitignored). `Info.plist` (root) is copied into the bundle by `build.sh`.

## Build and Run

From the repository root on macOS with Apple’s Command Line Tools installed, use these commands in order.

1. `bash build.sh` compiles the Swift source with size optimization and ad hoc signs the app.
2. `bash test.sh` runs the pure-logic checks (layout naming, desk-mode mapping, list parsing).
3. `"Monitor Pin.app/Contents/MacOS/MonitorPin" --check` probes the private display-control symbol without changing the layout. Exit status 0 means the symbol is available.
4. `open "Monitor Pin.app"` starts the menu bar app.

## Coding Style

Use four spaces for Swift indentation, upper camel case for types such as `Display`, and lower camel case for methods and properties such as `verifySoon()` and `deskSerials()`. Follow the existing `guard` pattern for unavailable symbols and failed configuration calls. Keep display changes app-scoped with `.forAppOnly` so quitting releases them. Keep `Display` reads pure — persistence (positions, desk serials) happens only in explicit `remember*`/`note*` calls. The project has no configured formatter or linter.

## Testing

Testing is mostly manual, with no full automated suite or coverage threshold. `bash test.sh` covers the pure logic. After rebuilding, run `--check`. With two extended displays, confirm launch preserves the layout, pin one display, and verify only the selected screen stays active. Choose **Restore Displays** and verify both screens return. Pin again and quit while pinned to check restoration on exit.

## Commits and Pull Requests

Use a short imperative commit subject such as `Clarify duplicate display names`. In a pull request, explain the user-visible change, link any related issue, and record the macOS version, display setup, and checks performed. For menu changes, include a screenshot showing the affected state.
