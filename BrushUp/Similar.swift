import Foundation

/// Index of the current book (a read-only value type, safe to hand to a background thread to build the compare book)
struct SimIndex {
    var stamp = -1
    var order: [String] = []                          // keys in book order
    var orderOf: [String: Int] = [:]
    var wordOf: [String: String] = [:]
    var singles: [(k: String, b: [UInt8])] = []       // single words (no spaces or hyphens)
    var shapes: [(k: String, s: WordShape)] = []          // the same words with their letters and sounds
    var shapeAt: [String: Int] = [:]                  // key → its place in shapes
    var byStart: [UInt8: [Int]] = [:]                 // first letter or kind of first sound → places in shapes
    var byFirst: [UInt8: [Int]] = [:]
    var byTail: [String: [Int]] = [:]                 // same last 5 letters
    var keyOfLower: [String: String] = [:]            // lower-case word → key
    var meaningOf: [String: String] = [:]             // key → its Chinese meaning in the book
    var mainOf: [String: MainSense] = [:]             // key → its main meaning
    var mainIndex: [String: [String]] = [:]           // part of speech + piece of a main meaning → keys (in book order)
    var segsOf: [String: Set<String>] = [:]           // key → pieces of its Chinese meaning
    var posOf: [String: Set<String>] = [:]            // key → parts of speech
    var segIndex: [String: [String]] = [:]            // piece → keys (in book order)
}

/// The main meaning of a word, by part of speech: the first sense in the book, and the first one in the dictionary for the same part of speech.
/// Near-synonyms go by this alone. Later senses are too far out: pitch can mean throw, but nobody learning "pitch, tar" wants it next to toss
struct MainSense {
    var book: [String: Set<String>] = [:]       // n → pieces of the first sense in the book
    var head: [String: Set<String>] = [:]       // n → the very first piece in the dictionary
    var all: [String: Set<String>] = [:]        // the book's and the dictionary's first senses together

    init(book m: String, extra: [String]?) {
        let b = MainSense.first(m)
        for (p, w) in b { book[p] = Set(w) }
        all = book
        guard let ex = extra, ex.count > 5, !ex[5].isEmpty else { return }
        for (p, w) in MainSense.first(ex[5]) where b.isEmpty || b[p] != nil || b["?"] != nil {
            head[p] = Set(w.prefix(1))
            all[p, default: []].formUnion(w)
        }
    }

    /// The first sense of each part of speech, cut into pieces: "v. 扔，抛；颠簸 n. 投掷" → v: 扔 / 抛, n: 投掷. "?" when the book gives no part of speech
    static func first(_ s: String) -> [String: [String]] {
        let u = Array(s.utf16), n = u.count
        var out: [String: [String]] = [:]
        var pos = "?", open = true, depth = 0
        var waiting: [String] = []          // "n./v. 争论": the noun shares the meaning after the verb
        var piece: [UInt16] = [], got: [String] = []
        func endPiece() {
            if !piece.isEmpty, let p = tidy(piece) { got.append(p) }
            piece.removeAll(keepingCapacity: true)
        }
        func endSense() {
            endPiece()
            if open && !got.isEmpty {
                for q in waiting + [pos] where out[q] == nil { out[q] = got }
                waiting = []
                open = false
            }
            got = []
        }
        var i = 0
        while i < n {
            let c = u[i]
            switch c {
            case 0x28, 0xFF08, 0x5B, 0xFF3B, 0x7B, 0xFF5B, 0x3010, 0x3014, 0x3C: depth += 1                     // ( （ [ ［ { ｛ 【 〔 <
            case 0x29, 0xFF09, 0x5D, 0xFF3D, 0x7D, 0xFF5D, 0x3011, 0x3015, 0x3E: depth = max(0, depth - 1)      // and their closing ones
            case 0x3B, 0xFF1B:                                                                                  // ; ；
                endSense()
                depth = 0
            case 0x0A:
                endSense()
                depth = 0
                pos = ""
                open = false
                waiting = []
            case 0x4E00...0x9FFF:
                if depth == 0 && open { piece.append(c) }
            case 0x41...0x5A, 0x61...0x7A:
                var j = i
                while j < n, (0x41...0x5A).contains(u[j]) || (0x61...0x7A).contains(u[j]) { j += 1 }
                if depth == 0, let p = partOfSpeech(String(decoding: u[i..<j], as: UTF16.self)) {
                    var k = j
                    while k < n, u[k] == 0x20 { k += 1 }
                    let dot = k < n && (u[k] == 0x2E || u[k] == 0xFF0E)
                    if dot || k < n && (0x4E00...0x9FFF).contains(u[k]) && k == j && p.count <= 3 {
                        endSense()
                        if open && pos != "?" { waiting.append(pos) }
                        pos = p
                        open = out[p] == nil
                        i = dot ? k + 1 : j
                        continue
                    }
                }
                endPiece()
                i = j
                continue
            default: if depth == 0 { endPiece() }
            }
            i += 1
        }
        endSense()
        return out
    }

    private static func partOfSpeech(_ w: String) -> String? {
        switch w.lowercased() {
        case "v", "vt", "vi": return "v"
        case "a", "adj": return "adj"
        case "n": return "n"
        case "adv": return "adv"
        case "prep", "conj", "pron", "num", "int", "aux": return w.lowercased()
        default: return nil
        }
    }

