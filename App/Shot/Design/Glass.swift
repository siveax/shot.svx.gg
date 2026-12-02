import SwiftUI
import AppKit

// Liquid Glass fuer die eigenen Fenster der Screenshots (Auswahl, Editor): die Funktion wie unter
// Windows, diese Fenster aber im Stil von macOS. Ab macOS 26 das echte
// Glas, davor das Material von AppKit hinter dem Fenster (wie HUD-Fenster von macOS).
extension View {
    @ViewBuilder
    func glassPanel(_ radius: CGFloat = 18) -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        } else {
            self
                .background(VisualEffect().clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous)))
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
    }

    @ViewBuilder
    func glassCapsule() -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self
                .background(VisualEffect().clipShape(Capsule()))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
    }
}

// Material von AppKit (vor macOS 26): verwischt, was hinter dem Fenster liegt
struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blending: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blending
        v.state = .active
        return v
    }

    func updateNSView(_ v: NSVisualEffectView, context: Context) {
        v.material = material
        v.blendingMode = blending
    }
}

// Knopf in einer Glasleiste (Editor, Kurzinfo): Symbol von macOS, beim Darueberfahren eine helle Flaeche,
// gewaehlt die Akzentfarbe
struct GlassToolStyle: ButtonStyle {
    var selected = false
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        GlassToolBody(configuration: configuration, selected: selected, prominent: prominent)
    }
}

private struct GlassToolBody: View {
    let configuration: ButtonStyleConfiguration
    let selected: Bool
    let prominent: Bool
    @State private var hover = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        configuration.label
            .font(.system(size: 13, weight: prominent ? .semibold : .regular))
            .foregroundStyle(prominent || selected ? Color.white : Color.primary)
            .padding(.horizontal, 9)
            .frame(minWidth: 30, minHeight: 30)
            .background {
                if prominent {
                    Capsule().fill(Color.accentColor.opacity(configuration.isPressed ? 0.8 : hover ? 0.95 : 0.88))
                } else if selected {
                    Capsule().fill(Color.accentColor.opacity(0.9))
                } else {
                    Capsule().fill(Color.white.opacity(configuration.isPressed ? 0.18 : hover ? 0.1 : 0))
                }
            }
            .contentShape(Capsule())
            .opacity(enabled ? 1 : 0.4)
            .animation(.easeOut(duration: 0.12), value: hover)
            .animation(.easeOut(duration: 0.12), value: selected)
            .onHover { hover = $0 }
    }
}
