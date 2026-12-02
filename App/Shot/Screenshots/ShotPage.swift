import SwiftUI
import AppKit
import Observation
import UniformTypeIdentifiers

// Seiten der Screenshots wie ShotView.cs in Control (im Design von Control): Aufnehmen (Kacheln, mit Upload-Server
// dazu Text hochladen und Link kuerzen, Zuletzt) und Verlauf (Karten mit Vorschau, Menue, Doppelklick), dazu die
// Zeilen fuer die Seite Einstellungen (ShotSettingsRows). Mit Upload-Server lassen sich Dateien und Text ins
// Fenster ziehen. Ohne Server zeigt die App nur, was auf diesem Mac bleibt: aufnehmen, bearbeiten, kopieren, sichern.

// ---- Kopf: Zustand des Upload-Servers (rechts neben dem Titel) ----

struct ShotHeader: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let s = app.shot
        let on = s.settings.hasServer
        Button { app.show(.settings) } label: {
            HStack(spacing: 0) {
                Circle()
                    .fill(dot(on, s.serverOk))
                    .frame(width: 8, height: 8)
                    .padding(.trailing, 10)
                Text(on ? s.settings.host : "Kein Upload-Server").font(.lex(13)).foregroundStyle(on ? Theme.fg : Theme.muted)
                if on {
                    Text(state(s.serverOk))
                        .font(.lex(12))
                        .foregroundStyle(Theme.muted)
                        .padding(.leading, 8)
                }
            }
        }
        .buttonStyle(.ctl(.ghost))
        .help(on ? "Upload-Server: Einstellungen" : "Ohne Upload-Server bleibt alles auf diesem Mac. Einrichten in den Einstellungen.")
    }

    private func dot(_ on: Bool, _ ok: Bool?) -> Color {
        if !on { return Theme.dim }
        if ok == true { return Theme.success }
        if ok == false { return Theme.danger }
        return Theme.dim
    }

    private func state(_ ok: Bool?) -> String {
        if ok == true { return "Verbunden" }
        if ok == false { return "Nicht erreichbar" }
        return "Prüfe ..."
    }
}

@Observable
@MainActor
final class ShotUI {
    static let shared = ShotUI()
    var filter = "all"
    var showCount = 120
}

// Mehrere abgelegte Dateien kommen einzeln an: kurz sammeln, dann zusammen hochladen (wie QueueUploads)
@MainActor
private enum DropCollector {
    static var urls: [URL] = []
    static var work: DispatchWorkItem?

    static func add(_ u: URL) {
        urls.append(u)
        work?.cancel()
        let w = DispatchWorkItem {
            MainActor.assumeIsolated {
                var seen = Set<String>()
                let all = DropCollector.urls.filter { seen.insert($0.path).inserted }
                DropCollector.urls = []
                if !all.isEmpty { AppModel.shared.shot.uploadFiles(all) }
            }
        }
        work = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: w)
    }
}

// ---- Seiten ----

// Beim Oeffnen kommen die Teile der Seite einzeln (Page staffelt die Kinder der Spalte). Eine Seite beginnt immer oben.
struct ShotCapturePage: View {
    var body: some View {
        Page { ShotStart() }
            .modifier(ShotDrop())
    }
}

struct ShotHistoryPage: View {
    var body: some View {
        Page { ShotHistoryTab() }
            .modifier(ShotDrop())
    }
}

// Dateien und Text ins Fenster ziehen und hochladen; nur mit eingerichtetem Upload-Server. Die Flaeche ist ohne
// Einblenden sofort da und sofort weg (wie dropOverlay.Visibility unter Windows).
private struct ShotDrop: ViewModifier {
    @Environment(AppModel.self) private var app
    @State private var dropping = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if app.shot.settings.hasServer {
            content
                .overlay {
                    if dropping {
                        VStack(spacing: 14) {
                            Icon(.upload, size: 40).foregroundStyle(Theme.accentText)
                            Text("Zum Hochladen loslassen").font(.lex(20, .semibold)).foregroundStyle(Theme.fg)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(hex: 0x202020, alpha: 230.0 / 255)))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.accent, lineWidth: 2))
                        .padding(12)
                        .allowsHitTesting(false)
                    }
                }
                .onDrop(of: [.fileURL, .plainText], isTargeted: $dropping) { providers in
                    ShotDrop.drop(providers)
                    return true
                }
        } else {
            content
        }
    }

    // Dateien hochladen; nur Text: als Textdatei
    private static func drop(_ providers: [NSItemProvider]) {
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    guard let u = url else { return }
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { DropCollector.add(u) }
                    }
                }
            } else if p.canLoadObject(ofClass: String.self) {
                _ = p.loadObject(ofClass: String.self) { text, _ in
                    guard let t = text, !t.isEmpty else { return }
                    DispatchQueue.main.async {
                        MainActor.assumeIsolated { AppModel.shared.shot.uploadText(t) }
                    }
                }
            }
        }
    }
}


