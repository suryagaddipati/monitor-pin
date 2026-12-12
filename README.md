# Monitor Pin

Open Monitor Pin.app and click the display icon in the menu bar. Choose the screen to keep. Click the pin to restore displays or quit. Opening the app alone leaves the display layout unchanged.

Choose **Reset All Displays** to clear the pin and reapply your saved macOS display configuration. This option is available even when no screen is pinned.

The included build targets this Apple Silicon Mac running macOS 26. Rebuild locally with `bash build.sh` using Apple's Command Line Tools. Run `"Monitor Pin.app/Contents/MacOS/MonitorPin" --check` to check private API availability without changing displays.

Use separate extended displays. macOS handles window relocation and may change window positions. This utility uses an undocumented display switch and app-scoped CoreGraphics changes. macOS updates, docks and full-screen apps may interfere. If the layout changes unexpectedly, the app attempts to restore displays. If restoration fails it exits to release the app-scoped changes. To force quit from Terminal use `killall MonitorPin`.
