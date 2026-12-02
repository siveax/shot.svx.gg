import SwiftUI

// Bausteine fuer die Seiten, nachgebaut nach Ux.cs und Theme.xaml von Control: dunkle Karten mit feinem
// Rahmen, Einstellungszeilen in einer gemeinsamen Karte mit Trennlinien (Beschriftung 300 breit, (i) fuer
// die Erklaerung), Segmente mit gleitender Markierung, Schalter, Hinweisleisten und Plaketten. Masse und
// Zeiten wie dort. Ein Rand von 1 liegt wie bei Border in WPF ausserhalb des Innenabstands.

// MARK: - Raster

// Ein Raster fuer alle Seiten (einheitlich, damit man sieht, dass ein System dahinter ist),
// dieselben Werte wie Ux.cs, Motion.cs und Theme.xaml unter Windows. Seiten bauen sich nur aus Page bzw. TabPage, nie
// mit eigenen Raendern und Zeiten; Abstaende, Ueberschriften, leere Zustaende, Hinweise und Bewegung kommen von hier.
enum Raster {
    // Seitenrand (Ux.Page 30/24/30/40): links und rechts 30, oben 24, unter dem Ende eines Rollbereichs 40
    static let side: CGFloat = 30
    static let top: CGFloat = 24
    static let bottom: CGFloat = 40
    // Unter Inhalt in voller Hoehe (Konsole, Editor), der nicht rollt
    static let fillBottom: CGFloat = 20
    static let page = EdgeInsets(top: Raster.top, leading: Raster.side, bottom: Raster.bottom, trailing: Raster.side)
    // Bereich rechts auf der Seite Einstellungen (die Leiste links gibt den Abstand)
    static let pane = EdgeInsets(top: 0, leading: 0, bottom: Raster.bottom, trailing: 8)

    // Reiter (Segmented) direkt unter den Hinweisen: 2 darueber, 16 bis zum Inhalt. Rollt der Inhalt, liegen davon 6
    // im Rollbereich (TileRoom in ShotView.cs): Kacheln heben sich beim Darueberfahren an und wuerden sonst oben
    // abgeschnitten.
    static let tabsTop: CGFloat = 2
    static let tabsBottom: CGFloat = 16
    static let tileRoom: CGFloat = 6

    // Ueberschrift eines Abschnitts (H2): 26 darueber, die erste auf einem Reiter oder Bereich 0
    static let section: CGFloat = 26
    // Unter einer Karte bzw. Gruppe von Zeilen 12, unter einer Karte in einer Liste 8
    static let gap: CGFloat = 12
    static let listGap: CGFloat = 8

    // Knoepfe rechts im Kopf: nur Symbol, 14 gross, 36 breit ohne Abstand (Ui.IconButton); Reihenfolge Neu laden, Mehr
    static let headerIcon: CGFloat = 14

    // ---- Bewegung (Motion.cs) ----
    // Die Teile einer Seite ab 30 ms je 32 ms spaeter (die ersten neun), jedes 10 nach oben in 0,32 s, die Deckkraft
    // dabei in hoechstens 0,24 s. Was bis 0,4 s nach dem Aufbau erscheint, gehoert noch zum Aufbau; was spaeter
    // kommt, steht sofort da. Der Inhalt eines Reiters kommt nach den Hinweisen und den Reitern, beim Wechsel in
    // 0,22 s mit 6 (TabIn). Der Kopf der Seite gleitet 6 in 0,26 s.
    static let staggerStart = 0.03
    static let staggerStep = 0.032
    static let staggerMax = 9
    static let rise: CGFloat = 10
    static let enterDuration = 0.32
    static let fadeCap = 0.24
    static let openWindow = 0.4
    static let switchDy: CGFloat = 6
    static let switchDuration = 0.22
    static let headerRise: CGFloat = 6
    static let headerDuration = 0.26
    // Seite mit eigenem Fenster ohne eigenes Einblenden ("native" in MainWindow): nur einblenden, 0,14 s
    static let nativeDuration = 0.14
    // Eingebettete Ansicht (NativeCover): nach der Bewegung noch 80 ms, dann die Decke in 0,22 s weg
    static let coverHold = 0.08
    static let coverFade = 0.22
    // Karte eines Modals (ShowModal): 12 nach oben in 0,24 s
    static let modalRise: CGFloat = 12
    static let modalDuration = 0.24
    // Markierung der Segmente: gleitet in 0,28 s, erscheint zuerst in 0,16 s (SlideTo)
    static let markerSlide = 0.28
    static let markerShow = 0.16
    // Markierung der Seitenleiste: blendet in 0,17 s ein und waechst aus 0,985 in 0,24 s (BackEase 0,1); beim ersten
    // Mal 0,15 s ohne Kurve. In der zweiten Leiste der Einstellungen blendet sie nur: 0,15 s ein, 0,12 s aus.
    static let navFade = 0.17
    static let navPop = 0.24
    static let navPopFrom: CGFloat = 0.985
    static let navPopAmplitude = 0.1
    static let navFirst = 0.15
    static let navCrossIn = 0.15
    static let navCrossOut = 0.12
    // Eintrag der Navigation (Stil "Nav"): Flaeche beim Darueberfahren 0,12 s hin, 0,25 s zurueck; Druecken 0,97 in
    // 0,08 s, zurueck in 0,26 s mit kaum Nachfedern (BackEase 0,2)
    static let navHoverIn = 0.12
    static let navHoverOut = 0.25
    // Hervorgehoben ist in einer Leiste immer nur ein Eintrag (NavHover unter Windows):
    // geht die Maus zum naechsten Eintrag, ist die Flaeche des vorigen in 0,04 s weg statt in 0,25 s; die Luecke von
    // 1 Punkt zwischen zwei Eintraegen zaehlt 0,05 s lang nicht als "Maus weg"
    static let navHoverSwift = 0.04
    static let navHoverGap = 0.05
    static let navPressIn = 0.08
    static let navPressOut = 0.26
    static let navPressAmplitude = 0.2
    // Aufgaben (Tasks/Fx.cs): einblenden 0,2 s, gleiten 0,26 s; Haken gesetzt (Fx.Pop) aus 0,6 in 0,32 s, BackEase 0,5
    static let fxFade = 0.2
    static let fxSlide = 0.26
    static let popDuration = 0.32
    static let popAmplitude = 0.5

    // ---- Zustaende (Theme.xaml) ----
    // Darueberfahren: hellt in 0,12 s auf, in 0,22 s zurueck (ohne Kurve); Druecken: nachgeben in 0,07 s (ohne Kurve),
    // zurueck in 0,2 s weich auslaufend
    static let hoverIn = 0.12
    static let hoverOut = 0.22
    static let pressIn = 0.07
    static let pressOut = 0.2

    // ---- Eingabefelder (TextBox, PasswordBox und ComboBox in Theme.xaml) ----
    // 32 hoch (MinHeight, so hoch wie ein Knopf "Btn"), Schrift 13, Radius 6. Der Text steht 7 links, 6 oben, 8 rechts
    // und 6 unten vom aeusseren Rand: in der Vorlage ist das der Rand des Inhalts im Grid, nicht das Padding eines
    // Border, darum hier ohne den Rand von 1. Zahlenfelder 54 breit (Number in Control), die Einheit 6 daneben.
    static let field: CGFloat = 32
    static let fieldPad = EdgeInsets(top: 6, leading: 7, bottom: 6, trailing: 8)
    static let fieldRadius: CGFloat = 6
    static let numberWidth: CGFloat = 54
    static let unitGap: CGFloat = 6
    // Beim Schreiben: blauer Rand in 0,28 s, Schein von 3 aussen in 0,35 s (weich), zurueck beide in 0,25 s ohne Kurve
    static let focusIn = 0.28
    static let glowIn = 0.35
    static let focusOut = 0.25
    static let glow: CGFloat = 3
    // Auswahl: der Text 12 links, 5 oben, 34 rechts, 6 unten (ContentPresenter), der Pfeil 12 vom rechten Rand, dreht
    // in 0,2 s. Die Liste 4 unter dem Feld und 8 eingerueckt (Popup Bottom mit VerticalOffset 4, Rand 8,0,8,12 um die
    // Liste), mindestens so breit wie das Feld, hoechstens 320 hoch; blendet in 0,14 s ein (ohne Kurve) und gleitet
    // dabei 6 von oben in 0,22 s (weich), zu geht sie sofort
    static let choicePad = EdgeInsets(top: 5, leading: 12, bottom: 6, trailing: 34)
    static let chevronInset: CGFloat = 12
    static let chevronTurn = 0.2
    static let choiceGap: CGFloat = 4
    static let choiceInset: CGFloat = 8
    static let choiceMaxHeight: CGFloat = 320
    static let choiceFade = 0.14
    static let choiceSlide = 0.22
    static let choiceDy: CGFloat = 6