    /// 稳定的 → 稳定, 使恐惧 → 恐惧
    private static func tidy(_ u: [UInt16]) -> String? {
        var c = u[...]
        if c.count > 1, let l = c.last, l == 0x7684 || l == 0x5730 { c = c.dropLast() }
        if c.count > 2, c.first == 0x4F7F, c.dropFirst().first != 0x7528 { c = c.dropFirst() }
        return c.isEmpty ? nil : String(decoding: c, as: UTF16.self)
    }

    /// Whether two words have the same main meaning in the same part of speech. The notes only list words that belong together,
    /// so one telling character is enough there (特性, 特征), or both matching what the notes say they share. Otherwise two neighbouring characters have to match
    func near(_ o: MainSense, noted: Set<String>? = nil) -> Bool {
        for (p, a) in all {
            for (q, b) in o.all where p == q || p == "?" || q == "?" {
                if MainSense.share(a, b) { return true }
                guard let t = noted else { continue }
                if !MainSense.telling(a).isDisjoint(with: MainSense.telling(b)) { return true }
                if MainSense.share(a, t) && MainSense.share(b, t) { return true }
            }
        }
        return false
    }

    private static func share(_ a: Set<String>, _ b: Set<String>) -> Bool { !pairs(a).isDisjoint(with: pairs(b)) }

    private static func pairs(_ ws: Set<String>) -> Set<String> {
        var out = Set<String>()
        for w in ws {
            let c = Array(w)
            if c.count == 1 { out.insert(w) } else { for i in 1..<c.count { out.insert(String(c[i - 1...i])) } }
        }
        return out
    }

    /// Characters too common to say anything about the meaning
    private static let filler = Set("人物的不动大子用一有出小成地为者作于上事性对到下得起部会面可在")
    private static func telling(_ ws: Set<String>) -> Set<Character> { Set(ws.joined()).subtracting(filler) }
}

/// Look-alikes, sound-alikes and near-synonyms. Every word listed comes from the current book.
/// - Alike: pairs from a list of commonly confused words (only if both are in the book), plus ones found automatically: a letter or two apart,
///     or alike as a whole in sound and spelling (see WordShape)
/// - Near-synonyms: words in the book with the same main meaning (see MainSense). The dictionary's notes and synonyms suggest them, and so does the same Chinese phrase
enum Similar {

    // MARK: - Index (follows the book: rebuilt after switching or importing; main thread only)

    private static var idx = SimIndex()
    private static var lookCache: [String: [String]] = [:]
    private static var nearCache: [String: [String]] = [:]

    static func index(_ store: Store) -> SimIndex {
        if idx.stamp != store.indexStamp {
            idx = makeIndex(store)
            lookCache = [:]
            nearCache = [:]
        }
        return idx
    }

    private static func makeIndex(_ store: Store) -> SimIndex {
        var x = SimIndex()
        x.stamp = store.indexStamp
        for (n, k) in store.keys.enumerated() {
            guard let it = store.byKey[k] else { continue }
            x.order.append(k)
            x.orderOf[k] = n
            x.wordOf[k] = it.w
            let lw = it.w.lowercased()
            x.keyOfLower[lw] = k
            if !lw.contains(" ") && !lw.contains("-"), lw.count >= 3 {
                let b = Array(lw.utf8)
                let i = x.singles.count
                x.singles.append((k, b))
                x.byFirst[b[0], default: []].append(i)
                if b.count >= 5 { x.byTail[String(lw.suffix(5)), default: []].append(i) }
                if let sh = WordShape(lw, book: it.p, extra: store.extra(k)) {
                    x.shapeAt[k] = x.shapes.count
                    for c in sh.starts { x.byStart[c, default: []].append(x.shapes.count) }
                    x.shapes.append((k, sh))
                }
            }
            let (segs, pos) = parseMeaning(it.m)
            x.meaningOf[k] = it.m
            x.segsOf[k] = segs
            x.posOf[k] = pos
            for sg in segs { x.segIndex[sg, default: []].append(k) }
            let main = MainSense(book: it.m, extra: store.extra(k))
            x.mainOf[k] = main
            for (p, ws) in main.all { for w in ws { x.mainIndex[p + w, default: []].append(k) } }
        }
        return x
    }

    // MARK: - For the answer page (main thread, cached)

    static func lookAlike(_ k: String, store: Store) -> [WordItem] {
        let x = index(store)
        if lookCache[k] == nil { lookCache[k] = lookKeys(x, k) }
        return (lookCache[k] ?? []).compactMap { store.byKey[$0] }
    }

