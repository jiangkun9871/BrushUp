import Foundation

/// Whether we are running on a Mac (same code base, laid out separately for the Mac)
#if os(iOS) && !targetEnvironment(macCatalyst)
#error("This is the Mac version: choose My Mac (Mac Catalyst) as the destination")
#endif

// Word states: new / learning / mastered / crossed off
enum St {
    static let new = 0
    static let learn = 1
    static let master = 2
    static let known = 3
}

// Forgetting curve: review intervals in days for levels 1 to 7
let INTERVALS = [0, 1, 2, 4, 7, 15, 30, 60]
let MAX_LV = 7
/// Smoothing peaks: words learned on the same day come due on the same day. When scheduling the next review, pick the lightest day within this range.
/// Intervals of 1 and 2 days are left alone; a day off matters too much there
let SPREAD = [0, 0, 0, 1, 1, 2, 4, 7]
/// Counts as "solid" from this level: still remembered after 4 days, next interval 7 days or more. Such words also leave the compare book
let SOLID_LV = 4

/// Pick a day around due: the lightest first; if tied, the one closest to the original
func spreadDay(_ due: Int, _ lv: Int, _ load: (Int) -> Double) -> Int {
    let w = SPREAD[min(max(lv, 0), MAX_LV)]
    guard w > 0 else { return due }
    var best = due, least = load(due)
    for d in 1...w {
        for x in [due - d, due + d] where load(x) < least {
            best = x
            least = load(x)
        }
    }
    return best
}

/// Review order: words most likely to be forgotten by tomorrow come first (low level, overdue, often forgotten), so whatever is left over is the safest.
/// Shuffled within every 40, so the order gives nothing away
func reviewOrder(_ ws: [(k: String, p: [Int])], _ t: Int) -> [String] {
    func risk(_ p: [Int]) -> Double {
        let gap = Double(INTERVALS[min(max(p[1], 1), MAX_LV)])
        let since = Double(max(0, p[5] > 0 ? t - p[5] : t - p[2] + Int(gap)))
        return (since + 1) / gap + 0.1 * Double(min(p[3], 5))
    }
    let sorted = ws.shuffled().map { (k: $0.k, r: risk($0.p)) }.sorted { $0.r > $1.r }.map(\.k)
    return stride(from: 0, to: sorted.count, by: 40).flatMap { sorted[$0..<min($0 + 40, sorted.count)].shuffled() }
}
let LIST_N = 150

/// How many reviews are left today under a daily limit; the rest wait for the next days. cap 0 = no limit.
/// again: words already answered today that haven't passed yet. They were counted when first answered, so they always have to be finished.
/// done: words reviewed so far today
func reviewShare(due: Int, again: Int, done: Int, cap: Int) -> Int {
    guard cap > 0 else { return due }
    return again + min(max(0, due - again), max(0, cap - done))
}

/// Estimates the reviews of the next n days from the words being learned and the new words planned for each day.
/// keep: share of reviews recognised; words missed return the next day. cap: daily limit, 0 = none; what is over it moves to the next day.
/// done and again as in reviewShare. rev = reviews done each day, held = words still waiting when the day ends
func planReviews(_ words: [[Int]], new nw: [Int], today t: Int, keep: Double, cap: Int = 0, done: Int = 0, again: Int = 0) -> (rev: [Int], held: [Int]) {
    let n = nw.count, size = n + INTERVALS[MAX_LV] + SPREAD[MAX_LV] + 2
    var cnt = [[Double]](repeating: [Double](repeating: 0, count: MAX_LV + 1), count: size)
    var load = [Double](repeating: 0, count: size)
    func put(_ d: Int, _ lv: Int, _ c: Double) {
        guard d < size else { return }
        cnt[d][lv] += c
        load[d] += c
    }
    for p in words where p.count >= 6 && p[0] == St.learn {
        put(max(p[2] - t, 0), min(max(1, p[1]), MAX_LV), 1)
    }
    for (i, q) in nw.enumerated() where q > 0 {
        // About half of new words are known at first sight: those start at level 2 and return in two days; the other half return the next day
        put(i + 1, 1, Double(q) / 2)
        put(i + 2, 2, Double(q) / 2)
    }
    var rev = [Int](repeating: 0, count: n), held = rev
    for d in 0..<n {
        var room = Double.infinity
        if cap > 0 { room = d == 0 ? Double(max(0, cap - done) + again) : Double(cap) }
        var sum = 0.0, over = 0.0
        for lv in 1...MAX_LV where cnt[d][lv] > 0 {     // low levels first: they are the most easily forgotten
            let c = min(cnt[d][lv], room), rest = cnt[d][lv] - c
            room -= c
            sum += c
            over += rest
            if rest > 0 { put(d + 1, lv, rest) }
            guard c > 0 else { continue }
            put(d + 1, 1, c * (1 - keep))
            guard lv < MAX_LV else { continue }
            for _ in 0..<8 {        // Split into portions, each going to the emptiest of the allowed days
                let x = spreadDay(d + INTERVALS[lv + 1], lv + 1) { $0 > d && $0 < size ? load[$0] : .infinity }
                put(x, lv + 1, c * keep / 8)
            }
        }
        rev[d] = Int(sum.rounded())
        held[d] = Int(over.rounded())
    }
    return (rev, held)
}

