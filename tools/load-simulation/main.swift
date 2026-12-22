import Foundation

// Simulates four months of study with BrushUp's schedule, with and without load smoothing, and with SM-2 and FSRS-4.5:
// how many reviews there are, how evenly they fall on the days, and how much is remembered.
// Everything is then repeated with learners whose memory does not match the model FSRS assumes.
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

/// How well a simulated learner remembers. The standard is FSRS-4.5 with its default parameters:
/// https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm
struct Learner {
    var name = "Average memory"
    var gain = 1.0              // how much a review strengthens a word, compared with the average
    var start = 1.0             // how long a word lasts after the first day, compared with the average
    var spread = 0.0            // how much learners differ from each other (standard deviation, logarithmic)
    var exponential = false     // forgetting follows an exponential curve instead of a power curve

    /// The parameters of one learner
    func parameters(_ random: inout SplitMix) -> [Double] {
        func normal() -> Double {
            let u = Double.random(in: 1e-9..<1, using: &random), v = Double.random(in: 0..<1, using: &random)
            return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
        }
        var w = Memory.standard
        w[8] += log(gain) + spread * normal()
        let first = start * exp(spread * normal())
        w[0] *= first
        w[2] *= first
        return w
    }
}

/// Memory of one word
struct Memory {
    static let standard = [0.4872, 1.4003, 3.7145, 13.8206, 5.1618, 1.2298, 0.8975, 0.031, 1.6474, 0.1367,
                           1.0461, 2.1072, 0.0793, 0.3246, 1.587, 0.2272, 2.8755]
    let w: [Double]
    let exponential: Bool
    var stability: Double       // days until the chance of recalling the word drops to 90%
    var difficulty: Double      // 1 to 10

    /// First sight of a word: it is either known already or new
    init(known: Bool, _ w: [Double] = standard, exponential: Bool = false) {
        self.w = w
        self.exponential = exponential
        stability = known ? w[2] : w[0]
        difficulty = Memory.clamp(w[4] - (known ? 0 : -2) * w[5])
    }

    /// Chance of recalling the word this many days after the last review
    func recall(after days: Int) -> Double {
        exponential ? pow(0.9, Double(days) / stability) : pow(1 + 19.0 / 81.0 * Double(days) / stability, -0.5)
    }

    mutating func review(recognised: Bool, after days: Int) {
        let r = recall(after: days)
        if recognised {
            stability *= 1 + exp(w[8]) * (11 - difficulty) * pow(stability, -w[9]) * (exp(w[10] * (1 - r)) - 1)
        } else {
            stability = min(stability, w[11] * pow(difficulty, -w[12]) * (pow(stability + 1, w[13]) - 1) * exp(w[14] * (1 - r)))
        }
        difficulty = Memory.clamp(w[7] * w[4] + (1 - w[7]) * (difficulty - w[6] * (recognised ? 0 : -2)))
    }

    private static func clamp(_ d: Double) -> Double { min(10, max(1, d)) }
}

/// How the day of the next review is chosen
enum Schedule {
    case brushUp(smooth: Bool)
    case sm2                        // https://super-memory.org/english/ol/sm2.htm, with grade 4 for a recognised word and less than 3 for a missed one
    case fsrs(target: Double)       // waits until the chance of recalling the word has dropped to the target

    var name: String {
        switch self {
        case .brushUp(let smooth): return smooth ? "BrushUp" : "BrushUp without smoothing"
        case .sm2: return "SM-2"
        case .fsrs(let target): return "FSRS-4.5, target \(String(format: "%g", (target * 1000).rounded() / 10))%"
        }
    }
}

struct Result {
    var perDay: [Int] = []      // reviews due on each day
    var total = 0               // reviews in the whole time
    var recognised = 0.0        // share of reviews in which the word was recognised
    var remembered = 0.0        // average chance of recalling a learned word the day after the simulation ends
}