    /// Words that answer the same Chinese meaning with the same number of letters (baggage for luggage), in plain letters.
    /// The spelling page can't tell from the meaning alone which one is asked for, so typing one of these isn't a mistake
    static func twins(_ k: String, store: Store) -> Set<String> {
        let x = index(store)
        guard let w = x.wordOf[k] else { return [] }
        let me = SpellTarget(w).letters
        let mine = x.posOf[k] ?? []
        func fits(_ ok: String) -> Bool {       // affect is a verb and effect a noun: the page shows which is meant
            let p = x.posOf[ok] ?? []
            return mine.isEmpty || p.isEmpty || !p.isDisjoint(with: mine)
        }
        var out: [String] = []
        for sg in x.segsOf[k] ?? [] {
            out += (x.segIndex[sg] ?? []).filter { $0 != k && fits($0) }.compactMap { x.wordOf[$0] }
        }
        if let ex = store.extra(k), ex.count > 8 {
            for s in ex[8].split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                if let ok = x.keyOfLower[s.lowercased()], !fits(ok) || !sameSense(x, k, ok) { continue }
                out.append(s)
            }
        }
        return Set(out.map { SpellTarget($0).letters }.filter { $0.count == me.count && $0 != me })
    }

    static func nearMeaning(_ k: String, store: Store) -> [WordItem] {
        let x = index(store)
        // The dictionary's data may arrive after the card is first shown
        let ex = store.extra(k), id = k + "\t\((ex?.count ?? 0) > 8 ? ex![5].count + ex![7].count + ex![8].count : 0)"
        if nearCache[id] == nil { nearCache[id] = nearKeys(x, k, extra: ex) }
        return (nearCache[id] ?? []).compactMap { store.byKey[$0] }
    }

    /// Usage notes with at least two words in the book (including this one): shared meaning + how each word is used
    static func discrimination(_ k: String, store: Store) -> [(tran: String, usages: [(item: WordItem, usage: String)])] {
        let x = index(store)
        return discGroups(x, k, extra: store.extra(k)).map { g in
            (tran: g.tran, usages: g.usages.compactMap { u in store.byKey[u.k].map { (item: $0, usage: u.usage) } })
        }
    }

    // MARK: - Look-alikes and sound-alikes (pure functions, can run in the background)

    /// The words most easily taken for this one, closest first
    static func lookKeys(_ x: SimIndex, _ k: String, limit: Int = 6) -> [String] {
        guard let w = x.wordOf[k] else { return [] }
        let lw = w.lowercased()
        let a = Array(lw.utf8)
        // 1. The list of commonly confused words (both in the book)
        var out: [String] = []
        for o in CONFUSABLE_INDEX[lw] ?? [] {
            if let ok = x.keyOfLower[o], ok != k, !out.contains(ok) { out.append(ok) }
        }
        guard a.count >= 3 && !lw.contains(" ") && !lw.contains("-") else { return Array(out.prefix(limit)) }
        // 2. Found automatically in the book
        var scored: [(sc: Double, k: String)] = alikes(x, k).filter { !out.contains($0.k) }
        if a.count >= 5 {       // inhibit / exhibit: only the beginning differs
            for i in x.byTail[String(lw.suffix(5))] ?? [] {
                let (ok, b) = x.singles[i]
                if ok == k || out.contains(ok) || scored.contains(where: { $0.k == ok }) { continue }
                if formScore(a, b) != nil && !sameFamily(a, b) { scored.append((0.3, ok)) }
            }
        }
        if a.count == 3 && lw.allSatisfy({ $0.isLetter }) && out.count + scored.count < limit {
            // Three-letter words (rug / rod / rid / rub) get confused as soon as the first letter matches
            for i in x.byFirst[a[0]] ?? [] {
                let (ok, b) = x.singles[i]
                guard ok != k, b.count == 3, !out.contains(ok), !scored.contains(where: { $0.k == ok }) else { continue }
                scored.append((1 + (a[1] != b[1] ? 1 : 0) + (a[2] != b[2] ? 1.5 : 0), ok))
            }
        }
        scored.sort { ($0.sc, x.orderOf[$0.k] ?? 0) < ($1.sc, x.orderOf[$1.k] ?? 0) }
        return Array((out + scored.map(\.k)).prefix(limit))
    }

    /// Every word in the book close enough to this one to be mixed up with it, in no particular order. 0 = as close as it gets
    private static func alikes(_ x: SimIndex, _ k: String, onlyLater: Bool = false) -> [(sc: Double, k: String)] {
        guard let me = x.shapeAt[k] else { return [] }
        let mine = x.shapes[me].s
        var out: [(sc: Double, k: String)] = []
        for (n, c) in mine.starts.enumerated() {
            for i in x.byStart[c] ?? [] where i != me && (!onlyLater || i > me) {
                let o = x.shapes[i]
                if n > 0 && mine.starts[..<n].contains(where: { o.s.starts.contains($0) }) { continue }      // already compared
                if let sc = closeness(mine, o.s) { out.append((sc, o.k)) }
            }
        }
        return out
    }

    private static func closeness(_ s1: WordShape, _ s2: WordShape) -> Double? {
        let a = s1.letters, b = s2.letters
        guard let (spelled, whole) = s1.compare(s2) else { return nil }
        var best = whole
        if a[0] == b[0] {
            if spelled < 0.36, let f = formScore(a, b) { best = min(best ?? 9, f < 1 ? 0.12 : 0.22) }
            if a.count == 3 && b.count == 3 && a[2] == b[2] { best = min(best ?? 9, 0.3) }
        }
        guard best != nil, !sameFamily(a, b) else { return nil }
        // Compass words and the like: a whole meaningful part of a long word is swapped, so nobody misreads them
        if a.count >= 8 && b.count >= 8 && (a.suffix(4) == EAST || a.suffix(4) == WEST) { return nil }
        return best
    }
    private static let EAST = ArraySlice(Array("east".utf8)), WEST = ArraySlice(Array("west".utf8))

    /// One word with those it gets mixed up with, itself first. With `needs`, words known well make room for the others,
    /// but the two closest stay at the end: a new word is often taken for one already known (vest for vase)
    static func around(_ x: SimIndex, _ k: String, size: Int = 6, needs: ((String) -> Bool)? = nil) -> Group? {
        var ks = lookKeys(x, k, limit: needs == nil ? size - 1 : 20)
        if let needs = needs {
            let known = Array(ks.filter { !needs($0) }.prefix(2))
            ks = ks.filter(needs).prefix(size - 1 - known.count) + known
        }
        return ks.isEmpty ? nil : Group(id: "A" + k, title: "", keys: [k] + ks, discFrom: nil)
    }

    /// How alike two words look: nil = not at all; smaller means more alike
    private static func formScore(_ a: [UInt8], _ b: [UInt8]) -> Double? {
        let la = a.count, lb = b.count
        guard abs(la - lb) <= 2 else { return nil }
        let short = min(la, lb), long = max(la, lb)
        guard short >= 3 else { return nil }
        let d = distance(a, b, cap: 3)
        let p = commonPrefix(a, b), s = commonSuffix(a, b)
        let swap01 = a[0] == b[1] && a[1] == b[0]
        if d == 1 {
            if a[0] != b[0] && !swap01 { return nil }
            if short <= 4 && (la != lb || p == 0) { return nil }
            return 1 - Double(p + s) / 100
        }
        if d == 2 {
            if short < 7 { return nil }
            if p + s < long - 2 { return nil }
            if a[0] != b[0] && s < 5 { return nil }
            return 2 - Double(p + s) / 100
        }
        return nil
    }

    /// Edit distance (swapping two neighbouring letters counts as one step); stops early above cap
    private static func distance(_ a: [UInt8], _ b: [UInt8], cap: Int) -> Int {
        let la = a.count, lb = b.count
        if abs(la - lb) > cap { return cap + 1 }
        if la == 0 || lb == 0 { return max(la, lb) }
        var prev2 = [Int](repeating: 0, count: lb + 1)
        var prev = Array(0...lb)
        var cur = [Int](repeating: 0, count: lb + 1)
        for i in 1...la {
            cur[0] = i
            var rowMin = cur[0]
            for j in 1...lb {
                let c = a[i - 1] == b[j - 1] ? 0 : 1
                var v = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c)
                if i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] {
                    v = min(v, prev2[j - 2] + 1)
                }
                cur[j] = v
                rowMin = min(rowMin, v)
            }
            if rowMin > cap { return cap + 1 }
            prev2 = prev
            prev = cur
        }
        return prev[lb]
    }

    private static func commonPrefix(_ a: [UInt8], _ b: [UInt8]) -> Int {
        var n = 0
        while n < a.count && n < b.count && a[n] == b[n] { n += 1 }
        return n
    }

    private static func commonSuffix(_ a: [UInt8], _ b: [UInt8]) -> Int {
        var n = 0
        while n < a.count && n < b.count && a[a.count - 1 - n] == b[b.count - 1 - n] { n += 1 }
        return n
    }

    private static let SUFFIXES: Set<String> = ["s", "es", "ed", "d", "ing", "er", "ers", "or", "ors", "ly", "al", "ion", "ions",
        "ive", "ment", "ness", "ity", "ic", "ical", "ous", "able", "ible", "ist", "ism", "ize", "ise", "ance", "ence",
        "ant", "ent", "y", "ry", "ary", "ory", "ure", "ate", "tion", "ation", "e"]

    /// Same root with different suffixes (act / active / action): derived words, not look-alikes
    private static func sameFamily(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        let (s, l) = a.count <= b.count ? (a, b) : (b, a)
        var k = s.count
        while k >= max(4, s.count - 3) {
            if l.count >= k && Array(l[0..<k]) == Array(s[0..<k]) {
                let ra = String(decoding: s[k...], as: UTF8.self)
                let rb = String(decoding: l[k...], as: UTF8.self)
                let okA = ra.isEmpty || SUFFIXES.contains(ra)
                let okB = rb.isEmpty || SUFFIXES.contains(rb) || SUFFIXES.contains { rb.hasSuffix($0) && $0.count >= 2 }
                if okA && okB { return true }
            }
            k -= 1
        }
        return false
    }

    /// Words derived from the same root (acquire / acquisition): not near-synonyms, and never in the same group
    private static func family(_ x: SimIndex, _ k1: String, _ k2: String) -> Bool {
        guard let w1 = x.wordOf[k1], let w2 = x.wordOf[k2] else { return false }
        let a = Array(w1.lowercased().utf8), b = Array(w2.lowercased().utf8)
        return commonPrefix(a, b) >= min(5, min(a.count, b.count) - 1) || sameFamily(a, b)
    }

    // MARK: - Near-synonyms (pure functions)

    static func nearKeys(_ x: SimIndex, _ k: String, extra: [String]?, limit: Int = 4) -> [String] {
        guard x.wordOf[k] != nil else { return [] }
        let main = MainSense(book: x.meaningOf[k] ?? "", extra: extra)
        var out: [String] = []
        func add(_ ok: String) {
            guard ok != k, !out.contains(ok), x.wordOf[ok] != nil, !family(x, k, ok), !unlike(x, k, ok) else { return }
            out.append(ok)
        }
        // 1. Words in the dictionary's notes that are also in the book
        for g in discGroups(x, k, extra: extra) {
            for u in g.usages { add(u.k) }
        }
        // 2. The dictionary's synonyms that are also in the book
        for s in (extra.map { $0.count > 8 ? $0[8] : "" } ?? "").split(separator: ",") {
            guard let ok = x.keyOfLower[s.trimmingCharacters(in: .whitespaces).lowercased()], let o = x.mainOf[ok] else { continue }
            if main.near(o) { add(ok) }
        }
        // 3. Words whose main meaning is the same phrase: in the book for both, or in the book for one and first in the dictionary for the other
        var found: [String: Int] = [:]
        for (p, ws) in main.all {
            for w in ws where w.count > 1 {
                let a = main.book[p]?.contains(w) == true
                for ok in x.mainIndex[p + w] ?? [] where ok != k {
                    let b = x.mainOf[ok]?.book[p]?.contains(w) == true
                    guard a && b || a && x.mainOf[ok]?.head[p]?.contains(w) == true || b && main.head[p]?.contains(w) == true else { continue }
                    found[ok] = max(found[ok] ?? 0, a && b ? 2 : 1)
                }
            }
        }
        for ok in found.keys.sorted(by: { (-found[$0]!, x.orderOf[$0] ?? 0) < (-found[$1]!, x.orderOf[$1] ?? 0) }) { add(ok) }
        return Array(out.prefix(limit))
    }

    /// Pairs that share a Chinese word but not a main meaning (see UNLIKE)
    private static func unlike(_ x: SimIndex, _ a: String, _ b: String) -> Bool {
        guard let w = x.wordOf[a]?.lowercased(), let v = x.wordOf[b]?.lowercased() else { return false }
        return UNLIKE.contains(w < v ? w + " " + v : v + " " + w)
    }

    /// For the spelling page: whether two words have something in common in the book, in the same part of speech. That page shows the book's whole meaning, so every sense counts
    private static func sameSense(_ x: SimIndex, _ k: String, _ o: String) -> Bool {
        let theirs = x.posOf[o] ?? [], pos = x.posOf[k] ?? []
        guard theirs.isEmpty || pos.isEmpty || !theirs.isDisjoint(with: pos) else { return false }
        let a = pairs(x.meaningOf[k] ?? ""), b = pairs(x.meaningOf[o] ?? "")
        return a.isEmpty || b.isEmpty || !a.isDisjoint(with: b)      // no Chinese meaning to go by: trust the dictionary
    }

    /// Every two neighbouring characters of a Chinese meaning, sense by sense; a sense of one character counts as it is
    private static func pairs(_ m: String) -> Set<String> {
        var out = Set<String>()
        for part in m.split(whereSeparator: { c in !c.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) } }) {
            var c = Array(part)
            if c.count > 1, let l = c.last, l == "的" || l == "地" { c.removeLast() }
            if c.count == 1 { out.insert(String(c)) } else { for i in 1..<c.count { out.insert(String(c[i - 1...i])) } }
        }
        return out
    }

    /// The dictionary's notes stored in extra[7] (JSON), keeping only words in the book with the same main meaning as this one; at least two in total, this word included
    static func discGroups(_ x: SimIndex, _ k: String, extra: [String]?) -> [(tran: String, usages: [(k: String, usage: String)])] {
        guard x.wordOf[k] != nil, let ex = extra, ex.count > 7, !ex[7].isEmpty,
              let data = ex[7].data(using: .utf8),
              let groups = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        let main = MainSense(book: x.meaningOf[k] ?? "", extra: extra)
        var out: [(tran: String, usages: [(k: String, usage: String)])] = []
        for g in groups {
            let tran = g["t"] as? String ?? "", shared = Set((MainSense.first(tran)["?"] ?? []))
            var rows: [(k: String, usage: String)] = []
            var hasMe = false
            for u in (g["u"] as? [[String]]) ?? [] where u.count == 2 {
                let lw = u[0].lowercased()
                guard let ok = x.keyOfLower[lw] else { continue }
                if ok == k { hasMe = true } else {
                    guard let o = x.mainOf[ok], main.near(o, noted: shared), !unlike(x, k, ok) else { continue }
                }
                if !rows.contains(where: { r in r.k == ok }) { rows.append((k: ok, usage: u[1])) }
            }
            if hasMe && rows.count >= 2 { out.append((tran: tran, usages: rows)) }
        }
        return out
    }

    // MARK: - Compare book: groups all look-alikes and near-synonyms in the book (runs in the background)

    struct Group: Identifiable {
        let id: String
        let title: String           // near-synonyms: the Chinese meaning they share
        var keys: [String]
        let discFrom: String?       // which word's data the usage notes come from (near-synonyms only)
        /// Words that look or sound alike; anything else is a near-synonym group
        var isLook: Bool { title.isEmpty && discFrom == nil }

        /// What is left to compare: words known well leave the group, and the group goes once nobody in it needs it.
        /// With a single word left, two known ones stay beside it. Usage notes speak about each other, so those groups stay whole
        func left(_ needs: (String) -> Bool) -> Group? {
            let low = keys.filter(needs)
            if low.isEmpty { return nil }
            var g = self
            if discFrom == nil && low.count < keys.count { g.keys = low.count > 1 ? low : low + keys.filter { $0 != low[0] }.prefix(2) }
            return g
        }
    }

    static func buildBook(_ x: SimIndex, extras: [String: [String]]) -> (look: [Group], near: [Group]) {
        (lookGroups(x), nearGroups(x, extras))
    }

    /// Groups for reading through the book: each word joins one group only. Merge from the most alike pair outwards; every member must resemble at least half the group, six words at most.
    /// The word in the middle, the one most like all the others, comes first. (For everything close to one word, see around)
    private static func lookGroups(_ x: SimIndex) -> [Group] {
        var pairs: [(sc: Double, a: String, b: String)] = []
        var edge: [String: [String: Double]] = [:]
        func at(_ k: String) -> Int { x.orderOf[k] ?? 0 }
        for k in x.order {
            var close = alikes(x, k, onlyLater: true).filter { $0.sc <= 0.3 }
            for o in CONFUSABLE_INDEX[x.wordOf[k]?.lowercased() ?? ""] ?? [] {
                guard let ok = x.keyOfLower[o], at(k) < at(ok) else { continue }
                close.removeAll { $0.k == ok }
                close.append((0, ok))
            }
            for (sc, o) in close {
                edge[k, default: [:]][o] = sc
                edge[o, default: [:]][k] = sc
                pairs.append((sc, k, o))
            }
        }
        pairs.sort { ($0.sc, at($0.a), at($0.b)) < ($1.sc, at($1.a), at($1.b)) }
        var home: [String: Int] = [:]
        var box: [[String]] = []
        for p in pairs {
            let ga = home[p.a].map { box[$0] } ?? [p.a], gb = home[p.b].map { box[$0] } ?? [p.b]
            if let i = home[p.a], i == home[p.b] { continue }
            let all = ga + gb
            guard all.count <= 6 else { continue }
            let close = all.allSatisfy { k in
                all.filter { $0 != k && edge[k]?[$0] != nil }.count * 2 >= all.count - 1
            }
            guard close else { continue }
            if let i = home[p.a] { box[i] = [] }
            if let i = home[p.b] { box[i] = [] }
            for k in all { home[k] = box.count }
            box.append(all)
        }
        return box.filter { $0.count >= 2 }
            .map { g -> [String] in
                func far(_ k: String) -> Double { g.reduce(0) { $0 + ($1 == k ? 0 : edge[k]?[$1] ?? 0.5) } }
                let mid = g.min { (far($0), at($0)) < (far($1), at($1)) }!
                return [mid] + g.filter { $0 != mid }.sorted { (edge[mid]?[$0] ?? 0.5, at($0)) < (edge[mid]?[$1] ?? 0.5, at($1)) }
            }
            .sorted { at($0[0]) < at($1[0]) }
            .map { Group(id: "L" + $0.joined(separator: "|"), title: "", keys: $0, discFrom: nil) }
    }

    /// Near-synonyms: those with usage notes go together with their differences; the rest are grouped by a Chinese phrase that is the main meaning of each, with matching parts of speech.
    /// A small group fully contained in a larger one is merged into it (航海 ⊂ 航行)
    private static func nearGroups(_ x: SimIndex, _ extras: [String: [String]]) -> [Group] {
        struct Raw { var titles: [String]; var keys: [String]; var disc: String? }
        func at(_ k: String) -> Int { x.orderOf[k] ?? 0 }
        var raws: [Raw] = []
        for k in x.order {
            for g in discGroups(x, k, extra: extras[k]) {
                raws.append(Raw(titles: g.tran.isEmpty ? [] : [g.tran], keys: g.usages.map { $0.k }, disc: k))
            }
        }
        for id in x.mainIndex.keys.sorted() {
            guard let p = ["adj", "adv", "n", "v"].first(where: { id.hasPrefix($0) }) else { continue }
            let sg = String(id.dropFirst(p.count))
            let ks = (x.mainIndex[id] ?? []).filter { x.mainOf[$0]?.book[p]?.contains(sg) == true || x.mainOf[$0]?.head[p]?.contains(sg) == true }
            guard sg.count > 1, ks.count >= 2 && ks.count <= 7, ks.contains(where: { x.mainOf[$0]?.book[p]?.contains(sg) == true }) else { continue }
            var members: [String] = []
            for k in ks where !members.contains(where: { family(x, $0, k) || unlike(x, $0, k) }) { members.append(k) }
            if members.count >= 2 { raws.append(Raw(titles: [sg], keys: members, disc: nil)) }
        }
        raws.sort { a, b in
            if (a.disc != nil) != (b.disc != nil) { return a.disc != nil }
            if a.keys.count != b.keys.count { return a.keys.count > b.keys.count }
            return (at(a.keys[0]), a.titles.first ?? "") < (at(b.keys[0]), b.titles.first ?? "")
        }
        var kept: [Raw] = []
        var sets: [Set<String>] = []
        for r in raws {
            let set = Set(r.keys)
            if let i = sets.firstIndex(where: { set.isSubset(of: $0) }) {
                for t in r.titles where kept[i].titles.count < 3 && !kept[i].titles.contains(where: { $0.contains(t) || t.contains($0) }) {
                    kept[i].titles.append(t)
                }
                continue
            }
            kept.append(r)
            sets.append(set)
        }
        return kept.map { r in
            let ks = r.keys.sorted { at($0) < at($1) }
            return Group(id: "N" + ks.joined(separator: "|"), title: r.titles.joined(separator: " / "), keys: ks, discFrom: r.disc)
        }
        .sorted { (at($0.keys[0]), $0.id) < (at($1.keys[0]), $1.id) }
    }

    // MARK: - Splitting a Chinese meaning into pieces

    private static let posRegex = try! NSRegularExpression(pattern: "\\b(?:n|v|vt|vi|adj|adv|a|prep|conj|pron|num|int|interj|abbr|pl|aux)\\.")

    private static func parseMeaning(_ m: String) -> (Set<String>, Set<String>) {
        var pos = Set<String>()
        let ns = m as NSString
        for r in posRegex.matches(in: m, range: NSRange(location: 0, length: ns.length)) {
            var p = ns.substring(with: r.range).dropLast().lowercased()
            if p == "vt" || p == "vi" { p = "v" }
            if p == "a" { p = "adj" }
            pos.insert(p)
        }
        var text = posRegex.stringByReplacingMatches(in: m, range: NSRange(location: 0, length: ns.length), withTemplate: " ")
        text = removeBrackets(text)
        var segs = Set<String>()
        let seps = CharacterSet(charactersIn: "；;，,、/ \t\n")
        for raw in text.components(separatedBy: seps) {
            var s = raw.trimmingCharacters(in: CharacterSet(charactersIn: "…. "))
            // Strip leftover Latin letters at the start (as in "v获得") and a trailing 的 or 地
            while let f = s.unicodeScalars.first, f.isASCII { s.removeFirst() }
            if s.hasSuffix("的") || s.hasSuffix("地") { s.removeLast() }
            if s.count >= 2 && s.unicodeScalars.contains(where: { $0.value >= 0x4E00 && $0.value <= 0x9FFF }) {
                segs.insert(s)
            }
        }
        return (segs, pos)
    }

    private static func removeBrackets(_ s: String) -> String {
        var out = ""
        var depth = 0
        for c in s {
            if c == "(" || c == "（" || c == "[" { depth += 1; continue }
            if c == ")" || c == "）" || c == "]" { depth = max(0, depth - 1); continue }
            if depth == 0 { out.append(c) }
        }
        return out
    }

    // MARK: - The letters that differ between look-alikes (shown in red)

    /// Which letters of b are not in a: vest → v[a]s[e], confirm → conf[o]rm
    static func diff(_ a: String, _ b: String) -> Set<Int> {
        let x = Array(a.lowercased()), y = Array(b.lowercased())
        var n = [[Int]](repeating: [Int](repeating: 0, count: y.count + 1), count: x.count + 1)      // longest run of letters they have in common, from i and j on
        for i in stride(from: x.count - 1, through: 0, by: -1) {
            for j in stride(from: y.count - 1, through: 0, by: -1) {
                n[i][j] = x[i] == y[j] ? n[i + 1][j + 1] + 1 : max(n[i + 1][j], n[i][j + 1])
            }
        }
        var out = Set(y.indices), i = 0, j = 0
        while i < x.count && j < y.count {
            if x[i] == y[j] {
                out.remove(j)
                i += 1
                j += 1
            } else if n[i + 1][j] >= n[i][j + 1] { i += 1 } else { j += 1 }
        }
        return out
    }
}

