import SwiftUI
import AppKit

// Schnellzugriff aus der Menueleiste: oben die Marke und das Zahnrad, darunter die Karte mit dem Zustand und den
// Aufnahmen zum Anklicken, unten die Version. Alles kommt beim Oeffnen nacheinander (ab 0, je 28 ms, 10 Punkte).
struct Flyout: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openWindow) private var openWindow
    // Jedes Oeffnen baut den Inhalt neu, damit die Teile wieder nacheinander kommen
    @State private var opens = 0

    var body: some View {
        ScrollView(.vertical) {
            Stagger(start: 0, step: 0.028, max: 6) {
                HStack(spacing: 10) {
                    BrandMark(size: 24)
                    Text("Shot").font(.serif(18)).foregroundStyle(Theme.fg)
                    Spacer()
                    IconButton(.settings, help: "Einstellungen", size: 14) { open(.settings) }
                }
                .padding(.bottom, 10)
                FlyoutCard { open(.capture) }
                Text("Version " + AppModel.version)
                    .font(.lex(12))
                    .foregroundStyle(Theme.dim)
                    .padding(.top, 6)
            }
            .id(opens)
            .padding(EdgeInsets(top: 14, leading: 16, bottom: 12, trailing: 16))
        }
        .frame(maxHeight: 760)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 380)
        .background(Theme.bg)
        .onAppear { opens += 1 }
    }

    private func open(_ p: PageID) {
        openWindow(id: "main")
        app.show(p)
    }
}

// Die Karte: Rand 16/12/12/14 im Rand von 1, 10 Abstand darunter; Kopf mit Symbol, Name, Punkt und Zustand, rechts
// zum Oeffnen (28 x 28), darunter der Schnellzugriff
private struct FlyoutCard: View {
    @Environment(AppModel.self) private var app
    let open: () -> Void

    var body: some View {
        let level = app.shot.level
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Icon(.camera, size: 16)
                    .foregroundStyle(Theme.accentText)
                    .padding(.trailing, 10)
                Text("Screenshots").font(.lex(14, .semibold)).foregroundStyle(Theme.fg)
                if level != .none {
                    Dot(level: level, size: 8).padding(.leading, 10)
                }
                Text(app.shot.stateText)
                    .font(.lex(12))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.leading, 8)
                Spacer(minLength: 4)
                IconButton(.chevronRight, help: "Shot öffnen", size: 11, side: 28, action: open)
            }
            .padding(.bottom, 10)
            ShotQuick()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 14, trailing: 12))
        .padding(1)
        .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
        .padding(.bottom, 10)
    }
}
