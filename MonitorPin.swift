import AppKit
import SwiftUI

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
    let frame: NSRect
    let isDellP3225QE: Bool
    let defaultName: String
    let uuid: String
    let serial: UInt32
    let aliasKey: String
    /// Key the saved position of this screen is stored under.
    let positionKey: String
    /// Position computed from the current layout ("Left", "Top", …), empty when undetermined.
    let position: String
    var name: String { UserDefaults.standard.string(forKey: aliasKey) ?? defaultName }

    /// Pure: reads display state and saved aliases/positions but never writes.
    /// Persist with `rememberPositions` at refresh points.
    static func current() -> [Display] {
        let defaults = UserDefaults.standard
        let screens = NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
        let positions = layoutPositions(screens.map(\.frame))
        return zip(screens, positions).compactMap { screen, position in
            guard let id = screen.deviceDescription[.init("NSScreenNumber")] as? ID else { return nil }
            let name = screen.localizedName
            guard let uuid = CGDisplayCreateUUIDFromDisplayID(id)?.takeRetainedValue() else { return nil }
            let uuidString = CFUUIDCreateString(nil, uuid) as String
            let vendor = CGDisplayVendorNumber(id)
            let model = CGDisplayModelNumber(id)
            let serial = CGDisplaySerialNumber(id)
            let identity = serial == 0 ? uuidString : "\(vendor)-\(model)-\(serial)"
            let positionKey = "displayPosition." + identity
            let savedPosition = defaults.string(forKey: positionKey)
            let location = position.isEmpty ? (savedPosition ?? "") : position
            let defaultName = location.isEmpty ? name : location
            return Display(id: id, frame: screen.frame, isDellP3225QE: vendor == 0x10ac && model == 0x437f,
                           defaultName: defaultName, uuid: uuidString, serial: serial,
                           aliasKey: "displayName." + identity, positionKey: positionKey, position: position)
        }
    }
}

