import SwiftUI
import AppKit

// Shot fuer macOS: Screenshots aufnehmen, bearbeiten, kopieren und sichern, mit einem eigenen Upload-Server auch
// hochladen. Das Screenshot-Modul aus Control als eigene App: ein Hauptfenster (Seitenleiste, Seiten) und ein Symbol
// in der Menueleiste mit dem Schnellzugriff.
@main
struct ShotApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var app: AppModel

    init() {
        Fonts.register()
        _app = State(initialValue: AppModel.shared)
    }

    var body: some Scene {
        Window("Shot", id: "main") {
            MainView()
                .environment(app)
                .preferredColorScheme(.dark)
                .frame(minWidth: 920, minHeight: 600)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 780)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appSettings) {
                Button("Einstellungen ...") { app.show(.settings) }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }

        MenuBarExtra {
            Flyout()
                .environment(app)
                .preferredColorScheme(.dark)
        } label: {
            MenuBarLabel()
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        // "Beim Start öffnen" aus: nur das Symbol in der Menueleiste
        if !AppModel.openAtLaunch {
            DispatchQueue.main.async {
                for w in NSApp.windows where w.identifier?.rawValue.hasPrefix("main") == true { w.close() }
            }
        }
    }

    // Fenster zu heisst nicht beenden: Shot laeuft in der Menueleiste weiter, die Tastenkuerzel bleiben
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

// Das Zeichen in der Menueleiste; merkt sich nebenbei, wie das Hauptfenster aufgeht (lebt, solange die App laeuft)
private struct MenuBarLabel: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Image(nsImage: MenuBarMark.image)
            .onAppear {
                let open = openWindow
                AppModel.shared.openMain = { open(id: "main") }
            }
    }
}

// Die vier Ecken eines Ausschnitts mit dem Punkt in der Mitte als Vorlage fuer die Menueleiste (passt sich hell und
// dunkel an)
enum MenuBarMark {
    static let image: NSImage = {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { r in
            let k = r.width / 18
            let a = 3.4 * k
            let b = 14.6 * k
            let l = 3.6 * k
            let p = NSBezierPath()
            p.move(to: NSPoint(x: a, y: a + l))
            p.line(to: NSPoint(x: a, y: a))
            p.line(to: NSPoint(x: a + l, y: a))
            p.move(to: NSPoint(x: b - l, y: a))
            p.line(to: NSPoint(x: b, y: a))
            p.line(to: NSPoint(x: b, y: a + l))
            p.move(to: NSPoint(x: b, y: b - l))
            p.line(to: NSPoint(x: b, y: b))
            p.line(to: NSPoint(x: b - l, y: b))
            p.move(to: NSPoint(x: a + l, y: b))
            p.line(to: NSPoint(x: a, y: b))
            p.line(to: NSPoint(x: a, y: b - l))
            p.lineWidth = 1.7 * k
            p.lineCapStyle = .round
            p.lineJoinStyle = .round
            NSColor.black.setStroke()
            p.stroke()
            let d = 1.7 * k
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 9 * k - d, y: 9 * k - d, width: 2 * d, height: 2 * d)).fill()
            return true
        }
        img.isTemplate = true
        return img
    }()
}