// Hard words: collected automatically once the difficulty score reaches the threshold (HARD_MIN by default, adjustable);
// recognised at first sight on HARD_PASS days of focus practice, they leave the list
let HARD_MIN = 6
let HARD_LEVELS = [4, 6, 9]   // loose / medium / strict
let SLOW_SEC = 5              // Taking this many seconds before answering Know in a review counts as slow (2 points, same as Unsure)
let SLOW_LEVELS = [0, 3, 5, 8] // 0 = off
let HARD_PASS = 3

/// Difficulty = reviews beyond what an always-known word needs + lapses × 2
/// An always-known word goes up a level per review, so any extra reviews come from being unsure or forgetting
func hardScore(_ p: [Int]?) -> Int {
    guard let p = p, p.count >= 6, p[4] > 0 else { return 0 }
    let lv = min(max(p[1], 1), MAX_LV)
    return max(0, p[4] - (lv - 1)) + 2 * p[3]
}

enum Answer: String {
    case yes, fuzzy, no
}

struct GradeResult {
    var p: [Int]
    var need: Int
    var first: Bool
    var fresh: Bool
}

/// p = [state, level, due day, lapses, reviews, last graded day]
func applyGrade(_ p0: [Int]?, _ g: Answer, _ t: Int, _ needPrev: Int?) -> GradeResult {
    var lv = 0, due = t, lap = 0, reps = 0, ld = -1
    if let p = p0, p.count >= 6 {
        lv = p[1]; due = p[2]; lap = p[3]; reps = p[4]; ld = p[5]
    }
    let fresh = p0 == nil || reps == 0
    let first = p0 == nil || ld != t
    var need: Int
    if first {
        if fresh {
            lv = g == .yes ? 2 : 1
            need = g == .yes ? 1 : 2
        } else if g == .yes {
            lv += 1; need = 0
        } else if g == .fuzzy {
            lv = max(1, lv - 1); need = 1
        } else {
            lv = 1; lap += 1; need = 2
        }
        reps += 1
        ld = t
    } else {
        need = needPrev ?? 1
        switch g {
        case .yes: need -= 1
        case .fuzzy: need = max(need, 1)
        case .no: need = max(need, 2)
        }
    }
    var st = St.learn
    if need <= 0 {
        need = 0
        if lv > MAX_LV {
            st = St.master; lv = MAX_LV; due = t + INTERVALS[MAX_LV]
        } else {
            due = t + INTERVALS[lv]
        }
    } else {
        due = t
    }
    return GradeResult(p: [st, lv, due, lap, reps, ld], need: need, first: first, fresh: fresh)
}

/// Every review of a word, oldest first, one number each: day × 10 + answer. The gaps between reviews follow from the days.
/// Answers: 0 not known, 1 unsure, 2 known, 3 known but slow; 4 more for focus practice. Only the first answer of a day is kept.
/// -(day × 10 + level) stands for a review whose answer wasn't recorded, because it was done before this log began.
/// The schedule doesn't use the log. It is there to test other schedules against real answers later
enum ReviewLog {
    static func code(_ g: Answer, slow: Bool, practice: Bool) -> Int {
        (g == .no ? 0 : (g == .fuzzy ? 1 : (slow ? 3 : 2))) + (practice ? 4 : 0)
    }

