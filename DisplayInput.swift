import AppKit
import IOKit.ps

enum DeskMode: Int, CaseIterable {
    case soloMini, soloWork, miniLeft, miniRight

    var title: String {
        switch self {
        case .soloMini: return "Both on Mac mini"
        case .soloWork: return "Both on Work MacBook Pro"
        case .miniLeft: return "Left: Mac mini · Right: Work"
        case .miniRight: return "Left: Work · Right: Mac mini"
        }
    }

    var inputs: [Int] {
        switch self {
        case .soloMini: return [DisplayInput.macMini, DisplayInput.macMini]
        case .soloWork: return [DisplayInput.workMac, DisplayInput.workMac]
        case .miniLeft: return [DisplayInput.macMini, DisplayInput.workMac]
        case .miniRight: return [DisplayInput.workMac, DisplayInput.macMini]
        }
    }

    /// Split layouts assign each Mac a different screen.
    var isSplit: Bool {
        inputs.contains(DisplayInput.macMini) && inputs.contains(DisplayInput.workMac)
    }
}

enum DisplayInput {
    // Input codes offered in the menu on the Dell P3225QE.
    static let macMini = 15
    static let workMac = 27
    static let dellPorts = [(macMini, "Mac mini (DisplayPort)"), (workMac, "Work MacBook Pro (USB-C)")]

    // In this desk setup the notebook is wired to USB-C and the desktop to DP.
    static let local: Int = {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return macMini }
        let hasBattery = sources.contains { source in
            let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any]
            return details?[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
        }
        return hasBattery ? workMac : macMini
    }()

    static func label(_ code: Int) -> String {
        if code == 17 { return "HDMI" }
        if let port = dellPorts.first(where: { $0.0 == code }) { return port.1 }
        return String(format: "Input 0x%02X", code)
    }

    private static func run(_ arguments: [String]) -> String? {
        let task = Process()
        task.executableURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/m1ddc")
        task.arguments = ["display"] + arguments
        let output = Pipe()
        task.standardOutput = output
        do { try task.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { return nil }
        return String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func read(_ uuid: String) -> Int? {
        guard let text = run(["uuid=" + uuid, "get", "input"]), let value = UInt16(text) else { return nil }
        // The P3225QE repeats the selected input in both bytes of its reply.
        return Int(value & 0xff)
    }

    static func select(_ code: Int, on uuid: String) -> Bool {
        run(["uuid=" + uuid, "set", "input", String(code)]) != nil
    }

    // Direct DDC discovery also sees monitors that have disappeared from NSScreen.
    // Split out as a pure function so the list parser is testable without hardware.
    static func parseList(_ list: String) -> [UInt32: [String]] {
        var found: [UInt32: [String]] = [:]
        for block in ("\n" + list).components(separatedBy: "\n[").dropFirst() {
            var fields: [String: String] = [:]
            for line in block.components(separatedBy: "\n") where line.hasPrefix(" - ") {
                let parts = line.dropFirst(3).split(separator: ":", maxSplits: 1)
                if parts.count == 2 { fields[String(parts[0])] = parts[1].trimmingCharacters(in: .whitespaces) }
            }
            if fields["Product name"] == "DELL P3225QE",
               let number = fields["Serial"]?.split(separator: " ").first.flatMap({ UInt32($0) }),
               let serial = fields["AN Serial"], !serial.isEmpty { found[number, default: []].append(serial) }
        }
        return found
    }

    static func apply(_ mode: DeskMode, serials: [UInt32], localInput: Int = local) -> String? {
        guard serials.count == 2, mode.inputs.count == 2,
              let list = run(["list", "all", "detailed"]) else { return "Connect both monitors and enable DDC/CI." }
        let found = parseList(list)
        let selectors = serials.compactMap { found[$0]?.count == 1 ? found[$0]?.first : nil }
        guard Set(selectors).count == 2 else { return "Both desk monitors must be reachable over DDC/CI." }
        // Keep the issuing Mac visible first when the preset assigns it a screen.
        for i in mode.inputs.indices.sorted(by: { mode.inputs[$0] == localInput && mode.inputs[$1] != localInput }) {
            let selector = "serial=" + selectors[i]
            let code = mode.inputs[i]
            if let value = run([selector, "get", "input"]).flatMap(UInt16.init), Int(value & 0xff) == code { continue }
            guard run([selector, "set", "input", String(code)]) != nil else {
                return "Couldn’t switch the " + (i == 0 ? "left" : "right") + " monitor. Reapply the mode to retry."
            }
        }
        return nil
    }
}
