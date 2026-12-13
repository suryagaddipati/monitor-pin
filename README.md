# Monitor Pin

Open Monitor Pin.app and click the display icon in the menu bar. Pick a layout from the four illustrated tiles. Use the pin beside a screen to keep just that screen, and click it again to restore both. Open the same display icon to restore displays or quit. Opening the app alone leaves the display layout unchanged.

Choose **Reset displays** to clear the pin and reapply your saved macOS display configuration. This option is available even when no screen is pinned.

The build targets Apple Silicon on macOS 26. To use the panel from the work MacBook Pro, copy the app to Applications on that Mac and launch it while both Dells show its USB-C inputs. Arrange the Dells in the same physical left/right order in Displays settings on each Mac. Either copy can request both input changes in one click. The hosts do not communicate. Rebuild locally with `bash build.sh` using Apple's Command Line Tools. Run `"Monitor Pin.app/Contents/MacOS/MonitorPin" --check` to check private API availability without changing displays.

Use separate extended displays. macOS handles window relocation and may change window positions. This utility uses an undocumented display switch and app-scoped CoreGraphics changes. macOS updates, docks and full-screen apps may interfere. If the layout changes unexpectedly, the app attempts to restore displays. If restoration fails it exits to release the app-scoped changes. Use **Quit** to restore hidden displays before exit.

## Desk controls

- Monitor Pin follows the layout in macOS Displays settings and automatically names the screens, for example **Left** and **Right**. A lone screen keeps its last position name. To override it, click its name, edit it, and choose **Save**. The name follows its hardware serial number or, for a display with no serial, its macOS display UUID. Save an empty name to restore the default.
- Move the pointer to the screen you want to keep and press **Control–Option–Command–P**. Press the same shortcut to restore the other screens. If another app owns the shortcut, use the pin beside the screen name.
- Click the menu bar display icon and select one of the four visual layouts at the top. Choose both screens on one Mac or pick which side each Mac uses. If the two Dells are the only active displays, split modes pin the Mac issuing the command to its assigned screen. The notebook uses USB-C and the desktop uses DisplayPort. With the notebook display open, the laptop screen stays available. Each Mac manages its own desktop layout.
- Show both screens on each Mac once so each copy remembers their left/right order. When both screens show Work, choose the next layout in the work Mac’s panel. If only the mini has the app, use either Dell’s joystick to switch its input to **DisplayPort**. The Mac mini desktop becomes visible on that screen, so you can open Monitor Pin and choose your next layout.
- The source switch beside each display name shows the current input. Choose **Mini** for DisplayPort or **Work** for USB-C. Enable DDC/CI in the monitor’s settings. If the monitor stops answering on the Mac’s connection after switching, use its joystick to switch back.
- Run `"Monitor Pin.app/Contents/MacOS/MonitorPin" --inputs` for a read-only input report. Displays that macOS no longer lists are omitted.

The build bundles the MIT-licensed [m1ddc helper](https://github.com/waydabber/m1ddc/tree/13d3c78010cf0d6e04cbfd5875cf55c2eaa2d5c7) from `vendor/m1ddc` for DDC/CI on Apple Silicon.
