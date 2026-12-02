import SwiftUI
import AppKit
import Observation

// Menues der ganzen App wie unter Windows seit Control 1.62 (Menus.cs, Theme.xaml: ContextMenu, MenuItem,
// MenuLabel), also genau das Menue der Aufgaben-Seite: Karte Flyout mit feinem Rand,
// Radius 10, Innenabstand 5 im Rand von 1, weicher Schatten; oeffnet mit kurzer Einblendung (Deckkraft in
// 140 ms, leichtes Wachsen und Gleiten 0,97 und 4 Punkte in 180 ms von der oberen linken Ecke). Eintraege 32
// hoch, Radius 6, links das Symbol (15, gedaempft), rechts Haken (Akzent), Taste oder Pfeil zum Untermenue;
// rote Eintraege fuer Gefaehrliches, kleine Ueberschriften in Grossbuchstaben, Trennlinien. Untermenues gehen
// daneben auf.
// Die Karte ist ein eigenes Fenster ohne Fokus (NSPanel) an der Maus (Rechtsklick, Ctrl-Klick: .rightClickMenu)
// oder unter einem Knopf (EntryMenu, CtlMenu.open(_:under:)) und bleibt im Fenster der App. Pfeiltasten, Enter
// und Esc gehen ans Menue, ein Klick daneben schliesst es. Textfelder behalten das Menue von macOS.
// Auf demselben Weg geht die Liste einer Auswahl auf (Choice, CtlMenu.openChoice): dasselbe Fenster, dieselben
// Tasten und Klicks, nur die Karte sieht aus wie die Liste der ComboBox in Theme.xaml (ChoiceCard).

enum MenuEntry {
    // Eintrag: Symbol links, rechts Haken (checked) oder Taste (key), rot (danger), Hinweis beim Darueberfahren (tip)
    case item(String, icon: Ic? = nil, checked: Bool = false, enabled: Bool = true, danger: Bool = false, key: String = "", tip: String = "", run: () -> Void)
    // Kleine Ueberschrift einer Gruppe (Menus.Label), nicht anwaehlbar
    case header(String)
    case separator
    // Untermenue mit Pfeil rechts, geht daneben auf
    case sub(String, [MenuEntry], icon: Ic? = nil)
    // Die Farben der Palette als Reihe, die gewaehlte mit Ring
    case colors(current: String, pick: (String) -> Void)
    // Eintrag mit einem Punkt in einer Farbe statt Symbol (Menus.Dot: Farben, Listen, Boards, Prioritaeten), Haken
    // rechts, wenn gewaehlt; keepOpen: das Menue bleibt offen und der Haken wechselt (Labels im Filter)
    case dot(String, hex: String, checked: Bool = false, keepOpen: Bool = false, run: () -> Void)
    // Eintrag eines Filters mit einer gedaempften Zahl rechts (BUi.Choice der Serverboerse), Haken, wenn gewaehlt
    case counted(String, count: String, checked: Bool = false, run: () -> Void)

    // Mit Maus und Pfeiltasten anwaehlbar
    var selectable: Bool {
        switch self {
        case .item(_, _, _, let enabled, _, _, _, _): return enabled
        case .sub(_, let children, _): return !children.isEmpty
        case .dot: return true
        case .counted: return true
        default: return false
        }
    }
}

// ---- Oeffnen ----

// Rechtsklick (oder Ctrl-Klick) oeffnet das Menue an der Stelle der Maus; die Eintraege entstehen erst dann
// (Titel, Zustand und Ordner koennen sich seit dem Aufbau geaendert haben). Ohne Eintraege geht keins auf.
extension View {
    func rightClickMenu(_ entries: @escaping () -> [MenuEntry]) -> some View {
        overlay {
            RightClickCatcher { point, window in
                CtlMenu.shared.open(entries(), at: point, in: window)
            }
        }
    }

    // Dasselbe unter dem Namen des Bausteins
    func ctlMenu(_ entries: @escaping () -> [MenuEntry]) -> some View {
        rightClickMenu(entries)
    }

    // Merkt sich die Stelle einer Ansicht, damit ein Menue darunter aufgehen kann (CtlMenu.open(_:under:))
    func menuAnchor(_ anchor: MenuAnchor) -> some View {
        background { AnchorReader(anchor: anchor) }
    }
}

// Knopf mit Symbol, der das Menue darunter oeffnet; die Eintraege entstehen erst beim Oeffnen. box: Knopf mit Rahmen im
// Stil Btn und dieser Flaeche (BoxIconButton, 32 x 30) statt des durchsichtigen
struct EntryMenu: View {
    let icon: Ic
    let help: String
    var size: CGFloat = 15
    var side: CGFloat = 32
    var box: Color?
    let entries: () -> [MenuEntry]
    @State private var anchor = MenuAnchor()

    var body: some View {
        Group {
            if let fill = box {
                BoxIconButton(icon, help: help, size: size, fill: fill) {
                    CtlMenu.shared.open(entries(), under: anchor)
                }
            } else {
                IconButton(icon, help: help, size: size, side: side) {
                    CtlMenu.shared.open(entries(), under: anchor)
                }
            }
        }
        .menuAnchor(anchor)
    }
}

// Stelle einer Ansicht fuer Menues unter einem Knopf
final class MenuAnchor {
    fileprivate weak var view: NSView?

    init() {}
}

private struct AnchorReader: NSViewRepresentable {
    let anchor: MenuAnchor

