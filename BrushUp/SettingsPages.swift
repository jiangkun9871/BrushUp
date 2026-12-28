import SwiftUI

/// Top of the settings page: the current book. A gold stroke shows how far it has been learned; tap to switch or add books
struct BookCard<D: View>: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @ViewBuilder let dest: () -> D

    var body: some View {
        let c = store.counts()
        let left = c.neu + c.un
        let part = c.total > 0 ? CGFloat(c.total - left) / CGFloat(c.total) : 0
        NavigationLink {
            dest()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(store.bookName).font(.system(size: 20 * ZOOM, weight: .bold)).lineLimit(1)
                    Spacer(minLength: 14)
                    Text(T("词书", "Books")).font(.system(size: 15 * ZOOM))
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                }
                Text(left > 0 ? T("共 \(grouped(c.total)) 词，还有 \(grouped(left)) 个没学", "\(grouped(c.total)) words, \(grouped(left)) still to learn")
                              : T("共 \(grouped(c.total)) 词，都学过了", "\(grouped(c.total)) words, all studied"))
                    .font(.subheadline)
                    .monospacedDigit()
                    .opacity(0.78)
                    .padding(.top, 5)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        BrushStroke().fill(Theme.onPrimary.opacity(0.16))
                        BrushStroke().fill(Theme.brush)
                            .mask(alignment: .leading) { Rectangle().frame(width: g.size.width * part) }
                    }
                }
                .frame(height: 14)
                .padding(.top, 20)
            }
            .foregroundStyle(Theme.onPrimary)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 18)
            .background(Theme.primary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(StillButton())
    }
}

/// Several rows in one white card, related ones together
struct MenuCard<C: View>: View {
    @ViewBuilder let content: () -> C
    var body: some View {
        VStack(spacing: 0) { content() }
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// A row on the settings page: icon and name, current state on the right; the options themselves are one level down
struct MenuRow<D: View>: View {
    let icon: String
    let title: String
    var value = ""
    var warn = false
    var last = false        // last row in the card, no line under it
    @ViewBuilder let dest: () -> D

    var body: some View {
        NavigationLink {
            dest()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18 * ZOOM))
                    .foregroundStyle(Theme.hl)
                    .frame(width: 26)
                Text(title).font(.system(size: 17 * ZOOM)).foregroundStyle(Theme.ink)
                Spacer(minLength: 12)
                Text(value)
                    .font(.system(size: 15 * ZOOM))
                    .foregroundStyle(warn ? Theme.red : Theme.sub)
                    .lineLimit(1)
                    .monospacedDigit()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.newC)
            }
            .padding(.leading, 18)
            .padding(.trailing, 16)
            .frame(minHeight: 56)
            .overlay(alignment: .bottom) {
                if !last { Rectangle().fill(Theme.line).frame(height: MAC ? 1 : 0.5).padding(.leading, 58) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPress())
    }
}

/// The whole row darkens a little while pressed
struct RowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.background(configuration.isPressed ? Theme.ink.opacity(0.06) : Color.clear)
    }
}

/// Pages one level inside settings, all in the same style
struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        Form {
            Group { content() }
                .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.horizontal, 24, for: .scrollContent)     // aligned with the cards on the settings page
        .background(Theme.paper)
        .macRows(54)
        .toggleStyle(FlatToggle())
        .scrollDismissesKeyboard(.immediately)
        .flatBar(title, width: 760)
    }
}

/// The "Backup and sync" row: shows its state on the right, no need to open it
struct BackupMenu<D: View>: View {
    @ObservedObject private var center = BackupCenter.shared
    @ViewBuilder let dest: () -> D

    var body: some View {
        MenuRow(icon: "arrow.triangle.2.circlepath",
                title: T("备份和同步", "Backup and sync"),
                value: center.place == nil ? T("没打开", "Off") : (center.error != nil ? T("上次没成功", "Last try failed") : center.lastText),
                warn: center.place == nil || center.error != nil,
                dest: dest)
    }
}

