import SwiftUI

/// Hard words: ones that keep being forgotten or half-remembered, hardest first. Swipe left to remove; Focus practice at the bottom
struct HardWordsView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    var session: SessionModel { relay.session }

    var body: some View {
        let list = store.hardWords()
        let todoCount = list.filter(\.todo).count
        List {
            Section {
                NavigationLink {
                    HardRulePage()
                } label: {
                    HStack {
                        Text(T("收录标准", "What counts as hard")).foregroundStyle(Theme.ink)
                        Spacer(minLength: 16)
                        Text(HardRulePage.value(store.data.settings)).font(.system(size: 15 * ZOOM)).foregroundStyle(Theme.sub)
                    }
                    .frame(minHeight: 40)
                }
                .listRowBackground(Theme.paper)
            }
            if list.isEmpty {
                Section {
                    ContentUnavailableView(T("还没有难词", "No hard words yet"), systemImage: "flame",
                                           description: Text(T("背的时候反复忘、反复只对一半的词，会自动收到这里。也可以在背诵页\(MAC ? "点火苗图标" : "点右上角的 ⋯")手动加。",
                                                               "Words you keep forgetting or feel unsure about will collect here. You can also add one with \(MAC ? "the flame button" : "the ⋯ button") while studying.")))
                        .listRowBackground(Theme.paper)
                        .listRowSeparator(.hidden)
                }
            } else {
                let todo = list.filter(\.todo)
                let wait = list.filter { !$0.doneToday && $0.inReview }
                let done = list.filter { $0.doneToday }
                if !todo.isEmpty {
                    Section {
                        ForEach(todo) { h in row(h) }
                    } header: {
                        Text(T("今天要单独练 · \(todo.count) 个", "To practise today · \(todo.count)"))
                            .textCase(nil)
                    }
                }
                if !wait.isEmpty {
                    Section {
                        ForEach(wait) { h in row(h) }
                    } header: {
                        Text(T("今天复习时会背到 · \(wait.count) 个", "In today's reviews · \(wait.count)"))
                            .textCase(nil)
                    }
                }
                Section {
                    ForEach(done) { h in row(h) }
                    Text(T("一共 \(list.count) 个，最难的在前。打 ✓ 的是今天过关了一天，右边三个点是过关的天数。",
                           "\(list.count) in all, hardest first. A ✓ means it passed a day today; the three dots count passed days."))
                        .listNote()
                } header: {
                    if !done.isEmpty {
                        Text(T("今天练过了 · \(done.count) 个", "Practised today · \(done.count)"))
                            .textCase(nil)
                    }
                }
            }
        }
        .listStyle(.plain)
        .listMargins()
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            if !list.isEmpty || session.focusLive {
                Button {
                    session.go(.focus)
                } label: {
                    Label(session.focusLive
                          ? T("继续重点背 · 还剩 \(session.focusLeft) 个", "Continue focus · \(session.focusLeft) left")
                          : (todoCount > 0
                             ? T("开始重点背", "Start focus practice")
                             : T("再练一轮", "Practise another round")),
                          systemImage: session.focusLive || todoCount > 0 ? "flame.fill" : "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
                .padding(.horizontal, MAC ? 24 : 16)
                .padding(.top, 8)
                .padding(.bottom, MAC ? 24 : 8)
                .background(Theme.paper)
            }
        }
        .background(Theme.paper)
        .flatBar(T("难词本", "Hard words"))
    }

    func row(_ h: HardInfo) -> some View {
        let meaning = store.shownMeaning(h.item)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 8) {
                Text(h.item.w)
                    .font(.system(size: 18 * ZOOM, design: .serif))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 8)
                Text(stats(h))
                    .font(.caption)
                    .foregroundStyle(h.lapses > 0 || h.slow > 0 ? Theme.hard : Theme.sub)
                    .monospacedDigit()
                NoteButton(store: store, k: h.item.k, size: 30, ring: false)
            }
            HStack(alignment: .center, spacing: 8) {
                Text(meaning.isEmpty ? T("查词中…", "Looking up…") : meaning)
                    .font(Theme.zh(13))
                    .foregroundStyle(Theme.sub)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if h.passedToday {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Theme.hl)
                        .accessibilityLabel(T("今天过关", "Passed today"))
                }
                PassDots(n: h.pass)
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .listRowBackground(Theme.paper)
        .onAppear { if h.item.m.isEmpty { Dict.ensure([h.item.k], store: store) } }
        .onTapGesture { Speaker.shared.speak(h.item.w, accent: store.data.settings.accent) }
        .swipeActions(edge: .trailing) {
            Button(T("移出", "Remove")) { store.setHard(h.item.k, false) }
                .tint(Theme.sub)
        }
    }

    func stats(_ h: HardInfo) -> String {
        if h.reps == 0 { return T("手动加的", "Added by you") }
        var zh = ["忘了 \(h.lapses) 次"], en = ["Forgot \(h.lapses)×"]
        if h.slow > 0 {
            zh.append("慢了 \(h.slow) 次")
            en.append("slow \(h.slow)×")
        }
        let miss = store.skill(h.item.k)[8]
        if miss > 0 {
            zh.append("听不出 \(miss) 次")
            en.append("missed by ear \(miss)×")
        }
        zh.append("复习 \(h.reps) 次")
        en.append("\(h.reps) reviews")
        return T(zh.joined(separator: " · "), en.joined(separator: " · "))
    }
}

/// Focus practice result: days recognised at first sight (HARD_PASS of them removes the word from the list)
struct PassDots: View {
    let n: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<HARD_PASS, id: \.self) { i in
                Circle()
                    .fill(i < n ? Theme.hl : Theme.line)
                    .frame(width: 7, height: 7)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(T("已经过关 \(n) 天，共需 \(HARD_PASS) 天", "Passed \(n) of \(HARD_PASS) days"))
    }
}
