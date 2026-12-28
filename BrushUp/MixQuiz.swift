import SwiftUI

/// One round of comparing: given a meaning (or a usage note), pick the right word out of a confusable group
struct MixQuiz: Identifiable {
    struct Q: Identifiable {
        let id: Int
        let target: String
        let options: [String]
        let lines: [(pos: String, text: String)]
        let near: Bool          // near-synonyms: the question is a usage note
        let shared: String      // near-synonyms: the meaning they share
        let notes: [String: String]     // near-synonyms: usage of each word, shown for comparison after answering
    }
    let id = UUID()
    let qs: [Q]

    static let size = 10

    /// Makes questions from the given groups, earlier ones first. One per group: the most confusable word not practised today. Four options at most
    static func make(_ groups: [Similar.Group], store: Store) -> MixQuiz? {
        let t = Day.today
        var out: [Q] = []
        var later: [Q] = []
        for g in groups {
            guard out.count < size else { break }
            var uses: [String: String] = [:]
            if let from = g.discFrom {
                for d in Similar.discrimination(from, store: store) where Set(d.usages.map(\.item.k)) == Set(g.keys) {
                    for u in d.usages where !u.usage.isEmpty { uses[u.item.k] = u.usage }
                }
            }
            if !g.isLook && uses.count < 2 { continue }
            let can = g.keys.filter { k in
                guard let it = store.byKey[k] else { return false }
                return g.isLook ? !store.shownMeaning(it).isEmpty : uses[k] != nil
            }
            guard g.keys.count >= 2, let k = can.shuffled().max(by: { rank($0, t, store) < rank($1, t, store) }), let it = store.byKey[k] else { continue }
            let q = Q(id: out.count + later.count, target: k, options: ([k] + g.keys.filter { $0 != k }.shuffled().sorted { rank($0, t, store) > rank($1, t, store) }.prefix(3)).shuffled(),
                      lines: g.isLook ? Array(store.meaningLines(it).prefix(3)) : [(pos: "", text: hide(g.keys, uses[k] ?? "", store))],
                      near: !g.isLook, shared: g.title, notes: uses)
            if store.skill(k)[4] == t { later.append(q) } else { out.append(q) }
        }
        let all = Array((out + later).prefix(size)).shuffled()
        return all.isEmpty ? nil : MixQuiz(qs: all)
    }

    private static func rank(_ k: String, _ t: Int, _ store: Store) -> Int {
        store.trouble(k) + (store.skill(k)[4] == t ? -100 : 0) + (store.needsCompare(k) ? 0 : -50)
    }

    /// If a usage note mentions one of the options, blank it out
    private static func hide(_ keys: [String], _ s: String, _ store: Store) -> String {
        var s = s
        for w in keys.compactMap({ store.byKey[$0]?.w }).sorted(by: { $0.count > $1.count }) {
            s = s.replacingOccurrences(of: "\\b\(NSRegularExpression.escapedPattern(for: w))\\w{0,3}\\b", with: "＿＿", options: [.regularExpression, .caseInsensitive])
        }
        return s
    }
}

struct MixQuizView: View {
    @State private var quiz: MixQuiz
    /// The next round, made from what is most confusing by then
    let more: () -> MixQuiz?
    let close: () -> Void
    @EnvironmentObject var store: Store
    @State private var at = 0
    @State private var pick: String? = nil
    @State private var right = 0
    @State private var wrong: [MixQuiz.Q] = []

    init(quiz: MixQuiz, more: @escaping () -> MixQuiz?, close: @escaping () -> Void) {
        _quiz = State(initialValue: quiz)
        self.more = more
        self.close = close
    }

