import AppKit
import Observation

// Zeichenflaeche des Editors wie EditorSurface.cs in Control: Bild, Markierungen, Auswahl mit Griffen,
// Zuschneiden, Zoom und Rueckgaengig. Alles in Bildpixeln; die Anzeige rechnet mit Massstab und Versatz.
// 100 % heisst wie dort ein Bildpixel je Bildschirmpixel (auf dem Retina-Bildschirm also so gross wie bei
// der Aufnahme). Dazu wie am Mac ueblich: zwei Finger verschieben, Aufziehen zoomt, Befehl+Scrollen auch.

struct EditorSnack: Identifiable {
    let id = UUID()
    let text: String
    var action: String?
    var run: (() -> Void)?
}

// Stand fuer die Leisten (SwiftUI)
@Observable
@MainActor
final class EditorState {
    var tool: EditorTool = .arrow
    var colorIndex = 0
    var level = 1
    var filled = false
    var textBackground = false
    var blur = false
    var shadow = true
    var canUndo = false
    var canRedo = false
    var canDelete = false
    var showFill = false
    var showTextBg = false
    var showBlur = false
    var zoomText = "100 %"
    var sizeText = ""
    var dirty = false
    var snack: EditorSnack?
}

@MainActor
final class EditorCanvas: NSView, NSTextViewDelegate {
    let image: ShotImage
    let W: CGFloat
    let H: CGFloat
    let state: EditorState
    weak var editor: ShotEditor?
    private(set) var items: [Annotation] = []
    private(set) var crop: CGRect
    private let picture: NSImage
    private var pixelCache: ShotPixels?
    private var pixelsTried = false

    private var scale: CGFloat = 1          // Punkte je Bildpixel
    private var offset = CGPoint.zero
    private var fit = true
    // Platz fuer die Leisten oben und unten (sie schweben ueber der Flaeche)
    var insetTop: CGFloat = 92
    var insetBottom: CGFloat = 60

    private(set) var tool: EditorTool = .arrow
    var color: NSColor = EditorPalette.colors[0]
    var level = 1
    var filled = false
    var textBackground = false
    var blur = false
    var shapeShadow = true {
        didSet {
            needsDisplay = true
            sync()
        }
    }

    private var selected: Annotation?
    private enum Mode { case none, create, move, handle, pan, cropNew, cropMove, cropHandle }
    private var mode: Mode = .none
    private var startImg = CGPoint.zero
    private var lastImg = CGPoint.zero
    private var startView = CGPoint.zero
    private var startOffset = CGPoint.zero
    private var handle = 0
    private var creating: Annotation?
    private var before: DocState?
    private var changed = false
    private(set) var cropDraft = CGRect.zero
    private var cropStart = CGRect.zero
    private var spaceDown = false
    private var magnifyStart: CGFloat = 1

    private var textView: NSTextView?
    private var editing: TextAnnotation?
    private var editingNew = false
    private var editBefore: DocState?
    private var editOriginal = ""

    private struct DocState {
        let items: [Annotation]
        let crop: CGRect
    }
    private var undoStack: [DocState] = []
    private var redoStack: [DocState] = []

    var dirty = false {
        didSet { sync() }
    }

    init(image: ShotImage, state: EditorState) {
        self.image = image
        self.state = state
        W = CGFloat(image.width)
        H = CGFloat(image.height)
        crop = CGRect(x: 0, y: 0, width: CGFloat(image.width), height: CGFloat(image.height))
        picture = NSImage(cgImage: image.cg, size: NSSize(width: image.width, height: image.height))
        super.init(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht benutzt") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var pixels: ShotPixels? {
        if !pixelsTried {
            pixelsTried = true
            pixelCache = ShotPixels(image.cg)
        }
        return pixelCache
    }

    var isEditingText: Bool { editing != nil }

    var isCropped: Bool { crop.minX != 0 || crop.minY != 0 || crop.width != W || crop.height != H }

    var resultSize: CGSize { crop.size }

    // ---- Darstellung, Zoom ----

    private var backing: CGFloat { window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2 }

    private var viewRect: CGRect { tool == .crop ? CGRect(x: 0, y: 0, width: W, height: H) : crop }

    var zoomPercent: CGFloat { scale * backing * 100 }

    func toImage(_ p: CGPoint) -> CGPoint { CGPoint(x: (p.x - offset.x) / scale, y: (p.y - offset.y) / scale) }

    func toView(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * scale + offset.x, y: p.y * scale + offset.y) }

