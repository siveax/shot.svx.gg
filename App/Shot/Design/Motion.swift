import SwiftUI

// Bewegung wie in Motion.cs von Control (Windows ist das Vorbild): kurz, weich auslaufend, nie im Weg. Seiten und
// Karten blenden beim Erscheinen ein und gleiten ein paar Punkte nach oben (FadeIn), die Teile einer Seite
// nacheinander (Stagger wie Motion.Enter: ab 30 ms je 32 ms spaeter, die ersten neun), ein neuer Reiter kurz
// (tabIn wie Motion.TabIn). Eine eingebettete Ansicht (WKWebView) kommt erst dazu, wenn die Bewegung um sie steht
// (revealNative wie Motion.RevealAfter mit NativeCover). Alle Zeiten stehen im Raster (Ux.swift).

// MARK: - Kurven

// Die Kurven von WPF, exakt nachgerechnet statt ueber eine Bezier-Kurve angenaehert: CubicEase (Motion.Out,
// Motion.InOut), QuinticEase (Menues) und BackEase mit Amplitude (Navigation, Fx.Pop, Motion.Spring)
struct CtlCurve: CustomAnimation {
    enum Kind: Hashable, Sendable {
        case cubicOut, cubicInOut, quinticOut
        case backOut(Double)
    }

    var kind: Kind
    var duration: TimeInterval

    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        guard time < duration else { return nil }
        return value.scaled(by: CtlCurve.progress(kind, time / duration))
    }

    // Anteil des Wegs nach dem Anteil t der Zeit (0 bis 1)
    static func progress(_ kind: Kind, _ t: Double) -> Double {
        switch kind {
        case .cubicOut:
            return 1 - pow(1 - t, 3)
        case .cubicInOut:
            return t < 0.5 ? 4 * t * t * t : 1 - pow(2 - 2 * t, 3) / 2
        case .quinticOut:
            return 1 - pow(1 - t, 5)
        case .backOut(let a):
            // BackEase: EaseIn f(t) = t^3 - t * a * sin(pi * t), EaseOut ist 1 - f(1 - t)
            let u = 1 - t
            return 1 - (u * u * u - u * Swift.max(0, a) * sin(Double.pi * u))
        }
    }
}

extension Animation {
    // CubicEase EaseOut (Motion.Out): fast alle Bewegungen von Control
    static func out(_ seconds: Double, delay: Double = 0) -> Animation {
        Animation(CtlCurve(kind: .cubicOut, duration: seconds)).delay(delay)
    }

    // CubicEase EaseInOut (Motion.InOut)
    static func inOut(_ seconds: Double, delay: Double = 0) -> Animation {
        Animation(CtlCurve(kind: .cubicInOut, duration: seconds)).delay(delay)
    }

    // BackEase EaseOut: laeuft ein wenig ueber das Ziel und zurueck (Motion.Spring 0,35; Navigation 0,1 und 0,2;
    // Fx.Pop 0,5)
    static func back(_ seconds: Double, amplitude: Double = 0.35, delay: Double = 0) -> Animation {
        Animation(CtlCurve(kind: .backOut(amplitude), duration: seconds)).delay(delay)
    }

    // QuinticEase EaseOut (MenuEase der Menues)
    static func quintOut(_ seconds: Double, delay: Double = 0) -> Animation {
        Animation(CtlCurve(kind: .quinticOut, duration: seconds)).delay(delay)
    }
}

// MARK: - Einblenden

// Einblenden und dabei um dy nach oben gleiten (Motion.FadeIn): die Deckkraft in hoechstens 0,24 s (oder fade), das
// Gleiten in der ganzen Dauer, beides weich auslaufend; danach steht alles wie vorher. animate false: gleich da (ein
// Teil, der erst nach dem Aufbau der Seite dazukommt, wie unter Windows ohne Bewegung).
// geometryGroup (seit dem 30.11.2026): der Teil gleitet als Ganzes. Ohne die Gruppe reicht SwiftUI das Gleiten an jede
// einzelne Ansicht darin weiter, und jede bewegt sich nach ihrer eigenen Vorgabe: die Markierung der Reiter (Segmented),
// die im selben Augenblick ohne Bewegung an ihren Platz gesetzt wird, stand dann schon oben, waehrend die Texte der
// Reiter noch einflogen.
struct FadeIn: ViewModifier {
    var delay: Double
    var dy: CGFloat
    var duration: Double
    var fade: Double
    @State private var lit: Bool
    @State private var moved: Bool

