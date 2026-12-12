# Repository Guidelines

## Project Structure

Monitor Pin is a Swift menu bar app for macOS. In `MonitorPin.swift`, `Display.current` enumerates screens, `change(_:on:)` applies CoreGraphics display changes, and the `Pin` delegate manages the menu and restores displays. The menu bar icons use system symbols. Edit the root `Info.plist` for bundle metadata. `build.sh` copies it into the generated `Monitor Pin.app/` bundle, which Git ignores.

## Build and Run

From the repository root on macOS with Apple’s Command Line Tools installed, use these commands in order.

1. `bash build.sh` compiles the Swift source with size optimization and ad hoc signs the app.
2. `"Monitor Pin.app/Contents/MacOS/MonitorPin" --check` probes the private display-control symbol without changing the layout. Exit status 0 means the symbol is available.
3. `open "Monitor Pin.app"` starts the menu bar app.

## Coding Style

Use four spaces for Swift indentation, upper camel case for types such as `Display`, and lower camel case for methods and properties such as `verifySoon()` and `hiddenIDs`. Follow the existing `guard` pattern for unavailable symbols and failed configuration calls. Keep display changes app-scoped with `.forAppOnly` so quitting releases them. The project has no configured formatter or linter.

## Testing

Testing is manual, with no automated test suite or coverage threshold. After rebuilding, run `--check`. With two extended displays, confirm launch preserves the layout, pin one display, and verify only the selected screen stays active. Choose **Restore Displays** and verify both screens return. Pin again and quit while pinned to check restoration on exit.

## Commits and Pull Requests

Git history is unavailable in this checkout. Use a short imperative commit subject such as `Clarify duplicate display names`. In a pull request, explain the user-visible change, link any related issue, and record the macOS version, display setup, and checks performed. For menu changes, include a screenshot showing the affected state.