/// Study: words per day, pronunciation, sound effects
struct StudySettingsPage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var text = ""
    @State private var most = ""
    private enum Field { case daily, most }
    @FocusState private var typing: Field?

    var body: some View {
        SettingsPage(title: T("背诵", "Study")) {
            Section {
                numberRow(T("每天新词", "New words per day"), "40", $text, .daily)
                numberRow(T("每天最多复习", "Most reviews per day"), T("不限", "No limit"), $most, .most)
            } footer: {
                Text(limitNote).foregroundStyle(Theme.sub).monospacedDigit()
            }
            Section {
                HStack {
                    Text(T("发音", "Pronunciation"))
                    Spacer(minLength: 16)
                    FlatSeg(pick: store.binding(\.settings.accent), items: [(T("英音", "British"), "uk"), (T("美音", "American"), "us")])
                        .frame(width: 170)
                }
                Toggle(T("出词时自动发音", "Auto-play pronunciation"), isOn: store.binding(\.settings.auto))
                Toggle(T("正面显示英文例句", "Show example on card front"), isOn: store.binding(\.settings.frontEx))
                Toggle(T("音效", "Sound effects"), isOn: store.binding(\.settings.sfx))
                if !MAC { Toggle(T("震动", "Haptics"), isOn: store.binding(\.settings.haptic)) }
            }
            Section {
                Toggle(T("学新词时拼写", "Spell new words"), isOn: store.binding(\.settings.spellNew))
                Toggle(T("复习时拼写", "Spell in reviews"), isOn: store.binding(\.settings.spellRev))
                Toggle(T("重点背时拼写", "Spell in focus practice"), isOn: store.binding(\.settings.spellFocus))
                HStack {
                    Text(T("几个一组", "Words per group"))
                    Spacer(minLength: 16)
                    FlatSeg(pick: store.binding(\.settings.spellGroup), items: [("5", 5), ("10", 10), ("20", 20)])
                        .frame(width: 170)
                }
            } footer: {
                Text(T("过关的词攒够一组，再看着中文集中拼一遍。拼错不降等级，但这组最后和隔天都会再考；在两个不同的日子一次拼对，就不再考。背的时候\(MAC ? "点左上角的键盘按钮" : "点右上角的 ⋯")也能开关。",
                       "Words you pass are collected and spelled together from their meanings. A slip doesn't lower the level, but the word comes back at the end of the group and again another day. Spell it right first time on two different days and it's done. \(MAC ? "The keyboard button at the top left" : "The ⋯ button at the top right") while studying also switches this."))
                    .foregroundStyle(Theme.sub)
            }
            Section {
                Toggle(T("复习时听音认词", "Review by ear"), isOn: store.binding(\.settings.earRev))
                Toggle(T("重点背时听音认词", "Focus by ear"), isOn: store.binding(\.settings.earFocus))
                Toggle(T("读完单词接着读例句", "Then read the example"), isOn: store.binding(\.settings.earSent))
            } footer: {
                Text(T("正面只放发音，先听出是哪个词，再翻面核对。听不出来就点卡片看单词，等级不受影响，过几张再听一次。背的时候\(MAC ? "点左上角的耳朵按钮" : "点右上角的 ⋯")也能开关。",
                       "The front only plays the word: work out which one it is, then check the back. If you can't, tap the card to see it. The level isn't affected and you hear it again soon. \(MAC ? "The ear button at the top left" : "The ⋯ button at the top right") while studying also switches this."))
                    .foregroundStyle(Theme.sub)
            }
        }
        .onAppear {
            text = "\(store.data.settings.daily)"
            most = mostText
        }
        .onDisappear { commit() }
        .onChange(of: typing) { _, _ in commit() }
    }

    private func numberRow(_ title: String, _ empty: String, _ value: Binding<String>, _ field: Field) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField(empty, text: value)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .focused($typing, equals: field)
                .frame(width: 90)
                .onSubmit(commit)
            if typing == field {
                // The number pad has no Done key, so put one beside it
                Button(T("完成", "Done")) { typing = nil }
                    .buttonStyle(.plain)
                    .font(.system(size: 14 * ZOOM, weight: .bold))
                    .foregroundStyle(Theme.onPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 30)
                    .background(Theme.primary, in: Capsule())
            } else if !value.wrappedValue.isEmpty {
                Text(T("个", "")).foregroundStyle(Theme.sub)
            }
        }
    }

    private var mostText: String { store.data.settings.revMax > 0 ? "\(store.data.settings.revMax)" : "" }

    /// What the limit does, and what it means for the words due now
    private var limitNote: String {
        let rule = T("漏了几天、复习太多时，设一个上限：先背最容易忘的，其余顺延到后面几天，背完当天的份额就能打卡。留空就是不限。",
                     "For when missed days pile up: the words most easily forgotten come first and the rest move to the next days. Finishing the day's share is enough to check in. Leave it empty for no limit.")
        guard store.data.settings.revMax > 0 else { return rule }
        guard let b = store.backlog() else {
            return rule + T("\n按现在的进度，这个上限够用，没有词要顺延。", "\nAt your current pace this limit is enough: no words have to wait.")
        }
        guard let days = b.days else {
            return rule + T("\n按现在的进度，30 天内都清不完，最多会积压 \(grouped(b.peak)) 个。建议调高上限，或者少学点新词。",
                            "\nAt your current pace the backlog won't clear within 30 days and reaches \(grouped(b.peak)) words. Raise the limit or learn fewer new words.")
        }
        return rule + T("\n按现在的进度，最多积压 \(grouped(b.peak)) 个，约 \(days) 天后清完。", "\nAt your current pace up to \(grouped(b.peak)) words wait, cleared in about \(days) days.")
    }

    private func commit() {
        // Empty or 0 = no limit
        let m = min(5000, Int(most.filter { $0.isNumber }) ?? 0)
        if m != store.data.settings.revMax {
            store.mutate { $0.settings.revMax = m }
            relay.session.dropReview()
            store.checkIn()
            Reminder.reschedule(store)
        }
        most = mostText
        guard !text.isEmpty else { return }
        let v = Int(text.filter { $0.isNumber }) ?? store.data.settings.daily
        let n = min(500, max(1, v))
        if n != store.data.settings.daily {
            store.mutate { $0.settings.daily = n }
            Reminder.reschedule(store)
        }
        text = "\(n)"
    }
}

