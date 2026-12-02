import SwiftUI
import AppKit
import UniformTypeIdentifiers

// Editor wie EditorWindow.cs in Control, im Stil von macOS: Fenster mit durchsichtiger Titelleiste, oben
// schwebend die Werkzeuge (mit Farbe, Groesse und den Schaltern der Form) und rechts die Aktionen, unten die
// Groesse und der Zoom, alles im Glas. Kopieren, Speichern und Hochladen schliessen den Editor (Einstellung),
// die Bestaetigung kommt dann als Kurzinfo. Ungespeichertes fragt beim Schliessen nach.
@MainActor
final class ShotEditor: NSObject, NSWindowDelegate {
    let state: EditorState
    let canvas: EditorCanvas
    let item: ShotItem
    private weak var service: ShotService?
    private var window: NSWindow?
    private var closeConfirmed = false
    private var snackWork: DispatchWorkItem?
    var onClose: (() -> Void)?

    init(image: ShotImage, item: ShotItem, service: ShotService) {
        self.item = item
        self.service = service
        let st0 = EditorState()
        state = st0
        canvas = EditorCanvas(image: image, state: st0)
        super.init()
        canvas.editor = self
        let st = service.settings
        let ci = max(0, min(EditorPalette.colors.count - 1, st.editorColor))
        canvas.color = EditorPalette.colors[ci]
        canvas.level = max(0, min(2, st.editorSize))
        canvas.filled = st.shapeFill
        canvas.textBackground = st.textBackground
        canvas.blur = st.pixelBlur
        canvas.shapeShadow = st.editorShadow
        state.colorIndex = ci
        state.level = canvas.level
        state.filled = st.shapeFill
        state.textBackground = st.textBackground
        state.blur = st.pixelBlur
        canvas.setTool(.select)
        canvas.setTool(.arrow)
    }

    private var settings: ShotSettings? { service?.settings }

