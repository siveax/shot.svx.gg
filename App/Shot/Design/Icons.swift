import SwiftUI

// Symbole: Codepunkte der Lucide-Schrift, genau die, auf die Control unter Windows seine Symbole umsetzt
// (Ui.cs, Tabelle "lucide"). Ohne Schrift springt das passende SF Symbol ein.
enum Ic: UInt32 {
    // Navigation und Module
    case home = 0xE104, camera = 0xE068, shield = 0xE15B, tasks = 0xE1CF, upload = 0xE19D, settings = 0xE157, cctv = 0xE581, calendarClock = 0xE303
    case terminal = 0xE209
    // Allgemein
    case add = 0xE140, refresh = 0xE148, open = 0xE0BD, folder = 0xE0DC, folderPlus = 0xE0DE, close = 0xE1B1
    case chevronRight = 0xE073, chevronLeft = 0xE072, chevronDown = 0xE071, chevronUp = 0xE074, more = 0xE0BA
    case trash = 0xE18D, edit = 0xE1F8, copy = 0xE0A2, key = 0xE4A7, link = 0xE107, undo = 0xE2A0, archive = 0xE045
    case play = 0xE13F, stop = 0xE16A, swap = 0xE249, arrowUp = 0xE04E, arrowDown = 0xE046, login = 0xE110
    case globe = 0xE0EB, info = 0xE0FE, warn = 0xE192, error = 0xE07B, ok = 0xE225, check = 0xE070, help = 0xE082
    case send = 0xE155, search = 0xE154, code = 0xE0E9, save = 0xE150, user = 0xE46C, users = 0xE1A3, phone = 0xE166
    case history = 0xE1F4, power = 0xE143, volume = 0xE1AA, zoomIn = 0xE1B5, crop = 0xE0AF
    // Ausschnitt eines Diagramms (wie Ui.IcZoomOut, Ui.IcFit unter Windows)
    case zoomOut = 0xE1B6, fit = 0xE256
    // Smokeping (wie BUi.IcRadar in Control 1.86.2): radar statt activity, das hat schon Netzwerk
    case radar = 0xE49B
    // Screenshots
    case region = 0xE1CA, screen = 0xE120, window = 0xE42A, file = 0xE0C4, paste = 0xE089, image = 0xE0F9
    // Aufgaben
    case calendar = 0xE067, bell = 0xE05D, tag = 0xE182, comment = 0xE11A, lines = 0xE041, passkey = 0xE2CA
    case hide = 0xE0BF, show = 0xE0BE, reopen = 0xE14B, board = 0xE4E0, circle = 0xE07A
    // Menues (wie Ui.cs seit Menus.cs): in Ordner, Pause
    case folderInput = 0xE337, pause = 0xE131
    // Dienstplan (wie Ui.cs seit dem 16.11.2026): Woche, Stunden, Uhr, Fahrzeug, Pause, Pfeil nach rechts, Abmelden
    case calendarDays = 0xE2B8, timer = 0xE1DF, clock = 0xE24F, car = 0xE1D4, coffee = 0xE09A, arrowRight = 0xE04D, logout = 0xE111
    // Aufgaben nativ (wie Ui.cs seit dem 16.11.2026, gegen lucide 0.469.0 geprueft): flag, hash, palette, sun,
    // calendar-x, bookmark, sliders-horizontal, square-kanban, server, keyboard, image-plus, list-todo, inbox
    case flag = 0xE0D6, hash = 0xE0F2, palette = 0xE1DC, sun = 0xE17B, calendarX = 0xE2BD, bookmark = 0xE064
    case sliders = 0xE299, kanban = 0xE173, server = 0xE156, keyboard = 0xE283, imagePlus = 0xE1F6, listTodo = 0xE4C7
    case inbox = 0xE0FA
    // Serverboerse nativ (wie Ui.cs seit dem 17.11.2026, gegen lucide 0.469.0 geprueft): zap, cpu, memory-stick,
    // hard-drive, map-pin, at-sign, user, mail, message-circle, bell-ring, bell-off, sticky-note, arrow-up-down,
    // badge-percent, shopping-cart, bell-plus, circle-x, list, activity, database
    case zap = 0xE1B3, cpu = 0xE0AD, memory = 0xE449, hardDrive = 0xE0F0, mapPin = 0xE114, atSign = 0xE052
    case person = 0xE19E, mail = 0xE112, message = 0xE119, bellRing = 0xE223, bellOff = 0xE05E, note = 0xE302
    case sort = 0xE380, percent = 0xE47E, cart = 0xE15F, bellPlus = 0xE1F0, circleX = 0xE088, list = 0xE10B
    case activity = 0xE038, database = 0xE0B1
    // Dateien im Upload nativ (wie Ui.cs seit dem 17.11.2026, gegen lucide 0.469.0 geprueft): lock, folder-open, file-text,
    // file-code, file-plus, redo-2, scissors
    case lock = 0xE10E, folderOpen = 0xE246, fileText = 0xE0D0, fileCode = 0xE0C7, filePlus = 0xE0CD, redo = 0xE29F
    case cut = 0xE151
    // Kameras nativ (wie Ui.cs seit Control 1.75.1, gegen lucide 0.469.0 geprueft): skip-back, skip-forward, volume-x, maximize,
    // minimize, minus
    case skipBack = 0xE162, skipForward = 0xE163, volumeOff = 0xE1AB, maximize = 0xE115, minimize = 0xE11D, minus = 0xE11F
    // Abo fixieren (wie Ui.cs seit Control 1.77, gegen lucide 0.469.0 geprueft): pin
    case pin = 0xE258