// ---- Aufnehmen ----

// Die Teile stehen wie unter Windows (BuildStart) einzeln untereinander: Kacheln, Ueberschrift, Feld, Zeile mit Knopf,
// Ueberschrift, Zeile zum Kuerzen, Hinweis, Ueberschrift Zuletzt, die letzten Eintraege
private struct ShotStart: View {
    @Environment(AppModel.self) private var app
    @State private var text = ""
    @State private var longUrl = ""
    @State private var slug = ""
    @State private var hint: String?
    @State private var shortening = false

    var body: some View {
        let s = app.shot
        if s.settings.hasServer {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ShotTile(icon: .region, title: "Bereich", sub: key("region")) { s.captureFromMain("region") }
                ShotTile(icon: .upload, title: "Bereich hochladen", sub: key("regionUpload")) { s.captureFromMain("regionUpload") }
                ShotTile(icon: .screen, title: "Bildschirm", sub: key("screen")) { s.captureFromMain("screen") }
                ShotTile(icon: .image, title: "Letzte Aufnahme hochladen", sub: key("uploadLast")) { s.uploadLast() }
                ShotTile(icon: .paste, title: "Zwischenablage hochladen", sub: key("uploadClipboard")) { s.uploadClipboard() }
                ShotTile(icon: .file, title: "Datei hochladen", sub: "Datei auswählen") { s.pickAndUpload() }
            }

            H2("Text hochladen")
            TextArea(placeholder: "", text: $text, minHeight: 140, mono: true)
                .frame(height: 140)
            HStack {
                Text("Oder Dateien und Text einfach ins Fenster ziehen.").font(.lex(12)).foregroundStyle(Theme.dim)
                Spacer()
                Button {
                    s.uploadText(text)
                    text = ""
                } label: { BtnLabel("Als Text hochladen", .upload) }
                    .buttonStyle(.ctl(.primary))
                    .disabled(text.trimmed.isEmpty)
            }
            .padding(.top, 10)

            H2("Link kürzen")
            HStack(spacing: 8) {
                Field("Lange Adresse, z. B. https://...", text: $longUrl, width: nil) { shorten() }
                Field("Wunschkürzel (optional)", text: $slug, width: 190) { shorten() }
                Button { shorten() } label: { BtnLabel("Kürzen", .link) }
                    .buttonStyle(.ctl(.primary))
                    .disabled(!ShotService.isUrl(longUrl) || shortening)
            }
            Text(hint ?? shortenHelp)
                .font(.lex(12))
                .foregroundStyle(hint != nil ? Theme.success : Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        } else {
            // Ohne Upload-Server: nur, was auf diesem Mac bleibt
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ShotTile(icon: .region, title: "Bereich", sub: key("region")) { s.captureFromMain("region") }
                ShotTile(icon: .edit, title: "Bereich bearbeiten", sub: key("regionEdit")) { s.captureFromMain("regionEdit") }
                ShotTile(icon: .screen, title: "Bildschirm", sub: key("screen")) { s.captureFromMain("screen") }
                ShotTile(icon: .window, title: "Aktives Fenster", sub: key("window")) { s.captureFromMain("window") }
                ShotTile(icon: .image, title: "Letzte Aufnahme bearbeiten", sub: key("editLast")) { s.editLast() }
                ShotTile(icon: .folder, title: "Speicherordner", sub: "Im Finder öffnen") { openFolder() }
            }

            H2("Hochladen")
            EmptyNote("Mit einem Upload-Server lädt Shot Aufnahmen, Dateien und Text hoch, kopiert den Link und kürzt Adressen. Ohne Server bleibt alles auf diesem Mac: aufnehmen, bearbeiten, kopieren, sichern.",
                      title: "Kein Upload-Server eingerichtet", action: "Einrichten", icon: .settings) { app.show(.settings) }
        }