    // Einblenden des Teils n einer Seite
    static func slot(_ n: Int) -> Double {
        staggerStart + Double(min(n, staggerMax)) * staggerStep
    }

    // Der Inhalt unter Hinweis und Reitern (zwei Teile davor); TabPage rechnet mit den wirklich gezeigten Teilen
    static let panelDelay = Raster.slot(2)

    // Darueberfahren und Druecken wie die Storyboards in Theme.xaml
    static func hover(_ on: Bool) -> Animation {
        .linear(duration: on ? hoverIn : hoverOut)
    }

    static func press(_ down: Bool) -> Animation {
        down ? .linear(duration: pressIn) : .out(pressOut)
    }
}

// Seite mit Rand und senkrechtem Rollbereich (Ux.Page: 30/24/30/40), ihre Teile gestaffelt (jedes Kind auf oberster
// Ebene ist ein Teil, eine RowGroup je Zeile)
struct Page<Content: View>: View {
    var padding = Raster.page
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView(.vertical) {
            Stagger { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(padding)
        }
        .scrollIndicators(.automatic)
    }
}

// Seite mit Reitern, ueberall gleich gebaut: oben die Hinweise, darunter
// die Reiter; darunter der Inhalt des Reiters, der rollt oder (fill: Konsole, Editor) die ganze Hoehe fuellt. Ohne
// Eintraege in labels gibt es keine Reiter.
// Beim Oeffnen kommen die Hinweise (jedes Kind von top), die Reiter und der Inhalt nacheinander wie auf Page (Motion.Enter
// der Seiten unter Windows); der Inhalt ist der Teil nach den wirklich gezeigten, mit staggerContent sind seine Kinder
// eigene Teile. Beim Wechsel blendet nur der Inhalt als Ganzes ein
// (Motion.TabIn). Der Inhalt erfaehrt ueber revealAt, wann er steht (revealNative).
// scrollsAll: Hinweise und Reiter rollen mit, der Rollstand bleibt beim Wechsel (WG-Panel, unter Windows eine Ux.Page);
// sonst stehen sie fest.
// Rollstand je Reiter (keepsScroll, Vorgabe): wie unter Windows, wo manche Seiten jeden Reiter als eigenen
// Rollbereich halten und beim Wechsel nur ausblenden (ShowTab), steht ein Reiter
// nach dem Zurueckwechseln wieder dort, wo man war, solange die Seite offen ist. Screenshots baut den Reiter dort neu
// (ShowPage in ShotView.cs) und beginnt oben: keepsScroll false.
// Dienstplan (DpPage.cs): badges sind Zaehler an Reitern, aside steht rechts neben den Reitern (Stand des Abgleichs),
// bar ist die Leiste eines Reiters unter den Reitern, die nicht mitrollt (Blaettern; beim Oeffnen der erste Teil des
// Inhalts, beim Wechsel kommt sie mit ihm), und jede Aenderung von scrollTop rollt den Inhalt nach oben (ScrollToTop).
struct TabPage<Top: View, Content: View>: View {
    let labels: [String]
    @Binding var tab: Int
    let fill: Bool
    let staggerContent: Bool
    let scrollsAll: Bool
    let keepsScroll: Bool
    let badges: [Int: String]
    let aside: AnyView?
    let bar: AnyView?
    let scrollTop: Int
    let top: Top
    let content: Content
    // Aufbau der Seite: ein Reiter, der gleich danach steht (Ziel aus app.sub), kommt noch wie beim Oeffnen
    @State private var openedAt = Date()
    @State private var memory = TabScrollMemory()

    init(_ labels: [String], tab: Binding<Int>, fill: Bool = false, staggerContent: Bool = false, scrollsAll: Bool = false,
         keepsScroll: Bool = true, badges: [Int: String] = [:], aside: AnyView? = nil, bar: AnyView? = nil, scrollTop: Int = 0,
         @ViewBuilder top: () -> Top, @ViewBuilder content: () -> Content) {
        self.labels = labels
        self._tab = tab
        self.fill = fill
        self.staggerContent = staggerContent
        self.scrollsAll = scrollsAll
        self.keepsScroll = keepsScroll
        self.badges = badges
        self.aside = aside
        self.bar = bar
        self.scrollTop = scrollTop
        self.top = top()
        self.content = content()
    }

    var body: some View {
        let opening = Date().timeIntervalSince(openedAt) < Raster.openWindow
        let slot = StaggerSlot(live: opening, origin: openedAt)
        Group(subviews: head) { subs in
            let n = StaggerParts.count(subs)
            if scrollsAll && !fill {
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 0) {
                        StaggerParts(subs: subs, slot: slot)
                        panel(.inline, opening: opening, slot: slot.from(n))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Raster.page)
                }
                .scrollIndicators(.automatic)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        StaggerParts(subs: subs, slot: slot)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, Raster.top)
                    .padding(.horizontal, Raster.side)
                    panel(fill ? .fill : .scroll(room), opening: opening, slot: slot.from(n))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    // Luft oben im Rollbereich des Inhalts (nur unter Reitern)
    private var room: CGFloat {
        labels.isEmpty || fill || scrollsAll ? 0 : Raster.tileRoom
    }

    @ViewBuilder
    private var head: some View {
        top
        if !labels.isEmpty {
            tabsRow
                .padding(.top, Raster.tabsTop)
                .padding(.bottom, Raster.tabsBottom - room)
        }
    }

    // Die Reiter; mit aside steht rechts daneben noch etwas, senkrecht mittig, mindestens 16 Abstand
    @ViewBuilder
    private var tabsRow: some View {
        if let a = aside {
            HStack(alignment: .center, spacing: 16) {
                Segmented(labels: labels, selection: $tab, badges: badges)
                Spacer(minLength: 0)
                a
            }
        } else {
            Segmented(labels: labels, selection: $tab, badges: badges)
        }
    }

    // .id nach dem Einblenden: so entsteht beim Wechsel auch das Einblenden neu und spielt noch einmal. Der neue
    // Rollbereich beginnt am gemerkten Stand seines Reiters (keepsScroll) und meldet jeden neuen Stand zurueck.
    private func panel(_ layout: TabLayout, opening: Bool, slot: StaggerSlot) -> some View {
        let key = tab
        let mem = memory
        let keep = keepsScroll
        let start: CGFloat = keep ? (mem.offsets[key] ?? 0) : 0
        return TabPanel(layout: layout, opening: opening, staggered: staggerContent, slot: slot, restore: start,
                        bar: bar, scrollTop: scrollTop,
                        scrolled: { y in if keep { mem.offsets[key] = y } }) { content }
            .id(tab)
    }
}

extension TabPage where Top == EmptyView {
    init(_ labels: [String], tab: Binding<Int>, fill: Bool = false, staggerContent: Bool = false, scrollsAll: Bool = false,
         keepsScroll: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(labels, tab: tab, fill: fill, staggerContent: staggerContent, scrollsAll: scrollsAll, keepsScroll: keepsScroll,
                  top: { EmptyView() }, content: content)
    }
}

// Gemerkter Rollstand je Reiter (Abstand vom oberen Ende). Ein Objekt statt eines @State-Werts: Rollen soll die Seite
// nicht jedes Mal neu rechnen lassen.
final class TabScrollMemory {
    var offsets: [Int: CGFloat] = [:]
}

private enum TabLayout {
    case scroll(CGFloat)        // rollt, oben so viel Luft
    case fill                   // ganze Hoehe, 20 Rand unten
    case inline                 // in der rollenden Seite (scrollsAll)
}

