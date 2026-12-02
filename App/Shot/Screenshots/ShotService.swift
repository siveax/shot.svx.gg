import SwiftUI
import AppKit
import Observation

// Das Modul Screenshots wie ShotApp (App.cs) in Control: Tastenkuerzel, Aufnahmen, Speichern, stilles
// Hochladen im Hintergrund, Links, Kurzlinks, Zwischenablage, Editor. Ablauf und Texte wie dort.
@Observable
@MainActor
final class ShotService {
    let settings = ShotSettings()
    let history = ShotHistory()
    let hud = ShotHud()
    private(set) var hotkeyOk: [String: Bool] = [:]
    private(set) var serverOk: Bool?            // nil: wird geprueft
    private(set) var serverText = "Noch nicht geprüft"
    private(set) var allowed = true             // Bildschirmaufnahme erlaubt
    private(set) var running = false

    @ObservationIgnored private var capturing = false
    @ObservationIgnored private var lastImage: ShotImage?
    @ObservationIgnored private var lastItem: ShotItem?
    @ObservationIgnored private var silent: [String: SilentJob] = [:]
    @ObservationIgnored private var uploadTask: Task<Void, Never>?
    @ObservationIgnored private var editors: [ShotEditor] = []
    @ObservationIgnored private var retry: Timer?
    @ObservationIgnored private var hotkeysSuspended = false

    // Laufender stiller Upload eines Eintrags; es zaehlt nur der neueste
    final class SilentJob {
        var task: Task<Void, Never>?
    }

    // ---- Start und Ende (Modul an/aus) ----

    func start() {
        guard !running else { return }
        running = true
        history.load()
        allowed = ShotCapture.allowed
        ShotHotkeys.shared.fire = { [weak self] action in self?.run(action) }
        registerHotkeys()
        // Finder-Dienst erst, wenn die App steht (start() laeuft schon beim Anlegen des AppModel)
        DispatchQueue.main.async {
            NSApp.servicesProvider = ShotFinderService.shared
            NSUpdateDynamicServices()
        }
        checkServer()
    }

    func stop() {
        running = false
        retry?.invalidate()
        retry = nil
        ShotHotkeys.shared.unregisterAll()
        ShotHotkeys.shared.fire = nil
        hotkeyOk = [:]
        for e in editors { e.close(force: false) }
    }

    // Kein Punkt am Symbol (wie in Control); nur ohne Erlaubnis fuer Bildschirmaufnahmen eine Warnung
    var level: Level { running && !allowed ? .warn : .none }

    var stateText: String {
        if !running { return "Aus" }
        if !allowed { return "Bildschirmaufnahme nicht erlaubt" }
        let b = blockedHotkeys
        if b > 0 { return b == 1 ? "1 Tastenkürzel ist belegt" : "\(b) Tastenkürzel sind belegt" }
        let k = settings.hotkey("region")
        return k.isEmpty ? "Bereit" : "Bereich aufnehmen mit " + k
    }

    // ---- Tastenkuerzel ----

    static func key(_ action: String, _ hk: Hotkey) -> String { action + "|\(hk.mods):\(hk.key)" }

    var blockedHotkeys: Int { hotkeyOk.values.filter { !$0 }.count }

    func isBlocked(_ action: String, _ hk: Hotkey) -> Bool { hotkeyOk[ShotService.key(action, hk)] == false }