    var symbol: String {
        switch self {
        case .home: return "square.grid.2x2"
        case .camera: return "camera"
        case .shield: return "shield"
        case .tasks: return "checklist"
        case .upload: return "square.and.arrow.up"
        case .settings: return "gearshape"
        case .cctv: return "video"
        case .calendarClock: return "calendar.badge.clock"
        case .terminal: return "terminal"
        case .add: return "plus"
        case .refresh: return "arrow.clockwise"
        case .open: return "arrow.up.right.square"
        case .folder: return "folder"
        case .folderPlus: return "folder.badge.plus"
        case .close: return "xmark"
        case .chevronRight: return "chevron.right"
        case .chevronLeft: return "chevron.left"
        case .chevronDown: return "chevron.down"
        case .chevronUp: return "chevron.up"
        case .more: return "ellipsis"
        case .trash: return "trash"
        case .edit: return "pencil"
        case .copy: return "doc.on.doc"
        case .key: return "key"
        case .link: return "link"
        case .undo: return "arrow.uturn.backward"
        case .archive: return "archivebox"
        case .play: return "play"
        case .stop: return "stop"
        case .swap: return "arrow.left.arrow.right"
        case .arrowUp: return "arrow.up"
        case .arrowDown: return "arrow.down"
        case .login: return "arrow.right.to.line"
        case .globe: return "globe"
        case .info: return "info.circle"
        case .warn: return "exclamationmark.triangle"
        case .error: return "exclamationmark.circle"
        case .ok: return "checkmark.circle"
        case .check: return "checkmark"
        case .help: return "questionmark.circle"
        case .send: return "paperplane"
        case .search: return "magnifyingglass"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .save: return "square.and.arrow.down"
        case .user: return "person"
        case .users: return "person.2"
        case .phone: return "iphone"
        case .history: return "clock.arrow.circlepath"
        case .power: return "power"
        case .volume: return "speaker.wave.2"
        case .zoomIn: return "plus.magnifyingglass"
        case .zoomOut: return "minus.magnifyingglass"
        case .fit: return "arrow.up.left.and.arrow.down.right"
        case .radar: return "dot.radiowaves.left.and.right"
        case .crop: return "crop"
        case .region: return "rectangle.dashed"
        case .screen: return "display"
        case .window: return "macwindow"
        case .file: return "doc"
        case .paste: return "doc.on.clipboard"
        case .image: return "photo"
        case .calendar: return "calendar"
        case .bell: return "bell"
        case .tag: return "tag"
        case .comment: return "bubble.left"
        case .lines: return "text.alignleft"
        case .passkey: return "person.badge.key"
        case .hide: return "eye.slash"
        case .show: return "eye"
        case .reopen: return "arrow.counterclockwise"
        case .board: return "rectangle.split.3x1"
        case .circle: return "circle"
        case .folderInput: return "tray.and.arrow.down"
        case .pause: return "pause"
        case .calendarDays: return "calendar"
        case .timer: return "timer"
        case .clock: return "clock"
        case .car: return "car"
        case .coffee: return "cup.and.saucer"
        case .arrowRight: return "arrow.right"
        case .logout: return "rectangle.portrait.and.arrow.right"
        case .flag: return "flag"
        case .hash: return "number"
        case .palette: return "paintpalette"
        case .sun: return "sun.max"
        case .calendarX: return "calendar.badge.minus"
        case .bookmark: return "bookmark"
        case .sliders: return "slider.horizontal.3"
        case .kanban: return "rectangle.split.3x1"
        case .server: return "server.rack"
        case .keyboard: return "keyboard"
        case .imagePlus: return "photo.badge.plus"
        case .listTodo: return "checklist"
        case .inbox: return "tray"
        case .zap: return "bolt"
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .hardDrive: return "internaldrive"
        case .mapPin: return "mappin.and.ellipse"
        case .atSign: return "at"
        case .person: return "person"
        case .mail: return "envelope"
        case .message: return "message"
        case .bellRing: return "bell.and.waves.left.and.right"
        case .bellOff: return "bell.slash"
        case .note: return "note.text"
        case .sort: return "arrow.up.arrow.down"
        case .percent: return "percent"
        case .cart: return "cart"
        case .bellPlus: return "bell.badge"
        case .circleX: return "xmark.circle"
        case .list: return "list.bullet"
        case .activity: return "waveform.path.ecg"
        case .database: return "cylinder"
        case .lock: return "lock"
        case .folderOpen: return "folder"
        case .fileText: return "doc.text"
        case .fileCode: return "curlybraces"
        case .filePlus: return "doc.badge.plus"
        case .redo: return "arrow.uturn.forward"
        case .cut: return "scissors"
        case .skipBack: return "gobackward.10"
        case .skipForward: return "goforward.10"
        case .volumeOff: return "speaker.slash"
        case .maximize: return "arrow.up.left.and.arrow.down.right"
        case .minimize: return "arrow.down.right.and.arrow.up.left"
        case .minus: return "minus"
        case .pin: return "pin"
        }
    }
}