/// Commonly confused look-alikes, one group per line. Shown only when both words are in the current book
private let CONFUSABLE_GROUPS: [String] = [
    "adapt adopt adept", "affect effect", "accept except expect", "access assess excess", "advice advise",
    "allusion illusion delusion", "altitude attitude aptitude latitude", "assure ensure insure", "beside besides",
    "breath breathe", "cite site sight", "command commend", "complement compliment",
    "conscience conscious conscientious", "continual continuous", "council counsel", "credible credulous creditable",
    "decent descent dissent", "desert dessert", "device devise", "diary dairy", "economic economical",
    "eminent imminent", "emigrate immigrate migrate", "envelop envelope", "especially specially", "expand expend",
    "expansive expensive", "extend extent", "farther further", "formally formerly", "historic historical",
    "human humane", "imaginary imaginative imaginable", "industrial industrious", "intensive intense",
    "later latter", "lay lie", "lose loose", "loss lost", "moral morale", "personal personnel", "precede proceed",
    "principal principle", "quiet quite quit", "respectful respective respectable", "sensible sensitive",
    "social sociable", "stationary stationery", "statue stature statute status", "successful successive",
    "than then", "through thorough though thought", "vocation vacation", "weather whether", "wander wonder",
    "alternate alternative", "comprehensive comprehensible", "considerable considerate", "classic classical",
    "electric electrical electronic", "efficient effective", "exhausted exhaustive", "literal literary literate",
    "practical practicable", "regretful regrettable", "childish childlike", "confident confidential",
    "contagious infectious", "compose comprise", "inquire acquire require", "rise raise arise arouse",
    "fiscal physical", "massive passive", "assent ascent accent", "adverse averse", "affluent effluent",
    "allude elude", "cereal serial", "discreet discrete", "elicit illicit", "eligible illegible",
    "explicit implicit", "hoard horde", "ingenious ingenuous", "perspective prospective", "persecute prosecute",
    "precedent president", "prescribe proscribe", "deprive derive", "deceive receive perceive conceive",
    "contract contact", "convey convert", "decline recline incline", "deduce deduct", "deflect reflect",
    "evolve involve revolve", "expire inspire aspire respire", "extinct distinct instinct",
    "impose expose oppose propose dispose", "inflate deflate", "compel expel propel dispel repel",
    "transmit transit", "vary very", "abroad aboard", "peace piece", "role roll", "steal steel", "waste waist",
    "alter altar", "brake break", "coarse course", "flour flower", "plain plane", "vain vein", "dual duel",
    "pray prey", "route rout", "reign rein", "medal metal meddle", "dose doze", "quantity quality",
    "addition edition", "affection affectation", "assistance assistants", "attendance attendants",
    "biannual biennial", "capital capitol", "collision collusion", "consistent constant", "corps corpse",
    "eruption irruption", "ethic ethnic", "excite exit", "familiar similar", "habit habitat", "inhabit inhibit",
    "invaluable valuable", "marital martial", "observation observance", "ordinance ordnance",
    "preposition proposition", "prosecute prostitute", "recent resent", "sensual sensuous", "track trace",
    "urban urbane", "veracity voracity", "wreck wreak", "absorb adsorb", "abstract abstracts",
    "accident incident", "adjoin adjourn", "conform confirm", "consent content context contest",
    "contemporary temporary", "contend content", "declaim disclaim", "defuse diffuse", "depository repository",
    "detract distract", "disburse disperse", "emission omission", "endemic epidemic pandemic",
    "erupt disrupt corrupt", "exceed excess", "exercise exorcise", "flair flare", "forth fourth",
    "genius genus", "hanger hangar", "immoral immortal", "incidence incidents", "insight incite",
    "interstate intrastate", "lightening lightning", "loath loathe", "lone loan", "maize maze",
    "mediate meditate", "naval navel", "ordinal original", "palate palette", "pedal peddle",
    "populace populous", "pore pour", "prophecy prophesy", "rational rationale", "residence residents",
    "sewage sewerage", "stimulant stimulus", "suite sweet", "taught taut", "vial vile", "wave waive",
]

