import Foundation

/// Examples, usage notes and synonyms that come with the sample book (examples.json)
struct SampleBook: Decodable {
    struct Note: Codable {
        let t: String           // the meaning the words share
        let u: [[String]]       // [word, how it is used]
    }
    let examples: [String: [String]]        // word → [example, translation]
    let notes: [Note]
    let synonyms: [String: String]          // word → another word that fits the same meaning

    static let shared: SampleBook? = {
        guard let url = Bundle.main.url(forResource: "examples", withExtension: "json"),
              let raw = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SampleBook.self, from: raw)
    }()

    /// The saved form of a word's example and notes, or nil if the word isn't in the sample book
    func extra(_ word: String, version: String) -> [String]? {
        guard let ex = examples[word], ex.count == 2 else { return nil }
        let mine = notes.filter { $0.u.contains { $0.first == word } }
        let json = mine.isEmpty ? "" : (try? JSONEncoder().encode(mine)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return ["", ex[0], ex[1], "", "", "", version, json, synonyms[word] ?? ""]
    }
}

/// Examples and, for words without a meaning, definitions. They are saved with the progress data once found.
/// Every example comes from Youdao. The sample book's own examples fill in until Youdao has been reached, so that book works offline;
/// Wiktionary (CC BY-SA 4.0) only gives definitions: English ones with the app in English, and whenever Youdao has nothing
enum Dict {
    private static var inflight = Set<String>()
    private static var failed = Set<String>()
    /// Still without a translation after a try: not asked again until the app is opened anew
    private static var tried = Set<String>()
    /// Version of the look-up rules. Words fetched under another version are looked up again when their turn comes
    static let version = "y1"
    /// Not from Youdao: asked again the next time the app is open and the word's turn comes
    private static let standIn = "w2"

    /// Stored format: [UK phonetic, example, translation, meaning, US phonetic, dictionary meanings, version, usage notes (JSON), synonyms (comma-separated)]
    static func needsFetch(_ ex: [String]?) -> Bool {
        guard let ex = ex, ex.count > 6 else { return true }
        return ex[6] != version || !ex[1].isEmpty && ex[2].isEmpty
    }

    /// Looked up, but nothing was found for this word
    static func didFail(_ k: String) -> Bool { failed.contains(k) }

    static func ensure(_ keys: [String], store: Store) {
        for k in keys where needsFetch(store.extra(k)) && !inflight.contains(k) && !failed.contains(k) && !tried.contains(k) {
            guard let it = store.byKey[k] else { continue }
            let sample = store.isBuiltin ? SampleBook.shared?.extra(it.w, version: standIn) : nil
            if store.extra(k) == nil, let s = sample { store.setExtra(k, s) }
            inflight.insert(k)
            Youdao.fetch(it.w, prefer: meaningHints(it.m)) { result in
                DispatchQueue.main.async {
                    let old = store.extra(k) ?? []
                    guard var v = result, !v[1].isEmpty || !v[5].isEmpty else {
                        inflight.remove(k)
                        tried.insert(k)
                        if it.m.isEmpty && (old.count < 6 || old[5].isEmpty) { define(k, it.w, old, store) }
                        return
                    }
                    // The new example replaces the saved one; that one only stays when Youdao has none now
                    if v[1].isEmpty, old.count > 2, !old[2].isEmpty { v[1] = old[1]; v[2] = old[2] }
                    for i in [0, 3, 4, 5, 7, 8] where i < old.count && v[i].isEmpty { v[i] = old[i] }
                    if Lang.en && it.m.isEmpty {
                        v[5] = ""
                        inflight.remove(k)
                        tried.insert(k)
                        define(k, it.w, v, store)
                        return
                    }
                    finish(k, v, store)
                }
            }
        }
    }

    /// Fills in the definition from Wiktionary, for a word without a meaning. Its examples are not used
    private static func define(_ k: String, _ w: String, _ have: [String], _ store: Store) {
        inflight.insert(k)
        fetch(w) { result in
            DispatchQueue.main.async {
                var v = have.count > 6 ? have : ["", "", "", "", "", "", standIn, "", ""]
                if let d = result?[5], !d.isEmpty { v[5] = d } else { failed.insert(k) }
                if v[1].isEmpty && v[5].isEmpty { inflight.remove(k); return }
                finish(k, v, store)
            }
        }
    }

    /// Saves what was found, after translating an example that came without a translation
    private static func finish(_ k: String, _ v: [String], _ store: Store) {
        guard !v[1].isEmpty, v[2].isEmpty else {
            inflight.remove(k)
            tried.insert(k)
            store.setExtra(k, v)
            return
        }
        Youdao.translate(v[1]) { zh in
            DispatchQueue.main.async {
                inflight.remove(k)
                tried.insert(k)
                var out = v
                out[2] = zh ?? ""
                store.setExtra(k, out)
            }
        }
    }

    private static func fetch(_ word: String, done: @escaping ([String]?) -> Void) {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/")
        guard let title = word.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: allowed),
              let url = URL(string: "https://en.wiktionary.org/api/rest_v1/page/definition/\(title)") else { done(nil); return }
        var req = URLRequest(url: url, timeoutInterval: 6)
        // Wikimedia asks every client to say what it is
        req.setValue("BrushUp/\(AppVersion.number) (https://github.com/jiangkun9871)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            guard (resp as? HTTPURLResponse)?.statusCode == 200, let d = data else { done(nil); return }
            done(parse(d, word: word))
        }.resume()
    }

    private static let posShort = ["Noun": "n.", "Proper noun": "n.", "Verb": "v.", "Adjective": "adj.", "Adverb": "adv.", "Preposition": "prep.",
                                   "Conjunction": "conj.", "Pronoun": "pron.", "Interjection": "int.", "Determiner": "det.", "Numeral": "num."]

    /// Takes the first example that really contains the word, and the first short definition of each part of speech
    static func parse(_ d: Data, word: String) -> [String]? {
        guard let root = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let entries = root["en"] as? [[String: Any]] else { return nil }
        var examples: [String] = []
        var meanings: [String] = []
        var seen = Set<String>()
        for e in entries {
            guard let pos = posShort[(e["partOfSpeech"] as? String) ?? ""] else { continue }
            for x in (e["definitions"] as? [[String: Any]]) ?? [] {
                let text = strip((x["definition"] as? String) ?? "")
                if !text.isEmpty && text.count <= 140 && seen.insert(pos).inserted { meanings.append("\(pos)\t\(text)") }
                if let parsed = x["parsedExamples"] as? [[String: Any]] {
                    examples += parsed.compactMap { ($0["example"] as? String).map(strip) }
                } else if let plain = x["examples"] as? [String] {
                    examples += plain.map(strip)
                }
            }
        }
        // Only sentences that contain the word or a form of it: act must not match fact or actually
        let matched = examples.filter { formRange(word, in: $0) != nil }
        let example = matched.first { (20...150).contains($0.count) } ?? matched.first { $0.count <= 220 } ?? ""
        if example.isEmpty && meanings.isEmpty { return nil }
        return ["", example, "", "", "", meanings.prefix(3).joined(separator: "\n"), standIn, "", ""]
    }

    private static func strip(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<style[^>]*>.*?</style>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (a, b) in [("&quot;", "\""), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&#160;", " "), ("&amp;", "&")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        return t.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
    }
}
