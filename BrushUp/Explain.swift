import Foundation

/// Words marked with the book are looked up with a language model service of the reader's own: DeepSeek, or any other that speaks the same format.
/// This file is what goes out and what comes back; see ExplainView for the rest
enum Explain {
    static let address = "https://api.deepseek.com", model = "deepseek-flash"

    /// The address people copy may or may not have the last part. Only https, because the key travels with it
    static func url(_ address: String) -> URL? {
        var a = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while a.hasSuffix("/") { a.removeLast() }
        if !a.contains("://") { a = "https://" + a }
        guard a.lowercased().hasPrefix("https://") else { return nil }
        if !a.hasSuffix("/chat/completions") { a += "/chat/completions" }
        guard let u = URL(string: a), let h = u.host, !h.isEmpty else { return nil }
        return u
    }

    static func ask(english: Bool) -> String {
        english ? """
        The reader is learning English words and gives you one word with its meaning in their word book. Explain that word only; do not bring up words that look alike or mean the same. \
        Write five lines, each starting with its label: "Core:" the main meaning, made clear in a sentence or two; "Usage:" part of speech, how it is used, what follows it, where it fits; \
        "Collocations:" the three or four most common; "Example:" one natural sentence of medium difficulty; "Note:" what is easiest to get wrong or tested most. \
        Under 120 words. Plain text, no tables or asterisks, nothing else.
        """ : """
        读者在背英语单词，会给你一个单词和它在词书上的意思。只讲这一个词，不要提形近词、近义词。\
        写五行，每行以标签开头：「核心：」最主要的意思，一两句讲透；「用法：」词性、怎么用、后面接什么、什么场合用；「搭配：」三四个最常见的，带中文；\
        「例句：」一句难度适中的英文，带中文；「注意：」最容易用错或考到的地方。\
        200 字以内。用中文，纯文本，不要表格和星号，不要多余的话。
        """
    }

    static func body(_ word: String, _ meaning: String, model: String, address: String, english: Bool) -> Data? {
        var o: [String: Any] = ["model": model, "max_tokens": 1200, "temperature": 0.3, "stream": false,
                                "messages": [["role": "system", "content": ask(english: english)],
                                             ["role": "user", "content": word + "\n" + meaning.replacingOccurrences(of: "\n", with: " ")]]]
        // Thinking it over first takes several times as long and adds nothing here. Other services may not know this field
        if url(address)?.host?.hasSuffix("deepseek.com") == true { o["thinking"] = ["type": "disabled"] }
        return try? JSONSerialization.data(withJSONObject: o)
    }

    enum Trouble: Error, Equatable {
        case key, balance, busy, offline, slow, address
        case other(String)

        var text: String {
            switch self {
            case .key: return T("密钥不对，去「设置 → 查词」重新填一次。", "The key was refused. Enter it again in Settings → Word look-up.")
            case .balance: return T("账户余额不够了，充值后再试。", "The account has run out of credit.")
            case .busy: return T("服务器太忙，过一会儿再试。", "The service is busy. Try again in a moment.")
            case .offline: return T("没连上网。", "No connection.")
            case .slow: return T("等太久没有回应，再试一次。", "No answer in time. Try again.")
            case .address: return T("接口地址不对，要以 https:// 开头。", "The address is not right. It has to start with https://.")
            case .other(let s): return s
            }
        }
    }

    /// The text for the word, or what went wrong
    static func answer(_ data: Data, status: Int, word: String) -> Result<String, Trouble> {
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard status == 200 else {
            switch status {
            case 401, 403: return .failure(.key)
            case 402: return .failure(.balance)
            case 429, 500...599: return .failure(.busy)
            default:
                let why = (o?["error"] as? [String: Any])?["message"] as? String ?? ""
                return .failure(.other(T("没查到（\(status)）", "No result (\(status))") + (why.isEmpty ? "" : T("：", ": ") + String(why.prefix(160)))))
            }
        }
        let first = (o?["choices"] as? [[String: Any]])?.first
        var lines = tidy((first?["message"] as? [String: Any])?["content"] as? String ?? "").components(separatedBy: "\n")
        // Some answers repeat the word on top
        if let l = lines.first, l.trimmingCharacters(in: CharacterSet(charactersIn: " 【】[]:：")).lowercased() == word.lowercased() { lines.removeFirst() }
        let t = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? .failure(.other(T("回来的内容是空的，再试一次。", "The answer was empty. Try again."))) : .success(t)
    }

