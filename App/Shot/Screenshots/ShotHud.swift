import SwiftUI
import AppKit

// Kurzinfo der Screenshots: die eine Kurzinfo der App (App/Hud.swift, wie Hud.cs in Control), keine eigene im
// Glas von macOS.
// Wie unter Windows (Modules/Shot/App.cs): Erfolg mit bis zu zwei Knoepfen (Bearbeiten, Link kopieren), ein
// Klick auf die Kurzinfo selbst fuehrt weiter; beim Hochladen mit Fortschritt, ein Klick bricht ab; Fehler
// mit Grund darunter. Ein Vorschaubild hat die Kurzinfo in Control nicht, darum auch hier nicht.

struct ShotHudAction {
    let title: String
    let symbol: String
    let run: () -> Void
}

@MainActor
final class ShotHud {
    private var hud: Hud { AppModel.shared.hud }

    func ok(_ title: String, thumb: NSImage? = nil, tap: (() -> Void)? = nil, actions: [ShotHudAction] = []) {
        hud.present(.ok, title, actions: actions.map { HudAction(title: $0.title, icon: ShotHud.icon($0), run: $0.run) }, tap: tap)
    }

    func info(_ title: String, _ message: String? = nil, tap: (() -> Void)? = nil) {
        hud.present(.info, title, detail: message, tap: tap)
    }

    func fail(_ title: String, _ message: String? = nil, tap: (() -> Void)? = nil) {
        hud.present(.fail, title, detail: message, tap: tap)
    }

    // Laeuft etwas (Hochladen): bleibt stehen, bis etwas anderes kommt; progress 0..1 oder nil (ohne Balken).
    // Wie Hud.Busy in Control: ein Klick auf die Kurzinfo bricht ab.
    func busy(_ title: String, progress: Double? = nil, cancel: (() -> Void)? = nil) {
        hud.busy(title, progress: progress, tap: cancel)
    }

    func hide() {
        hud.dismiss()
    }

    // Sofort weg (vor einer Aufnahme, damit sie nicht mit aufs Bild kommt)
    func hideNow() {
        hud.hideNow()
    }

    // Symbole wie in Control (Lucide statt SF Symbols)
    private static func icon(_ a: ShotHudAction) -> Ic {
        switch a.symbol {
        case "pencil": return .edit
        case "link": return .link
        case "square.and.arrow.up": return .upload
        default: return HudAction.symbol(for: a.title)
        }
    }
}