// Der Inhalt eines Reiters: beim Oeffnen ein Teil der Seite (oder seine Kinder einzeln), beim Wechsel wie Motion.TabIn.
// Ob er zum Oeffnen gehoert, steht beim Entstehen fest, ebenso der Rollstand, mit dem er beginnt (restore): er steht
// schon im ersten Bild dort, das Einblenden laeuft von da aus.
private struct TabPanel<Content: View>: View {
    let layout: TabLayout
    let slot: StaggerSlot
    let bar: AnyView?
    let scrollTop: Int
    let scrolled: (CGFloat) -> Void
    let content: Content
    @State private var opening: Bool
    @State private var staggered: Bool
    @State private var born = Date()
    @State private var position: ScrollPosition

    init(layout: TabLayout, opening: Bool, staggered: Bool, slot: StaggerSlot, restore: CGFloat = 0, bar: AnyView? = nil,
         scrollTop: Int = 0, scrolled: @escaping (CGFloat) -> Void = { _ in }, @ViewBuilder content: () -> Content) {
        self.layout = layout
        self.slot = slot
        self.bar = bar
        self.scrollTop = scrollTop
        self.scrolled = scrolled
        self.content = content()
        _opening = State(initialValue: opening)
        _staggered = State(initialValue: staggered)
        var p = ScrollPosition(edge: .top)
        if restore > 0 { p.scrollTo(point: CGPoint(x: 0, y: restore)) }
        _position = State(initialValue: p)
    }

    // Die feste Leiste ist beim gestaffelten Oeffnen der erste Teil, der Inhalt kommt danach
    private var lead: Int {
        bar == nil ? 0 : 1
    }

    var body: some View {
        if opening && staggered {
            Group(subviews: content) { subs in
                framed(barFade: true) {
                    StaggerParts(subs: subs, slot: slot.from(lead), inner: EnterSpec(on: false))
                }
                .environment(\.revealAt, slot.settles(Swift.max(0, StaggerParts.count(subs) - 1 + lead)))
            }
        } else if opening {
            framed(barFade: false) { content }
                .environment(\.enterSpec, EnterSpec(on: false))
                .environment(\.revealAt, slot.settles(0))
                .modifier(FadeIn(delay: slot.delay(0), dy: slot.dy, duration: slot.duration, animate: slot.running))
        } else {
            framed(barFade: false) { content }
                .environment(\.enterSpec, EnterSpec(on: false))
                .environment(\.revealAt, born.addingTimeInterval(Raster.switchDuration))
                .tabIn()
        }
    }

    @ViewBuilder
    private func framed<V: View>(barFade: Bool, @ViewBuilder _ inner: () -> V) -> some View {
        switch layout {
        case .scroll(let room):
            if bar == nil {
                scroller(room, inner())
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    pinned(room, side: Raster.side, fade: barFade)
                    scroller(room, inner())
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        case .fill:
            VStack(alignment: .leading, spacing: 0) {
                pinned(0, side: 0, fade: barFade)
                inner()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, Raster.side)
            .padding(.bottom, Raster.fillBottom)
        case .inline:
            VStack(alignment: .leading, spacing: 0) {
                pinned(0, side: 0, fade: barFade)
                inner()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func scroller<V: View>(_ room: CGFloat, _ inner: V) -> some View {
        let report = scrolled
        return ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 0) { inner }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Raster.side)
                .padding(.top, room)
                .padding(.bottom, Raster.bottom)
        }
        .scrollIndicators(.automatic)
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { g in
            g.contentOffset.y + g.contentInsets.top
        } action: { _, y in
            MainActor.assumeIsolated { report(Swift.max(0, y)) }
        }
        .onChange(of: scrollTop) { _, _ in
            position.scrollTo(edge: .top)
        }
    }

    // Leiste unter den Reitern, die nicht mitrollt: 16 unter den Reitern (davon room im Rollbereich wie sonst) und 16
    // ueber dem Inhalt
    @ViewBuilder
    private func pinned(_ room: CGFloat, side: CGFloat, fade: Bool) -> some View {
        if let b = bar {
            if fade {
                b.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, side)
                    .padding(.top, room)
                    .padding(.bottom, Raster.tabsBottom - room)
                    .modifier(FadeIn(delay: slot.delay(0), dy: slot.dy, duration: slot.duration, animate: slot.running))
            } else {
                b.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, side)
                    .padding(.top, room)
                    .padding(.bottom, Raster.tabsBottom - room)
            }
        }
    }
}

// Rechts im Kopf: Knoepfe nur mit Symbol (Raster.headerIcon), 36 breit ohne Abstand wie Ux.TitleRow, Reihenfolge Neu
// laden, dann Mehr
struct HeaderTools<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 0) { content }
    }
}

struct ReloadButton: View {
    let action: () -> Void

    var body: some View {
        IconButton(.refresh, help: "Neu laden", size: Raster.headerIcon, action: action)
    }
}

// MARK: - Knoepfe

enum BtnKind {
    case normal, primary, ghost, danger
}

// Btn, BtnPrimary, BtnGhost, BtnDanger wie in Theme.xaml: beim Darueberfahren legt sich eine helle Flaeche darueber
// (Btn 5 %, Ghost 7 %, Primary das Blau mit 16 %) und ein hellerer Rand (Primary blau), in 0,12 s hin und 0,22 s
// zurueck; beim Druecken gibt der Knopf nach (0,97, Ghost 0,95) in 0,07 s und kommt in 0,2 s zurueck. BtnDanger
// faerbt den Rand beim Darueberfahren sofort rot, darueber blendet der graue Rand von Btn ein (wie in WPF).
// fill: eigene Flaeche; bare: ohne Innenabstand und Mindesthoehe (Knoepfe nur mit Symbol in fester Groesse).
struct CtlButtonStyle: ButtonStyle {
    var kind: BtnKind = .normal
    var small = false
    var color: Color?               // eigene Schriftfarbe (aktiver Reiter blau, Nebenknopf grau)
    var fill: Color?
    var bare = false

    func makeBody(configuration: Configuration) -> some View {
        CtlButtonBody(configuration: configuration, kind: kind, small: small, color: color, fill: fill, bare: bare)
    }
}

private struct CtlButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let kind: BtnKind
    let small: Bool
    let color: Color?
    let fill: Color?
    let bare: Bool
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 6, style: .continuous) }

    var body: some View {
        let lit = hover && enabled
        let pressed = configuration.isPressed && enabled
        // Masse vorab mit festem Typ: haelt die lange Kette unten fuer den Compiler einfach
        let padH: CGFloat = bare ? 0 : (small ? 10 : (kind == .ghost ? 10 : 12))
        let padTop: CGFloat = bare ? 0 : (small ? 3 : 5)
        let padBottom: CGFloat = bare ? 0 : (small ? 4 : 6)
        let minH: CGFloat? = bare ? nil : (small ? 28 : 32)
        let scale: CGFloat = pressed ? (kind == .ghost ? 0.95 : 0.97) : 1
        configuration.label
            .font(.lex(small ? 12.5 : 13, kind == .primary ? .semibold : .medium))
            .foregroundStyle(color ?? fg)
            .lineLimit(1)
            .padding(.horizontal, padH)
            .padding(.top, padTop)
            .padding(.bottom, padBottom)
            .frame(minHeight: minH)
            .opacity(enabled ? 1 : 0.4)
            .background {
                ZStack {
                    shape.fill(fill ?? bg)
                        .opacity(enabled ? 1 : faded)
                    if kind != .ghost {
                        shape.strokeBorder(baseStroke(lit), lineWidth: 1)
                            .opacity(enabled ? 1 : faded)
                    }
                    shape.fill(glow)
                        .animation(Raster.hover(lit)) { $0.opacity(lit ? glowOpacity : 0) }
                    if kind != .ghost {
                        shape.strokeBorder(edge, lineWidth: 1)
                            .animation(Raster.hover(lit)) { $0.opacity(lit ? 1 : 0) }
                    }
                }
            }
            .contentShape(shape)
            .animation(Raster.press(pressed)) { $0.scaleEffect(scale) }
            .onHover { hover = $0 }
            .pointerStyle(enabled ? .link : .default)
    }

    private var fg: Color {
        switch kind {
        case .primary: return Color(hex: 0xE3ECFF)
        case .danger: return Theme.danger
        default: return Theme.fg
        }
    }

    private var bg: Color {
        switch kind {
        case .normal, .danger: return Theme.control
        case .primary: return Theme.accentSoft
        case .ghost: return .clear
        }
    }

    // Abgeschaltet: Flaeche und Rand blasser (Btn 0,55, Primary 0,45)
    private var faded: Double {
        kind == .primary ? 0.45 : 0.55
    }

    private func baseStroke(_ lit: Bool) -> Color {
        switch kind {
        case .primary: return Theme.accentStroke
        case .danger: return lit ? Theme.dangerStroke : Theme.controlStroke
        default: return Theme.controlStroke
        }
    }

    private var glow: Color {
        kind == .primary ? Theme.accent : Color.white
    }

    private var glowOpacity: Double {
        switch kind {
        case .primary: return 0.16
        case .ghost: return 0.07
        default: return 0.05
        }
    }

    private var edge: Color {
        kind == .primary ? Theme.accent : Theme.controlStrokeHover
    }
}

