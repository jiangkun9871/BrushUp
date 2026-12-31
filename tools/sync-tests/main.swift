import Foundation

// Checks that syncing with the examples in a file of their own gives the same result as one big file:
//
//   swiftc BrushUp/Core.swift BrushUp/Sync.swift tools/sync-tests/main.swift -o /tmp/sync-tests && /tmp/sync-tests
//
// With two sync files as arguments (copies, they are only read), it compares both ways on real data and prints the sizes.

var failed = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) {
    if !ok { failed += 1 }
    print(ok ? "ok    \(what)" : "FAIL  \(what) (line \(line))")
}

/// Everything as text in a fixed order, for comparing
func text(_ d: AppData) -> String {
    let e = JSONEncoder()
    e.outputFormatting = .sortedKeys
    var x = d
    x.scr = []
    return String(data: try! e.encode(x), encoding: .utf8)! + d.scr.sorted().joined(separator: ",")
}

/// Merges the old way (one file) and the new way (progress, then examples)
func bothWays(_ mine: AppData, _ theirs: AppData) -> (AppData, AppData) {
    var a = mine, b = mine, light = theirs
    _ = a.merge(theirs, from: "peer")
    light.extras = [:]
    _ = b.merge(light, from: "peer")
    _ = b.mergeExtras(theirs.extras)
    return (a, b)
}

let long = ["", "One.", "一。", "", "", "", "x"], short = ["", "Two.", "二。"], other = ["", "Three.", "三。", "", "", "", "y"]

var phone = AppData(), mac = AppData()
phone.prog = ["adapt": [1, 4, 20_010, 0, 5, 20_006]]
phone.mod = ["adapt": 200]
phone.stats = Stats(day: 20_006, nw: 0, rv: 56)
phone.extras = ["adapt": long, "quite": other, "luggage": other]
mac.prog = ["adapt": [1, 3, 20_006, 0, 4, 20_003]]
mac.mod = ["adapt": 100]
mac.extras = ["quite": long, "luggage": short]

let (one, two) = bothWays(mac, phone)
check(text(one) == text(two), "split files merge to the same result as one file")
check(two.prog["adapt"] == phone.prog["adapt"], "the later progress wins")
check(two.logs["peer"]?.first?[2] == 56, "the other device's study log arrives")
check(two.extras["adapt"] == long, "a missing example is filled in")
check(two.extras["quite"] == long, "an existing example stays")
check(two.extras["luggage"] == other, "an old short record is replaced by a full one")

// Progress without examples must not take any away
var kept = mac, light = phone
light.extras = [:]
_ = kept.merge(light, from: "peer")
check(kept.extras == mac.extras, "a file without examples removes none")
check(!kept.mergeExtras(mac.extras), "nothing new: nothing changes")

// Examples alone must not touch progress or the study log
var only = two
_ = only.mergeExtras(["new": long])
only.extras["new"] = nil
check(text(only) == text(two), "examples change nothing else")

// After a reinstall the device has few examples; the ones already in its file are kept
var fresh = ExtrasFile(dev: "a", books: ["zj": ["quite": long]])
fresh.fill(from: ExtrasFile(dev: "a", books: ["zj": ["quite": other, "adapt": long], "mine": ["x": long]]))
check(fresh.books["zj"] == ["quite": long, "adapt": long] && fresh.books["mine"] == ["x": long], "a nearly empty device doesn't wipe the examples file")

let a = CommandLine.arguments
if a.count == 3 {
    struct File: Decodable { var books: [String: AppData] }
    let f = a[1...2].map { try! JSONDecoder().decode(File.self, from: Data(contentsOf: URL(fileURLWithPath: $0))) }
    for (id, x) in f[0].books {
        guard let y = f[1].books[id] else { continue }
        for (m, o) in [(x, y), (y, x)] {
            let (p, q) = bothWays(m, o)
            check(text(p) == text(q), "real data, book \(id): same result")
            var l = o
            l.extras = [:]
            let n = { (d: AppData) in try! JSONEncoder().encode(d).count / 1024 }
            print("      \(n(o)) KB before, \(n(l)) KB now")
        }
    }
}

// MARK: Check-ins of several books together

do {
    let t = Day.today
    var a = AppData(), b = AppData()
    a.hist = [[t - 3, 2, 5], [t - 2, 1, 4]]
    a.checks = [t - 3, t - 2]
    a.checkFrom = t - 3
    a.logs = ["mac": [[t - 2, 0, 6]]]
    b.stats = Stats(day: t - 1, nw: 7, rv: 0)
    b.hist = [[t - 2, 3, 0]]
    b.checks = [t - 1]
    b.checkFrom = t - 1
    let both = BookDays.together([BookDays(a), BookDays(b)])
    check(both.done == [t - 3, t - 2, t - 1], "days checked in with either book count")
    check(both.rows[t - 2] == [4, 10], "a day's numbers add up over books and devices")
    check(both.from == t - 3, "check-ins started with the first book")
    let saved = try! JSONDecoder().decode(BookDays.self, from: JSONEncoder().encode(a))
    check(saved == BookDays(a), "read from the saved book: the same")
    var old = AppData()
    old.hist = [[t - 9, 1, 1], [t, 1, 0]]
    check(BookDays(old).done == [t - 9], "a book from before check-ins: past study days count, today not yet")
}

print(failed == 0 ? "All passed" : "\(failed) failed")
exit(failed == 0 ? 0 : 1)
