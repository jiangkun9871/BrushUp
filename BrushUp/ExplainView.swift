import SwiftUI
import AppIntents

// The two steps the shortcut uses. They work in the background, so it can run by itself when the app is closed

struct WordsToExplain: AppIntent {
    static let title: LocalizedStringResource = "Get words to explain"
    static let description = IntentDescription("The words marked with the book, each with its meaning. Nothing when there are none.")
    static let openAppWhenRun = false

    @MainActor func perform() async throws -> some IntentResult & ReturnsValue<String?> {
        .result(value: Explainer.shared.handOut())
    }
}

struct KeepExplanations: AppIntent {
    static let title: LocalizedStringResource = "Keep the explanations"
    static let description = IntentDescription("Stores the text with the words. Each part starts with the word in 【】, just as the words were given.")
    static let openAppWhenRun = false

    @Parameter(title: "Text") var text: String
    static var parameterSummary: some ParameterSummary { Summary("Keep the explanations in \(\.$text)") }

    @MainActor func perform() async throws -> some IntentResult {
        Explainer.shared.take(text)
        return .result()
    }
}

/// Gives marked words to the shortcut and keeps what comes back
@MainActor final class Explainer: ObservableObject {
    static let shared = Explainer()
    struct Page: Identifiable {
        let k: String
        var id: String { k }
    }
    /// The word whose explanation has just arrived, while the app is open
    @Published var page: Page? = nil
    @Published var trouble: String? = nil
    private var store: Store? = nil
    private var session: SessionModel? = nil

    func attach(_ s: Store, _ ses: SessionModel) {
        store = s
        session = ses
    }

    /// Only the phone has words explained; the Mac gets the texts by sync
    nonisolated static var here: Bool { !MAC }

    private let ud = UserDefaults.standard
    /// Words asked for by hand go first; both lists survive the app being closed in between
    private var asked: [String] {
        get { ud.stringArray(forKey: "explainAsked") ?? [] }
        set { ud.set(newValue, forKey: "explainAsked") }
    }
    private var out: [String] {
        get { ud.stringArray(forKey: "explainOut") ?? [] }
        set { ud.set(newValue, forKey: "explainOut") }
    }

    /// The next few words as text, nil when there is nothing to do.
    /// With a card open in front (the shortcut on the Action button, say) it is the word on that card
    func handOut() -> String? {
        guard let store = store else { return nil }
        var ks = asked.filter { store.byKey[$0] != nil }
        if ks.isEmpty, UIApplication.shared.applicationState != .background, let s = session, s.presented, !s.finished, !s.spelling, let k = s.cur { ks = [k] }
        if ks.isEmpty && store.data.settings.explain { ks = store.unexplained() }
        ks = Array(ks.prefix(Explain.size))
        out = ks
        guard !ks.isEmpty else { return nil }
        return Explain.text(ks.compactMap { store.byKey[$0] }.map { (w: $0.w, m: store.shownMeaning($0)) })
    }

    func take(_ text: String) {
        guard let store = store else { return }
        let ks = out
        var got: [String] = []
        for p in Explain.split(text, ks.map { store.byKey[$0]?.w ?? $0 }) {
            guard let k = ks.first(where: { (store.byKey[$0]?.w ?? $0) == p.word }) else { continue }
            store.setExplained(k, p.text)
            got.append(k)
        }
        asked = asked.filter { !got.contains($0) }
        store.saveNow(wait: true)
        BackupCenter.shared.run(store)
        if got.count == 1, UIApplication.shared.applicationState != .background { page = Page(k: got[0]) }
    }

    /// Start the shortcut now, for one word or for all that are waiting. This goes through the Shortcuts app and comes back
    func start(_ k: String? = nil) {
        guard let store = store, let url = Explain.link(k ?? "") else { return }
        asked = k.map { [$0] } ?? []
        store.saveNow(wait: true)
        UIApplication.shared.open(url) { ok in
            if !ok { self.trouble = T("打不开「快捷指令」。", "Shortcuts couldn't be opened.") }
        }
    }