        H2Bar("Zuletzt") {
            Button("Alle anzeigen") { app.show(.history) }.buttonStyle(.ctl(.ghost))
        }
        let recent = Array(s.history.items.prefix(4))
        if recent.isEmpty {
            EmptyNote("Noch nichts aufgenommen.")
        } else {
            HStack(alignment: .top, spacing: 8) {
                ForEach(recent) { h in ShotCard(item: h) }
            }
        }
    }

    private func shorten() {
        guard ShotService.isUrl(longUrl), !shortening else { return }
        shortening = true
        app.shot.shortenUrl(longUrl.trimmed, slug: slug.trimmed) { h in
            longUrl = ""
            slug = ""
            hint = "Kopiert: " + h.url
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { shortening = false }
    }

    private func key(_ id: String) -> String {
        let k = app.shot.settings.hotkey(id)
        return k.isEmpty ? "Kein Tastenkürzel" : k
    }

    private var shortenHelp: String {
        let k = app.shot.settings.hotkey("shortenClipboard")
        return "Links: lange Adresse, rechts optional ein Wunschkürzel. " + (k.isEmpty ? "" : k + " kürzt den Link aus der Zwischenablage.")
    }

    private func openFolder() {
        let folder = app.shot.settings.saveFolder
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: folder))
    }
}

// Kachel: Symbol in blassem Blau, Titel, darunter das Tastenkuerzel (Stil "Tile")
private struct ShotTile: View {
    let icon: Ic
    let title: String
    let sub: String
    let run: () -> Void

    var body: some View {
        Button(action: run) {
            VStack(alignment: .leading, spacing: 0) {
                Icon(icon, size: 19)
                    .foregroundStyle(Theme.accentText)
                    .frame(width: 40, height: 40)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.accentFaint))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.accent.opacity(Double(0x30) / 255), lineWidth: 1))
                Text(title).font(.lex(14, .semibold)).foregroundStyle(Theme.fg).lineLimit(1).padding(.top, 14).padding(.bottom, 2)
                Text(sub).font(.lex(12)).foregroundStyle(Theme.muted).lineLimit(1)
            }
        }
        .buttonStyle(TileStyle(padding: EdgeInsets(top: 18, leading: 18, bottom: 16, trailing: 18)))
    }
}

// ---- Verlauf ----

private struct ShotHistoryTab: View {
    @Environment(AppModel.self) private var app
    @State private var ui = ShotUI.shared

    var body: some View {
        let s = app.shot
        let list = s.history.items.filter { h in
            if ui.filter == "uploads" && !h.isUploaded { return false }
            if ui.filter == "captures" && !(h.kind == "image" && h.hasFile) { return false }
            return true
        }
        HStack(spacing: 8) {
            Spacer()
            Choice(["all", "captures", "uploads"], ["Alle", "Aufnahmen", "Uploads"], selection: ui.filter, minWidth: 160) {
                ui.filter = $0
                ui.showCount = 120
            }
            Button {
                try? FileManager.default.createDirectory(atPath: s.settings.saveFolder, withIntermediateDirectories: true)
                NSWorkspace.shared.open(URL(fileURLWithPath: s.settings.saveFolder))
            } label: { BtnLabel("Ordner öffnen", .folder) }
                .buttonStyle(.ctl)
            if s.settings.hasServer {
                Button { s.openAdmin() } label: { BtnLabel("Online-Verwaltung", .open) }
                    .buttonStyle(.ctl)
                    .help("Alle Dateien und Kurzlinks auf dem Server im Browser")
            }
        }
        if list.isEmpty {
            EmptyNote(emptyText, title: "Hier ist noch nichts.")
                .padding(.top, 12)
        } else {
            // Ein Teil wie unter Windows (historyPanel): die Karten und darunter "Mehr anzeigen"
            VStack(alignment: .leading, spacing: 0) {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 240, maximum: 240), spacing: 8, alignment: .top)], alignment: .leading, spacing: 8) {
                    ForEach(Array(list.prefix(ui.showCount))) { h in ShotCard(item: h) }
                }
                if list.count > ui.showCount {
                    Button("Mehr anzeigen (\(list.count - ui.showCount))") { ui.showCount += 120 }
                        .buttonStyle(.ctl)
                        .padding(.top, 16)
                }
            }
            .padding(.top, 12)
        }
    }

    private var emptyText: String {
        let st = app.shot.settings
        let region = st.hotkey("region").isEmpty ? "kein Kürzel" : st.hotkey("region")
        if !st.hasServer { return "Aufnahmen erscheinen hier. Bereich aufnehmen: " + region + "." }
        let upload = st.hotkey("regionUpload").isEmpty ? "kein Kürzel" : st.hotkey("regionUpload")
        return "Aufnahmen und Uploads erscheinen hier. Bereich aufnehmen: " + region + ", mit Upload: " + upload + "."
    }
}

