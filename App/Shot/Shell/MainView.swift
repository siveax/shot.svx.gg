import SwiftUI
import AppKit

// Gemeinsamer Hover-Zustand der Seitenleiste: immer hoechstens ein Eintrag hervorgehoben. Ohne das verwaltet jeder
// Eintrag seinen @State selbst; bewegt man die Maus schnell, bekommen mehrere gleichzeitig true und die Animation
// ueberlappt, und weil macOS nicht zuverlaessig hover=false liefert, bleiben Flaechen stehen. Ohne Zustand in der
// Umgebung faellt NavStyle auf lokales @State zurueck.
//
// Der gewaehlte Eintrag bleibt dabei immer voll markiert (Flaeche, Strich, weisse Schrift), egal wo die Maus liegt.
// Die Luecke zwischen zwei Eintraegen zaehlt nicht als "Maus weg": leave loescht erst nach einem Augenblick, und nur,
// wenn bis dahin kein Eintrag die Maus bekommen hat.
@Observable
final class NavHoverState {
    private(set) var key: AnyHashable?
    @ObservationIgnored private var turn = 0

    // Die Maus liegt ueber diesem Eintrag
    func enter(_ k: AnyHashable) {
        turn += 1
        if key != k { key = k }
    }

    // Die Maus hat diesen Eintrag verlassen
    func leave(_ k: AnyHashable) {
        guard key == k else { return }
        turn += 1
        let mine = turn
        DispatchQueue.main.asyncAfter(deadline: .now() + Raster.navHoverGap) { [weak self] in
            guard let self, self.turn == mine, self.key == k else { return }
            self.key = nil
        }
    }

    // Die Maus hat die ganze Leiste verlassen: zweites Signal, weil macOS das Verlassen eines Eintrags nicht immer
    // meldet (sonst bliebe dessen Flaeche stehen)
    func leaveAll() {
        guard key != nil else { return }
        turn += 1
        key = nil
    }
}

private struct NavHoverKey: EnvironmentKey {
    static let defaultValue: NavHoverState? = nil
}

extension EnvironmentValues {
    var navHover: NavHoverState? {
        get { self[NavHoverKey.self] }
        set { self[NavHoverKey.self] = newValue }
    }
}

// Hauptfenster wie in Control: links die Seitenleiste (Marke, Navigation, unten der Zustand), rechts oben der Kopf
// mit dem Titel der Seite in Georgia, darunter die Seite. Beim Wechsel gleitet der Kopf kurz herein (6 Punkte,
// 0,26 s), die Teile der Seite kommen nacheinander (Page), die alte Seite ist sofort weg. Titelleiste unsichtbar,
// die Ampel sitzt ueber der Seitenleiste, die Marke darum etwas tiefer.
struct MainView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 0) {
            Sidebar()
                .frame(width: 276)
            Rectangle().fill(Theme.line).frame(width: 1)
            VStack(spacing: 0) {
                PageHeader()
                Rectangle().fill(Theme.line).frame(height: 1)
                PageHost()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Theme.bg)
        }
        .background(Theme.bg)
        .ignoresSafeArea()
        // Die Kurzinfo ist ein eigenes Fenster unten in der Mitte des Bildschirms (App/Hud.swift)
    }
}

// ---- Kopf ----

// Titel der Seite, rechts der Zustand des Upload-Servers; gleitet bei jedem Seitenwechsel herein
private struct PageHeader: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 12) {
            Text(app.page.title)
                .font(.serif(25))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
                .padding(.bottom, 2)
            Spacer(minLength: 12)
            ShotHeader()
        }
        .frame(minHeight: 70)
        .padding(.leading, 32)
        .padding(.trailing, 30)
        .fadeIn(0, dy: Raster.headerRise, duration: Raster.headerDuration)
        .id(app.visit)
    }
}

// ---- Seite ----

// Jede Seite staffelt ihre Teile selbst (Page)
private struct PageHost: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        Group {
            switch app.page {
            case .capture: ShotCapturePage()
            case .history: ShotHistoryPage()
            case .settings: SettingsPage()
            }
        }
        .id(app.visit)
    }
}

// ---- Seitenleiste ----

// Abstaende wie in Control: jeder Eintrag 1 unter dem vorigen, der Strich vor den Einstellungen 8 darueber und
// darunter; Eintraege 34 hoch, Symbol 10 vom Rand und 11 bis zum Text, Schrift 13,5, Ecken 6.
private struct Sidebar: View {
    @Environment(AppModel.self) private var app
    @State private var navHover = NavHoverState()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                BrandMark(size: 28)
                Text("Shot")
                    .font(.serif(22))
                    .foregroundStyle(Theme.fg)
                    .padding(.bottom, 2)
            }
            .padding(.leading, 24)
            .padding(.top, 46)
            .padding(.bottom, 26)
            .help("Shot " + AppModel.version)

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    NavItem(page: .capture, selected: app.page == .capture, dot: app.shot.level == .warn ? Level.warn : nil) { app.show(.capture) }
                        .padding(.top, 1)
                    NavItem(page: .history, selected: app.page == .history, dot: nil) { app.show(.history) }
                        .padding(.top, 1)
                    // Strich zwischen den Seiten und den Einstellungen, wie der ueber dem Zustand unten
                    Rectangle().fill(Theme.divider).frame(height: 1).padding(.vertical, 8)
                    NavItem(page: .settings, selected: app.page == .settings, dot: nil) { app.show(.settings) }
                        .padding(.bottom, 1)
                }
                .padding(.horizontal, 14)
            }
            .environment(\.navHover, navHover)
            .scrollIndicators(.never)
            .onHover { inside in
                if !inside { navHover.leaveAll() }
            }

            StatusBox()
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
        }
        .background(Theme.sidebar)
    }
}

