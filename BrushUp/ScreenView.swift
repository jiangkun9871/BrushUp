import SwiftUI

/// Sifting: cross off words you fully know; only sifted words go on to study
struct ScreenView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @EnvironmentObject var nav: Nav
    @State private var reveal = Set<String>()
    @State private var choosing = false

    var body: some View {
        let gs = store.groups()
        let gi = gs.isEmpty ? 0 : min(max(store.pos(), 0), gs.count - 1)
        Group {
            if gs.isEmpty {
                ContentUnavailableView(T("还没有词表", "No word list yet"), systemImage: "tray", description: Text(T("去「设置」导入一本词书", "Import a word book in Settings")))
            } else {
                content(gs, gi)
            }
        }
        .flatBar(T("筛词", "Sift"))
    }

    func content(_ gs: [WordGroup], _ gi: Int) -> some View {
        let g = gs[gi]
        let s = store.groupStats(g)
        let partial = s.scr > 0 && s.un > 0
        let blur = store.data.settings.blur
        return VStack(spacing: 0) {
            VStack(spacing: 10) {
                OrderPicker()
                HStack(spacing: 8) {
                    Button { setGroup(gi - 1, gs.count) } label: {
                        Image(systemName: "chevron.left").frame(width: 34, height: 34)
                    }
                    .disabled(gi <= 0)
                    Button { choosing = true } label: {
                        HStack(spacing: 5) {
                            Text(g.name).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                        }
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.ink)
                    .sheet(isPresented: $choosing) {
                        PickSheet(title: T("选一组", "Choose a list"), items: gs.indices.map { (gs[$0].name, $0) }, picked: gi) { setGroup($0, gs.count) }
                    }
                    Button { setGroup(gi + 1, gs.count) } label: {
                        Image(systemName: "chevron.right").frame(width: 34, height: 34)
                    }
                    .disabled(gi >= gs.count - 1)
                    FlatChip(title: T("遮住释义", "Hide meanings"), on: store.binding(\.settings.blur))
                }
                Text(T("点单词，划掉完全熟悉的；点释义可以偷看一眼。", "Tap a word you know well to cross it off. Tap a meaning to peek."))
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, MAC ? 24 : 16)
            .padding(.vertical, 10)

            List {
                ForEach(g.items) { it in
                    row(it, partial: partial, blur: blur)
                }
            }
            .listStyle(.plain)
            .listMargins(0)
            .scrollContentBackground(.hidden)
            .id("\(store.data.settings.order)-\(gi)")
        }
        .background(Theme.paper)
        .safeAreaInset(edge: .bottom) { bottomBar(gs, gi, g, s) }
    }

    func setGroup(_ i: Int, _ n: Int) {
        store.setPos(max(0, min(i, n - 1)))
        reveal.removeAll()
    }

    func row(_ it: WordItem, partial: Bool, blur: Bool) -> some View {
        let st = store.st(it.k)
        let struck = st == St.known
        let hidden = blur && !reveal.contains(it.k)
        let meaning = store.shownMeaning(it)
        let placeholder = it.m.isEmpty && !Dict.didFail(it.k) ? T("查词中…", "Looking up…") : T("（没有释义）", "(no meaning)")
        return HStack(alignment: .center, spacing: 10) {
            Button {
                store.toggleKnown(it.k)
                Feedback.strike(store.data.settings)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: struck ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(struck ? Theme.ink : Theme.sub)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(it.w)
                            .font(.system(size: 18 * ZOOM, design: .serif))
                            .strikethrough(struck)
                            .foregroundStyle(struck ? Theme.sub : Theme.ink)
                            .multilineTextAlignment(.leading)
                        if st == St.learn {
                            Pill(text: T("学习中", "Learning"), fg: Theme.accent, bg: Theme.accentSoft)
                        } else if st == St.master {
                            Pill(text: T("已掌握", "Mastered"), fg: Theme.ok, bg: Theme.okSoft)
                        } else if partial && st == St.new && store.isScr(it.k) {
                            Pill(text: T("已筛", "Sifted"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)

            Button {
                if reveal.contains(it.k) { reveal.remove(it.k) } else { reveal.insert(it.k) }
            } label: {
                Text(meaning.isEmpty ? placeholder : meaning)
                    .lineLimit(3)
                    .font(Theme.zh(14))
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.leading)
                    .blur(radius: hidden ? 5 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
        .listRowBackground(Theme.paper)
        // Words without a meaning in the book are looked up as you scroll to them
        .onAppear { if it.m.isEmpty { Dict.ensure([it.k], store: store) } }
    }

    func bottomBar(_ gs: [WordGroup], _ gi: Int, _ g: WordGroup, _ s: GroupStats) -> some View {
        let unit = store.isShuffle ? "本组" : "本章"
        return VStack(spacing: 10) {
            Text(T("\(unit) \(s.n) 词 · 划掉 \(s.known) · 留下 \(s.n - s.known)",
                   "\(s.n) words · \(s.known) crossed off · \(s.n - s.known) kept"))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
            if s.un == 0 && s.n > 0 {
                HStack(spacing: 12) {
                    Pill(text: T("已筛完", "Sifted"), fg: Theme.ok, bg: Theme.okSoft)
                    Button(T("撤销", "Undo")) { store.setScreened(g.items.map { $0.k }, false) }
                        .font(.subheadline)
                    Spacer()
                    if gi < gs.count - 1 {
                        Button { setGroup(gi + 1, gs.count) } label: {
                            Text(store.isShuffle ? T("下一组", "Next list") : T("下一章", "Next unit"))
                        }
                        .buttonStyle(PrimaryButton())
                    } else {
                        Button { nav.words = []; nav.tab = 0 } label: { Text(T("回首页背诵", "Go study")) }
                            .buttonStyle(PrimaryButton())
                    }
                }
            } else {
                Button {
                    store.setScreened(g.items.map { $0.k }, true)
                    Feedback.groupDone(store.data.settings)
                } label: {
                    Text(s.scr > 0 ? T("剩下 \(s.un) 个也筛完了", "Done with the other \(s.un)")
                                   : T("\(unit)筛完，留下的去背", "Done sifting · study the rest"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Theme.paper)
    }
}

/// Chapter list: in order / shuffled, with how far each chapter is sifted and studied. Tap a chapter to sift it
struct SiftListView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @EnvironmentObject var nav: Nav
    @State private var confirmShuffle = false

    var body: some View {
        let gs = store.groups()
        let stats = store.allGroupStats()
        List {
            Section {
                OrderPicker()
                    .listRowSeparator(.hidden)
                    .listRowBackground(Theme.paper)
                if store.isShuffle {
                    Button(T("重新打乱", "Reshuffle")) { confirmShuffle = true }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Theme.paper)
                }
                Text(store.isShuffle
                     ? T("全书打乱，每 \(LIST_N) 个词一组。新词也按这个顺序出。", "The whole book is mixed into lists of \(LIST_N) words. New words follow this order.")
                     : T("按词书原来的章节。新词也按这个顺序出。", "The book's own units. New words follow this order."))
                    .listNote()
            }
            Section {
                ForEach(Array(gs.enumerated()), id: \.offset) { i, g in
                    Button {
                        store.setPos(i)
                        nav.words.append(.group)
                    } label: {
                        GroupRow(name: g.name, s: stats[i])
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Theme.paper)
                }
            }
        }
        .listStyle(.plain)
        .listMargins(0)
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .flatBar(T("筛词", "Sift"))
        .confirmationDialog(T("重新打乱乱序版？", "Reshuffle the shuffled version?"), isPresented: $confirmShuffle, titleVisibility: .visible) {
            Button(T("重新打乱", "Reshuffle")) { store.reshuffle() }
        } message: {
            Text(T("乱序版会换一种分组，哪些词筛过、背到第几级都不变。", "Words get regrouped. Which words you've sifted and their levels stay the same."))
        }
    }
}

struct GroupRow: View {
    let name: String
    let s: GroupStats
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(T("\(s.n) 词 · 划掉 \(s.known) · 学习中 \(s.learn) · 掌握 \(s.master)",
                           "\(s.n) words · \(s.known) crossed off · \(s.learn) learning · \(s.master) mastered"))
                        .font(.caption).foregroundStyle(Theme.sub).monospacedDigit()
                }
                Spacer()
                if s.un == 0 && s.n > 0 {
                    Pill(text: T("已筛", "Sifted"), fg: Theme.ok, bg: Theme.okSoft)
                } else if s.scr > 0 {
                    Pill(text: T("还有 \(s.un) 未筛", "\(s.un) unsifted"), fg: Theme.hmm, bg: Theme.hmmSoft)
                } else {
                    Pill(text: T("未筛", "Unsifted"))
                }
            }
            SegBar(parts: s.parts, total: s.n, height: 6)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
