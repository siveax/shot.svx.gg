import AppKit
import SwiftUI

// Bereichsauswahl wie RegionOverlay.cs in Control: ueber jedem Bildschirm ein Fenster mit dem eingefrorenen
// Standbild, abgedunkelt; das Fenster unter der Maus ist hell hervorgehoben (Klick nimmt es auf), Ziehen
// zieht einen Bereich auf (Umschalt: Quadrat, Kanten rasten auf Wunsch ein, Wahl haelt das an), Scrollen
// wechselt zwischen Fenster und Bildschirm, Leertaste nimmt den Bildschirm, C kopiert die Farbe unter der
// Maus, M blendet den Mauszeiger aus dem Moment der Aufnahme ein und aus, Pfeiltasten schieben den Zeiger,
// Esc oder Rechtsklick bricht ab. Lupe mit Farbwert und Groesse in Pixeln wie dort (Lupe und Farbe immer ohne
// den Mauszeiger); der Hinweis oben im Glas von macOS. Ein Bereich bleibt auf dem Bildschirm, auf dem er
// beginnt (die Bildschirme koennen verschieden aufloesen).

struct OverlayResult {
    var rect: CGRect = .zero        // Cocoa-Koordinaten in Punkten
    var shot: ScreenShot?
    var window: ShotWindow?         // Klick auf ein Fenster
    var color: String?              // C: Farbe statt Bild
    var cursor = false              // Mauszeiger war eingeblendet: er kommt mit aufs Bild
}

@MainActor
final class RegionOverlay: NSObject, NSWindowDelegate {
    static var current: RegionOverlay?

    let shots: [ScreenShot]
    private let wins: [ShotWindow]
    let detect: Bool
    private let snapEdges: Bool
    let magnifier: Bool
    private let done: (OverlayResult?) -> Void
    private var panels: [OverlayPanel] = []

    // Zustand in Cocoa-Koordinaten (Punkte, Ursprung unten links des Hauptbildschirms)
    private(set) var cursor = CGPoint.zero
    private(set) var down = false
    private(set) var dragging = false
    private var finished = false
    private var activated = false
    private var downAt = CGPoint.zero
    private var anchor = CGPoint.zero
    private(set) var sel = CGRect.zero
    private var dragShot: ScreenShot?
    private(set) var hover = CGRect.zero
    private(set) var hoverTitle = ""
    private var hoverWindow: ShotWindow?
    private var chain: [(rect: CGRect, title: String, window: ShotWindow?)] = []
    private var chainTop: CGWindowID?
    private var level = 0
    private var scrollSum: CGFloat = 0
    private var snapRects: [CGRect] = []
    // Das Programm, das vor der Auswahl vorne war (bekommt danach den Vorrang zurueck)
    private var prevApp: NSRunningApplication?
    private var activeObserver: NSObjectProtocol?
    // Bleibt die App nach diesem Ergebnis vorne (der Editor geht auf)?
    var keepFront: ((OverlayResult) -> Bool)?
    // Mauszeiger aus dem Moment des Schnappschusses zu sehen (Einstellung "Mauszeiger im Bild", Taste M)
    private(set) var cursorShown: Bool
    // M hat umgeschaltet: die Wahl gilt auch fuer die naechsten Aufnahmen
    var cursorChanged: ((Bool) -> Void)?

    init(shots: [ScreenShot], windows: [ShotWindow], detect: Bool, snapEdges: Bool, magnifier: Bool, cursor: Bool, done: @escaping (OverlayResult?) -> Void) {
        self.shots = shots
        wins = windows
        self.detect = detect
        self.snapEdges = snapEdges
        self.magnifier = magnifier
        cursorShown = cursor
        self.done = done
        super.init()
    }