    func makeNSView(context: Context) -> AnchorView {
        let v = AnchorView()
        anchor.view = v
        return v
    }

    func updateNSView(_ v: AnchorView, context: Context) {
        anchor.view = v
    }
}

// Nimmt keine Klicks an, liegt nur unter der Ansicht
private final class AnchorView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

// Durchsichtige Flaeche, die nur Rechtsklicks und Ctrl-Klicks annimmt; alles andere geht an die Ansicht
// darunter. Liegt dort ein Textfeld, bekommt es den Klick (Menue von macOS).
private struct RightClickCatcher: NSViewRepresentable {
    let hit: @MainActor (CGPoint, NSWindow?) -> Void

    func makeNSView(context: Context) -> CatcherView {
        let v = CatcherView()
        v.hit = hit
        return v
    }

    func updateNSView(_ v: CatcherView, context: Context) {
        v.hit = hit
    }

    final class CatcherView: NSView {
        var hit: (@MainActor (CGPoint, NSWindow?) -> Void)?
        private var probing = false

        override var isFlipped: Bool { true }

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard !probing, let e = NSApp.currentEvent else { return nil }
            let right = e.type == .rightMouseDown || e.type == .rightMouseUp
            let ctrl = (e.type == .leftMouseDown || e.type == .leftMouseUp) && e.modifierFlags.contains(.control)
            guard right || ctrl, let mine = super.hitTest(point) else { return nil }
            return overText(point) ? nil : mine
        }

        // Was laege ohne diese Flaeche an der Stelle? Ein Textfeld behaelt sein Menue.
        private func overText(_ point: NSPoint) -> Bool {
            guard let sup = superview, let root = window?.contentView else { return false }
            let inWindow = sup.convert(point, to: nil)
            let p = root.superview.map { $0.convert(inWindow, from: nil) } ?? inWindow
            probing = true
            let under = root.hitTest(p)
            probing = false
            var v = under
            while let x = v {
                if x is NSText || x is NSTextField { return true }
                v = x.superview
            }
            return false
        }

        override func rightMouseDown(with event: NSEvent) {
            show(event)
        }

        override func mouseDown(with event: NSEvent) {
            if event.modifierFlags.contains(.control) { show(event) }
        }

        private func show(_ event: NSEvent) {
            guard let w = window else { return }
            hit?(w.convertPoint(toScreen: event.locationInWindow), w)
        }
    }
}

// ---- Steuerung: Fenster, Tasten, Klicks ----

@MainActor
final class CtlMenu {
    static let shared = CtlMenu()

    private struct Level {
        let model: MenuModel
        let panel: NSPanel
        let card: CGRect        // Karte in Bildschirmkoordinaten
    }

    private enum Place {
        case mouse(CGPoint)
        case below(CGRect, right: Bool)
        case beside(row: CGRect, parent: CGRect)
        case choice(CGRect)     // Liste einer Auswahl unter ihrem Feld
    }

    private var levels: [Level] = []
    private weak var owner: NSWindow?
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    private var hoverWork: DispatchWorkItem?
    private var onClose: (() -> Void)?

    var isOpen: Bool { !levels.isEmpty }

    // An der Maus (Rechtsklick): Ecke der Karte 6 Punkte unter der Spitze (Menus.AtMouse)
    func open(_ entries: [MenuEntry], at point: CGPoint, in window: NSWindow?) {
        close()
        guard !entries.isEmpty else { return }
        begin(window)
        present(MenuModel(entries), .mouse(point))
    }

    // Unter einem Knopf: linksbuendig, in der rechten Haelfte des Fensters rechtsbuendig; passt es unten
    // nicht hin, darueber (Menus.Open)
    func open(_ entries: [MenuEntry], under anchor: MenuAnchor) {
        guard let v = anchor.view, let w = v.window else {
            open(entries, at: NSEvent.mouseLocation, in: NSApp.keyWindow)
            return
        }
        let r = w.convertToScreen(v.convert(v.bounds, to: nil))
        let right = r.midX > w.frame.midX
        close()
        guard !entries.isEmpty else { return }
        begin(w)
        present(MenuModel(entries), .below(r, right: right))
    }

    // Liste einer Auswahl (Choice) unter ihrem Feld: der gewaehlte Eintrag markiert, die Pfeiltasten beginnen dort.
    // picked bekommt den Index des gewaehlten Eintrags (nach dem Schliessen), closed kommt bei jedem Schliessen (Wahl,
    // Esc, Klick daneben, ein anderes Menue) und auch, wenn die Liste gar nicht aufgehen kann.
    func openChoice(_ labels: [String], selected: Int, under anchor: MenuAnchor,
                    picked: @escaping (Int) -> Void, closed: @escaping () -> Void) {
        guard let v = anchor.view, let w = v.window, !labels.isEmpty else {
            closed()
            return
        }
        let r = w.convertToScreen(v.convert(v.bounds, to: nil))
        close()
        var entries: [MenuEntry] = []
        for i in labels.indices {
            entries.append(.item(labels[i], run: { picked(i) }))
        }
        let m = MenuModel(entries, choice: ChoiceLook(width: r.width, selected: selected))
        m.hot = selected < entries.count ? selected : nil
        begin(w)
        onClose = closed
        present(m, .choice(r))
    }