extension ButtonStyle where Self == CtlButtonStyle {
    static var ctl: CtlButtonStyle { CtlButtonStyle() }

    static func ctl(_ kind: BtnKind, small: Bool = false, color: Color? = nil) -> CtlButtonStyle {
        CtlButtonStyle(kind: kind, small: small, color: color)
    }
}

// Inhalt eines Knopfs: Symbol und Text (Ui.Button)
struct BtnLabel: View {
    let text: String
    var icon: Ic?
    var iconSize: CGFloat = 14

    init(_ text: String, _ icon: Ic? = nil, iconSize: CGFloat = 14) {
        self.text = text
        self.icon = icon
        self.iconSize = iconSize
    }

    var body: some View {
        HStack(spacing: 8) {
            if let icon = icon { Icon(icon, size: iconSize) }
            if !text.isEmpty { Text(text) }
        }
    }
}

// Knopf nur mit Symbol (Ui.IconButton, Stil BtnGhost): durchsichtig, Symbol in der Schriftfarbe, beim Darueberfahren
// eine helle Flaeche (7 %), beim Druecken 0,95. 36 breit und 32 hoch wie in Control; mit side kleiner und quadratisch,
// width setzt die Breite selbst.
struct IconButton: View {
    let icon: Ic
    let help: String
    var size: CGFloat = 15
    var side: CGFloat = 32
    var width: CGFloat?
    let action: () -> Void

    init(_ icon: Ic, help: String, size: CGFloat = 15, side: CGFloat = 32, width: CGFloat? = nil, action: @escaping () -> Void) {
        self.icon = icon
        self.help = help
        self.size = size
        self.side = side
        self.width = width
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Icon(icon, size: size).frame(width: width ?? (side == 32 ? 36 : side), height: side)
        }
        .buttonStyle(IconButtonStyle())
        .help(help)
    }
}

struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        IconButtonBody(configuration: configuration)
    }
}

private struct IconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let lit = hover && enabled
        let pressed = configuration.isPressed && enabled
        configuration.label
            .foregroundStyle(Theme.fg)
            .opacity(enabled ? 1 : 0.4)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white)
                    .animation(Raster.hover(lit)) { $0.opacity(lit ? 0.07 : 0) }
            }
            .contentShape(Rectangle())
            .animation(Raster.press(pressed)) { $0.scaleEffect(pressed ? 0.95 : 1) }
            .onHover { hover = $0 }
            .pointerStyle(enabled ? .link : .default)
    }
}

// Kleiner Knopf nur mit Symbol im Stil "Btn" mit Rahmen, 32 x 30 (HoverButton ueber den Karten im Verlauf der
// Screenshots), auf Wunsch mit eigener Flaeche
struct BoxIconButton: View {
    let icon: Ic
    let help: String
    var size: CGFloat = 13
    var fill: Color = Theme.control
    let action: () -> Void

    init(_ icon: Ic, help: String, size: CGFloat = 13, fill: Color = Theme.control, action: @escaping () -> Void) {
        self.icon = icon
        self.help = help
        self.size = size
        self.fill = fill
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Icon(icon, size: size).frame(width: 32, height: 30)
        }
        .buttonStyle(CtlButtonStyle(kind: .normal, fill: fill, bare: true))
        .help(help)
    }
}

// Knopf, der beim ersten Klick nachfragt; ein zweiter Klick binnen 4 Sekunden fuehrt aus (Confirm in Control:
// derselbe Stil, nur der Inhalt wechselt, ohne Bewegung). Ohne Text ist er ein Knopf nur mit Symbol (Ui.IconButton,
// 36 x 32, Symbol 15), beim Nachfragen mit dem Text und 10 Rand.
struct ConfirmButton: View {
    let text: String
    var icon: Ic?
    var kind: BtnKind = .normal
    var small = false
    let ask: String
    let run: () -> Void
    @State private var asking = false

    var body: some View {
        let iconOnly = text.isEmpty && icon != nil
        Button {
            if asking {
                asking = false
                run()
            } else {
                asking = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { asking = false }
            }
        } label: {
            if asking {
                Text(ask)
                    .padding(.horizontal, iconOnly ? 10 : 0)
                    .frame(height: iconOnly ? 32 : nil)
            } else if iconOnly, let i = icon {
                Icon(i, size: 15).frame(width: 36, height: 32)
            } else {
                BtnLabel(text, icon)
            }
        }
        .buttonStyle(iconOnly ? CtlButtonStyle(kind: .ghost, bare: true) : CtlButtonStyle(kind: kind, small: small))
        .help(asking ? "Noch einmal klicken" : ask)
    }
}

// Kachel, die man anklicken kann (Stil "Tile"): beim Darueberfahren hebt sie sich um 2 (0,2 s, zurueck 0,25 s), wird
// 3 % heller und bekommt einen blauen Rand (0,7) in 0,15 s (zurueck 0,25 s); beim Druecken 0,98 in 0,07 s, zurueck in
// 0,22 s
struct TileStyle: ButtonStyle {
    var padding = EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16)

    func makeBody(configuration: Configuration) -> some View {
        TileBody(configuration: configuration, padding: padding)
    }
}

private struct TileBody: View {
    let configuration: ButtonStyleConfiguration
    let padding: EdgeInsets
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        let lit = hover && enabled
        let pressed = configuration.isPressed && enabled
        let shade: Animation = .linear(duration: lit ? 0.15 : 0.25)
        configuration.label
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(Theme.card)
                    shape.strokeBorder(Theme.cardStroke, lineWidth: 1)
                    shape.fill(Color.white)
                        .animation(shade) { $0.opacity(lit ? 0.03 : 0) }
                    shape.strokeBorder(Theme.accentStroke, lineWidth: 1)
                        .animation(shade) { $0.opacity(lit ? 0.7 : 0) }
                }
            }
            .contentShape(shape)
            .animation(pressed ? .linear(duration: Raster.pressIn) : .out(0.22)) { $0.scaleEffect(pressed ? 0.98 : 1) }
            .animation(.out(lit ? 0.2 : 0.25)) { $0.offset(y: lit ? -2 : 0) }
            .onHover { hover = $0 }
            .pointerStyle(enabled ? .link : .default)
    }
}

// MARK: - Karten und Zeilen

// Karte ohne festes Zeilenlayout (Ux.Card): Innenabstand 20/18 innerhalb des Rands von 1, Abstand darunter 12
struct Card<Content: View>: View {
    var padding = EdgeInsets(top: 18, leading: 20, bottom: 18, trailing: 20)
    var bottom: CGFloat = Raster.gap
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .padding(1)
            .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
            .padding(.bottom, bottom)
    }
}

// Karte in einer Liste (Projekte, Domains, Archiv): Innenabstand 12/18/12/14 im Rand. Den Abstand darunter
// (Raster.listGap) setzt der Aufrufer nach seinem Rechtsklick-Menue, damit das Menue nur auf der Karte aufgeht.
struct ListCardBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(EdgeInsets(top: 12, leading: 18, bottom: 12, trailing: 14))
            .padding(1)
            .background(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
    }
}

