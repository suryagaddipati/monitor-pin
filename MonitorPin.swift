import AppKit

typealias ID = CGDirectDisplayID
typealias Enable = @convention(c) (CGDisplayConfigRef, ID, Int32) -> CGError

// Resolve at runtime so an OS change cannot prevent the app from launching.
let enable: Enable? = {
    let handle = dlopen(nil, RTLD_LAZY)
    guard let symbol = dlsym(handle, "CGSConfigureDisplayEnabled")
        ?? dlsym(handle, "SLSConfigureDisplayEnabled") else { return nil }
    return unsafeBitCast(symbol, to: Enable.self)
}()

struct Display {
    let id: ID
    let name: String
    static var current: [Display] {
        let screens = NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
        return screens.compactMap { screen in
            guard let id = screen.deviceDescription[.init("NSScreenNumber")] as? ID else { return nil }
            let name = screen.localizedName
            let peers = screens.filter { $0.localizedName == name }
            let suffix = peers.count == 2 && peers[0].frame.minX != peers[1].frame.minX
                ? (peers[0] == screen ? " (Left)" : " (Right)")
                : (peers.count > 1 ? " (#\(id))" : "")
            return Display(id: id, name: name + suffix)
        }
    }
}

func change(_ ids: [ID], on: Bool) -> Bool {
    guard let enable, !ids.isEmpty else { return false }
    var ref: CGDisplayConfigRef?
    guard CGBeginDisplayConfiguration(&ref) == .success, let config = ref else { return false }
    for id in ids {
        if enable(config, id, on ? 1 : 0) != .success {
            CGCancelDisplayConfiguration(config)
            return false
        }
    }
    return CGCompleteDisplayConfiguration(config, .forAppOnly) == .success
}

final class Pin: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    var kept: Display?
    var hiddenIDs = [ID]()
    var check: DispatchWorkItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        updateIcon()
    }

    func updateIcon() {
        item.button?.image = NSImage(systemSymbolName: kept == nil ? "display" : "pin.fill",
                                    accessibilityDescription: "Monitor Pin")
        item.button?.toolTip = kept.map { "Pinned to " + $0.name } ?? "Monitor Pin"
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let kept {
            menu.addItem(withTitle: kept.name, action: nil, keyEquivalent: "").state = .on
            menu.addItem(withTitle: "Restore Displays", action: #selector(restore), keyEquivalent: "r").target = self
        } else {
            let screens = Display.current
            if enable == nil || screens.count < 2 {
                menu.addItem(withTitle: enable == nil ? "Display control unavailable" : "Connect another display",
                             action: nil, keyEquivalent: "")
            } else {
                for screen in screens {
                    let row = menu.addItem(withTitle: "Pin to " + screen.name, action: #selector(pin), keyEquivalent: "")
                    row.target = self
                    row.representedObject = screen.id
                }
            }
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Reset All Displays", action: #selector(resetAllDisplays), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Quit Monitor Pin", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    @objc func pin(_ sender: NSMenuItem) {
        let screens = Display.current
        guard kept == nil, let target = screens.first(where: { $0.id == sender.representedObject as? ID }),
              CGDisplayIsActive(target.id) != 0 else { return }
        let others = screens.map(\.id).filter { $0 != target.id }
        guard change(others, on: false) else { return error("Couldn’t pin this display.") }
        kept = target
        hiddenIDs = others
        updateIcon()
        verifySoon()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { verifySoon() }

    func verifySoon() {
        check?.cancel()
        guard kept != nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, let target = self.kept else { return }
            if CGDisplayIsActive(target.id) == 0 || Display.current.map(\.id) != [target.id] {
                self.restore()
            }
        }
        check = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    @objc func restore() {
        check?.cancel()
        guard kept != nil else { return }
        let missing = hiddenIDs.filter { CGDisplayIsActive($0) == 0 }
        if !missing.isEmpty && !change(missing, on: true) {
            // Ending the app-scoped transaction restores the session layout.
            NSApp.terminate(nil)
            return
        }
        clearPin()
    }

    @objc func resetAllDisplays() {
        check?.cancel()
        CGRestorePermanentDisplayConfiguration()
        clearPin()
    }

    private func clearPin() {
        kept = nil
        hiddenIDs = []
        updateIcon()
    }

    func error(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = "Check the display connections and exit full-screen mode before trying again."
        alert.runModal()
    }
}

if CommandLine.arguments.contains("--check") {
    print("Display control available:", enable != nil)
    exit(enable == nil ? 1 : 0)
}
let app = NSApplication.shared
let delegate = Pin()
app.delegate = delegate
app.run()
