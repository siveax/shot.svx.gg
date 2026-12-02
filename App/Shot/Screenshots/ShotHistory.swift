import Foundation
import Observation

// Verlauf wie History.cs in Control: eine Aufnahme (mit Datei) und/oder ein Upload (mit Link), neueste
// zuerst, hoechstens 1000. Liegt in ~/Library/Application Support/Shot/history.json.

@Observable
@MainActor
final class ShotItem: Identifiable {
    let id: String
    var time: Date
    var kind: String          // image | text | file | link
    var filePath: String      // lokale Datei, falls vorhanden
    var name: String
    var size: Int
    var width: Int
    var height: Int
    var url: String
    var rawUrl: String
    var deleteUrl: String
    var remoteId: String
    var preview: String       // Anfang des Textes bzw. Ziel eines Kurzlinks

    init(kind: String = "image", filePath: String = "", name: String = "", size: Int = 0, width: Int = 0, height: Int = 0, time: Date = Date()) {
        id = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        self.time = time
        self.kind = kind
        self.filePath = filePath
        self.name = name
        self.size = size
        self.width = width
        self.height = height
        url = ""
        rawUrl = ""
        deleteUrl = ""
        remoteId = ""
        preview = ""
    }

    init(_ d: [String: Any]) {
        func s(_ k: String) -> String { d[k] as? String ?? "" }
        func n(_ k: String) -> Int { (d[k] as? NSNumber)?.intValue ?? 0 }
        let i = s("id")
        id = i.isEmpty ? UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased() : i
        time = ShotItem.parse(s("time")) ?? Date()
        let k = s("kind")
        kind = k.isEmpty ? "image" : k
        filePath = s("file")
        name = s("name")
        size = n("size")
        width = n("width")
        height = n("height")
        url = s("url")
        rawUrl = s("raw")
        deleteUrl = s("delete")
        remoteId = s("remoteId")
        preview = s("preview")
    }

    var dict: [String: Any] {
        ["id": id, "time": ShotItem.iso.string(from: time), "kind": kind, "file": filePath, "name": name, "size": size,
         "width": width, "height": height, "url": url, "raw": rawUrl, "delete": deleteUrl, "remoteId": remoteId, "preview": preview]
    }

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static func parse(_ s: String) -> Date? {
        if s.isEmpty { return nil }
        if let d = iso.date(from: s) { return d }
        let f = ISO8601DateFormatter()
        return f.date(from: s)
    }

    var isUploaded: Bool { !url.isEmpty }

    var hasFile: Bool { !filePath.isEmpty && FileManager.default.fileExists(atPath: filePath) }

    // Link fuer die Zwischenablage: Ansichtsseite oder direkt die Datei (Einstellung)
    var link: String {
        if AppModel.shared.shot.settings.linkKind == "raw" && !rawUrl.isEmpty { return rawUrl }
        return url
    }

    func apply(_ r: ShotUpload) {
        url = r.url
        rawUrl = r.raw
        deleteUrl = r.delete
        remoteId = r.id
    }
}

@Observable
@MainActor
final class ShotHistory {
    private static let maxItems = 1000
    private(set) var items: [ShotItem] = []

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? URL(fileURLWithPath: NSHomeDirectory())
        return base.appendingPathComponent("Shot", isDirectory: true)
    }

    private var file: URL { ShotHistory.folder.appendingPathComponent("history.json") }

    func load() {
        items = []
        guard let data = try? Data(contentsOf: file),
              let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return }
        items = arr.map { ShotItem($0) }
    }

    func add(_ item: ShotItem) {
        items.removeAll { $0 === item }
        items.insert(item, at: 0)
        if items.count > ShotHistory.maxItems { items.removeLast(items.count - ShotHistory.maxItems) }
        save()
    }

    // Eintrag geaendert (Link, Groesse, Datei): speichern; neu, falls er noch fehlt
    func update(_ item: ShotItem) {
        if !items.contains(where: { $0 === item }) { items.insert(item, at: 0) }
        save()
    }

    func remove(_ item: ShotItem) {
        let before = items.count
        items.removeAll { $0 === item }
        if items.count != before { save() }
    }

    func clear() {
        items = []
        save()
    }

    func contains(_ item: ShotItem) -> Bool { items.contains { $0 === item } }

    func find(file path: String) -> ShotItem? {
        items.first { $0.filePath.caseInsensitiveCompare(path) == .orderedSame }
    }

    private func save() {
        let list = items.map { $0.dict }
        do {
            try FileManager.default.createDirectory(at: ShotHistory.folder, withIntermediateDirectories: true)
            let data = try JSONSerialization.data(withJSONObject: list, options: [.prettyPrinted])
            try data.write(to: file, options: .atomic)
        } catch {
            NSLog("Shot: Verlauf nicht gespeichert: %@", error.localizedDescription)
        }
    }
}