    func show() {
        let w = NSWindow(contentRect: startFrame(), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .visible
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 1080, height: 560)
        w.appearance = NSAppearance(named: .darkAqua)
        w.tabbingMode = .disallowed
        w.backgroundColor = NSColor(white: 0.105, alpha: 1)
        w.contentView = NSHostingView(rootView: EditorView(editor: self))
        w.delegate = self
        window = w
        titleChanged()
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
        w.orderFrontRegardless()
        // Die Zeichenflaeche haengt erst nach dem ersten Layout im Fenster
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                guard let self = self else { return }
                self.window?.makeFirstResponder(self.canvas)
            }
        }
    }

    // Gemerkte Groesse, sonst so, dass das Bild moeglichst in Originalgroesse passt
    private func startFrame() -> CGRect {
        let screen = ShotCapture.mouseScreen ?? NSScreen.main
        let vf = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        if let s = settings?.editorFrame, !s.isEmpty {
            let r = NSRectFromString(s)
            if r.width >= 400, r.height >= 300, NSScreen.screens.contains(where: { $0.visibleFrame.intersects(r) }) { return r }
        }
        let k = screen?.backingScaleFactor ?? 2
        let w = max(1080, min(vf.width * 0.9, CGFloat(canvas.image.width) / k + 120))
        let h = max(560, min(vf.height * 0.9, CGFloat(canvas.image.height) / k + 220))
        return CGRect(x: vf.midX - w / 2, y: vf.midY - h / 2, width: w, height: h)
    }

    func titleChanged() {
        guard let w = window else { return }
        w.title = item.name.isEmpty ? "Bearbeiten" : item.name
        w.isDocumentEdited = canvas.dirty
    }

    // ---- Leisten -> Zeichenflaeche (mit Merken wie in Control) ----

    func pick(_ t: EditorTool) {
        canvas.setTool(t)
    }

    func pickColor(_ i: Int) {
        guard i >= 0, i < EditorPalette.colors.count else { return }
        state.colorIndex = i
        settings?.editorColor = i
        canvas.applyColor(EditorPalette.colors[i])
    }

    func pickLevel(_ l: Int) {
        state.level = l
        settings?.editorSize = l
        canvas.applyLevel(l)
    }

    func setFilled(_ on: Bool) {
        state.filled = on
        settings?.shapeFill = on
        canvas.applyFilled(on)
    }

    func setTextBackground(_ on: Bool) {
        state.textBackground = on
        settings?.textBackground = on
        canvas.applyTextBackground(on)
    }

    func setBlur(_ on: Bool) {
        state.blur = on
        settings?.pixelBlur = on
        canvas.applyBlur(on)
    }

    func setShadow(_ on: Bool) {
        canvas.shapeShadow = on
        settings?.editorShadow = on
    }

    // ---- Aktionen ----

    private func result() -> ShotImage {
        let r = canvas.renderResult()
        item.width = r.width
        item.height = r.height
        return r
    }

    // Die bearbeitete Fassung gilt ab jetzt als die Aufnahme: Datei im Verlauf ueberschreiben (nur bei
    // Aufnahmen der App, nie bei fremden Dateien) und den Server nachziehen lassen
    private func keep(_ img: ShotImage) {
        guard let svc = service else { return }
        if !item.filePath.isEmpty, svc.history.find(file: item.filePath) != nil {
            do {
                try ShotFiles.save(img, to: item.filePath)
                item.size = ShotFiles.fileSize(item.filePath)
                svc.history.update(item)
            } catch {
                NSLog("Shot: bearbeitete Fassung nicht gespeichert: %@", error.localizedDescription)
            }
        }
        svc.captureEdited(img, item, syncServer: true)
    }

    func copyResult() {
        let img = result()
        let changed = canvas.dirty
        ShotFiles.copyImage(img)
        service?.sound(.copied)
        canvas.dirty = false
        if changed { keep(img) }
        finish("Bild kopiert", nil, "In die Zwischenablage kopiert", nil, nil)
    }

    @discardableResult
    func saveResult(finish closeAfter: Bool) -> Bool {
        guard let svc = service else { return false }
        let img = result()
        let changed = canvas.dirty
        if item.filePath.isEmpty {
            item.filePath = ShotFiles.newCapturePath(folder: svc.settings.saveFolder)
            item.name = (item.filePath as NSString).lastPathComponent
        }
        do {
            try ShotFiles.save(img, to: item.filePath)
        } catch {
            snack("Speichern fehlgeschlagen: " + error.localizedDescription)
            return false
        }
        item.size = ShotFiles.fileSize(item.filePath)
        if svc.history.find(file: item.filePath) == nil { svc.history.add(item) } else { svc.history.update(item) }
        canvas.dirty = false
        // Datei ist schon geschrieben, fehlt nur noch der Server
        if changed { svc.captureEdited(img, item, syncServer: true) }
        let path = item.filePath
        if closeAfter {
            finish("Gespeichert", { ShotEditor.reveal(path) }, "Gespeichert: " + item.name, "Im Finder zeigen", { ShotEditor.reveal(path) })
        }
        return true
    }

    func saveAs() {
        guard let w = window, let svc = service else { return }
        let p = NSSavePanel()
        p.title = "Sichern unter"
        p.allowedContentTypes = [.png, .jpeg]
        p.nameFieldStringValue = item.name.isEmpty ? "Shot.png" : (item.name as NSString).deletingPathExtension + ".png"
        p.directoryURL = URL(fileURLWithPath: item.filePath.isEmpty ? svc.settings.saveFolder : (item.filePath as NSString).deletingLastPathComponent)
        p.beginSheetModal(for: w) { [weak self] resp in
            guard let self = self, resp == .OK, let url = p.url else { return }
            do {
                try ShotFiles.save(self.result(), to: url.path)
            } catch {
                self.snack("Speichern fehlgeschlagen: " + error.localizedDescription)
                return
            }
            self.canvas.dirty = false
            let path = url.path
            self.finish("Gespeichert", { ShotEditor.reveal(path) }, "Gespeichert: " + url.lastPathComponent, "Im Finder zeigen", { ShotEditor.reveal(path) })
        }
    }

    func uploadResult() {
        guard let svc = service else { return }
        let img = result()
        let changed = canvas.dirty
        // Lokale Datei auf denselben Stand bringen wie den Upload
        if !item.filePath.isEmpty && (changed || !FileManager.default.fileExists(atPath: item.filePath)) {
            try? ShotFiles.save(img, to: item.filePath)
            item.size = ShotFiles.fileSize(item.filePath)
        }
        canvas.dirty = false
        svc.captureEdited(img, item, syncServer: false)
        if !changed {
            // Nichts geaendert: vorhandenen Link nehmen bzw. auf den stillen Upload warten
            svc.shareCapture(img, item)
        } else {
            // Bearbeitet: neue Fassung hochladen, die bisherige danach vom Server loeschen
            svc.uploadImage(img, item, replace: true) { [weak self] h in
                guard let self = self, self.window?.isVisible == true else { return }
                let link = h.link
                self.snack("Link kopiert: " + link, "Öffnen") { [weak self] in self?.service?.open(link) }
            }
        }
        if svc.settings.closeEditorAfter { close(force: true) }
    }

    // Nach Kopieren, Speichern oder Hochladen ist man meist fertig: Fenster zu und die Bestaetigung als
    // Kurzinfo. Mit abgeschaltetem Schalter bleibt der Editor offen und zeigt die Hinweisleiste.
    private func finish(_ hudText: String, _ hudTap: (() -> Void)?, _ snackText: String, _ action: String?, _ run: (() -> Void)?) {
        if settings?.closeEditorAfter ?? true {
            service?.hud.ok(hudText, tap: hudTap)
            close(force: true)
        } else {
            snack(snackText, action, run)
        }
    }

    func snack(_ text: String, _ action: String? = nil, _ run: (() -> Void)? = nil) {
        snackWork?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { state.snack = EditorSnack(text: text, action: action, run: run) }
        let id = state.snack?.id
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self = self, self.state.snack?.id == id else { return }
                withAnimation(.easeOut(duration: 0.2)) { self.state.snack = nil }
            }
        }
        snackWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + (action != nil ? 6 : 3), execute: w)
    }

    static func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    // ---- Schliessen ----

    func close(force: Bool) {
        if force { closeConfirmed = true }
        guard let w = window else { return }
        if force { w.close() } else { w.performClose(nil) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        canvas.commitText()
        guard canvas.dirty && !closeConfirmed else { return true }
        let a = NSAlert()
        a.messageText = "Änderungen speichern?"
        a.informativeText = "Die Markierungen sind noch nicht gespeichert, kopiert oder hochgeladen."
        a.addButton(withTitle: "Speichern")
        a.addButton(withTitle: "Nicht speichern")
        a.addButton(withTitle: "Abbrechen")
        a.beginSheetModal(for: sender) { [weak self] r in
            guard let self = self else { return }
            if r == .alertFirstButtonReturn {
                if self.saveResult(finish: false) {
                    self.closeConfirmed = true
                    sender.close()
                }
            } else if r == .alertSecondButtonReturn {
                self.closeConfirmed = true
                sender.close()
            }
        }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        if let w = window { settings?.editorFrame = NSStringFromRect(w.frame) }
        snackWork?.cancel()
        window?.delegate = nil
        window = nil
        onClose?()
    }
}

