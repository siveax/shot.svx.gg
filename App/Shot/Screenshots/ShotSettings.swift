import SwiftUI
import AppKit
import Carbon.HIToolbox
import Observation

// Einstellungen des Moduls Screenshots wie Settings.cs in Control (gleiche Vorgaben und Bedeutung). Gespeichert
// in UserDefaults (shot.*), das Upload-Token im Schluesselbund dieses Macs.

// Tastenkuerzel: virtueller Tastencode von macOS und die Zusatztasten wie bei RegisterEventHotKey (cmdKey,
// shiftKey, optionKey, controlKey). Der Name der Taste kommt beim Aufnehmen aus der Tastaturbelegung und
// wird mitgespeichert ("Zusatz:Code:Name").
struct Hotkey: Hashable {
    let key: UInt32
    let mods: UInt32
    let name: String

    static func == (a: Hotkey, b: Hotkey) -> Bool { a.key == b.key && a.mods == b.mods }
    func hash(into h: inout Hasher) {
        h.combine(key)
        h.combine(mods)
    }

    static let command = UInt32(cmdKey), shift = UInt32(shiftKey), option = UInt32(optionKey), control = UInt32(controlKey)

    init(_ key: Int, _ mods: UInt32, _ name: String) {
        self.key = UInt32(key)
        self.mods = mods
        self.name = name
    }

    init?(stored: String) {
        let p = stored.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false)
        guard p.count == 3, let m = UInt32(p[0]), let k = UInt32(p[1]) else { return nil }
        key = k
        mods = m
        name = String(p[2])
    }

    var stored: String { "\(mods):\(key):" + name }

    // Aus einem Tastendruck (Aufnehmen in den Einstellungen); nil fuer reine Zusatztasten
    init?(event e: NSEvent) {
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var m: UInt32 = 0
        if f.contains(.command) { m |= Hotkey.command }
        if f.contains(.shift) { m |= Hotkey.shift }
        if f.contains(.option) { m |= Hotkey.option }
        if f.contains(.control) { m |= Hotkey.control }
        let code = Int(e.keyCode)
        guard let n = Hotkey.keyName(code, e.charactersIgnoringModifiers) else { return nil }
        self.init(code, m, n)
    }

    // Einzelne Tasten fuer die Anzeige als Tastenkappen, in der Reihenfolge von macOS
    var parts: [String] {
        var p: [String] = []
        if mods & Hotkey.control != 0 { p.append("Control") }
        if mods & Hotkey.option != 0 { p.append("Wahl") }
        if mods & Hotkey.shift != 0 { p.append("Umschalt") }
        if mods & Hotkey.command != 0 { p.append("Befehl") }
        p.append(name)
        return p
    }

    var display: String { parts.joined(separator: "+") }

    // Ohne Zusatztaste nur F-Tasten: sonst waere die Taste in allen Programmen weg
    var usable: Bool { mods != 0 || Hotkey.isFunctionKey(Int(key)) }

    static func isFunctionKey(_ code: Int) -> Bool {
        [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12,
         kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20].contains(code)
    }

    static func keyName(_ code: Int, _ chars: String?) -> String? {
        switch code {
        case kVK_Command, kVK_RightCommand, kVK_Shift, kVK_RightShift, kVK_Option, kVK_RightOption, kVK_Control, kVK_RightControl, kVK_CapsLock, kVK_Function:
            return nil
        case kVK_Return: return "Eingabe"
        case kVK_Tab: return "Tab"
        case kVK_Space: return "Leertaste"
        case kVK_Delete: return "Rücktaste"
        case kVK_ForwardDelete: return "Entf"
        case kVK_Escape: return "Esc"
        case kVK_LeftArrow: return "Links"
        case kVK_RightArrow: return "Rechts"
        case kVK_UpArrow: return "Oben"
        case kVK_DownArrow: return "Unten"
        case kVK_Home: return "Pos1"
        case kVK_End: return "Ende"
        case kVK_PageUp: return "Bild auf"
        case kVK_PageDown: return "Bild ab"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_F13: return "F13"
        case kVK_F14: return "F14"
        case kVK_F15: return "F15"
        case kVK_F16: return "F16"
        case kVK_F17: return "F17"
        case kVK_F18: return "F18"
        case kVK_F19: return "F19"
        case kVK_F20: return "F20"
        default:
            let c = (chars ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            return c.isEmpty ? "Taste \(code)" : c
        }
    }
}

