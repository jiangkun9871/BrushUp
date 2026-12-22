import SwiftUI

/// The compare book once built (follows the book; rebuilt when more usage notes arrive)
enum SimilarBookCache {
    static var stamp = -1
    static var discCount = -1
    static var look: [Similar.Group] = []
    static var near: [Similar.Group] = []
    static var ready: Bool { stamp >= 0 }
}

/// Compare book: easily confused words side by side.
/// "Often mixed up" is ordered by the user's own record (forgotten or picked wrong first) and can be practised right there; the other two tabs cover all look-alikes and near-synonyms in the book
struct SimilarBookView: View {
    enum Tab { case mine, look, near }

    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }

    @State private var tab = Tab.mine
    @State private var query = ""
    @State private var loading = false
    @State private var look: [Similar.Group] = SimilarBookCache.look
    @State private var near: [Similar.Group] = SimilarBookCache.near
    @State private var mine: [Similar.Group] = []
    @State private var quiz: MixQuiz? = nil

    var body: some View {
        let groups = shown
        List {
            Section {
                FlatSearch(prompt: T("搜单词或中文意思", "Search a word or meaning"), text: $query)
                    .listRowBackground(Theme.paper)
                    .listRowSeparator(.hidden)
                if query.isEmpty {
                    FlatSeg(pick: $tab, items: [(T("常混的", "Yours"), .mine), (T("形近词", "Look-alikes"), .look), (T("意近词", "Meanings"), .near)])
                        .listRowBackground(Theme.paper)
                        .listRowSeparator(.hidden)
                }
                Text(note(groups.count)).listNote()
            }
            if loading && groups.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(T("正在整理…", "Sorting…")).foregroundStyle(Theme.sub)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .listRowBackground(Theme.paper)
                .listRowSeparator(.hidden)
            } else {
                Section {
                    ForEach(groups) { g in
                        SimilarGroupRow(group: g)
                            .padding(.vertical, MAC ? 12 : 6)
                            .listRowBackground(Theme.paper)
                    }
                }
            }
        }
        .listStyle(.plain)
        .listMargins()
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            if query.isEmpty && !groups.isEmpty && canQuiz {
                Button { quiz = MixQuiz.make(groups, store: store) } label: {
                    Label(T("练一练", "Practise"), systemImage: "checklist").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
                .padding(.horizontal, MAC ? 24 : 16)
                .padding(.top, 8)
                .padding(.bottom, MAC ? 24 : 8)
                .background(Theme.paper)
            }
        }
        .background(Theme.paper)
        .scrollDismissesKeyboard(.immediately)
        .flatBar(T("辨析本", "Compare words"))
        .onAppear(perform: refresh)
        .fullScreenCover(item: $quiz) { q in
            MixQuizView(quiz: q) { again in
                sort()
                quiz = nil
                if again {
                    let next = MixQuiz.make(shown, store: store)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { quiz = next }
                }
            }
            .environmentObject(store)
            .tint(Theme.accent)
            .foregroundStyle(Theme.ink)
            .macType()
        }
    }

    private var shown: [Similar.Group] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard q.isEmpty else {
            return (look + near).filter { g in
                g.title.contains(q) || g.keys.contains { k in
                    guard let it = store.byKey[k] else { return false }
                    return it.w.lowercased().contains(q) || store.shownMeaning(it).contains(q)
                }
            }
        }
        switch tab {
        case .mine: return mine
        case .look: return look
        case .near: return near
        }
    }

    private func note(_ n: Int) -> String {
        if !query.isEmpty { return n > 0 ? T("找到 \(grouped(n)) 组", "\(grouped(n)) groups") : T("没有找到「\(query)」。", "No match for “\(query)”.") }
        if loading { return "" }
        let grey = store.counts().known > 0 ? T("灰色的词是你划掉的。", " Grey words are ones you crossed off.") : ""
        switch tab {
        case .mine:
            return n > 0 ? T("\(grouped(n)) 组。背的时候忘过、练的时候选错过的词，和容易跟它混的放在一起，最该看的在前。",
                             "\(grouped(n)) groups around words you've forgotten or mixed up, worst first.")
                         : T("还没有。背的时候忘过的词，会和容易跟它混的一起出现在这里。", "Nothing yet. Words you forget will show up here next to the ones they get mixed up with.")
        case .look:
            return T("\(grouped(n)) 组长得像、容易看错的词，不一样的字母标红。", "\(grouped(n)) groups that look alike. Letters that differ are in red.") + grey
        case .near:
            return T("\(grouped(n)) 组中文意思相同的词。写了区别的排在前面。", "\(grouped(n)) groups that share a meaning. Those with notes on the difference come first.") + grey
        }
    }

    private var canQuiz: Bool { tab != .near || near.contains { $0.discFrom != nil } }

    /// Built when opened (in the background; reused if already built)
    private func refresh() {
        let x = Similar.index(store)
        var extras: [String: [String]] = [:]
        for (k, ex) in store.data.extras where ex.count > 7 && !ex[7].isEmpty { extras[k] = ex }
        if SimilarBookCache.stamp == x.stamp && SimilarBookCache.discCount == extras.count {
            look = SimilarBookCache.look
            near = SimilarBookCache.near
            sort()
            return
        }
        loading = true
        let count = extras.count
        DispatchQueue.global(qos: .userInitiated).async {
            let r = Similar.buildBook(x, extras: extras)
            DispatchQueue.main.async {
                SimilarBookCache.stamp = x.stamp
                SimilarBookCache.discCount = count
                SimilarBookCache.look = r.look
                SimilarBookCache.near = r.near
                look = r.look
                near = r.near
                loading = false
                sort()
            }
        }
    }

    /// "Often mixed up": the 40 groups with the highest total difficulty. Near-synonyms are included only with notes on the difference, as a bare list doesn't help.
    /// The near-synonym tab: groups with notes come first
    private func sort() {
        near = near.filter { $0.discFrom != nil } + near.filter { $0.discFrom == nil }
        var scored: [(n: Int, g: Similar.Group)] = []
        for g in look + near where g.isLook || g.discFrom != nil {
            let n = g.keys.reduce(0) { $0 + store.trouble($1) }
            if n > 0 { scored.append((n, g)) }
        }
        mine = scored.sorted { $0.n != $1.n ? $0.n > $1.n : $0.g.id < $1.g.id }.prefix(40).map(\.g)
        if mine.isEmpty && !loading && tab == .mine && store.data.prog.isEmpty { tab = .look }
    }
}

