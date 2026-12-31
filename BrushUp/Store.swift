import Foundation
import SwiftUI

struct WordItem: Identifiable, Hashable {
    let k: String
    let w: String
    let m: String
    let p: String
    let c: Int
    var id: String { k }
}

/// A word on the hard list
struct HardInfo: Identifiable {
    let item: WordItem
    let score: Int
    let lapses: Int
    let reps: Int
    let slow: Int       // times slow
    let pass: Int       // days in a row recognised at first sight in focus practice
    let pinned: Bool    // added by hand
    let lastFocus: Int  // last day practised (focus practice, or the day's first answer in a normal review)
    let passedToday: Bool   // recognised at first sight today, one day passed
    let inReview: Bool  // due today and not reviewed yet: it will come up in reviews, so focus practice skips it
    var doneToday: Bool { lastFocus == Day.today }
    /// Still to do in focus practice today
    var todo: Bool { !doneToday && !inReview }
    var id: String { item.k }
}

struct WordGroup {
    let name: String
    let items: [WordItem]
}

struct GroupStats {
    var n = 0, known = 0, master = 0, learn = 0, neu = 0, un = 0, scr = 0
}

/// Most make-up cards that can be kept
let CHECK_CARDS = 2

/// Check-in log
struct CheckLog {
    var done = Set<Int>()       // checked in
    var patched = Set<Int>()    // missed, covered by a make-up card
    var part = Set<Int>()       // studied but not finished
    var streak = 0
    var longest = 0
    var cards = 0
    var earned = false          // earned a make-up card today
    var first = Day.today       // first day with a record
    var runs = [Int: Int]()     // how long the streak was on each checked-in day

    func state(_ d: Int) -> String {
        if done.contains(d) { return T("已打卡 ✓", "Checked in ✓") }
        if patched.contains(d) { return T("补签", "Covered") }
        if part.contains(d) { return T("没背完", "Not finished") }
        return ""
    }
}

struct ForecastDay: Identifiable {
    let day: Int
    let rev: Int
    let new: Int
    var held = 0        // over the daily limit, moved to the next day
    var id: Int { day }
    var date: Date { Day.localDate(day: day, minutes: 12 * 60) ?? Date() }
}

struct Counts {
    var known = 0, master = 0, learn = 0, neu = 0, un = 0, due = 0, total = 0
    var again = 0       // of those due, already answered today but not passed yet
    var fc = [Int](repeating: 0, count: 8)
    var lv = [Int](repeating: 0, count: MAX_LV + 1)   // levels of the words being learned (1…7)
}

final class Store: ObservableObject {
    @Published var data = AppData() {
        didSet {
            Lang.en = data.settings.lang == "en"
            dataRev &+= 1
        }
    }
    /// What changed and when, used for sync
    private var marks = Marks()
    /// Goes up by one with every change. Results computed over thousands of words are cached by it, so nothing is recomputed while the data stays the same
    private var dataRev = 0
    /// The study days of the books not open now, for the check-in calendar
    private var others: [String: BookDays] = [:] { didSet { if others != oldValue { othersRev += 1 } } }
    private var othersRev = 0
    /// For automatic backup: whether the data has changed
    var changeStamp: Int { dataRev }
    private var memoKey = ""
    private var memo: [String: Any] = [:]
    func remember<V>(_ name: String, _ make: () -> V) -> V {
        let key = "\(dataRev)-\(indexVersion)-\(othersRev)-\(Day.today)"
        if key != memoKey { memoKey = key; memo = [:] }
        if let v = memo[name] as? V { return v }
        let v = make()
        memo[name] = v
        return v
    }
    /// The shelf: which books there are and which one is current
    @Published private(set) var shelf = Shelf()
    /// Tells the study page to drop its queue when the book changes
    var onBookSwitch: (() -> Void)?

    private(set) var chapterItems: [[WordItem]] = []
    private(set) var byKey: [String: WordItem] = [:]
    private(set) var keys: [String] = []
    private var indexVersion = 0
    /// Goes up by one whenever the book index is rebuilt (switching, importing); used by the look-alike and near-synonym caches
    var indexStamp: Int { indexVersion }
    private var groupCache: (sig: String, groups: [WordGroup])? = nil
    private var saveWork: DispatchWorkItem?
    /// Saving runs on a background queue (encoding a few hundred KB of JSON on the main thread would drop frames while a card is moving)
    private static let io = DispatchQueue(label: "brushup.save", qos: .utility)
    /// While studying, examples and phonetics for the next few cards wait here and are added when the card changes,
    /// so a network result can't arrive mid-animation and redraw the whole page
    private var pendingExtras: [String: [String]] = [:]
    /// Set by the study page: whether this word isn't up yet (if so, hold its examples)
    var holdExtra: ((String) -> Bool)?

