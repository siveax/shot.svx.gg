import Foundation
import AppKit
import ImageIO
import UniformTypeIdentifiers

// Bilder des Moduls Screenshots: eine Aufnahme ist ein CGImage in Pixeln, dazu der Massstab des Bildschirms
// (2 bei Retina). Gespeichert als PNG mit passender Aufloesung (144 dpi bei Retina, wie die Bildschirmfotos
// von macOS), so zeigen Vorschau und Co. sie in Originalgroesse.
struct ShotImage {
    let cg: CGImage
    var scale: CGFloat = 1

    var width: Int { cg.width }
    var height: Int { cg.height }

    var nsImage: NSImage {
        NSImage(cgImage: cg, size: NSSize(width: CGFloat(cg.width) / max(scale, 1), height: CGFloat(cg.height) / max(scale, 1)))
    }
}

enum ShotFiles {
    // ---- Dateien ----

    static func png(_ img: ShotImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        let dpi = 72 * max(img.scale, 1)
        let props: [CFString: Any] = [kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi]
        CGImageDestinationAddImage(dest, img.cg, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func jpeg(_ img: ShotImage) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        let props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: 0.92]
        CGImageDestinationAddImage(dest, img.cg, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    static func save(_ img: ShotImage, to path: String) throws {
        let jpg = path.lowercased().hasSuffix(".jpg") || path.lowercased().hasSuffix(".jpeg")
        guard let data = jpg ? jpeg(img) : png(img) else { throw ShotError("Bild ließ sich nicht umwandeln.") }
        let url = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    static func load(_ path: String) -> ShotImage? {
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        var scale: CGFloat = 1
        if let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any], let dpi = (p[kCGImagePropertyDPIWidth] as? NSNumber)?.doubleValue, dpi >= 100 {
            scale = (CGFloat(dpi) / 72).rounded()
        }
        return ShotImage(cg: cg, scale: max(1, scale))
    }

    static func image(from data: Data) -> ShotImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil), let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        return ShotImage(cg: cg, scale: 1)
    }

    // <Ordner>/<Jahr-Monat>/Shot_<Datum>_<Uhrzeit>.png, bei Gleichstand mit _2, _3, ...
    static func newCapturePath(folder: String, date: Date = Date()) -> String {
        let month = DateFormatter()
        month.locale = Locale(identifier: "en_US_POSIX")
        month.dateFormat = "yyyy-MM"
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        let dir = (folder as NSString).appendingPathComponent(month.string(from: date))
        let base = "Shot_" + stamp.string(from: date)
        var path = (dir as NSString).appendingPathComponent(base + ".png")
        var i = 2
        while FileManager.default.fileExists(atPath: path) {
            path = (dir as NSString).appendingPathComponent(base + "_\(i).png")
            i += 1
        }
        return path
    }

    static func defaultName(_ date: Date = Date(), prefix: String = "Shot_", ext: String = ".png") -> String {
        let stamp = DateFormatter()
        stamp.locale = Locale(identifier: "en_US_POSIX")
        stamp.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return prefix + stamp.string(from: date) + ext
    }

    static func fileSize(_ path: String) -> Int {
        ((try? FileManager.default.attributesOfItem(atPath: path))?[.size] as? NSNumber)?.intValue ?? 0
    }

    static func formatSize(_ bytes: Int) -> String {
        func f(_ v: Double, _ digits: Int) -> String {
            let n = NumberFormatter()
            n.locale = Locale(identifier: "de_AT")
            n.minimumFractionDigits = 0
            n.maximumFractionDigits = digits
            return n.string(from: NSNumber(value: v)) ?? String(v)
        }
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return f(Double(bytes) / 1024, 1) + " KB" }
        if bytes < 1024 * 1024 * 1024 { return f(Double(bytes) / 1024 / 1024, 1) + " MB" }
        return f(Double(bytes) / 1024 / 1024 / 1024, 2) + " GB"
    }

    static func mime(_ path: String) -> String {
        switch (path as NSString).pathExtension.lowercased() {
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "webp": return "image/webp"
        case "bmp": return "image/bmp"
        case "svg": return "image/svg+xml"
        case "heic": return "image/heic"
        case "mp4": return "video/mp4"
        case "webm": return "video/webm"
        case "mov": return "video/quicktime"
        case "mp3": return "audio/mpeg"
        case "wav": return "audio/wav"
        case "ogg": return "audio/ogg"
        case "pdf": return "application/pdf"
        case "zip": return "application/zip"
        case "txt", "log", "md": return "text/plain; charset=utf-8"
        case "json": return "application/json"
        default: return "application/octet-stream"
        }
    }

    static func isImage(_ path: String) -> Bool {
        ["png", "jpg", "jpeg", "gif", "bmp", "webp", "tif", "tiff", "heic"].contains((path as NSString).pathExtension.lowercased())
    }

    // ---- Zwischenablage (am Mac des Nutzers; Tests schreiben nie hinein) ----

    @MainActor
    static func copyImage(_ img: ShotImage) {
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        if let png = png(img) { item.setData(png, forType: .png) }
        if let tiff = img.nsImage.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        pb.writeObjects([item])
    }

    @MainActor
    static func copyText(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    // ---- Vorschaubilder ----

    static func thumbnail(path: String, maxPixel: Int = 450) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
        return thumbnail(src, maxPixel)
    }

    static func thumbnail(data: Data, maxPixel: Int = 450) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return thumbnail(src, maxPixel)
    }

    private static func thumbnail(_ src: CGImageSource, _ maxPixel: Int) -> CGImage? {
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    // ---- Farbe eines Pixels (als #RRGGBB in sRGB) ----

    static func hex(_ cg: CGImage, x: Int, y: Int) -> String {
        guard x >= 0, y >= 0, x < cg.width, y < cg.height, let one = cg.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return "#000000" }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return "#000000" }
        var px: [UInt8] = [0, 0, 0, 0]
        let ok: Bool = px.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(one, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        if !ok { return "#000000" }
        return String(format: "#%02X%02X%02X", px[0], px[1], px[2])
    }
}