extension View {
    func listCard() -> some View {
        modifier(ListCardBox())
    }
}

// Leerer Zustand eines Reiters oder einer Liste, ueberall gleich (Ux.Empty): Karte mit Ueberschrift (optional) und
// grauem Text (leer: nur die Ueberschrift), rechts auf Wunsch ein Knopf
struct EmptyNote: View {
    let text: String
    var title: String?
    var action: String?
    var icon: Ic?
    var run: (() -> Void)?

    init(_ text: String, title: String? = nil, action: String? = nil, icon: Ic? = nil, run: (() -> Void)? = nil) {
        self.text = text
        self.title = title
        self.action = action
        self.icon = icon
        self.run = run
    }

    var body: some View {
        Card {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    if let t = title, !t.isEmpty {
                        Text(t).font(.lex(14, .semibold)).foregroundStyle(Theme.fg)
                    }
                    if !text.isEmpty {
                        Text(text)
                            .font(.lex(13))
                            .foregroundStyle(Theme.muted)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let a = action, let r = run {
                    Button(action: r) { BtnLabel(a, icon) }
                        .buttonStyle(.ctl)
                }
            }
        }
    }
}

// Waehrend etwas laedt (ohne eigene Ansicht): drehender Kreis und grauer Text
struct LoadingNote: View {
    let text: String

    init(_ text: String = "Lädt ...") { self.text = text }

    var body: some View {
        HStack(spacing: 10) {
            Spinner(color: Theme.accentText, size: 14)
            Text(text).font(.lex(13)).foregroundStyle(Theme.muted)
        }
        .padding(.leading, 2)
        .padding(.vertical, 4)
    }
}

// Ueber einer eingebetteten Seite (Aufgaben, Kameras, Dateien), ueberall gleich: warum sie nicht kam (mit
// Neu laden, wenn es geht). Waehrend sie laedt, zeigt sie wie unter Windows nur ihren Grund, ohne Drehkreis.
struct WebPaneState: View {
    let title: String
    let problem: String?
    let loading: Bool
    var retry: (() -> Void)?

    var body: some View {
        if let p = problem {
            VStack(spacing: 10) {
                Text(title).font(.lex(15, .semibold)).foregroundStyle(Theme.fg)
                Text(p).font(.lex(12.5)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).textSelection(.enabled)
                if let r = retry {
                    Button(action: r) { BtnLabel("Neu laden", .refresh) }.buttonStyle(.ctl)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.bg)
        }
    }
}

// Aufeinanderfolgende Einstellungszeilen als eine Karte mit feinen Trennlinien (GroupStack). Wie unter Windows ist
// jede Zeile ein eigenes Stueck Karte (die erste mit runden Ecken oben, die letzte unten, dazwischen nur die Seiten des
// Rands und eine Trennlinie) und auf einer Seite ein eigener Teil beim Einblenden: die Karte baut sich Zeile fuer Zeile auf.
struct RowGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        Group(subviews: content) { subs in
            let n = subs.count
            VStack(spacing: 0) {
                ForEach(subs) { s in
                    let i = subs.firstIndex(where: { $0.id == s.id }) ?? 0
                    RowCell(first: i == 0, last: i == n - 1) { s }
                        .environment(\.staggerSlot, nil)
                        .modifier(RowEnter(index: i))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, Raster.gap)
            .containerValue(\.staggerParts, n)
        }
    }
}

// Eine Zeile in ihrem Stueck Karte (SettingRow.Place): Innenabstand im Rand von 1
private struct RowCell<C: View>: View {
    let first: Bool
    let last: Bool
    @ViewBuilder var content: C

    var body: some View {
        let r = Theme.radius
        let shape = UnevenRoundedRectangle(topLeadingRadius: first ? r : 0, bottomLeadingRadius: last ? r : 0,
                                           bottomTrailingRadius: last ? r : 0, topTrailingRadius: first ? r : 0, style: .continuous)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 1)
            .padding(.top, first ? 1 : 0)
            .padding(.bottom, last ? 1 : 0)
            .background(shape.fill(Theme.card))
            .overlay {
                // Rand ohne die Kante zum Nachbarn: die Form ragt dort 1 hinaus und wird abgeschnitten
                shape.stroke(Theme.cardStroke, lineWidth: 1)
                    .padding(0.5)
                    .padding(.top, first ? 0 : -1)
                    .padding(.bottom, last ? 0 : -1)
                    .clipped()
                    .allowsHitTesting(false)
            }
            .overlay(alignment: .top) {
                if !first {
                    Rectangle().fill(Theme.divider).frame(height: 1).padding(.horizontal, 19).allowsHitTesting(false)
                }
            }
    }
}

// Zeile i an ihrem Platz in der Staffelung der Seite (ohne Platz gleich da). Den Platz liest die Zeile selbst:
// StaggerParts setzt ihn an die fertige Unteransicht (den Stapel der Zeilen), sicher kommt er nur darin an, nicht
// unbedingt schon in RowGroup.
private struct RowEnter: ViewModifier {
    let index: Int
    @Environment(\.staggerSlot) private var slot

    @ViewBuilder
    func body(content: Content) -> some View {
        if let s = slot {
            content.modifier(FadeIn(delay: s.delay(index), dy: s.dy, duration: s.duration, animate: s.running))
        } else {
            content
        }
    }
}

// Eine Einstellungszeile wie ein Formular (SettingRow): links die Beschriftung mit (i) fuer die
// Erklaerung, daneben das Steuerelement; ein Zustand (StatusRow) steht sichtbar daneben. Ohne
// Steuerelement steht die Erklaerung als Text neben der Beschriftung.
struct Row<Control: View>: View {
    let title: String
    var info: String?
    var status: String?
    var statusColor: Color = Theme.muted
    @ViewBuilder var control: Control

    init(_ title: String, info: String? = nil, status: String? = nil, statusColor: Color = Theme.muted, @ViewBuilder control: () -> Control) {
        self.title = title
        self.info = info
        self.status = status
        self.statusColor = statusColor
        self.control = control()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(spacing: 7) {
                Text(title)
                    .font(.lex(13, .medium))
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                if let i = info, !i.isEmpty { InfoIcon(text: i) }
            }
            .frame(width: 280, alignment: .leading)
            .padding(.trailing, 20)
            HStack(spacing: 14) {
                control
                if let s = status, !s.isEmpty {
                    Text(s)
                        .font(.lex(12.5))
                        .foregroundStyle(statusColor)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: 30)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

extension Row where Control == EmptyView {
    // Zeile ohne Steuerelement: der Text steht daneben (Ux.Row mit control == null)
    init(_ title: String, text: String?, color: Color = Theme.muted) {
        self.init(title, status: text, statusColor: color) { EmptyView() }
    }
}

// (i) mit Erklaerung beim Darueberfahren
struct InfoIcon: View {
    let text: String
    @State private var hover = false

    var body: some View {
        Icon(.info, size: 13)
            .foregroundStyle(hover ? Theme.muted : Theme.dim)
            .padding(.top, 1)
            .onHover { hover = $0 }
            .help(text)
    }
}

// MARK: - Texte

// Ueberschrift eines Abschnitts (Ux.H2): 15 halbfett, 26 darueber (die erste auf einem Reiter oder Bereich 0), 10 darunter
struct H2: View {
    let text: String
    var top: CGFloat = Raster.section

    init(_ text: String, top: CGFloat = Raster.section) {
        self.text = text
        self.top = top
    }

    var body: some View {
        Text(text)
            .font(.lex(15, .semibold))
            .foregroundStyle(Theme.fg)
            .padding(.leading, 2)
            .padding(.top, top)
            .padding(.bottom, 10)
    }
}

// Ueberschrift eines Abschnitts mit Knoepfen rechts (Ux.SectionHead: Zuletzt mit "Alle anzeigen", Sitzungen mit "Neue
// Sitzung"): Schrift und Abstaende wie H2, die Knoepfe 6 auseinander und senkrecht mittig; sie bestimmen die Hoehe mit
struct H2Bar<Accessory: View>: View {
    let text: String
    var top: CGFloat = Raster.section
    @ViewBuilder var accessory: Accessory

    init(_ text: String, top: CGFloat = Raster.section, @ViewBuilder accessory: () -> Accessory) {
        self.text = text
        self.top = top
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Text(text)
                .font(.lex(15, .semibold))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            HStack(spacing: 6) { accessory }
        }
        .padding(.leading, 2)
        .padding(.top, top)
        .padding(.bottom, 10)
    }
}

// Grauer Erklaertext oben auf einer Seite oder einem Reiter (Ux.Lead: 12,5, Zeilenhoehe 19, 14 darunter)
struct Lead: View {
    let text: String
    var bottom: CGFloat = 14

    init(_ text: String, bottom: CGFloat = 14) {
        self.text = text
        self.bottom = bottom
    }

    var body: some View {
        Text(text)
            .font(.lex(12.5))
            .foregroundStyle(Theme.muted)
            .lineSpacing(3.4)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, bottom)
    }
}

// Kleine graue Ueberschrift in Grossbuchstaben (Abschnitte in Karten)
struct Caption: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.lex(11, .semibold))
            .foregroundStyle(Theme.dim)
            .padding(.bottom, 8)
    }
}

