import Foundation
import Compression
import UniformTypeIdentifiers

/// A word book that has been read but not yet added to the shelf
struct ImportedBook: Identifiable {
    let id = UUID()
    let name: String
    let chapters: [Chapter]
    var shelfID: String? = nil      // set for downloaded books (see BookShop)
    var wordCount: Int { chapters.reduce(0) { $0 + $1.items.count } }
    var meaningCount: Int { chapters.reduce(0) { $0 + $1.items.filter { $0.count > 1 && !$0[1].isEmpty }.count } }
}

/// Reads a word book from Excel (.xlsx), CSV or TXT: finds the word, meaning, phonetic and chapter columns by itself
enum BookImport {
    enum Failure: LocalizedError {
        case unreadable, oldExcel, numbers, noWords
        var errorDescription: String? {
            switch self {
            case .unreadable:
                return T("这个文件读不了。请用 Excel 或 WPS 另存为 .xlsx 再试。",
                         "Can't read this file. Save it as .xlsx in Excel or WPS and try again.")
            case .oldExcel:
                return T("这是老版 Excel（.xls）。请用 Excel 或 WPS 打开，另存为 .xlsx 再导入。",
                         "This is an old Excel file (.xls). Open it in Excel or WPS, save it as .xlsx, then import that.")
            case .numbers:
                return T("这是 Numbers 表格。请在 Numbers 里「导出 → Excel」再导入。",
                         "This is a Numbers file. In Numbers, use Export → Excel, then import that.")
            case .noWords:
                return T("表格里没找到英文单词。单词要单独放一列，最好第一行写上「单词」「释义」这样的表头。",
                         "No English words found. Put the words in their own column, ideally under a header such as “Word” and “Meaning”.")
            }
        }
    }

    /// File types offered in the file picker
    static var types: [UTType] {
        var t: [UTType] = [.spreadsheet, .commaSeparatedText, .tabSeparatedText, .plainText, .text]
        for id in ["org.openxmlformats.spreadsheetml.sheet", "com.microsoft.excel.xls", "com.apple.iwork.numbers.sheetpackage", "com.apple.iwork.numbers.numbers"] {
            if let u = UTType(id) { t.append(u) }
        }
        return t
    }

