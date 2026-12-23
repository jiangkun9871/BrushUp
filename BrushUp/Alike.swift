import Foundation

/// How alike two words are as a whole, in sound and in spelling: vest / vase, phrase / phase / praise, confine / conform / confirm.
/// The strict look-alike rules (one letter apart) miss these, yet they are the ones that slip when words go by quickly.
/// Both sides are an edit distance divided by the length, where a small change costs little: one vowel for another, d for t, a dropped r
struct WordShape {
    let letters: [UInt8]
    let uk: [[UInt8]]       // sounds, one byte each; some words have two pronunciations
    let us: [[UInt8]]
    /// Words are only compared when they start with the same letter or a similar sound: that is where mix-ups begin
    let starts: [UInt8]

    init?(_ word: String, book: String, extra: [String]?) {
        let b = Array(word.lowercased().utf8)
        guard b.count >= 3, b.allSatisfy({ (97...122).contains($0) }) else { return nil }
        letters = b
        let found = WordShape.sounds(extra?.first ?? "")
        uk = found.isEmpty ? WordShape.sounds(book) : found
        us = WordShape.sounds(extra.map { $0.count > 4 ? $0[4] : "" } ?? "")
        var s = [b[0]]
        for p in uk + us {
            let c = WordShape.kind(p[0])
            if !s.contains(c) { s.append(c) }
        }
        starts = s
    }

    /// "ˈkɒntest; kənˈtest" → two lists of sounds. Diphthongs count as one sound; an r in brackets isn't spoken
    static func sounds(_ ipa: String) -> [[UInt8]] {
        ipa.split(whereSeparator: { $0 == ";" || $0 == "," }).compactMap { part in
            let u = Array(part.unicodeScalars).map { $0 == ":" ? "ː" : $0 }
            var out: [UInt8] = [], i = 0
            while i < u.count {
                if u[i] == "(" {
                    while i < u.count && u[i] != ")" { i += 1 }
                    i += 1
                    continue
                }
                if i + 1 < u.count, let c = DOUBLE[String(String.UnicodeScalarView([u[i], u[i + 1]]))] {
                    out.append(c)
                    i += 2
                } else {
                    if let c = SINGLE[u[i]] { out.append(c) }
                    i += 1
                }
            }
            return out.count > 1 ? out : nil
        }
    }

    /// Sounds that count as the same start: p / b, f / v / w, s / z / ch / th… (upper-case letters stand for these, lower-case ones for the first letter)
    private static func kind(_ c: UInt8) -> UInt8 {
        for (n, g) in KINDS.enumerated() where g.contains(c) { return 65 + UInt8(n) }
        return 64
    }

    /// How far apart they are in spelling, and as a whole; 0 = the same, nil = not alike. Without the phonetics (not looked up yet, or not in the dictionary) the spelling decides
    func compare(_ o: WordShape) -> (spelled: Double, whole: Double?)? {
        guard abs(letters.count - o.letters.count) <= 3 else { return nil }
        let most = WordShape.limit * 2
        guard let l = WordShape.apart(letters, o.letters, WordShape.letterCost, most: most) else { return nil }
        var s: Double? = nil
        for (mine, theirs) in [(uk, o.uk), (us, o.us)] {
            for p in mine {
                for q in theirs {
                    guard var d = WordShape.apart(p, q, WordShape.soundCost, most: min(most, s ?? 9)) else { continue }
                    d += p[0] == q[0] ? 0 : Double(min(1, WordShape.soundCost.swap[Int(p[0]) << 7 | Int(q[0])])) * (WordShape.vowels.contains(p[0]) ? 0.1 : 0.25)
                    s = min(s ?? 9, d)
                }
            }
        }
        let heard = !(uk.isEmpty || o.uk.isEmpty) || !(us.isEmpty || o.us.isEmpty)
        if heard && s == nil { return (l, nil) }
        let r = ((s ?? l) + l) / 2
        return (l, r <= WordShape.limit ? r : nil)
    }

    static let limit = 0.36

    // MARK: - Costs

