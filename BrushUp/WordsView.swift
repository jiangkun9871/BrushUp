import SwiftUI

/// Word list: search and filter by state; swipe left to cross off, long-press to edit the meaning or delete
struct WordsView: View {
    @EnvironmentObject var relay: Relay
    @EnvironmentObject var nav: Nav
    var store: Store { relay.store }
    @State private var q = ""
    @State private var filter = "all"
    @State private var editKey: String? = nil
    @State private var editText = ""
    @State private var deleteKey: String? = nil

    var body: some View {
        let rows = filtered()
        let c = store.counts()
        NavigationStack(path: $nav.words) {
            List {
                Section {
                    FlatSearch(prompt: T("搜单词或中文释义", "Search words or Chinese meanings"), text: $q)
                        .listRowBackground(Theme.paper)
                        .listRowSeparator(.hidden)
                }
                if q.isEmpty {
                    Section {
                        NavigationLink(value: WordsRoute.list) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(T("筛词", "Sift"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.ink)
                                Text(c.un > 0
                                     ? T("按章节划掉认识的词，还有 \(grouped(c.un)) 个没筛", "Cross off words you know, unit by unit. \(grouped(c.un)) left.")
                                     : T("全部筛完了，点进来看各章进度", "All sifted. Open to see progress by unit."))
                                    .font(.footnote)
                                    .foregroundStyle(Theme.sub)
                                    .monospacedDigit()
                            }
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(Theme.paper)
                    }
                }
                Section {
                    ForEach(rows) { it in
                        wordRow(it)
                            .listRowBackground(Theme.paper)
                    }
                    Text(MAC
                         ? T("\(grouped(rows.count)) 个词 · 点一下发音，右键有更多操作", "\(grouped(rows.count)) words · Click to hear it, right-click for more")
                         : T("\(grouped(rows.count)) 个词 · 点一下发音，左滑划掉，长按有更多操作", "\(grouped(rows.count)) words · Tap to hear it, swipe left to cross off, long-press for more"))
                        .listNote()
                } header: {
                    FlatSeg(pick: $filter, items: [(T("全部", "All"), "all"), (T("未学", "New"), "new"), (T("学习中", "Learning"), "learn"), (T("已掌握", "Mastered"), "master"), (T("划掉", "Crossed"), "known")])
                    .accessibilityLabel(T("筛选", "Filter"))
                    .textCase(nil)
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.plain)
            .listMargins()
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .bottomBar()
            .scrollDismissesKeyboard(.immediately)
            .rootBar(T("词库", "Words"))
            .navigationDestination(for: WordsRoute.self) { r in
                switch r {
                case .list: SiftListView()
                case .group: ScreenView()
                }
            }
            .alert(T("改释义", "Edit meaning"), isPresented: Binding(get: { editKey != nil }, set: { if !$0 { editKey = nil } })) {
                TextField(T("释义", "Meaning"), text: $editText)
                Button(T("保存", "Save")) {
                    if let k = editKey { store.editMeaning(k, editText) }
                    editKey = nil
                }
                Button(T("取消", "Cancel"), role: .cancel) { editKey = nil }
            }
            .confirmationDialog(T("删掉这个词？", "Delete this word?"),
                                isPresented: Binding(get: { deleteKey != nil }, set: { if !$0 { deleteKey = nil } }),
                                titleVisibility: .visible) {
                Button(T("删掉", "Delete"), role: .destructive) {
                    if let k = deleteKey { store.deleteWord(k) }
                    deleteKey = nil
                }
            } message: {
                Text(T("会从词表里删掉这个词和它的复习记录。", "This removes the word and its review history from your list."))
            }
        }
    }

    func cat(_ k: String) -> String {
        switch store.st(k) {
        case St.known: return "known"
        case St.master: return "master"
        case St.learn: return "learn"
        default: return "new"
        }
    }

    func filtered() -> [WordItem] {
        let qq = q.trimmingCharacters(in: .whitespaces).lowercased()
        // When not searching, cache the result by data version so coming back doesn't filter thousands of words again
        return qq.isEmpty ? store.remember("words-\(filter)") { pickRows(qq) } : pickRows(qq)
    }

    private func pickRows(_ qq: String) -> [WordItem] {
        store.keys.compactMap { store.byKey[$0] }.filter { it in
            (filter == "all" || cat(it.k) == filter) &&
            (qq.isEmpty || it.k.contains(qq) || store.shownMeaning(it).lowercased().contains(qq))
        }
    }

    func status(_ it: WordItem) -> String {
        guard let p = store.data.prog[it.k], p.count >= 6 else {
            return store.isScr(it.k) ? T("待学", "To learn") : T("未筛", "Unsifted")
        }
        switch p[0] {
        case St.known: return T("划掉", "Crossed off")
        case St.master: return T("已掌握", "Mastered")
        case St.learn:
            if Lang.en { return "Lv \(p[1]) · " + (p[2] <= Day.today ? "due today" : "due " + Day.label(p[2])) }
            return "\(p[1]) 级 · " + (p[2] <= Day.today ? "今天复习" : Day.label(p[2]) + "复习")
        default: return store.isScr(it.k) ? T("待学", "To learn") : T("未筛", "Unsifted")
        }
    }

    func wordRow(_ it: WordItem) -> some View {
        let known = store.st(it.k) == St.known
        let studied = store.data.prog[it.k] != nil
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .center) {
                Text(it.w)
                    .font(.system(size: 18 * ZOOM, design: .serif))
                    .strikethrough(known)
                    .foregroundStyle(known ? Theme.sub : Theme.ink)
                if !known && store.isHard(it.k) {
                    Image(systemName: "flame.fill")
                        .font(.caption2)
                        .foregroundStyle(Theme.hard)
                        .accessibilityLabel(T("难词", "Hard word"))
                }
                Spacer()
                Text(status(it)).font(.caption).foregroundStyle(Theme.sub).monospacedDigit()
                NoteButton(store: store, k: it.k, size: 30, ring: false)
            }
            Text([store.shownMeaning(it), store.chapterName(it.c)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(Theme.zh(13))
                .foregroundStyle(Theme.sub)
                .lineLimit(2)
        }
        .contentShape(Rectangle())
        .onAppear { if it.m.isEmpty { Dict.ensure([it.k], store: store) } }
        .onTapGesture { Speaker.shared.speak(it.w, accent: store.data.settings.accent) }
        .swipeActions(edge: .trailing) {
            Button(known ? T("恢复", "Restore") : T("划掉", "Cross off")) { store.toggleKnown(it.k) }
                .tint(known ? Theme.accent : Theme.sub)
            Button(T("删掉", "Delete")) { deleteKey = it.k }
                .tint(Theme.red)
        }
        .contextMenu {
            Button { Speaker.shared.speak(it.w, accent: store.data.settings.accent) } label: {
                Label(T("发音", "Pronounce"), systemImage: "speaker.wave.2")
            }
            Button { editText = it.m; editKey = it.k } label: {
                Label(T("改释义", "Edit meaning"), systemImage: "pencil")
            }
            if !known {
                if store.isHard(it.k) {
                    Button { store.setHard(it.k, false) } label: {
                        Label(T("移出难词本", "Remove from hard words"), systemImage: "flame.slash")
                    }
                } else {
                    Button { store.setHard(it.k, true) } label: {
                        Label(T("加入难词本", "Add to hard words"), systemImage: "flame")
                    }
                }
            }
            Button {
                let on = !store.inNotebook(it.k)
                store.setNotebook(it.k, on)
                if on { Explainer.shared.marked(it.k) }
            } label: {
                Label(store.inNotebook(it.k) ? T("移出词义本", "Remove from the notebook") : T("加入词义本", "Add to the notebook"), systemImage: "text.book.closed")
            }
            if studied && !known {
                Button { store.setProg(it.k, nil) } label: {
                    Label(T("重新开始背", "Start over"), systemImage: "arrow.counterclockwise")
                }
            }
            Button(role: .destructive) { deleteKey = it.k } label: {
                Label(T("删掉这个词", "Delete word"), systemImage: "trash")
            }
        }
    }
}
