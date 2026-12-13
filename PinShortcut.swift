import Carbon

final class PinShortcut {
    private var handler: EventHandlerRef?
    private var key: EventHotKeyRef?
    private let action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
        let target = GetApplicationEventTarget()
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, context in
            var id = EventHotKeyID()
            guard let context, GetEventParameter(event, EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                id.signature == 0x4D50696E, id.id == 1 else { return OSStatus(eventNotHandledErr) }
            Unmanaged<PinShortcut>.fromOpaque(context).takeUnretainedValue().action()
            return noErr
        }
        guard InstallEventHandler(target, callback, 1, &event, Unmanaged.passUnretained(self).toOpaque(), &handler) == noErr else { return }
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(controlKey | optionKey | cmdKey),
                            EventHotKeyID(signature: 0x4D50696E, id: 1), target, 0, &key)
    }

    deinit {
        if let key { UnregisterEventHotKey(key) }
        if let handler { RemoveEventHandler(handler) }
    }
}