    // Dieselbe Liste mit eigenen Eintraegen, auch Ueberschriften (ComboBoxItem ohne Auswahl, etwa "Archiv" in der
    // Projektwahl der Dateien); gewaehlt wird ueber die Aktion des Eintrags. Die Liste zeigt nur .item und .header.
    func openChoice(entries: [MenuEntry], selected: Int, under anchor: MenuAnchor, closed: @escaping () -> Void) {
        guard let v = anchor.view, let w = v.window, !entries.isEmpty else {
            closed()
            return
        }
        let r = w.convertToScreen(v.convert(v.bounds, to: nil))
        close()
        let m = MenuModel(entries, choice: ChoiceLook(width: r.width, selected: selected))
        m.hot = selected >= 0 && selected < entries.count && entries[selected].selectable ? selected : nil
        begin(w)
        onClose = closed
        present(m, .choice(r))
    }

    func close() {
        hoverWork?.cancel()
        hoverWork = nil
        let old = levels
        levels.removeAll()
        for l in old { l.panel.orderOut(nil) }
        for m in monitors { NSEvent.removeMonitor(m) }
        monitors.removeAll()
        let nc = NotificationCenter.default
        for o in observers { nc.removeObserver(o) }
        observers.removeAll()
        owner = nil
        // Erst danach freigeben: der Klick, der schliesst, laeuft noch in der Ansicht des Menues
        if !old.isEmpty { DispatchQueue.main.async { withExtendedLifetime(old) {} } }
        // Wer die Liste geoeffnet hat (Choice), erfaehrt es zuletzt
        let done = onClose
        onClose = nil
        done?()
    }

    // Eintrag gewaehlt: Menue zu, die Aktion erst danach (Dialoge, Fokus), wie Menus.OnClick
    func pick(_ m: MenuModel, _ i: Int, keyboard: Bool = false) {
        guard let depth = levels.firstIndex(where: { $0.model === m }), i < m.entries.count else { return }
        switch m.entries[i] {
        case .item(_, _, _, let enabled, _, _, _, let run):
            guard enabled else { return }
            close()
            DispatchQueue.main.async { run() }
        case .dot(let title, let hex, let checked, let keep, let run):
            if keep {
                // Bleibt offen (StaysOpenOnClick): nur der Haken wechselt
                m.entries[i] = .dot(title, hex: hex, checked: !checked, keepOpen: true, run: run)
                run()
            } else {
                close()
                DispatchQueue.main.async { run() }
            }
        case .counted(_, _, _, let run):
            close()
            DispatchQueue.main.async { run() }
        case .sub:
            openSub(depth, i, keyboard: keyboard)
        default:
            break
        }
    }

    // Farbe gewaehlt (Reihe der Farben)
    func choose(_ run: @escaping () -> Void) {
        close()
        DispatchQueue.main.async { run() }
    }