// ---- Oberflaeche ----

struct EditorView: View {
    let editor: ShotEditor

    var body: some View {
        ZStack {
            CanvasHost(canvas: editor.canvas)
            VStack(spacing: 0) {
                EditorToolbar(editor: editor)
                    .padding(.top, 34)
                    .padding(.horizontal, 14)
                Spacer(minLength: 0)
                if let s = editor.state.snack {
                    EditorSnackView(snack: s) { editor.state.snack = nil }
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                EditorStatus(editor: editor)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
            }
        }
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}

private struct CanvasHost: NSViewRepresentable {
    let canvas: EditorCanvas

    func makeNSView(context: Context) -> EditorCanvas { canvas }
    func updateNSView(_ nsView: EditorCanvas, context: Context) {}
}

private struct Sep: View {
    var body: some View {
        Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1, height: 18).padding(.horizontal, 4)
    }
}

private struct EditorToolbar: View {
    let editor: ShotEditor
    @State private var colors = false
    @State private var sizes = false

    private struct ToolDef: Identifiable {
        let tool: EditorTool
        let symbol: String
        let help: String
        var id: String { tool.rawValue }
    }

    private static let tools: [ToolDef] = [
        ToolDef(tool: .select, symbol: "cursorarrow", help: "Auswählen und verschieben (V)"),
        ToolDef(tool: .arrow, symbol: "arrow.up.right", help: "Pfeil (A)"),
        ToolDef(tool: .line, symbol: "line.diagonal", help: "Linie (L)"),
        ToolDef(tool: .rect, symbol: "rectangle", help: "Rechteck (R)"),
        ToolDef(tool: .ellipse, symbol: "circle", help: "Ellipse (E)"),
        ToolDef(tool: .pen, symbol: "scribble", help: "Stift (P)"),
        ToolDef(tool: .highlight, symbol: "highlighter", help: "Markieren (H)"),
        ToolDef(tool: .text, symbol: "textformat", help: "Text (T)"),
        ToolDef(tool: .number, symbol: "1.circle", help: "Nummerierte Schritte (N)"),
        ToolDef(tool: .pixelate, symbol: "checkerboard.rectangle", help: "Verpixeln (B)"),
        ToolDef(tool: .crop, symbol: "crop", help: "Zuschneiden (C)"),
    ]