    /// p = the word's progress before this answer. If its last review is missing here, that day and the level it led to go in first
    static func add(_ log: [Int]?, _ day: Int, _ code: Int, after p: [Int]?) -> [Int] {
        var new = [day * 10 + code]
        if let p = p, p.count >= 6, p[4] > 0, p[5] > 0 { new.append(-(p[5] * 10 + min(max(p[1], 1), MAX_LV))) }
        let have = Set((log ?? []).map(slot))
        return merge(log ?? [], new.filter { !have.contains(slot($0)) })
    }

    /// Logs from two devices put together. The order doesn't matter, so both end up with the same log
    static func merge(_ a: [Int], _ b: [Int]) -> [Int] {
        var at: [Int: Int] = [:]
        for v in a + b {
            let s = slot(v)
            guard let old = at[s] else { at[s] = v; continue }
            // The same day on both: a recorded answer beats a missing one, and forgetting beats knowing
            at[s] = (old > 0) == (v > 0) ? min(old, v) : max(old, v)
        }
        return at.keys.sorted().map { at[$0]! }
    }

    /// One place per day for reviews and one for focus practice
    private static func slot(_ v: Int) -> Int { abs(v) / 10 * 2 + (v > 0 && v % 10 >= 4 ? 1 : 0) }
}

/// Day number: the day changes at 4 a.m.
enum Day {
    static var local: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }
    static func number(_ date: Date = Date()) -> Int {
        let d = date.addingTimeInterval(-4 * 3600)
        let c = local.dateComponents([.year, .month, .day], from: d)
        let u = utc.date(from: DateComponents(year: c.year, month: c.month, day: c.day)) ?? d
        return Int((u.timeIntervalSince1970 / 86400).rounded(.down))
    }
    /// Today's number (a day starts at 4 a.m.). It takes two calendar conversions and lists ask for every word, so the result is cached for a minute
    static var today: Int {
        let minute = Int(Date().timeIntervalSince1970 / 60)
        lock.lock()
        defer { lock.unlock() }
        if memo.minute != minute { memo = (minute, number()) }
        return memo.day
    }
    private static let lock = NSLock()
    private static var memo = (minute: -1, day: 0)
    static func components(_ day: Int) -> DateComponents {
        utc.dateComponents([.year, .month, .day, .weekday], from: Date(timeIntervalSince1970: Double(day) * 86400))
    }
    static func from(_ y: Int, _ m: Int, _ d: Int) -> Int {
        let u = utc.date(from: DateComponents(year: y, month: m, day: d)) ?? Date()
        return Int((u.timeIntervalSince1970 / 86400).rounded(.down))
    }
    /// Day of the week, Monday = 0
    static func mondayIndex(_ day: Int) -> Int { ((components(day).weekday ?? 2) + 5) % 7 }
    static func label(_ day: Int) -> String {
        let c = components(day)
        if Lang.en {
            let mons = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
            return "\(mons[max(0, min(11, (c.month ?? 1) - 1))]) \(c.day ?? 0)"
        }
        return "\(c.month ?? 0)月\(c.day ?? 0)日"
    }
    static func weekdayName(_ day: Int) -> String {
        let w = max(0, min(6, (components(day).weekday ?? 1) - 1))
        if Lang.en { return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][w] }
        return "周" + ["日", "一", "二", "三", "四", "五", "六"][w]
    }
    static func localDate(day: Int, minutes: Int) -> Date? {
        let c = components(day)
        return local.date(from: DateComponents(year: c.year, month: c.month, day: c.day, hour: minutes / 60, minute: minutes % 60))
    }
}

func keyOf(_ w: String) -> String {
    w.lowercased()
        .replacingOccurrences(of: "’", with: "'")
        .replacingOccurrences(of: "‘", with: "'")
        .split(whereSeparator: { $0.isWhitespace })
        .joined(separator: " ")
}

/// A seeded shuffle: the same seed gives the same groups
func shuffleSeeded<E>(_ arr: [E], seed: Int) -> [E] {
    var a = arr
    var s = UInt32(truncatingIfNeeded: seed)
    if s == 0 { s = 1 }
    func rnd() -> Double {
        s = s &+ 0x6D2B_79F5
        var t = s
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296.0
    }
    if a.count > 1 {
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            let j = Int((rnd() * Double(i + 1)).rounded(.down))
            a.swapAt(i, j)
        }
    }
    return a
}