    // Maus ueber einem Eintrag: markieren, nach einem Augenblick das Untermenue oeffnen bzw. schliessen
    func hover(_ m: MenuModel, _ i: Int, _ on: Bool) {
        guard levels.contains(where: { $0.model === m }), i < m.entries.count else { return }
        if !on {
            if m.hot == i { m.hot = nil }
            return
        }
        guard m.entries[i].selectable else { return }
        m.hot = i
        hoverWork?.cancel()
        let w = DispatchWorkItem { [weak self, weak m] in
            MainActor.assumeIsolated {
                guard let self = self, let m = m else { return }
                self.settle(m, i)
            }
        }
        hoverWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: w)
    }

    private func settle(_ m: MenuModel, _ i: Int) {
        guard let depth = levels.firstIndex(where: { $0.model === m }), m.hot == i, i < m.entries.count else { return }
        if case .sub = m.entries[i] {
            if m.openSub != i { openSub(depth, i, keyboard: false) }
        } else if m.openSub != nil {
            closeDeeper(than: depth)
        }
    }

    // ---- Ablauf ----

    private func begin(_ w: NSWindow?) {
        owner = w
        let local = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .keyDown]) { [weak self] e in
            let eat = MainActor.assumeIsolated { () -> Bool in
                guard let self = self else { return false }
                return self.handle(e)
            }
            return eat ? nil : e
        }
        if let l = local { monitors.append(l) }
        // Klick in ein anderes Programm
        let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        })
        if let g = global { monitors.append(g) }
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        })
        // Nicht mehr beim Verlust des Fokus (didResignKey, bis 30.11.2026): ein Klick ins Menue konnte so das Menue
        // schliessen, bevor der Eintrag ankam. Klicks daneben, Cmd-Tasten und der Wechsel des Programms schliessen es.
        if let w = w {
            let names: [NSNotification.Name] = [NSWindow.willCloseNotification, NSWindow.didMoveNotification, NSWindow.didResizeNotification,
                                                NSWindow.didMiniaturizeNotification]
            for n in names {
                observers.append(nc.addObserver(forName: n, object: w, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.close() }
                })
            }
        }
    }

    // true: das Ereignis gehoert dem Menue (nicht weitergeben)
    private func handle(_ e: NSEvent) -> Bool {
        guard !levels.isEmpty else { return false }
        if e.type == .keyDown { return key(e) }
        // Klicks in eines der Menue-Fenster wertet MenuPanel selbst aus (Eintrag, Farbe, neben der Karte)
        if let w = e.window, levels.contains(where: { $0.panel === w }) { return false }
        let p = NSEvent.mouseLocation
        if levels.contains(where: { $0.card.contains(p) }) { return false }
        // Daneben: zu. Ein Rechtsklick (oder Ctrl-Klick) geht weiter und oeffnet dort sein Menue, Rollen ebenso.
        let pass = e.type == .rightMouseDown || e.type == .scrollWheel || (e.type == .leftMouseDown && e.modifierFlags.contains(.control))
        close()
        return !pass
    }

    private func key(_ e: NSEvent) -> Bool {
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if f.contains(.command) {
            close()
            return false
        }
        guard let top = levels.last else { return false }
        let m = top.model
        let depth = levels.count - 1
        switch e.keyCode {
        case 53:            // Esc: erst das Untermenue, dann alles
            if depth > 0 { closeDeeper(than: depth - 1) } else { close() }
        case 125:           // Pfeil nach unten
            step(m, 1)
        case 126:           // Pfeil nach oben
            step(m, -1)
        case 124:           // Pfeil nach rechts: Untermenue
            if let h = m.hot, case .sub = m.entries[h] { openSub(depth, h, keyboard: true) }
        case 123:           // Pfeil nach links: Untermenue zu
            if depth > 0 { closeDeeper(than: depth - 1) }
        case 36, 76, 49:    // Enter, Enter am Ziffernblock, Leertaste
            if let h = m.hot { pick(m, h, keyboard: true) }
        default:
            break
        }
        return true
    }

    // Naechster anwaehlbarer Eintrag, am Ende wieder von vorn; in der Liste einer Auswahl bleibt er am Ende stehen
    // (ComboBox)
    private func step(_ m: MenuModel, _ d: Int) {
        let n = m.entries.count
        guard n > 0 else { return }
        if m.choice != nil {
            var j = (m.hot ?? (d > 0 ? -1 : n)) + d
            while j >= 0 && j < n {
                if m.entries[j].selectable {
                    m.hot = j
                    return
                }
                j += d
            }
            return
        }
        var i = m.hot ?? (d > 0 ? -1 : n)
        for _ in 0..<n {
            i = ((i + d) % n + n) % n
            if m.entries[i].selectable {
                m.hot = i
                return
            }
        }
    }

    private func openSub(_ depth: Int, _ i: Int, keyboard: Bool) {
        guard depth < levels.count else { return }
        let parent = levels[depth]
        let m = parent.model
        guard i < m.entries.count, case .sub(_, let children, _) = m.entries[i], !children.isEmpty else { return }
        if m.openSub == i && levels.count > depth + 1 {
            let child = levels[depth + 1].model
            if keyboard && child.hot == nil { step(child, 1) }
            return
        }
        closeDeeper(than: depth)
        m.hot = i
        m.openSub = i
        let f = parent.panel.frame
        let row: CGRect
        if let r = m.rows[i] {
            // Zeile in der Ansicht (oben links) -> Bildschirm (unten links)
            row = CGRect(x: f.minX + r.minX, y: f.maxY - r.maxY, width: r.width, height: r.height)
        } else {
            row = CGRect(x: parent.card.minX, y: parent.card.maxY - 38, width: parent.card.width, height: 32)
        }
        let sub = MenuModel(children)
        present(sub, .beside(row: row, parent: parent.card))
        if keyboard { step(sub, 1) }
    }

    private func closeDeeper(than d: Int) {
        guard d >= 0, d < levels.count else { return }
        var gone: [NSPanel] = []
        while levels.count > d + 1 {
            let l = levels.removeLast()
            l.panel.orderOut(nil)
            gone.append(l.panel)
        }
        levels[d].model.openSub = nil
        if !gone.isEmpty { DispatchQueue.main.async { withExtendedLifetime(gone) {} } }
    }

    // Karte als eigenes Fenster: Groesse aus dem Inhalt, Platz fuer den Schatten rundum (14/6/14/26)
    private func present(_ m: MenuModel, _ place: Place) {
        let p = MenuPanel(contentRect: CGRect(x: 0, y: 0, width: 240, height: 100), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .popUpMenu
        p.hidesOnDeactivate = true
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary]
        let h = MenuHostView(rootView: MenuRoot(model: m))
        // Nur die eigene Groesse melden: ohne sie (sizingOptions leer, bis zum 01.12.2026) misst fittingSize 0 und die
        // Karte galt als 12 hoch; jeder Klick auf einen Eintrag lag dann "neben der Karte" und schloss nur das Menue
        h.sizingOptions = [.intrinsicContentSize]
        p.contentView = h
        h.layoutSubtreeIfNeeded()
        let fit = h.fittingSize
        // Eine Auswahl mindestens so breit wie ihr Feld (MinWidth der Liste in der Vorlage)
        let minW: CGFloat = m.choice.map { ceil($0.width) } ?? MenuGeo.minWidth
        let w = ceil(max(fit.width - MenuGeo.padH, minW))
        var ht = ceil(max(fit.height - MenuGeo.padV, 12))
        let a = area(near: center(of: place), screen: m.choice != nil)
        // Rand der Karte um die Liste: Menue 6 je Seite, Auswahl 3 im Rand von 1
        let chrome: CGFloat = m.choice != nil ? ChoiceGeo.chrome : 12
        let cap: CGFloat = m.choice != nil ? min(Raster.choiceMaxHeight + chrome, a.height) : a.height
        if ht > cap {
            // Laenger als das Fenster (die Auswahl als 320): rollen
            let inner = max(cap - chrome, 60)
            m.maxHeight = inner
            ht = inner + chrome
        }
        let card = frame(for: place, size: CGSize(width: w, height: ht), in: a)
        p.setFrame(CGRect(x: card.minX - MenuGeo.left, y: card.minY - MenuGeo.bottom, width: w + MenuGeo.padH, height: ht + MenuGeo.padV), display: false)
        // Klicks wertet das Fenster selbst aus: dafuer das Modell und die Karte in der Ansicht (oben links)
        p.model = m
        p.cardInView = CGRect(x: MenuGeo.left, y: MenuGeo.top, width: w, height: ht)
        p.orderFront(nil)
        levels.append(Level(model: m, panel: p, card: card))
        DispatchQueue.main.async { m.shown = true }
    }

    private func center(of place: Place) -> CGPoint {
        switch place {
        case .mouse(let p): return p
        case .below(let r, _): return CGPoint(x: r.midX, y: r.midY)
        case .beside(let row, _): return CGPoint(x: row.midX, y: row.midY)
        case .choice(let r): return CGPoint(x: r.midX, y: r.midY)
        }
    }

    // Wo das Menue stehen darf: im Fenster der App (und auf seinem Bildschirm), sonst auf dem Bildschirm. Die Liste
    // einer Auswahl darf wie das Popup der ComboBox ueber den Rand des Fensters hinaus (screen).
    private func area(near pt: CGPoint, screen whole: Bool = false) -> CGRect {
        let screen = owner?.screen ?? NSScreen.screens.first(where: { $0.frame.contains(pt) }) ?? NSScreen.main
        let vf = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1512, height: 944)
        var a = vf
        if !whole, let w = owner {
            let r = w.frame.intersection(vf)
            if !r.isNull && r.width >= 240 && r.height >= 160 { a = r }
        }
        return a.insetBy(dx: 6, dy: 6)
    }

    // Karte in Bildschirmkoordinaten (y nach oben); top ist die obere Kante
    private func frame(for place: Place, size s: CGSize, in a: CGRect) -> CGRect {
        var x: CGFloat
        var top: CGFloat
        switch place {
        case .mouse(let p):
            x = p.x
            if x + s.width > a.maxX { x = p.x - s.width }
            top = p.y - MenuGeo.gap
            if top - s.height < a.minY { top = p.y + MenuGeo.gap + s.height }
        case .below(let r, let right):
            x = right ? r.maxX - s.width : r.minX
            top = r.minY - MenuGeo.gap
            if top - s.height < a.minY { top = r.maxY + MenuGeo.gap + s.height }
        case .beside(let row, let parent):
            // Erster Eintrag auf der Hoehe der Zeile (Rand 6 der Karte), rechts daneben, sonst links
            x = parent.maxX + 4
            if x + s.width > a.maxX { x = parent.minX - 4 - s.width }
            top = row.maxY + 6
        case .choice(let r):
            // Popup Bottom: 4 unter dem Feld, die Liste 8 eingerueckt; passt sie unten nicht hin, darueber
            x = r.minX + Raster.choiceInset
            top = r.minY - Raster.choiceGap
            if top - s.height < a.minY { top = r.maxY + Raster.choiceGap + s.height }
        }
        x = min(max(x, a.minX), a.maxX - s.width)
        top = min(max(top, a.minY + s.height), a.maxY)
        return CGRect(x: x.rounded(), y: (top - s.height).rounded(), width: s.width, height: s.height)
    }
}

