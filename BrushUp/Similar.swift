import Foundation

/// Index of the current book (a read-only value type, safe to hand to a background thread to build the compare book)
struct SimIndex {
    var stamp = -1
    var order: [String] = []                          // keys in book order
    var orderOf: [String: Int] = [:]
    var wordOf: [String: String] = [:]
    var singles: [(k: String, b: [UInt8])] = []       // single words (no spaces or hyphens)
    var byFirst: [UInt8: [Int]] = [:]
    var byTail: [String: [Int]] = [:]                 // same last 5 letters
    var keyOfLower: [String: String] = [:]            // lower-case word → key
    var meaningOf: [String: String] = [:]             // key → its Chinese meaning in the book
    var segsOf: [String: Set<String>] = [:]           // key → pieces of its Chinese meaning
    var posOf: [String: Set<String>] = [:]            // key → parts of speech
    var segIndex: [String: [String]] = [:]            // piece → keys (in book order)
}

/// Look-alikes and near-synonyms. Every word listed comes from the current book.
/// - Look-alikes: pairs from a list of commonly confused words (only if both are in the book), plus ones found automatically
///     (one letter apart, first two letters swapped, or long words differing in one short part in the middle)
/// - Near-synonyms: words that share a usage note, plus words whose Chinese meanings share a phrase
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
            }
            let (segs, pos) = parseMeaning(it.m)
            x.meaningOf[k] = it.m
            x.segsOf[k] = segs
            x.posOf[k] = pos
            for sg in segs { x.segIndex[sg, default: []].append(k) }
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
                if let ok = x.keyOfLower[s.lowercased()], !fits(ok) || !sameSense(x, k, ok, nil) { continue }     // only the book's meaning is on the spelling page
                out.append(s)
            }
        }
        return Set(out.map { SpellTarget($0).letters }.filter { $0.count == me.count && $0 != me })
    }

    static func nearMeaning(_ k: String, store: Store) -> [WordItem] {
        let x = index(store)
        if nearCache[k] == nil { nearCache[k] = nearKeys(x, k, extra: store.extra(k)) }
        return (nearCache[k] ?? []).compactMap { store.byKey[$0] }
    }

    /// Usage notes with at least two words in the book (including this one): shared meaning + how each word is used
    static func discrimination(_ k: String, store: Store) -> [(tran: String, usages: [(item: WordItem, usage: String)])] {
        let x = index(store)
        return discGroups(x, k, extra: store.extra(k)).map { g in
            (tran: g.tran, usages: g.usages.compactMap { u in store.byKey[u.k].map { (item: $0, usage: u.usage) } })
        }
    }

    // MARK: - Look-alikes (pure functions, can run in the background)

    static func lookKeys(_ x: SimIndex, _ k: String, limit: Int = 4) -> [String] {
        guard let w = x.wordOf[k] else { return [] }
        let lw = w.lowercased()
        let a = Array(lw.utf8)
        // Three-letter words (rug / rod / rid / rub) get confused as soon as the first letter matches, so list a few more
        let limit = a.count == 3 && lw.allSatisfy({ $0.isLetter }) ? 6 : limit
        var out: [String] = []
        // 1. The list of commonly confused words (both in the book)
        for o in CONFUSABLE_INDEX[lw] ?? [] {
            if let ok = x.keyOfLower[o], ok != k, !out.contains(ok) { out.append(ok) }
        }
        // 2. Found automatically in the book
        if a.count == 3 && lw.allSatisfy({ $0.isLetter }) {
            // Three-letter words: all with the same first letter count; one letter apart ranks higher, and the same last letter higher still
            var scored: [(Int, Int, String)] = []
            for i in x.byFirst[a[0]] ?? [] {
                let (ok, b) = x.singles[i]
                guard ok != k, b.count == 3, !out.contains(ok) else { continue }
                let h = (a[1] != b[1] ? 1 : 0) + (a[2] != b[2] ? 1 : 0)
                scored.append((h * 2 - (a[2] == b[2] ? 1 : 0), x.orderOf[ok] ?? 0, ok))
            }
            scored.sort { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
            for (_, _, ok) in scored where out.count < limit { out.append(ok) }
        } else if a.count >= 3 && !lw.contains(" ") && !lw.contains("-") {
            var cand = Set<Int>(x.byFirst[a[0]] ?? [])
            if a.count >= 5 { cand.formUnion(x.byTail[String(lw.suffix(5))] ?? []) }
            for i in x.byFirst[a[1]] ?? [] where x.singles[i].b.count > 1 && x.singles[i].b[1] == a[0] { cand.insert(i) }
            var scored: [(Double, Int, String)] = []
            for i in cand {
                let (ok, b) = x.singles[i]
                if ok == k || out.contains(ok) { continue }
                if let sc = formScore(a, b), !sameFamily(a, b) { scored.append((sc, x.orderOf[ok] ?? 0, ok)) }
            }
            scored.sort { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }
            for (_, _, ok) in scored where out.count < limit { out.append(ok) }
        }
        return Array(out.prefix(limit))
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
        var out: [String] = []
        func add(_ ok: String) {
            guard ok != k, !out.contains(ok), x.wordOf[ok] != nil, !family(x, k, ok) else { return }
            out.append(ok)
        }
        // 1. Words in the usage notes that are also in the book
        for g in discGroups(x, k, extra: extra) {
            for u in g.usages { add(u.k) }
        }
        // 2. Synonyms that are also in the book
        let listed = (extra.map { $0.count > 8 ? $0[8] : "" } ?? "").split(separator: ",")
            .compactMap { x.keyOfLower[$0.trimmingCharacters(in: .whitespaces).lowercased()] }
        for ok in listed where sameSense(x, k, ok, nil) { add(ok) }
        // 3. Words in the book whose Chinese meanings share a phrase (very common phrases don't count)
        var count: [String: Int] = [:]
        for sg in x.segsOf[k] ?? [] {
            let ks = x.segIndex[sg] ?? []
            if ks.count > 7 { continue }
            for ok in ks where ok != k { count[ok, default: 0] += 1 }
        }
        let myPos = x.posOf[k] ?? []
        let ranked = count.keys.sorted { a, b in
            if count[a]! != count[b]! { return count[a]! > count[b]! }
            let pa = !(x.posOf[a] ?? []).isDisjoint(with: myPos), pb = !(x.posOf[b] ?? []).isDisjoint(with: myPos)
            if pa != pb { return pa }
            return (x.orderOf[a] ?? 0) < (x.orderOf[b] ?? 0)
        }
        for ok in ranked { add(ok) }
        // 4. Synonyms for another sense of this word, one that only the dictionary gives
        for ok in listed where sameSense(x, k, ok, extra) { add(ok) }
        return Array(out.prefix(limit))
    }

    /// A dictionary lists synonyms for every sense of a word, however rare: soup for hasten, stomach for brook.
    /// Keep one only if its meaning in the book has something in common with this word, in the same part of speech
    static func sameSense(_ x: SimIndex, _ k: String, _ o: String, _ extra: [String]?) -> Bool {
        let mine = (x.meaningOf[k] ?? "") + " " + (extra.map { $0.count > 5 ? $0[5] : "" } ?? "")
        let theirs = x.posOf[o] ?? [], pos = parseMeaning(mine).1
        guard theirs.isEmpty || pos.isEmpty || !theirs.isDisjoint(with: pos) else { return false }
        let a = pairs(mine), b = pairs(x.meaningOf[o] ?? "")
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

    /// Usage notes stored in extra[7] (JSON), keeping only words in the book; this word must be among them, with at least two in total
    static func discGroups(_ x: SimIndex, _ k: String, extra: [String]?) -> [(tran: String, usages: [(k: String, usage: String)])] {
        guard let w = x.wordOf[k], let ex = extra, ex.count > 7, !ex[7].isEmpty,
              let data = ex[7].data(using: .utf8),
              let groups = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return [] }
        let me = w.lowercased()
        var out: [(tran: String, usages: [(k: String, usage: String)])] = []
        for g in groups {
            let tran = g["t"] as? String ?? ""
            var rows: [(k: String, usage: String)] = []
            var hasMe = false
            for u in (g["u"] as? [[String]]) ?? [] where u.count == 2 {
                let lw = u[0].lowercased()
                guard let ok = x.keyOfLower[lw] else { continue }
                if lw == me { hasMe = true }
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
        let keys: [String]
        let discFrom: String?       // which word's data the usage notes come from (near-synonyms only)
        /// Look-alike group; anything else is a near-synonym group
        var isLook: Bool { title.isEmpty && discFrom == nil }
    }

    static func buildBook(_ x: SimIndex, extras: [String: [String]]) -> (look: [Group], near: [Group]) {
        (lookGroups(x), nearGroups(x, extras))
    }

    /// A pair that is really easy to misread: from the confused-words list, or one letter apart with the same first letter. Smaller means more alike, nil = not a pair
    private static func confusing(_ x: SimIndex, _ k1: String, _ k2: String) -> Double? {
        guard let w1 = x.wordOf[k1]?.lowercased(), let w2 = x.wordOf[k2]?.lowercased() else { return nil }
        if CONFUSABLE_INDEX[w1]?.contains(w2) == true { return 0 }
        let a = Array(w1.utf8), b = Array(w2.utf8)
        // Compass words and the like: a whole meaningful part of a long word is swapped, so nobody misreads them
        if w1.count >= 8, w2.count >= 8, ["east", "west"].contains(where: { w1.hasSuffix($0) }) { return nil }
        guard let sc = formScore(a, b), !sameFamily(a, b) else {
            return a.count == 3 && b.count == 3 && a[0] == b[0] && a[2] == b[2] ? 1.5 : nil
        }
        // different first letters and two differences (climate / primate) don't count
        let swap01 = a[0] == b[1] && a[1] == b[0]
        if a[0] != b[0] && !swap01 { return nil }
        return sc
    }

    /// Look-alikes: each word joins one group only. Merge from the most alike pair outwards; a newcomer must resemble at least half the group, five words at most
    private static func lookGroups(_ x: SimIndex) -> [Group] {
        var pairs: [(sc: Double, a: String, b: String)] = []
        var edge: [String: [String: Double]] = [:]
        for k in x.order {
            var others = Set(lookKeys(x, k, limit: 8))
            if let w = x.wordOf[k]?.lowercased(), w.utf8.count == 3 {
                for i in x.byFirst[Array(w.utf8)[0]] ?? [] where x.singles[i].b.count == 3 { others.insert(x.singles[i].k) }
            }
            for o in others where o != k && edge[k]?[o] == nil {
                guard let sc = confusing(x, k, o) else { continue }
                edge[k, default: [:]][o] = sc
                edge[o, default: [:]][k] = sc
                pairs.append((sc, k, o))
            }
        }
        func at(_ k: String) -> Int { x.orderOf[k] ?? 0 }
        pairs.sort { ($0.sc, at($0.a), at($0.b)) < ($1.sc, at($1.a), at($1.b)) }
        var home: [String: Int] = [:]
        var box: [[String]] = []
        for p in pairs {
            let ga = home[p.a].map { box[$0] } ?? [p.a], gb = home[p.b].map { box[$0] } ?? [p.b]
            if let i = home[p.a], i == home[p.b] { continue }
            let all = ga + gb
            guard all.count <= 5 else { continue }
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
            .map { $0.sorted { at($0) < at($1) } }
            .sorted { at($0[0]) < at($1[0]) }
            .map { Group(id: "L" + $0.joined(separator: "|"), title: "", keys: $0, discFrom: nil) }
    }

    /// Near-synonyms: those with usage notes go together with their differences; the rest are grouped by a shared Chinese phrase, with matching parts of speech.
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
        for sg in x.segIndex.keys.sorted() {
            let ks = x.segIndex[sg] ?? []
            guard ks.count >= 2 && ks.count <= 7 else { continue }
            var members: [String] = []
            for k in ks where !members.contains(where: { family(x, $0, k) }) { members.append(k) }
            // Different parts of speech aren't interchangeable (drought is a noun, arid an adjective), so split by part of speech
            for pos in ["n", "v", "adj", "adv"] {
                let same = members.filter { x.posOf[$0]?.contains(pos) == true }
                if same.count >= 2 { raws.append(Raw(titles: [sg], keys: same, disc: nil)) }
            }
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

    /// Returns the part of b that differs from a (after removing the common start and end)
    static func diffRange(_ a: String, _ b: String) -> Range<Int>? {
        let x = Array(a.lowercased()), y = Array(b.lowercased())
        var p = 0
        while p < x.count && p < y.count && x[p] == y[p] { p += 1 }
        var s = 0
        while s < x.count - p && s < y.count - p && x[x.count - 1 - s] == y[y.count - 1 - s] { s += 1 }
        let lo = p, hi = y.count - s
        return lo < hi ? lo..<hi : nil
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
