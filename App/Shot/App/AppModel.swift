import SwiftUI
import AppKit
import Observation
import ServiceManagement

// Seiten des Hauptfensters, in der Reihenfolge der Seitenleiste
enum PageID: String {
    case capture, history, settings

    var title: String {
        switch self {
        case .capture: return "Aufnehmen"
        case .history: return "Verlauf"
        case .settings: return "Einstellungen"
        }
    }

    var icon: Ic {
        switch self {
        case .capture: return .camera
        case .history: return .history
        case .settings: return .settings
        }
    }
}

@Observable
@MainActor
final class AppModel {
    static let shared = AppModel()

    var page: PageID = .capture
    var visit = 0                    // jede Navigation zaehlt hoch: die Seite blendet neu ein
    // Hauptfenster oeffnen, auch wenn es zu ist (openWindow der Szene, gemerkt vom Zeichen in der Menueleiste)
    @ObservationIgnored var openMain: (() -> Void)?
    let hud = Hud()
    let shot = ShotService()

    private init() {
        if UserDefaults.standard.string(forKey: "lastPage") == PageID.history.rawValue { page = .history }
        shot.start()
    }

    // ---- Navigation ----

    // Zeigt die Seite im Hauptfenster; ist es zu (die App laeuft nur in der Menueleiste), geht es dafuer auf
    func show(_ p: PageID) {
        page = p
        visit += 1
        UserDefaults.standard.set(page.rawValue, forKey: "lastPage")
        let open = NSApp.windows.contains { $0.isVisible && $0.identifier?.rawValue.hasPrefix("main") == true }
        if !open { openMain?() }
        NSApp.activate(ignoringOtherApps: true)
        for w in NSApp.windows where w.identifier?.rawValue.hasPrefix("main") == true {
            w.makeKeyAndOrderFront(nil)
        }
    }

    // ---- Allgemeine Einstellungen ----

    static var openAtLaunch: Bool {
        get { UserDefaults.standard.object(forKey: "openAtLaunch") == nil ? true : UserDefaults.standard.bool(forKey: "openAtLaunch") }
        set { UserDefaults.standard.set(newValue, forKey: "openAtLaunch") }
    }

    var openAtLaunch: Bool {
        get { AppModel.openAtLaunch }
        set { AppModel.openAtLaunch = newValue }
    }

    // Mit macOS starten (Anmeldeobjekt ueber SMAppService)
    var startsAtLogin: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setStartsAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            hud.fail("Anmeldeobjekt nicht geändert: " + error.localizedDescription)
        }
    }

    nonisolated static var version: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return b.isEmpty ? v : v + " (" + b + ")"
    }
}
