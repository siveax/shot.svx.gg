import AppKit

// Markierungen des Editors wie Annotations.cs in Control. Koordinaten in Bildpixeln von oben links; Stufe
// 0..2 ist die Groesse (klein, mittel, gross), jede Form rechnet sie selbst um. Gezeichnet mit AppKit in
// einem Kontext von oben links (die Zeichenflaeche und das Ergebnis drehen ihn so).

enum EditorTool: String, CaseIterable {
    case select, arrow, line, rect, ellipse, pen, highlight, text, number, pixelate, crop
}

// Farben wie EditorWindow.Palette (Blau wie bei macOS)
enum EditorPalette {
    static let colors: [NSColor] = [0xFF3B30, 0xFF9500, 0xFFCC00, 0x34C759, 0x007AFF, 0xAF52DE, 0xFFFFFF, 0x1C1C1E].map {
        NSColor(srgbRed: CGFloat(($0 >> 16) & 0xFF) / 255, green: CGFloat(($0 >> 8) & 0xFF) / 255, blue: CGFloat($0 & 0xFF) / 255, alpha: 1)
    }
    static let names = ["Rot", "Orange", "Gelb", "Grün", "Blau", "Lila", "Weiß", "Schwarz"]
    static let sizeNames = ["Klein", "Mittel", "Groß"]

    static func index(_ c: NSColor) -> Int? {
        colors.firstIndex { $0.isEqual(c) }
    }
}

// Was zum Zeichnen gebraucht wird: die Pixel des Bildes (Verpixeln)
final class RenderCtx {
    let pixels: () -> ShotPixels?
    init(pixels: @escaping () -> ShotPixels?) { self.pixels = pixels }
}

class Annotation {
    var color: NSColor = EditorPalette.colors[0]
    var level = 1

    // Flache Markierungen (Marker, Verpixeln) liegen unter den anderen und bekommen keinen Schatten
    var flat: Bool { false }
    func render(_ ctx: RenderCtx) {}
    var bounds: CGRect { .zero }
    func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool { false }
    func offset(_ dx: CGFloat, _ dy: CGFloat) {}
    func clone() -> Annotation { Annotation() }
    func drag(_ start: CGPoint, _ now: CGPoint, shift: Bool) {}
    var tooSmall: Bool { false }
    var handles: [CGPoint] { [] }
    func setHandle(_ index: Int, _ p: CGPoint, shift: Bool) {}

    func base<T: Annotation>(_ a: T) -> T {
        a.color = color
        a.level = level
        return a
    }

    // Weisse oder schwarze Schrift, je nachdem was auf der Farbe besser lesbar ist
    static func contrast(_ c: NSColor) -> NSColor {
        let s = c.usingColorSpace(.sRGB) ?? c
        let l = 0.299 * s.redComponent + 0.587 * s.greenComponent + 0.114 * s.blueComponent
        return l > 0.62 ? NSColor(srgbRed: 20.0 / 255, green: 20.0 / 255, blue: 24.0 / 255, alpha: 1) : .white
    }

    static func dist(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let abx = b.x - a.x, aby = b.y - a.y
        let len2 = abx * abx + aby * aby
        if len2 < 1e-9 { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * abx + (p.y - a.y) * aby) / len2))
        return hypot(p.x - (a.x + t * abx), p.y - (a.y + t * aby))
    }

    static func stroke(_ path: NSBezierPath, _ c: NSColor, _ w: CGFloat) {
        path.lineWidth = w
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        c.setStroke()
        path.stroke()
    }
}

// ---- Zwei Punkte: Pfeil, Linie ----

class LineLike: Annotation {
    var p1 = CGPoint.zero, p2 = CGPoint.zero

    var width: CGFloat { level == 0 ? 3 : level == 2 ? 9 : 5 }

    override var bounds: CGRect {
        CGRect(x: min(p1.x, p2.x), y: min(p1.y, p2.y), width: abs(p2.x - p1.x), height: abs(p2.y - p1.y)).insetBy(dx: -width, dy: -width)
    }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool { Annotation.dist(p, p1, p2) <= tol + width }

