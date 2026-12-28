import Foundation
import CryptoKit

/// Word books that can be downloaded in the app. The list (index.json) and the books (CSV) are plain files on a web server,
/// so books can be added or corrected without a new version of the app
enum BookShop {
    struct Entry: Codable, Identifiable, Equatable {
        let id: String          // stays the same for good: it is also the id on the shelf, so phone and Mac hold the same book
        let name: String
        let en: String
        let count: Int
        let note: String
        let noteEn: String
        let file: String
        let sha256: String

        var title: String { T(name, en) }
        var detail: String { T(note, noteEn) }
        var shelfID: String { "dl-" + id }
    }

    struct Catalog: Codable {
        let v: Int
        let source: String      // where the word lists come from, shown under the list
        let sourceEn: String
        let books: [Entry]
    }

    enum Failure: LocalizedError, Equatable {
        case offline, broken, newer
        var errorDescription: String? {
            switch self {
            case .offline: return T("连不上词书服务器。看看网络，过一会儿再试。", "Can't reach the word book server. Check your connection and try again.")
            case .broken: return T("下载的文件不完整，没有导入。请再试一次。", "The download was incomplete, so nothing was imported. Please try again.")
            case .newer: return T("词书列表需要新版刷百遍才能看。", "This list needs a newer version of BrushUp.")
            }
        }
    }

    /// Folders holding the same files, tried in this order
    static var sources: [URL] {
        #if DEBUG
        if let s = ProcessInfo.processInfo.environment["BOOKSHOP"], let u = URL(string: s) { return [u] }
        #endif
        return [URL(string: "https://jiangkun9871.github.io/BrushUp/books/")!]
    }

    static func catalog(from sources: [URL] = sources) async throws -> Catalog {
        try await first(sources) { base in
            let raw = try await get(base.appendingPathComponent("index.json"))
            struct Head: Decodable { let v: Int }
            guard let head = try? JSONDecoder().decode(Head.self, from: raw) else { throw Failure.broken }
            guard head.v == 1 else { throw Failure.newer }
            guard var c = try? JSONDecoder().decode(Catalog.self, from: raw) else { throw Failure.broken }
            c = Catalog(v: c.v, source: c.source, sourceEn: c.sourceEn, books: c.books.filter { safe($0.id) && safe($0.file) })
            return c
        }
    }

    /// Downloads a book and reads it the same way as an imported file. A file that doesn't match its checksum is never used
    static func download(_ e: Entry, from sources: [URL] = sources) async throws -> ImportedBook {
        guard safe(e.id), safe(e.file) else { throw Failure.broken }
        let raw = try await first(sources) { base in
            let d = try await get(base.appendingPathComponent(e.file))
            guard SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == e.sha256.lowercased() else { throw Failure.broken }
            return d
        }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "-" + e.file)
        defer { try? FileManager.default.removeItem(at: tmp) }
        try raw.write(to: tmp)
        let b = try BookImport.load(tmp)
        return ImportedBook(name: e.title, chapters: b.chapters, shelfID: e.shelfID)
    }

    /// Plain names only, so an entry can't point outside the folder
    static func safe(_ s: String) -> Bool {
        !s.isEmpty && !s.hasPrefix(".") && s.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || "-_.".unicodeScalars.contains($0)) }
    }

    private static func first<V>(_ sources: [URL], _ body: (URL) async throws -> V) async throws -> V {
        var last: Error = Failure.offline
        for s in sources {
            do { return try await body(s) } catch {
                try Task.checkCancellation()
                last = error
            }
        }
        throw last
    }

    private static func get(_ url: URL) async throws -> Data {
        let req = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 12)
        guard let (d, r) = try? await URLSession.shared.data(for: req) else { throw Failure.offline }
        if let h = r as? HTTPURLResponse, h.statusCode != 200 { throw Failure.offline }
        return d
    }
}