// Masse wie Theme.xaml: Rand um die Karte fuer den Schatten (14/6/14/26), Abstand zum Anker 6
private enum MenuGeo {
    static let left: CGFloat = 14
    static let top: CGFloat = 6
    static let right: CGFloat = 14
    static let bottom: CGFloat = 26
    static let padH: CGFloat = 28
    static let padV: CGFloat = 32
    static let gap: CGFloat = 6
    static let minWidth: CGFloat = 210
    static let maxWidth: CGFloat = 300
}

// Liste einer Auswahl wie Theme.xaml (ComboBox): Radius 8, oben und unten 3 im Rand von 1, Schatten nach unten
// (DropShadowEffect 18 weich, 6 tief, 0,5)
private enum ChoiceGeo {
    static let radius: CGFloat = 8
    static let padV: CGFloat = 3
    static let chrome: CGFloat = (ChoiceGeo.padV + 1) * 2
    static let shadowRadius: CGFloat = 9
    static let shadowY: CGFloat = 6
    static let shadowOpacity = 0.5
}

// Eine Auswahl statt eines Menues: Breite ihres Felds, gewaehlter Eintrag
struct ChoiceLook {
    let width: CGFloat
    let selected: Int
}

// Zustand eines offenen Menues (je Ebene eins): markierter Eintrag, offenes Untermenue, Einblendung
@Observable
@MainActor
final class MenuModel {
    var entries: [MenuEntry]
    let choice: ChoiceLook?
    var hot: Int?
    var openSub: Int?
    var shown = false
    var maxHeight: CGFloat?
    @ObservationIgnored var rows: [Int: CGRect] = [:]   // Zeilen in der Ansicht, fuer Untermenues und Klicks (MenuPanel)
    @ObservationIgnored var swatches: [String: CGRect] = [:]   // Farben der Farbreihe in der Ansicht, fuer Klicks

    init(_ entries: [MenuEntry], choice: ChoiceLook? = nil) {
        self.entries = entries
        self.choice = choice
    }
}