    override func offset(_ dx: CGFloat, _ dy: CGFloat) {
        p1.x += dx; p1.y += dy
        p2.x += dx; p2.y += dy
    }

    override func drag(_ start: CGPoint, _ now: CGPoint, shift: Bool) {
        p1 = start
        p2 = shift ? LineLike.snapAngle(start, now) : now
    }

    override var tooSmall: Bool { hypot(p2.x - p1.x, p2.y - p1.y) < 4 }

    override var handles: [CGPoint] { [p1, p2] }

    override func setHandle(_ index: Int, _ p: CGPoint, shift: Bool) {
        if index == 0 { p1 = shift ? LineLike.snapAngle(p2, p) : p } else { p2 = shift ? LineLike.snapAngle(p1, p) : p }
    }

    // Auf 15-Grad-Schritte einrasten
    static func snapAngle(_ from: CGPoint, _ to: CGPoint) -> CGPoint {
        let dx = to.x - from.x, dy = to.y - from.y
        let len = hypot(dx, dy)
        if len < 1 { return to }
        let step = CGFloat.pi / 12
        let a = (atan2(dy, dx) / step).rounded() * step
        return CGPoint(x: from.x + cos(a) * len, y: from.y + sin(a) * len)
    }

    func copyLine<T: LineLike>(_ a: T) -> T {
        _ = base(a)
        a.p1 = p1
        a.p2 = p2
        return a
    }
}

final class ArrowAnnotation: LineLike {
    override func render(_ ctx: RenderCtx) {
        guard let path = ArrowAnnotation.build(p1, p2, width) else { return }
        color.setFill()
        path.fill()
        Annotation.stroke(path, color, width * 0.3)
    }

    // Pfeil, der zur Spitze hin breiter wird, mit nach hinten gezogenen Widerhaken; hinten rund
    static func build(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat) -> NSBezierPath? {
        var dx = b.x - a.x, dy = b.y - a.y
        let len = hypot(dx, dy)
        if len < 1 { return nil }
        dx /= len
        dy /= len
        let nx = -dy, ny = dx
        let head = min(len * 0.65, max(12, w * 4.2))
        let headHalf = head * 0.52
        let tail = w * 0.22, neck = w * 0.62
        let back = CGPoint(x: b.x - dx * head, y: b.y - dy * head)
        let joint = CGPoint(x: b.x - dx * head * 0.78, y: b.y - dy * head * 0.78)
        func p(_ c: CGPoint, _ k: CGFloat) -> CGPoint { CGPoint(x: c.x + nx * k, y: c.y + ny * k) }
        let path = NSBezierPath()
        path.move(to: p(a, tail))
        path.line(to: p(joint, neck))
        path.line(to: p(back, headHalf))
        path.line(to: b)
        path.line(to: p(back, -headHalf))
        path.line(to: p(joint, -neck))
        path.line(to: p(a, -tail))
        path.close()
        path.appendOval(in: CGRect(x: a.x - tail, y: a.y - tail, width: tail * 2, height: tail * 2))
        path.windingRule = .nonZero
        return path
    }

    override func clone() -> Annotation { copyLine(ArrowAnnotation()) }
}

final class LineAnnotation: LineLike {
    override func render(_ ctx: RenderCtx) {
        let path = NSBezierPath()
        path.move(to: p1)
        path.line(to: p2)
        Annotation.stroke(path, color, width)
    }

    override func clone() -> Annotation { copyLine(LineAnnotation()) }
}

// ---- Rechteckige Bereiche: Rahmen, Ellipse, Marker, Verpixeln ----

class BoxLike: Annotation {
    var r = CGRect.zero

    var width: CGFloat { level == 0 ? 3 : level == 2 ? 8 : 5 }

    override var bounds: CGRect { r }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool {
        r.insetBy(dx: -(tol + width / 2), dy: -(tol + width / 2)).contains(p)
    }

