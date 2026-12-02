import SwiftUI
import AppKit
import Observation

// Kurzinfo genau wie Hud.cs in Control unter Windows (alle Meldungen dieser Art exakt
// gleich): ein eigenes Fenster unten in der Mitte des Hauptbildschirms, 4 pt ueber
// dem Dock, ueber allem und auch ohne offenes Hauptfenster; nimmt keinen Fokus und kommt in keine
// Bildschirmaufnahme. Karte #1C1C1C mit Rand #363636, Radius 12, Abzeichen 20 pt (ok gruen mit Haken, Fehler
// rot mit Kreuz, Info blau mit "i", laufend blau mit Pfeil), Text 14 pt Medium bis 460 pt, darunter optional
// Zusatz (12 pt) oder Fortschritt, rechts kleine Knoepfe. Herein 150 ms Deckkraft und 240 ms von 14 pt
// darunter (kubisch), hinaus 160 ms Deckkraft. Steht ok 2,2 s (mit Knopf 4,5 s), info 3,2 s, Fehler 6 s,
// laufend bis etwas anderes kommt; unter der Maus wartet sie, danach noch 1,5 s. Eine neue ersetzt den Inhalt
// ohne neue Bewegung. Ein Klick auf die Kurzinfo fuehrt die mitgegebene Aktion aus (tap).

struct HudAction {
    let title: String
    let icon: Ic
    let run: () -> Void

    // Ein Knopf aus Titel und Aktion; das Symbol wie in Control zum Titel
    static func one(_ title: String?, _ run: (() -> Void)?) -> [HudAction] {
        guard let t = title, let r = run else { return [] }
        return [HudAction(title: t, icon: symbol(for: t), run: r)]
    }

    static func symbol(for title: String) -> Ic {
        switch title {
        case "Rückgängig": return .undo
        case "Bearbeiten": return .edit
        case "Link kopieren": return .link
        case "Hochladen": return .upload
        case "Erledigt": return .check
        case "Einblenden": return .show
        default: return .open
        }
    }
}

struct HudItem: Identifiable {
    enum Kind { case ok, info, fail, busy }
    let id = UUID()
    let kind: Kind
    let text: String
    var detail: String?
    var progress: Double?
    var actions: [HudAction] = []
    var tap: (() -> Void)?
}

@Observable
@MainActor
final class Hud {
    private(set) var item: HudItem?
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var host: HudPanelHost?
    @ObservationIgnored private var hideWork: DispatchWorkItem?
    @ObservationIgnored private var seconds: Double = 0
    @ObservationIgnored private var shown = false
    @ObservationIgnored private var hovering = false

    func ok(_ text: String, action: String? = nil, run: (() -> Void)? = nil, tap: (() -> Void)? = nil) {
        present(.ok, text, actions: HudAction.one(action, run), tap: tap)
    }

    func info(_ text: String, action: String? = nil, run: (() -> Void)? = nil) {
        present(.info, text, actions: HudAction.one(action, run))
    }

    func fail(_ text: String, _ detail: String? = nil, tap: (() -> Void)? = nil) {
        present(.fail, text, detail: detail, tap: tap)
    }

    // Bleibt stehen, bis etwas anderes kommt (Upload laeuft); progress 0...1 oder nil; tap bricht ab
    func busy(_ text: String, progress: Double? = nil, tap: (() -> Void)? = nil) {
        present(.busy, text, progress: progress, tap: tap)
    }

