import Foundation

/// Has marked words explained by a shortcut: it takes the words with their meaning in the book, and hands back a text for each.
/// What it does in between is up to whoever made it. This file is the text going out and coming in; see ExplainView for the rest
enum Explain {
    /// The name the shortcut must have to be started from here
    static var shortcut: String { T("辨析", "Word notes") }
    /// Shortcuts opens this app again with its bundle identifier as the link scheme (see Info.plist)
    static let scheme = Bundle.main.bundleIdentifier ?? ""
    /// Words per run: more would take too long in the background
    static let size = 5

    /// One part per word: 【word】 on a line of its own, then its meaning in the book. Only the word itself, so that the text is about nothing else
    static func text(_ words: [(w: String, m: String)]) -> String {
        words.map { "【\($0.w)】\n\($0.m.replacingOccurrences(of: "\n", with: " "))" }.joined(separator: "\n\n")
    }

    /// The answer cut up again, one text per word. The 【word】 lines say which is which; without them it can only be about a single word
    static func split(_ answer: String, _ words: [String]) -> [(word: String, text: String)] {
        var parts: [(head: String, text: [String])] = []
        for l in tidy(answer).components(separatedBy: "\n") {
            if l.hasPrefix("【"), let end = l.firstIndex(of: "】") {
                let head = l[l.index(after: l.startIndex)..<end].trimmingCharacters(in: .whitespaces)
                let rest = l[l.index(after: end)...].trimmingCharacters(in: CharacterSet(charactersIn: " ：:"))
                parts.append((head, rest.isEmpty ? [] : [rest]))
            } else if parts.isEmpty {
                if words.count == 1 { parts.append((words[0], [l])) }
            } else {
                parts[parts.count - 1].text.append(l)
            }
        }
        var out: [(word: String, text: String)] = []
        for (i, p) in parts.enumerated() {
            let t = p.text.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            let w = words.first { $0.lowercased() == p.head.lowercased() } ?? (parts.count == words.count ? words[i] : nil)
            if let w = w, !t.isEmpty, !out.contains(where: { $0.word == w }) { out.append((w, t)) }
        }
        return out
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

    /// The link that starts the shortcut and comes back here. k = the word to show then, empty for several
    static func link(_ k: String, scheme: String = scheme) -> URL? {
        func plain(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }
        func back(_ to: String) -> String { plain("\(scheme)://\(to)/\(plain(k))") }
        return URL(string: "shortcuts://x-callback-url/run-shortcut?name=\(plain(shortcut))"
                   + "&x-success=\(back("explained"))&x-cancel=\(back("cancelled"))&x-error=\(back("failed"))")
    }

    enum Return: Equatable {
        case done(k: String)
        case failed(String)              // what Shortcuts says went wrong
        case cancelled
    }

    /// nil = not one of these links
    static func back(_ url: URL, scheme: String = scheme) -> Return? {
        guard url.scheme?.lowercased() == scheme.lowercased(), let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        switch c.host?.lowercased() {
        case "explained": return .done(k: String(c.path.drop { $0 == "/" }))
        case "failed": return .failed(c.queryItems?.last { $0.name == "errorMessage" }?.value ?? "")
        case "cancelled": return .cancelled
        default: return nil
        }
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
