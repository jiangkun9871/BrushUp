import SwiftUI
import UIKit

// Spelling: once enough words have passed today, spell them together from the Chinese meaning and the audio.
// Each mode (new words, reviews, focus practice) has its own switch. Spelling is recorded apart from recognition and never lowers the memory level,
// but a misspelled word is tested again at the end of the group and on a later day; spelled right first time on two different days, it is no longer tested.

/// Compares the spelling. Spaces and hyphens are filled in automatically; case and accents are ignored
struct SpellTarget {
    let chars: [Character]
    let slots: [Int]          // positions of the letters that have to be typed

    init(_ w: String) {
        let cs = Array(w)
        chars = cs
        slots = cs.indices.filter { cs[$0].isLetter || cs[$0].isNumber }
    }

    /// Just the letters to type, in plain lower case
    var letters: String { slots.map { SpellTarget.plain(chars[$0]) }.joined().lowercased() }

    /// Whether the i-th letter to type is right
    func ok(_ i: Int, _ c: Character) -> Bool {
        guard i < slots.count else { return false }
        return SpellTarget.plain(chars[slots[i]]) == SpellTarget.plain(c)
    }

    /// Typed letters follow the word's own capitalisation (proper nouns get their capital)
    func shown(_ i: Int, _ c: Character) -> String {
        i < slots.count && chars[slots[i]].isUppercase ? c.uppercased() : c.lowercased()
    }

    static func plain(_ c: Character) -> String {
        String(c).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US"))
    }
}

/// Spelled right first time on this many different days, a word is no longer tested
let SPELL_PASS = 2

/// A spelling group: passed words are spelled only once enough have collected. Spelling right after seeing a word is just copying; a few words later it takes real recall
struct SpellRun {
    private(set) var queue: [String]
    let total: Int
    private(set) var step = 0               // index of the spelling card (the same word coming back counts as a new card)
    private(set) var done = 0
    private(set) var right = 0              // spelled right first time
    private(set) var missed: [String] = []
    private var judged = Set<String>()
    private var again = Set<String>()
    private var shows: [String: Int] = [:]

    init(_ list: [String]) {
        queue = list
        total = list.count
    }

    var cur: String? { queue.first }
    var tried: Int { judged.count }

    /// Result of this card. Returns true if this is the word's first attempt in the group, which should be recorded
    mutating func judge(_ ok: Bool) -> Bool {
        guard let w = cur else { return false }
        if !ok { again.insert(w) }
        guard judged.insert(w).inserted else { return false }
        if ok { right += 1 } else { missed.append(w) }
        return true
    }

    /// Next one. A misspelled word (even if corrected with the answer showing) goes to the end of the group for another try, three appearances at most; skipped words don't come back
    mutating func move(skip: Bool) {
        guard !queue.isEmpty else { return }
        let w = queue.removeFirst()
        shows[w, default: 0] += 1
        let redo = again.remove(w) != nil
        if redo && !skip && shows[w]! < 3 { queue.append(w) } else { done += 1 }
        step += 1
    }

    /// Compares what was typed with the correct spelling: extra or wrong positions in typed, missing or wrong positions in the answer (aligned by longest common subsequence, so one missing letter doesn't turn everything after it red)
    static func compare(_ typed: [Character], _ t: SpellTarget) -> (bad: Set<Int>, lost: Set<Int>) {
        let a = typed.map(SpellTarget.plain), b = t.slots.map { SpellTarget.plain(t.chars[$0]) }
        var f = Array(repeating: Array(repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                f[i][j] = a[i] == b[j] ? f[i + 1][j + 1] + 1 : max(f[i + 1][j], f[i][j + 1])
            }
        }
        var bad = Set<Int>(), lost = Set<Int>()
        var i = 0, j = 0
        while i < a.count || j < b.count {
            if i < a.count, j < b.count, a[i] == b[j], f[i][j] == f[i + 1][j + 1] + 1 {
                i += 1
                j += 1
            } else if j < b.count, i == a.count || f[i][j + 1] >= f[i + 1][j] {
                lost.insert(j)
                j += 1
            } else {
                bad.insert(i)
                i += 1
            }
        }
        return (bad, lost)
    }
}