    static func load(_ url: URL) throws -> ImportedBook {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.lowercased()
        if ext == "xls" { throw Failure.oldExcel }
        if ext == "numbers" { throw Failure.numbers }
        guard let data = try? Data(contentsOf: url) else { throw Failure.unreadable }

        let sheets: [(name: String, rows: [[String]])]
        if data.starts(with: [0x50, 0x4B, 0x03, 0x04]) {
            sheets = try xlsxSheets([UInt8](data))
        } else if data.starts(with: [0xD0, 0xCF, 0x11, 0xE0]) {
            throw Failure.oldExcel
        } else {
            guard let text = decodeText(data) else { throw Failure.unreadable }
            sheets = [(name: "", rows: csvRows(text))]
        }
        let chapters = build(sheets)
        guard !chapters.isEmpty else { throw Failure.noWords }
        var name = url.deletingPathExtension().lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = T("我的词书", "My word book") }
        return ImportedBook(name: name, chapters: chapters)
    }

    // MARK: - xlsx

    private static func u16(_ b: [UInt8], _ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
    private static func u32(_ b: [UInt8], _ i: Int) -> Int {
        Int(b[i]) | Int(b[i + 1]) << 8 | Int(b[i + 2]) << 16 | Int(b[i + 3]) << 24
    }

    private struct ZipEntry {
        let method: Int
        let csize: Int
        let size: Int
        let offset: Int
    }

    /// Reads the zip central directory: file name → position
    private static func zipEntries(_ b: [UInt8]) -> [String: ZipEntry]? {
        let n = b.count
        guard n >= 22 else { return nil }
        var eocd = -1
        var i = n - 22
        let lo = max(0, n - 65557)
        while i >= lo {
            if u32(b, i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { return nil }
        let count = u16(b, eocd + 10)
        var p = u32(b, eocd + 16)
        var out: [String: ZipEntry] = [:]
        for _ in 0..<count {
            guard p >= 0, p + 46 <= n, u32(b, p) == 0x02014b50 else { break }
            let method = u16(b, p + 10)
            let csize = u32(b, p + 20)
            let size = u32(b, p + 24)
            let nl = u16(b, p + 28), xl = u16(b, p + 30), cl = u16(b, p + 32)
            let off = u32(b, p + 42)
            guard p + 46 + nl <= n else { break }
            let name = String(decoding: b[(p + 46)..<(p + 46 + nl)], as: UTF8.self)
            out[name] = ZipEntry(method: method, csize: csize, size: size, offset: off)
            p += 46 + nl + xl + cl
        }
        return out
    }

    private static func zipRead(_ b: [UInt8], _ e: ZipEntry) -> Data? {
        let lo = e.offset
        guard lo >= 0, lo + 30 <= b.count, u32(b, lo) == 0x04034b50 else { return nil }
        let start = lo + 30 + u16(b, lo + 26) + u16(b, lo + 28)
        guard e.csize >= 0, start + e.csize <= b.count else { return nil }
        if e.method == 0 { return Data(b[start..<(start + e.csize)]) }
        guard e.method == 8 else { return nil }
        if e.size == 0 { return Data() }
        guard e.size < 300_000_000, e.csize > 0 else { return nil }
        var out = [UInt8](repeating: 0, count: e.size)
        let size = e.size, csize = e.csize
        let written = b.withUnsafeBufferPointer { src -> Int in
            out.withUnsafeMutableBufferPointer { dst -> Int in
                guard let s = src.baseAddress, let d = dst.baseAddress else { return 0 }
                return compression_decode_buffer(d, size, s + start, csize, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0 else { return nil }
        return Data(out.prefix(written))
    }

    private static func xlsxSheets(_ b: [UInt8]) throws -> [(name: String, rows: [[String]])] {
        guard let ents = zipEntries(b) else { throw Failure.unreadable }
        func get(_ name: String) -> Data? { ents[name].flatMap { zipRead(b, $0) } }

        var shared: [String] = []
        if let d = get("xl/sharedStrings.xml") {
            let h = SharedStringsHandler()
            let p = XMLParser(data: d)
            p.shouldProcessNamespaces = true
            p.delegate = h
            p.parse()
            shared = h.out
        }

        // Find each sheet in the order used by the workbook
        var order: [(name: String, path: String)] = []
        if let wb = get("xl/workbook.xml"), let rels = get("xl/_rels/workbook.xml.rels") {
            let rh = RelsHandler()
            let rp = XMLParser(data: rels)
            rp.shouldProcessNamespaces = true
            rp.delegate = rh
            rp.parse()
            let wh = WorkbookHandler()
            let wp = XMLParser(data: wb)
            wp.shouldProcessNamespaces = true
            wp.delegate = wh
            wp.parse()
            for s in wh.sheets {
                guard let t = rh.targets[s.rid], !t.isEmpty else { continue }
                let path = t.hasPrefix("/") ? String(t.dropFirst()) : (t.hasPrefix("xl/") ? t : "xl/" + t)
                order.append((name: s.name, path: path))
            }
        }
        if order.isEmpty {
            let names = ents.keys.filter { $0.range(of: "^xl/worksheets/sheet[0-9]+\\.xml$", options: .regularExpression) != nil }
            let sorted = names.sorted { (Int($0.filter { $0.isASCII && $0.isNumber }) ?? 0) < (Int($1.filter { $0.isASCII && $0.isNumber }) ?? 0) }
            order = sorted.enumerated().map { (name: "Sheet\($0.offset + 1)", path: $0.element) }
        }
        guard !order.isEmpty else { throw Failure.unreadable }

        var out: [(name: String, rows: [[String]])] = []
        for s in order {
            guard let d = get(s.path) else { continue }
            let h = SheetHandler(shared: shared)
            let p = XMLParser(data: d)
            p.shouldProcessNamespaces = true
            p.delegate = h
            p.parse()
            out.append((name: s.name, rows: h.rows))
        }
        return out
    }

    private static func localName(_ s: String) -> String {
        if let i = s.lastIndex(of: ":") { return String(s[s.index(after: i)...]) }
        return s
    }

    final class SharedStringsHandler: NSObject, XMLParserDelegate {
        var out: [String] = []
        private var cur = ""
        private var inSi = false
        private var inT = false
        private var rph = 0

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            switch BookImport.localName(elementName) {
            case "si": inSi = true; cur = ""
            case "rPh": rph += 1
            case "t": inT = inSi && rph == 0
            default: break
            }
        }
        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inT { cur += string }
        }
        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            switch BookImport.localName(elementName) {
            case "t": inT = false
            case "rPh": rph = max(0, rph - 1)
            case "si": out.append(cur); inSi = false
            default: break
            }
        }
    }

    final class RelsHandler: NSObject, XMLParserDelegate {
        var targets: [String: String] = [:]
        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            guard BookImport.localName(elementName) == "Relationship", let id = attributeDict["Id"] else { return }
            targets[id] = attributeDict["Target"] ?? ""
        }
    }

    final class WorkbookHandler: NSObject, XMLParserDelegate {
        var sheets: [(name: String, rid: String)] = []
        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            guard BookImport.localName(elementName) == "sheet" else { return }
            var rid = ""
            for (k, v) in attributeDict where k == "r:id" || k.hasSuffix(":id") || k == "id" {
                rid = v
            }
            sheets.append((name: attributeDict["name"] ?? "", rid: rid))
        }
    }

    final class SheetHandler: NSObject, XMLParserDelegate {
        let shared: [String]
        var rows: [[String]] = []
        private var row: [String] = []
        private var next = 0
        private var col = 0
        private var type = ""
        private var v = ""
        private var inline = ""
        private var inV = false
        private var inT = false

        init(shared: [String]) { self.shared = shared }

        static func colIndex(_ ref: String) -> Int {
            var n = 0
            for u in ref.unicodeScalars {
                let c = u.value
                if c >= 65 && c <= 90 { n = n * 26 + Int(c - 64) }
                else if c >= 97 && c <= 122 { n = n * 26 + Int(c - 96) }
                else { break }
            }
            return n - 1
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            switch BookImport.localName(elementName) {
            case "row":
                row = []
                next = 0
            case "c":
                var c = -1
                if let r = attributeDict["r"] { c = SheetHandler.colIndex(r) }
                col = c >= 0 ? c : next
                next = col + 1
                type = attributeDict["t"] ?? ""
                v = ""
                inline = ""
            case "v": inV = true
            case "t": inT = true
            default: break
            }
        }
        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if inV { v += string } else if inT { inline += string }
        }
        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            switch BookImport.localName(elementName) {
            case "v": inV = false
            case "t": inT = false
            case "c":
                var val: String
                switch type {
                case "s":
                    let i = Int(v.trimmingCharacters(in: .whitespaces)) ?? -1
                    val = (i >= 0 && i < shared.count) ? shared[i] : ""
                case "inlineStr": val = inline
                case "str", "b", "e": val = v
                default: val = BookImport.numText(v)
                }
                if col <= 200 {
                    if row.count <= col { row.append(contentsOf: Array(repeating: "", count: col + 1 - row.count)) }
                    row[col] = val
                }
            case "row":
                rows.append(row)
            default: break
            }
        }
    }

    /// Numbers in cells: 1.0 → 1
    static func numText(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if let d = Double(t), d == d.rounded(), abs(d) < 1e15 { return String(Int(d)) }
        return t
    }

    // MARK: - CSV / TXT

    static func decodeText(_ d: Data) -> String? {
        if d.starts(with: [0xEF, 0xBB, 0xBF]) { return String(data: d.dropFirst(3), encoding: .utf8) }
        if d.starts(with: [0xFF, 0xFE]) || d.starts(with: [0xFE, 0xFF]) { return String(data: d, encoding: .utf16) }
        if let s = String(data: d, encoding: .utf8) { return s }
        let gb = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        return String(data: d, encoding: gb)
    }

    static func csvRows(_ raw: String) -> [[String]] {
        let text = raw.hasPrefix("\u{FEFF}") ? String(raw.dropFirst()) : raw
        var counts: [Character: Int] = ["\t": 0, ",": 0, ";": 0]
        for line in text.components(separatedBy: .newlines).prefix(30) {
            for ch in line where counts[ch] != nil { counts[ch, default: 0] += 1 }
        }
        var found: Character? = nil
        var most = 0
        for c in ["\t", ",", ";"] as [Character] {
            let n = counts[c] ?? 0
            if n > most { most = n; found = c }
        }
        guard let sep = found else {
            return text.components(separatedBy: .newlines).map { [$0] }
        }
        var rows: [[String]] = []
        var row: [String] = []
        var cur = ""
        var quoted = false
        var pendingQuote = false
        for ch in text {
            if quoted {
                if pendingQuote {
                    pendingQuote = false
                    if ch == "\"" { cur.append("\""); continue }
                    quoted = false
                } else if ch == "\"" {
                    pendingQuote = true
                    continue
                } else {
                    cur.append(ch)
                    continue
                }
            }
            if ch == "\"" && cur.isEmpty {
                quoted = true
            } else if ch == sep {
                row.append(cur); cur = ""
            } else if ch == "\n" || ch == "\r" || ch == "\r\n" {
                row.append(cur); rows.append(row); row = []; cur = ""
            } else {
                cur.append(ch)
            }
        }
        if !cur.isEmpty || !row.isEmpty { row.append(cur); rows.append(row) }
        return rows
    }

    // MARK: - Finding columns and splitting chapters

    private static func re(_ p: String) -> NSRegularExpression {
        (try? NSRegularExpression(pattern: p, options: [.caseInsensitive])) ?? (try! NSRegularExpression(pattern: "a^"))
    }
    private static let engRe = re(#"^[A-Za-z][A-Za-z0-9'’\-. ()/,&!?]*$"#)
    private static let posOnlyRe = re(#"^(n|v|vt|vi|adj|adv|prep|conj|pron|num|int|interj|art|aux|abbr|a|ad|pl|phr)\.?$"#)
    private static let combinedRe = re(#"^([A-Za-z][A-Za-z'’\-. ]*?)\s+((?:(?:n|v|vt|vi|adj|adv|prep|conj|pron|num|int|interj|art|aux|abbr|a|ad|pl|phr)\.|[\[/]|[\x{3400}-\x{9fff}]).*)$"#)
    private static let titleRe = re(#"^(第\s*[0-9一二三四五六七八九十百零〇两]+\s*(章|单元|课|节|组|讲|天|部分|周)|(unit|chapter|lesson|list|day|part|section|week|module)\s*[0-9]+)"#)
    private static let posFixRe = re(#"(?<![A-Za-z])(n|v|vt|vi|adj|adv|prep|conj|pron|num|int|interj|art|aux|abbr|pl)\.(?=[^\sA-Za-z.,;])"#)
    private static let phonRe = re(#"^[/\[].*[/\]]$"#)

    private static func matches(_ r: NSRegularExpression, _ s: String) -> Bool {
        r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    static func hasCJK(_ s: String) -> Bool {
        s.unicodeScalars.contains { (0x3400...0x9FFF).contains($0.value) || (0xF900...0xFAFF).contains($0.value) }
    }

    static func clean(_ s: String) -> String {
        s.replacingOccurrences(of: "\u{00A0}", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    static func isEnglish(_ s: String) -> Bool {
        guard !s.isEmpty, s.count <= 60, !hasCJK(s) else { return false }
        return matches(engRe, s) && !matches(posOnlyRe, s)
    }

    static func isTitle(_ s: String) -> Bool { matches(titleRe, s) }

    /// Word and meaning squeezed into one cell, like "abandon v. 放弃"
    static func splitCombined(_ s: String) -> (String, String)? {
        let ns = s as NSString
        guard let m = combinedRe.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges >= 3 else { return nil }
        let w = ns.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespaces)
        guard isEnglish(w) else { return nil }
        return (w, ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces))
    }

    /// "n.果核" → "n. 果核"
    static func fixPos(_ m: String) -> String {
        guard !m.isEmpty else { return m }
        let ns = m as NSString
        return posFixRe.stringByReplacingMatches(in: m, range: NSRange(location: 0, length: ns.length), withTemplate: "$1. ")
    }

    private static let meanKeys = ["释义", "中文", "意思", "含义", "词义", "翻译", "解释", "中译", "meaning", "definition", "chinese", "translation"]
    private static let wordKeys = ["单词", "英文", "词汇", "词条", "词形", "word", "english", "vocab", "term", "entry", "headword"]
    private static let phonKeys = ["音标", "发音", "读音", "phonetic", "pronunciation", "ipa"]
    private static let chapKeys = ["单元", "章", "课", "节", "组", "主题", "话题", "分类", "类别", "unit", "chapter", "lesson", "list", "topic", "section", "part", "day", "week", "module", "category"]
    private static let indexKeys = ["序号", "编号", "序", "内", "页", "index", "no.", "#", "id", "num", "number", "page"]

    static func hasKey(_ h0: String, _ keys: [String]) -> Bool {
        let h = h0.lowercased()
        for k in keys {
            if k.unicodeScalars.allSatisfy({ $0.isASCII }) {
                var from = h.startIndex
                while let r = h.range(of: k, range: from..<h.endIndex) {
                    let before = r.lowerBound == h.startIndex ? Character(" ") : h[h.index(before: r.lowerBound)]
                    let after = r.upperBound == h.endIndex ? Character(" ") : h[r.upperBound]
                    let beforeOK = !(before.isASCII && before.isLetter)
                    let afterOK = !(after.isASCII && after.isLetter)
                    if beforeOK && afterOK { return true }
                    from = r.upperBound
                }
            } else if h.contains(k) {
                return true
            }
        }
        return false
    }

    static func unitWord(_ h0: String) -> String {
        let h = h0.lowercased()
        if h.contains("课") || h.contains("lesson") { return "课" }
        if h.contains("组") || h.contains("list") { return "组" }
        if h.contains("天") || h.contains("day") { return "天" }
        if h.contains("节") || h.contains("section") { return "节" }
        if h.contains("周") || h.contains("week") { return "周" }
        return "章"
    }

    private struct Layout {
        var header = -1
        var word = 0
        var mean = -1
        var phon = -1
        var chap: [Int] = []
        var chapHeaders: [String] = []
    }

    private static func detect(_ rows: [[String]]) -> Layout? {
        // Look for a header first: a row containing "单词 / 英文 / Word" or similar
        for (ri, r) in rows.prefix(30).enumerated() {
            let cells = r.map(clean)
            let filled = cells.filter { !$0.isEmpty }.count
            var wc = -1
            for (ci, c) in cells.enumerated() {
                if c.isEmpty || c.count > 12 || hasKey(c, meanKeys) || !hasKey(c, wordKeys) || isTitle(c) { continue }
                if filled >= 2 || ["word", "words", "单词", "英文"].contains(c.lowercased()) { wc = ci; break }
            }
            guard wc >= 0 else { continue }
            var l = Layout(header: ri, word: wc)
            for (ci, c) in cells.enumerated() where ci != wc && !c.isEmpty && c.count <= 20 {
                if l.mean < 0 && hasKey(c, meanKeys) {
                    l.mean = ci
                } else if l.phon < 0 && hasKey(c, phonKeys) {
                    l.phon = ci
                } else if hasKey(c, chapKeys) && !hasKey(c, indexKeys) {
                    l.chap.append(ci)
                    l.chapHeaders.append(c)
                }
            }
            return l
        }
        // No header: the column with the most English is the word, the one with the most Chinese is the meaning
        var eng: [Int: Int] = [:], cjk: [Int: Int] = [:], phon: [Int: Int] = [:]
        for r in rows.prefix(500) {
            for (ci, c0) in r.enumerated() {
                let c = clean(c0)
                if c.isEmpty { continue }
                if isEnglish(c) || splitCombined(c) != nil { eng[ci, default: 0] += 1 }
                if hasCJK(c) { cjk[ci, default: 0] += 1 }
                if matches(phonRe, c) { phon[ci, default: 0] += 1 }
            }
        }
        func best(_ d: [Int: Int], except: Set<Int>) -> Int {
            var bi = -1, bv = 0
            for k in d.keys.sorted() where !except.contains(k) {
                if let v = d[k], v > bv { bi = k; bv = v }
            }
            return bi
        }
        let wc = best(eng, except: [])
        guard wc >= 0 else { return nil }
        var l = Layout(header: -1, word: wc)
        l.mean = best(cjk, except: [wc])
        l.phon = best(phon, except: [wc, l.mean])
        return l
    }

    private static func chapterName(_ vals: [String], _ hdrs: [String]) -> String {
        var nums: [(String, String)] = []
        var texts: [String] = []
        for (v, h) in zip(vals, hdrs) {
            if !v.isEmpty && v.allSatisfy({ $0.isASCII && $0.isNumber }) { nums.append((v, h)) } else { texts.append(v) }
        }
        if let n = nums.first {
            if !texts.isEmpty {
                let t = texts.joined(separator: " ")
                return isTitle(t) ? t : "第\(n.0)\(unitWord(n.1)) \(t)"
            }
            return "第\(n.0)\(unitWord(n.1))"
        }
        return texts.joined(separator: " ")
    }

    /// One sheet → several chapters; a nil name means words without chapter information
    private static func sheetChapters(_ rows: [[String]]) -> [(name: String?, items: [[String]])] {
        guard let l = detect(rows) else { return [] }
        var names: [String?] = []
        var lists: [[[String]]] = []
        var index: [String: Int] = [:]
        var cur = -1
        func get(_ name: String?) -> Int {
            let key = name ?? "\u{0}"
            if let i = index[key] { return i }
            index[key] = names.count
            names.append(name)
            lists.append([])
            return names.count - 1
        }
        for r in rows.dropFirst(l.header + 1) {
            let cells = r.map(clean)
            func cell(_ i: Int) -> String { i >= 0 && i < cells.count ? cells[i] : "" }
            let filled = cells.filter { !$0.isEmpty }
            if l.chap.isEmpty, (1...2).contains(filled.count), isTitle(filled[0]) {
                cur = get(filled.joined(separator: " "))
                continue
            }
            var w = cell(l.word)
            var m = fixPos(cell(l.mean))
            let p = cell(l.phon)
            // "art", "ad" and "a" are words too when they stand in a column headed as words and have a meaning
            let named = l.header >= 0 && !m.isEmpty && matches(posOnlyRe, w) && !w.hasSuffix(".")
            if !isEnglish(w) && !named {
                if let sp = splitCombined(w) {
                    w = sp.0
                    if m.isEmpty { m = fixPos(sp.1) }
                } else {
                    continue
                }
            }
            if m.isEmpty && l.mean < 0 {
                for (ci, c) in cells.enumerated() where ci != l.word && hasCJK(c) {
                    m = fixPos(c)
                    break
                }
            }
            if !l.chap.isEmpty {
                let vals = l.chap.map(cell)
                if vals.contains(where: { !$0.isEmpty }) {
                    let pairs = zip(vals, l.chapHeaders).filter { !$0.0.isEmpty }
                    cur = get(chapterName(pairs.map { $0.0 }, pairs.map { $0.1 }))
                } else if cur < 0 {
                    cur = get(nil)
                }
            } else if cur < 0 {
                cur = get(nil)
            }
            lists[cur].append(p.isEmpty ? [w, m] : [w, m, p])
        }
        return zip(names, lists).filter { !$0.1.isEmpty }.map { (name: $0.0, items: $0.1) }
    }

    static func build(_ sheets: [(name: String, rows: [[String]])]) -> [Chapter] {
        let per = sheets.map { (name: $0.name, chs: sheetChapters($0.rows)) }.filter { !$0.chs.isEmpty }
        let multi = per.count > 1
        var out: [Chapter] = []
        var total = 0
        func dedupe(_ items: [[String]]) -> [[String]] {
            var seen = Set<String>()
            var r: [[String]] = []
            for it in items {
                guard let w = it.first else { continue }
                let k = keyOf(w)
                if seen.contains(k) { continue }
                seen.insert(k)
                r.append(it)
            }
            return r
        }
        for s in per {
            for ch in s.chs {
                let items = dedupe(ch.items)
                if items.isEmpty || total >= 30000 { continue }
                total += items.count
                if let n = ch.name {
                    out.append(Chapter(name: n, items: items))
                } else if multi {
                    out.append(Chapter(name: s.name.isEmpty ? "未分章" : s.name, items: items))
                } else {
                    // No chapters: groups of 100 words
                    var i = 0
                    while i < items.count {
                        out.append(Chapter(name: "第\(out.count + 1)组", items: Array(items[i..<min(i + 100, items.count)])))
                        i += 100
                    }
                }
            }
        }
        return out
    }
}