    private static func dot(_ l: Int) -> CGFloat { l == 0 ? 5 : l == 2 ? 12 : 8 }

    var body: some View {
        let st = editor.state
        HStack(spacing: 10) {
            HStack(spacing: 2) {
                ForEach(EditorToolbar.tools) { t in
                    Button { editor.pick(t.tool) } label: { Image(systemName: t.symbol).frame(width: 16) }
                        .buttonStyle(GlassToolStyle(selected: st.tool == t.tool))
                        .help(t.help)
                }
                if st.tool != .crop {
                    Sep()
                    Button { colors = true } label: {
                        HStack(spacing: 5) {
                            Circle().fill(Color(nsColor: EditorPalette.colors[st.colorIndex]))
                                .frame(width: 16, height: 16)
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(GlassToolStyle())
                    .help("Farbe (1 bis 8)")
                    .popover(isPresented: $colors, arrowEdge: .bottom) { palette }
                    Button { sizes = true } label: {
                        HStack(spacing: 5) {
                            Circle().fill(Color.primary).frame(width: EditorToolbar.dot(st.level), height: EditorToolbar.dot(st.level)).frame(width: 16)
                            Image(systemName: "chevron.down").font(.system(size: 8, weight: .semibold)).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(GlassToolStyle())
                    .help("Größe")
                    .popover(isPresented: $sizes, arrowEdge: .bottom) { levels }
                }
                if st.showFill {
                    Button { editor.setFilled(!st.filled) } label: { Label("Gefüllt", systemImage: "square.fill") }
                        .buttonStyle(GlassToolStyle(selected: st.filled))
                        .help("Rechteck und Ellipse gefüllt zeichnen")
                }
                if st.showTextBg {
                    Button { editor.setTextBackground(!st.textBackground) } label: { Label("Hintergrund", systemImage: "character.textbox") }
                        .buttonStyle(GlassToolStyle(selected: st.textBackground))
                        .help("Text auf farbigem Hintergrund")
                }
                if st.showBlur {
                    Button { editor.setBlur(!st.blur) } label: { Label("Weich", systemImage: "drop") }
                        .buttonStyle(GlassToolStyle(selected: st.blur))
                        .help("Weichzeichnen statt Verpixeln")
                }
                if st.tool == .crop {
                    Sep()
                    Button { editor.canvas.applyCrop() } label: { Label("Zuschneiden", systemImage: "checkmark") }
                        .buttonStyle(GlassToolStyle(prominent: true))
                        .help("Zuschneiden anwenden (Eingabe)")
                    Button { editor.canvas.resetCropDraft() } label: { Label("Ganzes Bild", systemImage: "arrow.up.left.and.arrow.down.right") }
                        .buttonStyle(GlassToolStyle())
                    Button { editor.pick(.select) } label: { Text("Abbrechen") }
                        .buttonStyle(GlassToolStyle())
                        .help("Abbrechen (Esc)")
                }
                Sep()
                Button { editor.canvas.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(GlassToolStyle())
                    .disabled(!st.canUndo)
                    .help("Rückgängig (Befehl+Z)")
                Button { editor.canvas.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                    .buttonStyle(GlassToolStyle())
                    .disabled(!st.canRedo)
                    .help("Wiederholen (Umschalt+Befehl+Z)")
                Button { editor.canvas.deleteSelected() } label: { Image(systemName: "trash") }
                    .buttonStyle(GlassToolStyle())
                    .disabled(!st.canDelete)
                    .help("Markierung löschen (Rücktaste)")
                Button { editor.setShadow(!st.shadow) } label: { Image(systemName: "shadow") }
                    .buttonStyle(GlassToolStyle(selected: st.shadow))
                    .help("Schatten unter Pfeilen, Formen und Text")
            }
            .padding(4)
            .glassCapsule()
            .fixedSize()
            Spacer(minLength: 0)
            HStack(spacing: 2) {
                Button { editor.copyResult() } label: { Label("Kopieren", systemImage: "doc.on.doc") }
                    .buttonStyle(GlassToolStyle())
                    .help("Ergebnis in die Zwischenablage (Befehl+C)")
                Button { editor.saveResult(finish: true) } label: { Label("Sichern", systemImage: "square.and.arrow.down") }
                    .buttonStyle(GlassToolStyle())
                    .help("Sichern (Befehl+S)")
                Button { editor.saveAs() } label: { Image(systemName: "square.and.arrow.down.on.square") }
                    .buttonStyle(GlassToolStyle())
                    .help("Sichern unter (Umschalt+Befehl+S)")
                // Hochladen nur mit eingerichtetem Upload-Server
                if AppModel.shared.shot.settings.hasServer {
                    Button { editor.uploadResult() } label: { Label("Hochladen", systemImage: "square.and.arrow.up") }
                        .buttonStyle(GlassToolStyle(prominent: true))
                        .help("Hochladen und Link kopieren (Befehl+U)")
                        .padding(.leading, 4)
                }
            }
            .padding(4)
            .glassCapsule()
            .fixedSize()
        }
    }

    private var palette: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 8), count: 4), spacing: 8) {
            ForEach(0..<EditorPalette.colors.count, id: \.self) { i in
                Button {
                    colors = false
                    editor.pickColor(i)
                } label: {
                    Circle()
                        .fill(Color(nsColor: EditorPalette.colors[i]))
                        .frame(width: 30, height: 30)
                        .overlay(Circle().strokeBorder(Color.white.opacity(editor.state.colorIndex == i ? 0.95 : 0.25), lineWidth: editor.state.colorIndex == i ? 2.5 : 1))
                }
                .buttonStyle(.plain)
                .help(EditorPalette.names[i] + " (\(i + 1))")
            }
        }
        .padding(12)
    }

    private var levels: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Button {
                    sizes = false
                    editor.pickLevel(i)
                } label: {
                    HStack(spacing: 12) {
                        Circle().fill(Color.primary).frame(width: EditorToolbar.dot(i), height: EditorToolbar.dot(i)).frame(width: 16)
                        Text(EditorPalette.sizeNames[i])
                        Spacer(minLength: 0)
                        if editor.state.level == i { Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)) }
                    }
                    .frame(width: 130)
                }
                .buttonStyle(GlassToolStyle())
            }
        }
        .padding(8)
    }
}