// Fenster des Menues: wird nie Hauptfenster und nimmt keinen Fokus (die Tasten holt CtlMenu). Klicks wertet es selbst
// aus, bevor sie bei SwiftUI ankommen (seit dem 30.11.2026); das ist der eine Weg fuer Klicks (seit dem 01.12.2026, der
// Monitor von CtlMenu und die Tipp-Geste der Zeilen sind wieder weg). Er haengt an cardInView und MenuModel.rows: stimmt
// die Groesse der Karte nicht (present), geht das Menue zu, ohne die Aktion auszufuehren. Gedrueckt und
// auf einem Eintrag losgelassen: CtlMenu.pick (Untermenue oeffnen, Haken umschalten, Aktion), auf einer Farbe: choose,
// neben der Karte (Schatten): zu. Alles andere (Rollen, Darueberfahren) bekommt SwiftUI wie bisher.
private final class MenuPanel: NSPanel {
    weak var model: MenuModel?
    var cardInView = CGRect.zero      // Karte in der Ansicht, oben links wie die Zeilen in MenuModel.rows
    private var pressed = false

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    private enum Target {
        case row(Int)
        case color(String, (String) -> Void)
    }

    override func sendEvent(_ event: NSEvent) {
        guard let m = model else {
            super.sendEvent(event)
            return
        }
        switch event.type {
        case .leftMouseDown:
            let pt = viewPoint(event)
            if !cardInView.contains(pt) {
                CtlMenu.shared.close()
                return
            }
            if target(m, pt) != nil {
                pressed = true
                return
            }
        case .leftMouseDragged:
            if pressed { return }
        case .leftMouseUp:
            if pressed {
                pressed = false
                switch target(m, viewPoint(event)) {
                case .row(let i)?:
                    CtlMenu.shared.pick(m, i)
                case .color(let hex, let pick)?:
                    CtlMenu.shared.choose { pick(hex) }
                case nil:
                    break
                }
                return
            }
        default:
            break
        }
        super.sendEvent(event)
    }

    // Stelle im Fenster (unten links) als Stelle in der Ansicht (oben links)
    private func viewPoint(_ e: NSEvent) -> CGPoint {
        let p = e.locationInWindow
        return CGPoint(x: p.x, y: frame.height - p.y)
    }

    // Anwaehlbarer Eintrag oder Farbe unter der Stelle; ausserhalb der Karte nichts (gerollte Zeilen)
    private func target(_ m: MenuModel, _ pt: CGPoint) -> Target? {
        guard cardInView.contains(pt) else { return nil }
        for (i, r) in m.rows where i < m.entries.count && m.entries[i].selectable && r.contains(pt) {
            return .row(i)
        }
        for (hex, r) in m.swatches where r.contains(pt) {
            for e in m.entries {
                if case .colors(_, let pick) = e { return .color(hex, pick) }
            }
        }
        return nil
    }
}

// Reagiert gleich auf den ersten Klick
private final class MenuHostView: NSHostingView<MenuRoot> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

// ---- Ansicht ----

private struct MenuRoot: View {
    let model: MenuModel

    var body: some View {
        Group {
            if let look = model.choice {
                ChoiceCard(model: model, look: look)
            } else {
                MenuCard(model: model)
            }
        }
        .padding(EdgeInsets(top: MenuGeo.top, leading: MenuGeo.left, bottom: MenuGeo.bottom, trailing: MenuGeo.right))
        .coordinateSpace(.named("ctlmenu"))
        .environment(\.colorScheme, .dark)
    }
}

// Liste einer Auswahl (ComboBox in Theme.xaml): Flaeche Flyout mit feinem Rand, mindestens so breit wie das Feld; ist
// sie hoeher als 320, rollt sie und zeigt den gewaehlten Eintrag, die Pfeiltasten ziehen die Liste mit. Blendet in
// 0,14 s ein und gleitet dabei 6 Punkte von oben in 0,22 s (weich); zu geht sie ohne Bewegung.
private struct ChoiceCard: View {
    let model: MenuModel
    let look: ChoiceLook

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: ChoiceGeo.radius, style: .continuous)
        list
            .padding(.vertical, ChoiceGeo.padV + 1)
            .padding(.horizontal, 1)
            .frame(minWidth: look.width, alignment: .leading)
            .background(shape.fill(Theme.flyout).shadow(color: Color.black.opacity(ChoiceGeo.shadowOpacity),
                                                         radius: ChoiceGeo.shadowRadius, x: 0, y: ChoiceGeo.shadowY))
            .overlay(shape.strokeBorder(Theme.flyoutStroke, lineWidth: 1))
            .offset(y: model.shown ? 0 : -Raster.choiceDy)
            .animation(.out(Raster.choiceSlide), value: model.shown)
            .opacity(model.shown ? 1 : 0)
            .animation(.linear(duration: Raster.choiceFade), value: model.shown)
    }

    @ViewBuilder
    private var list: some View {
        if let h = model.maxHeight {
            ScrollViewReader { proxy in
                ScrollView(.vertical) { rows }
                    .scrollIndicators(.automatic)
                    .frame(height: h)
                    .onAppear {
                        let sel = look.selected
                        DispatchQueue.main.async { proxy.scrollTo(sel, anchor: .center) }
                    }
                    .onChange(of: model.hot) { _, hot in
                        if let i = hot { proxy.scrollTo(i) }
                    }
            }
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.entries.indices, id: \.self) { i in
                ChoiceRowView(model: model, index: i, selected: i == look.selected)
                    .id(i)
            }
        }
    }
}

// Eintrag der Liste (ComboBoxItem): 4 seitlich und 1 oben und unten vom Rand, Innenabstand 12/6/12/7, Radius 6; unter
// der Maus oder den Pfeiltasten hell (SubtleHover), der gewaehlte blass blau (AccentFaint) mit Strich links (3 x 14)
private struct ChoiceRowView: View {
    let model: MenuModel
    let index: Int
    let selected: Bool

