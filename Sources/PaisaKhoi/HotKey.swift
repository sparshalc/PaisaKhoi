import Carbon.HIToolbox

/// The system-wide ⌃⌥E shortcut.
///
/// Uses Carbon's hot key API because it is the only one that works without
/// asking for the Accessibility permission.
final class HotKey {
    static let label = "⌃⌥E"

    private let action: () -> Void
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    init(action: @escaping () -> Void) {
        self.action = action
    }

    /// Returns false if the shortcut is unavailable.
    func register() -> Bool {
        if reference != nil { return true }
        if handler == nil {
            var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(
                GetApplicationEventTarget(), hotKeyPressed, 1, &event,
                Unmanaged.passUnretained(self).toOpaque(), &handler
            )
        }
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_E), UInt32(controlKey | optionKey),
            EventHotKeyID(signature: 0x5041_4953, id: 1), // "PAIS"
            GetApplicationEventTarget(), 0, &reference
        )
        return status == noErr
    }

    func unregister() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
    }

    fileprivate func fire() {
        action()
    }
}

private nonisolated func hotKeyPressed(
    _: EventHandlerCallRef?, _: EventRef?, context: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let context else { return OSStatus(eventNotHandledErr) }
    let hotKey = Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
    MainActor.assumeIsolated { hotKey.fire() }
    return noErr
}