// MARK: - Stored data

struct Chapter: Codable, Equatable {
    var name: String
    var items: [[String]]   // [word, meaning, phonetic]
}

struct Settings: Codable, Equatable {
    var daily = 40
    var revMax = 0           // most reviews a day, 0 = no limit; the rest move to the next days
    var accent = "uk"
    var auto = true
    var frontEx = true
    var order = "list"
    var blur = true
    var remind = false
    var remindMin = 20 * 60
    var sfx = true
    var haptic = true
    var lang = Settings.systemLang      // interface language: zh Chinese / en English
    static let systemLang = (Locale.preferredLanguages.first ?? "").hasPrefix("zh") ? "zh" : "en"
    var hardMin = HARD_MIN   // threshold for the hard-word list
    var slowSec = SLOW_SEC   // seconds that count as slow, 0 = off
    // Spell a word again once it passes, with a switch for each mode. Phone and Mac keep their own settings, not synced
    var spellNew = false
    var spellRev = false
    var spellFocus = false
    var spellGroup = 10         // how many passed words to collect before spelling them together
    // Listening mode: the front only plays the word without showing it. Also set per device
    var earRev = false
    var earFocus = false
    var earSent = true          // after the word, read the example sentence too
    /// Look words in the notebook up as they are marked (see Explain)
    var explain = true

    enum CodingKeys: String, CodingKey {
        case daily, revMax, accent, auto, frontEx, order, blur, remind, remindMin, sfx, haptic, lang, hardMin, slowSec, spellNew, spellRev, spellFocus, spellGroup, earRev, earFocus, earSent, explain
    }
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        let def = Settings()
        daily = (try? c.decode(Int.self, forKey: .daily)) ?? def.daily
        revMax = max(0, (try? c.decode(Int.self, forKey: .revMax)) ?? def.revMax)
        accent = (try? c.decode(String.self, forKey: .accent)) ?? def.accent
        auto = (try? c.decode(Bool.self, forKey: .auto)) ?? def.auto
        frontEx = (try? c.decode(Bool.self, forKey: .frontEx)) ?? def.frontEx
        order = (try? c.decode(String.self, forKey: .order)) ?? def.order
        blur = (try? c.decode(Bool.self, forKey: .blur)) ?? def.blur
        remind = (try? c.decode(Bool.self, forKey: .remind)) ?? def.remind
        remindMin = (try? c.decode(Int.self, forKey: .remindMin)) ?? def.remindMin
        sfx = (try? c.decode(Bool.self, forKey: .sfx)) ?? def.sfx
        haptic = (try? c.decode(Bool.self, forKey: .haptic)) ?? def.haptic
        lang = (try? c.decode(String.self, forKey: .lang)) ?? def.lang
        hardMin = (try? c.decode(Int.self, forKey: .hardMin)) ?? def.hardMin
        slowSec = (try? c.decode(Int.self, forKey: .slowSec)) ?? def.slowSec
        spellNew = (try? c.decode(Bool.self, forKey: .spellNew)) ?? false
        spellRev = (try? c.decode(Bool.self, forKey: .spellRev)) ?? false
        spellFocus = (try? c.decode(Bool.self, forKey: .spellFocus)) ?? false
        spellGroup = (try? c.decode(Int.self, forKey: .spellGroup)) ?? def.spellGroup
        earRev = (try? c.decode(Bool.self, forKey: .earRev)) ?? false
        earFocus = (try? c.decode(Bool.self, forKey: .earFocus)) ?? false
        earSent = (try? c.decode(Bool.self, forKey: .earSent)) ?? true
        explain = (try? c.decode(Bool.self, forKey: .explain)) ?? def.explain
    }
}

// MARK: Interface language

enum Lang {
    nonisolated(unsafe) static var en = false
}

/// Interface text: picks Chinese or English according to the setting
func T(_ zh: String, _ en: String) -> String { Lang.en ? en : zh }

/// English names of the sample book's groups
let chapterEN: [String: String] = [
    "日常生活": "Everyday Life", "读书学习": "Study", "容易看错": "Often Confused",
]