    private var title: String {
        if case .item(let t, _, _, _, _, _, _, _) = model.entries[index] { return t }
        return ""
    }

    // Ueberschrift einer Gruppe (nicht waehlbar) wie im Menue, sonst ein Eintrag
    var body: some View {
        switch model.entries[index] {
        case .header(let t):
            Text(t.uppercased())
                .font(.lex(11, .semibold))
                .foregroundStyle(Theme.dim)
                .lineLimit(1)
                .padding(EdgeInsets(top: 6, leading: 12, bottom: 3, trailing: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
        default:
            row
        }
    }

    private var row: some View {
        let lit = model.hot == index
        let fill: Color = selected ? Theme.accentFaint : (lit ? Theme.subtleHover : Color.clear)
        return Text(title)
            .font(.lex(13))
            .foregroundStyle(Theme.fg)
            .lineLimit(1)
            .padding(EdgeInsets(top: 6, leading: 12, bottom: 7, trailing: 12))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(fill))
            .overlay(alignment: .leading) {
                if selected {
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous).fill(Theme.accent).frame(width: 3, height: 14)
                }
            }
            .modifier(MenuRowEvents(model: model, index: index))
            .pointerStyle(.link)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
    }
}

private struct MenuCard: View {
    let model: MenuModel

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        list
            .padding(6)
            .frame(minWidth: MenuGeo.minWidth, maxWidth: MenuGeo.maxWidth, alignment: .leading)
            .background(shape.fill(Theme.flyout).shadow(color: Color.black.opacity(0.45), radius: 15, x: 0, y: 10))
            .overlay(shape.strokeBorder(Theme.flyoutStroke, lineWidth: 1))
            .scaleEffect(model.shown ? 1 : 0.97, anchor: .topLeading)
            .offset(y: model.shown ? 0 : -4)
            .animation(.quintOut(0.18), value: model.shown)
            .opacity(model.shown ? 1 : 0)
            .animation(.out(0.14), value: model.shown)
    }

    @ViewBuilder
    private var list: some View {
        if let h = model.maxHeight {
            ScrollView(.vertical) { rows }
                .scrollIndicators(.automatic)
                .frame(height: h)
        } else {
            rows
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.entries.indices, id: \.self) { i in
                MenuEntryView(model: model, index: i)
            }
        }
    }
}

private struct MenuEntryView: View {
    let model: MenuModel
    let index: Int

    var body: some View {
        switch model.entries[index] {
        case .item(let title, let icon, let checked, let enabled, let danger, let key, let tip, _):
            MenuRowLook(title: title, icon: icon, checked: checked, enabled: enabled, danger: danger, key: key, arrow: false,
                        lit: enabled && model.hot == index)
                .tip(tip)
                .modifier(MenuRowEvents(model: model, index: index))
        case .sub(let title, let children, let icon):
            MenuRowLook(title: title, icon: icon, checked: false, enabled: !children.isEmpty, danger: false, key: "", arrow: true,
                        lit: !children.isEmpty && (model.hot == index || model.openSub == index))
                .modifier(MenuRowEvents(model: model, index: index))
        case .dot(let title, let hex, let checked, _, _):
            MenuRowLook(title: title, icon: nil, checked: checked, enabled: true, danger: false, key: "", arrow: false,
                        lit: model.hot == index, dot: Color(hexString: hex))
                .modifier(MenuRowEvents(model: model, index: index))
        case .counted(let title, let count, let checked, _):
            MenuRowLook(title: title, icon: nil, checked: checked, enabled: true, danger: false, key: "", arrow: false,
                        lit: model.hot == index, count: count)
                .modifier(MenuRowEvents(model: model, index: index))
        case .header(let t):
            Text(t.uppercased())
                .font(.lex(11, .semibold))
                .foregroundStyle(Theme.dim)
                .lineLimit(1)
                .padding(EdgeInsets(top: 6, leading: 10, bottom: 3, trailing: 10))
                .frame(maxWidth: .infinity, alignment: .leading)
        case .separator:
            Rectangle()
                .fill(Theme.divider)
                .frame(height: 1)
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
        case .colors(let current, _):
            MenuColorRow(model: model, current: current)
                .frame(width: 182, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
        }
    }
}

// Farbreihe im Menue: aussehen wie ColorRow, die Lage jeder Farbe merkt sich das Menue; den Klick wertet MenuPanel aus
private struct MenuColorRow: View {
    let model: MenuModel
    let current: String

    var body: some View {
        let m = model
        Flow(spacing: 4) {
            ForEach(Palette.hex.indices, id: \.self) { i in
                let hex = Palette.hex[i]
                let on = hex.caseInsensitiveCompare(current) == .orderedSame
                Circle()
                    .fill(Color(hexString: hex))
                    .frame(width: 18, height: 18)
                    .padding(2)
                    .overlay(Circle().strokeBorder(on ? Theme.fg : Color.clear, lineWidth: 2))
                    .contentShape(Circle())
                    .pointerStyle(.link)
                    .help(Palette.names[i])
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .named("ctlmenu"))
                    } action: { r in
                        MainActor.assumeIsolated { m.swatches[hex] = r }
                    }
            }
        }
        .frame(maxWidth: 230)
    }
}

// Maus und Lage einer Zeile (fuer das Untermenue daneben und fuer Klicks, die MenuPanel auswertet)
private struct MenuRowEvents: ViewModifier {
    let model: MenuModel
    let index: Int

