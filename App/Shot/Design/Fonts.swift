import SwiftUI
import CoreText

// Schriften aus dem App-Paket (Contents/Resources/Fonts, legt tools/fonts.sh beim Bauen hinein): Lexend
// fuer Text und Zahlen wie in Control, Lucide fuer die Symbole. Fehlen sie (ohne Netz gebaut), nimmt
// die App die Systemschrift und SF Symbols.
enum Fonts {
    // Dateiname ohne Endung -> PostScript-Name der Schrift
    private(set) static var names: [String: String] = [:]

    static func register() {
        guard names.isEmpty, let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: "Fonts") else { return }
        for url in urls {
            guard let provider = CGDataProvider(url: url as CFURL), let font = CGFont(provider) else { continue }
            var error: Unmanaged<CFError>?
            _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
            if let ps = font.postScriptName {
                names[url.deletingPathExtension().lastPathComponent] = ps as String
            }
        }
    }

    static var lucide: String? { names["lucide"] }

    static func lexend(_ weight: Font.Weight) -> String? {
        let file: String
        if weight == .bold || weight == .heavy || weight == .black {
            file = "Lexend-Bold"
        } else if weight == .semibold {
            file = "Lexend-SemiBold"
        } else if weight == .medium {
            file = "Lexend-Medium"
        } else {
            file = "Lexend-Regular"
        }
        return names[file] ?? (file == "Lexend-Regular" ? nil : names["Lexend-Regular"])
    }
}

extension Font {
    // Lexend in fester Groesse (Punkte wie die Pixel von Control unter Windows bei 100 %)
    static func lex(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if let n = Fonts.lexend(weight) { return .custom(n, fixedSize: size) }
        return .system(size: size, weight: weight)
    }

    // Seitentitel und Marke in Georgia (wie in Control)
    static func serif(_ size: CGFloat) -> Font {
        .custom("Georgia", fixedSize: size)
    }

    // Befehle, Pfade, Ergebnisse (Cascadia Mono unter Windows, hier SF Mono)
    static func mono(_ size: CGFloat) -> Font {
        .system(size: size, design: .monospaced)
    }
}