private struct NavItem: View {
    let page: PageID
    let selected: Bool
    let dot: Level?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                Icon(page.icon, size: 16)
                    .frame(width: 16)
                    .padding(.trailing, 11)
                Text(page.title)
                    .font(.lex(13.5))
                    .lineLimit(1)
                Spacer(minLength: 6)
                if let d = dot { Dot(level: d, size: 7).padding(.trailing, 4) }
            }
            .padding(.leading, 10)
            .padding(.trailing, 10)
            .frame(height: 34)
        }
        .buttonStyle(NavStyle(selected: selected, key: AnyHashable(page)))
    }
}

// Eintrag der Navigation (Stil "Nav"): grau, beim Darueberfahren sofort heller mit einer weichen Flaeche (0,12 s hin,
// 0,25 s zurueck), gewaehlt weiss auf der Markierung; beim Druecken gibt er nach (0,97 in 0,08 s) und federt beim
// Loslassen kaum merklich zurueck (0,26 s, BackEase 0,2). Die Markierung liegt darunter und gibt nicht mit nach.
struct NavStyle: ButtonStyle {
    let selected: Bool
    var key: AnyHashable? = nil

    func makeBody(configuration: Configuration) -> some View {
        NavBody(configuration: configuration, selected: selected, key: key)
    }
}

private struct NavBody: View {
    let configuration: ButtonStyleConfiguration
    let selected: Bool
    var key: AnyHashable? = nil
    @Environment(\.navHover) private var shared
    @State private var local = false

    private var hover: Bool {
        if let s = shared, let k = key { return s.key == k }
        return local
    }

    // Geht die Maus zum naechsten Eintrag, ist die Flaeche hier gleich weg; verlaesst sie die Eintraege, blendet sie aus
    private var hoverOutDuration: Double {
        if let s = shared, s.key != nil { return Raster.navHoverSwift }
        return Raster.navHoverOut
    }

    var body: some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundStyle(selected ? Color.white : hover ? Theme.fg : Color(hex: 0xA8A8A8))
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Theme.subtleHover)
                    .animation(.linear(duration: hover ? Raster.navHoverIn : hoverOutDuration)) { $0.opacity(hover && !selected ? 1 : 0) }
            }
            .contentShape(Rectangle())
            .animation(pressed ? .linear(duration: Raster.navPressIn) : .back(Raster.navPressOut, amplitude: Raster.navPressAmplitude)) {
                $0.scaleEffect(pressed ? 0.97 : 1)
            }
            .background {
                NavMarker(selected: selected)
            }
            .onHover { h in
                if let s = shared, let k = key {
                    if h { s.enter(k) } else { s.leave(k) }
                } else {
                    local = h
                }
            }
            .pointerStyle(.link)
    }
}

// Markierung der Seitenleiste: sie gleitet nicht, sondern taucht beim neuen Eintrag auf (blendet in 0,17 s ein und
// waechst aus 0,985 auf volle Groesse, kaum Nachfedern); beim alten ist sie sofort weg. Beim ersten Erscheinen blendet
// sie nur ein (0,15 s, ohne Kurve). Links darin ein kurzer blauer Strich im Akzent.
private struct NavMarker: View {
    let selected: Bool
    @State private var op: Double = 0
    @State private var sc: CGFloat = 1

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Theme.navSelected)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Theme.accent)
                    .frame(width: 3, height: 16)
            }
            .scaleEffect(sc)
            .opacity(op)
            .onAppear {
                if selected { withAnimation(.linear(duration: Raster.navFirst)) { op = 1 } }
            }
            .onChange(of: selected) { _, s in
                var t = Transaction()
                t.disablesAnimations = true
                if s {
                    withTransaction(t) {
                        op = 0
                        sc = Raster.navPopFrom
                    }
                    // Erst nach diesem Bild: sonst fasst SwiftUI Sprung und Bewegung zu einer Aenderung ohne Bewegung zusammen
                    DispatchQueue.main.async {
                        withAnimation(.out(Raster.navFade)) { op = 1 }
                        withAnimation(.back(Raster.navPop, amplitude: Raster.navPopAmplitude)) { sc = 1 }
                    }
                } else {
                    withTransaction(t) {
                        op = 0
                        sc = 1
                    }
                }
            }
    }
}

// Unten in der Seitenleiste: der Zustand in einer Zeile (fehlende Erlaubnis, belegte Tastenkuerzel, sonst das Kuerzel
// fuer den Bereich); beim Darueberfahren sofort eine Flaeche, wenn ein Klick etwas oeffnet
private struct StatusBox: View {
    @Environment(AppModel.self) private var app
    @State private var hover = false

    var body: some View {
        let s = app.shot
        let issue = !s.allowed || s.blockedHotkeys > 0
        VStack(spacing: 0) {
            Rectangle().fill(Theme.divider).frame(height: 1).padding(.bottom, 10)
            HStack(spacing: 10) {
                Circle()
                    .fill(issue ? Theme.caution : Theme.success)
                    .frame(width: 7, height: 7)
                    .padding(.top, 1)
                Text(s.stateText)
                    .font(.lex(13))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .padding(.trailing, 12)
            .padding(.top, 9)
            .padding(.bottom, 10)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(hover && issue ? Theme.subtleHover : Color.clear))
            .contentShape(Rectangle())
            .onHover { hover = $0 }
            .pointerStyle(issue ? .link : .default)
            .onTapGesture { if issue { app.show(.settings) } }
            .help(s.stateText + "\nVersion " + AppModel.version)
        }
    }
}