@Observable
@MainActor
final class ShotSettings {
    var serverUrl: String { didSet { UserDefaults.standard.set(serverUrl, forKey: "shot.serverUrl") } }
    var linkKind: String { didSet { UserDefaults.standard.set(linkKind, forKey: "shot.linkKind") } }                // page | raw
    var uploadMode: String { didSet { UserDefaults.standard.set(uploadMode, forKey: "shot.uploadMode") } }          // background | link | off
    var afterCapture: String { didSet { UserDefaults.standard.set(afterCapture, forKey: "shot.afterCapture") } }    // preview | editor | none
    var copyImage: Bool { didSet { UserDefaults.standard.set(copyImage, forKey: "shot.copyImage") } }
    var closeEditorAfter: Bool { didSet { UserDefaults.standard.set(closeEditorAfter, forKey: "shot.closeEditorAfter") } }
    var autoSave: Bool { didSet { UserDefaults.standard.set(autoSave, forKey: "shot.autoSave") } }
    var saveFolder: String { didSet { UserDefaults.standard.set(saveFolder, forKey: "shot.saveFolder") } }
    var detectWindows: Bool { didSet { UserDefaults.standard.set(detectWindows, forKey: "shot.detectWindows") } }
    var snapEdges: Bool { didSet { UserDefaults.standard.set(snapEdges, forKey: "shot.snapEdges") } }
    var magnifier: Bool { didSet { UserDefaults.standard.set(magnifier, forKey: "shot.magnifier") } }
    // Mauszeiger im Bild; in der Auswahl schaltet M ihn um (und merkt es hier)
    var cursorInShot: Bool { didSet { UserDefaults.standard.set(cursorInShot, forKey: "shot.cursorInShot") } }
    var sounds: Bool { didSet { UserDefaults.standard.set(sounds, forKey: "shot.sounds") } }
    var token: String { didSet { Keychain.set("shot.token", token.isEmpty ? nil : token) } }

    // Editor (wie EditorColor, EditorSize, ... in Control)
    var editorColor: Int { didSet { UserDefaults.standard.set(editorColor, forKey: "shot.editorColor") } }
    var editorSize: Int { didSet { UserDefaults.standard.set(editorSize, forKey: "shot.editorSize") } }
    var editorShadow: Bool { didSet { UserDefaults.standard.set(editorShadow, forKey: "shot.editorShadow") } }
    var textBackground: Bool { didSet { UserDefaults.standard.set(textBackground, forKey: "shot.textBackground") } }
    var shapeFill: Bool { didSet { UserDefaults.standard.set(shapeFill, forKey: "shot.shapeFill") } }
    var pixelBlur: Bool { didSet { UserDefaults.standard.set(pixelBlur, forKey: "shot.pixelBlur") } }
    var editorFrame: String { didSet { UserDefaults.standard.set(editorFrame, forKey: "shot.editorFrame") } }

    // Pro Aktion beliebig viele Kuerzel (in Control bis zu vier)
    private(set) var hotkeyMap: [String: [Hotkey]]

    static let defaultFolder = (NSSearchPathForDirectoriesInDomains(.picturesDirectory, .userDomainMask, true).first ?? NSHomeDirectory()) + "/Shot"

    // Reihenfolge = Reihenfolge in den Einstellungen
    static let hotkeyIds = ["region", "regionUpload", "regionEdit", "uploadLast", "editLast", "window", "screen", "uploadClipboard", "shortenClipboard"]

    // Vorgaben fuer den Mac: Druck gibt es nicht, darum wie bei Shottr Umschalt+Befehl+2 fuer den Bereich und
    // Umschalt+Befehl+1 fuer den Bildschirm; der Rest mit Wahl bzw. Control dazu, damit kein Programm etwas
    // verliert (Umschalt+Befehl+3, 4 und 5 bleiben bei macOS)
    static let defaultHotkeys: [String: [Hotkey]] = [
        "region": [Hotkey(kVK_ANSI_2, shift | command, "2")],
        "regionUpload": [Hotkey(kVK_ANSI_2, option | shift | command, "2")],
        "regionEdit": [Hotkey(kVK_ANSI_2, control | shift | command, "2")],
        "uploadLast": [Hotkey(kVK_ANSI_U, option | shift | command, "U")],
        "editLast": [],
        "window": [Hotkey(kVK_ANSI_1, option | shift | command, "1")],
        "screen": [Hotkey(kVK_ANSI_1, shift | command, "1")],
        "uploadClipboard": [Hotkey(kVK_ANSI_U, control | option | command, "U")],
        "shortenClipboard": [Hotkey(kVK_ANSI_K, control | option | command, "K")],
    ]

