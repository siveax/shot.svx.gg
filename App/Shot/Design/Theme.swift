import SwiftUI

// Farben aus App/res/Theme.xaml von Control, Wert fuer Wert (1 zu 1 wie unter Windows). Immer dunkel.
extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }

    // "#rrggbb"; Ungueltiges faellt auf Blau zurueck
    init(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 6, let v = UInt32(s, radix: 16) {
            self.init(hex: v)
        } else {
            self.init(hex: 0x4F8CFF)
        }
    }
}

// Alpha wie in XAML (#14FFFFFF und so weiter): Anteil von 255
private func a(_ v: Int) -> Double { Double(v) / 255 }

enum Theme {
    static let bg = Color(hex: 0x151515)
    static let sidebar = Color(hex: 0x111111)
    static let canvas = Color(hex: 0x101010)
    static let well = Color(hex: 0x121212)
    static let card = Color(hex: 0x1E1E1E)
    static let cardHover = Color(hex: 0x242424)
    static let cardPressed = Color(hex: 0x1B1B1B)
    static let cardStroke = Color(hex: 0x2A2A2A)
    static let cardStrokeHover = Color(hex: 0x383838)
    static let control = Color(hex: 0x232323)
    static let controlHover = Color(hex: 0x2A2A2A)
    static let controlPressed = Color(hex: 0x1F1F1F)
    static let controlStroke = Color(hex: 0x333333)
    static let controlStrokeHover = Color(hex: 0x474747)
    static let input = Color(hex: 0x181818)
    static let inputStroke = Color(hex: 0x303030)
    static let subtleHover = Color.white.opacity(a(0x0F))
    static let subtlePressed = Color.white.opacity(a(0x08))
    static let subtleSelected = Color.white.opacity(a(0x17))
    static let navSelected = Color(hex: 0x262626)
    static let divider = Color.white.opacity(a(0x10))
    static let flyout = Color(hex: 0x1C1C1C)
    static let flyoutStroke = Color(hex: 0x303030)
    static let line = Color(hex: 0x222222)          // Strich zwischen Seitenleiste, Kopf und Seite
    static let fg = Color(hex: 0xEDEDED)
    static let muted = Color(hex: 0xA3A3A3)
    static let dim = Color(hex: 0x787878)
    static let disabled = Color(hex: 0x525252)
    static let accent = Color(hex: 0x5B8DEF)
    static let accentHover = Color(hex: 0x6E9BF2)
    static let accentPressed = Color(hex: 0x4E7FE0)
    static let accentSoft = Color(hex: 0x5B8DEF, alpha: a(0x2B))
    static let accentFaint = Color(hex: 0x5B8DEF, alpha: a(0x14))
    static let accentStroke = Color(hex: 0x5B8DEF, alpha: a(0xA6))
    static let accentText = Color(hex: 0x8DB3FF)
    static let danger = Color(hex: 0xF28B82)
    static let dangerFill = Color(hex: 0xE5484D)
    static let dangerSoft = Color(hex: 0xE5484D, alpha: a(0x2B))
    static let dangerStroke = Color(hex: 0xE5484D, alpha: a(0x8C))
    static let success = Color(hex: 0x4FC48A)
    static let successSoft = Color(hex: 0x4FC48A, alpha: a(0x2B))
    static let successStroke = Color(hex: 0x4FC48A, alpha: a(0x80))
    static let caution = Color(hex: 0xEDB04A)
    static let cautionSoft = Color(hex: 0xEDB04A, alpha: a(0x2B))
    static let cautionStroke = Color(hex: 0xEDB04A, alpha: a(0x80))
    static let term = Color(hex: 0x0D0D0D)          // Konsole
    static let column = Color(hex: 0x1A1A1A)        // Liste in den Aufgaben

    static let radius: CGFloat = 10
}

// Zustand eines Moduls (ModuleLevel in Control): Punkt, Hinweise, Zaehler
enum Level: Equatable {
    case none, idle, ok, warn, bad

    // Farbe des Punkts (LevelBrush): gruen, gelb, rot, sonst grau
    var dot: Color {
        switch self {
        case .ok: return Theme.success
        case .warn: return Theme.caution
        case .bad: return Theme.danger
        default: return Theme.dim
        }
    }

    // Farbe von Hinweisen und Plaketten (LevelColor): ohne Zustand das Blau von Control
    var tone: Color {
        self == .none ? Theme.accent : dot
    }
}