    func registerHotkeys() {
        guard running else { return }
        hotkeysSuspended = false
        ShotHotkeys.shared.unregisterAll()
        var ok: [String: Bool] = [:]
        for id in ShotSettings.hotkeyIds {
            for hk in settings.hotkeys(id) {
                ok[ShotService.key(id, hk)] = ShotHotkeys.shared.register(hk, action: id)
            }
        }
        hotkeyOk = ok
        retry?.invalidate()
        retry = nil
        // Belegte Kuerzel (etwa noch von Shottr) spaeter erneut versuchen
        if blockedHotkeys > 0 {
            retry = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self = self, !self.hotkeysSuspended, self.blockedHotkeys > 0 else { return }
                    self.registerHotkeys()
                }
            }
        }
    }

    // Beim Aufnehmen eines neuen Kuerzels: alle frei, sonst loest das alte gleich aus
    func suspendHotkeys() {
        hotkeysSuspended = true
        ShotHotkeys.shared.unregisterAll()
    }

    func run(_ id: String, delay: Double = 0) {
        switch id {
        case "region": captureRegion("copy", delay)
        case "regionUpload": captureRegion("upload", delay)
        case "regionEdit": captureRegion("edit", delay)
        case "window": after(delay) { $0.captureWindow() }
        case "screen": after(delay) { $0.captureScreen() }
        case "uploadClipboard": uploadClipboard()
        case "uploadLast": uploadLast()
        case "shortenClipboard": shortenClipboard()
        case "editLast": editLast()
        default: break
        }
    }

    private func after(_ seconds: Double, _ work: @escaping (ShotService) -> Void) {
        if seconds <= 0 {
            work(self)
            return
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if let s = self { work(s) }
        }
    }

    // Aufnahme aus dem Hauptfenster: die App erst wegraeumen (wie CaptureFromMain)
    func captureFromMain(_ id: String) {
        var delay = 0.0
        if NSApp.isActive && NSApp.windows.contains(where: { $0.isVisible && $0.level == .normal && !($0 is NSPanel) }) {
            NSApp.hide(nil)
            delay = 0.35
        }
        run(id, delay: delay)
    }

    // Aus der Menueleiste: deren Fenster zu, dann los
    func captureFromFlyout(_ id: String) {
        NSApp.keyWindow?.close()
        if id == "uploadLast" {
            uploadLast()
            return
        }
        run(id, delay: 0.25)
    }

    // ---- Aufnehmen ----

    // Ohne Erlaubnis fragt macOS beim ersten Mal selbst; danach nur noch in den Systemeinstellungen
    private func ensureAllowed() -> Bool {
        if ShotCapture.allowed {
            allowed = true
            return true
        }
        allowed = false
        ShotCapture.request()
        sound(.error)
        hud.fail("Bildschirmaufnahme nicht erlaubt",
                 "In den Systemeinstellungen unter Datenschutz und Sicherheit, Bildschirm- und Systemaudioaufnahme Shot einschalten und Shot neu starten. Klick öffnet die Einstellung.",
                 tap: { ShotCapture.openSettings() })
        return false
    }

    // mode: copy | upload | edit
    func captureRegion(_ mode: String, _ delay: Double = 0) {
        guard !capturing else { return }
        capturing = true
        Task {
            if delay > 0 { try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            guard self.ensureAllowed() else {
                self.capturing = false
                return
            }
            self.hud.hideNow()
            let wins = self.settings.detectWindows || self.settings.snapEdges ? ShotCapture.windows() : []
            // Mauszeiger immer merken (ob er aufs Bild kommt, entscheidet erst die Auswahl), und zwar jetzt:
            // danach zeigt die Auswahl ihr eigenes Fadenkreuz
            let pointer = ShotCursor.take()
            let shots: [ScreenShot]
            do {
                shots = try await ShotCapture.snapshot().map { $0.adding(pointer) }
            } catch {
                self.capturing = false
                self.fail("Aufnahme fehlgeschlagen", error.localizedDescription)
                return
            }
            let st = self.settings
            let ov = RegionOverlay(shots: shots, windows: wins, detect: st.detectWindows, snapEdges: st.snapEdges, magnifier: st.magnifier,
                                   cursor: st.cursorInShot) { r in
                self.overlayDone(r, mode, pointer)
            }
            ov.keepFront = { [weak self] r in r.color == nil && (self?.opensEditor(mode) ?? false) }
            ov.cursorChanged = { [weak self] on in self?.settings.cursorInShot = on }
            ov.show()
        }
    }

    // Zeiger in ein Bild zeichnen, das auf dem Bildschirm die Flaeche area zeigt (Cocoa, Punkte). Ohne Zeiger,
    // daneben oder bei einem Fehler bleibt das Bild, wie es ist: lieber ohne Zeiger als gar keins.
    private static func withPointer(_ img: ShotImage, _ pointer: ShotCursor?, _ area: CGRect) -> ShotImage {
        guard let p = pointer, let cg = p.draw(on: img.cg, area: area) else { return img }
        return ShotImage(cg: cg, scale: img.scale)
    }

    private func overlayDone(_ r: OverlayResult?, _ mode: String, _ pointer: ShotCursor?) {
        capturing = false
        guard let r = r else { return }
        if let c = r.color {
            ShotFiles.copyText(c)
            sound(.copied)
            hud.ok("Farbe " + c + " kopiert")
            return
        }
        // Ein Fenster per Klick: direkt vom Fenster (runde Ecken, auch wenn etwas davor lag); der Mauszeiger
        // aus dem Moment der Aufnahme kommt dazu, wenn er in der Auswahl zu sehen war
        if let w = r.window, w.layer == 0 {
            let fallback = r.shot?.crop(r.rect, cursor: r.cursor)
            let shown = r.cursor ? pointer : nil
            Task {
                var img: ShotImage?
                do {
                    let raw = try await ShotCapture.capture(window: w.id)
                    img = ShotService.withPointer(raw, shown, w.frame)
                } catch {
                    img = fallback
                }
                if let i = img { self.process(i, mode) }
            }
            return
        }
        // Mit dem Zeiger, wenn er in der Auswahl zu sehen war (auch nur halb im Ausschnitt)
        guard let s = r.shot, let img = s.crop(r.rect, cursor: r.cursor) else { return }
        process(img, mode)
    }

    // Bildschirm und Fenster ohne Auswahl: hier gilt "Mauszeiger im Bild" direkt. Der Zeiger wird im selben
    // Moment gemerkt wie das Bild.
    func captureScreen() {
        guard ensureAllowed() else { return }
        hud.hideNow()
        Task {
            do {
                guard let scr = ShotCapture.mouseScreen else { return }
                let pointer = self.settings.cursorInShot ? ShotCursor.take() : nil
                guard let s = try await ShotCapture.snapshot(only: scr).first else { return }
                self.process(ShotService.withPointer(ShotImage(cg: s.image, scale: s.scale), pointer, s.frame), "copy")
            } catch {
                self.fail("Aufnahme fehlgeschlagen", error.localizedDescription)
            }
        }
    }

    func captureWindow() {
        guard ensureAllowed() else { return }
        hud.hideNow()
        Task {
            let pointer = self.settings.cursorInShot ? ShotCursor.take() : nil
            if let w = ShotCapture.frontWindow(), let img = try? await ShotCapture.capture(window: w.id) {
                self.process(ShotService.withPointer(img, pointer, w.frame), "copy")
                return
            }
            // Kein Fenster vorne (Schreibtisch): der Bildschirm wie in Control
            self.captureScreen()
        }
    }

    // "Aufnahmen hochladen: Ja, Link kopieren" macht aus Kopieren Hochladen (nur mit eingerichtetem Server)
    private func effectiveMode(_ m: String) -> String {
        m == "copy" && settings.uploadMode == "link" && settings.hasServer ? "upload" : m
    }

    // Geht nach der Aufnahme der Editor auf (wie unten in process)?
    func opensEditor(_ m: String) -> Bool {
        let mode = effectiveMode(m)
        return mode != "upload" && (mode == "edit" || settings.afterCapture == "editor")
    }

    // Nach der Aufnahme wie Process in Control: Ton, speichern, Verlauf, still hochladen, kopieren, Editor
    // oder Kurzinfo mit Bearbeiten und Link kopieren
    func process(_ img: ShotImage, _ m: String) {
        let mode = effectiveMode(m)
        let item = ShotItem(kind: "image", width: img.width, height: img.height)
        sound(.capture)
        saveCapture(img, item)
        lastImage = img
        lastItem = item
        if mode == "upload" {
            uploadImage(img, item)
            return
        }
        // "Im Hintergrund": still hochladen, nichts kopieren, nichts melden
        if settings.uploadMode == "background" { uploadSilently(img, item) }
        if settings.copyImage { ShotFiles.copyImage(img) }
        if mode == "edit" || settings.afterCapture == "editor" {
            openEditor(img, item)
            return
        }
        if settings.afterCapture == "none" { return }
        var actions = [ShotHudAction(title: "Bearbeiten", symbol: "pencil", run: { [weak self] in self?.openEditor(img, item) })]
        // Ohne Upload-Server gibt es nichts zu teilen: nur Bearbeiten
        if settings.hasServer {
            let background = settings.uploadMode == "background"
            actions.append(ShotHudAction(title: background ? "Link kopieren" : "Hochladen", symbol: background ? "link" : "square.and.arrow.up",
                                         run: { [weak self] in self?.shareCapture(img, item) }))
        }
        hud.ok(settings.copyImage ? "Screenshot kopiert" : "Screenshot gespeichert", thumb: img.nsImage,
               tap: { [weak self] in self?.openEditor(img, item) }, actions: actions)
    }

    // Speichert eine Aufnahme in den Speicherordner (im Hintergrund) und traegt sie in den Verlauf ein
    private func saveCapture(_ img: ShotImage, _ item: ShotItem) {
        if !settings.autoSave {
            item.name = ShotFiles.defaultName(item.time)
            return
        }
        let path = ShotFiles.newCapturePath(folder: settings.saveFolder, date: item.time)
        item.filePath = path
        item.name = (path as NSString).lastPathComponent
        history.add(item)
        Task {
            let error = await ShotService.write(img, path)
            if let e = error {
                self.fail("Speichern fehlgeschlagen", e)
                return
            }
            item.size = ShotFiles.fileSize(path)
            self.history.update(item)
        }
    }

    // PNG schreiben bzw. umwandeln, nicht auf dem Hauptthread
    nonisolated static func write(_ img: ShotImage, _ path: String) async -> String? {
        await Task.detached(priority: .userInitiated) { () -> String? in
            do {
                try ShotFiles.save(img, to: path)
                return nil
            } catch {
                return error.localizedDescription
            }
        }.value
    }

    nonisolated static func encode(_ img: ShotImage) async -> Data? {
        await Task.detached(priority: .userInitiated) { ShotFiles.png(img) }.value
    }

    // ---- Editor ----

    func openEditor(_ img: ShotImage, _ item: ShotItem) {
        let e = ShotEditor(image: img, item: item, service: self)
        editors.append(e)
        e.onClose = { [weak self, weak e] in
            guard let self = self else { return }
            self.editors.removeAll { $0 === e }
        }
        e.show()
    }

    func openEditor(file path: String) {
        guard let img = ShotFiles.load(path) else {
            fail("Bild lässt sich nicht öffnen", (path as NSString).lastPathComponent)
            return
        }
        var item = history.find(file: path)
        if item == nil {
            let mtime = ((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date) ?? Date()
            item = ShotItem(kind: "image", filePath: path, name: (path as NSString).lastPathComponent, size: ShotFiles.fileSize(path),
                            width: img.width, height: img.height, time: mtime)
        }
        if let i = item { openEditor(img, i) }
    }

    // ---- Letzte Aufnahme ----

    private func lastCapture() -> (item: ShotItem, image: ShotImage)? {
        if let i = lastItem, let img = lastImage { return (i, img) }
        // Nach einem Neustart: neueste Aufnahme aus dem Verlauf
        if let h = history.items.first(where: { $0.kind == "image" && $0.hasFile }), let img = ShotFiles.load(h.filePath) {
            return (h, img)
        }
        fail("Noch keine Aufnahme", nil)
        return nil
    }

    func uploadLast() {
        if let c = lastCapture() { shareCapture(c.image, c.item) }
    }

    func editLast() {
        if let c = lastCapture() { openEditor(c.image, c.item) }
    }

    // ---- Stilles Hochladen im Hintergrund ----

    private func imageName(_ item: ShotItem) -> String {
        var name = item.name.isEmpty ? ShotFiles.defaultName() : item.name
        if !name.lowercased().hasSuffix(".png") { name = (name as NSString).deletingPathExtension + ".png" }
        return name
    }

    // Kein Ton, keine Kurzinfo, nichts in die Zwischenablage. Fehler nur ins Protokoll; dann laedt
    // "Link kopieren" eben spaeter regulaer hoch.
    private func uploadSilently(_ img: ShotImage, _ item: ShotItem) {
        guard settings.hasServer, !item.isUploaded, silent[item.id] == nil else { return }
        startSilent(img, item)
    }

    // Der Editor hat die Aufnahme geaendert. Liegt sie schon auf dem Server (oder ist sie unterwegs),
    // ersetzt die bearbeitete Fassung die alte: still hochladen, dann die alte loeschen.
    func captureEdited(_ img: ShotImage, _ item: ShotItem, syncServer: Bool) {
        if item === lastItem { lastImage = img }
        guard syncServer, settings.hasServer else { return }
        if item.isUploaded || silent[item.id] != nil { startSilent(img, item) }
    }

    private func startSilent(_ img: ShotImage, _ item: ShotItem) {
        let name = imageName(item)
        let server = settings.server
        let job = SilentJob()
        silent[item.id] = job
        job.task = Task {
            var result: ShotUpload?
            do {
                guard let png = await ShotService.encode(img) else { throw ShotError("Bild ließ sich nicht umwandeln.") }
                result = try await server.upload(name: name, data: png, type: "image/png")
            } catch {
                NSLog("Shot: Hintergrund-Upload fehlgeschlagen: %@", error.localizedDescription)
            }
            let newest = self.silent[item.id] === job
            if newest { self.silent[item.id] = nil }
            guard let r = result else { return }
            // Inzwischen gibt es eine neuere Fassung: diese hier braucht niemand mehr
            if !newest {
                self.deleteQuietly(r.id)
                return
            }
            let old = item.remoteId
            item.apply(r)
            self.history.update(item)
            if old != r.id { self.deleteQuietly(old) }
        }
    }

    // Ueberholte Fassung vom Server nehmen, ohne Ton und ohne Kurzinfo
    private func deleteQuietly(_ remoteId: String) {
        guard !remoteId.isEmpty else { return }
        let server = settings.server
        Task {
            do {
                try await server.delete(remoteId)
            } catch {
                NSLog("Shot: alte Fassung nicht geloescht (%@): %@", remoteId, error.localizedDescription)
            }
        }
    }

    // Link einer Aufnahme: schon oben -> sofort kopieren; laeuft ein stiller Upload -> erst darauf warten;
    // sonst jetzt hochladen
    func shareCapture(_ image: ShotImage, _ item: ShotItem) {
        var img = image
        if item === lastItem, let l = lastImage { img = l }
        let use = img
        Task {
            if self.silent[item.id] != nil {
                self.hud.busy("Wird hochgeladen")
                while let job = self.silent[item.id] {
                    await job.task?.value
                    if self.silent[item.id] === job { self.silent[item.id] = nil }
                }
            }
            if item.isUploaded {
                self.copyLink(item)
                self.sound(.copied)
                let link = item.link
                self.hud.ok("Link kopiert", tap: { self.open(link) })
                return
            }
            self.uploadImage(use, item)
        }
    }

    // ---- Hochladen ----

    private func progress(_ title: String) -> @Sendable (Double) -> Void {
        return { [weak self] v in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self = self, self.uploadTask?.isCancelled == false else { return }
                    self.hud.busy(title, progress: v)
                }
            }
        }
    }

    private func cancelUpload() {
        uploadTask?.cancel()
    }

    // replace: bearbeitete Fassung aus dem Editor, die bisherige auf dem Server wird danach geloescht
    func uploadImage(_ img: ShotImage, _ item: ShotItem, replace: Bool = false, done: ((ShotItem) -> Void)? = nil) {
        // Ein noch laufender stiller Upload dieses Eintrags ist damit ueberholt
        silent[item.id] = nil
        let name = imageName(item)
        let server = settings.server
        uploadTask?.cancel()
        hud.busy("Wird hochgeladen", progress: 0, cancel: { [weak self] in self?.cancelUpload() })
        let report = progress("Wird hochgeladen")
        uploadTask = Task {
            do {
                guard let png = await ShotService.encode(img) else { throw ShotError("Bild ließ sich nicht umwandeln.") }
                try Task.checkCancellation()
                let r = try await server.upload(name: name, data: png, type: "image/png", progress: report)
                try Task.checkCancellation()
                let old = item.remoteId
                item.apply(r)
                if replace && old != r.id { self.deleteQuietly(old) }
                if item.kind.isEmpty { item.kind = "image" }
                self.history.add(item)
                self.copyLink(item)
                self.showUploaded(item)
                done?(item)
            } catch is CancellationError {
                self.hud.info("Upload abgebrochen")
            } catch {
                self.uploadFailed(error.localizedDescription)
            }
        }
    }

    func uploadFiles(_ urls: [URL]) {
        var files: [URL] = []
        for u in urls {
            var dir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: u.path, isDirectory: &dir) else { continue }
            if dir.boolValue {
                fail("Ordner werden nicht hochgeladen", u.lastPathComponent)
            } else {
                files.append(u)
            }
        }
        guard !files.isEmpty else { return }
        let server = settings.server
        uploadTask?.cancel()
        uploadTask = Task {
            var links: [String] = []
            var last: ShotItem?
            for (i, f) in files.enumerated() {
                let label = files.count > 1 ? "Wird hochgeladen (\(i + 1) von \(files.count))" : "Wird hochgeladen"
                self.hud.busy(label, progress: 0, cancel: { self.cancelUpload() })
                do {
                    let r = try await server.upload(file: f, progress: self.progress(label))
                    try Task.checkCancellation()
                    let item = ShotItem(kind: ShotFiles.isImage(f.path) ? "image" : "file", filePath: f.path, name: f.lastPathComponent, size: ShotFiles.fileSize(f.path))
                    item.apply(r)
                    if item.kind == "image" && r.type == "image" {
                        item.width = r.width
                        item.height = r.height
                    }
                    self.history.add(item)
                    links.append(item.link)
                    last = item
                } catch is CancellationError {
                    self.hud.info("Upload abgebrochen")
                    return
                } catch {
                    self.uploadFailed(f.lastPathComponent + ": " + error.localizedDescription)
                    if !links.isEmpty { ShotFiles.copyText(links.joined(separator: "\n")) }
                    return
                }
            }
            if links.count == 1, let l = last {
                self.copyLink(l)
                self.showUploaded(l)
            } else if links.count > 1 {
                ShotFiles.copyText(links.joined(separator: "\n"))
                self.sound(.success)
                self.hud.ok("\(links.count) Dateien hochgeladen, Links kopiert", tap: { AppModel.shared.show(.history) })
            }
        }
    }

    func uploadText(_ text: String) {
        guard !text.isEmpty else { return }
        let name = ShotFiles.defaultName(prefix: "Text_", ext: ".txt")
        let data = Data(text.utf8)
        let server = settings.server
        uploadTask?.cancel()
        hud.busy("Text wird hochgeladen", progress: 0, cancel: { [weak self] in self?.cancelUpload() })
        let report = progress("Text wird hochgeladen")
        uploadTask = Task {
            do {
                let r = try await server.upload(name: name, data: data, type: "text/plain; charset=utf-8", progress: report)
                try Task.checkCancellation()
                let item = ShotItem(kind: "text", name: name, size: data.count)
                item.preview = String(text.prefix(400))
                item.apply(r)
                self.history.add(item)
                self.copyLink(item)
                self.showUploaded(item)
            } catch is CancellationError {
                self.hud.info("Upload abgebrochen")
            } catch {
                self.uploadFailed(error.localizedDescription)
            }
        }
    }

    func uploadClipboard() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            uploadFiles(urls)
            return
        }
        if let img = clipboardImage(pb) {
            let item = ShotItem(kind: "image", width: img.width, height: img.height)
            saveCapture(img, item)
            uploadImage(img, item)
            return
        }
        if let text = pb.string(forType: .string), !text.isEmpty {
            // Nur ein Link: kuerzen statt als Textdatei hochladen
            if ShotService.isUrl(text) { shortenUrl(text.trimmed, slug: nil) } else { uploadText(text) }
            return
        }
        hud.info("Zwischenablage ist leer")
    }

    private func clipboardImage(_ pb: NSPasteboard) -> ShotImage? {
        // PNG zuerst: behaelt Transparenz und ist verlustfrei
        if let d = pb.data(forType: .png), let img = ShotFiles.image(from: d) { return img }
        if let d = pb.data(forType: .tiff), let img = ShotFiles.image(from: d) { return img }
        return nil
    }

    func pickAndUpload() {
        let p = NSOpenPanel()
        p.title = "Dateien hochladen"
        p.allowsMultipleSelection = true
        p.canChooseDirectories = false
        NSApp.activate()
        if p.runModal() == .OK { uploadFiles(p.urls) }
    }

    func copyLink(_ item: ShotItem) {
        ShotFiles.copyText(item.link)
    }

    // Klick auf die Kurzinfo oeffnet den Link im Browser
    private func showUploaded(_ item: ShotItem) {
        sound(.success)
        let link = item.link
        hud.ok("Hochgeladen, Link kopiert", tap: { [weak self] in self?.open(link) })
    }

    // Klick auf die Kurzinfo oeffnet die Einstellungen (meist stimmt Adresse oder Token nicht)
    private func uploadFailed(_ message: String) {
        sound(.error)
        hud.fail("Upload fehlgeschlagen", message, tap: { AppModel.shared.show(.settings) })
    }

    // ---- Kurzlinks ----

    static func isUrl(_ text: String) -> Bool {
        let t = text.trimmed
        guard !t.isEmpty, t.count <= 4096, t.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let u = URL(string: t), let s = u.scheme?.lowercased(), u.host != nil else { return false }
        return s == "http" || s == "https"
    }

    func shortenClipboard() {
        let text = NSPasteboard.general.string(forType: .string) ?? ""
        guard ShotService.isUrl(text) else {
            hud.info("Kein Link in der Zwischenablage")
            return
        }
        shortenUrl(text.trimmed, slug: nil)
    }

    func shortenUrl(_ url: String, slug: String?, done: ((ShotItem) -> Void)? = nil) {
        hud.busy("Link wird gekürzt")
        let server = settings.server
        Task {
            do {
                let r = try await server.shorten(url, slug: slug)
                var name = r.target
                if let u = URL(string: r.target), let h = u.host {
                    name = h + u.path + (u.query.map { "?" + $0 } ?? "")
                }
                while name.hasSuffix("/") { name.removeLast() }
                let item = ShotItem(kind: "link", name: name)
                item.url = r.url
                item.remoteId = r.id
                item.preview = r.target
                self.history.add(item)
                self.copyLink(item)
                self.sound(.success)
                let short = r.url
                self.hud.ok("Kurzlink kopiert", tap: { self.open(short) })
                done?(item)
            } catch {
                self.sound(.error)
                self.hud.fail("Kürzen fehlgeschlagen", error.localizedDescription, tap: { AppModel.shared.show(.settings) })
            }
        }
    }

    // ---- Server ----

    func openAdmin() {
        hud.busy("Verwaltung wird geöffnet")
        let server = settings.server
        Task {
            do {
                let u = try await server.adminLink()
                self.hud.hideNow()
                self.open(u)
            } catch {
                self.fail("Verwaltung nicht erreichbar", error.localizedDescription)
            }
        }
    }

    func deleteRemote(_ item: ShotItem) {
        guard !item.remoteId.isEmpty else { return }
        let id = item.remoteId
        let link = item.kind == "link"
        let server = settings.server
        Task {
            do {
                if link { try await server.deleteLink(id) } else { try await server.delete(id) }
                item.url = ""
                item.rawUrl = ""
                item.deleteUrl = ""
                item.remoteId = ""
                if item.hasFile || item.kind == "image" { self.history.update(item) } else { self.history.remove(item) }
                self.hud.ok("Vom Server gelöscht")
            } catch {
                self.fail("Löschen fehlgeschlagen", error.localizedDescription)
            }
        }
    }

    // Verbindung pruefen (Kopf der Seite, Einstellungen)
    func checkServer() {
        guard settings.hasServer else {
            serverOk = false
            serverText = "Nicht eingerichtet. Ohne Server bleibt alles auf diesem Mac."
            return
        }
        serverOk = nil
        serverText = "Prüfe Verbindung ..."
        let server = settings.server
        Task {
            do {
                let m = try await server.ping()
                self.serverOk = true
                self.serverText = m
            } catch {
                self.serverOk = false
                self.serverText = error.localizedDescription
            }
        }
    }

    // ---- Kleines ----

    func open(_ link: String) {
        if let u = URL(string: link) { NSWorkspace.shared.open(u) }
    }

    func fail(_ title: String, _ message: String?) {
        sound(.error)
        hud.fail(title, message)
    }

    enum Sound { case capture, success, error, copied }

    private static let captureSound: NSSound? =
        NSSound(contentsOfFile: "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/Screen Capture.aif", byReference: true)
        ?? NSSound(named: "Tink")

    func sound(_ s: Sound) {
        guard settings.sounds else { return }
        let snd: NSSound?
        switch s {
        case .capture: snd = ShotService.captureSound
        case .success: snd = NSSound(named: "Glass")
        case .error: snd = NSSound(named: "Basso")
        case .copied: snd = NSSound(named: "Pop")
        }
        snd?.stop()
        snd?.play()
    }
}

// Finder: Rechtsklick auf Dateien, Dienste, "Mit Shot hochladen" (wie im Explorer von Windows)
final class ShotFinderService: NSObject {
    static let shared = ShotFinderService()

    @objc func uploadFiles(_ pboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        let urls = pboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        guard !urls.isEmpty else { return }
        DispatchQueue.main.async {
            MainActor.assumeIsolated { AppModel.shared.shot.uploadFiles(urls) }
        }
    }
}
