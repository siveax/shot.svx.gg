import SwiftUI
import AppKit

// Einstellungen: eine Seite, deren Abschnitte nacheinander stehen. Allgemein (Start), dann die Abschnitte der
// Screenshots (Aufnahme, Toene, Tastenkuerzel, Upload-Server, Verlauf aus ShotSettingsRows), unten Info mit der
// Suche nach einer neuen Version (AppUpdate).
struct SettingsPage: View {
    @Environment(AppModel.self) private var app
    @State private var tick = 0

    var body: some View {
        Page {
            H2("Allgemein", top: 0)
            RowGroup {
                Row("Beim Start öffnen", info: "Das Fenster gleich beim Start zeigen; aus: nur das Symbol in der Menüleiste") {
                    Switch(app.openAtLaunch) { v in
                        app.openAtLaunch = v
                        tick += 1
                    }
                }
                Row("Mit macOS starten", info: "Shot startet bei der Anmeldung am Mac (Systemeinstellungen, Allgemein, Anmeldeobjekte)") {
                    Switch(app.startsAtLogin) { v in
                        app.setStartsAtLogin(v)
                        tick += 1
                    }
                }
            }
            .id(tick)

            ShotSettingsRows()

            H2("Info")
            RowGroup {
                Row("Version", text: AppModel.version)
                Row("Aktualisierung", status: AppUpdate.shared.text, statusColor: AppUpdate.shared.color) {
                    if AppUpdate.shared.isAvailable {
                        Button { AppUpdate.shared.openDownload() } label: { BtnLabel("Laden", .open) }
                            .buttonStyle(.ctl)
                    } else {
                        Button("Jetzt suchen") { AppUpdate.shared.check(force: true) }
                            .buttonStyle(.ctl)
                    }
                }
                Row("Quelltext", status: "github.com/siveax/shot.svx.gg") {
                    Button {
                        if let u = URL(string: "https://github.com/siveax/shot.svx.gg") { NSWorkspace.shared.open(u) }
                    } label: { BtnLabel("Öffnen", .open) }
                        .buttonStyle(.ctl)
                }
            }
        }
        .task { AppUpdate.shared.check() }
    }
}
