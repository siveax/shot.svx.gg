import AppKit
import Carbon.HIToolbox

// Tastenkuerzel fuer das ganze System wie Controller/RegisterHotKey in Control: RegisterEventHotKey braucht
// keine Bedienungshilfen-Erlaubnis und meldet, wenn ein anderes Programm die Kombination schon belegt hat.
@MainActor
final class ShotHotkeys {
    static let shared = ShotHotkeys()

    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var actions: [UInt32: String] = [:]
    private var handler: EventHandlerRef?
    private var next: UInt32 = 1
    var fire: ((String) -> Void)?

    private static let signature: OSType = 0x4354_4C53   // "CTLS"

    private func installHandler() {
        guard handler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        var ref: EventHandlerRef?
        let status = InstallEventHandler(GetApplicationEventTarget(), shotHotkeyHandler, 1, &spec, nil, &ref)
        if status == noErr { handler = ref }
    }

    // true: angemeldet; false: belegt (ein anderes Programm oder macOS hat die Kombination)
    func register(_ hk: Hotkey, action: String) -> Bool {
        installHandler()
        let id = next
        next += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(hk.key, hk.mods, EventHotKeyID(signature: ShotHotkeys.signature, id: id), GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let r = ref else { return false }
        refs[id] = r
        actions[id] = action
        return true
    }

    func unregisterAll() {
        for (_, r) in refs { UnregisterEventHotKey(r) }
        refs.removeAll()
        actions.removeAll()
    }

    fileprivate func pressed(_ id: UInt32) {
        if let a = actions[id] { fire?(a) }
    }
}

// Rueckruf von Carbon (Hauptthread): Kennung lesen und an die Aktion weitergeben
private func shotHotkeyHandler(_ call: EventHandlerCallRef?, _ event: EventRef?, _ data: UnsafeMutableRawPointer?) -> OSStatus {
    guard let event = event else { return OSStatus(eventNotHandledErr) }
    var hk = EventHotKeyID()
    let err = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                MemoryLayout<EventHotKeyID>.size, nil, &hk)
    guard err == noErr, hk.signature == 0x4354_4C53 else { return OSStatus(eventNotHandledErr) }
    let id = hk.id
    DispatchQueue.main.async {
        MainActor.assumeIsolated { ShotHotkeys.shared.pressed(id) }
    }
    return noErr
}
