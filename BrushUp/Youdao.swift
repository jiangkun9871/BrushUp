import Foundation

/// Examples with a Chinese translation, phonetics and Chinese meanings from Youdao Dictionary.
/// It is the address Youdao's own web page uses and may change or stop without notice: every caller has to do without it (see Dict)
enum Youdao {
    private static let api = "https://dict.youdao.com/jsonapi_s?doctype=json&jsonversion=4"

    /// Translates a whole sentence (Youdao returns a machine translation when given a sentence)
    static func translate(_ sentence: String, done: @escaping (String?) -> Void) {
        var req = URLRequest(url: URL(string: api)!, timeoutInterval: 6)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let q = sentence.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? sentence
        req.httpBody = "q=\(q)".data(using: .utf8)
        URLSession.shared.dataTask(with: req) { data, _, _ in
            guard let d = data, isAbout(d, sentence),
                  let root = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
                  let f = root["fanyi"] as? [String: Any],
                  let t = f["tran"] as? String else { done(nil); return }
            let zh = strip(t)
            done(zh.isEmpty ? nil : zh)
        }.resume()
    }

    /// Whether an answer is about what was asked: Youdao says which word it looked up, and for some words that is a different one
    static func isAbout(_ d: Data, _ q: String) -> Bool {
        guard let root = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return false }
        guard let got = (root["input"] as? String) ?? ((root["meta"] as? [String: Any])?["input"] as? String) else { return true }
        func plain(_ s: String) -> String { s.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ") }
        return plain(got) == plain(q)
    }

    static func fetch(_ w: String, prefer: [String] = [], done: @escaping ([String]?) -> Void) {
        var req = URLRequest(url: URL(string: api)!, timeoutInterval: 6)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let q = w.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? w
        req.httpBody = "q=\(q)".data(using: .utf8)
        URLSession.shared.dataTask(with: req) { data, _, _ in
            if let d = data, isAbout(d, w), let r = parse(d, word: w, prefer: prefer) {
                done(r)
                return
            }
            var c = URLComponents(string: "https://dict.youdao.com/jsonapi")!
            c.queryItems = [URLQueryItem(name: "q", value: w)]
            guard let url = c.url else { done(nil); return }
            URLSession.shared.dataTask(with: URLRequest(url: url, timeoutInterval: 6)) { d2, _, _ in
                done(d2.flatMap { isAbout($0, w) ? parse($0, word: w, prefer: prefer) : nil })
            }.resume()
        }.resume()
    }

    /// Returns the saved form (see Dict.needsFetch).
    /// All meanings, one part of speech per line, in the form "pos\tmeaning"
    static func parse(_ d: Data, word: String, prefer: [String] = []) -> [String]? {
        guard let root = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] else { return nil }
        var uk = "", us = ""
        func phones(_ any: Any?) {
            if let dict = any as? [String: Any] {
                if uk.isEmpty, let v = dict["ukphone"] as? String { uk = v }
                if us.isEmpty, let v = dict["usphone"] as? String { us = v }
            } else if let arr = any as? [Any] {
                for x in arr { phones(x) }
            }
        }
        phones((root["ec"] as? [String: Any])?["word"])
        phones((root["simple"] as? [String: Any])?["word"])

        // Candidate examples (English, Chinese): bilingual examples first (Youdao usually gives only 3), then Collins (more, and split by sense),
        // and sentences from videos last
        var cands: [(String, String)] = []
        if let pairs = (root["blng_sents_part"] as? [String: Any])?["sentence-pair"] as? [[String: Any]] {
            for p in pairs {
                let e = strip((p["sentence"] as? String) ?? (p["sentence-eng"] as? String) ?? "")
                let z = strip((p["sentence-translation"] as? String) ?? "")
                if !e.isEmpty && !z.isEmpty { cands.append((e, z)) }
            }
        }
        cands += sentencePairs(root["collins"], en: "eng_sent", zh: "chn_sent")
        cands += sentencePairs(root["collins_primary"], en: "eng_sent", zh: "chn_sent")
        cands += sentencePairs(root["media_sents_part"], en: "eng", zh: "chn")