    func show() {
        RegionOverlay.current = self
        for s in shots {
            let p = OverlayPanel(shot: s, overlay: self)
            p.delegate = self
            panels.append(p)
        }
        cursor = NSEvent.mouseLocation
        updateHover()
        // Den Zeiger bestimmt nur das Programm, das vorne ist: war es ein anderes, blieb oft dessen Pfeil statt des
        // Fadenkreuzes. Darum fuer die Auswahl nach vorne, danach zurueck (finish).
        let front = NSWorkspace.shared.frontmostApplication
        prevApp = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier ? nil : front
        activeObserver = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.focusPanel() }
        }
        NSApp.activate()
        for p in panels { p.orderFrontRegardless() }
        focusPanel()
        redraw()
    }

    // Das Fenster unter der Maus bekommt die Tasten, der Zeiger wird zum Fadenkreuz
    private func focusPanel() {
        guard !finished else { return }
        let key = panels.first { NSMouseInRect(cursor, $0.frame, false) } ?? panels.first
        key?.makeKey()
        if let k = key { k.makeFirstResponder(k.canvas.drawing) }
        NSCursor.crosshair.set()
    }

    // ---- Abfragen fuer das Zeichnen ----

    func shot(at p: CGPoint) -> ScreenShot? {
        shots.first { NSMouseInRect(p, $0.frame, false) }
    }

    // Hell gezeigt: beim Ziehen die Auswahl, sonst das Element unter der Maus
    var bright: CGRect {
        if dragging { return sel }
        if down { return .zero }
        return hover
    }

    // Groesse in Pixeln (des Bildschirms, auf dem der Bereich liegt) und Titel
    func label() -> (size: String, title: String)? {
        let b = bright
        guard b.width > 0, b.height > 0 else { return nil }
        let s = (dragging ? dragShot : nil) ?? shot(at: CGPoint(x: b.minX + 1, y: b.maxY - 1)) ?? shot(at: cursor)
        let scale = s?.scale ?? 1
        var title = ""
        if !dragging && !hoverTitle.isEmpty { title = hoverTitle.count > 60 ? String(hoverTitle.prefix(57)) + "..." : hoverTitle }
        return ("\(Int((b.width * scale).rounded())) x \(Int((b.height * scale).rounded()))", title)
    }

    // ---- Zustand ----

    private func updateHover() {
        guard let s = shot(at: cursor) else {
            hover = .zero
            hoverTitle = ""
            hoverWindow = nil
            return
        }
        var c: [(rect: CGRect, title: String, window: ShotWindow?)] = []
        if detect, let w = wins.first(where: { NSMouseInRect(cursor, $0.frame, false) }) {
            c.append((w.frame, w.label, w))
        }
        c.append((s.frame, "Bildschirm", nil))
        let top = c.first?.window?.id
        if top != chainTop {
            level = 0
            chainTop = top
        }
        chain = c
        level = max(0, min(level, chain.count - 1))
        let e = chain[level]
        hover = e.rect
        hoverTitle = level == 0 ? e.title : ""
        hoverWindow = e.window
    }

    private func buildSnapRects() {
        snapRects = shots.map { $0.frame }
        if snapEdges { snapRects += wins.map { $0.frame } }
    }

    // Kanten einrasten nur, wenn eingeschaltet: sonst springt die Auswahl nahe am Dock oder an einem Fenster
    // ungewollt an dessen Rand. Wahl haelt es an.
    private func snap(_ p: CGPoint) -> CGPoint {
        if !snapEdges || NSEvent.modifierFlags.contains(.option) { return p }
        let t: CGFloat = 8
        var bestX = t + 1, bestY = t + 1
        var sx = p.x, sy = p.y
        for r in snapRects {
            if p.y >= r.minY - t && p.y <= r.maxY + t {
                for x in [r.minX, r.maxX] where abs(p.x - x) < bestX {
                    bestX = abs(p.x - x)
                    sx = x
                }
            }
            if p.x >= r.minX - t && p.x <= r.maxX + t {
                for y in [r.minY, r.maxY] where abs(p.y - y) < bestY {
                    bestY = abs(p.y - y)
                    sy = y
                }
            }
        }
        return CGPoint(x: sx, y: sy)
    }

    private func updateSelection() {
        let p = snap(cursor)
        var x1 = min(anchor.x, p.x), y1 = min(anchor.y, p.y)
        var x2 = max(anchor.x, p.x), y2 = max(anchor.y, p.y)
        if NSEvent.modifierFlags.contains(.shift) {
            let side = max(x2 - x1, y2 - y1)
            if p.x < anchor.x { x1 = anchor.x - side } else { x2 = anchor.x + side }
            if p.y < anchor.y { y1 = anchor.y - side } else { y2 = anchor.y + side }
        }
        var r = CGRect(x: x1, y: y1, width: x2 - x1, height: y2 - y1)
        if let s = dragShot {
            r = r.intersection(s.frame)
            // Auf ganze Pixel des Bildschirms
            let k = s.scale
            let l = (r.minX * k).rounded() / k, rr = (r.maxX * k).rounded() / k
            let b = (r.minY * k).rounded() / k, t = (r.maxY * k).rounded() / k
            r = r.isNull ? .zero : CGRect(x: l, y: b, width: max(0, rr - l), height: max(0, t - b))
        }
        sel = r
    }

    func redraw() {
        for p in panels { p.canvas.refresh() }
    }

    // ---- Eingabe (von den Fenstern) ----

    func mouseMoved() {
        guard !finished else { return }
        cursor = NSEvent.mouseLocation
        if down && !dragging && (abs(cursor.x - downAt.x) > 3 || abs(cursor.y - downAt.y) > 3) { dragging = true }
        if dragging { updateSelection() } else if !down { updateHover() }
        redraw()
    }

    func mouseDown() {
        guard !finished else { return }
        cursor = NSEvent.mouseLocation
        down = true
        downAt = cursor
        dragShot = shot(at: cursor)
        buildSnapRects()
        anchor = snap(cursor)
    }

    func mouseUp() {
        guard down, !finished else { return }
        down = false
        if dragging {
            dragging = false
            updateSelection()
            let k = dragShot?.scale ?? 1
            if sel.width * k >= 2 && sel.height * k >= 2 {
                finish(OverlayResult(rect: sel, shot: dragShot))
                return
            }
            sel = .zero
            updateHover()
            redraw()
            return
        }
        finishHover()
    }

    func rightMouseDown() {
        if dragging || down {
            down = false
            dragging = false
            sel = .zero
            updateHover()
            redraw()
        } else {
            finish(nil)
        }
    }

    // Mausrad: eine Stufe je Raste; Trackpad: alle 24 Punkte eine Stufe
    func scroll(_ e: NSEvent) {
        guard !down, chain.count > 1 else { return }
        var step = 0
        if e.hasPreciseScrollingDeltas {
            scrollSum += e.scrollingDeltaY
            if abs(scrollSum) >= 24 {
                step = scrollSum > 0 ? -1 : 1
                scrollSum = 0
            }
        } else if e.scrollingDeltaY != 0 {
            step = e.scrollingDeltaY > 0 ? -1 : 1
        }
        guard step != 0 else { return }
        level = max(0, min(level + step, chain.count - 1))
        updateHover()
        redraw()
    }

    func key(_ e: NSEvent) {
        guard !finished else { return }
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if f.contains(.command) || f.contains(.control) { return }
        switch Int(e.keyCode) {
        case 53:    // Esc
            finish(nil)
        case 49:    // Leertaste: ganzer Bildschirm
            if let s = shot(at: cursor) { finish(OverlayResult(rect: s.frame, shot: s)) }
        case 36, 76:
            finishHover()
        case 123, 124, 125, 126:
            let step: CGFloat = f.contains(.shift) ? 10 : 1
            var p = cursor
            switch Int(e.keyCode) {
            case 123: p.x -= step
            case 124: p.x += step
            case 125: p.y -= step
            default: p.y += step
            }
            let h = NSScreen.screens.first?.frame.height ?? 0
            CGWarpMouseCursorPosition(CGPoint(x: p.x, y: h - p.y))
            CGAssociateMouseAndMouseCursorPosition(1)
            mouseMoved()
        default:
            let ch = (e.charactersIgnoringModifiers ?? "").lowercased()
            if ch == "c", let s = shot(at: cursor) {
                // Farbe aus dem Standbild ohne Mauszeiger
                let px = s.pixel(cursor)
                finish(OverlayResult(color: ShotFiles.hex(s.image, x: px.x, y: px.y)))
            } else if ch == "m" && !f.contains(.option) {
                toggleCursor()
            }
        }
    }

    // Mauszeiger ein- oder ausblenden; die Wahl gilt auch fuer die naechsten Aufnahmen (Einstellung
    // "Mauszeiger im Bild"). Was zu sehen ist, kommt aufs Bild.
    private func toggleCursor() {
        cursorShown.toggle()
        cursorChanged?(cursorShown)
        for p in panels { p.canvas.showImage() }
    }

    private func finishHover() {
        guard !hover.isEmpty, let s = shot(at: cursor) else { return }
        finish(OverlayResult(rect: hover.intersection(s.frame), shot: s, window: hoverWindow))
    }

    private func finish(_ result: OverlayResult?) {
        guard !finished else { return }
        finished = true
        var r = result
        r?.cursor = cursorShown
        for p in panels {
            p.delegate = nil
            p.orderOut(nil)
            p.close()
        }
        panels.removeAll()
        if let o = activeObserver {
            NotificationCenter.default.removeObserver(o)
            activeObserver = nil
        }
        if RegionOverlay.current === self { RegionOverlay.current = nil }
        NSCursor.arrow.set()
        let prev = prevApp
        prevApp = nil
        done(r)
        // Dem Programm davor den Vorrang zurueckgeben, ausser es geht danach im Editor weiter
        let stays = r.map { keepFront?($0) ?? false } ?? false
        if let p = prev, !p.isTerminated, NSApp.isActive, !stays {
            p.activate(options: [])
        }
    }

    // ---- Fokus: an ein anderes Programm verloren (Befehl+Tab): abbrechen statt im Weg zu stehen ----

    func windowDidBecomeKey(_ notification: Notification) {
        activated = true
    }

    func windowDidResignKey(_ notification: Notification) {
        guard activated else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, !self.finished else { return }
            if self.panels.contains(where: { $0.isKeyWindow }) { return }
            // Ein eigenes Fenster hat die Tasten genommen (die App kam gerade nach vorn): zurueck zur Auswahl
            if NSApp.isActive, let k = NSApp.keyWindow, !(k is OverlayPanel) {
                self.focusPanel()
                return
            }
            self.finish(nil)
        }
    }
}