struct Icon: View {
    let ic: Ic
    var size: CGFloat

    init(_ ic: Ic, size: CGFloat = 16) {
        self.ic = ic
        self.size = size
    }

    var body: some View {
        if let f = Fonts.lucide, let u = Unicode.Scalar(ic.rawValue) {
            Text(String(Character(u)))
                .font(.custom(f, fixedSize: size))
                .accessibilityHidden(true)
        } else {
            Image(systemName: ic.symbol)
                .font(.system(size: size * 0.86, weight: .regular))
                .accessibilityHidden(true)
        }
    }
}

// Die Marke von Shot: blaues Quadrat mit Verlauf (die Farben von Control), darin weiss die vier Ecken eines
// Ausschnitts und der Punkt in der Mitte
struct BrandMark: View {
    var size: CGFloat = 28

    var body: some View {
        // Zeichen 20 von 28 Punkten, Strich 6 im 64er Feld
        let inner = size * 0.714
        RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: 0x7AA7F7), Color(hex: 0x3C6CD8)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .overlay {
                ZStack {
                    BrandCorners().stroke(Color.white, style: StrokeStyle(lineWidth: 6 * inner / 64, lineCap: .round, lineJoin: .round))
                    BrandDot().fill(Color.white)
                }
                .frame(width: inner, height: inner)
            }
            .shadow(color: Color(hex: 0x3C6CD8, alpha: 0.4), radius: size * 0.5)
    }
}

// Die vier Ecken des Ausschnitts im 64er Feld: Quadrat von 11 bis 53, jeder Schenkel 13 lang
private struct BrandCorners: Shape {
    func path(in r: CGRect) -> Path {
        let k = r.width / 64
        let a: CGFloat = 11
        let b: CGFloat = 53
        let l: CGFloat = 13
        var p = Path()
        p.move(to: CGPoint(x: r.minX + a * k, y: r.minY + (a + l) * k))
        p.addLine(to: CGPoint(x: r.minX + a * k, y: r.minY + a * k))
        p.addLine(to: CGPoint(x: r.minX + (a + l) * k, y: r.minY + a * k))
        p.move(to: CGPoint(x: r.minX + (b - l) * k, y: r.minY + a * k))
        p.addLine(to: CGPoint(x: r.minX + b * k, y: r.minY + a * k))
        p.addLine(to: CGPoint(x: r.minX + b * k, y: r.minY + (a + l) * k))
        p.move(to: CGPoint(x: r.minX + b * k, y: r.minY + (b - l) * k))
        p.addLine(to: CGPoint(x: r.minX + b * k, y: r.minY + b * k))
        p.addLine(to: CGPoint(x: r.minX + (b - l) * k, y: r.minY + b * k))
        p.move(to: CGPoint(x: r.minX + (a + l) * k, y: r.minY + b * k))
        p.addLine(to: CGPoint(x: r.minX + a * k, y: r.minY + b * k))
        p.addLine(to: CGPoint(x: r.minX + a * k, y: r.minY + (b - l) * k))
        return p
    }
}

// Der Punkt in der Mitte (Kreis 32/32, Radius 6 im 64er Feld)
private struct BrandDot: Shape {
    func path(in r: CGRect) -> Path {
        let k = r.width / 64
        return Path(ellipseIn: CGRect(x: r.minX + (32 - 6) * k, y: r.minY + (32 - 6) * k, width: 12 * k, height: 12 * k))
    }
}