// Vorschaubilder: lokal aus der Datei (gemerkt je Datei und Stand), sonst einmal vom Server
@MainActor
private enum ShotThumbs {
    static var cache: [String: NSImage] = [:]

    static func local(_ path: String) async -> NSImage? {
        let mtime = ((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let key = path + "|\(mtime)"
        if let c = cache[key] { return c }
        let cg = await Task.detached(priority: .utility) { ShotFiles.thumbnail(path: path, maxPixel: 480) }.value
        guard let img = cg else { return nil }
        let ns = NSImage(cgImage: img, size: NSSize(width: img.width, height: img.height))
        cache[key] = ns
        return ns
    }

    static func remote(_ url: String) async -> NSImage? {
        if let c = cache[url] { return c }
        guard let u = URL(string: url), let r = try? await URLSession.shared.data(from: u) else { return nil }
        let data = r.0
        let cg = await Task.detached(priority: .utility) { ShotFiles.thumbnail(data: data, maxPixel: 480) }.value
        guard let img = cg else { return nil }
        let ns = NSImage(cgImage: img, size: NSSize(width: img.width, height: img.height))
        cache[url] = ns
        return ns
    }
}

// Karte im Verlauf wie ShotView.Card: Vorschau, beim Darueberfahren Knoepfe, darunter Name und Zeit;
// Doppelklick bearbeitet bzw. oeffnet, Rechtsklick und Mehr zeigen dasselbe Menue (Loeschen und Entfernen rot).
// Flaeche und Knoepfe wechseln beim Darueberfahren sofort, ohne Blende (wie MouseEnter/MouseLeave dort).
private struct ShotCard: View {
    @Environment(AppModel.self) private var app
    let item: ShotItem
    @State private var hover = false
    @State private var thumb: NSImage?

    private var thumbKey: String { item.id + "|" + item.filePath + "|\(item.size)|" + item.rawUrl }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomTrailing) {
                preview
                    .frame(width: 240, height: 136)
                    .background(Theme.canvas)
                    .clipped()
                if hover {
                    HStack(spacing: 4) { hoverButtons }
                        .padding(6)
                }
            }
            .frame(width: 240, height: 136)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name.isEmpty ? "Ohne Namen" : item.name)
                    .font(.lex(13))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.name)
                HStack(spacing: 6) {
                    Text(meta).font(.lex(12)).foregroundStyle(Theme.muted).lineLimit(1)
                    Spacer(minLength: 4)
                    if item.isUploaded {
                        Text("Online")
                            .font(.lex(11))
                            .foregroundStyle(Theme.fg)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.accentSoft))
                            .help(item.link)
                    }
                }
            }
            .padding(EdgeInsets(top: 9, leading: 12, bottom: 11, trailing: 12))
        }
        .frame(width: 240)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(hover ? Theme.cardHover : Theme.card))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.cardStroke, lineWidth: 1))
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture(count: 2) { open() }
        .rightClickMenu { menu() }
        .task(id: thumbKey) { await loadThumb() }
    }

    private var meta: String {
        var m = Fmt.ago(item.time)
        if item.width > 0 { m += "   \(item.width) x \(item.height)" } else if item.size > 0 { m += "   " + ShotFiles.formatSize(item.size) }
        return m
    }

    @ViewBuilder
    private var preview: some View {
        if item.kind == "image", let t = thumb {
            Image(nsImage: t)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .padding(8)
                .transition(.opacity)
        } else if item.kind == "link" {
            VStack(spacing: 10) {
                Icon(.link, size: 30).foregroundStyle(Theme.accentText)
                Text(item.preview).font(.lex(11)).foregroundStyle(Theme.muted).lineLimit(1).truncationMode(.middle)
            }
            .padding(.horizontal, 14)
        } else if item.kind == "text" {
            Text(item.preview)
                .font(.mono(10.5))
                .foregroundStyle(Theme.muted)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
        } else {
            Icon(item.kind == "image" ? .image : .file, size: 34).foregroundStyle(Theme.dim)
        }
    }

    @ViewBuilder
    private var hoverButtons: some View {
        let s = app.shot
        let image = item.kind == "image" && item.hasFile
        if image {
            hoverButton(.copy, "Bild kopieren") { copyImage() }
            hoverButton(.edit, "Bearbeiten") { s.openEditor(file: item.filePath) }
        }
        if item.isUploaded {
            hoverButton(.link, "Link kopieren") {
                s.copyLink(item)
                s.sound(.copied)
                s.hud.ok("Link kopiert")
            }
        } else if item.hasFile && s.settings.hasServer {
            hoverButton(.upload, "Hochladen") { upload() }
        }
        EntryMenu(icon: .more, help: "Mehr", size: 13, box: ShotCard.barFill) { menu() }
    }

    // Knopf ueber der Vorschau wie HoverButton in ShotView.cs: Stil Btn, 32 x 30, Flaeche #2D2D2D mit F0
    private func hoverButton(_ icon: Ic, _ help: String, _ run: @escaping () -> Void) -> some View {
        BoxIconButton(icon, help: help, fill: ShotCard.barFill, action: run)
    }

    static let barFill = Color(hex: 0x2D2D2D, alpha: 240.0 / 255)

    private func loadThumb() async {
        guard item.kind == "image" else { return }
        if item.hasFile {
            thumb = await ShotThumbs.local(item.filePath)
        } else if !item.rawUrl.isEmpty {
            // Vom Server: weich einblenden wie Motion.FadeIn(target, 0, 0, 200) unter Windows
            let t = await ShotThumbs.remote(item.rawUrl)
            withAnimation(.out(0.2)) { thumb = t }
        }
    }

    private func open() {
        let s = app.shot
        if item.kind == "image" && item.hasFile { s.openEditor(file: item.filePath) }
        else if item.isUploaded { s.open(item.link) }
        else if item.hasFile { ShotEditor.reveal(item.filePath) }
    }

    private func copyImage() {
        let s = app.shot
        guard let img = ShotFiles.load(item.filePath) else {
            s.fail("Kopieren fehlgeschlagen", "Datei nicht lesbar")
            return
        }
        ShotFiles.copyImage(img)
        s.sound(.copied)
        s.hud.ok("Bild kopiert")
    }

    private func upload() {
        let s = app.shot
        if item.kind == "image" {
            guard let img = ShotFiles.load(item.filePath) else {
                s.fail("Bild lässt sich nicht öffnen", item.name)
                return
            }
            s.uploadImage(img, item)
        } else {
            s.uploadFiles([URL(fileURLWithPath: item.filePath)])
        }
    }

    private func menu() -> [MenuEntry] {
        let s = app.shot
        let h = item
        var m: [MenuEntry] = []
        let image = h.kind == "image" && h.hasFile
        if image {
            m.append(.item("Bearbeiten", icon: .edit) { s.openEditor(file: h.filePath) })
            m.append(.item("Bild kopieren", icon: .copy) { copyImage() })
        }
        if h.isUploaded {
            m.append(.item("Link kopieren", icon: .link) {
                s.copyLink(h)
                s.sound(.copied)
                s.hud.ok("Link kopiert")
            })
            m.append(.item("Im Browser öffnen", icon: .open) { s.open(h.link) })
            if h.kind == "link" && !h.preview.isEmpty { m.append(.item("Ziel öffnen", icon: .open) { s.open(h.preview) }) }
        }
        if h.hasFile {
            if s.settings.hasServer { m.append(.item(h.isUploaded ? "Erneut hochladen" : "Hochladen", icon: .upload) { upload() }) }
            m.append(.item("Im Finder zeigen", icon: .folder) { ShotEditor.reveal(h.filePath) })
        }
        m.append(.separator)
        if h.isUploaded { m.append(.item("Vom Server löschen", icon: .trash, danger: true) { s.deleteRemote(h) }) }
        m.append(.item("Aus dem Verlauf entfernen", icon: .close, danger: true) { s.history.remove(h) })
        if h.hasFile && h.filePath.hasPrefix(s.settings.saveFolder) {
            m.append(.item("Datei löschen", icon: .trash, danger: true) {
                do {
                    try FileManager.default.trashItem(at: URL(fileURLWithPath: h.filePath), resultingItemURL: nil)
                } catch {
                    s.fail("Löschen fehlgeschlagen", error.localizedDescription)
                    return
                }
                if h.isUploaded { s.history.update(h) } else { s.history.remove(h) }
            })
        }
        return m
    }
}