/// Each word → the others in its group
private let CONFUSABLE_INDEX: [String: [String]] = {
    var m: [String: [String]] = [:]
    for line in CONFUSABLE_GROUPS {
        let ws = line.split(separator: " ").map(String.init)
        for w in ws {
            for o in ws where o != w && !(m[w]?.contains(o) ?? false) {
                m[w, default: []].append(o)
            }
        }
    }
    return m
}()

/// Pairs the rules let through because they share a Chinese word, though nobody would call them similar:
/// one of them has it only as a side meaning, or the Chinese word itself has two meanings (出口: export and exit)
let UNLIKE: Set<String> = {
    let table = """
    acquire patent, admire impress, adorn deck, adventure gamble, adventure hazard, affect decide, arrange dispose,
    assign dispose, attain patent, attitude contention, authority specialist, awesome eminent, awesome horrible,
    awesome terrible, backup favour, barrier rub, basic radical, behalf delegate, biology creature, blame burden, blame duty,
    blame obligation, block loaf, bolt lightning, bore burden, bother rub, burden duty, canteen kettle, career enterprise,
    catalogue content, cause sake, cease shutter, chamber indoor, chance turn, chart schedule, climb scale, coach supervise,
    coach truck, comprehend digest, conceal screen, concern matter, conduct pilot, confine dimension, confine extent,
    confine sphere, contemplate gaze, contemplate peer, contemplate pore, contemplate stare, content list,
    contention opinion, contention viewpoint, contingency potential, correspondent press, crack leak, cross object,
    cross oppose, cross resist, current tendency, current trend, dam dominate, dam harness, dam regulate, dam restrain,
    dash leap, dawn dusk, deal swap, decide influence, deck embellish, deck ornament, deem figure, deem perceive,
    derive patent, design engineer, design schedule, deter stem, differ object, digest understand, dimension sphere,
    diminish muffle, displace pinpoint, dispose exclude, dizzy reel, dominate harness, dominate regulate, ease temper,
    enact transit, entrance import, excessive multiple, exert invoke, exit export, expense spend, explain state,
    facilitate stimulate, federal joint, fence grid, figure happen, figure occur, figure perceive, figure regard,
    figure stature, first premier, fitness welfare, flavour style, foul mess, fraud liar, fundamental radical, gain patent,
    gap leak, gauge reckon, gaze pore, halt shutter, happen result, harness regulate, hasten stimulate, human mortal,
    hurdle rub, illuminate state, illustrate state, imitate model, impede stem, implement vehicle, insert sandwich,
    interest please, judge sentence, language term, layout placement, loaf wander, loudspeaker trumpet, mankind mortal,
    mechanism motor, medium secondary, mild minor, mimic model, mind skull, mitigate temper, moderate secondary,
    moderate temper, mount volcano, mountain volcano, muffle weaken, negative sceptical, objective sake, obstacle rub,
    obtain patent, occur result, opportunity turn, outlook point, overshadow screen, peak volcano, peer pore, pitch stadium,
    pore stare, protest suggest, pull trail, quit shutter, rudimentary superficial, sane sound, scout seek, stake stock,
    switch undo, tendency tide, tide trend, tool vehicle
    """
    return Set(table.split(whereSeparator: { $0 == "," || $0 == "\n" }).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty })
}()