/// Reminders
struct RemindPage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var denied = false

    static func value(_ s: Settings) -> String {
        s.remind ? T("每天 ", "Daily ") + String(format: "%02d:%02d", s.remindMin / 60, s.remindMin % 60) : T("关", "Off")
    }

    var body: some View {
        SettingsPage(title: T("提醒", "Reminders")) {
            Section {
                Toggle(T("每天提醒复习", "Daily review reminder"), isOn: on)
                if store.data.settings.remind {
                    DatePicker(T("提醒时间", "Time"), selection: time, displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text(T("当天的任务背完了就不提醒。", "No reminder once you've finished the day.")).foregroundStyle(Theme.sub)
            }
        }
        .alert(T("通知没打开", "Notifications are off"), isPresented: $denied) {
            Button(T("好", "OK")) {}
        } message: {
            Text(MAC
                 ? T("请到「系统设置 → 通知 → 刷百遍」里允许通知。", "Allow them in System Settings → Notifications → BrushUp.")
                 : T("请到 iPhone 的「设置 → 通知 → 刷百遍」里允许通知。", "Allow them in iPhone Settings → Notifications → BrushUp (刷百遍)."))
        }
    }

    private var on: Binding<Bool> {
        Binding(get: { store.data.settings.remind }, set: { v in
            if v {
                Reminder.requestAuth { ok in
                    store.mutate { $0.settings.remind = ok }
                    if ok { Reminder.reschedule(store) } else { denied = true }
                }
            } else {
                store.mutate { $0.settings.remind = false }
                Reminder.reschedule(store)
            }
        })
    }

    private var time: Binding<Date> {
        Binding(get: {
            let m = store.data.settings.remindMin
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            store.mutate { $0.settings.remindMin = (c.hour ?? 20) * 60 + (c.minute ?? 0) }
            Reminder.reschedule(store)
        })
    }
}

/// Interface language; reminder texts change with it
struct LanguagePage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }

    var body: some View {
        SettingsPage(title: T("语言", "Language")) {
            Section {
                row("中文", "zh")
                row("English", "en")
            }
        }
    }

    private func row(_ name: String, _ id: String) -> some View {
        let on = store.data.settings.lang == id
        return Button {
            guard !on else { return }
            store.mutate { $0.settings.lang = id }
            Reminder.reschedule(store)
        } label: {
            HStack {
                Text(name).foregroundStyle(Theme.ink)
                Spacer()
                if on { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Theme.accent) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(StillButton())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// What counts as a hard word: how hard, how slow, how words get in and how they leave
struct HardRulePage: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }

    static func value(_ s: Settings) -> String {
        let a = s.hardMin <= HARD_LEVELS[0] ? T("宽松", "Loose") : (s.hardMin >= HARD_LEVELS[2] ? T("严格", "Strict") : T("适中", "Medium"))
        return s.slowSec > 0 ? a + T(" · 反应慢 \(s.slowSec) 秒", " · slow \(s.slowSec) s") : a
    }

    var body: some View {
        let line = store.data.settings.hardMin, slow = store.data.settings.slowSec
        SettingsPage(title: T("收录标准", "What counts as hard")) {
            Section {
                HStack {
                    Text(T("多难算难词", "Threshold"))
                    Spacer(minLength: 12)
                    FlatSeg(pick: store.binding(\.settings.hardMin), items: [(T("宽松", "Loose"), HARD_LEVELS[0]), (T("适中", "Medium"), HARD_LEVELS[1]), (T("严格", "Strict"), HARD_LEVELS[2])])
                        .frame(width: 200)
                }
            } footer: {
                Text(line <= HARD_LEVELS[0]
                     ? T("忘过一次、或者复习了好几遍才记住的词就收进来。", "Words you forgot once, or needed several reviews to get.")
                     : (line >= HARD_LEVELS[2]
                        ? T("基本是忘过两次以上的词。", "Mostly words you've forgotten at least twice.")
                        : T("学会以后又忘了、或者反复复习很多遍的词。", "Words you forgot after learning them, or needed many reviews."))).foregroundStyle(Theme.sub)
            }
            Section {
                HStack {
                    Text(T("想多久算慢", "Slow after"))
                    Spacer(minLength: 12)
                    FlatSeg(pick: store.binding(\.settings.slowSec), items: [(T("不算", "Off"), SLOW_LEVELS[0]), (T("3 秒", "3 s"), SLOW_LEVELS[1]), (T("5 秒", "5 s"), SLOW_LEVELS[2]), (T("8 秒", "8 s"), SLOW_LEVELS[3])])
                        .frame(width: 220)
                }
            } footer: {
                Text(slow > 0
                     ? T("复习或者重背时，想了 \(slow) 秒以上才答「认识」，记一次反应慢，加 2 分，一天最多记一次。第一次见的新词不算。",
                         "When reviewing or relearning, taking \(slow)+ seconds before answering Know counts as slow: 2 points, at most once a day. Brand-new words don't count.")
                     : T("现在不看反应时间。", "Answer time is ignored.")).foregroundStyle(Theme.sub)
            }
            Section {
                HelpItem(T("怎么进来", "How words get in"),
                         T("忘记一次、反应慢一次各算 2 分，比一路认识多复习一次算 1 分，满 \(line) 分就收进来。背的时候\(MAC ? "点火苗图标" : "点右上角的 ⋯")，也能手动加。",
                           "Forgetting a word or answering slowly adds 2 points; each extra review adds 1. Words reaching \(line) points land here. You can also add one with \(MAC ? "the flame button" : "the ⋯ button") while studying."))
                HelpItem(T("怎么出去", "How they leave"),
                         T("不同的 \(HARD_PASS) 天都第一眼就认出来（而且不慢），就移出难词本。同一天刷多少遍都只算一天；没认出来就重新数。以后再忘，还会回来。",
                           "Know a word at first sight, and not slowly, on \(HARD_PASS) different days and it leaves. Extra practice on the same day counts once; a miss starts the count over. Forget it again and it comes back."))
                HelpItem(T("重点背", "Focus rounds"),
                         T("是额外练习，不改原来的复习安排。今天复习里本来就有的难词不再重复出。", "Extra practice. They don't change your review schedule, and hard words already in today's reviews aren't repeated."))
            }
        }
    }
}

/// One item of explanatory text
struct HelpItem: View {
    let title: String
    let text: String
    init(_ title: String, _ text: String) { self.title = title; self.text = text }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            Text(text).font(.footnote).foregroundStyle(Theme.sub)
        }
        .padding(.vertical, 4)
    }
}