    static var dir: URL {
        var d = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // On the Mac this folder is shared by all apps, so use a subfolder of its own
        d.appendPathComponent(Bundle.main.bundleIdentifier ?? "BrushUp", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// The sample book is saved in sample.json; each imported book gets its own book-xxxx.json
    static func bookURL(_ id: String) -> URL {
        dir.appendingPathComponent(id == BUILTIN_BOOK ? "sample.json" : "book-\(id).json")
    }

    static var shelfURL: URL { dir.appendingPathComponent("shelf.json") }

    static func loadBook(_ id: String) -> AppData? {
        guard let raw = try? Data(contentsOf: bookURL(id)),
              let d = try? JSONDecoder().decode(AppData.self, from: raw),
              !d.chapters.isEmpty else { return nil }
        return d
    }

    init() {
        var sh = Shelf()
        if let raw = try? Data(contentsOf: Store.shelfURL), let x = try? JSONDecoder().decode(Shelf.self, from: raw) {
            sh = x
        }
        if !sh.books.contains(where: { $0.id == BUILTIN_BOOK }) {
            sh.books.insert(BookMeta(id: BUILTIN_BOOK, name: BUILTIN_NAME, count: 0), at: 0)
        }
        if !sh.books.contains(where: { $0.id == sh.active }) { sh.active = BUILTIN_BOOK }
        var loaded = Store.loadBook(sh.active)
        if loaded == nil && sh.active != BUILTIN_BOOK {
            sh.active = BUILTIN_BOOK
            loaded = Store.loadBook(BUILTIN_BOOK)
        }
        shelf = sh
        if let d = loaded {
            data = d
        } else {
            data.chapters = Store.bundledChapters()
        }
        data.prog = data.prog.compactMapValues { $0.count >= 6 ? Array($0.prefix(6)) : nil }
        Lang.en = data.settings.lang == "en"
        marks = Marks(data)
        rebuild()
        rollDay()
        saveShelf()
        pruneExamples()
        readOthers()
    }

    /// Reads the study days of the other books, off the main thread
    private func readOthers() {
        let ids = shelf.books.map(\.id).filter { $0 != shelf.active }
        guard !ids.isEmpty else { return }
        Store.io.async {
            let found = ids.compactMap { id in Store.days(id).map { (id, $0) } }
            DispatchQueue.main.async {
                // One that has been open meanwhile is newer than what was read
                let new = self.others.merging(found) { mine, _ in mine }
                guard new != self.others else { return }
                self.objectWillChange.send()
                self.others = new
            }
        }
    }

    private static func days(_ id: String) -> BookDays? {
        (try? Data(contentsOf: bookURL(id))).flatMap { try? JSONDecoder().decode(BookDays.self, from: $0) }
    }

    /// Saved examples that don't contain the word at all (such as act with a sentence containing fact) are cleared and looked up again when the word comes up
    func pruneExamples() {
        var bad: [String] = []
        for (k, ex) in data.extras where ex.count > 1 && !ex[1].isEmpty {
            guard let w = byKey[k]?.w else { continue }
            if formRange(w, in: ex[1]) == nil { bad.append(k) }
        }
        guard !bad.isEmpty else { return }
        mutate { d in
            for k in bad { d.extras[k] = nil }
        }
    }

    static func bundledChapters() -> [Chapter] {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "json"),
              let raw = try? Data(contentsOf: url),
              let chs = try? JSONDecoder().decode([Chapter].self, from: raw) else { return [] }
        return chs
    }

    // MARK: Saving

    func mutate(_ f: (inout AppData) -> Void) {
        let p = pendingExtras
        pendingExtras = [:]
        Store.apply(&data, p, f)
        scheduleSave()
    }

    private static func apply(_ d: inout AppData, _ p: [String: [String]], _ f: (inout AppData) -> Void) {
        for (k, v) in p { d.extras[k] = v }
        f(&d)
    }

    /// Including those not yet added
    func extra(_ k: String) -> [String]? { pendingExtras[k] ?? data.extras[k] }

    /// Adds the examples being held (when the card changes or the study page closes)
    func flushExtras() {
        guard !pendingExtras.isEmpty else { return }
        mutate { _ in }
    }

    func scheduleSave() {
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.saveNow() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: w)
    }

    /// wait = true: return only after writing (going to the background, switching books); otherwise writes in the background, off the main thread
    func saveNow(wait: Bool = false) {
        saveWork?.cancel()
        saveWork = nil
        let url = Store.bookURL(shelf.active)
        let frozen = snapshot()
        let job = {
            if let raw = try? JSONEncoder().encode(frozen) {
                try? raw.write(to: url, options: .atomic)
            }
        }
        if wait { Store.io.sync(execute: job) } else { Store.io.async(execute: job) }
    }

    /// All data of the current book (including held examples and each word's change time), for saving, backup and sync
    func snapshot() -> AppData {
        var snap = data
        for (k, v) in pendingExtras { snap.extras[k] = v }
        marks.stamp(data, now: Int(Date().timeIntervalSince1970))
        marks.put(into: &snap)
        return snap
    }

    /// Merges data from another device. Returns whether anything changed and whether any word's progress did
    func mergeIn(_ files: [BackupFile]) -> MergeResult {
        var out = MergeResult()
        let gone = Set(UserDefaults.standard.stringArray(forKey: "goneBooks") ?? [])
        for f in files {
            guard let dev = f.dev else { continue }
            for b in f.shelf.books {
                guard let o = f.books[b.id] else { continue }
                if b.id == shelf.active {
                    var mine = snapshot()
                    let r = mine.merge(o, from: dev)
                    guard r.any else { continue }
                    pendingExtras = [:]
                    marks = Marks(mine)
                    data = mine
                    if r.words { rebuild() }
                    out.any = true
                    out.prog = out.prog || r.prog
                    scheduleSave()
                } else if shelf.books.contains(where: { $0.id == b.id }) {
                    // Not the current book: merge straight into its file
                    var mine: AppData
                    if let x = Store.loadBook(b.id) {
                        mine = x
                    } else if b.id == BUILTIN_BOOK {
                        mine = AppData()
                        mine.chapters = Store.bundledChapters()
                    } else { continue }
                    if mine.merge(o, from: dev).any, let raw = try? JSONEncoder().encode(mine) {
                        try? raw.write(to: Store.bookURL(b.id), options: .atomic)
                        others[b.id] = BookDays(mine)
                        out.any = true
                    }
                } else if !gone.contains(b.id) {
                    // A book newly imported on the other device
                    var d = AppData()
                    d.chapters = o.chapters
                    d.stats = Stats(day: Day.today, nw: 0, rv: 0)
                    _ = d.merge(o, from: dev)
                    d.settings = data.settings
                    if let raw = try? JSONEncoder().encode(d), (try? raw.write(to: Store.bookURL(b.id), options: .atomic)) != nil {
                        shelf.books.append(b)
                        others[b.id] = BookDays(d)
                        saveShelf()
                        out.any = true
                    }
                }
            }
        }
        if out.any { rollDay() }
        return out
    }