/// A group of words: words in the left column, meanings in the right, easy to compare vertically.
/// Look-alikes mark the letters that differ; near-synonyms show the difference directly when there is a usage note
struct SimilarGroupRow: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    let group: Similar.Group

    var body: some View {
        let items = group.keys.compactMap { store.byKey[$0] }
        let uses = usages()
        VStack(alignment: .leading, spacing: 10) {
            if !group.title.isEmpty {
                Text(group.title).font(Theme.zh(16, bold: true)).foregroundStyle(Theme.ink)
            }
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 16, verticalSpacing: 11) {
                ForEach(items) { it in
                    GridRow {
                        word(it, among: items)
                        Text(uses[it.k] ?? store.shownMeaning(it))
                            .font(Theme.zh(15))
                            .foregroundStyle(Theme.sub)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func word(_ it: WordItem, among: [WordItem]) -> some View {
        let known = store.st(it.k) == St.known
        let laps = store.data.prog[it.k].map { $0.count >= 6 ? $0[3] : 0 } ?? 0
        return Button {
            Speaker.shared.speak(it.w, accent: store.data.settings.accent)
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.isLook ? SimilarGroupRow.marked(it.w, among.map(\.w), known ? Theme.sub : Theme.ink) : AttributedString(it.w))
                    .font(Theme.word(19))
                    .foregroundStyle(known ? Theme.sub : Theme.ink)
                if laps > 0 && !known {
                    Text(T("忘过 \(laps) 次", "Forgot \(laps)×")).font(.caption2).foregroundStyle(Theme.red).monospacedDigit()
                }
            }
            .fixedSize()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(T("播放发音", "Plays the pronunciation"))
    }

    /// The note on how each word is used
    private func usages() -> [String: String] {
        guard let from = group.discFrom else { return [:] }
        var out: [String: String] = [:]
        for g in Similar.discrimination(from, store: store) where Set(g.usages.map(\.item.k)) == Set(group.keys) {
            for u in g.usages where !u.usage.isEmpty { out[u.item.k] = u.usage }
        }
        return out
    }

    /// The start and end shared by the whole group are black, the differing middle is red
    static func marked(_ w: String, _ all: [String], _ ink: Color) -> AttributedString {
        let me = Array(w.lowercased()), rest = all.map { Array($0.lowercased()) }
        var p = 0
        while p < me.count, rest.allSatisfy({ p < $0.count && $0[p] == me[p] }) { p += 1 }
        var s = 0
        while s < me.count - p, rest.allSatisfy({ s < $0.count - p && $0[$0.count - 1 - s] == me[me.count - 1 - s] }) { s += 1 }
        var out = AttributedString()
        for (i, c) in w.enumerated() {
            var a = AttributedString(String(c))
            a.foregroundColor = i >= p && i < me.count - s ? Theme.red : ink
            out += a
        }
        return out
    }
}