/// The same points as docs/privacy.html and docs/en/privacy.html (made by tools/site.py): change them together
struct PrivacyPage: View {
    var body: some View {
        SettingsPage(title: T("隐私政策", "Privacy policy")) {
            Section {
                HelpItem(T("我们不收集你的数据", "We collect no data"),
                T("没有账号，没有广告，也没有统计。作者看不到你的词书和进度。", "There is no account, no advertising and no analytics. The author can't see your books or progress."))
                HelpItem(T("存在哪里", "Where it is kept"),
                T("词书和进度存在这台设备上。打开自动备份后，也会存进你选的文件夹，比如你自己的 iCloud 云盘。", "Your books and progress are on this device. With automatic backup on, they are also saved in the folder you choose, such as your own iCloud Drive."))
            }
            Section {
                HelpItem(T("查例句和释义", "Examples and definitions"),
                T("把单词发给维基词典（Wiktionary）。", "The word is sent to Wiktionary."))
                HelpItem(T("下载词书", "Downloading word books"),
                T("从放在 GitHub 上的官网下载，不发出你的内容。", "They come from our website on GitHub. Nothing of yours is sent."))
                HelpItem(T("AI 查词", "AI look-up"),
                T("默认关闭。填了自己的密钥并同意后，才会把单词、词书上的意思和密钥发给你选的服务。", "Off by default. Only after you enter your own key and agree are the word, its meaning in the book and the key sent to the service you chose."))
            } header: {
                Text(T("什么时候联网", "When the app goes online"))
            } footer: {
                Text(T("和访问任何网站一样，对方能看到你的 IP 地址，怎样处理以他们的隐私政策为准。", "As with any website, these services see your IP address and handle it under their own privacy policies.")).foregroundStyle(Theme.sub)
            }
            Section {
                HelpItem(T("怎样删除", "How to delete it"),
                T("删掉应用，这台设备上的词书和进度就没了；备份在你选的文件夹里，要自己删。AI 查词的密钥，在「设置 → 查词」里删。", "Deleting the app removes the books and progress on this device. Backups stay in the folder you chose until you delete them. Remove the AI key in Settings → Word look-up."))
                Link(T("在网页上看全文", "Read it on the website"), destination: URL(string: "https://jiangkun9871.github.io/BrushUp/" + (Lang.en ? "en/" : "") + "privacy.html")!)
                    .foregroundStyle(Theme.hl)
            }
        }
    }
}