    private var q: MixQuiz.Q? { at < quiz.qs.count ? quiz.qs[at] : nil }
    @Environment(\.accessibilityReduceMotion) private var calm
    private var slide: Animation { calm ? .easeOut(duration: 0.2) : .timingCurve(0.25, 0.45, 0.3, 1, duration: 0.4) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15 * ZOOM, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 40, height: 40)
                        .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T("关闭", "Close"))
                InkProgress(value: Double(at), total: Double(max(1, quiz.qs.count)))
                Text(q == nil ? T("完成", "Done") : "\(at + 1)/\(quiz.qs.count)")
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .fixedSize()
            }
            .padding(.top, MAC ? 18 : 8)
            .padding(.horizontal, MAC ? 36 : 16)
            // One on top of the other: directly in the vertical stack, the old and the new question would share the height while they change places.
            // Each is as wide as the window, so it slides all the way out instead of vanishing in the margin
            ZStack {
                if let q = q {
                    page(ask(q)).id("\(quiz.id) \(q.id)").transition(turn)
                } else {
                    page(result).id("\(quiz.id) result").transition(turn)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper.ignoresSafeArea())
        .background { if MAC { KeyCatcher(typing: true) { key($0) } } }
        .onAppear { Feedback.prepare() }
    }

    private var turn: AnyTransition { calm ? .opacity : .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading)) }

    private func page<V: View>(_ v: V) -> some View {
        v.frame(maxWidth: MAC ? 620 : .infinity, maxHeight: .infinity)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func ask(_ q: MixQuiz.Q) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            VStack(spacing: 12) {
                SealTag(text: q.near ? T("意近", "Meaning") : T("易混", "Alike"), color: Theme.hl)
                if !q.shared.isEmpty {
                    Text(T("都有「\(q.shared)」的意思，哪个是：", "All mean “\(q.shared)”. Which one:"))
                        .font(Theme.zh(15)).foregroundStyle(Theme.sub).multilineTextAlignment(.center)
                }
                ForEach(Array(q.lines.enumerated()), id: \.offset) { _, l in
                    (Text(l.pos.isEmpty ? "" : l.pos + "  ").font(Theme.ex(18).italic()).foregroundColor(Theme.sub)
                     + Text(l.text).font(Theme.zh(q.near ? 19 : 24, bold: true)).foregroundColor(Theme.ink))
                        .multilineTextAlignment(.center)
                        .lineSpacing(6)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 8)
            Spacer(minLength: 24)
            VStack(spacing: 10) {
                ForEach(Array(q.options.enumerated()), id: \.element) { i, k in option(q, i, k) }
            }
            // After a wrong answer, move on by hand so there is time to read; the space is always reserved so nothing jumps
            Button { next() } label: {
                HStack(spacing: 10) {
                    Text(T("下一题", "Next"))
                    if MAC { KeyCap(text: "↩", on: Theme.onPrimary) }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButton())
            .opacity(pick != nil && pick != q.target ? 1 : 0)
            .disabled(pick == nil || pick == q.target)
            .padding(.top, 18)
            .padding(.bottom, MAC ? 34 : 14)
        }
    }

    private func option(_ q: MixQuiz.Q, _ i: Int, _ k: String) -> some View {
        let done = pick != nil, good = k == q.target, mine = k == pick
        let fill = done && good
        return Button { choose(k) } label: {
            HStack(spacing: 12) {
                if MAC { KeyCap(text: "\(i + 1)", on: fill ? Theme.onPrimary : Theme.sub) }
                ZStack(alignment: .leading) {
                    // Room for the longest meaning from the start: the boxes are all the same height and stay that way once the meanings appear
                    ForEach(q.options, id: \.self) { o in face(q, o, open: true, word: Theme.ink, note: Theme.sub) }.hidden()
                    face(q, k, open: done, word: fill ? Theme.onPrimary : (done && mine ? Theme.red : Theme.ink), note: fill ? Theme.onPrimary.opacity(0.85) : Theme.sub)
                }
                Spacer(minLength: 8)
                Image(systemName: good ? "checkmark" : "xmark")
                    .font(.system(size: 17 * ZOOM, weight: .bold))
                    .foregroundStyle(good ? Theme.gold : Theme.red)
                    .opacity(done && (good || mine) ? 1 : 0)
                    .accessibilityHidden(!done)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
            .background(fill ? Theme.primary : Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.red, lineWidth: 1.5)
                    .opacity(done && mine && !good ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(BareButton())
        .disabled(done)
    }

    /// The word, and once answered every word's meaning for comparison: the word moves up a little to make room
    private func face(_ q: MixQuiz.Q, _ k: String, open: Bool, word: Color, note: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(store.byKey[k]?.w ?? k)
                .font(Theme.word(25))
                .foregroundStyle(word)
            if open, let it = store.byKey[k] {
                Text(q.notes[k] ?? store.shownMeaning(it))
                    .font(Theme.zh(14))
                    .foregroundStyle(note)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .transition(.opacity)
            }
        }
    }

    /// No effect of its own when pressed, so that everything inside moves with the answer
    private struct BareButton: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View { configuration.label }
    }

    private var result: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)
            Text("\(right)/\(quiz.qs.count)").font(Theme.num(76)).monospacedDigit().foregroundStyle(Theme.brandInk)
            Text(wrong.isEmpty ? T("全对，都分清了", "All right. You can tell them apart")
                               : T("选错的过几天会排到最前面", "The ones you missed will come up first next time"))
                .font(.subheadline)
                .foregroundStyle(Theme.sub)
                .padding(.top, 4)
            if !wrong.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(wrong) { w in
                            if let it = store.byKey[w.target] {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(it.w).font(Theme.word(20)).foregroundStyle(Theme.ink)
                                    Text(store.shownMeaning(it)).font(Theme.zh(15)).foregroundStyle(Theme.sub)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
                .scrollBounceBehavior(.basedOnSize)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .fixedSize(horizontal: false, vertical: wrong.count <= 4)
                .padding(.top, 26)
            }
            Spacer(minLength: 20)
            VStack(spacing: 10) {
                Button { again() } label: { Text(T("再来一组", "Another round")).frame(maxWidth: .infinity) }
                    .buttonStyle(PrimaryButton())
                Button { close() } label: { Text(T("回辨析本", "Back")).frame(maxWidth: .infinity) }
                    .buttonStyle(QuietButton())
            }
            .padding(.bottom, MAC ? 34 : 14)
        }
    }

    private func choose(_ k: String) {
        guard pick == nil, let q = q, q.options.contains(k) else { return }
        withAnimation(.easeOut(duration: 0.25)) { pick = k }
        let ok = k == q.target
        store.recordMix(q.target, ok)
        if ok {
            right += 1
        } else {
            wrong.append(q)
            store.recordMix(k, false)
        }
        Feedback.answer(ok ? .yes : .no, store.data.settings)
        if store.data.settings.auto, let w = store.byKey[q.target]?.w {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { Speaker.shared.speak(w, accent: store.data.settings.accent) }
        }
        if ok {
            let now = at, round = quiz.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { if at == now && quiz.id == round { next() } }
        }
    }

    private func next() {
        guard pick != nil else { return }
        withAnimation(slide) {
            at += 1
            pick = nil
        }
        if at >= quiz.qs.count { Feedback.done(store.data.settings) }
    }

    /// Another round slides in like the next question; the page stays open
    private func again() {
        guard q == nil, let m = more() else { return close() }
        withAnimation(slide) {
            quiz = m
            at = 0
            pick = nil
            right = 0
            wrong = []
        }
    }

    /// Mac: number keys to answer, Return for the next question, Esc to close
    private func key(_ k: KeyCatcher.Key) {
        switch k {
        case .char(let c):
            if let n = c.wholeNumberValue, let q = q, (1...q.options.count).contains(n) { choose(q.options[n - 1]) }
        case .enter, .right, .space:
            if q == nil { if k == .enter { again() } } else { next() }
        case .esc: close()
        default: break
        }
    }
}