    init(delay: Double = 0, dy: CGFloat = Raster.rise, duration: Double = Raster.enterDuration, fade: Double? = nil, animate: Bool = true) {
        self.delay = delay
        self.dy = dy
        self.duration = duration
        self.fade = fade ?? Swift.min(duration, Raster.fadeCap)
        _lit = State(initialValue: !animate)
        _moved = State(initialValue: !animate || dy == 0)
    }

    func body(content: Content) -> some View {
        content
            .geometryGroup()
            .offset(y: moved ? 0 : dy)
            .opacity(lit ? 1 : 0)
            .onAppear {
                if !moved { withAnimation(.out(duration, delay: delay)) { moved = true } }
                if !lit { withAnimation(.out(fade, delay: delay)) { lit = true } }
            }
    }
}

extension View {
    func fadeIn(_ delay: Double = 0, dy: CGFloat = Raster.rise, duration: Double = Raster.enterDuration) -> some View {
        modifier(FadeIn(delay: delay, dy: dy, duration: duration))
    }

    // Neuer Reiter oder Bereich (Motion.TabIn): sofort, 6 Punkte, 0,22 s
    func tabIn() -> some View {
        modifier(FadeIn(delay: 0, dy: Raster.switchDy, duration: Raster.switchDuration))
    }

    // Nur kurz einblenden, nicht gleiten (Motion.FadeIn 0/0/140 fuer "native" in MainWindow)
    func fadeInNative() -> some View {
        modifier(FadeIn(delay: 0, dy: 0, duration: Raster.nativeDuration))
    }

    // Einblenden der Aufgaben (Fx.FadeIn in Tasks/Fx.cs): Deckkraft 0,2 s, Gleiten 0,26 s, beides weich auslaufend
    func fxIn(_ delay: Double = 0, dy: CGFloat) -> some View {
        modifier(FadeIn(delay: delay, dy: dy, duration: Raster.fxSlide, fade: Raster.fxFade))
    }
}

// MARK: - Teile einer Seite (Motion.Enter)

// Wie eine Seite ihre Teile einblendet: on false heisst alles steht sofort (Inhalt eines Reiters, der als Ganzes
// kommt; Bereich der Einstellungen beim Wechsel); first: Teile davor (die zweite Leiste der Einstellungen)
struct EnterSpec: Equatable {
    var on = true
    var first = 0
}

// Platz in der Staffelung einer Seite: der erste Teil ist first, jeder weitere einen Schritt spaeter (die ersten
// neun, der Rest mit dem neunten). origin ist der Aufbau der Seite; live false heisst ohne Bewegung.
struct StaggerSlot: Equatable {
    var first = 0
    var start = Raster.staggerStart
    var step = Raster.staggerStep
    var max = Raster.staggerMax
    var dy: CGFloat = Raster.rise
    var duration = Raster.enterDuration
    var live = true
    var origin = Date()

    // Beginn des Teils n (ab first), gerechnet vom Aufbau der Seite
    func offset(_ n: Int) -> Double {
        start + Double(Swift.min(first + n, max)) * step
    }

    // Verzoegerung des Teils n ab jetzt (kommt ein Teil spaeter dazu, beginnt er sofort)
    func delay(_ n: Int) -> Double {
        Swift.max(0, offset(n) - Date().timeIntervalSince(origin))
    }

    // Wann der Teil n steht
    func settles(_ n: Int) -> Date {
        origin.addingTimeInterval(offset(n) + duration)
    }

    // Gehoert ein Teil, der jetzt entsteht, noch zum Aufbau? Der Platz wird weitergegeben, ohne dass die Seite neu
    // rechnet (Umgebung, Unteransichten); was nach Raster.openWindow entsteht, steht darum hier sofort da.
    var running: Bool {
        live && Date().timeIntervalSince(origin) < Raster.openWindow
    }

    // Derselbe Takt, n Teile weiter
    func from(_ n: Int) -> StaggerSlot {
        var s = self
        s.first += n
        return s
    }
}