/// Someone who learns 16 new words on weekdays and 100 on weekend days, and knows half of them at first sight
func simulate(_ schedule: Schedule, _ learner: Learner = Learner(), seed: UInt64, days: Int = 120, words: Int = 3000) -> Result {
    var random = SplitMix(state: seed), other = SplitMix(state: seed &+ 99_991)
    let own = learner.parameters(&other)
    func fresh(_ known: Bool) -> Memory { Memory(known: known, own, exponential: learner.exponential) }
    var progress: [[Int]] = [], memory: [Memory] = []
    var estimate: [Memory] = []                         // for FSRS: what it believes about each word, from the answers alone
    var streak: [Int] = [], interval: [Int] = []        // for SM-2
    var due: [Int: [Int]] = [:], load: [Int: Int] = [:]
    var result = Result(), left = words, right = 0
    for today in 1...days {
        var queue = due.removeValue(forKey: today) ?? []
        result.perDay.append(queue.count)
        let new = min(left, today % 7 == 6 || today % 7 == 0 ? 100 : 16)
        left -= new
        for _ in 0..<new {
            progress.append([0, 0, 0, 0, 0, 0])
            memory.append(fresh(false))
            estimate.append(Memory(known: false))
            streak.append(0)
            interval.append(0)
            queue.append(progress.count - 1)
        }
        for i in queue {
            let isNew = progress[i][4] == 0
            let gap = today - progress[i][5]
            let knows = Double.random(in: 0..<1, using: &random) < (isNew ? 0.5 : memory[i].recall(after: gap))
            if isNew {
                memory[i] = fresh(knows)
                estimate[i] = Memory(known: knows)
            } else {
                memory[i].review(recognised: knows, after: gap)
                estimate[i].review(recognised: knows, after: gap)
                result.total += 1
                if knows { right += 1 }
            }
            var r = applyGrade(isNew ? nil : progress[i], knows ? .yes : .no, today, nil)
            while r.need > 0 { r = applyGrade(r.p, .yes, today, r.need) }     // same-day repeats until it passes; they don't change the memory
            var p = r.p
            switch schedule {
            case .brushUp(let smooth):
                if p[0] != St.learn { p[2] = 0 }            // mastered: no more reviews
                else if smooth { p[2] = spreadDay(p[2], p[1]) { Double(load[$0] ?? 0) } }
            case .sm2:
                streak[i] = knows ? streak[i] + 1 : 1
                interval[i] = streak[i] == 1 ? 1 : (streak[i] == 2 ? 6 : Int((Double(interval[i]) * 2.5).rounded(.up)))
                p[2] = today + interval[i]
            case .fsrs(let target):
                p[2] = today + max(1, Int((estimate[i].stability * 81.0 / 19.0 * (pow(target, -2) - 1)).rounded()))
            }
            if p[2] > today {
                load[p[2], default: 0] += 1
                due[p[2], default: []].append(i)
            }
            progress[i] = p
        }
    }
    result.recognised = Double(right) / Double(max(1, result.total))
    result.remembered = progress.indices.map { memory[$0].recall(after: days + 1 - progress[$0][5]) }.reduce(0, +) / Double(progress.count)
    return result
}

func report(_ schedule: Schedule, _ learner: Learner, runs: Int) {
    var total = 0.0, mean = 0.0, peak = 0.0, deviation = 0.0, change = 0.0, recognised = 0.0, remembered = 0.0
    for seed in 1...runs {
        let result = simulate(schedule, learner, seed: UInt64(seed))
        let x = result.perDay[29..<75].map(Double.init)     // days 30 to 75, when the load is highest
        let m = x.reduce(0, +) / Double(x.count)
        total += Double(result.total)
        mean += m
        peak += x.max() ?? 0
        deviation += (x.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(x.count)).squareRoot()
        change += zip(x, x.dropFirst()).map { abs($0 - $1) }.reduce(0, +) / Double(x.count - 1)
        recognised += result.recognised
        remembered += result.remembered
    }
    let n = Double(runs)
    print("  \(schedule.name): \(Int((total / n).rounded())) reviews;",
          String(format: "per day %.0f, busiest %.0f, standard deviation %.0f, change from day to day %.0f;", mean / n, peak / n, deviation / n, change / n),
          String(format: "recognised %.1f%%, remembered %.1f%%", recognised / n * 100, remembered / n * 100))
}

let schedules: [Schedule] = [.brushUp(smooth: true), .brushUp(smooth: false), .sm2, .fsrs(target: 0.9), .fsrs(target: 0.93)]
let learners = [
    Learner(),
    Learner(name: "Memory differs from learner to learner", spread: 0.45),
    Learner(name: "Weak memory", gain: 0.6, start: 0.5),
    Learner(name: "Strong memory", gain: 1.5, start: 1.8),
    Learner(name: "Exponential forgetting", exponential: true),
    Learner(name: "Exponential forgetting, weak memory", gain: 0.6, start: 0.5, exponential: true),
]
for learner in learners {
    print(learner.name)
    for schedule in schedules { report(schedule, learner, runs: 200) }
}
print("FSRS-4.5 with targets around 93%, average memory")
for target in [0.92, 0.925, 0.928, 0.93, 0.935, 0.94] { report(.fsrs(target: target), Learner(), runs: 200) }