    func present(_ kind: HudItem.Kind, _ text: String, detail: String? = nil, progress: Double? = nil,
                 actions: [HudAction] = [], tap: (() -> Void)? = nil) {
        item = HudItem(kind: kind, text: text, detail: detail, progress: progress, actions: actions, tap: tap)
        switch kind {
        case .ok: seconds = actions.isEmpty ? 2.2 : 4.5
        case .info: seconds = 3.2
        case .fail: seconds = 6
        case .busy: seconds = 0
        }
        hideWork?.cancel()
        if seconds > 0 && !hovering { restart(seconds) }
        let p = ensurePanel()
        host?.rootView = HudPanelView(hud: self)
        if shown {
            place(p, below: 0)
            return
        }
        shown = true
        p.alphaValue = 0
        place(p, below: 14)
        p.orderFrontRegardless()
        let target = p.frame.offsetBy(dx: 0, dy: 14)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            ctx.timingFunction = CAMediaTimingFunction(name: .linear)
            p.animator().alphaValue = 1
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.33, 1, 0.68, 1)
            p.animator().setFrame(target, display: true)
        }
    }

    func dismiss() {
        hideWork?.cancel()
        guard shown, let p = panel else { return }
        shown = false
        let id = item?.id
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.16
            ctx.timingFunction = CAMediaTimingFunction(name: .linear)
            p.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self = self, !self.shown, self.item?.id == id else { return }
                p.orderOut(nil)
                self.item = nil
            }
        })
    }

    // Sofort weg (vor einer Bildschirmaufnahme)
    func hideNow() {
        hideWork?.cancel()
        shown = false
        item = nil
        panel?.orderOut(nil)
    }

    func hover(_ on: Bool) {
        hovering = on
        if on {
            hideWork?.cancel()
        } else if seconds > 0 && shown {
            restart(1.5)
        }
    }

    private func restart(_ s: Double) {
        hideWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.dismiss() }
        }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
    }

    // Unten in der Mitte des Hauptbildschirms (dem mit der Menueleiste), knapp ueber dem Dock
    private func place(_ p: NSPanel, below: CGFloat) {
        guard let h = host else { return }
        h.layoutSubtreeIfNeeded()
        let size = h.fittingSize
        let vf = (NSScreen.screens.first ?? NSScreen.main)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1512, height: 944)
        p.setFrame(CGRect(x: (vf.midX - size.width / 2).rounded(), y: vf.minY + 4 - below, width: size.width, height: size.height), display: true)
    }

    private func ensurePanel() -> NSPanel {
        if let p = panel { return p }
        let p = NSPanel(contentRect: CGRect(x: 0, y: 0, width: 300, height: 80), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = .statusBar
        p.hidesOnDeactivate = false
        p.isReleasedWhenClosed = false
        p.animationBehavior = .none
        p.sharingType = .none
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let h = HudPanelHost(rootView: HudPanelView(hud: self))
        h.sizingOptions = [.intrinsicContentSize]
        p.contentView = h
        panel = p
        host = h
        return p
    }
}

// Knoepfe in der Kurzinfo reagieren gleich auf den ersten Klick (das Programm bleibt im Hintergrund)
final class HudPanelHost: NSHostingView<HudPanelView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

struct HudPanelView: View {
    let hud: Hud

    var body: some View {
        Group {
            if let it = hud.item {
                HudCard(item: it, hud: hud)
            } else {
                Color.clear.frame(width: 1, height: 1)
            }
        }
        .environment(\.colorScheme, .dark)
    }
}

// Die Karte selbst, Aufbau wie in Hud.cs: Abzeichen links (oben), Texte in der Mitte, Knoepfe rechts
struct HudCard: View {
    let item: HudItem
    let hud: Hud