// ---- Einstellungen ----

// Die Einstellungen der Screenshots als Teile der Seite Einstellungen: Aufnahme, Toene, Tastenkuerzel, Upload-Server
// (optional) und Verlauf
struct ShotSettingsRows: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let s = app.shot
        @Bindable var st = s.settings
        H2("Aufnahme")
        RowGroup {
            Row("Bildschirmaufnahme", info: "macOS fragt einmal nach der Erlaubnis; danach in den Systemeinstellungen unter Datenschutz und Sicherheit",
                status: s.allowed ? "Erlaubt" : "Nicht erlaubt, nach dem Einschalten Shot neu starten", statusColor: s.allowed ? Theme.success : Theme.caution) {
                Button {
                    if !ShotCapture.request() { ShotCapture.openSettings() }
                } label: { BtnLabel("Systemeinstellungen", .open) }
                    .buttonStyle(.ctl)
            }
            Row("In die Zwischenablage kopieren", info: "Das Bild ist sofort zum Einfügen bereit") {
                Switch(st.copyImage) { st.copyImage = $0 }
            }
            Row("Nach der Aufnahme zeigen", info: "Kurzinfo unten in der Mitte (Klick öffnet den Editor), gleich den Editor oder gar nichts") {
                Choice(["preview", "editor", "none"], ["Kurzinfo", "Editor", "Nichts"], selection: st.afterCapture) { st.afterCapture = $0 }
            }
            Row("Editor danach schließen", info: "Nach Kopieren, Sichern oder Hochladen geht der Editor gleich zu") {
                Switch(st.closeEditorAfter) { st.closeEditorAfter = $0 }
            }
            Row("Automatisch sichern", info: "Jede Aufnahme als PNG im Speicherordner, nach Monaten sortiert") {
                Switch(st.autoSave) { st.autoSave = $0 }
            }
            Row("Speicherordner", status: st.saveFolder) {
                HStack(spacing: 8) {
                    Button("Ändern") { pickFolder() }.buttonStyle(.ctl)
                    Button {
                        try? FileManager.default.createDirectory(atPath: st.saveFolder, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(URL(fileURLWithPath: st.saveFolder))
                    } label: { BtnLabel("Öffnen", .folder) }
                        .buttonStyle(.ctl)
                }
            }
            Row("Fenster erkennen", info: "Hebt das Fenster unter der Maus hervor, ein Klick nimmt es auf (mit runden Ecken, ohne Schatten)") {
                Switch(st.detectWindows) { st.detectWindows = $0 }
            }
            Row("Kanten einrasten", info: "Beim Ziehen rasten die Kanten an Fenstern, Dock und Bildschirmrand ein (Wahltaste hält das an)") {
                Switch(st.snapEdges) { st.snapEdges = $0 }
            }
            Row("Lupe mit Farbwert", info: "Vergrößert die Pixel unter dem Mauszeiger") {
                Switch(st.magnifier) { st.magnifier = $0 }
            }
            Row("Mauszeiger im Bild", info: "Der Zeiger, wie er beim Aufnehmen war; in der Auswahl schaltet M ihn um") {
                Switch(st.cursorInShot) { st.cursorInShot = $0 }
            }
            Row("Im Finder", info: "Rechtsklick auf Dateien, Dienste, Mit Shot hochladen") {
                Text("Immer da").font(.lex(13)).foregroundStyle(Theme.muted)
            }
        }

        H2("Töne")
        RowGroup {
            Row("Töne abspielen", info: "Beim Aufnehmen, nach dem Upload und bei Fehlern") {
                HStack(spacing: 12) {
                    Button("Anhören") { NSSound(named: "Glass")?.play() }.buttonStyle(.ctl)
                    Switch(st.sounds) { st.sounds = $0 }
                }
            }
        }

        H2("Tastenkürzel")
        RowGroup {
            ForEach(ShotSettings.hotkeyIds, id: \.self) { id in
                Row(ShotSettings.hotkeyLabel(id)) {
                    HotkeyEditor(action: id)
                }
            }
            Row("Bildschirmfotos von macOS", info: "Umschalt+Befehl+3, 4 und 5 gehören macOS. Wer sie für Shot will, schaltet sie in den Systemeinstellungen aus (Tastatur, Tastaturkurzbefehle, Bildschirmfotos).") {
                Button {
                    if let u = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(u) }
                } label: { BtnLabel("Systemeinstellungen", .open) }
                    .buttonStyle(.ctl)
            }
        }

        H2("Upload-Server")
        Lead("Optional. Ohne Server nimmt Shot auf, bearbeitet, kopiert und sichert; mit Server kommen Hochladen, Links und Kurzlinks dazu. Den Server hostet jeder selbst: Das Paket und die Anleitung gibt es auf der Seite von Shot.")
        RowGroup {
            Row("Eigener Server", info: "PHP ab 8.1, keine Datenbank. Adresse und Token aus der Einrichtung kommen in die Felder darunter.") {
                Button {
                    if let u = URL(string: AppUpdate.site + "/server") { NSWorkspace.shared.open(u) }
                } label: { BtnLabel("Anleitung", .open) }
                    .buttonStyle(.ctl)
            }
            Row("Server-Adresse", info: "Hierhin gehen Screenshots, Dateien und Texte") {
                Field("https://...", text: $st.serverUrl) { s.checkServer() }
            }
            Row("Token", info: "Das Token des Servers, liegt im Schlüsselbund dieses Macs") {
                Field("", text: $st.token, secure: true) { s.checkServer() }
            }
            Row("Aufnahmen hochladen", info: "Im Hintergrund: jede Aufnahme landet still auf dem Server, der Link ist dann sofort da. Ja: Link statt Bild in die Zwischenablage.") {
                Choice(["background", "link", "off"], ["Im Hintergrund", "Ja, Link kopieren", "Nein"], selection: st.uploadMode) { st.uploadMode = $0 }
            }
            Row("Link in der Zwischenablage", info: "Ansichtsseite mit Vorschau oder direkt die Datei") {
                Choice(["page", "raw"], ["Ansichtsseite", "Direktlink"], selection: st.linkKind) { st.linkKind = $0 }
            }
            Row("Verbindung", status: s.serverText, statusColor: serverColor(st.hasServer, s.serverOk)) {
                Button("Verbindung testen") { s.checkServer() }.buttonStyle(.ctl)
            }
        }
        .task(id: st.serverUrl + "|" + st.token) {
            // Nach dem Tippen kurz warten, dann pruefen (wie beim Verlassen des Feldes in Control)
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if !Task.isCancelled { s.checkServer() }
        }

        H2("Verlauf")
        RowGroup {
            Row("Verlauf leeren", info: "Entfernt nur die Einträge, keine Dateien und keine Uploads") {
                ConfirmButton(text: "Verlauf leeren", icon: nil, kind: .danger, ask: "Den ganzen Verlauf leeren?") { s.history.clear() }
            }
        }
    }

    // Ohne eingerichteten Server ist die Zeile nur ein Hinweis, kein Fehler
    private func serverColor(_ on: Bool, _ ok: Bool?) -> Color {
        if !on { return Theme.muted }
        if ok == true { return Theme.success }
        if ok == false { return Theme.danger }
        return Theme.muted
    }

    private func pickFolder() {
        let p = NSOpenPanel()
        p.canChooseDirectories = true
        p.canChooseFiles = false
        p.canCreateDirectories = true
        p.directoryURL = URL(fileURLWithPath: app.shot.settings.saveFolder)
        if p.runModal() == .OK, let u = p.url { app.shot.settings.saveFolder = u.path }
    }
}