/// How far the current word has been typed
final class Speller: ObservableObject {
    enum State { case typing, wrong, other, peek, right }
    enum Result { case none, wrong, other, right }

    @Published private(set) var typed: [Character] = []
    @Published private(set) var state: State = .typing
    /// Goes up by one per mistake, to trigger the shake
    @Published private(set) var misses = 0
    /// The answer has been shown on this card
    private(set) var peeked = false
    /// Right first time: no mistakes and no peeking
    var clean: Bool { misses == 0 && !peeked }
    private(set) var key = ""
    private var target = SpellTarget("")
    /// Other words that fit the meaning just as well: typing one is not a mistake (see Similar.twins)
    private var twins = Set<String>()
    /// After typing one of them: how the word asked for begins, up to the first letter that differs
    private(set) var hint = ""
    /// When a finger was last on the keypad: a slight slip while typing mustn't count as a swipe
    var padAt = Date.distantPast
    var onPad: Bool { Date().timeIntervalSince(padAt) < 0.25 }

    func start(_ k: String, _ w: String, twins t: Set<String> = []) {
        guard key != k || state == .right else { return }
        key = k
        target = SpellTarget(w)
        twins = t
        hint = ""
        typed = []
        state = .typing
        misses = 0
        peeked = false
    }

    /// Leaving the page: the same word starts from scratch next time
    func reset() {
        key = ""
        typed = []
        state = .typing
        misses = 0
        peeked = false
    }

    func put(_ c: Character) -> Result {
        guard state != .right, !target.slots.isEmpty else { return .none }
        if state != .typing {           // the answer has been shown: typing hides it and starts over
            typed = []
            state = .typing
        }
        guard typed.count < target.slots.count else { return .none }
        typed.append(c)
        guard typed.count == target.slots.count else { return .none }
        if typed.indices.allSatisfy({ target.ok($0, typed[$0]) }) {
            state = .right
            return .right
        }
        if twins.contains(typed.map(SpellTarget.plain).joined().lowercased()) {
            let same = typed.indices.prefix { target.ok($0, typed[$0]) }.count
            hint = String(target.slots.prefix(same + 1).map { target.chars[$0] })
            state = .other
            return .other
        }
        state = .wrong
        misses += 1
        return .wrong
    }

    func delete() {
        guard state != .right else { return }
        if state != .typing {
            typed = []
            state = .typing
        } else if !typed.isEmpty {
            typed.removeLast()
        }
    }

    /// Show the answer: it disappears when the first letter is typed
    func peek() {
        guard state != .right else { return }
        if state == .typing || state == .other { typed = [] }
        state = state == .peek ? .typing : .peek
        peeked = true
    }
}

/// Spelling page: Chinese meaning and audio, with the word being spelled below
struct SpellCard: View {
    @EnvironmentObject var store: Store
    @ObservedObject var sp: Speller
    let k: String
    let step: Int
    @State private var brush: CGFloat = 0
    /// By the time this card slides away the keypad is already on the next word, so keep its final look for the animation
    @State private var kept: (typed: [Character], state: Speller.State) = ([], .typing)

    static func id(_ k: String, _ step: Int) -> String { "\(k)#\(step)" }

    var body: some View {
        if let it = store.byKey[k] { page(it) }
    }