    func toView(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX * scale + offset.x, y: r.minY * scale + offset.y, width: r.width * scale, height: r.height * scale)
    }

    private var areaHeight: CGFloat { max(1, bounds.height - insetTop - insetBottom) }

    private func applyTransform() {
        let d = backing
        offset = CGPoint(x: (offset.x * d).rounded() / d, y: (offset.y * d).rounded() / d)
        styleTextView()
        needsDisplay = true
        state.zoomText = "\(Int(zoomPercent.rounded())) %"
    }

    func fitToView() {
        fit = true
        let aw = bounds.width, ah = areaHeight
        guard aw > 0, ah > 0 else { return }
        let v = viewRect
        let m: CGFloat = 28
        var s = min((aw - 2 * m) / v.width, (ah - 2 * m) / v.height)
        s = min(s, 1 / backing)
        s = max(s, 0.01)
        scale = s
        offset = CGPoint(x: (aw - v.width * s) / 2 - v.minX * s, y: insetTop + (ah - v.height * s) / 2 - v.minY * s)
        applyTransform()
    }

    func setZoomPercent(_ percent: CGFloat, around: CGPoint?) {
        fit = false
        let ns = max(0.01, min(32, percent / 100 / backing))
        let c = around ?? CGPoint(x: bounds.midX, y: insetTop + areaHeight / 2)
        let ip = toImage(c)
        scale = ns
        offset = CGPoint(x: c.x - ip.x * scale, y: c.y - ip.y * scale)
        clampPan()
        applyTransform()
    }

    private static let zoomSteps: [CGFloat] = [5, 10, 15, 20, 25, 33, 50, 67, 75, 100, 125, 150, 200, 300, 400, 600, 800, 1200, 1600]

    func zoomStep(_ dir: Int, _ around: CGPoint?) {
        let cur = zoomPercent
        var next = cur
        if dir > 0 {
            if let z = EditorCanvas.zoomSteps.first(where: { $0 > cur + 0.5 }) { next = z }
        } else {
            if let z = EditorCanvas.zoomSteps.last(where: { $0 < cur - 0.5 }) { next = z }
        }
        setZoomPercent(next, around: around)
    }

    private func clampPan() {
        let v = viewRect
        let cw = v.width * scale, ch = v.height * scale
        let aw = bounds.width, ah = areaHeight, top = insetTop
        let m: CGFloat = 40
        var ox = offset.x, oy = offset.y
        if cw <= aw - 2 * m { ox = (aw - cw) / 2 - v.minX * scale } else { ox = min(m - v.minX * scale, max(aw - m - v.maxX * scale, ox)) }
        if ch <= ah - 2 * m { oy = top + (ah - ch) / 2 - v.minY * scale } else { oy = min(top + m - v.minY * scale, max(top + ah - m - v.maxY * scale, oy)) }
        offset = CGPoint(x: ox, y: oy)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if fit {
            fitToView()
        } else {
            clampPan()
            applyTransform()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            fitToView()
            sync()
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for t in trackingAreas { removeTrackingArea(t) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect, .cursorUpdate], owner: self))
    }

    // ---- Zeichnen ----

    override func draw(_ dirtyRect: NSRect) {
        NSColor(white: 0.105, alpha: 1).setFill()
        dirtyRect.fill()
        let sv = toView(viewRect)
        // Schatten hinter dem Bild
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowBlurRadius = 30
        sh.shadowOffset = .zero
        sh.shadowColor = NSColor.black.withAlphaComponent(0.6)
        sh.set()
        NSColor.black.setFill()
        sv.fill(using: .sourceOver)
        NSGraphicsContext.restoreGraphicsState()

        NSGraphicsContext.saveGraphicsState()
        let t = NSAffineTransform()
        t.translateX(by: offset.x, yBy: offset.y)
        t.scale(by: scale)
        t.concat()
        if tool != .crop { NSBezierPath(rect: crop).addClip() }
        NSGraphicsContext.current?.imageInterpolation = scale * backing >= 0.999 ? .none : .high
        picture.draw(in: CGRect(x: 0, y: 0, width: W, height: H), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        renderLayers(shadowScale: scale)
        NSGraphicsContext.restoreGraphicsState()
        drawOverlay()
    }

    // Flache Markierungen zuerst, darueber die anderen mit gemeinsamem Schatten (wie die Ebenen in Control)
    private func renderLayers(shadowScale z: CGFloat) {
        let rc = RenderCtx(pixels: { [weak self] in self?.pixels })
        for a in items where a.flat { a.render(rc) }
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        if shapeShadow {
            cg.saveGState()
            cg.setShadow(offset: CGSize(width: 0.7 * z, height: -1.9 * z), blur: 7 * z, color: NSColor.black.withAlphaComponent(0.45).cgColor)
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        for a in items where !a.flat { a.render(rc) }
        if shapeShadow {
            cg.endTransparencyLayer()
            cg.restoreGState()
        }
    }

    private static func snapRect(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX.rounded() + 0.5, y: r.minY.rounded() + 0.5, width: r.width.rounded(), height: r.height.rounded())
    }

    // Griffe der Auswahl und Zuschneiden, in Koordinaten der Ansicht
    private func drawOverlay() {
        if tool == .crop {
            drawCrop()
            return
        }
        guard let a = selected, editing == nil, mode != .create else { return }
        let accent = NSColor.controlAccentColor
        if !(a is LineLike) {
            let p = NSBezierPath(rect: EditorCanvas.snapRect(toView(a.bounds).insetBy(dx: -4, dy: -4)))
            p.lineWidth = 1
            let dash: [CGFloat] = [4, 3]
            p.setLineDash(dash, count: 2, phase: 0)
            accent.setStroke()
            p.stroke()
        }
        for h in a.handles {
            let v = toView(h)
            let c = NSBezierPath(ovalIn: CGRect(x: v.x - 5, y: v.y - 5, width: 10, height: 10))
            NSColor.white.setFill()
            c.fill()
            c.lineWidth = 1.5
            accent.setStroke()
            c.stroke()
        }
    }

    private func drawCrop() {
        let img = toView(CGRect(x: 0, y: 0, width: W, height: H))
        let d = toView(cropDraft)
        let dim = NSBezierPath(rect: img)
        dim.append(NSBezierPath(rect: d))
        dim.windingRule = .evenOdd
        NSColor(white: 0, alpha: 150.0 / 255).setFill()
        dim.fill()
        let thin = NSBezierPath()
        for i in 1..<3 {
            let x = (d.minX + d.width * CGFloat(i) / 3).rounded() + 0.5, y = (d.minY + d.height * CGFloat(i) / 3).rounded() + 0.5
            thin.move(to: CGPoint(x: x, y: d.minY)); thin.line(to: CGPoint(x: x, y: d.maxY))
            thin.move(to: CGPoint(x: d.minX, y: y)); thin.line(to: CGPoint(x: d.maxX, y: y))
        }
        thin.lineWidth = 1
        NSColor(white: 1, alpha: 90.0 / 255).setStroke()
        thin.stroke()
        let frame = NSBezierPath(rect: EditorCanvas.snapRect(d))
        frame.lineWidth = 1
        NSColor.white.setStroke()
        frame.stroke()
        let thick = NSBezierPath()
        let l = min(18, min(d.width, d.height) / 2)
        func corner(_ c: CGPoint, _ dx: CGFloat, _ dy: CGFloat) {
            thick.move(to: CGPoint(x: c.x + dx, y: c.y)); thick.line(to: c); thick.line(to: CGPoint(x: c.x, y: c.y + dy))
        }
        corner(CGPoint(x: d.minX, y: d.minY), l, l)
        corner(CGPoint(x: d.maxX, y: d.minY), -l, l)
        corner(CGPoint(x: d.maxX, y: d.maxY), -l, -l)
        corner(CGPoint(x: d.minX, y: d.maxY), l, -l)
        let m = min(10, d.width / 4), n = min(10, d.height / 4)
        thick.move(to: CGPoint(x: d.midX - m, y: d.minY)); thick.line(to: CGPoint(x: d.midX + m, y: d.minY))
        thick.move(to: CGPoint(x: d.midX - m, y: d.maxY)); thick.line(to: CGPoint(x: d.midX + m, y: d.maxY))
        thick.move(to: CGPoint(x: d.minX, y: d.midY - n)); thick.line(to: CGPoint(x: d.minX, y: d.midY + n))
        thick.move(to: CGPoint(x: d.maxX, y: d.midY - n)); thick.line(to: CGPoint(x: d.maxX, y: d.midY + n))
        thick.lineWidth = 4
        thick.lineCapStyle = .square
        NSColor.white.setStroke()
        thick.stroke()

        let label = NSAttributedString(string: "\(Int(cropDraft.width)) x \(Int(cropDraft.height))",
                                       attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: NSColor.white])
        let ls = label.size()
        var lr = CGRect(x: d.midX - ls.width / 2 - 9, y: d.maxY + 10, width: ls.width + 18, height: ls.height + 8)
        if lr.maxY > bounds.height - insetBottom - 4 { lr.origin.y = d.maxY - lr.height - 10 }
        NSColor(white: 0.17, alpha: 0.95).setFill()
        NSBezierPath(roundedRect: lr, xRadius: 6, yRadius: 6).fill()
        label.draw(at: CGPoint(x: lr.minX + 9, y: lr.minY + 4))
    }

    // ---- Werkzeuge und Stil ----

    func setTool(_ t: EditorTool) {
        commitText()
        if t == tool { return }
        let cropSwitch = (tool == .crop) != (t == .crop)
        tool = t
        if t == .crop {
            cropDraft = crop
            select(nil)
        } else if t != .select, let s = selected, !EditorCanvas.matches(s, t) {
            select(nil)
        }
        if cropSwitch { fitToView() } else { applyTransform() }
        updateCursor(convert(window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil))
        sync()
    }

    private static func matches(_ a: Annotation, _ t: EditorTool) -> Bool {
        switch t {
        case .arrow: return a is ArrowAnnotation
        case .line: return a is LineAnnotation
        case .rect: return a is RectAnnotation
        case .ellipse: return a is EllipseAnnotation
        case .pen: return a is PenAnnotation
        case .highlight: return a is HighlightAnnotation
        case .text: return a is TextAnnotation
        case .number: return a is NumberAnnotation
        case .pixelate: return a is PixelateAnnotation
        default: return false
        }
    }

    func applyColor(_ c: NSColor) {
        color = c
        modify { $0.color = c }
    }

    func applyLevel(_ l: Int) {
        level = l
        modify { $0.level = l }
    }

    func applyFilled(_ on: Bool) {
        filled = on
        modify { a in
            if let r = a as? RectAnnotation { r.filled = on }
            if let e = a as? EllipseAnnotation { e.filled = on }
        }
    }

    func applyTextBackground(_ on: Bool) {
        textBackground = on
        modify { a in
            if let t = a as? TextAnnotation { t.background = on }
        }
    }

    func applyBlur(_ on: Bool) {
        blur = on
        modify { a in
            if let p = a as? PixelateAnnotation { p.blur = on }
        }
    }

    private func modify(_ act: (Annotation) -> Void) {
        guard let target = editing ?? selected else {
            sync()
            return
        }
        if editing == nil { pushUndo(capture()) }
        act(target)
        if editing != nil { styleTextView() }
        needsDisplay = true
        sync()
    }

    private func select(_ a: Annotation?) {
        if selected === a { return }
        selected = a
        needsDisplay = true
        syncSelection()
    }

    func deleteSelected() {
        guard let s = selected, editing == nil else { return }
        pushUndo(capture())
        items.removeAll { $0 === s }
        select(nil)
        needsDisplay = true
    }

    func nudge(_ dx: CGFloat, _ dy: CGFloat) {
        guard let s = selected, editing == nil else { return }
        pushUndo(capture())
        s.offset(dx, dy)
        needsDisplay = true
    }

    func escape() {
        if editing != nil { commitText() }
        else if tool == .crop { setTool(.select) }
        else { select(nil) }
    }

    private func setSpace(_ down: Bool) {
        spaceDown = down
        updateCursor(convert(window?.mouseLocationOutsideOfEventStream ?? .zero, from: nil))
    }

    private func nextNumber() -> Int {
        var n = 0
        for a in items { if let na = a as? NumberAnnotation { n = max(n, na.number) } }
        return n + 1
    }

    private func create(_ t: EditorTool) -> Annotation? {
        let a: Annotation
        switch t {
        case .arrow: a = ArrowAnnotation()
        case .line: a = LineAnnotation()
        case .rect:
            let r = RectAnnotation()
            r.filled = filled
            a = r
        case .ellipse:
            let e = EllipseAnnotation()
            e.filled = filled
            a = e
        case .pen: a = PenAnnotation()
        case .highlight: a = HighlightAnnotation()
        case .pixelate:
            let p = PixelateAnnotation()
            p.blur = blur
            a = p
        default: return nil
        }
        a.color = color
        a.level = level
        return a
    }

    // ---- Zuschneiden ----

    func applyCrop() {
        guard tool == .crop else { return }
        let d = cropDraft.intersection(CGRect(x: 0, y: 0, width: W, height: H))
        if !d.isNull {
            let nc = CGRect(x: d.minX.rounded(), y: d.minY.rounded(), width: d.width.rounded(), height: d.height.rounded())
            if nc.width >= 2 && nc.height >= 2 && nc != crop {
                pushUndo(capture())
                crop = nc
            }
        }
        setTool(.select)
    }

    func resetCropDraft() {
        cropDraft = CGRect(x: 0, y: 0, width: W, height: H)
        needsDisplay = true
    }

    // Noch nichts gewaehlt: Ziehen im Bild zieht einen neuen Rahmen auf, statt das ganze Bild zu verschieben
    private var cropIsFull: Bool { cropDraft.width >= W - 0.5 && cropDraft.height >= H - 0.5 }

    private func clampRect(_ r: CGRect) -> CGRect {
        let c = r.intersection(CGRect(x: 0, y: 0, width: W, height: H))
        if c.isNull { return .zero }
        return CGRect(x: c.minX.rounded(), y: c.minY.rounded(), width: c.width.rounded(), height: c.height.rounded())
    }

    // ---- Rueckgaengig ----

    private func capture() -> DocState { DocState(items: items.map { $0.clone() }, crop: crop) }

    private func restore(_ s: DocState) {
        items = s.items.map { $0.clone() }
        let cropChanged = crop != s.crop
        crop = s.crop
        selected = nil
        if cropChanged { fitToView() }
        needsDisplay = true
        syncSelection()
    }

    private func pushUndo(_ s: DocState?) {
        guard let s = s else { return }
        undoStack.append(s)
        if undoStack.count > 200 { undoStack.removeFirst() }
        redoStack.removeAll()
        dirty = true
    }

    func undo() {
        commitText()
        guard let s = undoStack.popLast() else { return }
        redoStack.append(capture())
        restore(s)
        dirty = true
    }

    func redo() {
        commitText()
        guard let s = redoStack.popLast() else { return }
        undoStack.append(capture())
        restore(s)
        dirty = true
    }

    // ---- Text ----

    private func beginEdit(_ t: TextAnnotation, isNew: Bool, before stateBefore: DocState?) {
        commitText()
        editing = t
        editingNew = isNew
        editBefore = stateBefore ?? capture()
        editOriginal = t.text
        t.editing = true
        select(t)
        let tv = NSTextView(frame: .zero)
        tv.isRichText = false
        tv.importsGraphics = false
        tv.drawsBackground = false
        tv.backgroundColor = .clear
        tv.allowsUndo = true
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.isHorizontallyResizable = true
        tv.isVerticallyResizable = true
        tv.textContainer?.widthTracksTextView = false
        tv.textContainer?.heightTracksTextView = false
        tv.textContainer?.containerSize = NSSize(width: 100_000, height: 100_000)
        tv.maxSize = NSSize(width: 100_000, height: 100_000)
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.string = t.text
        tv.delegate = self
        textView = tv
        addSubview(tv)
        styleTextView()
        window?.makeFirstResponder(tv)
        tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
        needsDisplay = true
        sync()
    }

    private func styleTextView() {
        guard let tv = textView, let t = editing else { return }
        let f = TextAnnotation.font(t.fontSize * scale)
        tv.font = f
        tv.textColor = t.textColor
        tv.insertionPointColor = t.textColor
        tv.typingAttributes = [.font: f, .foregroundColor: t.textColor]
        let p = t.padding
        let o = toView(CGPoint(x: t.origin.x + p.left, y: t.origin.y + p.top))
        let s = t.textSize(t.text)
        tv.frame = CGRect(x: o.x, y: o.y, width: max(s.width, t.fontSize * 0.5) * scale + 6, height: s.height * scale + 2)
    }

    func textDidChange(_ notification: Notification) {
        guard let t = editing, let tv = textView else { return }
        t.text = tv.string
        styleTextView()
        needsDisplay = true
    }

    // Esc oder Befehl+Eingabe beenden die Eingabe; Eingabe allein macht eine neue Zeile
    func textView(_ textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            commitText()
            return true
        }
        if commandSelector == #selector(NSResponder.insertNewline(_:)), NSApp.currentEvent?.modifierFlags.contains(.command) == true {
            commitText()
            return true
        }
        return false
    }

    func textDidEndEditing(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.commitText() }
        }
    }

    func commitText() {
        guard let t = editing, let tv = textView else { return }
        editing = nil
        textView = nil
        tv.delegate = nil
        tv.removeFromSuperview()
        t.editing = false
        var s = tv.string
        while let l = s.last, l == "\n" || l == "\r" || l == " " { s.removeLast() }
        t.text = s
        if t.text.trimmed.isEmpty {
            items.removeAll { $0 === t }
            if selected === t { select(nil) }
            if !editingNew { pushUndo(editBefore) }
        } else if editingNew || t.text != editOriginal {
            pushUndo(editBefore)
        }
        editBefore = nil
        needsDisplay = true
        sync()
        window?.makeFirstResponder(self)
    }

    // ---- Maus ----

    private func hitTest(image p: CGPoint) -> Annotation? {
        let tol = 5 / scale
        for flat in [false, true] {
            for a in items.reversed() where a.flat == flat && a.hit(p, tol) { return a }
        }
        return nil
    }

    private func hitHandle(_ handles: [CGPoint], _ v: CGPoint) -> Int {
        for i in stride(from: handles.count - 1, through: 0, by: -1) {
            let h = toView(handles[i])
            if abs(h.x - v.x) <= 7 && abs(h.y - v.y) <= 7 { return i }
        }
        return -1
    }

    private func beginPan(_ v: CGPoint) {
        commitText()
        mode = .pan
        startView = v
        startOffset = offset
        NSCursor.closedHand.set()
    }

    override func otherMouseDown(with e: NSEvent) {
        beginPan(convert(e.locationInWindow, from: nil))
    }

    override func otherMouseDragged(with e: NSEvent) { mouseDragged(with: e) }
    override func otherMouseUp(with e: NSEvent) { mouseUp(with: e) }

    override func mouseDown(with e: NSEvent) {
        let sp = convert(e.locationInWindow, from: nil)
        if spaceDown {
            beginPan(sp)
            return
        }
        let ip = toImage(sp)
        let shift = e.modifierFlags.contains(.shift)
        if editing != nil {
            let wasText = tool == .text
            commitText()
            if wasText { return }
        }
        window?.makeFirstResponder(self)
        startImg = ip
        lastImg = ip
        changed = false
        before = nil

        if tool == .crop {
            let h = hitHandle(BoxLike.boxHandles(cropDraft), sp)
            cropStart = cropDraft
            if h >= 0 {
                mode = .cropHandle
                handle = h
            } else if cropDraft.contains(ip) && !cropIsFull {
                mode = .cropMove
            } else {
                mode = .cropNew
            }
            return
        }

        if let s = selected {
            let h = hitHandle(s.handles, sp)
            if h >= 0 {
                before = capture()
                mode = .handle
                handle = h
                return
            }
        }

        let hit = hitTest(image: ip)
        if tool == .select {
            select(hit)
            if let h = hit {
                if e.clickCount == 2, let t = h as? TextAnnotation {
                    beginEdit(t, isNew: false, before: nil)
                    return
                }
                before = capture()
                mode = .move
            }
            return
        }

        if let h = hit, h === selected || (tool == .text && h is TextAnnotation) {
            if let t = h as? TextAnnotation, tool == .text || e.clickCount == 2 {
                beginEdit(t, isNew: false, before: nil)
                return
            }
            before = capture()
            mode = .move
            return
        }

        if tool == .text {
            let st = capture()
            let t = TextAnnotation()
            t.color = color
            t.level = level
            t.background = textBackground
            let p = t.padding
            t.origin = CGPoint(x: ip.x - p.left, y: ip.y - p.top - t.fontSize * 0.65)
            items.append(t)
            beginEdit(t, isNew: true, before: st)
            return
        }

        if tool == .number {
            pushUndo(capture())
            let n = NumberAnnotation()
            n.center = ip
            n.number = nextNumber()
            n.color = color
            n.level = level
            items.append(n)
            select(n)
            mode = .move
            needsDisplay = true
            return
        }

        guard let c = create(tool) else { return }
        creating = c
        before = capture()
        c.drag(ip, ip, shift: shift)
        items.append(c)
        select(nil)
        mode = .create
        needsDisplay = true
    }

    override func mouseDragged(with e: NSEvent) {
        let sp = convert(e.locationInWindow, from: nil)
        let ip = toImage(sp)
        let shift = e.modifierFlags.contains(.shift)
        switch mode {
        case .pan:
            fit = false
            offset = CGPoint(x: startOffset.x + (sp.x - startView.x), y: startOffset.y + (sp.y - startView.y))
            clampPan()
            applyTransform()
        case .create:
            creating?.drag(startImg, ip, shift: shift)
            needsDisplay = true
        case .move:
            let dx = ip.x - lastImg.x, dy = ip.y - lastImg.y
            if dx != 0 || dy != 0, let s = selected {
                s.offset(dx, dy)
                lastImg = ip
                changed = true
                needsDisplay = true
            }
        case .handle:
            selected?.setHandle(handle, ip, shift: shift)
            changed = true
            needsDisplay = true
        case .cropNew:
            cropDraft = clampRect(BoxLike.rect(startImg, ip))
            needsDisplay = true
        case .cropMove:
            var r = cropStart.offsetBy(dx: ip.x - startImg.x, dy: ip.y - startImg.y)
            r.origin.x = max(0, min(W - r.width, r.minX)).rounded()
            r.origin.y = max(0, min(H - r.height, r.minY)).rounded()
            cropDraft = r
            needsDisplay = true
        case .cropHandle:
            cropDraft = clampRect(BoxLike.moveHandle(cropStart, handle, ip))
            needsDisplay = true
        case .none:
            updateCursor(sp)
        }
    }

    override func mouseUp(with e: NSEvent) {
        guard mode != .none else { return }
        switch mode {
        case .create:
            if let c = creating {
                if c.tooSmall {
                    items.removeAll { $0 === c }
                } else {
                    pushUndo(before)
                    select(c)
                }
            }
            creating = nil
        case .move, .handle:
            if changed, let b = before { pushUndo(b) }
        case .cropNew:
            if cropDraft.width < 4 || cropDraft.height < 4 { cropDraft = cropStart }
        default:
            break
        }
        mode = .none
        before = nil
        needsDisplay = true
        updateCursor(convert(e.locationInWindow, from: nil))
        sync()
    }

    override func mouseMoved(with e: NSEvent) {
        if mode == .none { updateCursor(convert(e.locationInWindow, from: nil)) }
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(convert(event.locationInWindow, from: nil))
    }

    // Zwei Finger verschieben; Befehl+Scrollen (oder das Mausrad mit Befehl) zoomt um den Zeiger
    override func scrollWheel(with e: NSEvent) {
        let sp = convert(e.locationInWindow, from: nil)
        if e.modifierFlags.contains(.command) {
            if e.hasPreciseScrollingDeltas {
                let f = 1 + e.scrollingDeltaY * 0.01
                setZoomPercent(zoomPercent * max(0.5, min(2, f)), around: sp)
            } else if e.scrollingDeltaY != 0 {
                zoomStep(e.scrollingDeltaY > 0 ? 1 : -1, sp)
            }
            return
        }
        fit = false
        let k: CGFloat = e.hasPreciseScrollingDeltas ? 1 : 30
        var dx = e.scrollingDeltaX * k, dy = e.scrollingDeltaY * k
        if !e.hasPreciseScrollingDeltas && e.modifierFlags.contains(.shift) && dx == 0 {
            dx = dy
            dy = 0
        }
        offset = CGPoint(x: offset.x + dx, y: offset.y + dy)
        clampPan()
        applyTransform()
    }

    override func magnify(with e: NSEvent) {
        let sp = convert(e.locationInWindow, from: nil)
        setZoomPercent(zoomPercent * (1 + e.magnification), around: sp)
    }

    private func updateCursor(_ sp: CGPoint) {
        guard mode == .none else { return }
        if spaceDown {
            NSCursor.openHand.set()
            return
        }
        let ip = toImage(sp)
        if tool == .crop {
            let h = hitHandle(BoxLike.boxHandles(cropDraft), sp)
            if h >= 0 { EditorCanvas.boxCursor(h).set() }
            else if cropDraft.contains(ip) && !cropIsFull { NSCursor.openHand.set() }
            else { NSCursor.crosshair.set() }
            return
        }
        if let s = selected, editing == nil {
            let hs = s.handles
            let h = hitHandle(hs, sp)
            if h >= 0 {
                (hs.count == 8 ? EditorCanvas.boxCursor(h) : NSCursor.crosshair).set()
                return
            }
        }
        if let hit = hitTest(image: ip), tool == .select || hit === selected {
            NSCursor.openHand.set()
            return
        }
        if tool == .text { NSCursor.iBeam.set() }
        else if tool == .select { NSCursor.arrow.set() }
        else { NSCursor.crosshair.set() }
    }

    private static func boxCursor(_ h: Int) -> NSCursor {
        switch h {
        case 1, 5: return .resizeUpDown
        case 3, 7: return .resizeLeftRight
        default: return .crosshair
        }
    }

    // ---- Tastatur ----

    override func keyDown(with e: NSEvent) {
        if editing != nil {
            super.keyDown(with: e)
            return
        }
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if f.contains(.command) || f.contains(.control) || f.contains(.option) {
            super.keyDown(with: e)
            return
        }
        let step: CGFloat = f.contains(.shift) ? 10 : 1
        switch Int(e.keyCode) {
        case 51, 117: deleteSelected(); return          // Ruecktaste, Entf
        case 53: escape(); return                         // Esc
        case 36, 76:                                      // Eingabe
            if tool == .crop { applyCrop() }
            return
        case 123: nudge(-step, 0); return
        case 124: nudge(step, 0); return
        case 126: nudge(0, -step); return
        case 125: nudge(0, step); return
        case 49: setSpace(true); return                   // Leertaste: verschieben
        default: break
        }
        let ch = (e.charactersIgnoringModifiers ?? "").lowercased()
        switch ch {
        case "v": editor?.pick(.select)
        case "a": editor?.pick(.arrow)
        case "l": editor?.pick(.line)
        case "r": editor?.pick(.rect)
        case "e": editor?.pick(.ellipse)
        case "p": editor?.pick(.pen)
        case "h": editor?.pick(.highlight)
        case "t": editor?.pick(.text)
        case "n": editor?.pick(.number)
        case "b": editor?.pick(.pixelate)
        case "c": editor?.pick(.crop)
        case "1", "2", "3", "4", "5", "6", "7", "8":
            if let i = Int(ch) { editor?.pickColor(i - 1) }
        default:
            super.keyDown(with: e)
        }
    }

    override func keyUp(with e: NSEvent) {
        if e.keyCode == 49 { setSpace(false) } else { super.keyUp(with: e) }
    }

    // Befehl+Taste (vor dem Menue): Rueckgaengig, Kopieren, Speichern, Hochladen, Zoom
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        guard editing == nil, window?.isKeyWindow == true else { return super.performKeyEquivalent(with: e) }
        let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard f.contains(.command), !f.contains(.control), !f.contains(.option) else { return super.performKeyEquivalent(with: e) }
        let shift = f.contains(.shift)
        let ch = (e.charactersIgnoringModifiers ?? "").lowercased()
        switch ch {
        case "z": if shift { redo() } else { undo() }
        case "y": redo()
        case "c" where !shift: editor?.copyResult()
        case "s": if shift { editor?.saveAs() } else { editor?.saveResult(finish: true) }
        case "u" where !shift: editor?.uploadResult()
        case "0": fitToView()
        case "1": setZoomPercent(100, around: nil)
        case "+", "=": zoomStep(1, nil)
        case "-": zoomStep(-1, nil)
        default: return super.performKeyEquivalent(with: e)
        }
        return true
    }

    // ---- Abgleich mit den Leisten ----

    // Auswahl geaendert: Farbe, Groesse und Schalter der Leiste auf die Markierung
    private func syncSelection() {
        if let a = editing ?? selected {
            if let i = EditorPalette.index(a.color) { state.colorIndex = i }
            state.level = max(0, min(2, a.level))
            if let r = a as? RectAnnotation { state.filled = r.filled }
            if let el = a as? EllipseAnnotation { state.filled = el.filled }
            if let t = a as? TextAnnotation { state.textBackground = t.background }
            if let p = a as? PixelateAnnotation { state.blur = p.blur }
        }
        sync()
    }

    func sync() {
        let sel = editing ?? selected
        let crop = tool == .crop
        state.tool = tool
        state.canUndo = !undoStack.isEmpty
        state.canRedo = !redoStack.isEmpty
        state.canDelete = selected != nil && editing == nil
        state.showFill = !crop && (tool == .rect || tool == .ellipse || sel is RectAnnotation || sel is EllipseAnnotation)
        state.showTextBg = !crop && (tool == .text || sel is TextAnnotation)
        state.showBlur = !crop && (tool == .pixelate || sel is PixelateAnnotation)
        state.shadow = shapeShadow
        state.dirty = dirty
        let r = resultSize
        state.sizeText = "\(Int(r.width)) x \(Int(r.height)) Pixel" + (isCropped ? " (zugeschnitten)" : "")
        state.zoomText = "\(Int(zoomPercent.rounded())) %"
        editor?.titleChanged()
    }

    // ---- Ergebnis ----

    func renderResult() -> ShotImage {
        commitText()
        if items.isEmpty && !isCropped { return image }
        let w = image.width, h = image.height
        let space = (image.cg.colorSpace?.model == .rgb ? image.cg.colorSpace : nil) ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        let g = NSGraphicsContext(cgContext: ctx, flipped: true)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = g
        g.imageInterpolation = .none
        picture.draw(in: CGRect(x: 0, y: 0, width: W, height: H), from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        renderLayers(shadowScale: 1)
        NSGraphicsContext.restoreGraphicsState()
        guard let full = ctx.makeImage() else { return image }
        if isCropped, let c = full.cropping(to: crop) { return ShotImage(cg: c, scale: image.scale) }
        return ShotImage(cg: full, scale: image.scale)
    }
}
