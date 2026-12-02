import SwiftUI

// Modals ueber einer Seite wie ShowModal in Control: die abgedunkelte Ebene (#080808 mit A0) ist sofort da und
// sofort weg, nur die Karte blendet ein und gleitet 12 nach oben (Raster.modalRise, Raster.modalDuration). Ein Klick
// daneben oder Esc schliesst. Aufrufer setzen keine eigene Bewegung (kein .transition, kein .animation) an die Ebene;
// folgt ein Modal auf das andere, gibt .id(...) dem neuen sein eigenes Einblenden.
struct ModalLayer<Content: View>: View {
    let close: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            Color(hex: 0x080808, alpha: Double(0xA0) / 255)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
            content
                .fadeIn(0, dy: Raster.modalRise, duration: Raster.modalDuration)
        }
        .onExitCommand(perform: close)
    }
}

// Karte eines Modals (ModalCard in Control): Titel in Georgia mit Schliessen, Inhalt, unten hinter einer Linie
// die Knoepfe; Karte #1E1E1E mit Rand, Radius 12, Innenabstand 24/18/24/20 im Rand, weicher Schatten
struct ModalCard<Content: View, Footer: View>: View {
    let title: String
    var width: CGFloat = 560
    let close: () -> Void
    @ViewBuilder var content: Content
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.serif(22)).foregroundStyle(Theme.fg)
                Spacer()
                IconButton(.close, help: "Schließen (Esc)", size: 14, action: close)
            }
            .padding(.bottom, 14)
            // Der Inhalt rollt, wenn das Fenster zu niedrig ist; Titel und Knoepfe bleiben stehen (wie ModalCard in
            // Control seit 1.78.1: sonst war unten nichts mehr zu erreichen)
            ViewThatFits(in: .vertical) {
                content
                ScrollView(.vertical) { content }
            }
            HStack(spacing: 8) {
                Spacer()
                footer
            }
            .padding(.top, 16)
            .overlay(alignment: .top) { Rectangle().fill(Theme.cardStroke).frame(height: 1) }
            .padding(.top, 18)
        }
        // Der Inhalt ist genau so breit wie die Karte ohne ihre Raender (seit dem 30.11.2026). Ist darin etwas breiter als
        // das (eine Reihe von Feldern), ragt nur das nach rechts hinaus. Vorher wurde die ganze Spalte breiter und stand
        // dann mittig in der Karte: links zu wenig Rand, rechts zu viel.
        .frame(width: Swift.max(0, width - 50), alignment: .leading)
        .padding(EdgeInsets(top: 19, leading: 25, bottom: 21, trailing: 25))
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
        .shadow(color: .black.opacity(0.55), radius: 20, y: 10)
        // Abstand zum Fensterrand, wenn die Karte rollt (wie MaxHeight in ShowModal)
        .padding(.vertical, 30)
    }
}