private struct EnterSpecKey: EnvironmentKey {
    static let defaultValue = EnterSpec()
}

private struct StaggerSlotKey: EnvironmentKey {
    static let defaultValue: StaggerSlot? = nil
}

private struct RevealAtKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    var enterSpec: EnterSpec {
        get { self[EnterSpecKey.self] }
        set { self[EnterSpecKey.self] = newValue }
    }

    // Platz einer Ansicht mit mehreren Teilen (RowGroup, Karten der Uebersicht) in der Staffelung ihrer Seite
    var staggerSlot: StaggerSlot? {
        get { self[StaggerSlotKey.self] }
        set { self[StaggerSlotKey.self] = newValue }
    }

    // Wann die Bewegung um den Inhalt steht (TabPage fuer den Inhalt eines Reiters, Einstellungen fuer ihre
    // Bereiche); ohne Wert sofort. revealNative wartet darauf.
    var revealAt: Date? {
        get { self[RevealAtKey.self] }
        set { self[RevealAtKey.self] = newValue }
    }
}

// Wie viele Teile eine Unteransicht in der Staffelung ist: normal einer; eine RowGroup so viele wie Zeilen (unter
// Windows ist jede Einstellungszeile ein eigenes Kind der Seite), eigene mit .staggerParts(n)
private struct StaggerPartsKey: ContainerValueKey {
    static let defaultValue = 1
}

extension ContainerValues {
    var staggerParts: Int {
        get { self[StaggerPartsKey.self] }
        set { self[StaggerPartsKey.self] = newValue }
    }
}

extension View {
    // Diese Ansicht ist n Teile der Seite (Karten der Uebersicht in zwei Spalten, Liste und Karte daneben);
    // ihre Teile blenden mit .staggerPart(i) selbst ein
    func staggerParts(_ n: Int) -> some View {
        containerValue(\.staggerParts, n)
    }

    // Teil i einer Ansicht mit .staggerParts: blendet zu seinem Platz ein (ausserhalb einer Seite gleich da)
    func staggerPart(_ i: Int) -> some View {
        modifier(StaggerPartFade(index: i))
    }
}

private struct StaggerPartFade: ViewModifier {
    let index: Int
    @Environment(\.staggerSlot) private var slot

    @ViewBuilder
    func body(content: Content) -> some View {
        if let s = slot {
            content
                .environment(\.staggerSlot, nil)
                .modifier(FadeIn(delay: s.delay(index), dy: s.dy, duration: s.duration, animate: s.running))
        } else {
            content
        }
    }
}

// Die Unteransichten als Teile einer Seite (Motion.Enter): jede blendet an ihrem Platz ein; eine mit mehreren
// Teilen bekommt ihren ersten Platz und blendet ihre Teile selbst ein. inner gilt fuer alles darin.
struct StaggerParts: View {
    let subs: SubviewsCollection
    let slot: StaggerSlot
    var inner = EnterSpec()

    var body: some View {
        let firsts = StaggerParts.firsts(subs)
        ForEach(subs) { s in
            let i = subs.firstIndex(where: { $0.id == s.id }) ?? 0
            let n = i < firsts.count ? firsts[i] : 0
            if s.containerValues.staggerParts == 1 {
                s.environment(\.staggerSlot, nil)
                    .environment(\.enterSpec, inner)
                    .modifier(FadeIn(delay: slot.delay(n), dy: slot.dy, duration: slot.duration, animate: slot.running))
            } else {
                s.environment(\.staggerSlot, slot.from(n))
                    .environment(\.enterSpec, inner)
            }
        }
    }

    // Platz des ersten Teils jeder Unteransicht (von 0 an)
    static func firsts(_ subs: SubviewsCollection) -> [Int] {
        var out: [Int] = []
        var n = 0
        for s in subs {
            out.append(n)
            n += Swift.max(0, s.containerValues.staggerParts)
        }
        return out
    }

    // Alle Teile zusammen
    static func count(_ subs: SubviewsCollection) -> Int {
        var n = 0
        for s in subs { n += Swift.max(0, s.containerValues.staggerParts) }
        return n
    }
}

