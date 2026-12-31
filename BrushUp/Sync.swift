import Foundation

// Sync between phone and Mac. Each device writes only its own file (named with its device id) and merges the others' files,
// so two devices never fight over the same file in iCloud.
// Each word remembers when it last changed; if both sides changed it, the later one wins.

/// What a merge changed
struct MergeResult: Equatable {
    var any = false
    var words = false    // the word list changed, the index has to be rebuilt
    var prog = false     // some word's progress changed
}

/// What the check-in calendar needs from a book. Check-ins belong to the reader, so those of all books count together
struct BookDays: Decodable, Equatable {
    var rows: [Int: [Int]] = [:]        // day → [new, reviewed], all devices together
    var checks: Set<Int> = []
    var from: Int? = nil                // see AppData.checkFrom

    init() {}
    init(_ d: AppData) { self.init(d.ownRows + d.logs.values.flatMap { $0 }, d.checks, d.checkFrom) }
    private init(_ all: [[Int]], _ c: [Int], _ f: Int?) {
        for h in all where h.count > 2 && h[1] + h[2] > 0 { rows[h[0], default: [0, 0]][0] += h[1]; rows[h[0]]![1] += h[2] }
        checks = Set(c)
        from = f
    }
    /// Straight from a saved book, without building its words
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: AppData.CodingKeys.self)
        let logs = (try? c.decode([String: [[Int]]].self, forKey: .logs)) ?? [:]
        let own = ((try? c.decode([[Int]].self, forKey: .hist)) ?? []) + [((try? c.decode(Stats.self, forKey: .stats)) ?? Stats()).row]
        self.init(own + logs.values.flatMap { $0 }, (try? c.decode([Int].self, forKey: .checks)) ?? [], try? c.decode(Int.self, forKey: .checkFrom))
    }

    /// Days that count as checked in: everything finished, or studied at all before check-ins existed (never open since then: any day before today)
    var done: Set<Int> { checks.union(rows.keys.filter { $0 < from ?? Day.today }) }

    static func together(_ all: [BookDays]) -> (done: Set<Int>, rows: [Int: [Int]], from: Int?) {
        var rows: [Int: [Int]] = [:]
        for b in all { for (d, n) in b.rows { rows[d] = [(rows[d]?[0] ?? 0) + n[0], (rows[d]?[1] ?? 0) + n[1]] } }
        return (all.reduce(into: Set<Int>()) { $0.formUnion($1.done) }, rows, all.compactMap(\.from).min())
    }
}

extension AppData {
    /// How much this device studied each day: [day, new, reviewed, …], today included. Older records have only three fields
    var ownRows: [[Int]] {
        var r = hist.filter { $0.count >= 3 && $0[1] + $0[2] > 0 }.map { Array($0.prefix(Stats.width)) }
        if stats.nw + stats.rv > 0 { r.append(stats.row) }
        return r
    }

    /// All devices added together
    var allRows: [[Int]] { ownRows + logs.values.flatMap { $0 } }

    /// Freshly installed, nothing studied yet
    var fresh: Bool { prog.isEmpty && scr.isEmpty && ownRows.isEmpty && logs.isEmpty }

    /// Which of two progress records is newer: last graded day first, then the number of reviews, then field by field. Both devices use the same rule, so they end up with the same result
    static func newer(_ a: [Int]?, than b: [Int]?) -> Bool {
        guard let a = a, a.count >= 6 else { return false }
        guard let b = b, b.count >= 6 else { return true }
        if a[5] != b[5] { return a[5] > b[5] }
        if a[4] != b[4] { return a[4] > b[4] }
        for i in 0..<4 where a[i] != b[i] { return a[i] > b[i] }
        return false
    }

    /// Pad to 9 fields (listening was added later)
    static func padSkill(_ m: [Int]?) -> [Int] {
        let def = [0, -1, 0, 0, -1, 0, 0, -1, 0]
        guard let m = m, m.count >= 6 else { return def }
        return m.count >= def.count ? Array(m.prefix(def.count)) : m + def[m.count...]
    }