    private static let shift = Hotkey.shift, command = Hotkey.command, option = Hotkey.option, control = Hotkey.control

    static func hotkeyLabel(_ id: String) -> String {
        switch id {
        case "region": return "Bereich aufnehmen"
        case "regionUpload": return "Bereich aufnehmen und hochladen"
        case "regionEdit": return "Bereich aufnehmen und bearbeiten"
        case "uploadLast": return "Letzte Aufnahme hochladen"
        case "editLast": return "Letzte Aufnahme bearbeiten"
        case "window": return "Aktives Fenster aufnehmen"
        case "screen": return "Bildschirm aufnehmen"
        case "uploadClipboard": return "Zwischenablage hochladen"
        case "shortenClipboard": return "Link aus der Zwischenablage kürzen"
        default: return id
        }
    }

    init() {
        let d = UserDefaults.standard
        serverUrl = d.string(forKey: "shot.serverUrl") ?? ""
        linkKind = d.string(forKey: "shot.linkKind") ?? "page"
        let mode = d.string(forKey: "shot.uploadMode") ?? "background"
        uploadMode = mode == "link" || mode == "off" ? mode : "background"
        afterCapture = d.string(forKey: "shot.afterCapture") ?? "preview"
        copyImage = d.object(forKey: "shot.copyImage") as? Bool ?? true
        closeEditorAfter = d.object(forKey: "shot.closeEditorAfter") as? Bool ?? true
        autoSave = d.object(forKey: "shot.autoSave") as? Bool ?? true
        let folder = d.string(forKey: "shot.saveFolder") ?? ""
        saveFolder = folder.trimmed.isEmpty ? ShotSettings.defaultFolder : folder
        detectWindows = d.object(forKey: "shot.detectWindows") as? Bool ?? true
        snapEdges = d.object(forKey: "shot.snapEdges") as? Bool ?? false
        magnifier = d.object(forKey: "shot.magnifier") as? Bool ?? true
        cursorInShot = d.object(forKey: "shot.cursorInShot") as? Bool ?? false
        sounds = d.object(forKey: "shot.sounds") as? Bool ?? true
        token = Keychain.get("shot.token") ?? ""
        editorColor = d.object(forKey: "shot.editorColor") as? Int ?? 0
        editorSize = d.object(forKey: "shot.editorSize") as? Int ?? 1
        editorShadow = d.object(forKey: "shot.editorShadow") as? Bool ?? true
        textBackground = d.object(forKey: "shot.textBackground") as? Bool ?? false
        shapeFill = d.object(forKey: "shot.shapeFill") as? Bool ?? false
        pixelBlur = d.object(forKey: "shot.pixelBlur") as? Bool ?? false
        editorFrame = d.string(forKey: "shot.editorFrame") ?? ""
        var hk = ShotSettings.defaultHotkeys
        if let saved = d.dictionary(forKey: "shot.hotkeys") as? [String: [String]] {
            for id in ShotSettings.hotkeyIds {
                if let list = saved[id] { hk[id] = list.compactMap { Hotkey(stored: $0) } }
            }
        }
        hotkeyMap = hk
    }

    var hasServer: Bool { !serverUrl.trimmed.isEmpty && !token.trimmed.isEmpty }

    var server: ShotServer { ShotServer(url: serverUrl, token: token) }

    func hotkeys(_ id: String) -> [Hotkey] { hotkeyMap[id] ?? [] }

    // Erstes Kuerzel einer Aktion zum Anzeigen, sonst ""
    func hotkey(_ id: String) -> String { hotkeys(id).first?.display ?? "" }

    func setHotkeys(_ id: String, _ list: [Hotkey]) {
        hotkeyMap[id] = list
        var d: [String: [String]] = [:]
        for (k, v) in hotkeyMap { d[k] = v.map { $0.stored } }
        UserDefaults.standard.set(d, forKey: "shot.hotkeys")
    }

    var host: String {
        let s = serverUrl.trimmed
        return URL(string: s.contains("://") ? s : "https://" + s)?.host ?? (s.isEmpty ? "Kein Server" : s)
    }
}