// Die Kinder nacheinander einblenden (Motion.Stagger und Enter): ab start je step spaeter, die ersten max, der Rest
// mit dem letzten. Nur beim Aufbau: was spaeter dazukommt (nach Raster.openWindow), steht wie unter Windows sofort da.
// Eine Seite davor kann den Beginn verschieben oder das Staffeln abschalten (enterSpec).
struct Stagger<Content: View>: View {
    var start: Double = Raster.staggerStart
    var step: Double = Raster.staggerStep
    var max = Raster.staggerMax
    var dy: CGFloat = Raster.rise
    var spacing: CGFloat = 0
    @ViewBuilder var content: Content
    @Environment(\.enterSpec) private var spec
    @State private var born = Date()

    var body: some View {
        let live = spec.on && Date().timeIntervalSince(born) < Raster.openWindow
        let slot = StaggerSlot(first: spec.first, start: start, step: step, max: max, dy: dy,
                               duration: Raster.enterDuration, live: live, origin: born)
        Group(subviews: content) { subs in
            VStack(alignment: .leading, spacing: spacing) {
                StaggerParts(subs: subs, slot: slot, inner: spec.on ? EnterSpec() : spec)
            }
        }
    }
}

// MARK: - Eingebettete Ansichten

// Eine eingebettete Ansicht (WKWebView in Control: Konsole, Kameras, Bereiche der
// Einstellungen) wie Motion.RevealAfter mit NativeCover unter Windows: bis die Bewegung um sie steht (revealAt),
// liegt eine Decke in der Farbe darunter auf ihr (sie blendet und gleitet mit), danach noch Raster.coverHold, dann
// blendet die Decke in Raster.coverFade aus. Nur beim Erscheinen; bleibt die Ansicht stehen, kommt keine Decke.
struct NativeReveal: ViewModifier {
    let color: Color
    @Environment(\.revealAt) private var at
    @State private var covered = true

    func body(content: Content) -> some View {
        content
            .overlay {
                Rectangle()
                    .fill(color)
                    .opacity(covered ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .onAppear {
                let wait = Swift.max(0, (at ?? Date()).timeIntervalSinceNow) + Raster.coverHold
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                    withAnimation(.out(Raster.coverFade)) { covered = false }
                }
            }
    }
}

extension View {
    func revealNative(_ color: Color = Theme.bg) -> some View {
        modifier(NativeReveal(color: color))
    }
}

// MARK: - Kleines

// Zahl beim Erscheinen hochzaehlen (Motion.CountUp, Kennzahlen): von 0 auf den Wert in duration, weich auslaufend
// (CubicEase), der Text je Bild neu. Ob gezaehlt wird, steht beim Entstehen fest; danach (oder mit animate false) steht
// der Wert. Schrift und Farbe kommen von aussen wie bei Text.
struct CountUp: View {
    let value: Double
    let duration: Double
    let format: (Double) -> String
    @State private var start = Date()
    @State private var done: Bool

    init(_ value: Double, duration: Double = 0.6, animate: Bool = true, format: @escaping (Double) -> String) {
        self.value = value
        self.duration = duration
        self.format = format
        _done = State(initialValue: !animate || value == 0 || duration <= 0)
    }

    var body: some View {
        if done {
            Text(format(value))
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 60)) { t in
                Text(format(value * CtlCurve.progress(.cubicOut, CountUp.share(t.date, start, duration))))
            }
            .task {
                try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
                done = true
            }
        }
    }

    // Anteil der Zeit seit dem Beginn (0 bis 1)
    static func share(_ now: Date, _ start: Date, _ duration: Double) -> Double {
        Swift.min(1, Swift.max(0, now.timeIntervalSince(start) / duration))
    }
}

// Kurz kleiner und federnd zurueck (Fx.Pop beim Haken): erst 0,6, einen Augenblick spaeter in 0,32 s auf 1
// (BackEase, Amplitude 0,5). Getrennt, sonst fasst SwiftUI beides zu einer Aenderung ohne Bewegung zusammen.
@MainActor
func popScale(_ set: @escaping (CGFloat) -> Void) {
    var t = Transaction()
    t.disablesAnimations = true
    withTransaction(t) { set(0.6) }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
        withAnimation(.back(Raster.popDuration, amplitude: Raster.popAmplitude)) { set(1) }
    }
}
