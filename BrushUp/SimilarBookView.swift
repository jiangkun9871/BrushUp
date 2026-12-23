import SwiftUI

/// The compare book once built (follows the book; rebuilt when more usage notes arrive)
enum SimilarBookCache {
    static var stamp = -1
    static var discCount = -1
    static var look: [Similar.Group] = []
    static var near: [Similar.Group] = []
    /// Groups with something left to compare, when last counted
    static var lookLeft = 0
    static var nearLeft = 0
    static var ready: Bool { stamp >= 0 }
}

/// Compare book: easily confused words side by side.
/// The notebook holds the words added by hand, with all their meanings. "Often mixed up" is ordered by the user's own record (forgotten or picked wrong first) and can be practised right there; the other two tabs go through the whole book.
/// Words known well leave these three by themselves and come back when forgotten (see Store.needsCompare); searching finds everything
struct SimilarBookView: View {
    enum Tab { case notes, mine, look, near }

    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }

    @State private var tab = Tab.mine
    @State private var query = ""
    @State private var loading = false
    @State private var look: [Similar.Group] = SimilarBookCache.look
    @State private var near: [Similar.Group] = SimilarBookCache.near
    @State private var lookLeft: [Similar.Group] = []
    @State private var nearLeft: [Similar.Group] = []
    @State private var mine: [Similar.Group] = []
    @State private var quiz: MixQuiz? = nil
    @State private var opened = false

    var body: some View {
        let groups = shown, words = tab == .notes ? notes : []
        List {
            Section {
                FlatSearch(prompt: T("搜单词或中文意思", "Search a word or meaning"), text: $query)
                    .listRowBackground(Theme.paper)
                    .listRowSeparator(.hidden)
                if query.isEmpty {
                    FlatSeg(pick: $tab, items: [(T("词义", "Notebook"), .notes), (T("常混的", "Yours"), .mine), (T("形近音近", "Alike"), .look), (T("意近词", "Meanings"), .near)])
                        .listRowBackground(Theme.paper)
                        .listRowSeparator(.hidden)
                }
                Text(note(tab == .notes ? words.count : groups.count)).listNote()
                if tab == .notes && query.isEmpty && Explainer.here {
                    let n = store.unexplained().count
                    if n > 0 {
                        HStack {
                            Text(T("\(n) 个词还没查辨析", "\(n) not explained yet")).font(.footnote).foregroundStyle(Theme.sub)
                            Spacer(minLength: 12)
                            ExplainButton(title: T("现在查", "Explain now"), icon: "text.magnifyingglass")
                        }
                        .listRowBackground(Theme.paper)
                        .listRowSeparator(.hidden)
                    }
                }
            }
            if tab == .notes {
                Section {
                    ForEach(words) { it in
                        NotebookRow(it: it)
                            .environmentObject(store)
                            .padding(.vertical, MAC ? 14 : 10)
                            .listRowBackground(Theme.paper)
                    }
                }
            } else if loading && groups.isEmpty {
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
        .onAppear {
            if !opened {
                opened = true
                if !store.notebookWords().isEmpty { tab = .notes }
            }
            refresh()
        }
        .fullScreenCover(item: $quiz) { q in
            MixQuizView(quiz: q, more: {
                sort()
                return MixQuiz.make(shown, store: store)
            }, close: {
                sort()
                quiz = nil
            })
            .environmentObject(store)
            .tint(Theme.accent)
            .foregroundStyle(Theme.ink)
            .macType()
        }
    }

    private var notes: [WordItem] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased(), all = store.notebookWords()
        return q.isEmpty ? all : all.filter { $0.w.lowercased().contains(q) || store.shownMeaning($0).contains(q) }
    }

    private var shown: [Similar.Group] {
        if tab == .notes { return [] }
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard q.isEmpty else {
            // The word itself first, with everything close to it
            let x = Similar.index(store)
            var own: [Similar.Group] = []
            if q.utf8.count > 1 {
                let hits = x.order.filter { x.wordOf[$0]?.lowercased().hasPrefix(q) == true }.sorted { $0.count < $1.count }
                own = hits.prefix(5).compactMap { Similar.around(x, $0, size: 9) }
            }
            let seen = Set(own.map { $0.keys[0] })
            return own + (look + near).filter { g in
                if g.isLook && g.keys.contains(where: { seen.contains($0) }) { return false }
                return g.title.contains(q) || g.keys.contains { k in
                    guard let it = store.byKey[k] else { return false }
                    return it.w.lowercased().contains(q) || store.shownMeaning(it).contains(q)
                }
            }
        }
        switch tab {
        case .notes: return []
        case .mine: return mine
        case .look: return lookLeft
        case .near: return nearLeft
        }
    }

    private func note(_ n: Int) -> String {
        if tab == .notes && query.isEmpty {
            return n > 0 ? T("\(grouped(n)) 个词，新加的在前。点单词展开，再点一下书本就移出。", "\(grouped(n)) \(n == 1 ? "word" : "words"), newest first. Tap a word to open it, tap the book again to take it out.")
                         : T("还没有。背单词时点单词旁边的书本图标，就会收到这里，方便细看它的每个意思。", "Nothing yet. While studying, tap the book next to a word to keep it here and read its meanings closely.")
        }
        if tab == .notes { return n > 0 ? T("找到 \(grouped(n)) 个", "\(grouped(n)) found") : T("词义本里没有「\(query)」。", "“\(query)” isn't in the notebook.") }
        if !query.isEmpty { return n > 0 ? T("找到 \(grouped(n)) 组", "\(grouped(n)) groups") : T("没有找到「\(query)」。", "No match for “\(query)”.") }
        if loading { return "" }
        let away = tab == .look ? look.count - n : near.count - n
        let rest = away > 0 ? T("另外 \(grouped(away)) 组都熟了，先收起来，忘了会自己回来。", " \(grouped(away)) more are put away because you know them; they return if you forget.") : ""
        switch tab {
        case .notes: return ""
        case .mine:
            return n > 0 ? T("\(grouped(n)) 组。背的时候忘过、练的时候选错过的词，和容易跟它混的放在一起，最该看的在前。灰色的是熟词，只作对照。",
                             "\(grouped(n)) groups around words you've forgotten or mixed up, worst first. Grey words are ones you know, there to compare with.")
                         : T("还没有。背的时候忘过的词，会和容易跟它混的一起出现在这里。", "Nothing yet. Words you forget will show up here next to the ones they get mixed up with.")
        case .look:
            return T("\(grouped(n)) 组看着像、听着也像的词，不一样的字母标红，点单词听读音。", "\(grouped(n)) groups that look or sound alike. Letters that differ are in red; tap a word to hear it.") + rest
        case .near:
            return T("\(grouped(n)) 组主要意思相同的词。写了区别的排在前面。", "\(grouped(n)) groups with the same main meaning. Those with notes on the difference come first.") + rest
        }
    }

    private var canQuiz: Bool { tab != .near || nearLeft.contains { $0.discFrom != nil } }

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

    /// "Often mixed up": the 40 groups with the highest total difficulty. Each is one word with those it gets taken for, plus near-synonyms that come with notes on the difference (a bare list doesn't help).
    /// The near-synonym tab: groups with notes come first
    private func sort() {
        let x = Similar.index(store), needs = store.needsCompare
        lookLeft = look.compactMap { $0.left(needs) }
        let left = near.compactMap { $0.left(needs) }
        nearLeft = left.filter { $0.discFrom != nil } + left.filter { $0.discFrom == nil }
        if !loading {
            SimilarBookCache.lookLeft = lookLeft.count
            SimilarBookCache.nearLeft = nearLeft.count
        }
        var hard: [(n: Int, k: String)] = []
        for k in x.order where needs(k) {
            let n = store.trouble(k)
            if n > 0 { hard.append((n, k)) }
        }
        hard.sort { ($1.n, x.orderOf[$0.k] ?? 0) < ($0.n, x.orderOf[$1.k] ?? 0) }
        var scored: [(n: Int, g: Similar.Group)] = [], pairs = Set<Set<String>>()
        for (_, k) in hard where scored.count < 40 {
            guard let g = Similar.around(x, k, needs: needs), !pairs.contains([k, g.keys[1]]) else { continue }      // confirm / conform once is enough
            for a in g.keys { for b in g.keys where a < b { pairs.insert([a, b]) } }
            scored.append((g.keys.reduce(0) { $0 + store.trouble($1) }, g))
        }
        for g in nearLeft where g.discFrom != nil {
            let n = g.keys.reduce(0) { $0 + store.trouble($1) }
            if n > 0 { scored.append((n, g)) }
        }
        mine = scored.sorted { $0.n != $1.n ? $0.n > $1.n : $0.g.id < $1.g.id }.prefix(40).map(\.g)
        if mine.isEmpty && !loading && tab == .mine && store.data.prog.isEmpty { tab = .look }
    }
}

/// A group of words: words in the left column, meanings in the right, easy to compare vertically.
/// Words that look or sound alike mark the letters that differ from the first one; near-synonyms show the difference directly when there is a usage note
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
        let known = !store.needsCompare(it.k)
        let laps = store.data.prog[it.k].map { $0.count >= 6 ? $0[3] : 0 } ?? 0
        return Button {
            Speaker.shared.speak(it.w, accent: store.data.settings.accent)
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.isLook ? SimilarGroupRow.marked(it.w, it.k == among[0].k && among.count > 1 ? among[1].w : among[0].w, known ? Theme.sub : Theme.ink) : AttributedString(it.w))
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

    /// Letters that are not in the other word are red
    static func marked(_ w: String, _ other: String, _ ink: Color) -> AttributedString {
        let red = Similar.diff(other, w)
        var out = AttributedString()
        for (i, c) in w.enumerated() {
            var a = AttributedString(String(c))
            a.foregroundColor = red.contains(i) ? Theme.red : ink
            out += a
        }
        return out
    }
}