    /// Fills in examples from another device's file. Nothing else changes
    func mergeExtras(_ files: [ExtrasFile]) {
        for f in files {
            for (id, m) in f.books {
                if id == shelf.active {
                    var mine = snapshot()
                    guard mine.mergeExtras(m) else { continue }
                    pendingExtras = [:]
                    marks = Marks(mine)
                    data = mine
                    scheduleSave()
                } else if shelf.books.contains(where: { $0.id == id }), var mine = Store.loadBook(id),
                          mine.mergeExtras(m), let raw = try? JSONEncoder().encode(mine) {
                    try? raw.write(to: Store.bookURL(id), options: .atomic)
                }
            }
        }
    }

    /// Replaces all books and progress with those in a backup
    func restore(_ b: BackupFile) {
        onBookSwitch?()
        saveWork?.cancel()
        saveWork = nil
        pendingExtras = [:]
        Store.io.sync {
            for (id, d) in b.books {
                if let raw = try? JSONEncoder().encode(d) { try? raw.write(to: Store.bookURL(id), options: .atomic) }
            }
        }
        var sh = b.shelf
        sh.books = sh.books.filter { $0.id == BUILTIN_BOOK || b.books[$0.id] != nil }
        if !sh.books.contains(where: { $0.id == BUILTIN_BOOK }) {
            sh.books.insert(BookMeta(id: BUILTIN_BOOK, name: BUILTIN_NAME, count: 0), at: 0)
        }
        if b.books[sh.active] == nil { sh.active = BUILTIN_BOOK }
        var d = b.books[sh.active] ?? AppData()
        if d.chapters.isEmpty { d.chapters = Store.bundledChapters() }
        d.prog = d.prog.compactMapValues { $0.count >= 6 ? Array($0.prefix(6)) : nil }
        shelf = sh
        others = b.books.mapValues { BookDays($0) }
        data = d
        marks = Marks(d)
        rebuild()
        rollDay()
        saveShelf()
        pruneExamples()
        saveNow(wait: true)
    }

    func saveShelf() {
        if let raw = try? JSONEncoder().encode(shelf) {
            try? raw.write(to: Store.shelfURL, options: .atomic)
        }
    }

    // MARK: The shelf

    var isBuiltin: Bool { shelf.active == BUILTIN_BOOK }

    func displayName(_ b: BookMeta) -> String {
        b.id == BUILTIN_BOOK && b.name == BUILTIN_NAME ? T(BUILTIN_NAME, "Sample book") : b.name
    }

    var bookName: String {
        shelf.books.first(where: { $0.id == shelf.active }).map(displayName) ?? ""
    }

    /// Switch books: save this one first, then load the other; settings (new words per day, pronunciation and so on) stay with the user
    func switchBook(_ id: String) {
        guard id != shelf.active, shelf.books.contains(where: { $0.id == id }) else { return }
        saveNow(wait: true)
        pendingExtras = [:]   // These belong to the previous book and have been saved with it
        var d: AppData
        if let x = Store.loadBook(id) {
            d = x
        } else if id == BUILTIN_BOOK {
            d = AppData()
            d.chapters = Store.bundledChapters()
        } else {
            return
        }
        onBookSwitch?()
        others[shelf.active] = BookDays(data)
        d.settings = data.settings
        d.prog = d.prog.compactMapValues { $0.count >= 6 ? Array($0.prefix(6)) : nil }
        shelf.active = id
        data = d
        marks = Marks(d)
        rebuild()
        rollDay()
        saveShelf()
        pruneExamples()
        saveNow()
    }

