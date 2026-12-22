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

/// Examples and, for words without a meaning, English definitions. They are saved with the progress data once found.
/// Words of the sample book use its own examples; all others are looked up in Wiktionary (CC BY-SA 4.0)
enum Dict {
    private static var inflight = Set<String>()
    private static var failed = Set<String>()
    /// Version of the look-up rules. Words fetched under another version are looked up again when their turn comes
    static let version = "w2"

    /// Stored format: [UK phonetic, example, translation, meaning, US phonetic, dictionary meanings, version, usage notes (JSON), synonyms (comma-separated)]
    static func needsFetch(_ ex: [String]?) -> Bool {
        guard let ex = ex, ex.count > 6 else { return true }
        return ex[6] != version
    }

    /// Looked up, but nothing was found for this word
    static func didFail(_ k: String) -> Bool { failed.contains(k) }

    static func ensure(_ keys: [String], store: Store) {
        for k in keys where needsFetch(store.extra(k)) && !inflight.contains(k) && !failed.contains(k) {
            guard let it = store.byKey[k] else { continue }
            if store.isBuiltin, let ex = SampleBook.shared?.extra(it.w, version: version) {
                store.setExtra(k, ex)
                continue
            }
            inflight.insert(k)
            fetch(it.w) { result in
                DispatchQueue.main.async {
                    inflight.remove(k)
                    guard var v = result else {
                        failed.insert(k)
                        return
                    }
                    // The book's own meaning comes first; definitions only fill in for words without one
                    if !it.m.isEmpty { v[5] = "" }
                    // An example that is already there is kept, so familiar examples don't change
                    if let old = store.extra(k), old.count > 2, !old[1].isEmpty { v[1] = old[1]; v[2] = old[2] }
                    store.setExtra(k, v)
                }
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
        return ["", example, "", "", "", meanings.prefix(3).joined(separator: "\n"), version, "", ""]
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