    // MARK: Credit

    struct Credit: Codable, Equatable {
        var total: Double, currency: String
        var text: String { (currency == "CNY" ? "¥" : currency == "USD" ? "$" : currency + " ") + String(format: "%.2f", total) }
    }

    /// Only DeepSeek itself tells the balance for a key
    static func creditURL(_ address: String) -> URL? {
        url(address)?.host?.lowercased() == "api.deepseek.com" ? URL(string: "https://api.deepseek.com/user/balance") : nil
    }

    /// An account can hold yuan and dollars; the one with money in it counts
    static func credit(_ data: Data) -> Credit? {
        let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        let all = (o?["balance_infos"] as? [[String: Any]] ?? []).compactMap { i -> Credit? in
            guard let c = i["currency"] as? String, let n = (i["total_balance"] as? String).flatMap(Double.init), n.isFinite else { return nil }
            return Credit(total: n, currency: c)
        }
        return all.first { $0.total > 0 } ?? all.first
    }

    /// What one answer cost, in millionths of a yuan and of a dollar: [yuan, dollars]. Prices of deepseek-flash per million tokens,
    /// at the higher rate of busy hours, so the estimate of what is left errs on the short side
    static func cost(_ data: Data) -> [Int] {
        let u = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any])?["usage"] as? [String: Any]
        guard let i = u?["prompt_tokens"] as? Int, let o = u?["completion_tokens"] as? Int, i >= 0, o >= 0 else { return [0, 0] }
        let hit = min(max(u?["prompt_cache_hit_tokens"] as? Int ?? 0, 0), i)
        func sum(_ a: Double, _ b: Double, _ c: Double) -> Int { Int((2 * (Double(hit) * a + Double(i - hit) * b + Double(o) * c)).rounded()) }
        return [sum(0.02, 1, 4), sum(0.003, 0.15, 0.6)]
    }

    /// How many more look-ups the credit pays for, from what the past ones cost. spent: [count, yuan, dollars]
    static func looksLeft(_ c: Credit, spent: [Int]) -> Int? {
        guard spent.count == 3, spent[0] > 0 else { return nil }
        let each = Double(c.currency == "USD" ? spent[2] : spent[1]) / Double(spent[0]) / 1_000_000
        return each > 0 ? Int(max(0, c.total) / each) : nil
    }

    /// The one line worth reading first: what the word means at heart. It is shown alone, so its label goes
    static func gist(_ s: String) -> String {
        let all = s.components(separatedBy: "\n").filter { !$0.isEmpty }.map(label)
        let core = ["核心", "意思", "core", "meaning"]
        return (all.first { l in core.contains { l.head.lowercased().hasPrefix($0) } } ?? all.first)?.rest ?? ""
    }

    /// A line cut after its label: 用法：… / Usage: …. A word followed by its meaning is not a label
    static func label(_ line: String) -> (head: String, rest: String) {
        guard let i = line.firstIndex(where: { $0 == "：" || $0 == ":" }) else { return ("", line) }
        let h = line[..<i].trimmingCharacters(in: .whitespaces), rest = line[line.index(after: i)...].trimmingCharacters(in: .whitespaces)
        let chinese = h.count <= 5 && h.allSatisfy { !$0.isASCII }
        let english = ["core", "core meaning", "meaning", "usage", "use", "collocations", "example", "examples", "note", "notes"].contains(h.lowercased())
        return !h.isEmpty && !rest.isEmpty && (chinese || english) ? (h, rest) : ("", line)
    }

    /// Plain text: no formatting marks, one empty line at most
    static func tidy(_ s: String) -> String {
        var out: [String] = []
        for raw in s.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            var l = raw.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "").replacingOccurrences(of: "`", with: "")
                .trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("#") { l = String(l.drop { $0 == "#" }).trimmingCharacters(in: .whitespaces) }
            for mark in ["- ", "* ", "• "] where l.hasPrefix(mark) { l = "· " + l.dropFirst(2) }
            if l.count >= 3 && l.allSatisfy({ $0 == "-" || $0 == "*" || $0 == "_" }) { l = "" }       // a line drawn across
            if l.isEmpty && (out.last ?? "").isEmpty { continue }
            out.append(l)
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