// Tastenkuerzel einer Aktion wie HotkeyEditor in Control: Tastenkappen (rot, wenn ein anderes Programm sie
// belegt hat), mit x entfernen, mit + ein neues aufnehmen (bis zu vier)
private struct HotkeyEditor: View {
    @Environment(AppModel.self) private var app
    let action: String
    @State private var recording = false

    var body: some View {
        let s = app.shot
        let list = s.settings.hotkeys(action)
        HStack(spacing: 8) {
            ForEach(list, id: \.self) { hk in
                HotkeyChip(hotkey: hk, busy: s.isBlocked(action, hk)) {
                    s.settings.setHotkeys(action, list.filter { $0 != hk })
                    s.registerHotkeys()
                }
            }
            if recording {
                HotkeyRecorder { result in
                    recording = false
                    if let r = result, !list.contains(r) { s.settings.setHotkeys(action, list + [r]) }
                    s.registerHotkeys()
                }
            } else if list.count < 4 {
                IconButton(.add, help: "Kürzel hinzufügen", size: 12, side: 30) { recording = true }
            }
        }
    }
}

private struct HotkeyChip: View {
    let hotkey: Hotkey
    let busy: Bool
    let remove: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(hotkey.parts.enumerated()), id: \.offset) { _, part in
                Text(part)
                    .font(.lex(12, .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .frame(minWidth: 28)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(busy ? Theme.dangerFill : Theme.accent))
            }
            IconButton(.close, help: "Kürzel entfernen", size: 9, side: 26, action: remove)
                .foregroundStyle(Theme.muted)
        }
        .padding(EdgeInsets(top: 3, leading: 4, bottom: 3, trailing: 2))
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.subtleHover))
        .help(busy ? "Belegt: ein anderes Programm (oder macOS) nutzt diese Kombination schon." : hotkey.display)
    }
}