    override func offset(_ dx: CGFloat, _ dy: CGFloat) { r = r.offsetBy(dx: dx, dy: dy) }

    override func drag(_ start: CGPoint, _ now: CGPoint, shift: Bool) {
        var n = now
        if shift {
            let side = max(abs(now.x - start.x), abs(now.y - start.y))
            n = CGPoint(x: start.x + (now.x >= start.x ? side : -side), y: start.y + (now.y >= start.y ? side : -side))
        }
        r = BoxLike.rect(start, n)
    }

    override var tooSmall: Bool { r.width < 3 || r.height < 3 }

    // 0 oben links, 1 oben, 2 oben rechts, 3 rechts, 4 unten rechts, 5 unten, 6 unten links, 7 links
    override var handles: [CGPoint] { BoxLike.boxHandles(r) }

    static func boxHandles(_ r: CGRect) -> [CGPoint] {
        [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.midX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.midY),
         CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.midX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.midY)]
    }

    override func setHandle(_ index: Int, _ p: CGPoint, shift: Bool) { r = BoxLike.moveHandle(r, index, p) }

    static func moveHandle(_ r: CGRect, _ index: Int, _ p: CGPoint) -> CGRect {
        var l = r.minX, t = r.minY, rr = r.maxX, b = r.maxY
        switch index {
        case 0: l = p.x; t = p.y
        case 1: t = p.y
        case 2: rr = p.x; t = p.y
        case 3: rr = p.x
        case 4: rr = p.x; b = p.y
        case 5: b = p.y
        case 6: l = p.x; b = p.y
        default: l = p.x
        }
        return rect(CGPoint(x: l, y: t), CGPoint(x: rr, y: b))
    }

    static func rect(_ a: CGPoint, _ b: CGPoint) -> CGRect {
        CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    func copyBox<T: BoxLike>(_ a: T) -> T {
        _ = base(a)
        a.r = r
        return a
    }
}

final class RectAnnotation: BoxLike {
    var filled = false

    override func render(_ ctx: RenderCtx) {
        let w = width
        if filled {
            color.setFill()
            NSBezierPath(roundedRect: r, xRadius: w * 0.6, yRadius: w * 0.6).fill()
            return
        }
        let i = r.insetBy(dx: w / 2, dy: w / 2)
        guard i.width > 0, i.height > 0 else { return }
        Annotation.stroke(NSBezierPath(roundedRect: i, xRadius: w * 0.6, yRadius: w * 0.6), color, w)
    }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool {
        if filled { return super.hit(p, tol) }
        let outer = r.insetBy(dx: -tol, dy: -tol), inner = r.insetBy(dx: width + tol, dy: width + tol)
        return outer.contains(p) && !(inner.width > 0 && inner.height > 0 && inner.contains(p))
    }

    override func clone() -> Annotation {
        let a = copyBox(RectAnnotation())
        a.filled = filled
        return a
    }
}

final class EllipseAnnotation: BoxLike {
    var filled = false

    override func render(_ ctx: RenderCtx) {
        if filled {
            color.setFill()
            NSBezierPath(ovalIn: r).fill()
            return
        }
        let w = width
        let i = r.insetBy(dx: w / 2, dy: w / 2)
        guard i.width > 0, i.height > 0 else { return }
        Annotation.stroke(NSBezierPath(ovalIn: i), color, w)
    }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool {
        let rx = r.width / 2, ry = r.height / 2
        if rx < 1 || ry < 1 { return false }
        let dx = p.x - (r.minX + rx), dy = p.y - (r.minY + ry)
        let outer = (dx * dx) / ((rx + tol) * (rx + tol)) + (dy * dy) / ((ry + tol) * (ry + tol))
        if outer > 1 { return false }
        if filled { return true }
        let irx = rx - width - tol, iry = ry - width - tol
        if irx <= 0 || iry <= 0 { return true }
        return (dx * dx) / (irx * irx) + (dy * dy) / (iry * iry) >= 1
    }