// Kennzahl: kleine graue Beschriftung, grosse Zahl, darunter eine Zeile (Ux.Stat)
struct Stat: View {
    let label: String
    let value: String
    var sub: String = ""
    var size: CGFloat = 22

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.lex(12, .medium)).foregroundStyle(Theme.dim)
            Text(value).font(.lex(size, .semibold)).foregroundStyle(Theme.fg).monospacedDigit().lineLimit(1)
            if !sub.isEmpty {
                Text(sub).font(.lex(12)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.tail)
            }
        }
    }
}

// MARK: - Zustand

// Hinweisleiste (Ux.InfoBar): leicht in der Farbe des Zustands getoent, Symbol, Text, optional ein Knopf; Innenabstand
// 14/11 im Rand
struct InfoBar: View {
    let level: Level
    let text: String
    var action: String?
    var run: (() -> Void)?

    init(_ level: Level, _ text: String, action: String? = nil, run: (() -> Void)? = nil) {
        self.level = level
        self.text = text
        self.action = action
        self.run = run
    }

    var body: some View {
        let tone: Level = level == .idle ? .none : level
        let c = tone.tone
        HStack(alignment: .center, spacing: 12) {
            Icon(level == .bad ? .error : level == .warn ? .warn : level == .ok ? .ok : .info, size: 16)
                .foregroundStyle(tone == .none ? Theme.accentText : c)
            Text(text)
                .font(.lex(13))
                .foregroundStyle(Theme.fg)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let a = action, let r = run {
                Button(action: r) { Text(a) }
                    .buttonStyle(.ctl)
                    .padding(.vertical, -5)
                    .padding(.leading, 2)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(c.opacity(Double(0x14) / 255)))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(c.opacity(Double(0x4A) / 255), lineWidth: 1))
        .padding(.bottom, 10)
    }
}

// Kleine Pille mit Text, gefaerbt nach Zustand (Ux.Badge: Innenabstand 7/1/7/2 im Rand); spin: drehender Kreis davor
struct Badge: View {
    let text: String
    var level: Level = .none
    var icon: Ic?
    var spin = false

    init(_ text: String, _ level: Level = .none, icon: Ic? = nil, spin: Bool = false) {
        self.text = text
        self.level = level
        self.icon = icon
        self.spin = spin
    }

    var body: some View {
        let c = level.tone
        HStack(spacing: spin ? 5 : 4) {
            if spin {
                Spinner(color: c, size: 10)
            } else if let i = icon {
                Icon(i, size: 10)
            }
            Text(text).font(.lex(11, .semibold)).lineLimit(1)
        }
        .foregroundStyle(c)
        .padding(.horizontal, 8)
        .padding(.top, 2)
        .padding(.bottom, 3)
        .background(Capsule().fill(c.opacity(Double(0x24) / 255)))
        .overlay(Capsule().strokeBorder(c.opacity(Double(0x40) / 255), lineWidth: 1))
        .fixedSize()
    }
}

// Farbiger Zustandspunkt (gruen, gelb, rot, grau)
struct Dot: View {
    let level: Level
    var size: CGFloat = 7

    var body: some View {
        Circle().fill(level.dot).frame(width: size, height: size)
    }
}

// Drehender Bogen auf blassem Ring ("arbeitet"). Alle drehen im Takt derselben Uhr wie in Control:
// ein neu gebauter setzt an derselben Stelle fort.
struct Spinner: View {
    var color: Color = Theme.caution
    var size: CGFloat = 10

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { t in
            let phase = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9 * 360
            ZStack {
                Circle().stroke(color.opacity(Double(0x48) / 255), lineWidth: 1.5)
                Circle()
                    .trim(from: 0, to: 110.0 / 360)
                    .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                    .rotationEffect(.degrees(phase - 90))
            }
            .padding(1)
            .frame(width: size, height: size)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Eingaben

// Segment-Auswahl (SegmentedBar, Stil "Seg"): dunkle Leiste (Rand 1, Innenabstand 3), darin EINE Markierung, die in
// 0,28 s zum gewaehlten Eintrag gleitet und dabei ihre Breite aendert (Motion.SlideTo); beim ersten Erscheinen steht
// sie an ihrem Platz und blendet in 0,16 s ein. Die Schrift wechselt ohne Bewegung: grau, beim Darueberfahren hell,
// gewaehlt weiss. badges: Zaehler hinter einem Eintrag (Aenderungen im Dienstplan), wie Ux.Badge im Reiter unter Windows
// 7 neben dem Text, oben und unten 3 und rechts 2 ueber den Rand des Eintrags hinaus.
struct Segmented: View {
    let labels: [String]
    @Binding var selection: Int
    var small = false
    var badges: [Int: String] = [:]
    // Zaehler grau statt blau (Favoriten und Suchen der Serverboerse: Pill in BoerseView.cs)
    var quietBadges = false
    @State private var hover: Int?
    @State private var frames: [Int: CGRect] = [:]
    @State private var marker = CGRect.zero
    @State private var shown = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(labels.indices, id: \.self) { i in
                HStack(spacing: 7) {
                    Text(labels[i])
                        .font(.lex(small ? 12.5 : 13, .medium))
                        .foregroundStyle(i == selection ? Color.white : hover == i ? Theme.fg : Theme.muted)
                        .lineLimit(1)
                    if let b = badges[i] {
                        if quietBadges {
                            // SubtleSelected, Muted 11 halbfett, Radius 9, mindestens 18 breit, Rand 6/1/6/2
                            Text(b)
                                .font(.lex(11, .semibold))
                                .foregroundStyle(Theme.muted)
                                .monospacedDigit()
                                .lineLimit(1)
                                .padding(EdgeInsets(top: 1, leading: 6, bottom: 2, trailing: 6))
                                .frame(minWidth: 18)
                                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.subtleSelected))
                                .padding(.vertical, -3)
                                .padding(.trailing, -2)
                        } else {
                            Badge(b, .none)
                                .padding(.vertical, -3)
                                .padding(.trailing, -2)
                        }
                    }
                }
                    .padding(.horizontal, small ? 10 : 12)
                    .padding(.top, small ? 3 : 5)
                    .padding(.bottom, small ? 4 : 6)
                    .frame(minHeight: small ? 24 : 28)
                    .contentShape(Rectangle())
                    .onTapGesture { if selection != i { selection = i } }
                    .onHover { h in
                        if h { hover = i } else if hover == i { hover = nil }
                    }
                    .pointerStyle(.link)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named("ctlsegmented"))
                    } action: { r in
                        MainActor.assumeIsolated {
                            frames[i] = r
                            if i == selection { place(animated: false) }
                        }
                    }
            }
        }
        .background(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Theme.navSelected)
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.accentStroke, lineWidth: 1))
                .frame(width: marker.width, height: marker.height)
                .offset(x: marker.minX, y: marker.minY)
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(false)
        }
        // Lage der Eintraege in der Leiste (onGeometryChange oben)
        .coordinateSpace(.named("ctlsegmented"))
        .padding(small ? 3 : 4)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.well))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
        .fixedSize()
        // Leiste, Texte und Markierung bewegen sich immer zusammen, wenn etwas davor die Leiste bewegt (Einblenden einer
        // Seite, Wechsel eines Bereichs): siehe FadeIn in Motion.swift
        .geometryGroup()
        .onChange(of: selection) { _, _ in place(animated: true) }
    }

    // Markierung auf den gewaehlten Eintrag: gleitend nach einem Klick, sonst (Aufbau, Groesse) sofort
    private func place(animated: Bool) {
        guard let r = frames[selection] else { return }
        if animated && shown {
            withAnimation(.out(Raster.markerSlide)) { marker = r }
            return
        }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { marker = r }
        if !shown { withAnimation(.out(Raster.markerShow)) { shown = true } }
    }
}

