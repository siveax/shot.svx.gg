import AppKit
import ScreenCaptureKit

// Aufnehmen wie Capture.cs in Control, mit ScreenCaptureKit (macOS fragt einmal nach der Erlaubnis fuer
// Bildschirmaufnahmen). Fuer die Auswahl ein Standbild je Bildschirm (wie Snapshot.Take), dazu die Fenster
// darauf (CGWindowList, vorne zuerst). Ein Fenster allein kommt direkt von ScreenCaptureKit: mit runden
// Ecken und durchsichtigem Rand, auch wenn etwas davor liegt. Der Mauszeiger kommt getrennt dazu (ShotCursor).

// Standbild eines Bildschirms
struct ScreenShot {
    let displayID: CGDirectDisplayID
    let frame: CGRect      // Cocoa-Koordinaten in Punkten (Ursprung unten links des Hauptbildschirms)
    let scale: CGFloat
    let image: CGImage     // ohne Mauszeiger
    var withCursor: CGImage? = nil  // dasselbe mit dem Mauszeiger, nur wenn er auf diesem Bildschirm zu sehen war

    // Ausschnitt in Punkten (Cocoa) als Bild in Pixeln; cursor: mit dem Mauszeiger, falls er hier zu sehen war
    func crop(_ r: CGRect, cursor: Bool = false) -> ShotImage? {
        let src = cursor ? (withCursor ?? image) : image
        let local = CGRect(x: (r.minX - frame.minX) * scale, y: (frame.maxY - r.maxY) * scale, width: r.width * scale, height: r.height * scale)
        let px = local.integral.intersection(CGRect(x: 0, y: 0, width: src.width, height: src.height))
        guard px.width >= 1, px.height >= 1, let cg = src.cropping(to: px) else { return nil }
        return ShotImage(cg: cg, scale: scale)
    }

    // Dasselbe Standbild mit der Fassung samt Mauszeiger (ohne Zeiger oder wenn er woanders liegt: keine)
    func adding(_ c: ShotCursor?) -> ScreenShot {
        var s = self
        s.withCursor = c.flatMap { $0.draw(on: image, area: frame) }
        return s
    }

    // Pixel unter einem Punkt (Cocoa)
    func pixel(_ p: CGPoint) -> (x: Int, y: Int) {
        (Int(((p.x - frame.minX) * scale).rounded(.down)), Int(((frame.maxY - p.y) * scale).rounded(.down)))
    }
}

// Mauszeiger, wie er im Moment der Aufnahme war, getrennt vom Standbild (wie CursorShot in Capture.cs):
// ScreenCaptureKit nimmt ohne Zeiger auf (showsCursor = false), so laesst er sich ein- und ausblenden.
struct ShotCursor {
    let image: CGImage     // in Pixeln, im Massstab des Bildschirms, auf dem die Maus war
    let frame: CGRect      // Cocoa-Koordinaten in Punkten: Lage des Bildes, also Position minus Hotspot

    // Der Zeiger, den macOS gerade zeigt (egal welches Programm ihn setzt). Ohne Zeiger oder bei einem
    // Fehler: nil, nie ein Fehler bis zum Nutzer.
    @MainActor
    static func take() -> ShotCursor? {
        guard let cur = NSCursor.currentSystem else { return nil }
        let img = cur.image
        let size = img.size
        guard size.width >= 1, size.height >= 1, size.width <= 512, size.height <= 512 else { return nil }
        let p = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) } ?? NSScreen.main
        let scale = max(1, screen?.backingScaleFactor ?? 2)
        let pw = Int((size.width * scale).rounded(.up)), ph = Int((size.height * scale).rounded(.up))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // In voller Aufloesung des Bildschirms zeichnen: NSImage nimmt dafuer die passende Fassung (Retina)
        ctx.scaleBy(x: CGFloat(pw) / size.width, y: CGFloat(ph) / size.height)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        img.draw(in: CGRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        guard let cg = ctx.makeImage() else { return nil }
        // Hotspot zaehlt von oben links des Bildes, Cocoa von unten links
        let w = CGFloat(pw) / scale, h = CGFloat(ph) / scale
        let hx = cur.hotSpot.x * w / size.width, hy = cur.hotSpot.y * h / size.height
        return ShotCursor(image: cg, frame: CGRect(x: p.x - hx, y: p.y + hy - h, width: w, height: h))
    }

    // Zeichnet den Zeiger in ein Bild, das auf dem Bildschirm die Flaeche area zeigt (Cocoa, Punkte). Liegt er
    // nur teilweise darin, kommt nur dieser Teil hinein; liegt er daneben oder geht etwas schief: nil.
    func draw(on img: CGImage, area: CGRect) -> CGImage? {
        guard area.width > 0, area.height > 0, frame.intersects(area) else { return nil }
        let w = img.width, h = img.height
        guard w > 0, h > 0 else { return nil }
        let sx = CGFloat(w) / area.width, sy = CGFloat(h) / area.height
        let space = (img.colorSpace?.model == .rgb ? img.colorSpace : nil) ?? CGColorSpace(name: CGColorSpace.sRGB)
        // Undurchsichtige Bilder (Bildschirm) bleiben undurchsichtig, Fenster behalten ihre durchsichtigen Ecken
        let a = img.alphaInfo
        let opaque = a == CGImageAlphaInfo.none || a == .noneSkipFirst || a == .noneSkipLast
        let info = opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
        guard let cs = space, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info) else { return nil }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        // CGContext zaehlt wie Cocoa von unten links; auf ganze Pixel, damit der Zeiger scharf bleibt
        let dest = CGRect(x: ((frame.minX - area.minX) * sx).rounded(), y: ((frame.minY - area.minY) * sy).rounded(),
                          width: (frame.width * sx).rounded(), height: (frame.height * sy).rounded())
        ctx.interpolationQuality = .high
        ctx.draw(image, in: dest)
        return ctx.makeImage()
    }
}