/// Persist current positions, called at refresh points rather than inside the Display getter.
func rememberPositions(_ displays: [Display]) {
    let defaults = UserDefaults.standard
    for display in displays where !display.position.isEmpty {
        if defaults.string(forKey: display.positionKey) != display.position {
            defaults.set(display.position, forKey: display.positionKey)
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

final class Pin: NSObject, NSApplicationDelegate, ObservableObject {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    @Published var kept: Display?
    var hiddenIDs = [ID]()
    var check: DispatchWorkItem?

    var shortcuts: PinShortcut?
    @Published var modeInProgress = false
    var queuedMode: DeskMode?

    /// Pure: learnable serials from the current layout, else the saved order.
    func deskSerials() -> [UInt32] {
        let screens = Display.current().filter(\.isDellP3225QE)
        let serials = screens.map(\.serial)
        if screens.count == 2, screens[0].frame.midX < screens[1].frame.midX,
           !serials.contains(0), Set(serials).count == 2 {
            return serials
        }
        return UserDefaults.standard.array(forKey: "deskSerialsLeftToRight") as? [UInt32] ?? []
    }

    func noteDeskSerials(_ serials: [UInt32]) {
        let key = "deskSerialsLeftToRight"
        if UserDefaults.standard.array(forKey: key) as? [UInt32] != serials {
            UserDefaults.standard.set(serials, forKey: key)
        }
    }
    let inputQueue = DispatchQueue(label: "local.monitorpin.inputs")
    @Published var lastReads: [String: (time: Date, code: Int?)] = [:]
    var pendingReads = Set<String>()
    @Published var pendingWrites = Set<String>()
    @Published var screens: [Display] = []
    let panel = NSPopover()

    func applicationDidFinishLaunching(_ notification: Notification) {
        item.button?.target = self
        item.button?.action = #selector(togglePanel)
        panel.behavior = .transient
        noteDeskSerials(deskSerials())
        shortcuts = PinShortcut { [weak self] in
            guard let self, !self.modeInProgress else { return }
            self.toggleAtPointer()
        }
        updateIcon()
    }

    func updateIcon() {
        item.button?.image = NSImage(systemSymbolName: "display",
                                    accessibilityDescription: "Monitor Pin")
        item.button?.toolTip = kept.map { "Pinned to " + $0.name } ?? "Monitor Pin"
    }

    @objc func togglePanel() {
        if panel.isShown { panel.performClose(nil); return }
        guard let button = item.button else { return }
        refreshPanel()
        panel.contentViewController = NSHostingController(rootView: DeskPanel(pin: self))
        panel.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        panel.contentViewController?.view.window?.makeKey()
    }

    func refreshPanel() {
        screens = Display.current()
        rememberPositions(screens)
        for screen in screens { refreshInput(screen) }
    }

    var deskScreens: [Display] { screens.filter(\.isDellP3225QE) }

    var activeLayout: DeskMode? {
        let desk = deskScreens
        guard desk.count == 2 else { return nil }
        let inputs = desk.compactMap { lastReads[$0.uuid]?.code }
        return DeskMode.allCases.first { $0.inputs == inputs }
    }

    func refreshInput(_ screen: Display) {
        if let read = lastReads[screen.uuid], Date().timeIntervalSince(read.time) < 2 { return }
        guard !pendingWrites.contains(screen.uuid), pendingReads.insert(screen.uuid).inserted else { return }
        inputQueue.async {
            let code = DisplayInput.read(screen.uuid)
            DispatchQueue.main.async {
                self.pendingReads.remove(screen.uuid)
                guard !self.pendingWrites.contains(screen.uuid) else { return }
                self.lastReads[screen.uuid] = (Date(), code)
            }
        }
    }

    func switchInput(_ code: Int, on screen: Display) {
        guard screen.isDellP3225QE, pendingWrites.insert(screen.uuid).inserted else { return }
        inputQueue.async {
            let sent = DisplayInput.select(code, on: screen.uuid)
            DispatchQueue.main.async {
                self.pendingWrites.remove(screen.uuid)
                self.lastReads.removeValue(forKey: screen.uuid)
                self.refreshInput(screen)
                if !sent { self.error("Couldn’t switch the input on " + screen.name + ".") }
            }
        }
    }

    func rename(_ screen: Display, to name: String) {
        let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { UserDefaults.standard.removeObject(forKey: screen.aliasKey) }
        else { UserDefaults.standard.set(value, forKey: screen.aliasKey) }
        screens = Display.current()
        rememberPositions(screens)
        updateIcon()
    }

    private var displayAtPointer: Display? {
        let point = NSEvent.mouseLocation
        return Display.current().first { NSMouseInRect(point, $0.frame, false) }
    }

    func applyDeskMode(_ mode: DeskMode) {
        if modeInProgress { queuedMode = mode; return }
        let serials = deskSerials()
        noteDeskSerials(serials)
        guard serials.count == 2 else { return error("Show both monitors on this Mac once to learn Left and Right.") }
        if kept != nil {
            guard restoreHiddenDisplays() else { return error("Couldn’t restore displays before switching modes.") }
            clearPin()
        }
        modeInProgress = true
        inputQueue.async {
            let failure = DisplayInput.apply(mode, serials: serials)
            DispatchQueue.main.async {
                self.modeInProgress = false
                self.lastReads.removeAll()
                if self.panel.isShown { self.refreshPanel() }
                if let next = self.queuedMode {
                    self.queuedMode = nil
                    self.applyDeskMode(next)
                    return
                }
                if let failure { self.error(failure); return }
                if mode.isSplit,
                   let side = mode.inputs.firstIndex(of: DisplayInput.local) {
                    let serial = serials[side]
                    let desk = Display.current().filter(\.isDellP3225QE)
                    if desk.count == 2, let target = desk.first(where: { $0.serial == serial }) {
                        self.pinDisplay(target.id)
                    }
                }
            }
        }
    }

    func toggleAtPointer() {
        if kept != nil { restore(); return }
        if let display = displayAtPointer { pinDisplay(display.id) }
    }

    func pinDisplay(_ id: ID) {
        let screens = Display.current()
        guard kept == nil, enable != nil, screens.count > 1, let target = screens.first(where: { $0.id == id }),
              CGDisplayIsActive(target.id) != 0 else { return }
        let others = screens.map(\.id).filter { $0 != target.id }
        guard change(others, on: false) else { return error("Couldn’t pin this display.") }
        kept = target
        hiddenIDs = others
        updateIcon()
        verifySoon()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if !modeInProgress && kept == nil { noteDeskSerials(deskSerials()) }
        if panel.isShown { refreshPanel() }
        verifySoon()
    }

    func verifySoon() {
        check?.cancel()
        guard kept != nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self, let target = self.kept else { return }
            if CGDisplayIsActive(target.id) == 0 || Display.current().map(\.id) != [target.id] {
                self.restore()
            }
        }
        check = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: work)
    }

    func applicationWillTerminate(_ notification: Notification) {
        check?.cancel()
        if kept != nil { _ = restoreHiddenDisplays() }
    }

    private func restoreHiddenDisplays() -> Bool {
        let missing = hiddenIDs.filter { CGDisplayIsActive($0) == 0 }
        return missing.isEmpty || change(missing, on: true)
    }

    @objc func restore() {
        check?.cancel()
        guard kept != nil else { return }
        if !restoreHiddenDisplays() {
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

@main
enum MonitorPinApp {
    static func main() {
        if CommandLine.arguments.contains("--check") {
            print("Display control available:", enable != nil)
            exit(enable == nil ? 1 : 0)
        }
        if CommandLine.arguments.contains("--inputs") {
            for display in Display.current() {
                print(display.name + " · " + (DisplayInput.read(display.uuid).map(DisplayInput.label) ?? "Input unavailable"))
            }
            return
        }
        let app = NSApplication.shared
        let delegate = Pin()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