/// "第1章 日常生活" → "Unit 1 · Everyday Life" in English; "第3组" → "List 3"
func displayChapter(_ name: String) -> String {
    guard Lang.en else { return name }
    if let r = name.range(of: "^第\\s*[0-9]+\\s*(章|单元|课|组|节|讲|天|周)\\s*", options: .regularExpression) {
        let head = String(name[r])
        let num = head.filter { $0.isASCII && $0.isNumber }
        let unit: String
        if head.contains("课") { unit = "Lesson" }
        else if head.contains("组") { unit = "List" }
        else if head.contains("节") { unit = "Section" }
        else if head.contains("讲") { unit = "Lecture" }
        else if head.contains("天") { unit = "Day" }
        else if head.contains("周") { unit = "Week" }
        else { unit = "Unit" }
        let rest = String(name[r.upperBound...]).trimmingCharacters(in: .whitespaces)
        let en = chapterEN[rest] ?? rest
        return en.isEmpty ? "\(unit) \(num)" : "\(unit) \(num) · \(en)"
    }
    if name == "未分章" { return "Ungrouped" }
    return chapterEN[name] ?? name
}

// MARK: The shelf: each book's word list and progress live in their own file

let BUILTIN_BOOK = "sample"
let BUILTIN_NAME = "示例词书"

struct BookMeta: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var count: Int
}

struct Shelf: Codable, Equatable {
    var active = BUILTIN_BOOK
    var books: [BookMeta] = []
}

/// Today's record. The first three fields were there from the start; the rest were added later and only cover study since then
struct Stats: Codable, Equatable {
    var day = 0
    var nw = 0          // new words learned
    var rv = 0          // words reviewed
    var rc = 0          // of the reviews, how many the next two fields cover
    var ok = 0          // of those, recognised at first sight
    var rs = 0          // seconds spent reviewing (including same-day repeats and spelling)
    var nc = 0          // of the new words, how many were timed
    var ns = 0          // seconds spent on new words
    var en = 0          // listening mode: words heard
    var eo = 0          // of those, recognised by ear

    /// The row stored in the daily log
    var row: [Int] { [day, nw, rv, rc, ok, rs, nc, ns, en, eo] }
    static let width = 10

    init(day: Int = 0, nw: Int = 0, rv: Int = 0) {
        self.day = day
        self.nw = nw
        self.rv = rv
    }
    enum CodingKeys: String, CodingKey { case day, nw, rv, rc, ok, rs, nc, ns, en, eo }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func get(_ k: CodingKeys) -> Int { (try? c.decode(Int.self, forKey: k)) ?? 0 }
        day = get(.day); nw = get(.nw); rv = get(.rv)
        rc = get(.rc); ok = get(.ok); rs = get(.rs)
        nc = get(.nc); ns = get(.ns); en = get(.en); eo = get(.eo)
    }
}

struct AppData: Codable {
    var chapters: [Chapter] = []
    var prog: [String: [Int]] = [:]
    var extras: [String: [String]] = [:]   // [phonetic, example, translation, meaning]
    var scr: Set<String> = []              // words already sifted
    var settings = Settings()
    var stats = Stats()
    var hist: [[Int]] = []
    var seed = 0
    var pos: [String: Int] = [:]
    /// Hard words: [days passed in a row in focus practice, last focus day, difficulty when removed (-1 = not removed), added by hand 1, times slow, last slow day]
    var hard: [String: [Int]] = [:]
    /// How spelling and comparing are going, kept apart from the memory level:
    /// [days spelled right first time, last spelling day, misspellings, days picked right in quizzes, last quiz day, wrong picks,
    ///   days recognised by ear, last listening day, times not recognised by ear]
    var skill: [String: [Int]] = [:]
    /// Every review of each word (see ReviewLog)
    var revs: [String: [Int]] = [:]
    /// The meaning notebook, words added by hand to read closely: when each was added (seconds since 1970), or, negative, when it was taken out
    var notebook: [String: Int] = [:]
    /// Explanations of the marked words (see Explain): word → [text, when (seconds since 1970)]
    var notes: [String: [String]] = [:]
    /// Checked-in days (that day's reviews and new words were all finished)
    var checks: [Int] = []
    /// When check-ins started. Before this there was no record of finishing, so any day with study counts
    var checkFrom: Int? = nil

    // For sync (see Sync.swift)
    /// Daily counts from other devices: device id → [day, new, reviewed, …] (see Stats.row). hist and stats only cover this device
    var logs: [String: [[Int]]] = [:]
    /// When each word last changed (seconds since 1970)
    var mod: [String: Int] = [:]
    var setAt = 0       // when the settings changed
    var chapAt = 0      // when the word list changed
    var resetAt = 0     // when study progress was reset