// Schalter (Stil "Switch", SwitchBox): 34 x 20, der Knopf gleitet in 0,22 s, Spur und heller Knopf blenden in 0,18 s
// (ohne Kurve); beim Anlegen ohne Bewegung. Rand beim Darueberfahren heller, eingeschaltet ohne Rand.
struct CtlSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        SwitchBody(configuration: configuration)
    }
}

private struct SwitchBody: View {
    let configuration: ToggleStyleConfiguration
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let on = configuration.isOn
        let fade: Animation = .linear(duration: 0.18)
        let slide: Animation = .out(0.22)
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color(hex: 0x2C2C2C))
                .overlay(Capsule().strokeBorder(on ? Color.clear : hover && enabled ? Color(hex: 0x565656) : Color(hex: 0x3C3C3C), lineWidth: 1))
            Capsule()
                .fill(Theme.accent)
                .animation(fade) { $0.opacity(on ? 1 : 0) }
            Circle()
                .fill(Color(hex: 0x9C9C9C))
                .frame(width: 14, height: 14)
                .animation(slide) { $0.offset(x: on ? 17 : 3) }
            Circle()
                .fill(Color.white)
                .frame(width: 14, height: 14)
                .animation(fade) { $0.opacity(on ? 1 : 0) }
                .animation(slide) { $0.offset(x: on ? 17 : 3) }
        }
        .frame(width: 34, height: 20)
        .opacity(enabled ? 1 : 0.4)
        .contentShape(Capsule())
        .onTapGesture {
            if enabled { configuration.isOn.toggle() }
        }
        .onHover { hover = $0 }
        .pointerStyle(enabled ? .link : .default)
    }
}

// Schalter mit Wert und Aktion (Ux.Switch)
struct Switch: View {
    let value: Bool
    let changed: (Bool) -> Void

    init(_ value: Bool, changed: @escaping (Bool) -> Void) {
        self.value = value
        self.changed = changed
    }

    var body: some View {
        Toggle("", isOn: Binding(get: { value }, set: { changed($0) }))
            .toggleStyle(CtlSwitchStyle())
            .labelsHidden()
    }
}

// Rahmen eines Eingabefelds (TextBox und PasswordBox in Theme.xaml): Flaeche Input, Rand InputStroke, Radius 6; beim
// Darueberfahren nur der Rand heller (ControlStrokeHover, sofort); beim Schreiben ein blauer Rand (0,28 s) und ein
// blasser blauer Schein von 3 aussen mit Radius 9 (0,35 s), beides weich, zurueck in 0,25 s ohne Kurve
struct FieldLook: ViewModifier {
    let focused: Bool
    @State private var hover = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Raster.fieldRadius, style: .continuous)
        let halo = RoundedRectangle(cornerRadius: Raster.fieldRadius + Raster.glow, style: .continuous)
        let edgeIn: Animation = focused ? .out(Raster.focusIn) : .linear(duration: Raster.focusOut)
        let glowIn: Animation = focused ? .out(Raster.glowIn) : .linear(duration: Raster.focusOut)
        content
            .background(shape.fill(Theme.input))
            .overlay(shape.strokeBorder(hover ? Theme.controlStrokeHover : Theme.inputStroke, lineWidth: 1))
            .overlay {
                shape.strokeBorder(Theme.accent, lineWidth: 1)
                    .animation(edgeIn) { $0.opacity(focused ? 1 : 0) }
                    .allowsHitTesting(false)
            }
            .background {
                halo.strokeBorder(Theme.accentSoft, lineWidth: Raster.glow)
                    .padding(-Raster.glow)
                    .animation(glowIn) { $0.opacity(focused ? 1 : 0) }
                    .allowsHitTesting(false)
            }
            .onHover { hover = $0 }
    }
}

extension View {
    // Rahmen eines Eingabefelds (FieldLook) um eigene Felder (Datum und Uhrzeit einer Karte)
    func fieldLook(focused: Bool) -> some View {
        modifier(FieldLook(focused: focused))
    }
}

// Textfeld (TextBox, mit secure PasswordBox): 32 hoch, Text 13 mit dem Rand der Vorlage (Raster.fieldPad), dunkle
// Flaeche, feiner Rahmen, beim Schreiben blau umrandet. Eine groessere Schrift (Zugangscode 16) macht es hoeher wie
// MinHeight in WPF. Abgeschaltet grau (Disabled), das Passwortfeld bleibt wie in der Vorlage hell.
struct Field: View {
    let placeholder: String
    @Binding var text: String
    var secure = false
    var width: CGFloat? = 300
    var mono = false
    var size: CGFloat = 13
    var onSubmit: (() -> Void)?
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var enabled

    init(_ placeholder: String, text: Binding<String>, secure: Bool = false, width: CGFloat? = 300, mono: Bool = false, size: CGFloat = 13, onSubmit: (() -> Void)? = nil) {
        self.placeholder = placeholder
        self._text = text
        self.secure = secure
        self.width = width
        self.mono = mono
        self.size = size
        self.onSubmit = onSubmit
    }

    var body: some View {
        let ink: Color = enabled || secure ? Theme.fg : Theme.disabled
        Group {
            if secure {
                SecureField("", text: $text, prompt: Text(placeholder).foregroundColor(Theme.dim))
            } else {
                TextField("", text: $text, prompt: Text(placeholder).foregroundColor(Theme.dim))
            }
        }
        .textFieldStyle(.plain)
        .font(mono ? .mono(size - 0.5) : .lex(size))
        .foregroundStyle(ink)
        .focused($focused)
        .onSubmit { onSubmit?() }
        .padding(Raster.fieldPad)
        .frame(minHeight: Raster.field)
        .frame(width: width)
        .frame(maxWidth: width == nil ? .infinity : nil)
        .fieldLook(focused: focused)
    }
}

// Mehrzeiliges Feld (TextBox mit AcceptsReturn: Befehle, Text hochladen). Der Text steht wie im Textfeld: NSTextView
// hat 5 Rand je Zeile statt 2 wie ein einzeiliges Feld (und WPF) und 1 oben, das geht hier vom Rand der Vorlage ab.
struct TextArea: View {
    let placeholder: String
    @Binding var text: String
    var minHeight: CGFloat = 70
    var mono = false
    @FocusState private var focused: Bool

    var body: some View {
        let p = Raster.fieldPad
        let editorPad = EdgeInsets(top: p.top - 1, leading: p.leading - 3, bottom: p.bottom - 1, trailing: p.trailing - 3)
        let hintPad = EdgeInsets(top: p.top, leading: p.leading + 2, bottom: p.bottom, trailing: p.trailing)
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(mono ? .mono(12.5) : .lex(13))
                    .foregroundStyle(Theme.dim)
                    .padding(hintPad)
                    .allowsHitTesting(false)
            }
            TextEditor(text: $text)
                .font(mono ? .mono(12.5) : .lex(13))
                .foregroundStyle(Theme.fg)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .padding(editorPad)
        }
        .frame(minHeight: minHeight)
        .fieldLook(focused: focused)
    }
}

// Zahlenfeld mit Einheit (Number in Control): Textfeld 54 breit, Zahl rechtsbuendig, die Einheit grau 6 daneben;
// uebernommen bei Enter oder beim Verlassen
struct NumberField: View {
    let value: Int
    let unit: String
    var lo = 0
    var hi = 100
    let changed: (Int) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    init(_ value: Int, unit: String, lo: Int = 0, hi: Int = 100, changed: @escaping (Int) -> Void) {
        self.value = value
        self.unit = unit
        self.lo = lo
        self.hi = hi
        self.changed = changed
    }

