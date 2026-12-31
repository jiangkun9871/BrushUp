import SwiftUI

/// The Mac shows everything at 100% (TARGETED_DEVICE_FAMILY includes 6); as the screen is further away, text and icons are slightly larger. No change on the phone
let ZOOM: CGFloat = 1.08

/// The system text sizes: they follow the system on the phone and are enlarged on the Mac (which ignores the system text size, so they are fixed)
extension Font {
    static var caption2: Font { .system(size: 11 * ZOOM) }
    static var caption: Font { .system(size: 12 * ZOOM) }
    static var footnote: Font { .system(size: 13 * ZOOM) }
    static var subheadline: Font { .system(size: 15 * ZOOM) }
    static var body: Font { .system(size: 17 * ZOOM) }
    static var headline: Font { .system(size: 17 * ZOOM, weight: .semibold) }
    static var title3: Font { .system(size: 20 * ZOOM) }
}

extension View {
    /// Text without an explicit size is slightly larger on the Mac too
    @ViewBuilder func macType() -> some View {
        font(.body)
    }

    /// Side margins of lists, aligned with the page title
    func listMargins(_ phone: CGFloat = 8) -> some View {
        contentMargins(.horizontal, 4, for: .scrollContent).macRows(66)
    }

    /// List rows are short by default on the Mac, so make them taller; no change on the phone
    @ViewBuilder func macRows(_ h: CGFloat) -> some View {
        environment(\.defaultMinListRowHeight, h)
    }

    /// Notes inside a list: placed as a normal row rather than a system footer (which gets a white background on the Mac)
    func listNote() -> some View {
        font(.footnote)
            .foregroundStyle(Theme.sub)
            .listRowBackground(Theme.paper)
            .listRowSeparator(.hidden)
    }
}
import UIKit

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Color {
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

/// 刷百遍 navy and gold. Light: pale grey-white paper, deep navy, touches of gold. Dark: midnight blue with gold highlights
enum Theme {
    // paper and ink
    static let paper = Color.dyn(0xF5F6F8, 0x0B1020)
    static let card = Color.dyn(0xFFFFFF, 0x141A2E)
    static let side = Color.dyn(0xECEEF3, 0x0E1428)   // Mac sidebar
    static let line = Color.dyn(0xDFE2E8, 0x232B45)
    static let ink = Color.dyn(0x141A2E, 0xEEF0F6)
    static let sub = Color.dyn(0x5A6175, 0x9097AD)

    // primary: button fill (a brighter navy in dark mode)
    static let primary = Color.dyn(0x1E2D6B, 0x3A4FA8)
    static let onPrimary = Color.dyn(0xFFFFFF, 0xFFFFFF)
    // highlight: today's number, progress, the word in examples, level dots (gold in dark mode)
    static let hl = Color.dyn(0x1E2D6B, 0xF0B93A)
    static let gold = Color.dyn(0xE3A21A, 0xF0B93A)
    static let red = Color.dyn(0xC23B30, 0xE0574B)
    /// Brush stroke behind text; darker in dark mode so white text stays readable
    static let brush = Color.dyn(0xF0B93A, 0xB98A1F)
    /// Colour of the wordmark and the slogan
    static let brandInk = Color.dyn(0x1E2D6B, 0xEEF0F6)
    /// Text on top of gold
    static let onGold = Color.dyn(0x1E2D6B, 0x141A2E)
    /// Charts: reviews are blue (navy in light mode, bright blue in dark), new words are yellow, with the same meaning in both
    static let chart1 = Color.dyn(0x1E2D6B, 0x7F96F2)
    static let chart2 = Color.dyn(0xE3A21A, 0xF0B93A)

    // The big card for today: deep navy in both modes, with gold on it
    static let night = LinearGradient(colors: [Color.dyn(0x31458F, 0x2B3C86), Color.dyn(0x18235A, 0x161F4C)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let shine = Color(UIColor(hex: 0xF6C453))
    static let onShine = Color(UIColor(hex: 0x18235A))

    // system controls (switches, segments, tab bar)
    static let accent = Color.dyn(0x1E2D6B, 0xF0B93A)
    static let accentSoft = Color.dyn(0xE6E9F3, 0x1A2240)
    static let ok = hl
    static let okSoft = accentSoft
    static let hmm = Color.dyn(0x9A6500, 0xF0B93A)
    static let hmmSoft = Color.dyn(0xFBF0D6, 0x33280F)
    static let no = red
    static let noSoft = Color.dyn(0xF8E1DE, 0x3A1C1A)
    static let known = Color.dyn(0xD5D9E0, 0x2E3550)
    static let newC = Color.dyn(0xA7ADBD, 0x4E5670)

    // bottom buttons on the study page: fill and text colours
    static let okFill = primary
    static let okOn = onPrimary
    static let hmmFill = gold
    static let hmmOn = Color.dyn(0x2E1F00, 0x2E1F00)
    static let noFill = red
    static let onFill = Color.dyn(0xFFFFFF, 0xFFFFFF)

    // English words to learn and large numbers are in serif, everything else in the system font
    /// Large numbers: semi-bold system serif, same as the English words (tried rounded and the system font, this still looks best)
    static func num(_ size: CGFloat) -> Font { word(size) }
    /// The name BrushUp and the English slogan: rounded, matching the icon
    static func brand(_ size: CGFloat) -> Font { .system(size: size * ZOOM, weight: .bold, design: .rounded) }
    /// Large titles such as on the finish page: bold system font
    static func title(_ size: CGFloat) -> Font { .system(size: size * ZOOM, weight: .bold) }
    /// English words: semi-bold system serif (New York)
    static func word(_ size: CGFloat) -> Font { .system(size: size * ZOOM, weight: .semibold, design: .serif) }
    /// Chinese meanings and translations: Source Han Serif; any English inside stays in New York, matching the words
    static func zh(_ size: CGFloat, bold: Bool = false) -> Font { Song.font(size, bold: bold) }
    /// Examples: regular system serif
    static func ex(_ size: CGFloat) -> Font { .system(size: size * ZOOM, design: .serif) }

    /// Bold ink-coloured navigation titles
    static func setupAppearance() {
        let ink = UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: 0xEEF0F6) : UIColor(hex: 0x141A2E) }
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont.systemFont(ofSize: 32, weight: .heavy), .foregroundColor: ink]
        UINavigationBar.appearance().titleTextAttributes = [.font: UIFont.systemFont(ofSize: 17, weight: .semibold), .foregroundColor: ink]
    }
}

