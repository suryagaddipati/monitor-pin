import SwiftUI

/// Mini and Work have distinct silhouettes as well as different colors.
private struct ScreenPreview: View {
    let mini: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let sky = mini ? [Color(red: 1, green: 0.84, blue: 0.61), Color(red: 0.92, green: 0.54, blue: 0.39)]
                           : [Color(red: 0.72, green: 0.86, blue: 0.94), Color(red: 0.47, green: 0.61, blue: 0.81)]
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: sky),
                         startPoint: .zero, endPoint: CGPoint(x: w, y: h)))
            if mini {
                context.fill(Path(ellipseIn: CGRect(x: w * 0.62, y: h * 0.15, width: h * 0.27, height: h * 0.27)),
                             with: .color(Color(red: 1, green: 0.94, blue: 0.76)))
            }
            var back = Path()
            back.move(to: CGPoint(x: 0, y: h * 0.70))
            if mini {
                back.addQuadCurve(to: CGPoint(x: w, y: h * 0.52), control: CGPoint(x: w * 0.48, y: h * 0.16))
            } else {
                back.addLine(to: CGPoint(x: w * 0.35, y: h * 0.24))
                back.addLine(to: CGPoint(x: w * 0.55, y: h * 0.52))
                back.addLine(to: CGPoint(x: w * 0.77, y: h * 0.32))
                back.addLine(to: CGPoint(x: w, y: h * 0.69))
            }
            back.addLine(to: CGPoint(x: w, y: h)); back.addLine(to: CGPoint(x: 0, y: h)); back.closeSubpath()
            context.fill(back, with: .color(mini ? Color(red: 0.77, green: 0.39, blue: 0.27) : Color(red: 0.31, green: 0.47, blue: 0.63)))
            var front = Path()
            front.move(to: CGPoint(x: 0, y: h * 0.82))
            front.addQuadCurve(to: CGPoint(x: w, y: h * 0.6), control: CGPoint(x: w * 0.44, y: h * 1.11))
            front.addLine(to: CGPoint(x: w, y: h)); front.addLine(to: CGPoint(x: 0, y: h)); front.closeSubpath()
            context.fill(front, with: .color(mini ? Color(red: 0.54, green: 0.27, blue: 0.22) : Color(red: 0.16, green: 0.33, blue: 0.42)))
        }
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .aspectRatio(1.85, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct LayoutTile: View {
    let mode: DeskMode
    let selected: Bool
    let action: () -> Void
    @State private var hovered = false

    private var caption: String {
        switch mode {
        case .soloMini: return "Mac mini only"
        case .soloWork: return "Work only"
        case .miniLeft: return "Mini left · Work right"
        case .miniRight: return "Work left · Mini right"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 3) {
                    ScreenPreview(mini: mode.inputs[0] == DisplayInput.macMini)
                    ScreenPreview(mini: mode.inputs[1] == DisplayInput.macMini)
                }
                HStack(spacing: 4) {
                    Text(caption).font(.system(size: 12, weight: .medium))
                    Spacer(minLength: 0)
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                }
            }
            .padding(9)
            .background(.primary.opacity(hovered ? 0.09 : 0.04), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Color.accentColor : .primary.opacity(0.09),
                                                                      lineWidth: selected ? 1.6 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel(mode.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ScreenRow: View {
    let screen: Display
    @ObservedObject var pin: Pin
    @State private var editing = false
    @State private var draft = ""
    @FocusState private var focused: Bool

    func save() {
        pin.rename(screen, to: draft)
        editing = false
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "display").foregroundStyle(.secondary)
            if editing {
                TextField(screen.defaultName, text: $draft)
                    .textFieldStyle(.roundedBorder).focused($focused)
                    .onAppear { focused = true }
                    .onSubmit { save() }
                    .onExitCommand { editing = false }
                Button("Save", action: save).controlSize(.small)
            } else {
                Button {
                    draft = screen.name
                    editing = true
                } label: {
                    HStack(spacing: 5) {
                        Text(screen.name).lineLimit(1)
                        Image(systemName: "pencil").font(.caption2).foregroundStyle(.secondary)
                    }
                }.buttonStyle(.plain).help("Rename " + screen.name)
                Spacer(minLength: 4)
                if screen.isDellP3225QE, let code = pin.lastReads[screen.uuid]?.code {
                    Picker("Source for " + screen.name, selection: Binding(get: { code }, set: { pin.switchInput($0, on: screen) })) {
                        Text("Mini").tag(DisplayInput.macMini)
                        Text("Work").tag(DisplayInput.workMac)
                        if !DisplayInput.dellPorts.contains(where: { $0.0 == code }) { Text(DisplayInput.label(code)).tag(code) }
                    }
                    .labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width: 114)
                    .disabled(pin.pendingWrites.contains(screen.uuid))
                } else {
                    Text(pin.lastReads[screen.uuid] == nil ? "Reading…" : "Input unavailable").font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    if pin.kept?.id == screen.id { pin.restore() } else { pin.pinDisplay(screen.id) }
                } label: {
                    Image(systemName: pin.kept?.id == screen.id ? "pin.fill" : "pin")
                        .frame(width: 20, height: 22)
                }
                .buttonStyle(.plain)
                .help(pin.kept?.id == screen.id ? "Restore displays" : "Pin to " + screen.name)
                .accessibilityLabel(pin.kept?.id == screen.id ? "Restore displays" : "Pin to " + screen.name)
                .disabled(pin.kept?.id != screen.id && (enable == nil || pin.screens.count < 2))
            }
        }
        .frame(height: 27)
    }
}

struct DeskPanel: View {
    @ObservedObject var pin: Pin

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Desk layout").font(.system(size: 22, weight: .semibold, design: .rounded))
                Spacer()
                if pin.modeInProgress { ProgressView().controlSize(.small) }
            }
            .padding(.bottom, 13)
            VStack(spacing: 7) {
                ForEach([[DeskMode.soloMini, .soloWork], [.miniLeft, .miniRight]], id: \.self) { row in
                    HStack(spacing: 7) {
                        ForEach(row, id: \.self) { mode in
                            LayoutTile(mode: mode, selected: pin.activeLayout == mode) { pin.applyDeskMode(mode) }
                        }
                    }
                }
            }
            Divider().padding(.vertical, 12)
            ForEach(pin.screens, id: \.uuid) { screen in
                ScreenRow(screen: screen, pin: pin).disabled(pin.modeInProgress)
            }
            if pin.screens.isEmpty { Text("No active displays").foregroundStyle(.secondary) }
            Divider().padding(.vertical, 10)
            HStack {
                Button { pin.resetAllDisplays() } label: { Label("Reset displays", systemImage: "arrow.counterclockwise") }
                    .disabled(pin.modeInProgress)
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary).buttonStyle(.plain)
        }
        .padding(16).frame(width: 356).fixedSize(horizontal: false, vertical: true)
    }
}