// Pixel eines Bildes (RGBA, 8 Bit) fuer das Verpixeln im Editor; einmal je Bild erzeugt
final class ShotPixels {
    let width: Int
    let height: Int
    let data: [UInt8]

    init?(_ cg: CGImage) {
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: max(1, w * h * 4))
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let ok: Bool = buf.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        if !ok { return nil }
        width = w
        height = h
        data = buf
    }

    // Mosaik wie ImageUtil.Mosaic: Mittelwert je Block (Bildzeilen von oben), weich mit zweimal 3x3-Weichzeichner.
    // area in Bildpixeln von oben links; target ist die Flaeche, auf die das kleine Bild gezogen wird.
    func mosaic(area: CGRect, block b: Int, margin: Int, smooth: Bool) -> (CGImage, CGRect)? {
        let ax = Int(area.minX.rounded(.down)), ay = Int(area.minY.rounded(.down))
        let aw = Int(area.width.rounded(.up)), ah = Int(area.height.rounded(.up))
        guard aw > 0, ah > 0, width > 0, height > 0 else { return nil }
        let block = max(2, b)
        let x0 = ax - margin * block, y0 = ay - margin * block
        let cols = (aw + block - 1) / block + 2 * margin
        let rows = (ah + block - 1) / block + 2 * margin
        var px = [UInt8](repeating: 255, count: cols * rows * 4)
        for by in 0..<rows {
            for bx in 0..<cols {
                var sr = 0, sg = 0, sb = 0, n = 0
                for y in 0..<block {
                    let sy = min(height - 1, max(0, y0 + by * block + y))
                    let row = sy * width
                    for x in 0..<block {
                        let sx = min(width - 1, max(0, x0 + bx * block + x))
                        let i = (row + sx) * 4
                        sr += Int(data[i]); sg += Int(data[i + 1]); sb += Int(data[i + 2])
                        n += 1
                    }
                }
                let o = (by * cols + bx) * 4
                px[o] = UInt8(sr / n); px[o + 1] = UInt8(sg / n); px[o + 2] = UInt8(sb / n); px[o + 3] = 255
            }
        }
        if smooth {
            for _ in 0..<2 { px = ShotPixels.box3(px, cols, rows) }
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(px) as CFData),
              let img = CGImage(width: cols, height: rows, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: cols * 4, space: space,
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: provider, decode: nil,
                                shouldInterpolate: smooth, intent: .defaultIntent) else { return nil }
        return (img, CGRect(x: x0, y: y0, width: cols * block, height: rows * block))
    }

    private static func box3(_ src: [UInt8], _ w: Int, _ h: Int) -> [UInt8] {
        var dst = src
        for y in 0..<h {
            for x in 0..<w {
                var r = 0, g = 0, b = 0, n = 0
                for dy in -1...1 {
                    let yy = min(h - 1, max(0, y + dy))
                    for dx in -1...1 {
                        let xx = min(w - 1, max(0, x + dx))
                        let i = (yy * w + xx) * 4
                        r += Int(src[i]); g += Int(src[i + 1]); b += Int(src[i + 2]); n += 1
                    }
                }
                let o = (y * w + x) * 4
                dst[o] = UInt8(r / n); dst[o + 1] = UInt8(g / n); dst[o + 2] = UInt8(b / n); dst[o + 3] = 255
            }
        }
        return dst
    }
}
