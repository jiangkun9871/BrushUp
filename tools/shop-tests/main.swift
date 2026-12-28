import Foundation
import CryptoKit

// Checks downloading word books: the list, the checksum, a second server, and names that try to leave the folder.
//
//   swiftc BrushUp/Core.swift BrushUp/BookImport.swift BrushUp/BookShop.swift tools/shop-tests/main.swift -o /tmp/shop-tests && /tmp/shop-tests

var bad = 0
func check(_ ok: Bool, _ what: String) { if !ok { bad += 1 }; print(ok ? "ok    \(what)" : "FAIL  \(what)") }

let dir = FileManager.default.temporaryDirectory.appendingPathComponent("shop-" + UUID().uuidString, isDirectory: true)
let empty = dir.appendingPathComponent("empty", isDirectory: true), good = dir.appendingPathComponent("good", isDirectory: true)
for d in [empty, good] { try! FileManager.default.createDirectory(at: d, withIntermediateDirectories: true) }
let csv = Data("章节,单词,释义\n第1组,apple,n. 苹果\n第1组,\"run\",\"v. 跑, 经营\"\n第2组,blue,adj. 蓝色的\n第2组,art,n. 艺术\n".utf8)
try! csv.write(to: good.appendingPathComponent("a.csv"))
let sum = SHA256.hash(data: csv).map { String(format: "%02x", $0) }.joined()
func entry(_ id: String, _ file: String, _ sha: String) -> String {
    "{\"id\":\"\(id)\",\"name\":\"甲\",\"en\":\"A\",\"count\":3,\"note\":\"\",\"noteEn\":\"\",\"file\":\"\(file)\",\"sha256\":\"\(sha)\"}"
}
func list(_ v: Int, _ e: [String]) -> Data { Data("{\"v\":\(v),\"source\":\"\",\"sourceEn\":\"\",\"books\":[\(e.joined(separator: ","))]}".utf8) }
let index = good.appendingPathComponent("index.json")
try! list(1, [entry("a", "a.csv", sum), entry("x", "../secret.csv", sum), entry("../y", "a.csv", sum), entry("wrong", "a.csv", "00")]).write(to: index)

func fails(_ f: BookShop.Failure, _ body: () async throws -> Void) async -> Bool {
    do { try await body(); return false } catch { return (error as? BookShop.Failure) == f }
}

let c = try await BookShop.catalog(from: [good])
check(c.books.map(\.id) == ["a", "wrong"], "entries that point outside the folder are left out")
let b = try await BookShop.download(c.books[0], from: [good])
check(b.wordCount == 4 && b.chapters.count == 2 && b.meaningCount == 4, "a book is read with its groups and meanings")
check(b.chapters[0].items[1][1].contains("经营"), "a meaning with a comma stays whole")
check(b.chapters[1].items.contains { $0[0] == "art" }, "art is a word here, not a part of speech")
check(b.shelfID == "dl-a", "the shelf id comes from the list")
check(await fails(.broken) { _ = try await BookShop.download(c.books[1], from: [good]) }, "a wrong checksum is refused")
let viaSecond = try await BookShop.download(c.books[0], from: [empty, good])
check(viaSecond.wordCount == 4, "the second server is used when the first fails")
check(await fails(.offline) { _ = try await BookShop.catalog(from: [empty]) }, "no server: says so")
try! list(2, []).write(to: index)
check(await fails(.newer) { _ = try await BookShop.catalog(from: [good]) }, "a newer list asks for a newer app")
try! Data("<html>".utf8).write(to: index)
check(await fails(.broken) { _ = try await BookShop.catalog(from: [good]) }, "a web page instead of the list is refused")
try? FileManager.default.removeItem(at: dir)
print(bad == 0 ? "All passed" : "\(bad) failed")
exit(bad == 0 ? 0 : 1)
