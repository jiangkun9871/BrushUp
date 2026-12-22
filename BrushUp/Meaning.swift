import Foundation

/// Meanings in the word list are written very inconsistently (part of speech without a dot, mixed and unbalanced brackets, spaces between Chinese characters, ellipses as "......"),
/// so they are normalised before display. Only the appearance changes, never the stored list.
enum Meaning {
    /// Parts of speech: those accepted without a dot, and those that need one
    private static let loose: Set<String> = ["n", "v", "vt", "vi", "adj", "adv", "prep", "conj", "pron"]
    private static let dotted: [String: String] = ["n": "n", "v": "v", "vt": "vt", "vi": "vi", "adj": "adj", "adi": "adj", "adv": "adv",
                                                   "prep": "prep", "conj": "conj", "pron": "pron", "num": "num", "ord": "num", "int": "int",
                                                   "interj": "int", "det": "det", "art": "art", "aux": "aux", "abbr": "abbr"]
    private static func han(_ c: Character?) -> Bool {
        guard let v = c?.unicodeScalars.first?.value else { return false }
        return (0x4E00...0x9FFF).contains(v)
    }
    /// Chinese characters, Chinese punctuation and brackets: there should be no spaces between them
    private static func cjk(_ c: Character?) -> Bool {
        guard let c = c else { return false }
        return han(c) || "，；。、（）…".contains(c)
    }
    private static func latin(_ c: Character?) -> Bool { c?.isASCII == true && c?.isLetter == true }

    static func clean(_ raw: String) -> String {
        var s = raw
        // An American spelling at the start, like "(= mold) n. 霉菌", moves to the end so the part of speech comes first
        s = s.trimmingCharacters(in: .whitespaces)
        if let f = s.first, "(（".contains(f), let e = s.firstIndex(where: { ")）".contains($0) }),
           s[s.index(after: s.startIndex)...].drop(while: { $0 == " " }).first == "=" {
            // Only strip spaces next to brackets and equals signs; keep the one inside per cent
            let alt = "（= " + s[s.index(after: s.startIndex)..<e].trimmingCharacters(in: CharacterSet(charactersIn: " =")) + "）"
            s = String(s[s.index(after: e)...]).trimmingCharacters(in: .whitespaces) + alt
        }

        // 1. One way of writing each symbol
        var a: [Character] = []
        a.reserveCapacity(s.count)
        for c in s {
            switch c {
            case "｛", "{", "(": a.append("（")
            case "｝", "}", ")": a.append("）")
            case "［": a.append("[")
            case "］": a.append("]")
            case "～": a.append("~")
            case "．": a.append(".")
            case "\u{3000}", "\u{A0}", "\t": a.append(" ")
            case "－": a.append(a.last == "[" ? "~" : "-")
            default: a.append(c)
            }
        }

        // 2. Ellipses, spaces, half-width punctuation
        var b: [Character] = []
        var i = 0
        while i < a.count {
            let c = a[i]
            if c == "…" || (c == "." && i + 1 < a.count && a[i + 1] == ".") {
                while i < a.count, a[i] == "…" || a[i] == "." { i += 1 }
                b.append("…")
                b.append("…")
                continue
            }
            if c == " " {
                var j = i
                while j < a.count, a[j] == " " { j += 1 }
                let p = b.last, n: Character? = j < a.count ? a[j] : nil
                i = j
                if p == nil || n == nil || p == "[" || p == "（" || n == "]" || n == "）" { continue }
                // "疼痛 使痛苦": a v. is missing here
                if han(p), n == "使" { b.append(contentsOf: " v. "); continue }
                if cjk(p) && (cjk(n) || n == "[") || p == "]" && cjk(n) { continue }     // the space after "]" is added at the end
                b.append(" ")
                continue
            }
            if ";,:：".contains(c), let p = b.last, !p.isASCII || p == "]" {
                b.append(c == "," ? "，" : "；")
                i += 1
                continue
            }
            b.append(c)
            i += 1
        }

        // 3. Part of speech: always "n. ". Two identical ones in a row become one
        var out: [Character] = []
        var pos = ""
        i = 0
        while i < b.count {
            let c = b[i]
            if latin(c), !latin(out.last), out.last != "[", out.last != "~", out.last != ".", out.last != "-" {
                var j = i
                while j < b.count, latin(b[j]) { j += 1 }
                let w = String(b[i..<j]).lowercased()
                var k = j, dot = false
                while k < b.count, " .，,·".contains(b[k]) {
                    if b[k] == "." { dot = true }
                    k += 1
                }
                let next: Character? = k < b.count ? b[k] : nil
                let body = han(next) || next == "（" || next == "[" || next == "…" || next == "“"
                if body, let p = dot ? dotted[w] : (loose.contains(w) && (b[i].isLowercase || w == "v") ? w : nil) {
                    while let l = out.last, " ；，、/".contains(l) { out.removeLast() }
                    if p == pos {
                        out.append("；")
                    } else {
                        if !out.isEmpty { out.append(" ") }
                        out.append(contentsOf: p + ". ")
                    }
                    pos = p
                    i = k
                    continue
                }
                out.append(contentsOf: b[i..<j])
                i = j
                continue
            }
            out.append(c)
            i += 1
        }

        // 4. Balance the brackets
        out = balance(out, "（", "）")
        out = balance(out, "[", "]")
        while let l = out.last, " ；，、;,".contains(l) { out.removeLast() }
        // Square brackets hold usage hints ([英], [~s], [the ~]); set them off from the meaning after them, and add a semicolon if they directly follow the previous meaning
        var fin: [Character] = []
        var hint = false
        for (n, c) in out.enumerated() {
            let next: Character? = n + 1 < out.count ? out[n + 1] : nil
            fin.append(c)
            if c == "[" { hint = true }
            if c == "]" {
                hint = false
                if han(next) || next == "（" { fin.append(" ") }
            } else if han(c), next == "[" {
                fin.append("；")
            } else if hint, let p = n > 0 ? out[n - 1] : nil {
                // the~ → the ~, ~with → ~ with; leave ~s and S~ alone
                if latin(c), latin(p), next == "~" { fin.append(" ") }
                if c == "~", latin(next), n + 2 < out.count, latin(out[n + 2]) { fin.append(" ") }
            }
        }
        return String(fin)
    }