    var body: some View {
        HStack(spacing: Raster.unitGap) {
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .font(.lex(13))
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.trailing)
                .focused($focused)
                .onSubmit(commit)
                .padding(Raster.fieldPad)
                .frame(width: Raster.numberWidth)
                .frame(minHeight: Raster.field)
                .fieldLook(focused: focused)
            Text(unit).font(.lex(12.5)).foregroundStyle(Theme.dim)
        }
        .onAppear { text = String(value) }
        .onChange(of: value) { _, v in if !focused { text = String(v) } }
        .onChange(of: focused) { _, f in if !f { commit() } }
    }

    private func commit() {
        guard let v = Int(text.trimmed) else {
            text = String(value)
            return
        }
        let c = Swift.min(hi, Swift.max(lo, v))
        text = String(c)
        if c != value { changed(c) }
    }
}

// Auswahl (ComboBox in Theme.xaml, Ux.Choice): Feld 32 hoch (#181818, Rand #303030, beim Darueberfahren #1D1D1D mit
// Rand #474747, offen blauer Rand, abgeschaltet blasser), der Text mit dem Rand der Vorlage (Raster.choicePad), rechts
// der Pfeil, der sich beim Oeffnen in 0,2 s dreht. Die Liste ist wie unter Windows eine eigene unter dem Feld, keine
// von macOS: ein Fenster ueber CtlMenu (Menus.swift), mindestens so breit wie das Feld, der gewaehlte Eintrag blass
// blau mit Strich; Pfeiltasten, Enter und Esc, ein Klick daneben schliesst sie. Steht die Auswahl auf keinem Eintrag,
// gilt wie dort der erste als gewaehlt.
struct Choice: View {
    let values: [String]
    let labels: [String]
    let selection: String
    var minWidth: CGFloat = 200
    // Fuellt die Breite, die es bekommt (Spalte eines Rasters, wie eine ComboBox mit Stretch unter Windows), statt nur so
    // breit wie minWidth zu sein
    var fill = false
    let changed: (String) -> Void
    @State private var open = false
    @State private var hover = false
    @State private var anchor = MenuAnchor()
    @Environment(\.isEnabled) private var enabled

    init(_ values: [String], _ labels: [String], selection: String, minWidth: CGFloat = 200, fill: Bool = false,
         changed: @escaping (String) -> Void) {
        self.values = values
        self.labels = labels
        self.selection = selection
        self.minWidth = minWidth
        self.fill = fill
        self.changed = changed
    }

    // Gewaehlter Eintrag (SelectedIndex, ohne Treffer 0)
    private var index: Int {
        values.firstIndex(of: selection) ?? 0
    }

    // Text je Eintrag; fehlt eine Beschriftung, der Wert
    private var texts: [String] {
        values.indices.map { $0 < labels.count ? labels[$0] : values[$0] }
    }

    private var current: String {
        let all = texts
        let i = index
        return i < all.count ? all[i] : ""
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Raster.fieldRadius, style: .continuous)
        let lit = hover && enabled
        // Nicht "fill" nennen: so heisst der Schalter oben (Bool), und die Farbe verdeckte ihn in .frame und .fixedSize
        let back: Color = lit ? Color(hex: 0x1D1D1D) : Theme.input
        let stroke: Color = open ? Theme.accent : (lit ? Theme.controlStrokeHover : Theme.inputStroke)
        Button(action: toggle) {
            Text(current)
                .font(.lex(13))
                .foregroundStyle(Theme.fg)
                .lineLimit(1)
                .opacity(enabled ? 1 : 0.45)
                .padding(Raster.choicePad)
                .frame(minWidth: minWidth, maxWidth: fill ? CGFloat.infinity : nil, minHeight: Raster.field, alignment: .leading)
                .background {
                    ZStack(alignment: .trailing) {
                        shape.fill(back)
                        shape.strokeBorder(stroke, lineWidth: 1)
                        Icon(.chevronDown, size: 13)
                            .foregroundStyle(Theme.muted)
                            .animation(.out(Raster.chevronTurn)) { $0.rotationEffect(.degrees(open ? 180 : 0)) }
                            .padding(.trailing, Raster.chevronInset)
                    }
                    .opacity(enabled ? 1 : 0.5)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .pointerStyle(enabled ? .link : .default)
        .fixedSize(horizontal: !fill, vertical: true)
        .menuAnchor(anchor)
    }

    // Auf- und zuklappen; die Liste meldet ihr Schliessen zurueck (Pfeil und Rand), gewaehlt wird nur bei einem anderen
    // Eintrag (SelectionChanged)
    private func toggle() {
        guard enabled, !values.isEmpty else { return }
        if open {
            CtlMenu.shared.close()
            return
        }
        let flag = $open
        let report = changed
        let vals = values
        let sel = index
        open = true
        CtlMenu.shared.openChoice(texts, selected: sel, under: anchor, picked: { i in
            if i != sel && i < vals.count { report(vals[i]) }
        }, closed: {
            flag.wrappedValue = false
        })
    }
}

// Ein kleines Eingabe-Modal (Ordner anlegen, umbenennen): Titel, Feld, Abbrechen und OK
struct AskText: Identifiable {
    let id = UUID()
    let title: String
    let label: String
    var initial = ""
    var ok = "Speichern"
    let run: (String) -> Void
}

// Beschriftung ueber einem Feld in Modals und Formularen (Label in Control): klein, grau
struct FormLabel: View {
    let text: String

    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(.lex(12.5)).foregroundStyle(Theme.muted).padding(.bottom, 6)
    }
}

// Reihe, die bei Platzmangel umbricht (WrapPanel in Control): Knoepfe der Ausgaenge und Shortcuts
struct Flow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0, widest: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width {
                y += line + spacing
                x = 0
                line = 0
            }
            x += s.width + spacing
            line = max(line, s.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, line: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX {
                y += line + spacing
                x = bounds.minX
                line = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            line = max(line, s.height)
        }
    }
}

// Planer-Modus: Verlauf von Akzentblau nach Violett, der in 6 s hin und zurueck wandert (mit "Bewegung
// reduzieren" steht er still). Symbol und Rand der Sitzung rechnen ueber dieselbe Uhr und zeigen so denselben Stand.
enum PlannerGradient {
    static let violet = Color(hex: 0x9B7BF0)

    // 0 bis 1 und zurueck, weich, ein Durchlauf in 6 Sekunden
    static func wave(_ d: Date) -> Double {
        let p = d.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6
        return 0.5 - 0.5 * cos(p * 2 * Double.pi)
    }

    static func fill(_ t: Double, _ alpha: Double = 1) -> LinearGradient {
        LinearGradient(colors: [Theme.accent.opacity(alpha), violet.opacity(alpha)],
                       startPoint: UnitPoint(x: t - 0.5, y: 0.5), endPoint: UnitPoint(x: t + 0.5, y: 0.5))
    }
}

// Liefert der Ansicht den Stand des Verlaufs (0 bis 1); steht still bei "Bewegung reduzieren"
struct PlannerClock<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let content: (Double) -> Content

    init(@ViewBuilder content: @escaping (Double) -> Content) {
        self.content = content
    }

    var body: some View {
        if reduceMotion {
            content(0.5)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 20)) { t in
                content(PlannerGradient.wave(t.date))
            }
        }
    }
}

// Zeichen fuer Sitzungen im Planer-Modus: nur das Symbol, im wandernden Verlauf
struct PlannerBadge: View {
    var body: some View {
        PlannerClock { t in
            Icon(.users, size: 12)
                .foregroundStyle(PlannerGradient.fill(t))
                .fixedSize()
        }
        .accessibilityLabel("Planer-Modus")
    }
}

// 1 pt feiner Rand im wandernden Verlauf, legt sich ueber den Rand einer Karte (gleiche Form, Breite und Hoehe aendern sich nicht).
// alpha: Deckkraft des Verlaufs (in der Liste der Sitzungen gedaempft, die gewaehlte Sitzung geht vor)
struct PlannerBorder: View {
    let radius: CGFloat
    var alpha: Double = 0.85

    var body: some View {
        PlannerClock { t in
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(PlannerGradient.fill(t, alpha), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }
}
