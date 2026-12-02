import SwiftUI
import AppKit
import Observation

// Sucht auf der Seite von Shot nach einer neueren Version der App. Die Suche laeuft nur, wenn die Einstellungen
// offen sind (hoechstens alle sechs Stunden) oder auf Knopfdruck. Geladen wird im Browser, nichts installiert sich
// von selbst.
@Observable
@MainActor
final class AppUpdate {
    static let shared = AppUpdate()
    static let site = "https://shot.svx.gg"

    enum State: Equatable {
        case idle, checking, current, failed
        case available(String)
    }

    private(set) var state: State = .idle
    @ObservationIgnored private var checkedAt: Date?

    private init() {}

    var text: String {
        switch state {
        case .idle: return "Noch nicht gesucht"
        case .checking: return "Suche ..."
        case .current: return "Shot ist aktuell"
        case .failed: return "Suche fehlgeschlagen"
        case .available(let v): return "Version \(v) ist verfügbar"
        }
    }

    var color: Color {
        switch state {
        case .available: return Theme.accentText
        case .failed: return Theme.danger
        default: return Theme.muted
        }
    }

    var isAvailable: Bool {
        if case .available = state { return true }
        return false
    }

    func check(force: Bool = false) {
        if state == .checking { return }
        if !force, let t = checkedAt, Date().timeIntervalSince(t) < 6 * 3600 { return }
        guard let url = URL(string: AppUpdate.site + "/api/app/latest") else { return }
        state = .checking
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        req.setValue("Shot/" + AppModel.version + " (macOS)", forHTTPHeaderField: "User-Agent")
        Task {
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                // 404: auf der Seite liegt noch keine fertige App, also gibt es auch nichts Neueres
                if code == 404 {
                    self.finish(.current)
                    return
                }
                guard code == 200,
                      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let version = obj["version"] as? String, !version.isEmpty else {
                    self.state = .failed
                    return
                }
                let newer = version.compare(AppModel.version, options: .numeric) == .orderedDescending
                self.finish(newer ? .available(version) : .current)
            } catch {
                self.state = .failed
            }
        }
    }

    private func finish(_ s: State) {
        state = s
        checkedAt = Date()
    }

    func openDownload() {
        if let u = URL(string: AppUpdate.site + "/#laden") { NSWorkspace.shared.open(u) }
    }
}