private struct EditorStatus: View {
    let editor: ShotEditor

    var body: some View {
        let st = editor.state
        HStack {
            Text(st.sizeText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .glassCapsule()
            Spacer()
            HStack(spacing: 2) {
                Button { editor.canvas.zoomStep(-1, nil) } label: { Image(systemName: "minus.magnifyingglass") }
                    .buttonStyle(GlassToolStyle())
                    .help("Verkleinern (Befehl+Minus)")
                Button { editor.canvas.setZoomPercent(100, around: nil) } label: { Text(st.zoomText).monospacedDigit().frame(minWidth: 44) }
                    .buttonStyle(GlassToolStyle())
                    .help("Originalgröße (Befehl+1)")
                Button { editor.canvas.zoomStep(1, nil) } label: { Image(systemName: "plus.magnifyingglass") }
                    .buttonStyle(GlassToolStyle())
                    .help("Vergrößern (Befehl+Plus)")
                Button { editor.canvas.fitToView() } label: { Label("Anpassen", systemImage: "arrow.up.left.and.down.right.magnifyingglass") }
                    .buttonStyle(GlassToolStyle())
                    .help("An das Fenster anpassen (Befehl+0)")
            }
            .padding(3)
            .glassCapsule()
            .fixedSize()
        }
    }
}

private struct EditorSnackView: View {
    let snack: EditorSnack
    let close: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 16)).foregroundStyle(.green)
            Text(snack.text).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
            if let a = snack.action, let r = snack.run {
                Button {
                    close()
                    r()
                } label: { Text(a) }
                    .buttonStyle(GlassToolStyle())
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, snack.action == nil ? 16 : 6)
        .padding(.vertical, 6)
        .frame(maxWidth: 560)
        .glassCapsule()
        .fixedSize()
    }
}