    enum CodingKeys: String, CodingKey {
        case chapters, prog, extras, scr, settings, stats, hist, seed, pos, hard, skill, revs, notebook, notes, checks, checkFrom, logs, mod, setAt, chapAt, resetAt
    }
    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        chapters = (try? c.decode([Chapter].self, forKey: .chapters)) ?? []
        prog = (try? c.decode([String: [Int]].self, forKey: .prog)) ?? [:]
        extras = (try? c.decode([String: [String]].self, forKey: .extras)) ?? [:]
        scr = (try? c.decode(Set<String>.self, forKey: .scr)) ?? []
        settings = (try? c.decode(Settings.self, forKey: .settings)) ?? Settings()
        stats = (try? c.decode(Stats.self, forKey: .stats)) ?? Stats()
        hist = (try? c.decode([[Int]].self, forKey: .hist)) ?? []
        seed = (try? c.decode(Int.self, forKey: .seed)) ?? 0
        pos = (try? c.decode([String: Int].self, forKey: .pos)) ?? [:]
        hard = (try? c.decode([String: [Int]].self, forKey: .hard)) ?? [:]
        skill = (try? c.decode([String: [Int]].self, forKey: .skill)) ?? [:]
        revs = (try? c.decode([String: [Int]].self, forKey: .revs)) ?? [:]
        notebook = (try? c.decode([String: Int].self, forKey: .notebook)) ?? [:]
        notes = (try? c.decode([String: [String]].self, forKey: .notes)) ?? [:]
        checks = (try? c.decode([Int].self, forKey: .checks)) ?? []
        checkFrom = try? c.decode(Int.self, forKey: .checkFrom)
        logs = (try? c.decode([String: [[Int]]].self, forKey: .logs)) ?? [:]
        mod = (try? c.decode([String: Int].self, forKey: .mod)) ?? [:]
        setAt = (try? c.decode(Int.self, forKey: .setAt)) ?? 0
        chapAt = (try? c.decode(Int.self, forKey: .chapAt)) ?? 0
        resetAt = (try? c.decode(Int.self, forKey: .resetAt)) ?? 0
    }
}

// MARK: - Finding the word in an example sentence