    /// A missing opening bracket goes at the start of the meaning, a missing closing one at the end
    private static func balance(_ s: [Character], _ l: Character, _ r: Character) -> [Character] {
        guard s.contains(l) || s.contains(r) else { return s }
        var out: [Character] = []
        var open = false
        var start = 0
        for c in s {
            if c == l {
                if open { continue }
                open = true
            } else if c == r {
                if !open { out.insert(l, at: min(start, out.count)) }
                open = false
            } else if c == "；" || (c == "," || c == "，") && !open {
                if open {
                    out.append(r)
                    open = false
                }
                out.append(c)
                start = out.count
                continue
            } else if c == " " && !open {
                out.append(c)
                start = out.count
                continue
            }
            out.append(c)
        }
        if open { out.append(r) }
        return out
    }

    /// Split by part of speech: [(n., 次序；整齐), (v., 命令)]. Empty when none is given
    static func lines(_ m: String) -> [(pos: String, text: String)] {
        let a = Array(m)
        var out: [(pos: String, text: String)] = []
        var pos = "", text = ""
        func push() {
            let t = text.trimmingCharacters(in: CharacterSet(charactersIn: " ；，"))
            if !t.isEmpty { out.append((pos, t)) }
            text = ""
        }
        var i = 0
        while i < a.count {
            if latin(a[i]), i == 0 || a[i - 1] == " " {
                var j = i
                while j < a.count, latin(a[j]) { j += 1 }
                if j < a.count, a[j] == ".", j + 1 < a.count, a[j + 1] == " ", dotted[String(a[i..<j])] != nil {
                    push()
                    pos = String(a[i...j])
                    i = j + 2
                    continue
                }
            }
            text.append(a[i])
            i += 1
        }
        push()
        return out
    }
}