struct ShotWindow {
    let id: CGWindowID
    let frame: CGRect      // Cocoa-Koordinaten in Punkten
    let title: String
    let owner: String
    let pid: pid_t
    let layer: Int

    var label: String { title.isEmpty ? owner : title }
}

@MainActor
enum ShotCapture {
    static var allowed: Bool { CGPreflightScreenCaptureAccess() }

    // Fragt macOS einmal nach der Erlaubnis (danach nur noch in den Systemeinstellungen)
    @discardableResult
    static func request() -> Bool { CGRequestScreenCaptureAccess() }

    static func openSettings() {
        if let u = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") { NSWorkspace.shared.open(u) }
    }

    // Quartz zaehlt von oben links des Hauptbildschirms, Cocoa von unten links
    static func cocoa(_ quartz: CGRect) -> CGRect {
        let h = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: quartz.minX, y: h - quartz.maxY, width: quartz.width, height: quartz.height)
    }

    static func displayID(_ s: NSScreen) -> CGDirectDisplayID? {
        (s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber).map { CGDirectDisplayID($0.uint32Value) }
    }

    // Bildschirm unter dem Mauszeiger
    static var mouseScreen: NSScreen? {
        let p = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) } ?? NSScreen.main
    }

    // Standbild aller Bildschirme in voller Aufloesung, ohne Mauszeiger
    static func snapshot(only: NSScreen? = nil) async throws -> [ScreenShot] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        var out: [ScreenShot] = []
        let screens = only.map { [$0] } ?? NSScreen.screens
        for screen in screens {
            guard let id = displayID(screen), let d = content.displays.first(where: { $0.displayID == id }) else { continue }
            let scale = screen.backingScaleFactor
            let cfg = SCStreamConfiguration()
            cfg.width = Int((screen.frame.width * scale).rounded())
            cfg.height = Int((screen.frame.height * scale).rounded())
            cfg.showsCursor = false
            cfg.captureResolution = .best
            let filter = SCContentFilter(display: d, excludingWindows: [])
            let img = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
            out.append(ScreenShot(displayID: id, frame: screen.frame, scale: scale, image: img))
        }
        if out.isEmpty { throw ShotError("Kein Bildschirm gefunden.") }
        return out
    }

    // Sichtbare Fenster, vorne zuerst: normale Fenster, Dock und Menueleiste. Nichts vom Schreibtisch,
    // nichts Unsichtbares und nichts, was der Window Server selbst zeichnet (ausser der Menueleiste).
    static func windows() -> [ShotWindow] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        var out: [ShotWindow] = []
        for w in list {
            let layer = (w[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0
            guard layer >= 0 && layer <= 25 else { continue }
            let alpha = (w[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            guard alpha > 0.01 else { continue }
            let owner = w[kCGWindowOwnerName as String] as? String ?? ""
            let title = w[kCGWindowName as String] as? String ?? ""
            if owner == "Window Server" && title != "Menubar" { continue }
            guard let bd = w[kCGWindowBounds as String] as? NSDictionary,
                  let q = CGRect(dictionaryRepresentation: bd as CFDictionary), q.width >= 8, q.height >= 8 else { continue }
            let id = CGWindowID((w[kCGWindowNumber as String] as? NSNumber)?.uint32Value ?? 0)
            let pid = pid_t((w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value ?? 0)
            out.append(ShotWindow(id: id, frame: cocoa(q), title: title == "Menubar" ? "Menüleiste" : title, owner: owner, pid: pid, layer: layer))
        }
        return out
    }

    // Vorderstes normales Fenster des Programms, das gerade vorne ist (Aktives Fenster aufnehmen)
    static func frontWindow() -> ShotWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let pid = app.processIdentifier
        return windows().first { $0.pid == pid && $0.layer == 0 }
    }

    // Ein Fenster allein, in der Aufloesung seines Bildschirms, ohne Schatten
    static func capture(window id: CGWindowID) async throws -> ShotImage {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let w = content.windows.first(where: { $0.windowID == id }) else { throw ShotError("Das Fenster ist nicht mehr da.") }
        let filter = SCContentFilter(desktopIndependentWindow: w)
        let scale = CGFloat(filter.pointPixelScale)
        let cfg = SCStreamConfiguration()
        cfg.width = max(1, Int((filter.contentRect.width * scale).rounded()))
        cfg.height = max(1, Int((filter.contentRect.height * scale).rounded()))
        cfg.showsCursor = false
        cfg.ignoreShadowsSingleWindow = true
        cfg.captureResolution = .best
        let img = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: cfg)
        return ShotImage(cg: img, scale: max(1, scale))
    }
}