    func body(content: Content) -> some View {
        let m = model, i = index
        return content
            .contentShape(Rectangle())
            .onHover { on in
                MainActor.assumeIsolated { CtlMenu.shared.hover(m, i, on) }
            }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .named("ctlmenu"))
            } action: { r in
                MainActor.assumeIsolated { m.rows[i] = r }
            }
    }
}

// Aussehen eines Eintrags (MenuItem in Theme.xaml)
private struct MenuRowLook: View {
    let title: String
    let icon: Ic?
    let checked: Bool
    let enabled: Bool
    let danger: Bool
    let key: String
    let arrow: Bool
    let lit: Bool
    // Punkt in einer Farbe statt Symbol (10 gross, in der Spalte der Symbole)
    var dot: Color? = nil
    // Gedaempfte Zahl rechts vom Text (Filter der Serverboerse: 12, Dim, 18 Abstand)
    var count: String = ""

    private var textColor: Color {
        if !enabled { return Theme.dim }
        if danger { return Theme.danger }
        if checked { return Theme.accentText }
        return Theme.fg
    }

    private var iconColor: Color {
        if !enabled { return Theme.disabled }
        if danger { return Theme.danger }
        return Theme.muted
    }

    var body: some View {
        HStack(spacing: 0) {
            if let ic = icon {
                Icon(ic, size: 15)
                    .foregroundStyle(iconColor)
                    .frame(width: 15)
                    .padding(.trailing, 10)
            } else if let c = dot {
                Circle()
                    .fill(c)
                    .frame(width: 10, height: 10)
                    .frame(width: 15)
                    .padding(.trailing, 10)
            }
            Text(title)
                .font(.lex(13))
                .foregroundStyle(textColor)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            if !count.isEmpty {
                Text(count)
                    .font(.lex(12))
                    .foregroundStyle(Theme.dim)
                    .monospacedDigit()
                    .lineLimit(1)
                    .padding(.leading, 18)
            }
            if checked {
                Icon(.check, size: 15).foregroundStyle(Theme.accentText).padding(.leading, 16)
            } else if arrow {
                Icon(.chevronRight, size: 13).foregroundStyle(Theme.muted).padding(.leading, 16)
            } else if !key.isEmpty {
                KeyCap(text: key).padding(.leading, 16)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(lit ? Theme.subtleHover : Color.clear))
    }
}

// Tastenhinweis als kleine Taste (Rand 1, unten 2)
private struct KeyCap: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.lex(11, .medium))
            .foregroundStyle(Theme.muted)
            .lineLimit(1)
            .padding(.horizontal, 5)
            .frame(minWidth: 20, minHeight: 20, maxHeight: 20)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Theme.controlStroke)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.control)
                            .padding(EdgeInsets(top: 1, leading: 1, bottom: 2, trailing: 1))
                    )
            )
    }
}

private extension View {
    @ViewBuilder
    func tip(_ text: String) -> some View {
        if text.isEmpty { self } else { help(text) }
    }
}

// Die Farben der Palette als Reihe; die gewaehlte mit Ring (W.Colors)
struct ColorRow: View {
    let current: String
    let pick: (String) -> Void

    var body: some View {
        Flow(spacing: 4) {
            ForEach(Palette.hex.indices, id: \.self) { i in
                let hex = Palette.hex[i]
                let on = hex.caseInsensitiveCompare(current) == .orderedSame
                Circle()
                    .fill(Color(hexString: hex))
                    .frame(width: 18, height: 18)
                    .padding(2)
                    .overlay(Circle().strokeBorder(on ? Theme.fg : Color.clear, lineWidth: 2))
                    .contentShape(Circle())
                    .onTapGesture { pick(hex) }
                    .help(Palette.names[i])
            }
        }
        .frame(maxWidth: 230)
    }
}

// ---- Rueckfragen (W.Ask, W.Prompt in Control) als Modal ueber der Seite ----

struct Confirm: Identifiable {
    let id = UUID()
    let title: String
    let text: String
    var confirm = "Löschen"
    var danger = true
    let run: () -> Void
}

struct ConfirmModal: View {
    let c: Confirm
    let close: () -> Void

    var body: some View {
        ModalCard(title: c.title, width: 460, close: close) {
            Text(c.text)
                .font(.lex(13))
                .foregroundStyle(Theme.muted)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        } footer: {
            Button("Abbrechen", action: close).buttonStyle(.ctl)
            Button(c.confirm) {
                close()
                c.run()
            }
            .buttonStyle(.ctl(c.danger ? .danger : .primary))
            .keyboardShortcut(.defaultAction)
        }
        .onExitCommand(perform: close)
    }
}

struct PromptModal: View {
    let ask: AskText
    let close: () -> Void
    @State private var text = ""

    var body: some View {
        ModalCard(title: ask.title, width: 460, close: close) {
            VStack(alignment: .leading, spacing: 6) {
                if !ask.label.isEmpty {
                    Text(ask.label).font(.lex(12.5)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                }
                Field("", text: $text, width: nil) { ok() }
            }
        } footer: {
            Button("Abbrechen", action: close).buttonStyle(.ctl)
            Button { ok() } label: { BtnLabel(ask.ok, .check) }
                .buttonStyle(.ctl(.primary))
        }
        .onAppear { text = ask.initial }
        .onExitCommand(perform: close)
    }

    private func ok() {
        close()
        ask.run(text.trimmed)
    }
}