    /// Puts an imported book on the shelf and switches to it. A downloaded book brings its own id; if it is already there, its progress is kept
    func addBook(name: String, chapters: [Chapter], id given: String? = nil) {
        let id = given ?? String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10)).lowercased()
        if shelf.books.contains(where: { $0.id == id }) { return switchBook(id) }
        var d = AppData()
        d.chapters = chapters
        d.settings = data.settings
        d.stats = Stats(day: Day.today, nw: 0, rv: 0)
        guard let raw = try? JSONEncoder().encode(d), (try? raw.write(to: Store.bookURL(id), options: .atomic)) != nil else { return }
        let n = Set(chapters.flatMap { $0.items.compactMap { $0.first.map(keyOf) } }).count
        shelf.books.append(BookMeta(id: id, name: name, count: n))
        // Deleted before and downloaded again: let it sync once more
        if let gone = UserDefaults.standard.stringArray(forKey: "goneBooks"), gone.contains(id) {
            UserDefaults.standard.set(gone.filter { $0 != id }, forKey: "goneBooks")
        }
        saveShelf()
        switchBook(id)
    }

    func renameBook(_ id: String, _ name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, let i = shelf.books.firstIndex(where: { $0.id == id }) else { return }
        shelf.books[i].name = n
        saveShelf()
    }

    /// The built-in book can't be deleted; deleting the current book switches back to the built-in one first
    func deleteBook(_ id: String) {
        guard id != BUILTIN_BOOK else { return }
        if id == shelf.active { switchBook(BUILTIN_BOOK) }
        guard id != shelf.active else { return }
        // The days checked in with it stay: they go over to the book that is open
        if let old = others[id] ?? Store.days(id) {
            let mine = BookDays(data)
            let more = old.done.subtracting(mine.done)
            if !more.isEmpty { mutate { $0.checks = Set($0.checks).union(more).sorted() } }
        }
        others[id] = nil
        try? FileManager.default.removeItem(at: Store.bookURL(id))
        shelf.books.removeAll { $0.id == id }
        // Remember this, so the book isn't synced back from a device that still has it
        UserDefaults.standard.set((UserDefaults.standard.stringArray(forKey: "goneBooks") ?? []) + [id], forKey: "goneBooks")
        saveShelf()
    }

    // MARK: Hard words

    /// A word's hard-list record, padded to full length
    static func normMark(_ m: [Int]?) -> [Int] {
        var r = m ?? []
        // [days passed in a row, last practice day, difficulty when removed, added by hand, times slow, last slow day, last day passed]
        let def = [0, -1, -1, 0, 0, -1, -1]
        if r.count < def.count { r += def[r.count...] }
        return r
    }

    func hardMark(_ k: String) -> [Int] { Store.normMark(data.hard[k]) }

    /// Difficulty = difficulty on the forgetting curve + times slow × 2
    static func score(_ p: [Int]?, _ m: [Int]) -> Int { hardScore(p) + 2 * m[4] }

    func wordScore(_ k: String) -> Int { Store.score(data.prog[k], hardMark(k)) }

    /// Added by hand, or difficult enough and harder than when it was removed
    func isHard(_ k: String) -> Bool {
        guard byKey[k] != nil else { return false }
        let p = data.prog[k]
        if let p = p, p.count >= 6, p[0] == St.known { return false }
        let m = hardMark(k)
        if m[3] == 1 { return true }
        guard let q = p, q.count >= 6, q[0] == St.learn || q[0] == St.master else { return false }
        let sc = Store.score(q, m)
        return sc >= data.settings.hardMin && (m[2] < 0 || sc > m[2])
    }

    /// The hard list, hardest first
    func hardWords() -> [HardInfo] { remember("hardWords") { makeHardWords() } }

    private func makeHardWords() -> [HardInfo] {
        var out: [HardInfo] = []
        for k in keys where isHard(k) {
            guard let it = byKey[k] else { continue }
            let p = data.prog[k] ?? []
            let m = hardMark(k)
            out.append(HardInfo(item: it, score: Store.score(p, m), lapses: p.count >= 6 ? p[3] : 0, reps: p.count >= 6 ? p[4] : 0,
                                slow: m[4], pass: m[0], pinned: m[3] == 1, lastFocus: m[1], passedToday: m[6] == Day.today, inReview: dueNow(k)))
        }
        return out.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            if a.lapses != b.lapses { return a.lapses > b.lapses }
            return a.item.k < b.item.k
        }
    }

    var hardCount: Int { hardWords().count }

    /// Words due today and not reviewed yet
    func dueNow(_ k: String) -> Bool {
        guard let p = data.prog[k], p.count >= 6 else { return false }
        return p[0] == St.learn && p[2] <= Day.today
    }

    /// Words still to do in focus practice today: not answered today, and not already in today's reviews (they come up there, no need to do them twice)
    var hardTodo: Int { hardWords().reduce(0) { $0 + ($1.todo ? 1 : 0) } }
    /// Hard words waiting in today's reviews
    var hardInReview: Int { hardWords().reduce(0) { $0 + (!$1.doneToday && $1.inReview ? 1 : 0) } }

    /// Hard words that need just one more day to leave the list
    var hardAlmost: Int { keys.reduce(0) { $0 + (isHard($1) && hardMark($1)[0] == HARD_PASS - 1 ? 1 : 0) } }

    /// Add to or remove from the hard list by hand; removing records the difficulty at that time, so the word returns only after more lapses or slow answers
    func setHard(_ k: String, _ on: Bool) {
        mutate { d in
            var m = Store.normMark(d.hard[k])
            if on {
                m[3] = 1
                m[2] = -1
            } else {
                m[3] = 0
                m[2] = Store.score(d.prog[k], m)
                m[0] = 0
            }
            d.hard[k] = m
        }
    }

    // MARK: Meaning notebook

    func inNotebook(_ k: String) -> Bool { (data.notebook[k] ?? 0) > 0 }

    func setNotebook(_ k: String, _ on: Bool) {
        let now = Int(Date().timeIntervalSince1970)
        mutate { $0.notebook[k] = on ? now : -now }
    }

    /// Newest first
    func notebookWords() -> [WordItem] {
        remember("notebook") {
            data.notebook.filter { $0.value > 0 }.sorted { ($0.value, $1.key) > ($1.value, $0.key) }.compactMap { byKey[$0.key] }
        }
    }

    func explained(_ k: String) -> String? {
        guard let t = data.notes[k]?.first, !t.isEmpty else { return nil }
        return t
    }

    /// Words in the notebook without an explanation, in the order they were added
    func unexplained() -> [String] { notebookWords().reversed().map(\.k).filter { explained($0) == nil } }

    func setExplained(_ k: String, _ text: String) {
        mutate { $0.notes[k] = [text, String(Int(Date().timeIntervalSince1970))] }
    }

    /// Slow in a review: recorded once a day at most
    func recordSlow(_ k: String) {
        let t = Day.today
        mutate { d in
            var m = Store.normMark(d.hard[k])
            guard m[5] != t else { return }
            m[4] += 1
            m[5] = t
            d.hard[k] = m
        }
    }

    /// The day's result for a word on the hard list (first answer in focus practice, or the day's first answer in a normal review):
    /// recognised at first sight (and not slowly) on HARD_PASS different days, it leaves the list; returns whether it did.
    /// However many times it is right in one day, that counts as one day; right but slow: doesn't count, doesn't reset; not recognised: start over
    @discardableResult
    func recordHardDay(_ k: String, _ ok: Bool, slow: Bool = false) -> Bool {
        let t = Day.today
        var passed = false
        mutate { d in
            var m = Store.normMark(d.hard[k])
            if ok && !slow {
                if m[1] != t {
                    m[0] += 1
                    m[6] = t
                }
            } else if !ok {
                m[0] = 0
            }
            m[1] = t
            if m[0] >= HARD_PASS {
                m[0] = 0
                m[2] = Store.score(d.prog[k], m)
                m[3] = 0
                passed = true
            }
            d.hard[k] = m
        }
        return passed
    }

    // MARK: Spelling and comparing (recorded apart from the memory level)

    func skill(_ k: String) -> [Int] {
        AppData.padSkill(data.skill[k])
    }

    /// Listening result: recognised by ear or not (known only after seeing it, or heard as another word)
    func recordEar(_ k: String, _ ok: Bool) {
        var m = skill(k)
        let t = Day.today
        if ok { if m[7] != t { m[6] += 1 } } else { m[6] = 0; m[8] += 1 }
        m[7] = t
        mutate { d in
            d.skill[k] = m
            d.stats.en += 1
            if ok { d.stats.eo += 1 }
        }
    }

    /// Whether the word still needs spelling: not spelled today, and not yet right first time on SPELL_PASS different days
    func needsSpell(_ k: String) -> Bool {
        guard let w = byKey[k]?.w, SpellTarget(w).slots.count > 1 else { return false }
        let m = skill(k)
        return m[1] != Day.today && m[0] < SPELL_PASS
    }

    /// Words misspelled on earlier days and not retested: mixed into today's group
    func owedSpell(_ n: Int, not: Set<String>) -> [String] {
        let t = Day.today
        return data.skill
            .filter { k, m in m.count >= 6 && m[0] == 0 && m[2] > 0 && m[1] < t && !not.contains(k) && byKey[k] != nil && data.prog[k]?.first != St.known }
            .sorted { ($0.value[1], $0.key) < ($1.value[1], $1.key) }
            .prefix(n).map(\.key)
    }

    /// Result of the first attempt within a group. Misspelled: start over and test again next time; the memory level is untouched
    func recordSpell(_ k: String, _ ok: Bool) {
        var m = skill(k)
        if ok { m[0] += 1 } else { m[0] = 0; m[2] += 1 }
        m[1] = Day.today
        mutate { $0.skill[k] = m }
    }

    /// Result of a comparing quiz
    func recordMix(_ k: String, _ ok: Bool) {
        var m = skill(k)
        let t = Day.today
        if ok { if m[4] != t { m[3] += 1 } } else { m[3] = 0; m[5] += 1 }
        m[4] = t
        mutate { $0.skill[k] = m }
    }

    /// Whether the word still belongs in the compare book: not once it is crossed off, mastered or solid.
    /// It comes back by itself when forgotten, picked wrong in the last quiz, or on the hard list
    func needsCompare(_ k: String) -> Bool {
        guard let p = data.prog[k], p.count >= 6 else { return true }
        if p[0] == St.known { return false }
        if p[0] != St.master && p[1] < SOLID_LV { return true }
        let m = skill(k)
        return m[5] > 0 && m[3] == 0 || isHard(k)
    }

    /// How easily the word gets mixed up: higher when often forgotten, on the hard list or picked wrong in quizzes; right answers lower it; crossed-off words don't count
    func trouble(_ k: String) -> Int {
        guard let p = data.prog[k], p.count >= 6, p[0] != St.known else { return 0 }
        let m = skill(k)
        return min(4, p[3]) + (isHard(k) ? 2 : 0) + min(3, m[5]) * 3 - m[3] * 4
    }

    /// Use the book's meaning if there is one, otherwise the one looked up online
    func shownMeaning(_ it: WordItem) -> String {
        if !it.m.isEmpty { return it.m }
        guard let ex = data.extras[it.k] else { return "" }
        if ex.count > 3, !ex[3].isEmpty { return ex[3] }
        guard ex.count > 5 else { return "" }
        return ex[5].split(separator: "\n").prefix(3)
            .map { $0.replacingOccurrences(of: "\t", with: " ").trimmingCharacters(in: .whitespaces) }
            .joined(separator: " ")
    }

    /// The meaning split by part of speech, one per line
    func meaningLines(_ it: WordItem) -> [(pos: String, text: String)] { Meaning.lines(shownMeaning(it)) }

    func binding<V>(_ kp: WritableKeyPath<AppData, V>) -> Binding<V> {
        Binding(get: { self.data[keyPath: kp] }, set: { v in self.mutate { $0[keyPath: kp] = v } })
    }

    // MARK: Index

    /// Original meaning → normalised form (see Meaning.swift)
    private var tidied: [String: String] = [:]

    /// Normalises thousands of entries at once across several cores, so launching doesn't stall
    private func tidy(_ all: [String]) {
        let todo = Array(Set(all).subtracting(tidied.keys))
        guard !todo.isEmpty else { return }
        let n = 8, size = (todo.count + n - 1) / n
        var parts = [[String]](repeating: [], count: n)
        parts.withUnsafeMutableBufferPointer { box in
            let p = UnsafeMutableBufferPointer(rebasing: box[...])
            DispatchQueue.concurrentPerform(iterations: n) { i in
                let lo = min(todo.count, i * size), hi = min(todo.count, lo + size)
                p[i] = todo[lo..<hi].map(Meaning.clean)
            }
        }
        for (k, v) in zip(todo, parts.joined()) { tidied[k] = v }
    }

    func rebuild() {
        var all: [[WordItem]] = []
        var bk: [String: WordItem] = [:]
        var ks: [String] = []
        tidy(data.chapters.flatMap { $0.items.compactMap { $0.count > 1 ? $0[1] : nil } })
        for (c, ch) in data.chapters.enumerated() {
            var row: [WordItem] = []
            for r in ch.items {
                guard let w = r.first, !w.isEmpty else { continue }
                let it = WordItem(k: keyOf(w), w: w, m: r.count > 1 ? tidied[r[1]] ?? r[1] : "", p: r.count > 2 ? r[2] : "", c: c)
                row.append(it)
                if bk[it.k] == nil {
                    bk[it.k] = it
                    ks.append(it.k)
                }
            }
            all.append(row)
        }
        chapterItems = all
        byKey = bk
        keys = ks
        indexVersion += 1
        groupCache = nil
        if let i = shelf.books.firstIndex(where: { $0.id == shelf.active }), shelf.books[i].count != ks.count {
            shelf.books[i].count = ks.count
            saveShelf()
        }
    }

    func st(_ k: String) -> Int { data.prog[k]?.first ?? St.new }
    func isScr(_ k: String) -> Bool { data.scr.contains(k) }
    var isShuffle: Bool { data.settings.order == "shuffle" }
    /// New words that can still be learned today: the daily limit minus those learned today, capped by the sifted words not yet started
    var newLeft: Int { min(counts().neu, max(0, data.settings.daily - todayNew)) }
    var todayNew: Int { today().new }
    /// Reviews left today: everything due, or what the daily limit still allows
    var reviewLeft: Int {
        let c = counts()
        return reviewShare(due: c.due, again: c.again, done: today().rev, cap: data.settings.revMax)
    }
    /// Words due that the daily limit moves to the next days
    var reviewHeld: Int { counts().due - reviewLeft }
    /// Everything studied today, phone and Mac together
    func today() -> (new: Int, rev: Int) {
        remember("today") {
            let t = Day.today
            return data.allRows.reduce((new: 0, rev: 0)) { $1[0] == t ? (new: $0.new + $1[1], rev: $0.rev + $1[2]) : $0 }
        }
    }
    func chapterName(_ c: Int) -> String { c >= 0 && c < data.chapters.count ? displayChapter(data.chapters[c].name) : "" }

    /// In order: by chapter; shuffled: the whole book shuffled into groups of 150
    func groups() -> [WordGroup] {
        let sig = "\(data.settings.order)-\(data.seed)-\(indexVersion)-\(data.settings.lang)"
        if let gc = groupCache, gc.sig == sig { return gc.groups }
        var g: [WordGroup] = []
        if !isShuffle {
            for (c, row) in chapterItems.enumerated() {
                var seen = Set<String>()
                var items: [WordItem] = []
                for it in row where !seen.contains(it.k) {
                    seen.insert(it.k)
                    items.append(it)
                }
                g.append(WordGroup(name: chapterName(c), items: items))
            }
        } else {
            let ks = shuffleSeeded(keys.sorted(), seed: data.seed == 0 ? 1 : data.seed)
            var i = 0
            while i < ks.count {
                let slice = ks[i..<min(i + LIST_N, ks.count)]
                g.append(WordGroup(name: "List \(g.count + 1)", items: slice.compactMap { byKey[$0] }))
                i += LIST_N
            }
        }
        groupCache = (sig, g)
        return g
    }

    /// Stats for each group, in the same order as groups()
    func allGroupStats() -> [GroupStats] { remember("groupStats") { groups().map { groupStats($0) } } }

    func groupStats(_ g: WordGroup) -> GroupStats {
        var r = GroupStats()
        for it in g.items {
            r.n += 1
            let sc = isScr(it.k)
            if sc { r.scr += 1 }
            switch st(it.k) {
            case St.known: r.known += 1
            case St.master: r.master += 1
            case St.learn: r.learn += 1
            default: if sc { r.neu += 1 } else { r.un += 1 }
            }
        }
        return r
    }

    func counts() -> Counts { remember("counts") { makeCounts() } }

    private func makeCounts() -> Counts {
        let t = Day.today
        var r = Counts()
        for k in keys {
            r.total += 1
            let p = data.prog[k] ?? []
            switch p.first ?? St.new {
            case St.known: r.known += 1
            case St.master: r.master += 1
            case St.learn:
                r.learn += 1
                r.lv[min(max(p.count > 1 ? p[1] : 1, 1), MAX_LV)] += 1
                let d = (p.count > 2 ? p[2] : t) - t
                if d <= 0 {
                    r.due += 1
                    if p.count > 5 && p[5] == t { r.again += 1 }
                } else if d <= 7 { r.fc[d] += 1 }
            default:
                if isScr(k) { r.neu += 1 } else { r.un += 1 }
            }
        }
        return r
    }

    /// Sifted words not started yet, in the order of the current mode
    func eligibleNew() -> [String] {
        var out: [String] = []
        var seen = Set<String>()
        for g in groups() {
            for it in g.items where !seen.contains(it.k) {
                seen.insert(it.k)
                if data.prog[it.k] == nil && isScr(it.k) { out.append(it.k) }
            }
        }
        return out
    }

    func rollDay() {
        let t = Day.today
        guard data.stats.day != t else { return }
        var d = data
        if d.stats.nw + d.stats.rv > 0 {
            // One entry a day, all kept (the study chart has an All view)
            d.hist.append(d.stats.row)
        }
        d.stats = Stats(day: t, nw: 0, rv: 0)
        data = d
    }

    /// How much was learned on each past day: reviews and new words. n days including today; nil = from the first record to today, with 0 for days off
    func history(days n: Int?) -> [ForecastDay] { remember("history-\(n ?? 0)") { makeHistory(days: n) } }

    private func makeHistory(days n: Int?) -> [ForecastDay] {
        let t = Day.today
        var map: [Int: (new: Int, rev: Int)] = [:]
        for h in data.allRows {
            let e = map[h[0]] ?? (0, 0)
            map[h[0]] = (e.new + h[1], e.rev + h[2])
        }
        let first = min(t, n.map { t - $0 + 1 } ?? (map.keys.min() ?? t))
        return (first...t).map { d in
            let e = map[d] ?? (0, 0)
            return ForecastDay(day: d, rev: e.rev, new: e.new)
        }
    }

    /// Average words a day (reviews + new): last 7 days, last 30 days, since the first record. Days off count too;
    /// if there is less than a week or month of records, counting starts from the first one
    func averages() -> (week: Int, month: Int, all: Int) { remember("averages") { makeAverages() } }

    private func makeAverages() -> (week: Int, month: Int, all: Int) {
        let all = history(days: nil)
        guard let first = all.first?.day else { return (0, 0, 0) }
        let t = Day.today
        func avg(_ n: Int?) -> Int {
            let from = max(first, n.map { t - $0 + 1 } ?? first)
            let ds = all.filter { $0.day >= from }
            guard !ds.isEmpty else { return 0 }
            let sum = ds.reduce(0) { $0 + $1.rev + $1.new }
            return Int((Double(sum) / Double(ds.count)).rounded())
        }
        return (avg(7), avg(30), avg(nil))
    }

    // MARK: Check-ins

    /// Once today's reviews (up to the daily limit) and new words are all done (and something was studied today), record a check-in. Returns whether it was just earned
    @discardableResult
    func checkIn() -> Bool {
        rollDay()
        let t = Day.today
        if data.checkFrom == nil { mutate { $0.checkFrom = t } }
        guard !data.checks.contains(t), today().new + today().rev > 0 else { return false }
        guard reviewLeft == 0, newLeft == 0 else { return false }
        let first = !checkLog().done.contains(t)        // not yet with another book
        mutate { $0.checks.append(t) }
        return first
    }

    /// The numbers for a given day's celebration card; nil if that day wasn't checked in
    func party(_ day: Int = Day.today) -> Party? {
        guard let n = checkLog().runs[day] else { return nil }
        let c = studied(day)
        return Party(day: day, streak: n, rev: c.rev, new: c.new)
    }

    /// Everything studied that day, all books together
    func studied(_ day: Int) -> (new: Int, rev: Int) {
        let r = allDays.rows[day] ?? [0, 0]
        return (r[0], r[1])
    }

    private var allDays: (done: Set<Int>, rows: [Int: [Int]], from: Int?) {
        remember("allDays") {
            BookDays.together([BookDays(data)] + others.filter { o in o.key != shelf.active && shelf.books.contains { $0.id == o.key } }.values)
        }
    }

    /// Check-in log, all books together: which days, the current streak and make-up cards left
    func checkLog() -> CheckLog { remember("checks") { makeCheckLog() } }

    private func makeCheckLog() -> CheckLog {
        let t = Day.today
        let all = allDays, from = all.from ?? t
        let studied = Set(all.rows.keys)
        var r = CheckLog()
        r.done = all.done.filter { $0 <= t }
        r.first = min(t, studied.union(r.done).min() ?? t)
        var run = 0
        for d in r.first...t {
            if r.done.contains(d) {
                r.streak += 1
                run += 1
                r.longest = max(r.longest, r.streak)
                r.runs[d] = r.streak
                if run % 7 == 0 && r.cards < CHECK_CARDS {
                    r.cards += 1
                    r.earned = d == t
                }
            } else if d == t {
                break                       // today isn't finished yet, which doesn't break the streak
            } else if d >= from && r.streak > 0 && r.cards > 0 {
                r.cards -= 1                // a missed day, covered automatically
                r.patched.insert(d)
            } else {
                r.streak = 0
                run = 0
                r.cards = 0
            }
        }
        r.part = studied.subtracting(r.done).subtracting(r.patched)
        return r
    }

    // MARK: Editing

    func setProg(_ k: String, _ p: [Int]?) {
        mutate { $0.prog[k] = p }
    }

    func setExtra(_ k: String, _ v: [String]) {
        if holdExtra?(k) == true {
            pendingExtras[k] = v
            scheduleSave()
            return
        }
        mutate { $0.extras[k] = v }
    }

    /// How many words fall due on each coming day (excluding today and overdue ones)
    private var dueLoad: [Int: Int] {
        remember("dueLoad") {
            let t = Day.today
            var r: [Int: Int] = [:]
            for p in data.prog.values where p.count >= 6 && p[0] == St.learn && p[2] > t { r[p[2], default: 0] += 1 }
            return r
        }
    }

    /// Schedule the next review of a word that has just passed: pick the lightest day within the allowed range to smooth peaks
    func spread(_ p: [Int]) -> [Int] {
        guard p.count >= 6, p[0] == St.learn, p[2] > Day.today else { return p }
        let load = dueLoad
        var q = p
        q[2] = spreadDay(p[2], p[1]) { Double(load[$0] ?? 0) }
        return q
    }

    /// Recognition rate and time over the last n days (including today; nil = all), phone and Mac together
    func tally(days n: Int?) -> Stats {
        remember("tally-\(n ?? 0)") {
            let from = n.map { Day.today - $0 + 1 } ?? Int.min
            var r = Stats()
            for h in data.allRows where h[0] >= from && h.count >= Stats.width {
                r.nw += h[1]; r.rv += h[2]; r.rc += h[3]; r.ok += h[4]; r.rs += h[5]
                r.nc += h[6]; r.ns += h[7]; r.en += h[8]; r.eo += h[9]
            }
            return r
        }
    }

    /// Share of reviews recognised at first sight. The last two weeks say most about now, but a few hundred answers can be off
    /// (the words most easily forgotten come first), so they are weighed against how often all words have been forgotten so far
    var recall: Double {
        remember("recall") {
            let s = tally(days: 14)
            var n = 0, bad = 0
            for p in data.prog.values where p.count >= 6 && p[4] > 1 {
                n += p[4] - 1
                bad += p[3]
            }
            let long = n < 50 ? 0.9 : 1 - Double(bad) / Double(n), weight = 400.0
            return min(0.99, max(0.5, (Double(s.ok) + long * weight) / (Double(s.rc) + weight)))
        }
    }

    /// Roughly how many minutes rev reviews and new new words will take: at the user's own pace over the last week, or a typical pace until there is enough data
    func minutes(rev: Int, new: Int) -> Int {
        let s = tally(days: 7)
        let r = s.rc >= 30 ? min(40, max(2, Double(s.rs) / Double(s.rc))) : 7
        let n = s.nc >= 20 ? min(90, max(4, Double(s.ns) / Double(s.nc))) : 18
        return Int(((Double(rev) * r + Double(new) * n) / 60).rounded(.up))
    }

    /// Estimates reviews and new words for each of the next n days:
    /// new words follow the daily limit; reviews follow the forgetting curve using the user's own recognition rate (missed words return the next day), with peaks smoothed
    func forecast(days n: Int) -> [ForecastDay] { remember("forecast-\(n)") { makeForecast(days: n) } }

    private func makeForecast(days n: Int) -> [ForecastDay] {
        let t = Day.today, daily = data.settings.daily
        var nw = [Int](repeating: 0, count: n)
        var left = eligibleNew().count
        for i in 0..<n where left > 0 {
            nw[i] = min(left, max(0, daily - (i == 0 ? todayNew : 0)))
            left -= nw[i]
        }
        let r = planReviews(Array(data.prog.values), new: nw, today: t, keep: recall,
                            cap: data.settings.revMax, done: today().rev, again: counts().again)
        return (0..<n).map { ForecastDay(day: t + $0, rev: r.rev[$0], new: nw[$0], held: r.held[$0]) }
    }

    /// With a daily limit: the most words that will be waiting at the end of a day in the next month, and in how many days none are left
    /// (days = nil: not within the month). nil = the limit never holds anything back
    func backlog() -> (peak: Int, days: Int?)? {
        guard data.settings.revMax > 0 else { return nil }
        let held = forecast(days: 30).map(\.held)
        guard let last = held.lastIndex(where: { $0 > 0 }) else { return nil }
        return (held.max() ?? 0, last + 1 < held.count ? last + 1 : nil)
    }

    func toggleKnown(_ k: String) {
        if let p = data.prog[k], p.count >= 6, p[0] == St.known {
            if p[4] > 0 {
                setProg(k, [St.learn, max(1, p[1]), Day.today, p[3], p[4], p[5]])
            } else {
                setProg(k, nil)
            }
        } else {
            let b = data.prog[k] ?? [St.new, 0, 0, 0, 0, -1]
            setProg(k, [St.known, b[1], b[2], b[3], b[4], b[5]])
        }
    }

    /// Words neither sifted nor started
    func unscreenedKeys() -> [String] {
        keys.filter { data.prog[$0] == nil && !data.scr.contains($0) }
    }

    func setScreened(_ ks: [String], _ on: Bool) {
        mutate { d in
            if on { d.scr.formUnion(ks) } else { d.scr.subtract(ks) }
        }
    }

    func setOrder(_ o: String) {
        guard o != data.settings.order else { return }
        mutate { d in
            d.settings.order = o
            if o == "shuffle" && d.seed == 0 { d.seed = Int.random(in: 1...2_147_483_646) }
        }
    }

    func reshuffle() {
        mutate { d in
            d.seed = Int.random(in: 1...2_147_483_646)
            d.pos["shuffle"] = 0
        }
    }

    func pos() -> Int { data.pos[data.settings.order] ?? 0 }
    func setPos(_ i: Int) { mutate { $0.pos[$0.settings.order] = i } }

    func editMeaning(_ k: String, _ m: String) {
        let v = m.trimmingCharacters(in: .whitespacesAndNewlines)
        mutate { d in
            for c in d.chapters.indices {
                for i in d.chapters[c].items.indices where keyOf(d.chapters[c].items[i].first ?? "") == k {
                    if d.chapters[c].items[i].count > 1 {
                        d.chapters[c].items[i][1] = v
                    } else {
                        d.chapters[c].items[i].append(v)
                    }
                }
            }
        }
        rebuild()
    }

    func deleteWord(_ k: String) {
        mutate { d in
            for c in d.chapters.indices {
                d.chapters[c].items.removeAll { keyOf($0.first ?? "") == k }
            }
            d.prog[k] = nil
            d.extras[k] = nil
            d.scr.remove(k)
            d.skill[k] = nil
            d.revs[k] = nil
            d.notebook[k] = nil
            d.notes[k] = nil
        }
        rebuild()
    }

    func resetProgress() {
        mutate { d in
            d.prog = d.prog.filter { $0.value.first == St.known }
            d.stats = Stats(day: Day.today, nw: 0, rv: 0)
            d.hist = []
            d.checks = []
            d.checkFrom = nil
            d.logs = [:]
            d.skill = [:]
            d.revs = [:]
        }
        marks.resetAt = Int(Date().timeIntervalSince1970)
    }
}
