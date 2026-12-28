import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var confirmReset = false
    @State private var msg: String? = nil
    @State private var showImporter = false
    /// One file picker, used in three ways
    private enum Pick { case book, backupFolder, backupFile }
    @State private var pick = Pick.book
    @State private var restoring: BackupFile? = nil
    @State private var reading = false
    @State private var pending: ImportedBook? = nil
    @State private var deleting: BookMeta? = nil
    @State private var renaming: BookMeta? = nil
    @State private var renameText = ""

    var body: some View {
        let set = store.data.settings
        NavigationStack {
            ScrollView {
                // A single-level menu: the current book on top, the rest grouped by purpose; the options are one level down
                VStack(spacing: 16) {
                    BookCard { booksPage }
                    MenuCard {
                        MenuRow(icon: "rectangle.stack", title: T("背诵", "Study"),
                                value: T("每天 \(set.daily) 个新词", "\(set.daily) new a day")) { StudySettingsPage() }
                        ExplainMenu()
                        if !MAC {
                            MenuRow(icon: "bell", title: T("提醒", "Reminders"), value: RemindPage.value(set)) { RemindPage() }
                        }
                        MenuRow(icon: "globe", title: T("语言", "Language"), value: set.lang == "en" ? "English" : "中文", last: true) { LanguagePage() }
                    }
                    MenuCard {
                        BackupMenu {
                            SettingsPage(title: T("备份和同步", "Backup and sync")) {
                                BackupSection(store: store,
                                              onFolder: { pick = .backupFolder; showImporter = true },
                                              onFile: { pick = .backupFile; showImporter = true })
                            }
                        }
                        MenuRow(icon: "arrow.counterclockwise", title: T("清空记录", "Reset"), last: true) { dataPage }
                    }
                    MenuCard {
                        MenuRow(icon: "questionmark.circle", title: T("使用说明", "How it works")) { HelpPage() }
                        MenuRow(icon: "hand.raised", title: T("隐私政策", "Privacy policy"), last: true) { PrivacyPage() }
                    }
                    VStack(spacing: 5) {
                        VersionLine()
                        SignatureLine()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .background(Theme.paper)
            .bottomBar()
            .rootBar(T("设置", "Settings"), width: 760)
        }
        // These dialogs hang on the outermost level so inner pages can trigger them too
            .confirmationDialog(T("清空背诵记录？", "Reset study progress?"), isPresented: $confirmReset, titleVisibility: .visible) {
                Button(T("清空", "Reset"), role: .destructive) {
                    store.resetProgress()
                    Reminder.reschedule(store)
                }
            } message: {
                Text(T("所有词的复习等级和日程会清空，划掉的熟词和筛词结果保留。", "All review levels and schedules will be cleared. Crossed-off words and sifting results are kept."))
            }
            .alert(msg ?? "", isPresented: Binding(get: { msg != nil }, set: { if !$0 { msg = nil } })) {
                Button(T("好", "OK")) { msg = nil }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: pickTypes) { result in
                switch result {
                case .success(let url): picked(url)
                case .failure(let e): msg = e.localizedDescription
                }
            }
            .confirmationDialog(T("恢复这份备份？", "Restore this backup?"),
                                isPresented: Binding(get: { restoring != nil }, set: { if !$0 { restoring = nil } }),
                                titleVisibility: .visible, presenting: restoring) { b in
                Button(T("恢复", "Restore"), role: .destructive) {
                    BackupCenter.shared.adopt(b)
                    store.restore(b)
                    Reminder.reschedule(store)
                    BackupCenter.shared.run(store, force: true)
                    restoring = nil
                    msg = T("恢复好了，进度回到了 \(b.when) 的样子。", "Restored. Your progress is back to how it was on \(b.when).")
                }
                Button(T("不恢复", "Don't restore"), role: .cancel) { restoring = nil }
            } message: { b in
                Text(T("\(b.when) 备份的，\(b.books.count) 本词书，\(b.studied) 个词有记录。现在 App 里的词书和进度会全部换成备份里的。",
                       "Backed up \(b.when): \(b.books.count) word book(s), \(b.studied) words with history. Everything now in the app will be replaced."))
            }
            .sheet(item: $pending) { b in
                ImportPreview(book: b) { name in
                    pending = nil
                    store.addBook(name: name, chapters: b.chapters, id: b.shelfID)
                    Reminder.reschedule(store)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        msg = T("已经换成「\(name)」。先去「词库 → 筛词」把认识的词划掉，留下的再背。",
                                "Switched to “\(name)”. Go to Words → Sift first to cross off the words you already know.")
                    }
                }
            }
            .confirmationDialog(T("删除这本词书？", "Delete this word book?"),
                                isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                                titleVisibility: .visible, presenting: deleting) { b in
                Button(T("删除「\(store.displayName(b))」", "Delete “\(store.displayName(b))”"), role: .destructive) {
                    store.deleteBook(b.id)
                    Reminder.reschedule(store)
                    deleting = nil
                }
            } message: { _ in
                Text(T("这本书的词表、筛词和背诵记录都会删掉，删了找不回来。", "Its word list, sifting and review history will be deleted. This can't be undone."))
            }
            .alert(T("改书名", "Rename book"), isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField(T("书名", "Name"), text: $renameText)
                Button(T("保存", "Save")) {
                    if let b = renaming { store.renameBook(b.id, renameText) }
                    renaming = nil
                }
                Button(T("取消", "Cancel"), role: .cancel) { renaming = nil }
            }
    }

    /// Resetting records
    var dataPage: some View {
        SettingsPage(title: T("清空记录", "Reset")) {
            Section {
                Button(T("清空背诵记录", "Reset study progress"), role: .destructive) { confirmReset = true }
                    .foregroundStyle(Theme.red)
            } footer: {
                Text(T("复习等级和日程都清空，划掉的熟词和筛词结果保留。", "Clears review levels and schedules. Crossed-off words and sifting results are kept."))
                    .foregroundStyle(Theme.sub)
            }
        }
    }

    /// The shelf: tap a book to switch, swipe left to rename or delete, import new ones below
    var booksPage: some View {
        SettingsPage(title: T("词书", "Word books")) { booksSection }
    }

    var booksSection: some View {
        Section {
            ForEach(store.shelf.books) { b in
                Button {
                    guard b.id != store.shelf.active else { return }
                    store.switchBook(b.id)
                    Reminder.reschedule(store)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(store.displayName(b)).foregroundStyle(Theme.ink)
                            Text(T("\(grouped(b.count)) 个词", "\(grouped(b.count)) words"))
                                .font(.caption)
                                .foregroundStyle(Theme.sub)
                                .monospacedDigit()
                        }
                        Spacer()
                        if b.id == store.shelf.active {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(b.id == store.shelf.active ? .isSelected : [])
                .swipeActions(edge: .trailing) {
                    if b.id != BUILTIN_BOOK {
                        Button(T("删除", "Delete")) { deleting = b }
                            .tint(Theme.red)
                    }
                    Button(T("改名", "Rename")) {
                        renameText = store.displayName(b)
                        renaming = b
                    }
                    .tint(Theme.sub)
                }
            }
            NavigationLink { BookShopPage { pending = $0 } } label: {
                Label(T("下载词书", "Download word books"), systemImage: "arrow.down.circle")
            }
            Button {
                pick = .book
                showImporter = true
            } label: {
                HStack {
                    Label(T("导入 Excel 词书", "Import a word book (Excel)"), systemImage: "square.and.arrow.down")
                    Spacer()
                    if reading { ProgressView() }
                }
            }
            .disabled(reading)
        } footer: {
            Text(T("点一本就换过去，进度分开记。左滑可以改名或删除。", "Tap a book to switch; each keeps its own progress. Swipe left to rename or delete."))
                .foregroundStyle(Theme.sub)
        }
    }

    private var pickTypes: [UTType] {
        switch pick {
        case .book: return BookImport.types
        case .backupFolder: return [UTType.folder]
        case .backupFile: return [UTType.json]
        }
    }

    private func picked(_ url: URL) {
        switch pick {
        case .book: readBook(url)
        case .backupFolder:
            BackupCenter.shared.choose(url, store: store, found: { restoring = $0 }, failed: { msg = $0 })
        case .backupFile:
            BackupCenter.shared.read(url) { r in
                switch r {
                case .success(let b): restoring = b
                case .failure(let e): msg = e.localizedDescription
                }
            }
        }
    }

    /// Read files in the background so big sheets don't freeze the interface
    func readBook(_ url: URL) {
        reading = true
        DispatchQueue.global(qos: .userInitiated).async {
            let r = Result { try BookImport.load(url) }
            DispatchQueue.main.async {
                reading = false
                switch r {
                case .success(let b): pending = b
                case .failure(let e): msg = e.localizedDescription
                }
            }
        }
    }
}

/// A look before importing: the name can be changed, and a few words are shown to check the sheet was read correctly
struct ImportPreview: View {
    let book: ImportedBook
    let onAdd: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section(T("书名", "Name")) {
                    TextField(T("书名", "Name"), text: $name)
                }
                Section {
                    LabeledContent(T("单词", "Words"), value: "\(book.wordCount)")
                    LabeledContent(T("章节", "Units"), value: "\(book.chapters.count)")
                    LabeledContent(T("有释义", "With meanings"), value: "\(book.meaningCount)")
                } footer: {
                    if book.meaningCount < book.wordCount {
                        Text(T("没有释义的词，筛词和背的时候会联网从维基词典查英文释义。", "Words without a meaning get an English definition from Wiktionary when you sift or study them.")).foregroundStyle(Theme.sub)
                    }
                }
                Section(T("先看几个，确认没读错", "Check that it was read correctly")) {
                    ForEach(Array(book.chapters.prefix(3).enumerated()), id: \.offset) { _, ch in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(displayChapter(ch.name))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.sub)
                            ForEach(Array(ch.items.prefix(3).enumerated()), id: \.offset) { _, it in
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(it.first ?? "").font(.system(size: 18 * ZOOM, design: .serif))
                                    Spacer(minLength: 8)
                                    Text(it.count > 1 ? Meaning.clean(it[1]) : "")
                                        .font(Theme.zh(14))
                                        .foregroundStyle(Theme.sub)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    if book.chapters.count > 3 {
                        Text(T("……一共 \(book.chapters.count) 章", "… \(book.chapters.count) units in all"))
                            .font(.footnote)
                            .foregroundStyle(Theme.sub)
                    }
                }
                Section {
                    Button { onAdd(finalName) } label: {
                        Text(T("加到书架，换成这本", "Add and switch to this book")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PrimaryButton())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.paper)
            .flatBar(T("导入词书", "Import word book"), cancel: true)
            .onAppear { if name.isEmpty { name = book.name } }
        }
    }

    var finalName: String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? book.name : n
    }
}