// Ein Bildschirm der Auswahl: randlos ueber allem, ohne das Programm nach vorne zu holen
final class OverlayPanel: NSPanel {
    let canvas: OverlayCanvas

    init(shot: ScreenShot, overlay: RegionOverlay) {
        canvas = OverlayCanvas(shot: shot, overlay: overlay)
        super.init(contentRect: shot.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .screenSaver
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        acceptsMouseMovedEvents = true
        becomesKeyOnlyIfNeeded = false
        isMovable = false
        contentView = canvas
        setFrame(shot.frame, display: false)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// Inhalt eines Bildschirms: unten das Standbild (als Inhalt der Ebene, gestochen scharf), darueber die
// Zeichnung (Abdunkeln, Rahmen, Groesse, Lupe), oben der Hinweis
final class OverlayCanvas: NSView {
    let shot: ScreenShot
    let drawing: OverlayDrawing
    private let hint: PassThroughHost<OverlayHint>

    init(shot: ScreenShot, overlay: RegionOverlay) {
        self.shot = shot
        drawing = OverlayDrawing(shot: shot, overlay: overlay)
        hint = PassThroughHost(rootView: OverlayHint(detect: overlay.detect))
        super.init(frame: CGRect(origin: .zero, size: shot.frame.size))
        wantsLayer = true
        layer?.contents = shown
        layer?.contentsGravity = .resize
        layer?.magnificationFilter = .nearest
        drawing.frame = bounds
        drawing.autoresizingMask = [.width, .height]
        addSubview(drawing)
        addSubview(hint)
        placeHint()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht benutzt") }

    // Das Standbild ist der Inhalt der Ebene; AppKit soll ihn nicht durch eine Zeichnung ersetzen
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.contents = shown
    }

    // Standbild mit oder ohne den Mauszeiger aus dem Moment der Aufnahme
    private var shown: CGImage {
        drawing.overlay.cursorShown ? (shot.withCursor ?? shot.image) : shot.image
    }

    // Nach Taste M: sofort tauschen, ohne Ueberblenden
    func showImage() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.contents = shown
        CATransaction.commit()
    }

    func refresh() {
        drawing.needsDisplay = true
        placeHint()
    }

    // Hinweis oben in der Mitte des Bildschirms mit der Maus; kommt die Maus nahe, nach unten. Beim Ziehen weg.
    private func placeHint() {
        let o = drawing.overlay
        let here = NSMouseInRect(o.cursor, shot.frame, false)
        hint.isHidden = !here || o.dragging
        guard !hint.isHidden else { return }
        let size = hint.fittingSize
        let x = ((bounds.width - size.width) / 2).rounded()
        var y = bounds.height - 44 - size.height      // Cocoa: von unten gezaehlt
        let local = CGPoint(x: o.cursor.x - shot.frame.minX, y: o.cursor.y - shot.frame.minY)
        let near = CGRect(x: x, y: y, width: size.width, height: size.height).insetBy(dx: -40, dy: -40)
        if near.contains(local) { y = 68 }
        hint.frame = CGRect(x: x, y: y, width: size.width, height: size.height)
    }
}

// SwiftUI im Overlay, das keine Maus abfaengt
final class PassThroughHost<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

struct OverlayHint: View {
    let detect: Bool

    var body: some View {
        Text((detect ? "Ziehen: Bereich     Klick: Fenster     Scrollen: Ebene" : "Ziehen: Bereich") + "     Leertaste: Bildschirm     C: Farbe     M: Mauszeiger     Esc: Abbrechen")
            .font(.system(size: 13))
            .foregroundStyle(Color.white.opacity(0.92))
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .glassCapsule()
            .environment(\.colorScheme, .dark)
            .fixedSize()
    }
}

// Die Zeichnung ueber dem Standbild, in Koordinaten von oben links (wie Control)
final class OverlayDrawing: NSView {
    let shot: ScreenShot
    unowned let overlay: RegionOverlay
    private static let accent = NSColor.controlAccentColor
    private static let dim = NSColor(white: 0, alpha: 120.0 / 255)
    private static let labelBg = NSColor(white: 0.17, alpha: 0.95)
    private static let muted = NSColor(calibratedRed: 170.0 / 255, green: 170.0 / 255, blue: 182.0 / 255, alpha: 1)

    init(shot: ScreenShot, overlay: RegionOverlay) {
        self.shot = shot
        self.overlay = overlay
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht benutzt") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for t in trackingAreas { removeTrackingArea(t) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeAlways, .inVisibleRect, .cursorUpdate], owner: self))
    }

    override func cursorUpdate(with event: NSEvent) { NSCursor.crosshair.set() }
    override func mouseMoved(with event: NSEvent) {
        NSCursor.crosshair.set()
        overlay.mouseMoved()
    }
    override func mouseDragged(with event: NSEvent) { overlay.mouseMoved() }
    override func mouseDown(with event: NSEvent) { overlay.mouseDown() }
    override func mouseUp(with event: NSEvent) { overlay.mouseUp() }
    override func rightMouseDown(with event: NSEvent) { overlay.rightMouseDown() }
    override func scrollWheel(with event: NSEvent) { overlay.scroll(event) }
    override func keyDown(with event: NSEvent) { overlay.key(event) }
    override func flagsChanged(with event: NSEvent) { overlay.mouseMoved() }

    // Cocoa (global) -> diese Ansicht (von oben links)
    private func local(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX - shot.frame.minX, y: shot.frame.maxY - r.maxY, width: r.width, height: r.height)
    }

    private func local(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - shot.frame.minX, y: shot.frame.maxY - p.y)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let b = overlay.bright
        let bl = local(b)
        // Abdunkeln, ausser dem hellen Bereich
        let path = CGMutablePath()
        path.addRect(bounds)
        if b.width > 0 && b.height > 0 { path.addRect(bl) }
        ctx.addPath(path)
        ctx.setFillColor(OverlayDrawing.dim.cgColor)
        ctx.fillPath(using: .evenOdd)
        // Rahmen aussen um den Bereich (am Bildschirmrand innen)
        if b.width > 0 && b.height > 0 {
            let fr = bl.insetBy(dx: -1, dy: -1).intersection(bounds.insetBy(dx: 1, dy: 1))
            if !fr.isNull {
                ctx.setStrokeColor(OverlayDrawing.accent.cgColor)
                ctx.setLineWidth(2)
                ctx.stroke(fr)
            }
        }
        drawLabel()
        if overlay.magnifier && NSMouseInRect(overlay.cursor, shot.frame, false) { drawMagnifier(ctx) }
    }

