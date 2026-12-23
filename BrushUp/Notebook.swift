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
        Button { store.setNotebook(k, !on) } label: {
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

/// One word in the meaning notebook, with everything there is to read about it: all meanings, the example, look-alikes and near-synonyms with their differences
struct NotebookRow: View {
    @EnvironmentObject var store: Store         // the meanings may still be on their way
    let it: WordItem

    var body: some View {
        let ex = store.extra(it.k) ?? []
        let us = store.data.settings.accent == "us" && ex.count > 4 && !ex[4].isEmpty
        let sound = us ? ex[4] : (ex.first ?? "")
        let ipa = !it.p.isEmpty ? it.p : (sound.isEmpty ? "" : "/\(sound)/")
        let meaning = !it.m.isEmpty ? it.m : (ex.count > 3 ? ex[3] : "")
        let sentence = ex.count > 1 ? ex[1] : "", sentenceZh = ex.count > 2 ? ex[2] : ""
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(it.w).font(Theme.word(28)).foregroundStyle(Theme.ink)
                    if !ipa.isEmpty { Text(ipa).font(.system(size: 15 * ZOOM)).foregroundStyle(Theme.sub) }
                }
                Spacer(minLength: 8)
                Button { Speaker.shared.speak(it.w, accent: store.data.settings.accent) } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 15 * ZOOM))
                        .foregroundStyle(Theme.hl)
                        .frame(width: 38, height: 38)
                        .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T("发音", "Pronounce"))
                NoteButton(store: store, k: it.k, size: 38)
            }
            MeaningList(lines: ex.count > 5 ? ex[5] : "", key: meaning, fromBook: !it.m.isEmpty, builtin: store.isBuiltin)
                .equatable()
            if !sentence.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text(highlight(sentence, it.w, size: 17)).font(Theme.ex(17)).foregroundStyle(Theme.ink)
                    if !sentenceZh.isEmpty { Text(sentenceZh).font(Theme.zh(15)).foregroundStyle(Theme.sub) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            RelatedWords(k: it.k, word: it.w, open: true)
                .environmentObject(store)
                .padding(.horizontal, -12)
        }
        .onAppear { Dict.ensure([it.k], store: store) }
    }
}