    /// Records of spelling, comparing and listening: for each of the three parts take the one practised later, or the one with more mistakes if on the same day. The order of merging doesn't matter, so both devices agree
    static func mergeSkill(_ a: [Int]?, _ b: [Int]?) -> [Int]? {
        guard a != nil || b != nil else { return nil }
        guard a != nil else { return padSkill(b) }
        guard b != nil else { return padSkill(a) }
        let a = padSkill(a), b = padSkill(b)
        func part(_ i: Int) -> [Int] {
            let x = Array(a[i..<i + 3]), y = Array(b[i..<i + 3])
            return [x[1], x[2], x[0]].lexicographicallyPrecedes([y[1], y[2], y[0]]) ? y : x
        }
        return part(0) + part(3) + part(6)
    }

    /// Merges data from another device. dev: that device's id
    mutating func merge(_ o: AppData, from dev: String) -> MergeResult {
        var r = MergeResult()
        let blank = fresh

        // Study progress was reset over there: clear the study log here too (each word's progress has its own time and is merged below as usual)
        if o.resetAt > resetAt {
            hist = []
            stats = Stats(day: stats.day)
            logs = [:]
            checks = []
            skill = [:]
            revs = [:]
            checkFrom = o.checkFrom
            resetAt = o.resetAt
            r.any = true
        }

        // Study log: each device keeps its own and they are added up for display. Days identical to ours are the same record (restored from a backup) and aren't counted twice
        if o.resetAt == resetAt {
            let mine = Set(ownRows)
            let theirs = o.ownRows.filter { !mine.contains($0) }.sorted { $0[0] < $1[0] }
            if (logs[dev] ?? []) != theirs {
                logs[dev] = theirs.isEmpty ? nil : theirs
                r.any = true
            }
            let c = Set(checks).union(o.checks)
            if c.count != Set(checks).count {
                checks = c.sorted()
                r.any = true
            }
            for (k, v) in o.skill {
                let m = AppData.mergeSkill(skill[k], v)
                if m != skill[k] {
                    skill[k] = m
                    r.any = true
                }
            }
            for (k, v) in o.revs where revs[k] != v {
                let m = ReviewLog.merge(revs[k] ?? [], v)
                if m != revs[k] {
                    revs[k] = m
                    r.any = true
                }
            }
            if let f = o.checkFrom, f < (checkFrom ?? Int.max) {
                checkFrom = f
                r.any = true
            }
        } else if logs[dev] != nil {
            logs[dev] = nil
            r.any = true
        }

        // Each word: progress, hard-list record, sifted or not
        var ks = Set(prog.keys)
        ks.formUnion(o.prog.keys)
        ks.formUnion(hard.keys)
        ks.formUnion(o.hard.keys)
        ks.formUnion(mod.keys)
        ks.formUnion(o.mod.keys)
        ks.formUnion(o.scr)
        for k in ks {
            let a = mod[k] ?? 0, b = o.mod[k] ?? 0
            if a == 0 && b == 0 {
                // No change time on either side (records from before syncing began): take the more recently studied one, and combine the sifted words
                let take = AppData.newer(o.prog[k], than: prog[k])
                if take {
                    prog[k] = o.prog[k]
                    r.prog = true
                    r.any = true
                }
                if let h = o.hard[k], hard[k] != h, take || hard[k] == nil {
                    hard[k] = h
                    r.any = true
                }
                if o.scr.contains(k), !scr.contains(k) {
                    scr.insert(k)
                    r.any = true
                }
                continue
            }
            guard b > a || (b == a && AppData.newer(o.prog[k], than: prog[k])) else { continue }
            if prog[k] != o.prog[k] {
                prog[k] = o.prog[k]
                r.prog = true
            }
            if hard[k] != o.hard[k] { hard[k] = o.hard[k] }
            if o.scr.contains(k) { scr.insert(k) } else { scr.remove(k) }
            mod[k] = b
            r.any = true
        }

        // Settings: only the ones about studying are synced; haptics, sounds and reminders are per device
        if o.setAt > setAt || (blank && setAt == 0 && o.setAt == 0) {
            let was = settings
            settings.takeShared(o.settings)
            if settings != was || seed != o.seed || setAt != o.setAt { r.any = true }
            seed = o.seed
            setAt = o.setAt
        }

        // Word list: edited meanings and deleted words follow the later change
        if (o.chapAt > chapAt || (blank && chapAt == 0 && o.chapAt == 0)), !o.chapters.isEmpty {
            if chapters != o.chapters {
                chapters = o.chapters
                r.words = true
                r.any = true
            }
            if chapAt != o.chapAt { r.any = true }
            chapAt = o.chapAt
        }

        // The meaning notebook: whichever device added or removed a word last
        for (k, v) in o.notebook {
            let mine = notebook[k] ?? 0
            if (abs(v), v) > (abs(mine), mine) {
                notebook[k] = v
                r.any = true
            }
        }

        // Explanations: the newer one
        for (k, v) in o.notes where v.count == 2 {
            let mine = notes[k] ?? ["", "0"]
            if (Int(v[1]) ?? 0, v[0]) > (Int(mine.last ?? "") ?? 0, mine[0]) {
                notes[k] = v
                r.any = true
            }
        }

        // Examples. Files from 1.7 on leave them out: they come in a file of their own (see ExtrasFile)
        if mergeExtras(o.extras) { r.any = true }
        return r
    }