    private func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor) -> NSAttributedString {
        NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    }

    // Groesse (und Fenstertitel) am hellen Bereich: darueber, sonst innen oben links
    private func drawLabel() {
        guard let l = overlay.label() else { return }
        let size = text(l.size, 12, .semibold, .white)
        let title = text(l.title, 12, .regular, OverlayDrawing.muted)
        var w = size.size().width + 20
        if !l.title.isEmpty { w += title.size().width + 10 }
        let h: CGFloat = 26
        let b = local(overlay.bright)
        let mon = overlay.shot(at: CGPoint(x: overlay.bright.minX + 1, y: overlay.bright.maxY - 1)).map { local($0.frame) } ?? bounds
        var x = b.minX
        var y = b.minY - h - 8
        if y < mon.minY + 4 { y = b.minY + 8 }
        if y < mon.minY + 4 { y = mon.minY + 4 }
        if x + w > mon.maxX - 4 { x = mon.maxX - 4 - w }
        if x < mon.minX + 4 { x = mon.minX + 4 }
        if b.minX >= mon.minX + 4 && x == b.minX && y == b.minY + 8 { x = b.minX + 8 }
        let r = CGRect(x: x, y: y, width: w, height: h)
        guard r.intersects(bounds) else { return }
        let bg = NSBezierPath(roundedRect: r, xRadius: 7, yRadius: 7)
        OverlayDrawing.labelBg.setFill()
        bg.fill()
        NSColor(white: 1, alpha: 60.0 / 255).setStroke()
        bg.lineWidth = 1
        bg.stroke()
        let sh = size.size()
        size.draw(at: CGPoint(x: r.minX + 10, y: r.midY - sh.height / 2))
        if !l.title.isEmpty {
            let th = title.size()
            title.draw(with: CGRect(x: r.minX + 10 + sh.width + 10, y: r.midY - th.height / 2, width: r.maxX - (r.minX + 10 + sh.width + 10) - 8, height: th.height),
                       options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
    }

    // Lupe: 15 x 15 Pixel um den Mauszeiger, darunter Farbe und Position (in Pixeln dieses Bildschirms)
    private func drawMagnifier(_ ctx: CGContext) {
        let n = 15, half = 7
        let cell: CGFloat = 8
        let size = CGFloat(n) * cell
        let infoH: CGFloat = 42
        let c = local(overlay.cursor)
        var x = c.x + 26, y = c.y + 26
        let w = size, h = size + infoH + 6
        if x + w > bounds.maxX - 4 { x = c.x - 26 - w }
        if y + h > bounds.maxY - 4 { y = c.y - 26 - h }
        let box = CGRect(x: x.rounded(), y: y.rounded(), width: size, height: size)
        let px = shot.pixel(overlay.cursor)
        let clip = NSBezierPath(roundedRect: box, xRadius: 8, yRadius: 8)
        NSGraphicsContext.saveGraphicsState()
        clip.addClip()
        NSColor.black.setFill()
        box.fill()
        let src = CGRect(x: px.x - half, y: px.y - half, width: n, height: n)
        let part = src.intersection(CGRect(x: 0, y: 0, width: shot.image.width, height: shot.image.height))
        if !part.isNull, part.width > 0, let sub = shot.image.cropping(to: part) {
            let dest = CGRect(x: box.minX + (part.minX - src.minX) * cell, y: box.minY + (part.minY - src.minY) * cell,
                              width: part.width * cell, height: part.height * cell)
            NSGraphicsContext.current?.imageInterpolation = .none
            NSImage(cgImage: sub, size: NSSize(width: part.width, height: part.height))
                .draw(in: dest, from: .zero, operation: .copy, fraction: 1, respectFlipped: true,
                      hints: [.interpolation: NSNumber(value: NSImageInterpolation.none.rawValue)])
        }
        ctx.setStrokeColor(NSColor(white: 1, alpha: 28.0 / 255).cgColor)
        ctx.setLineWidth(1)
        for i in 1..<n {
            let gx = box.minX + CGFloat(i) * cell, gy = box.minY + CGFloat(i) * cell
            ctx.move(to: CGPoint(x: gx, y: box.minY)); ctx.addLine(to: CGPoint(x: gx, y: box.maxY))
            ctx.move(to: CGPoint(x: box.minX, y: gy)); ctx.addLine(to: CGPoint(x: box.maxX, y: gy))
        }
        ctx.strokePath()
        let mid = CGRect(x: box.minX + CGFloat(half) * cell, y: box.minY + CGFloat(half) * cell, width: cell, height: cell)
        ctx.setStrokeColor(NSColor.black.cgColor)
        ctx.stroke(mid.insetBy(dx: -0.5, dy: -0.5))
        ctx.setStrokeColor(NSColor.white.cgColor)
        ctx.stroke(mid.insetBy(dx: 0.5, dy: 0.5))
        NSGraphicsContext.restoreGraphicsState()
        NSColor(white: 1, alpha: 90.0 / 255).setStroke()
        clip.lineWidth = 1
        clip.stroke()

        let info = CGRect(x: box.minX, y: box.maxY + 6, width: size, height: infoH)
        OverlayDrawing.labelBg.setFill()
        NSBezierPath(roundedRect: info, xRadius: 7, yRadius: 7).fill()
        let hex = ShotFiles.hex(shot.image, x: px.x, y: px.y)
        let row = info.height / 2
        let sw: CGFloat = 12
        let swatch = CGRect(x: info.minX + 9, y: info.minY + 4 + (row - sw) / 2, width: sw, height: sw)
        (NSColor(hex: hex) ?? .black).setFill()
        swatch.fill()
        NSColor(white: 1, alpha: 120.0 / 255).setStroke()
        NSBezierPath(rect: swatch.insetBy(dx: 0.5, dy: 0.5)).stroke()
        let ht = text(hex, 12, .semibold, .white)
        ht.draw(at: CGPoint(x: swatch.maxX + 7, y: info.minY + 4 + (row - ht.size().height) / 2))
        let pos = text("X \(px.x)   Y \(px.y)", 12, .regular, OverlayDrawing.muted)
        pos.draw(at: CGPoint(x: info.minX + 9, y: info.minY + row - 3 + (row - pos.size().height) / 2))
    }
}

extension NSColor {
    // "#RRGGBB"
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