/// The system serif has no Chinese glyphs and falls back to a sans face. This bundles Noto Serif SC (SIL OFL 1.1) to go with New York
enum Song {
    private static let ready: Void = {
        for n in ["BrushUpSong-Medium", "BrushUpSong-Bold"] {
            if let u = Bundle.main.url(forResource: n, withExtension: "ttf") { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
        }
    }()
    private static var made: [String: Font] = [:]

    static func font(_ size: CGFloat, bold: Bool) -> Font {
        _ = ready
        let pt = size * ZOOM
        let id = "\(pt)\(bold)"
        if let f = made[id] { return f }
        // The Chinese font goes first; it only has Chinese characters and punctuation, so letters and digits fall through to the system serif.
        // The other way round, the system picks its own Chinese punctuation and leaves a wide gap after commas
        let base = UIFont.systemFont(ofSize: pt, weight: bold ? .bold : .regular).fontDescriptor
        let d = UIFontDescriptor(name: bold ? "BrushUpSong-Bold" : "BrushUpSong-Medium", size: pt)
            .addingAttributes([.cascadeList: [base.withDesign(.serif) ?? base]])
        let f = Font(UIFont(descriptor: d, size: pt))
        made[id] = f
        return f
    }
}

/// Shape of an ink stroke: slightly thin at the start, pressed at the end
struct BrushStroke: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        var p = Path()
        p.move(to: pt(0.013, 0.5))
        p.addCurve(to: pt(0.62, 0.286), control1: pt(0.12, 0.143), control2: pt(0.4, 0.214))
        p.addCurve(to: pt(0.98, 0.357), control1: pt(0.8, 0.357), control2: pt(0.93, 0.143))
        p.addCurve(to: pt(0.9, 0.786), control1: pt(1.0, 0.571), control2: pt(0.96, 0.786))
        p.addCurve(to: pt(0.1, 0.786), control1: pt(0.6, 0.786), control2: pt(0.3, 0.857))
        p.addCurve(to: pt(0.013, 0.5), control1: pt(0.027, 0.786), control2: pt(0.007, 0.643))
        p.closeSubpath()
        return p
    }
}

/// Study progress: one brush stroke, painted as far as you have got
struct InkProgress: View {
    let value: Double
    let total: Double
    var ink: Color = Theme.hl
    var track: Color = Theme.line
    var height: CGFloat = 13
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        GeometryReader { geo in
            let frac = CGFloat(total > 0 ? min(1, value / total) : 0)
            ZStack(alignment: .leading) {
                BrushStroke().fill(track)
                BrushStroke().fill(ink)
                    .mask(alignment: .leading) { Rectangle().frame(width: geo.size.width * frac) }
            }
            .animation(calm ? nil : .spring(response: 0.55, dampingFraction: 0.85), value: frac)
        }
        .frame(height: height)
    }
}

/// A small label like a seal: thin outline in the same colour as the text
struct SealTag: View {
    let text: String
    var color: Color = Theme.red
    var body: some View {
        Text(text)
            .font(.system(size: 12 * ZOOM, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(color, lineWidth: 1.5))
    }
}

/// A section on a page: a rounded card. `tall` takes all the height it is offered
struct CardBox: ViewModifier {
    var tall = false
    func body(content: Content) -> some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: tall ? .infinity : nil, alignment: .topLeading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// The home page comes up piece by piece from behind the opening screen. The pieces only move: nothing here can leave one hidden
private struct Rise: ViewModifier {
    let step: Int
    /// Handed down by the page. Watching for it here, a piece now and then missed the news
    let up: Bool