    /// Fills in missing examples and leaves existing ones alone (so familiar examples don't change). Returns whether anything was added
    mutating func mergeExtras(_ o: [String: [String]]) -> Bool {
        let news = ExtrasFile.news(o, for: extras)
        guard !news.isEmpty else { return false }
        extras.merge(news) { $1 }
        return true
    }
}

/// Examples and other looked-up data, by book. They are most of the data and rarely change, so they have a file of their own;
/// the sync file and the daily backups, written after every session, then stay small and get through iCloud sooner
struct ExtrasFile: Codable {
    var app = "shuabaibian"
    var v = 1
    var dev: String
    var books: [String: [String: [String]]]

    /// What o has that mine lacks, or has only in the old short form
    static func news(_ o: [String: [String]], for mine: [String: [String]]) -> [String: [String]] {
        o.filter { k, v in
            guard let e = mine[k] else { return true }
            return e.count <= 6 && v.count > 6 && e != v
        }
    }

    /// Adds what another file has and this one lacks
    mutating func fill(from o: ExtrasFile) {
        for (id, m) in o.books {
            books[id, default: [:]].merge(ExtrasFile.news(m, for: books[id] ?? [:])) { $1 }
        }
    }
}

extension Settings {
    mutating func takeShared(_ o: Settings) {
        daily = o.daily
        revMax = o.revMax
        accent = o.accent
        order = o.order
        lang = o.lang
        hardMin = o.hardMin
        slowSec = o.slowSec
    }

    /// Whether the synced settings are the same
    func sameShared(_ o: Settings) -> Bool {
        daily == o.daily && revMax == o.revMax && accent == o.accent && order == o.order && lang == o.lang && hardMin == o.hardMin && slowSec == o.slowSec
    }
}

/// What changed and when. Kept outside the published data so recording a time doesn't refresh the page
struct Marks {
    private(set) var mod: [String: Int] = [:]
    private(set) var setAt = 0
    private(set) var chapAt = 0
    var resetAt = 0
    private var seen = AppData()

    init() {}

    /// Continue from the saved data
    init(_ d: AppData) {
        mod = d.mod
        setAt = d.setAt
        chapAt = d.chapAt
        resetAt = d.resetAt
        seen = d
    }

    /// Compare with last time and stamp whatever changed with the current time
    mutating func stamp(_ d: AppData, now: Int) {
        if d.prog != seen.prog {
            for (k, v) in d.prog where seen.prog[k] != v { mod[k] = now }
            for k in seen.prog.keys where d.prog[k] == nil { mod[k] = now }
        }
        if d.hard != seen.hard {
            for (k, v) in d.hard where seen.hard[k] != v { mod[k] = now }
            for k in seen.hard.keys where d.hard[k] == nil { mod[k] = now }
        }
        if d.scr != seen.scr {
            for k in d.scr.symmetricDifference(seen.scr) { mod[k] = now }
        }
        if !d.settings.sameShared(seen.settings) || d.seed != seen.seed { setAt = now }
        if d.chapters != seen.chapters { chapAt = now }
        seen = d
    }

    /// Written into the data before saving or syncing
    func put(into d: inout AppData) {
        d.mod = mod
        d.setAt = setAt
        d.chapAt = chapAt
        d.resetAt = resetAt
    }
}