    override func clone() -> Annotation {
        let a = copyBox(EllipseAnnotation())
        a.filled = filled
        return a
    }
}

final class HighlightAnnotation: BoxLike {
    override var flat: Bool { true }

    override func render(_ ctx: RenderCtx) {
        color.withAlphaComponent(105.0 / 255).setFill()
        NSBezierPath(rect: r).fill()
    }

    override func clone() -> Annotation { copyBox(HighlightAnnotation()) }
}

final class PixelateAnnotation: BoxLike {
    var blur = false
    private var cache: (img: CGImage, target: CGRect)?
    private var cacheKey = ""

    override var flat: Bool { true }

    private var block: Int { level == 0 ? 7 : level == 2 ? 22 : 13 }

    override func render(_ ctx: RenderCtx) {
        guard r.width >= 1, r.height >= 1 else { return }
        let key = "\(r)|\(level)|\(blur)"
        if cache == nil || cacheKey != key {
            guard let px = ctx.pixels() else { return }
            cache = px.mosaic(area: r, block: blur ? max(4, block) : block, margin: blur ? 2 : 0, smooth: blur)
            cacheKey = key
        }
        guard let c = cache, let g = NSGraphicsContext.current else { return }
        let area = CGRect(x: r.minX.rounded(.down), y: r.minY.rounded(.down), width: r.width.rounded(.up), height: r.height.rounded(.up))
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: area).addClip()
        g.imageInterpolation = blur ? .high : .none
        NSImage(cgImage: c.img, size: NSSize(width: c.img.width, height: c.img.height))
            .draw(in: c.target, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true,
                  hints: [.interpolation: NSNumber(value: (blur ? NSImageInterpolation.high : NSImageInterpolation.none).rawValue)])
        NSGraphicsContext.restoreGraphicsState()
    }

    override func clone() -> Annotation {
        let a = copyBox(PixelateAnnotation())
        a.blur = blur
        return a
    }
}

// ---- Freihand ----

final class PenAnnotation: Annotation {
    var points: [CGPoint] = []

    var width: CGFloat { level == 0 ? 3 : level == 2 ? 9 : 5 }

    override func drag(_ start: CGPoint, _ now: CGPoint, shift: Bool) {
        if points.isEmpty { points.append(start) }
        if shift {
            // Gerade Linie vom Start
            points = [points[0], now]
            return
        }
        if let l = points.last, hypot(now.x - l.x, now.y - l.y) >= 1.2 { points.append(now) }
    }

    override var tooSmall: Bool { points.count < 2 }

    // Glatte Kurve durch die Mittelpunkte der Strecken
    override func render(_ ctx: RenderCtx) {
        guard points.count >= 2 else { return }
        let path = NSBezierPath()
        path.move(to: points[0])
        if points.count == 2 {
            path.line(to: points[1])
        } else {
            for i in 1..<(points.count - 1) {
                let mid = CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
                // Quadratische Kurve als kubische
                let p0 = path.currentPoint, c = points[i]
                path.curve(to: mid, controlPoint1: CGPoint(x: p0.x + 2.0 / 3.0 * (c.x - p0.x), y: p0.y + 2.0 / 3.0 * (c.y - p0.y)),
                           controlPoint2: CGPoint(x: mid.x + 2.0 / 3.0 * (c.x - mid.x), y: mid.y + 2.0 / 3.0 * (c.y - mid.y)))
            }
            path.line(to: points[points.count - 1])
        }
        Annotation.stroke(path, color, width)
    }

    override var bounds: CGRect {
        guard let f = points.first else { return .zero }
        var x1 = f.x, y1 = f.y, x2 = f.x, y2 = f.y
        for p in points {
            x1 = min(x1, p.x); y1 = min(y1, p.y)
            x2 = max(x2, p.x); y2 = max(y2, p.y)
        }
        return CGRect(x: x1, y: y1, width: x2 - x1, height: y2 - y1).insetBy(dx: -width, dy: -width)
    }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool {
        guard points.count >= 2 else { return false }
        for i in 1..<points.count where Annotation.dist(p, points[i - 1], points[i]) <= tol + width { return true }
        return false
    }

