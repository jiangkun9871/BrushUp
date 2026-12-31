import Foundation

// Checks the rules for the daily review limit and for what look-ups cost. It compiles together with the app's own rules:
//
//   swiftc BrushUp/Core.swift BrushUp/Explain.swift tools/tests/main.swift -o /tmp/tests && /tmp/tests

var failed = 0
func check(_ ok: Bool, _ what: String, line: Int = #line) {
    if !ok { failed += 1 }
    print(ok ? "ok    \(what)" : "FAIL  \(what) (line \(line))")
}

// MARK: Today's share

check(reviewShare(due: 1172, again: 0, done: 0, cap: 0) == 1172, "no limit: everything due")
check(reviewShare(due: 1172, again: 0, done: 0, cap: 400) == 400, "over the limit: only the limit")
check(reviewShare(due: 1022, again: 0, done: 150, cap: 400) == 250, "reviews done today count towards the limit")
check(reviewShare(due: 772, again: 0, done: 400, cap: 400) == 0, "limit reached: done for today")
check(reviewShare(due: 779, again: 7, done: 400, cap: 400) == 7, "missed words still have to be finished")
check(reviewShare(due: 80, again: 0, done: 0, cap: 400) == 80, "under the limit: nothing changes")
check(reviewShare(due: 500, again: 0, done: 450, cap: 400) == 0, "limit lowered below what is done: never negative")

// MARK: The forecast

let t = 20_000
func words(_ n: Int, _ lv: Int, due: Int) -> [[Int]] { Array(repeating: [St.learn, lv, due, 0, 3, due - INTERVALS[lv]], count: n) }
let none = [Int](repeating: 0, count: 30)
let late = words(600, 3, due: t - 1) + words(500, 4, due: t)

let free = planReviews(late, new: none, today: t, keep: 0.9)
check(free.rev[0] == 1100 && free.held.allSatisfy { $0 == 0 }, "no limit: all on the first day, nothing held")

let capped = planReviews(late, new: none, today: t, keep: 0.9, cap: 400)
check(capped.rev.allSatisfy { $0 <= 400 }, "never more than the limit on any day")
check(capped.rev[0] == 400 && capped.held[0] == 700, "the rest is held")
check(capped.held.last == 0, "the backlog is cleared")

let part = planReviews(late, new: none, today: t, keep: 0.9, cap: 400, done: 150, again: 5)
check(part.rev[0] == 255, "today's part: what is left of the limit, plus missed words")

// Everything recognised, highest level: each word is reviewed exactly once, whatever the limit
let once = planReviews(words(1000, MAX_LV, due: t), new: none, today: t, keep: 1, cap: 300)
check(once.rev.reduce(0, +) == 1000 && Array(once.rev.prefix(5)) == [300, 300, 300, 100, 0], "no word is lost or counted twice")

// MARK: Settings

let old = try! JSONDecoder().decode(Settings.self, from: Data(#"{"daily":50}"#.utf8))
check(old.revMax == 0 && old.daily == 50, "settings saved before the limit existed: no limit")
var set = Settings()
set.revMax = 400
let back = try! JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(set))
check(back.revMax == 400, "the limit is saved")

// MARK: Look-ups: the balance, and what an answer cost

func json(_ s: String) -> Data { Data(s.utf8) }
let purse = Explain.credit(json(#"{"is_available":true,"balance_infos":[{"currency":"USD","total_balance":"0.00"},{"currency":"CNY","total_balance":"12.50"}]}"#))
check(purse == Explain.Credit(total: 12.5, currency: "CNY") && purse?.text == "¥12.50", "the currency with money in it")
check(Explain.credit(json("<html>")) == nil, "not a balance")
check(Explain.cost(json(#"{"usage":{"prompt_tokens":300,"completion_tokens":200,"prompt_cache_hit_tokens":100}}"#)) == [2004, 301], "cached, new and written tokens each at their price")
check(Explain.cost(json(#"{"choices":[]}"#)) == [0, 0], "no usage given: nothing counted")
check(Explain.looksLeft(purse!, spent: [2, 4000, 600]) == 6250, "what is left at the average price")
check(Explain.looksLeft(purse!, spent: [0, 0, 0]) == nil, "no estimate before the first look-up")
check(Explain.creditURL(Explain.address) != nil && Explain.creditURL("https://example.com/v1") == nil, "the balance is asked of DeepSeek only")

print(failed == 0 ? "All passed" : "\(failed) failed")
exit(failed == 0 ? 0 : 1)