    var body: some View {
        let tall = (item.detail?.isEmpty == false) || (item.kind == .busy && item.progress != nil)
        HStack(alignment: tall ? VerticalAlignment.top : VerticalAlignment.center, spacing: 0) {
            badge
                .padding(.trailing, 12)
            VStack(alignment: .leading, spacing: 0) {
                Text(item.text)
                    .font(.lex(14, .medium))
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(minHeight: 18)
                    .frame(maxWidth: 460, alignment: .leading)
                if let d = item.detail, !d.isEmpty {
                    Text(d)
                        .font(.lex(12))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
                        .frame(maxWidth: 460, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
                if item.kind == .busy, let p = item.progress {
                    progress(p)
                        .padding(.top, 8)
                        .padding(.bottom, 1)
                }
            }
            if !item.actions.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(item.actions.enumerated()), id: \.offset) { _, a in
                        Button {
                            hud.dismiss()
                            a.run()
                        } label: {
                            HStack(spacing: 6) {
                                Icon(a.icon, size: 12)
                                Text(a.title)
                            }
                        }
                        .buttonStyle(HudButtonStyle())
                    }
                }
                .padding(.leading, 16)
                .padding(.trailing, -6)
                .padding(.vertical, -3)
            }
        }
        // Innenabstand 14/11/14/12 im Rand von 1 (Border in Hud.cs)
        .padding(EdgeInsets(top: 12, leading: 15, bottom: 13, trailing: 15))
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.flyout))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color(hex: 0x363636), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture {
            guard let t = item.tap else { return }
            hud.dismiss()
            t()
        }
        .onHover { hud.hover($0) }
        .shadow(color: .black.opacity(0.45), radius: 10, y: 5)
        .padding(EdgeInsets(top: 10, leading: 16, bottom: 20, trailing: 16))
        .fixedSize()
    }

    private var badge: some View {
        ZStack {
            Circle().fill(badgeColor)
            switch item.kind {
            case .ok:
                Icon(.check, size: 11).foregroundStyle(Color.black)
            case .fail:
                Icon(.close, size: 11).foregroundStyle(Color.black)
            case .busy:
                Icon(.upload, size: 11).foregroundStyle(Color.white)
            case .info:
                Text("i").font(.lex(13, .bold)).foregroundStyle(Color.white)
            }
        }
        .frame(width: 20, height: 20)
    }

    private var badgeColor: Color {
        switch item.kind {
        case .ok: return Theme.success
        case .fail: return Theme.danger
        case .info, .busy: return Theme.accent
        }
    }

    // Wie in Control: Balken 4 pt (Spur #2A2A2A, Radius 2) und Prozent rechts, zusammen 240 pt breit
    private func progress(_ p: Double) -> some View {
        let v = max(0, min(1, p))
        return HStack(spacing: 10) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0x2A2A2A))
                    RoundedRectangle(cornerRadius: 2).fill(Theme.accent).frame(width: g.size.width * v)
                }
            }
            .frame(height: 4)
            Text("\(Int((v * 100).rounded())) %")
                .font(.lex(12))
                .foregroundStyle(Theme.muted)
                .frame(minWidth: 34, alignment: .trailing)
        }
        .frame(width: 240)
    }
}

// Kleiner Knopf im Stil Btn (#232323, Rand #333333, Radius 6), mit dem Innenabstand aus Hud.cs (8/2/10/3, 26 hoch):
// beim Darueberfahren 5 % heller mit hellerem Rand (0,12 s hin, 0,22 s zurueck), beim Druecken 0,97 (Raster)
private struct HudButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HudButtonBody(configuration: configuration)
    }
}

private struct HudButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @State private var over = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let pressed = configuration.isPressed
        configuration.label
            .font(.lex(12, .medium))
            .foregroundStyle(Theme.fg)
            .padding(EdgeInsets(top: 2, leading: 8, bottom: 3, trailing: 10))
            .frame(minHeight: 26)
            .background {
                ZStack {
                    shape.fill(Theme.control)
                    shape.strokeBorder(Theme.controlStroke, lineWidth: 1)
                    shape.fill(Color.white)
                        .animation(Raster.hover(over)) { $0.opacity(over ? 0.05 : 0) }
                    shape.strokeBorder(Theme.controlStrokeHover, lineWidth: 1)
                        .animation(Raster.hover(over)) { $0.opacity(over ? 1 : 0) }
                }
            }
            .contentShape(Rectangle())
            .animation(Raster.press(pressed)) { $0.scaleEffect(pressed ? 0.97 : 1) }
            .onHover { over = $0 }
            .pointerStyle(.link)
    }
}