        var en = "", zh = ""
        // Only sentences that really contain the word (or a form of it, including irregular ones like bore and children): act must not match fact or actually
        let matched = cands.filter { formRange(word, in: $0.0) != nil }
        let sized = matched.filter { $0.0.count >= 20 && $0.0.count <= 150 }
        let pool = sized.isEmpty ? matched : sized
        // Prefer a sentence whose translation contains the book's meaning, as it is more likely the sense the reader is learning
        let pick = pool.first(where: { c in prefer.contains { c.1.contains($0) } }) ?? pool.first
        if let pick = pick {
            en = pick.0
            zh = pick.1
        }
        let trs = meanings(root)
        if uk.isEmpty && us.isEmpty && en.isEmpty && trs.isEmpty { return nil }
        return [uk, en, zh, "", us, trs.map { "\($0.0)\t\($0.1)" }.joined(separator: "\n"), Dict.version, "", ""]
    }

    /// Finds every English + Chinese sentence pair in a response, in order (Collins and video examples are nested deep, so walk down)
    private static func sentencePairs(_ any: Any?, en: String, zh: String) -> [(String, String)] {
        var out: [(String, String)] = []
        func walk(_ x: Any?) {
            if let d = x as? [String: Any] {
                if let e = d[en] as? String, let z = d[zh] as? String {
                    let ee = strip(e), zz = strip(z)
                    if !ee.isEmpty && !zz.isEmpty { out.append((ee, zz)) }
                }
                for key in d.keys.sorted() { walk(d[key]) }
            } else if let a = x as? [Any] {
                for v in a { walk(v) }
            }
        }
        walk(any)
        return out
    }

    /// All Chinese meanings in the dictionary, split by part of speech (handles both the old and new Youdao formats)
    private static func meanings(_ root: [String: Any]) -> [(String, String)] {
        var out: [(String, String)] = []
        let ecWord = (root["ec"] as? [String: Any])?["word"]
        let words: [[String: Any]] = (ecWord as? [[String: Any]]) ?? ((ecWord as? [String: Any]).map { [$0] } ?? [])
        for wd in words {
            for tr in (wd["trs"] as? [[String: Any]]) ?? [] {
                if let tran = tr["tran"] as? String {
                    out.append((strip((tr["pos"] as? String) ?? ""), strip(tran)))
                } else if let arr = tr["tr"] as? [[String: Any]] {
                    for t in arr {
                        guard let l = t["l"] as? [String: Any], let i = l["i"] as? [Any] else { continue }
                        out.append(splitPos(strip(i.compactMap { $0 as? String }.joined())))
                    }
                }
            }
            if !out.isEmpty { break }
        }
        return out.filter { !$0.1.isEmpty }
    }

    private static func splitPos(_ s: String) -> (String, String) {
        guard let r = s.range(of: "^[a-zA-Z]+\\.(\\s*&\\s*[a-zA-Z]+\\.)?", options: .regularExpression) else { return ("", s) }
        return (String(s[r]), s[r.upperBound...].trimmingCharacters(in: .whitespaces))
    }

    private static func strip(_ s: String) -> String {
        s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Chinese words in the book's meaning, used to pick an example with the right sense (for bank, the 银行 sentence, not the 河岸 one)
func meaningHints(_ m: String) -> [String] {
    var segs: [String] = []
    var cur = ""
    for ch in m {
        if ch.unicodeScalars.allSatisfy({ (0x4E00...0x9FFF).contains($0.value) }) {
            cur.append(ch)
        } else {
            if cur.count >= 2 { segs.append(cur) }
            cur = ""
        }
    }
    if cur.count >= 2 { segs.append(cur) }
    var out: [String] = []
    for g in segs {
        out.append(g)
        if g.count >= 3 {
            out.append(String(g.prefix(2)))
            out.append(String(g.suffix(2)))
        }
    }
    return out
}