    /// Back from Shortcuts
    func open(_ url: URL) {
        let was = asked
        guard let r = Explain.back(url) else { return }
        asked = []
        switch r {
        case .done(let k):
            guard !k.isEmpty else { break }
            if was.contains(k) || store?.explained(k) == nil {
                trouble = T("快捷指令跑完了，但没有存下这个词的说明。检查一下最后一步是不是「存下辨析」。", "The shortcut finished without keeping an explanation of this word. Its last step should be Keep the explanations.")
            } else {
                page = Page(k: k)
            }
        case .failed(let why): trouble = why.isEmpty ? T("快捷指令出错了。", "The shortcut ran into a problem.") : why
        case .cancelled: break
        }
    }

    /// The word stands out wherever it comes up, in any of its forms
    nonisolated static func styled(_ text: String, _ word: String, size: CGFloat) -> AttributedString {
        var a = AttributedString(text)
        let base = word.trimmingCharacters(in: .whitespaces)
        // stretch → stretching, acute → acutely, confine → confining, modify → modified
        let stem = base.count > 4 && !base.contains(" ") && (base.hasSuffix("e") || base.hasSuffix("y")) ? String(base.dropLast()) : base
        // Short words only take real endings: rib → ribs, ribbing, but not ribbon
        let ends = stem != base ? "[eyi][a-z]{0,4}" : base.count > 4 ? "[a-z]{0,4}" : "(?:s|es|d|[a-z]?(?:ed|er|ing))?"
        guard !base.isEmpty, let re = try? NSRegularExpression(pattern: "(?<![A-Za-z])" + NSRegularExpression.escapedPattern(for: stem) + ends + "(?![A-Za-z])", options: .caseInsensitive) else { return a }
        for m in re.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let r = Range(m.range, in: text), let ar = Range(r, in: a) else { continue }
            a[ar].font = Theme.word(size)
            a[ar].foregroundColor = Theme.hl
        }
        return a
    }
}

/// The explanation as it is shown everywhere: on the answer page, in the notebook and right after it arrives
struct ExplainText: View {
    @EnvironmentObject var store: Store
    let k: String
    var size: CGFloat = 16
    var short = false       // just what the word means at heart

    var body: some View {
        if let t = store.explained(k) {
            let w = store.byKey[k]?.w ?? k
            if short {
                Text(Explainer.styled(Explain.gist(t), w, size: size + 1))
                    .font(Theme.zh(size))
                    .foregroundStyle(Theme.ink)
                    .lineSpacing(4)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(t.components(separatedBy: "\n").filter { !$0.isEmpty }.enumerated()), id: \.offset) { _, l in line(l, w) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func line(_ l: String, _ w: String) -> some View {
        let p = Explain.label(l)
        var head = AttributedString(p.head.isEmpty ? "" : p.head + "  ")
        head.foregroundColor = Theme.sub
        return Text(head + Explainer.styled(p.rest, w, size: size + 1))
            .font(Theme.zh(size))
            .foregroundStyle(Theme.ink)
            .lineSpacing(5)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Have it explained now, or again. Phone only
struct ExplainButton: View {
    let title: String
    let icon: String
    var k: String? = nil

    var body: some View {
        if Explainer.here {
            Button { Explainer.shared.start(k) } label: {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                    Text(title)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .fixedSize()
        }
    }
}

/// Shows an explanation as soon as it arrives, over whichever page is open
struct ExplainArrives: ViewModifier {
    @ObservedObject private var ex = Explainer.shared
    let store: Store
    let active: Bool        // the study page covers the others, so only the one in front shows it

    func body(content: Content) -> some View {
        content
            .sheet(item: Binding(get: { active ? ex.page : nil }, set: { if active { ex.page = $0 } })) { p in
                ExplainPage(k: p.k) { ex.page = nil }
                    .environmentObject(store)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.ink)
                    .macType()
            }
            .alert(T("没查到", "Nothing came back"), isPresented: Binding(get: { active && ex.trouble != nil }, set: { if !$0 && active { ex.trouble = nil } })) {
                Button(T("好", "OK")) {}
            } message: {
                Text(ex.trouble ?? "")
            }
    }
}

struct ExplainPage: View {
    @EnvironmentObject var store: Store
    let k: String
    let close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let it = store.byKey[k] {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(it.w).font(Theme.word(30))
                            Text(store.shownMeaning(it)).font(Theme.zh(15)).foregroundStyle(Theme.sub)
                        }
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                    ExplainText(k: k, size: 17)
                }
                .padding(.top, 28)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button(action: close) { Text(T("好了", "Done")).frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButton())
                .padding(.bottom, 12)
        }
        .padding(.horizontal, 22)
        .background(Theme.paper.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