    func body(content: Content) -> some View {
        content
            .modifier(Climb(time: up ? 1 : 0, step: Double(step)))
            .animation(up ? .linear(duration: 0.75) : nil, value: up)
    }

    /// Each piece works out its own place from the one clock they share. With a delayed animation each, the system now and then left one where it started
    private struct Climb: ViewModifier, Animatable {
        var time: Double
        let step: Double
        var animatableData: Double {
            get { time }
            set { time = newValue }
        }
        func body(content: Content) -> some View {
            let t = min(1, max(0, (time - step * 0.09) / 0.7))
            // Eases out with a small overshoot
            let c = 1.4, u = t - 1
            let at = time >= 1 ? 1 : 1 + (c + 1) * u * u * u + c * u * u
            content
                .scaleEffect(0.94 + 0.06 * at)
                .offset(y: (1 - at) * (60 + step * 24))
        }
    }
}

extension View {
    func cardBox(tall: Bool = false) -> some View { modifier(CardBox(tall: tall)) }
    func rise(_ step: Int, _ up: Bool) -> some View { modifier(Rise(step: step, up: up)) }
}

/// Gives a little under the finger and springs back
struct PressButton: ButtonStyle {
    var by: CGFloat = 0.95
    func makeBody(configuration: Configuration) -> some View { Pressed(by: by, down: configuration.isPressed) { configuration.label } }
}

struct Pressed<C: View>: View {
    var by: CGFloat = 0.96
    let down: Bool
    @ViewBuilder let content: () -> C
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        content()
            .scaleEffect(down && !calm ? by : 1)
            .opacity(down && calm ? 0.7 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: down)
    }
}

struct Pill: View {
    let text: String
    var fg: Color = Theme.sub
    var bg: Color = Theme.accentSoft
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .foregroundStyle(fg)
            .background(bg, in: Capsule())
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Pressed(down: configuration.isPressed) {
            configuration.label
                .font(.system(size: 17, weight: .bold))
                .tracking(1)
                .padding(.vertical, 18)
                .padding(.horizontal, 16)
                .foregroundStyle(Theme.onPrimary)
                .background(Theme.primary, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

/// Already done today, or not urgent: outline only, same size as PrimaryButton
struct QuietButton: ButtonStyle {
    var wide = false        // as wide as the space it is given
    func makeBody(configuration: Configuration) -> some View {
        Pressed(down: configuration.isPressed) {
            configuration.label
                .font(.system(size: 17, weight: .semibold))
                .frame(maxWidth: wide ? .infinity : nil)
                .padding(.vertical, 18)
                .padding(.horizontal, 12)
                .foregroundStyle(Theme.sub)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
    }
}

/// The buttons on the big card: gold, or see-through
struct NightButton: ButtonStyle {
    var gold = true
    func makeBody(configuration: Configuration) -> some View {
        Pressed(down: configuration.isPressed) {
            configuration.label
                .font(.system(size: 17, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .padding(.horizontal, 8)
                .foregroundStyle(gold ? Theme.onShine : .white)
                .background(gold ? Theme.shine : Color.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
    }
}

struct SegBar: View {
    let parts: [(Int, Color)]
    let total: Int
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, p in
                    Rectangle()
                        .fill(p.1)
                        .frame(width: total > 0 ? geo.size.width * CGFloat(p.0) / CGFloat(total) : 0)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: height)
        .background(Theme.accentSoft)
        .clipShape(Capsule())
    }
}

extension GroupStats {
    var parts: [(Int, Color)] {
        [(known, Theme.known), (master, Theme.primary), (learn, Theme.gold), (neu, Theme.newC), (un, Theme.line)]
    }
}

struct LevelDots: View {
    let lv: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<MAX_LV, id: \.self) { i in
                Circle().fill(i < lv ? Theme.hl : Theme.line).frame(width: 7, height: 7)
            }
        }
    }
}

struct OrderPicker: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    var body: some View {
        FlatSeg(pick: Binding(get: { store.data.settings.order }, set: { store.setOrder($0) }), items: [(T("正序版", "In order"), "list"), (T("乱序版", "Shuffled"), "shuffle")])
        .accessibilityLabel(T("版本", "Version"))
    }
}

/// Highlights the word in the example, upright and bold
func highlight(_ s: String, _ w: String, size: CGFloat = 20) -> AttributedString {
    var a = AttributedString(s)
    if let r = formRange(w, in: s), let ar = Range(r, in: a) {
        a[ar].foregroundColor = Theme.hl
        a[ar].font = Theme.word(size)
        return a
    }
    let base = w.trimmingCharacters(in: .whitespaces)
    var tries = [base]
    if base.count > 4 && !base.contains(" ") {
        tries.append(String(base.dropLast()))
        tries.append(String(base.dropLast(2)))
    }
    let full = NSRange(location: 0, length: (s as NSString).length)
    for t in tries {
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: t) + "[a-z]*"
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let m = re.firstMatch(in: s, range: full),
              let r = Range(m.range, in: s),
              let ar = Range(r, in: a) else { continue }
        a[ar].foregroundColor = Theme.hl
        a[ar].font = Theme.word(size)
        return a
    }
    return a
}
