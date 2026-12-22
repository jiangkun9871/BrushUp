// Simulates how many reviews fall on each day, with and without load smoothing.
// It compiles together with the app's own rules, so the numbers always match the app:
//
//   swiftc -O BrushUp/Core.swift tools/load-simulation/main.swift -o /tmp/load && /tmp/load

/// A small seeded generator, so every run gives the same numbers
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Reviews due on each day for someone who learns 16 new words on weekdays and 100 on weekend days
func simulate(smooth: Bool, seed: UInt64, days: Int = 120, words: Int = 3000, recognised: Double = 0.87) -> [Int] {
    var random = SplitMix(state: seed)
    var progress: [[Int]] = [], due: [Int: [Int]] = [:], load: [Int: Int] = [:]
    var perDay: [Int] = [], left = words
    for today in 1...days {
        var queue = due.removeValue(forKey: today) ?? []
        perDay.append(queue.count)
        let new = min(left, today % 7 == 6 || today % 7 == 0 ? 100 : 16)
        left -= new
        for _ in 0..<new {
            progress.append([0, 0, 0, 0, 0, 0])
            queue.append(progress.count - 1)
        }
        for i in queue {
            let isNew = progress[i][4] == 0
            let knows = Double.random(in: 0..<1, using: &random) < (isNew ? 0.5 : recognised)
            var r = applyGrade(isNew ? nil : progress[i], knows ? .yes : .no, today, nil)
            while r.need > 0 { r = applyGrade(r.p, .yes, today, r.need) }     // same-day repeats until it passes
            var p = r.p
            if p[0] == St.learn {
                if smooth { p[2] = spreadDay(p[2], p[1]) { Double(load[$0] ?? 0) } }
                load[p[2], default: 0] += 1
                due[p[2], default: []].append(i)
            }
            progress[i] = p
        }
    }
    return perDay
}

let runs = 200
for smooth in [false, true] {
    var mean = 0.0, peak = 0.0, deviation = 0.0, change = 0.0
    for seed in 1...runs {
        let x = simulate(smooth: smooth, seed: UInt64(seed))[29..<75].map(Double.init)     // days 30 to 75
        let m = x.reduce(0, +) / Double(x.count)
        mean += m
        peak += x.max() ?? 0
        deviation += (x.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(x.count)).squareRoot()
        change += zip(x, x.dropFirst()).map { abs($0 - $1) }.reduce(0, +) / Double(x.count - 1)
    }
    let n = Double(runs)
    print(smooth ? "With smoothing:   " : "Without smoothing:",
          "mean \((mean / n).rounded()), busiest day \((peak / n).rounded()),",
          "standard deviation \((deviation / n).rounded()), day-to-day change \((change / n).rounded())")
}