/// Irregular forms: examples for bear often say bore / born, for child children. Each line is "base form form…"
let IRREGULAR: [String: Set<String>] = {
    let table = """
    arise arose arisen
    awake awoke awoken
    be was were been am is are being
    bear bore borne born
    beat beaten
    become became
    begin began begun
    bend bent
    bite bit bitten
    bleed bled
    blow blew blown
    break broke broken
    breed bred
    bring brought
    build built
    burn burnt
    buy bought
    catch caught
    choose chose chosen
    cling clung
    come came
    creep crept
    deal dealt
    dig dug
    do did done does doing
    draw drew drawn
    dream dreamt
    drink drank drunk
    drive drove driven
    dwell dwelt
    eat ate eaten
    fall fell fallen
    feed fed
    feel felt
    fight fought
    find found
    flee fled
    fling flung
    fly flew flown flies
    forbid forbade forbidden
    foresee foresaw foreseen
    forget forgot forgotten
    forgive forgave forgiven
    freeze froze frozen
    get got gotten
    give gave given
    go went gone goes
    grow grew grown
    hang hung
    have has had having
    hear heard
    hide hid hidden
    hold held
    keep kept
    kneel knelt
    know knew known
    lay laid
    lead led
    lean leant
    leap leapt
    learn learnt
    leave left
    lend lent
    lie lay lain lying
    light lit
    lose lost
    make made
    mean meant
    meet met
    mislead misled
    mistake mistook mistaken
    misunderstand misunderstood
    overcome overcame
    overtake overtook overtaken
    overthrow overthrew overthrown
    pay paid
    prove proven
    ride rode ridden
    ring rang rung
    rise rose risen
    run ran
    say said
    see saw seen
    seek sought
    sell sold
    send sent
    sew sewn
    shake shook shaken
    shine shone
    shoot shot
    show shown
    shrink shrank shrunk
    sing sang sung
    sink sank sunk
    sit sat
    slay slew slain
    sleep slept
    slide slid
    sling slung
    smell smelt
    sow sown
    speak spoke spoken
    speed sped
    spell spelt
    spend spent
    spill spilt
    spin spun
    spit spat
    spoil spoilt
    spring sprang sprung
    stand stood
    steal stole stolen
    stick stuck
    sting stung
    stink stank stunk
    strike struck stricken
    string strung
    strive strove striven
    swear swore sworn
    sweep swept
    swell swollen
    swim swam swum
    swing swung
    take took taken
    teach taught
    tear tore torn
    tell told
    think thought
    throw threw thrown
    tread trod trodden
    undergo underwent undergone
    understand understood
    undertake undertook undertaken
    wake woke woken
    wear wore worn
    weave wove woven
    weep wept
    win won
    withdraw withdrew withdrawn
    withhold withheld
    withstand withstood
    write wrote written
    child children
    man men
    woman women
    person people
    foot feet
    tooth teeth
    goose geese
    mouse mice
    ox oxen
    analysis analyses
    basis bases
    crisis crises
    diagnosis diagnoses
    hypothesis hypotheses
    thesis theses
    oasis oases
    emphasis emphases
    synthesis syntheses
    phenomenon phenomena
    criterion criteria
    datum data
    medium media
    curriculum curricula
    bacterium bacteria
    stimulus stimuli
    nucleus nuclei
    fungus fungi
    cactus cacti
    syllabus syllabi
    radius radii
    index indices
    appendix appendices
    formula formulae
    larva larvae
    antenna antennae
    leaf leaves
    life lives
    knife knives
    wife wives
    half halves
    shelf shelves
    thief thieves
    wolf wolves
    calf calves
    loaf loaves
    self selves
    scarf scarves
    hoof hooves
    """
    var m: [String: Set<String>] = [:]
    for line in table.split(separator: "\n") {
        let ws = line.split(separator: " ").map { String($0) }
        guard ws.count > 1 else { continue }
        m[ws[0], default: []].formUnion(ws.dropFirst())
    }
    return m
}()

/// Whether t is a common form of w: base, -s/-es/-ed/-ing/-er/-est/-ly, dropped e, y to i, doubled consonant
func isForm(_ t: String, of w: String) -> Bool {
    if t == w { return true }
    if let forms = IRREGULAR[w], forms.contains(t) { return true }
    guard t.count > w.count - 2, w.count >= 2 else { return false }
    let ends = ["s", "es", "d", "ed", "ing", "er", "ers", "est", "ly", "ment", "ments"]
    for e in ends where t == w + e { return true }
    if w.hasSuffix("e") {
        let b = String(w.dropLast())
        for e in ["ing", "ed", "er", "est", "ion", "ions"] where t == b + e { return true }
    }
    if w.hasSuffix("ie") {
        let b = String(w.dropLast(2))
        if t == b + "ying" { return true }
    }
    if w.hasSuffix("y"), let p = w.dropLast().last, !"aeiou".contains(p) {
        let b = String(w.dropLast())
        for e in ["ies", "ied", "ier", "iest", "ily", "iness"] where t == b + e { return true }
    }
    if let last = w.last, !"aeiouwxy".contains(last) {
        for e in ["ed", "ing", "er", "est"] where t == w + String(last) + e { return true }
    }
    return false
}

/// Where the word (or a common form) first appears in the sentence; nil if it doesn't
func formRange(_ word: String, in s: String) -> Range<String.Index>? {
    let parts = word.lowercased()
        .replacingOccurrences(of: "’", with: "'")
        .split(whereSeparator: { !($0.isLetter || $0 == "-") })
        .map(String.init)
    // For phrases, match only the longest word (the later one if tied): take part in matches on part, so took part in works too
    var head = ""
    for p in parts where p.count >= head.count { head = p }
    guard !head.isEmpty else { return nil }
    var tokens: [(String, Range<String.Index>)] = []
    var i = s.startIndex
    while i < s.endIndex {
        if s[i].isLetter {
            var j = i
            while j < s.endIndex && (s[j].isLetter || s[j] == "-") { j = s.index(after: j) }
            tokens.append((s[i..<j].lowercased(), i..<j))
            i = j
        } else {
            i = s.index(after: i)
        }
    }
    return tokens.first(where: { isForm($0.0, of: head) })?.1
}