    private struct Cost {
        var swap = [Float](repeating: 1, count: 128 * 128)
        var drop = [Float](repeating: 0.8, count: 128)
        init(vowels: Set<UInt8>, mixed: Float) {
            for a in 0..<128 {
                for b in 0..<128 {
                    let p = vowels.contains(UInt8(a)), q = vowels.contains(UInt8(b))
                    swap[a << 7 | b] = a == b ? 0 : p && q ? 0.5 : p || q ? mixed : 1
                }
            }
            for v in vowels { drop[Int(v)] = 0.55 }
        }
        mutating func near(_ groups: String, _ c: Float) {
            for g in groups.split(separator: " ") {
                for a in g.utf8 { for b in g.utf8 where a != b { swap[Int(a) << 7 | Int(b)] = min(c, swap[Int(a) << 7 | Int(b)]) } }
            }
        }
    }

    private static let vowels = Set("iIeEAOCUuV3@1245678".utf8)
    private static let KINDS: [Set<UInt8>] = ["pb", "td", "kg", "fvw", "szSZcjTD", "mnN", "lr", "h", "y"].map { Set($0.utf8) }
    private static let soundCost: Cost = {
        var c = Cost(vowels: vowels, mixed: 1.3)
        c.near("iI Uu 3@", 0.15)
        c.near("eE @V I@", 0.2)
        c.near("AOVC e1 5C 5O e8 i7 I7 Ie", 0.25)
        c.near("pb td kg fv sz SZ cj TD @e", 0.3)
        c.near("mnN lr Td Dd TsS fT vD vw cS jZ ct jd zD cts pf bv", 0.5)
        c.drop[Int(UInt8(ascii: "@"))] = 0.3
        for r in "rywh".utf8 { c.drop[Int(r)] = 0.6 }
        return c
    }()
    private static let letterCost: Cost = {
        var c = Cost(vowels: Set("aeiouy".utf8), mixed: 1)
        c.near("bd pq mn ck sz fv sc gj td pb lr uv vw", 0.5)
        return c
    }()
    private static let DOUBLE: [String: UInt8] = code(["iː": "i", "ɑː": "A", "ɔː": "C", "uː": "u", "ɜː": "3", "eɪ": "1", "aɪ": "2", "ɔɪ": "4", "əʊ": "5", "oʊ": "5",
                                                       "aʊ": "6", "ɪə": "7", "eə": "8", "ʊə": "U", "tʃ": "c", "dʒ": "j"])
    private static let SINGLE: [Unicode.Scalar: UInt8] = {
        var m: [Unicode.Scalar: UInt8] = [:]
        for (k, v) in code(["i": "i", "ɪ": "I", "e": "e", "ɛ": "e", "æ": "E", "a": "E", "ɑ": "A", "ɒ": "O", "ɔ": "C", "o": "5", "ʊ": "U", "u": "u", "ʌ": "V", "ɜ": "3", "ə": "@",
                            "ʃ": "S", "ʒ": "Z", "θ": "T", "ð": "D", "ŋ": "N", "ɡ": "g", "j": "y"]) { m[k.unicodeScalars.first!] = v }
        for c in "ptkbdgfvszmnlrwh".unicodeScalars { m[c] = UInt8(c.value) }
        return m
    }()
    private static func code(_ m: [String: String]) -> [String: UInt8] { m.mapValues { $0.utf8.first! } }

    /// Edit distance divided by the average length; nil as soon as it must end up above `most`
    private static func apart(_ a: [UInt8], _ b: [UInt8], _ c: Cost, most: Double) -> Double? {
        let len = Float(a.count + b.count) / 2, cap = Float(most) * len + 0.0001
        return c.swap.withUnsafeBufferPointer { swap in
            c.drop.withUnsafeBufferPointer { drop in
                withUnsafeTemporaryAllocation(of: Float.self, capacity: b.count + 1) { row -> Double? in
                    row[0] = 0
                    for j in 0..<b.count { row[j + 1] = row[j] + drop[Int(b[j])] }
                    for x in a {
                        var corner = row[0]
                        row[0] += drop[Int(x)]
                        var least = row[0]
                        for j in 0..<b.count {
                            let v = min(corner + swap[Int(x) << 7 | Int(b[j])], row[j + 1] + drop[Int(x)], row[j] + drop[Int(b[j])])
                            corner = row[j + 1]
                            row[j + 1] = v
                            least = min(least, v)
                        }
                        if least > cap { return nil }
                    }
                    return row[b.count] <= cap ? Double(row[b.count] / len) : nil
                }
            }
        }
    }
}