    private func page(_ it: WordItem) -> some View {
        let t = SpellTarget(it.w)
        let mine = sp.key == SpellCard.id(k, step)
        let typed = mine ? sp.typed : kept.typed
        let state = mine ? sp.state : kept.state
        return VStack(spacing: 0) {
            SealTag(text: T("拼写", "Spelling"), color: Theme.hl)
            VStack(spacing: 6) {
                let ls = meaning(it)
                ForEach(Array(ls.enumerated()), id: \.offset) { _, l in
                    (Text(l.pos.isEmpty ? "" : l.pos + "  ").font(Theme.ex(18).italic()).foregroundColor(Theme.sub)
                     + Text(l.text).font(Theme.zh(ls.count > 2 ? 18 : 21, bold: true)).foregroundColor(Theme.ink))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 18)
            Button {
                Speaker.shared.speak(it.w, accent: store.data.settings.accent)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 16 * ZOOM))
                    .foregroundStyle(Theme.hl)
                    .frame(width: 42, height: 42)
                    .overlay(Circle().stroke(Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(T("播放发音", "Play pronunciation"))
            .padding(.top, 14)
            SpellLine(t: t, typed: typed, state: state, hint: mine ? sp.hint : "", brush: brush)
                .modifier(Shake(n: CGFloat(mine ? sp.misses : 0)))
                .animation(.linear(duration: 0.36), value: sp.misses)
                .padding(.top, 22)
        }
        .padding(.top, 36)
        .frame(maxWidth: .infinity)
        .onAppear { sp.start(SpellCard.id(k, step), it.w, twins: Similar.twins(k, store: store)) }
        .onChange(of: sp.typed) { _, v in if sp.key == SpellCard.id(k, step) { kept.typed = v } }
        .onChange(of: sp.state) { _, v in
            guard sp.key == SpellCard.id(k, step) else { return }
            kept.state = v
            if v == .right { withAnimation(.easeInOut(duration: 0.32)) { brush = 1 } }
        }
    }

    /// One line per part of speech, three at most; other spellings inside the meaning (=fertilize) are removed so they don't give the answer away
    private func meaning(_ it: WordItem) -> [(pos: String, text: String)] {
        let ls = store.meaningLines(it).prefix(3).map { l in
            (pos: l.pos, text: l.text.replacingOccurrences(of: "[(（]\\s*=[^)）]*[)）]", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces))
        }.filter { !$0.text.isEmpty }
        return ls.isEmpty ? [(pos: "", text: T("听发音，把它拼出来", "Listen and spell it"))] : ls
    }
}

/// The word being spelled: the same serif face as the study page, letters set close together as if really writing it.
/// The line below grows with each letter; when it is full, the word is complete
private struct SpellLine: View {
    let t: SpellTarget
    let typed: [Character]
    let state: Speller.State
    let hint: String
    let brush: CGFloat

    var body: some View {
        let n = CGFloat(max(1, t.chars.count))
        let size = min(MAC ? 58 : 50, (MAC ? 620 : 322) / (n * 0.56))
        let w = max(120, n * 0.56 * size)
        let judged = state == .wrong || state == .other || state == .right
        let diff = state == .wrong ? SpellRun.compare(typed, t) : (bad: [], lost: [])
        VStack(spacing: 0) {
            HStack(spacing: 1) {
                Text(word(diff.bad)).font(face(size)).fixedSize()
                if state == .typing || state == .peek { Caret(h: size * 0.86) }
            }
            .frame(width: w, height: size * 1.3, alignment: judged ? .center : .leading)
            .animation(.easeOut(duration: 0.18), value: judged)
            ZStack(alignment: .leading) {
                Capsule().fill(state == .wrong ? Theme.red : (state == .other ? Theme.gold : Theme.line)).frame(width: w, height: 3)
                if state == .typing {
                    Capsule().fill(Theme.hl)
                        .frame(width: w * CGFloat(typed.count) / CGFloat(max(1, t.slots.count)), height: 3)
                        .animation(.easeOut(duration: 0.12), value: typed.count)
                }
            }
            .opacity(state == .right ? 0 : 1)
            .overlay {
                if state == .right {
                    BrushStroke().fill(Theme.brush).frame(width: w, height: 14).modifier(Wipe(p: brush, w: w))
                }
            }
            .padding(.top, 2)
            // Normally says how many letters are left; after another word with the same meaning, how this one begins;
            // after a mistake or when showing the answer, shows the correct spelling with missed and wrong letters in gold
            ZStack(alignment: .top) {
                Text(T("还差 \(t.slots.count - typed.count) 个字母", "\(t.slots.count - typed.count) letters to go"))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .padding(.top, 12)
                    .opacity(state == .typing && typed.count < t.slots.count ? 1 : 0)
                Text(T("意思也对，这里要拼的词以 \(hint) 开头", "Same meaning, but this word starts with \(hint)"))
                    .font(.subheadline)
                    .foregroundStyle(Theme.ink)
                    .padding(.top, 12)
                    .opacity(state == .other ? 1 : 0)
                    .accessibilityHidden(state != .other)
                VStack(spacing: 4) {
                    Text(answer(diff.lost)).font(face(size)).fixedSize()
                    Text(T("看一眼，再拼一次", "Take a look, then try again")).font(.footnote).foregroundStyle(Theme.sub)
                }
                .padding(.top, 10)
                .opacity(state == .wrong || state == .peek ? 1 : 0)
                .accessibilityHidden(!(state == .wrong || state == .peek))
            }
        }
    }

    private func face(_ size: CGFloat) -> Font { Theme.word(size / ZOOM) }

    /// The part typed so far; spaces and hyphens are filled in along the way
    private func word(_ bad: Set<Int>) -> AttributedString {
        var out = AttributedString()
        var n = 0
        for (i, c) in t.chars.enumerated() {
            let slot = n < t.slots.count && t.slots[n] == i
            if slot && n >= typed.count || !slot && n > typed.count || !slot && typed.isEmpty { break }
            var a = AttributedString(slot ? t.shown(n, typed[n]) : String(c))
            a.foregroundColor = slot && bad.contains(n) ? Theme.red : (state == .right ? Theme.hl : Theme.ink)
            out += a
            if slot { n += 1 }
        }
        return out.characters.isEmpty ? AttributedString("\u{200B}") : out
    }

    private func answer(_ lost: Set<Int>) -> AttributedString {
        var out = AttributedString()
        var n = 0
        for (i, c) in t.chars.enumerated() {
            let slot = n < t.slots.count && t.slots[n] == i
            var a = AttributedString(String(c))
            a.foregroundColor = Theme.ink
            if slot && lost.contains(n) {
                a.foregroundColor = Theme.onGold
                a.backgroundColor = Theme.gold
            }
            out += a
            if slot { n += 1 }
        }
        return out
    }
}

/// Blinking cursor
private struct Caret: View {
    let h: CGFloat
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.55)) { tl in
            Capsule()
                .fill(Theme.gold)
                .frame(width: 3, height: h)
                .opacity(Int(tl.date.timeIntervalSinceReferenceDate / 0.55) % 2 == 0 ? 1 : 0.15)
        }
        .accessibilityHidden(true)
    }
}