// Aufnahmefeld fuer ein neues Kuerzel: "Tastenkombination drücken ...", Esc bricht ab. Solange es offen ist,
// sind die Kuerzel der App abgemeldet, sonst loeste das alte gleich aus.
private struct HotkeyRecorder: View {
    let done: (Hotkey?) -> Void
    @State private var text = "Tastenkombination drücken ..."
    @State private var active = false
    @State private var monitor: Any?
    @State private var finished = false

    var body: some View {
        Text(text)
            .font(.lex(13))
            .foregroundStyle(active ? Theme.fg : Theme.muted)
            .padding(.horizontal, 12)
            .frame(minWidth: 220, minHeight: 30, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color(hex: 0x1F1F1F)))
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.accent, lineWidth: 1))
            .help("Esc bricht ab")
            .onAppear { start() }
            .onDisappear { finish(nil) }
    }

    private func start() {
        AppModel.shared.shot.suspendHotkeys()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { e in
            let f = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if e.type == .flagsChanged {
                var p: [String] = []
                if f.contains(.control) { p.append("Control") }
                if f.contains(.option) { p.append("Wahl") }
                if f.contains(.shift) { p.append("Umschalt") }
                if f.contains(.command) { p.append("Befehl") }
                active = !p.isEmpty
                text = p.isEmpty ? "Tastenkombination drücken ..." : p.joined(separator: "+") + "+ ..."
                return e
            }
            if e.keyCode == 53 && f.intersection([.command, .shift, .option, .control]).isEmpty {
                finish(nil)
                return nil
            }
            guard let hk = Hotkey(event: e) else { return nil }
            if !hk.usable {
                active = true
                text = "Bitte mit Befehl, Wahl oder Control"
                return nil
            }
            finish(hk)
            return nil
        }
    }

    private func finish(_ r: Hotkey?) {
        guard !finished else { return }
        finished = true
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
        done(r)
    }
}