/// How it works: gestures, memory rules, format for imported books
struct HelpPage: View {
    var body: some View {
        SettingsPage(title: T("使用说明", "How it works")) {
            Section {
                if !MAC {
                    HelpTopic(T("手势", "Gestures")) {
                        HelpItem(T("正面", "Front of the card"),
                        T("左滑是「认识」，点一下卡片是「不认识」。", "Swipe left for Know. Tap the card for Don't know."))
                        HelpItem(T("背面", "Back of the card"),
                        T("左滑到下一个词。其实没记对，就点一下卡片标成「记错了」，再点一下改回来。", "Swipe left for the next word. If you were wrong, tap the card to mark it Wrong; tap again to undo."))
                        HelpItem(T("右滑退一步", "Swipe right to step back"),
                        T("在背面会收起答案，回到正面重选；在正面会回到上一个词，上次的选择还在。", "On the back, it hides the answer so you can choose again. On the front, it returns to the previous word with your choice kept."))
                    }
                } else {
                    HelpTopic(T("键盘", "Keyboard")) {
                        HelpItem("→", T("正面是「认识」，背面是「下一个」。", "Know on the front, Next on the back."))
                        HelpItem(T("空格", "Space"), T("正面是「不认识」，背面是「记错了」，再按一下改回来。", "Don't know on the front. On the back it marks the answer Wrong; press again to undo."))
                        HelpItem("←", T("退一步。", "Step back."))
                        HelpItem(T("拼写页", "Spelling page"), T("直接打字母，Tab 看答案，空格发音，→ 跳过。开着中文输入法也能打。", "Type the letters. Tab shows the answer, Space plays the word, → skips."))
                        HelpItem("R / X / Esc", T("发音 / 划掉 / 先不背了。⌘1 到 ⌘7 切换左边的页面。", "Listen / cross off / close. ⌘1 to ⌘7 switch pages."))
                    }
                }
                HelpTopic(T("听音认词", "By ear")) {
                    HelpItem(T("怎么打开", "Turning it on"),
                    T("复习、重点背的时候\(MAC ? "点左上角的耳朵按钮" : "点右上角的 ⋯")，或者在「背诵」设置里打开。学新词时没有：没见过的词听不出来。", "Tap \(MAC ? "the ear button at the top left" : "⋯ at the top right") while reviewing or in focus practice, or use the Study settings. It isn't there for new words."))
                    HelpItem(T("怎么背", "How it works"),
                    T("正面先读单词，再读一遍例句，都不显示文字。听出来就按「认识」，翻面核对；听不出来就先看单词，再选认识不认识。", "The front plays the word, then an example sentence, with no text. If you got it, choose Know and check the back. If not, look at the word first, then choose."))
                    HelpItem(T("听不出来会怎样", "If you miss it"),
                    T("看了单词认识的，等级照常升，过几张再听一次。听成了别的词，标「听错了」，降一级，当天再来一次。", "If you know it once you see it, the level still moves up and you hear it again soon. If you misheard it, mark it Misheard: it drops one level and returns the same day."))
                }
                HelpTopic(T("拼写", "Spelling")) {
                    HelpItem(T("怎么打开", "Turning it on"),
                    T("背的时候\(MAC ? "点左上角的键盘按钮" : "点右上角的 ⋯")，或者在「背诵」设置里打开。学新词、复习、重点背分开记，手机和 Mac 也分开记。", "Tap \(MAC ? "the keyboard button at the top left" : "⋯ at the top right") while studying, or use the Study settings. New words, reviews and focus practice are separate, and so are your phone and Mac."))
                    HelpItem(T("什么时候拼", "When it comes up"),
                    T("过关的词攒够一组（默认 10 个）再一起拼，不会刚看完答案就让你照抄。一轮背完时，剩下不够一组的也会拼。空格和连字符不用打。", "Words you pass are collected and spelled 10 at a time, so you aren't just copying what you saw. Any left over are spelled when the round ends. Spaces and hyphens are filled in for you."))
                    HelpItem(T("拼错了", "If you slip"),
                    T("记忆等级不降：会认和会拼是两回事。但这个词会在这组最后再考一次，隔天再混进新的一组。", "The level stays: knowing a word and spelling it are different skills. The word returns at the end of the group and joins a new group another day."))
                    HelpItem(T("什么时候不用再拼", "When a word is done"),
                    T("在两个不同的日子一次拼对，这个词以后就不再考拼写。", "Spell it right first time on two different days and it won't be tested again."))
                }
                HelpTopic(T("辨析本", "Compare words")) {
                    HelpItem(T("词义", "Notebook"),
                    T("想细看的词，点单词旁边的书本图标就收进来，词库和难词本里也能点。点开单词，它的全部意思、例句、形近音近的词、意近词的区别都在里面。再点一下书本移出，不影响复习。", "Tap the book next to a word to keep it here; it's in the word list and the hard words too. Tap the word to open it: all its meanings, the example, look-alikes and differences are there to read. Tap the book again to take it out. Reviews aren't affected."))
                    HelpItem(T("形近音近", "Alike"),
                    T("拼写和音标一起比，整体像的就放在一组，比如 vest 和 vase，confine、confirm 和 conform。音标还没查到的词先只比拼写。", "Spelling and phonetics are compared together, so words that are alike as a whole share a group: vest and vase, or confine, confirm and conform. Until a word's phonetics have been looked up, its spelling decides."))
                    HelpItem(T("自动收起", "Put away"),
                    T("4 级以上、已掌握和划掉的词会自己离开；一组里都熟了，整组收起来。忘了、练的时候选错了，或者进了难词本，就自动回来。灰色的是熟词，只留一两个最像的作对照。搜索能找到全部。词义本里自己加的词不受影响。", "Words at level 4 and above, mastered or crossed off leave by themselves, and a group goes once you know all of it. They return when you forget them, pick them wrong or they join the hard words. Grey words are ones you know: only the closest one or two stay, to compare with. Search still finds everything. Words you added to the notebook stay put."))
                    HelpItem(T("意近词", "Meanings"),
                    T("只看主要意思：两个词的第一个意思相同、词性也一样才算，后面少用的意思不算。", "Only main meanings count: two words are listed together when their first senses match in the same part of speech. Rarer senses are left out."))
                    HelpItem(T("常混的", "Yours"),
                    T("背的时候忘过、练的时候选错过的词，和容易跟它混的放在一起，最该看的在前。练对了会慢慢往后排。", "Words you've forgotten or mixed up, next to the ones they get mixed up with, worst first. They move down as you get them right."))
                    HelpItem(T("练一练", "Practise"),
                    T("十道题：看意思，从容易混的词里挑出对的；意近词看用法区别来挑。不影响记忆等级。", "Ten questions: pick the right word among look-alikes from its meaning, or among near-synonyms from how it's used. Levels aren't affected."))
                }
                HelpTopic(T("记忆规则", "Review rules")) {
                    HelpItem(T("升级", "Moving up"),
                    T("一共 7 级，卡片上方的圆点亮几个就是几级。当天第一次答「认识」升一级，各级之间隔 1、2、4、7、15、30、60 天。第 7 级再认对一次就算掌握。", "There are 7 levels; the dots at the top of the card show the current one. Knowing a word on your first answer of the day moves it up one. The gaps are 1, 2, 4, 7, 15, 30 and 60 days. One more correct answer at level 7 masters it."))
                    HelpItem(T("忘了", "Forgetting"),
                    T("「不认识」和「记错了」都回到第 1 级。当天过几张卡片会再出现，要再认对 2 次才过。", "Don't know and Wrong both send a word back to level 1. It returns a few cards later and needs 2 more correct answers that day."))
                    HelpItem(T("先后", "Order"),
                    T("复习时最容易忘的先出：等级低、拖得久、常忘的在前，背不完时剩下的是最稳的。", "Reviews start with the words you're most likely to forget, so anything left over is the safest."))
                    HelpItem(T("错开高峰", "Spreading out"),
                    T("间隔 4 天以上的词，会在前后几天里挑词最少的那天，免得同一天学的词又挤在同一天。", "Words with gaps of 4 days or more move a day or a few to a lighter day, so words learned together don't all return together."))
                    HelpItem(T("新词", "New words"),
                    T("第一次就认识，也要再认对 1 次才过，然后从第 2 级开始。", "Even if you know one at first sight, it needs 1 more correct answer. It then starts at level 2."))
                }
                HelpTopic(T("打卡", "Check-in")) {
                    HelpItem(T("怎样算打卡", "What counts"),
                    T("当天的复习和新词都背完，自动打卡（设了复习上限，背完上限就算）。背了没背完的不算。点首页的「连续打卡」看日历。", "Finish the day's reviews (up to your daily limit) and new words and you're checked in automatically. Partly done days don't count. Tap Day streak on Home to see the calendar."))
                    HelpItem(T("补签卡", "Cover cards"),
                    T("每连续打卡 7 天攒 1 张，最多存 \(CHECK_CARDS) 张。漏了一天会自动用掉一张，连续天数不断。", "Every 7 days in a row earns one, up to \(CHECK_CARDS). Miss a day and one is used automatically, so your streak holds."))
                }
                HelpTopic(T("导入词书", "Importing a word book")) {
                    HelpItem(T("现成的词书", "Ready-made books"),
                    T("「词书 → 下载词书」里有中考到 GRE 的词书，带中文释义，下载后就能背。", "Word books → Download word books has lists for exams from Zhongkao to GRE, with Chinese meanings."))
                    HelpItem(T("格式", "Formats"),
                    T("支持 Excel（.xlsx）、CSV 和 TXT。单词单独一列，最好第一行写「单词」「释义」「单元」这样的表头，没有也能认。", "Excel (.xlsx), CSV and TXT. Put the words in their own column, ideally under headers such as Word, Meaning and Unit; files without headers work too."))
                    HelpItem(T("没有释义的词", "Words without a meaning"),
                    T("会联网从维基词典（Wiktionary）查英文释义。", "They get an English definition from Wiktionary."))
                    HelpItem(T("微信里收到的文件", "Files from WeChat"),
                    T("先「用其他应用打开 → 存储到文件」，再来导入。", "Choose Open in Another App → Save to Files first, then import."))
                }
                HelpTopic(T("来源", "Sources")) {
                    HelpItem(T("示例词书", "Sample book"),
                    T("释义和例句是为这个应用写的。", "Its meanings and examples were written for this app."))
                    HelpItem(T("下载的词书", "Downloaded books"),
                    T("整理自开源词库 ECDICT（MIT 许可），不是考试机构的官方词表。", "Adapted from the open-source ECDICT (MIT License). They are not official exam lists."))
                    HelpItem(T("联网查到的例句和释义", "Examples and definitions found online"),
                    T("来自维基词典（Wiktionary），按 CC BY-SA 4.0 使用。", "From Wiktionary, used under CC BY-SA 4.0."))
                }
            }
        }
    }
}

/// One topic in How it works: a page about just that
struct HelpTopic<C: View>: View {
    let title: String
    @ViewBuilder let content: () -> C
    init(_ title: String, @ViewBuilder content: @escaping () -> C) {
        self.title = title
        self.content = content
    }
    var body: some View {
        NavigationLink {
            SettingsPage(title: title) { Section { content() } }
        } label: {
            Text(title).foregroundStyle(Theme.ink)
        }
    }
}