private struct Shake: GeometryEffect {
    var n: CGFloat
    var animatableData: CGFloat {
        get { n }
        set { n = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(n * .pi * 6), y: 0))
    }
}

/// Letter keypad for the phone: custom-drawn, so the system keyboard doesn't pop up, the page doesn't jump, and no suggestions give the answer away
struct KeyPad: UIViewRepresentable {
    enum Key: Equatable { case char(Character), delete, say }
    let sp: Speller
    let hit: (Key) -> Void

    func makeUIView(context: Context) -> Pad {
        let v = Pad()
        v.sp = sp
        v.hit = hit
        return v
    }
    func updateUIView(_ v: Pad, context: Context) {
        v.sp = sp
        v.hit = hit
    }

    final class Cap: UIView {
        let key: Key
        private let label = UILabel()
        private let icon = UIImageView()
        var act: () -> Void = {}

        init(_ key: Key) {
            self.key = key
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            layer.cornerRadius = 10
            layer.cornerCurve = .continuous
            isAccessibilityElement = true
            accessibilityTraits = .keyboardKey
            switch key {
            case .char(let c):
                label.text = String(c)
                let d = UIFont.systemFont(ofSize: 28, weight: .medium).fontDescriptor
                label.font = UIFont(descriptor: d.withDesign(.serif) ?? d, size: 28)
                label.textAlignment = .center
                addSubview(label)
                accessibilityLabel = String(c)
            case .delete, .say:
                icon.image = UIImage(systemName: key == .delete ? "delete.left" : "speaker.wave.2.fill",
                                     withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .medium))
                icon.contentMode = .center
                addSubview(icon)
                accessibilityLabel = key == .delete ? T("删除", "Delete") : T("播放发音", "Play pronunciation")
            }
            paint(false)
        }
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            label.frame = bounds
            icon.frame = bounds
        }
        override func accessibilityActivate() -> Bool { act(); return true }

        func paint(_ down: Bool) {
            let side: Bool
            if case .char = key { side = false } else { side = true }
            backgroundColor = down ? UIColor(Theme.primary) : UIColor(side ? Theme.accentSoft : Theme.card)
            let ink = down ? UIColor(Theme.onPrimary) : UIColor(Theme.ink)
            label.textColor = ink
            icon.tintColor = ink
            bubble(down)
        }

        /// The letter pops up above the finger when pressed, so you can see which key it is even with a finger over it
        private var pop: UILabel?
        private func bubble(_ down: Bool) {
            guard case .char(let c) = key, let pad = superview else { return }
            guard down else {
                let p = pop
                pop = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) { p?.removeFromSuperview() }
                return
            }
            let w = max(56, bounds.width * 1.6), h: CGFloat = 64
            let l = UILabel(frame: CGRect(x: min(max(0, frame.midX - w / 2), pad.bounds.width - w), y: frame.minY - h - 4, width: w, height: h))
            l.text = String(c)
            l.textAlignment = .center
            l.font = label.font.withSize(42)
            l.textColor = UIColor(Theme.onPrimary)
            l.backgroundColor = UIColor(Theme.primary)
            l.layer.cornerRadius = 14
            l.layer.cornerCurve = .continuous
            l.clipsToBounds = true
            pad.addSubview(l)
            pop = l
        }
    }

    /// Counts on touch down (not on release), so fast alternating thumbs lose nothing; a tap between two keys goes to the nearer one
    final class Pad: UIView {
        weak var sp: Speller?
        var hit: (Key) -> Void = { _ in }
        private let rows: [[Cap]]
        private var down: [UITouch: Cap] = [:]
        private var again: Timer?

        init() {
            func caps(_ s: String) -> [Cap] { s.map { Cap(.char($0)) } }
            rows = [caps("qwertyuiop"), caps("asdfghjkl"), [Cap(.say)] + caps("zxcvbnm") + [Cap(.delete)]]
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            for c in rows.joined() {
                addSubview(c)
                c.act = { [weak self, weak c] in if let c = c { self?.hit(c.key) } }
            }
        }
        required init?(coder: NSCoder) { nil }
        deinit { again?.invalidate() }

        override func layoutSubviews() {
            super.layoutSubviews()
            let gx: CGFloat = 5, gy: CGFloat = 9
            let w = (bounds.width - gx * 9) / 10, h = (bounds.height - gy * 2) / 3
            for (r, row) in rows.enumerated() {
                let y = CGFloat(r) * (h + gy)
                if r < 2 {
                    let left = (bounds.width - CGFloat(row.count) * w - CGFloat(row.count - 1) * gx) / 2
                    for (i, c) in row.enumerated() { c.frame = CGRect(x: left + CGFloat(i) * (w + gx), y: y, width: w, height: h) }
                } else {
                    let side = (bounds.width - 7 * w - 8 * gx) / 2
                    var x: CGFloat = 0
                    for (i, c) in row.enumerated() {
                        let cw = i == 0 || i == row.count - 1 ? side : w
                        c.frame = CGRect(x: x, y: y, width: cw, height: h)
                        x += cw + gx
                    }
                }
            }
        }

        private func cap(_ p: CGPoint) -> Cap? {
            rows.joined().min { far($0.frame, p) < far($1.frame, p) }
        }
        private func far(_ r: CGRect, _ p: CGPoint) -> CGFloat {
            let dx = max(r.minX - p.x, 0, p.x - r.maxX), dy = max(r.minY - p.y, 0, p.y - r.maxY)
            return dx * dx + dy * dy
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            sp?.padAt = Date()
            for t in touches {
                guard let c = cap(t.location(in: self)) else { continue }
                down[t] = c
                c.paint(true)
                hit(c.key)
                if c.key == .delete { hold() }
            }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { sp?.padAt = Date() }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { up(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { up(touches) }

        private func up(_ touches: Set<UITouch>) {
            sp?.padAt = Date()
            for t in touches {
                guard let c = down.removeValue(forKey: t) else { continue }
                c.paint(false)
                if c.key == .delete {
                    again?.invalidate()
                    again = nil
                }
            }
        }

        /// Holding the delete key: starts repeating after half a second
        private func hold() {
            again?.invalidate()
            again = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
                self?.again = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in self?.hit(.delete) }
            }
        }
    }
}