// ---- Schnellzugriff: Bereich, Fenster, Bildschirm, letzte Aufnahme hochladen bzw. bearbeiten ----

struct ShotQuick: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
            quick(.region, "Bereich", "region")
            quick(.window, "Fenster", "window")
            quick(.screen, "Bildschirm", "screen")
            // Ohne Upload-Server: die letzte Aufnahme bearbeiten statt hochladen
            if app.shot.settings.hasServer {
                quick(.upload, "Letzte hochladen", "uploadLast")
            } else {
                quick(.edit, "Letzte bearbeiten", "editLast")
            }
        }
    }

    private func quick(_ icon: Ic, _ text: String, _ id: String) -> some View {
        let k = app.shot.settings.hotkey(id)
        return Button { run(id) } label: {
            HStack(spacing: 10) {
                Icon(icon, size: 15)
                Text(text).lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.ctl)
        .help(ShotSettings.hotkeyLabel(id) + (k.isEmpty ? "" : " (" + k + ")"))
    }

    // Aus dem Hauptfenster oder aus der Menueleiste
    private func run(_ id: String) {
        let s = app.shot
        let main = NSApp.keyWindow?.identifier?.rawValue.hasPrefix("main") == true
        if !main {
            s.captureFromFlyout(id)
        } else if id == "uploadLast" || id == "editLast" {
            s.run(id)
        } else {
            s.captureFromMain(id)
        }
    }
}
