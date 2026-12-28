import SwiftUI

/// Small book button next to a word: puts it in the meaning notebook, or takes it out again
struct NoteButton: View {
    let store: Store
    let k: String
    let size: CGFloat
    let ring: Bool
    /// Handed over as a value: with the store and the word alone nothing seems to change, and the icon would stay as it was
    let on: Bool

    init(store: Store, k: String, size: CGFloat = 42, ring: Bool = true) {
        self.store = store
        self.k = k
        self.size = size
        self.ring = ring
        on = store.inNotebook(k)
    }

    var body: some View {
        Button {
            store.setNotebook(k, !on)
            if !on { Explainer.shared.marked(k) }
        } label: {
            Image(systemName: on ? "text.book.closed.fill" : "text.book.closed")
                .font(.system(size: (ring ? 16 : 15) * ZOOM))
                .foregroundStyle(on ? Theme.hl : Theme.sub)
                .frame(width: size, height: size)
                .overlay { if ring { Circle().stroke(on ? Theme.hl.opacity(0.5) : Theme.line, lineWidth: 1) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(on ? T("移出词义本", "Remove from the notebook") : T("加入词义本", "Add to the notebook"))
    }
}

/// One word in the meaning notebook. Closed: the meaning in the book and what the word is about, in a few lines.
/// Open: how it is used, and everything there is to read about it, all meanings, the example, look-alikes and near-synonyms with their differences
struct NotebookRow: View {
    @EnvironmentObject var store: Store         // the meanings may still be on their way
    @ObservedObject private var ex = Explainer.shared
    let it: WordItem
    @State private var open = false

    var body: some View {
        let xs = store.extra(it.k) ?? []
        let us = store.data.settings.accent == "us" && xs.count > 4 && !xs[4].isEmpty
        let sound = us ? xs[4] : (xs.first ?? "")
        let ipa = !it.p.isEmpty ? it.p : (sound.isEmpty ? "" : "/\(sound)/")
        let meaning = !it.m.isEmpty ? it.m : (xs.count > 3 ? xs[3] : "")
        let told = store.explained(it.k) != nil
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                // Opens at once, arrow and all: the list moves the row while it opens, and whatever is still animated trails behind or flies across
                Button {
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) { open.toggle() }
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(it.w).font(Theme.word(24)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.7)
                            .fixedSize(horizontal: false, vertical: true)       // or a closed row squeezes it, and it jumps when opened
                        if !ipa.isEmpty { Text(ipa).font(.system(size: 14 * ZOOM)).foregroundStyle(Theme.sub).lineLimit(1) }
                        Image(systemName: open ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11 * ZOOM, weight: .bold))
                            .foregroundStyle(Theme.sub)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(open ? T("收起", "Closes it") : T("展开全部意思和例句", "Shows all meanings and the example"))
                Button { Speaker.shared.speak(it.w, accent: store.data.settings.accent) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 14 * ZOOM))
                        .foregroundStyle(Theme.hl)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T("发音", "Pronounce"))
                NoteButton(store: store, k: it.k, size: 34, ring: false)
            }
            if !open { Text(meaning).font(Theme.zh(15)).foregroundStyle(Theme.sub).lineLimit(2) }
            if ExplainBlock.has(it.k, store) { ExplainBlock(k: it.k, size: 15, short: !open) }
            if open { all(xs, meaning, told) }
        }
        .onAppear {
            Dict.ensure([it.k], store: store)
            // Work out what opening will show while nothing is moving; the results are kept
            DispatchQueue.main.async {
                _ = Similar.lookAlike(it.k, store: store)
                _ = Similar.nearMeaning(it.k, store: store)
                _ = MeaningList.prepared(lines: xs.count > 5 ? xs[5] : "", key: meaning, fromBook: !it.m.isEmpty, builtin: store.isBuiltin)
            }
        }
    }

    @ViewBuilder private func all(_ ex: [String], _ meaning: String, _ told: Bool) -> some View {
        let sentence = ex.count > 1 ? ex[1] : "", sentenceZh = ex.count > 2 ? ex[2] : ""
        MeaningList(lines: ex.count > 5 ? ex[5] : "", key: meaning, fromBook: !it.m.isEmpty, builtin: store.isBuiltin)
            .equatable()
        if !sentence.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text(highlight(sentence, it.w, size: 17)).font(Theme.ex(17)).foregroundStyle(Theme.ink)
                if !sentenceZh.isEmpty { Text(sentenceZh).font(Theme.zh(15)).foregroundStyle(Theme.sub) }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        RelatedWords(k: it.k, word: it.w, open: true, told: false)
            .environmentObject(store)
            .padding(.horizontal, -12)
        ExplainButton(title: told ? T("重新查", "Look up again") : T("现在查", "Look up now"), icon: told ? "arrow.clockwise" : "text.magnifyingglass", k: it.k)
    }
}