    override func offset(_ dx: CGFloat, _ dy: CGFloat) {
        points = points.map { CGPoint(x: $0.x + dx, y: $0.y + dy) }
    }

    override func clone() -> Annotation {
        let a = base(PenAnnotation())
        a.points = points
        return a
    }
}

// ---- Text ----

final class TextAnnotation: Annotation {
    var origin = CGPoint.zero
    var text = ""
    var background = false
    var editing = false      // waehrend der Bearbeitung zeichnet das Textfeld den Text selbst

    var fontSize: CGFloat { level == 0 ? 18 : level == 2 ? 40 : 26 }

    var padding: NSEdgeInsets {
        NSEdgeInsets(top: fontSize * 0.16, left: fontSize * 0.42, bottom: fontSize * 0.2, right: fontSize * 0.42)
    }

    var textColor: NSColor { background ? Annotation.contrast(color) : color }

    static func font(_ size: CGFloat) -> NSFont { NSFont.systemFont(ofSize: size, weight: .semibold) }

    func attributed(_ s: String) -> NSAttributedString {
        NSAttributedString(string: s.isEmpty ? " " : s, attributes: [.font: TextAnnotation.font(fontSize), .foregroundColor: textColor])
    }

    func textSize(_ s: String) -> CGSize {
        let b = attributed(s).boundingRect(with: CGSize(width: 100_000, height: 100_000), options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: ceil(b.width), height: ceil(b.height))
    }

    override var bounds: CGRect {
        let s = textSize(text)
        let p = padding
        let w = max(s.width, fontSize * 0.5)
        return CGRect(x: origin.x, y: origin.y, width: w + p.left + p.right, height: s.height + p.top + p.bottom)
    }

    override func render(_ ctx: RenderCtx) {
        let b = bounds
        if background {
            color.setFill()
            NSBezierPath(roundedRect: b, xRadius: fontSize * 0.28, yRadius: fontSize * 0.28).fill()
        }
        if editing || text.isEmpty { return }
        let p = padding
        attributed(text).draw(with: CGRect(x: origin.x + p.left, y: origin.y + p.top, width: b.width, height: b.height),
                              options: [.usesLineFragmentOrigin, .usesFontLeading])
    }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool { bounds.insetBy(dx: -tol, dy: -tol).contains(p) }

    override func offset(_ dx: CGFloat, _ dy: CGFloat) {
        origin.x += dx
        origin.y += dy
    }

    override func clone() -> Annotation {
        let a = base(TextAnnotation())
        a.origin = origin
        a.text = text
        a.background = background
        return a
    }
}

// ---- Nummerierte Schritte ----

final class NumberAnnotation: Annotation {
    var center = CGPoint.zero
    var number = 1

    var radius: CGFloat { level == 0 ? 12 : level == 2 ? 24 : 17 }

    override func render(_ ctx: RenderCtx) {
        let r = radius
        let circle = NSBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        color.setFill()
        circle.fill()
        circle.lineWidth = max(1.5, r * 0.12)
        NSColor(white: 1, alpha: 230.0 / 255).setStroke()
        circle.stroke()
        let s = NSAttributedString(string: String(number), attributes: [
            .font: NSFont.systemFont(ofSize: number >= 10 ? r * 0.95 : r * 1.15, weight: .bold),
            .foregroundColor: Annotation.contrast(color),
        ])
        let size = s.size()
        s.draw(at: CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2))
    }

    override var bounds: CGRect { CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2) }

    override func hit(_ p: CGPoint, _ tol: CGFloat) -> Bool { hypot(p.x - center.x, p.y - center.y) <= radius + tol }

    override func offset(_ dx: CGFloat, _ dy: CGFloat) {
        center.x += dx
        center.y += dy
    }

    override func clone() -> Annotation {
        let a = base(NumberAnnotation())
        a.center = center
        a.number = number
        return a
    }
}
