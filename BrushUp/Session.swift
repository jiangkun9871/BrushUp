import Foundation
import UIKit
import AVFoundation
import UserNotifications

/// One study session: missed words come back a few cards later.
/// New words, reviews and focus practice each have their own session: starting one parks the others, to be resumed any time
final class SessionModel: ObservableObject {
    enum Phase { case front, back }
    /// learn new words / review due words / focus practice on hard words
    enum Kind { case new, review, focus }

    let store: Store
    @Published var presented = false
    @Published var cur: String? = nil
    @Published var phase: Phase = .front
    @Published var pick: Answer? = nil
    /// Answered Know on the front but the back shows it was wrong: tap the card to mark it (tap again to undo)
    @Published private(set) var wrong = false
    /// Listening mode: the front of this card only plays the word
    @Published private(set) var byEar = false
    /// Couldn't tell by ear and revealed the word
    @Published private(set) var peeked = false
    /// The word is still hidden (not revealed)
    var veiled: Bool { byEar && !peeked }
    /// Known only after seeing the word, so it is played again a few cards later: word → times scheduled so far
    private var relisten: [String: Int] = [:]
    /// The card's final grade: Know but marked wrong → Don't know; only misheard → Unsure (down one level, not back to level 1)
    var grade: Answer? { wrong ? (veiled ? .fuzzy : .no) : pick }
    var bad: Bool { grade == .no || grade == .fuzzy }
    @Published var finished = false
    /// This session completed everything for the day and earned the check-in (the end page becomes the check-in page)
    @Published private(set) var checked = false
    @Published private(set) var doneCount = 0
    @Published private(set) var undoWord: String? = nil
    /// Which kind of session this is
    @Published private(set) var kind: Kind = .review
    /// Whether this session is focus practice
    var focus: Bool { kind == .focus }
    /// Seconds taken before answering Know on this card (only set when over the limit; the back mentions it)
    @Published private(set) var slowSecs: Int? = nil
    /// The group being spelled: passed words are spelled once there are enough of them (or the session ends)
    @Published private(set) var spell: SpellRun? = nil
    var spelling: Bool { spell != nil }
    /// Passed words waiting to be spelled
    private var pending: [String] = []
    /// Result of the last group, shown when it is finished
    private(set) var spellReport: (right: Int, tried: Int) = (0, 0)
    private var shownAt = Date()
    private var spellAt = Date()
    private(set) var queue: [String] = []
    private(set) var total = 0
    private(set) var need: [String: Int] = [:]
    private(set) var started = Date()
    private(set) var nNew = 0
    private(set) var nRev = 0
    private(set) var nPass = 0          // Focus practice: words removed from the hard list this session
    private(set) var nFirst = 0         // Focus practice: words recognised at first sight (and not slowly) this session
    private var tried = Set<String>()   // Focus practice: words already answered once this session
    private var done = Set<String>()

    private var undoToken = 0
    /// Time to the first tap on this card; still used for the slow check after going back to the front
    private var answeredAfter: TimeInterval? = nil

    /// For undo: the session and the word as they were before each grade or cross-off
    private struct Step {
        let round: Round
        let k: String
        let prog: [Int]?
        let hard: [Int]?
        let stats: Stats
        let day: Int
        let kill: Bool
        let ear: [Int]
        let revs: [Int]?
    }
    @Published private var history: [Step] = []

    /// Whether a right swipe can go back and a left swipe forward (checked first, so the card doesn't fly off for nothing)
    var canGoBack: Bool {
        if let r = spell { return r.step == 0 && !history.isEmpty }     // while spelling, only the first word can go back
        return !history.isEmpty || (phase == .back && cur != nil && !finished)
    }
    var canForward: Bool { cur != nil && !finished }
    /// Whether a right swipe just flips this card to its front: yes on the back (hide the answer and choose again); on the front it returns to the previous word
    var backIsFlip: Bool { phase == .back && cur != nil && !finished && !spelling }

    /// Whether this mode includes spelling (switch at the top left of the study page and in settings)
    var spellOn: Bool {
        let c = store.data.settings
        switch kind {
        case .new: return c.spellNew
        case .review: return c.spellRev
        case .focus: return c.spellFocus
        }
    }
    func setSpell(_ on: Bool) {
        store.mutate { d in
            switch kind {
            case .new: d.settings.spellNew = on
            case .review: d.settings.spellRev = on
            case .focus: d.settings.spellFocus = on
            }
        }
        if !on {
            pending = []
            if spelling {
                spell = nil
                next()
            }
        }
    }

    /// Whether this mode is by ear. Not for new words: you can't recognise a word you have never met
    var earOn: Bool {
        let c = store.data.settings
        return kind == .review ? c.earRev : (kind == .focus && c.earFocus)
    }
    func setEar(_ on: Bool) {
        guard kind != .new else { return }
        store.mutate { d in
            if kind == .review { d.settings.earRev = on } else { d.settings.earFocus = on }
        }
        guard phase == .front, !spelling, let k = cur else { return }
        byEar = on && canHear(k)
        peeked = false
        if byEar { sayCur() }
    }
    /// Only words studied before are tested by ear
    private func canHear(_ k: String) -> Bool {
        guard let p = store.data.prog[k], p.count >= 6 else { return false }
        return p[4] > 0
    }
    /// Can't tell by ear: reveal the word first, then answer
    func peek() {
        guard phase == .front, veiled, cur != nil else { return }
        peeked = true
        Feedback.tap(store.data.settings)
    }
    /// This card is a replay: its level is settled, it is only being heard again
    func relistening(_ k: String) -> Bool { relisten[k] != nil && (need[k] ?? 0) == 0 }

    /// Time spent on this card, added to today's total (45 seconds at most, so walking away doesn't count)
    private func clock(_ from: Date) -> Int { Int(min(45, max(0, Date().timeIntervalSince(from))).rounded()) }

    /// Time spent in another app doesn't count: coming back after a look elsewhere is not a slow answer
    func away(_ secs: TimeInterval) { shownAt = min(Date(), shownAt.addingTimeInterval(max(0, secs))) }

    /// The word has passed for today: queue it for spelling if that is on
    private func passed(_ k: String) {
        if spellOn, store.needsSpell(k), !pending.contains(k) { pending.append(k) }
    }

    /// After grading a word: go to spelling if a group is ready, otherwise show the next one
    private func advance() {
        pending = pending.filter { store.needsSpell($0) }
        guard spellOn, !pending.isEmpty, pending.count >= max(1, store.data.settings.spellGroup) || queue.isEmpty else { return next() }
        // Mix in a few words misspelled on earlier days
        var list = (pending + store.owedSpell(3, not: Set(pending))).shuffled()
        // don't start with the one whose answer was just shown
        if list.count > 1, list[0] == cur { list.swapAt(0, list.count - 1) }
        pending = []
        spell = SpellRun(list)
        saySpell()
    }

    /// Result of this spelling card: only the first attempt counts
    func judgeSpell(_ ok: Bool) {
        guard var r = spell, let w = r.cur else { return }
        let first = r.judge(ok)
        spell = r
        if first { store.recordSpell(w, ok) }
    }

    /// Next word to spell; back to studying after the group
    func moveSpell(skip: Bool) {
        guard var r = spell else { return }
        let secs = clock(spellAt)
        store.mutate { d in
            if kind == .new { d.stats.ns += secs } else if kind == .review { d.stats.rs += secs }
        }
        r.move(skip: skip)
        if r.cur == nil {
            spellReport = (r.right, r.tried)
            spell = nil
            next()
        } else {
            spell = r
            saySpell()
        }
    }

    private func saySpell() {
        spellAt = Date()
        guard store.data.settings.auto, let k = spell?.cur, let w = store.byKey[k]?.w else { return }
        let step = spell?.step, accent = store.data.settings.accent
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            if let r = self?.spell, r.step == step, self?.presented == true { Speaker.shared.speak(w, accent: accent) }
        }
    }

    private func sayCur() {
        guard store.data.settings.auto || veiled, let k = cur, let w = store.byKey[k]?.w else { return }
        // Listening mode: read the example after the word, for context
        let more = veiled && store.data.settings.earSent ? sentence(k) : nil
        Speaker.shared.speak(w, accent: store.data.settings.accent, then: more)
    }

    /// The word's example sentence (none until it has been looked up)
    func sentence(_ k: String) -> String? {
        guard let ex = store.extra(k), ex.count > 1, !ex[1].isEmpty else { return nil }
        return ex[1]
    }

    /// Read only the example
    func saySentence() {
        guard let k = cur, let t = sentence(k) else { return }
        Speaker.shared.speak(t, accent: store.data.settings.accent)
    }

    /// The first few cards of the session (used to hint at the swipe gestures)
    var early: Bool { history.count < 3 && !finished }

    private func pushStep(_ k: String, kill: Bool = false) {
        history.append(Step(round: capture(), k: k, prog: store.data.prog[k], hard: store.data.hard[k],
                            stats: store.data.stats, day: Day.today, kill: kill, ear: Array(store.skill(k)[6...8]), revs: store.data.revs[k]))
        if history.count > 50 { history.removeFirst() }
    }

    /// Swipe right = one step back, the exact opposite of swiping left:
    /// on the back → hide the answer and choose again on this card's front (this is how to fix a mistaken Don't know);
    /// on the front → return to the back of the previous word, with its Know / Don't know and "I was wrong" choices intact and that grade undone
    @discardableResult
    func goBack() -> Bool {
        if spelling {           // Return to the last word before this group started
            guard canGoBack else { return false }
            popStep()
            return true
        }
        if phase == .back, cur != nil, !finished {
            clearUndo()
            phase = .front
            pick = nil
            wrong = false
            slowSecs = nil
            return true
        }
        if !history.isEmpty {
            popStep()
            return true
        }
        return false
    }

    /// Swipe left: front → Know, flip to check the back; back → same as tapping Next
    @discardableResult
    func forward() -> Bool {
        guard cur != nil, !finished, !spelling else { return false }
        if phase == .front {
            answer(.yes)
        } else {
            commit(grade ?? .no)
        }
        return true
    }

    /// Tapping the card on the back: answered Know but it was wrong → marked wrong; tap again to go back to Know
    @discardableResult
    func toggleWrong() -> Bool {
        guard phase == .back, !spelling, pick == .yes, cur != nil, !finished else { return false }
        clearUndo()
        wrong.toggle()
        if wrong {
            Feedback.answer(.no, store.data.settings)
        } else {
            Feedback.swipe(store.data.settings, ok: true)
        }
        return true
    }

    private func popStep() {
        guard let st = history.popLast() else { return }
        clearUndo()
        store.mutate { d in
            d.prog[st.k] = st.prog
            d.hard[st.k] = st.hard
            d.revs[st.k] = st.revs
            if st.day == Day.today { d.stats = st.stats }
            if d.skill[st.k] != nil { d.skill[st.k] = Array(AppData.padSkill(d.skill[st.k])[0..<6]) + st.ear }
        }
        // Restore that exact moment: usually the back of the previous word (choice kept), or the side it was crossed off from
        restore(st.round)
    }

    /// The complete state of a session, used to park an unfinished one
    private struct Round {
        var kind: Kind = .review
        var queue: [String] = []
        var total = 0
        var done = Set<String>()
        var doneCount = 0
        var need: [String: Int] = [:]
        var started = Date()
        var nNew = 0
        var nRev = 0
        var nPass = 0
        var nFirst = 0
        var tried = Set<String>()
        var cur: String? = nil
        var phase: Phase = .front
        var pick: Answer? = nil
        var wrong = false
        var slowSecs: Int? = nil
        var pending: [String] = []
        var spell: SpellRun? = nil
        var byEar = false
        var peeked = false
        var relisten: [String: Int] = [:]
    }
    /// Unfinished sessions of the other kinds, parked
    @Published private var parked: [Kind: Round] = [:]

    private func capture() -> Round {
        Round(kind: kind, queue: queue, total: total, done: done, doneCount: doneCount, need: need, started: started,
              nNew: nNew, nRev: nRev, nPass: nPass, nFirst: nFirst, tried: tried, cur: cur, phase: phase, pick: pick, wrong: wrong, slowSecs: slowSecs, pending: pending, spell: spell,
              byEar: byEar, peeked: peeked, relisten: relisten)
    }

    private func restore(_ r: Round) {
        store.flushExtras()
        pending = r.pending
        spell = r.spell
        byEar = r.byEar
        peeked = r.peeked
        relisten = r.relisten
        kind = r.kind
        queue = r.queue
        total = r.total
        done = r.done
        doneCount = r.doneCount
        need = r.need
        started = r.started
        nNew = r.nNew
        nRev = r.nRev
        nPass = r.nPass
        nFirst = r.nFirst
        tried = r.tried
        cur = r.cur
        phase = r.phase
        pick = r.pick
        wrong = r.wrong
        slowSecs = r.slowSecs
        finished = false
        shownAt = Date()
        if phase == .front && !spelling { sayCur() }
    }

    /// Before starting a new session: park the current one if it is another kind and unfinished; an old one of the same kind is replaced
    private func prepare(_ k: Kind) {
        clearUndo()
        history = []
        checked = false
        if kind != k && live { parked[kind] = capture() }
        parked[k] = nil
        pending = []
        spell = nil
        relisten = [:]
    }

    private static func isLive(_ r: Round?) -> Bool {
        guard let r = r else { return false }
        return r.total > 0 && r.cur != nil
    }

    /// Whether a given kind has an unfinished session (whichever kind is current)
    func going(_ k: Kind) -> Bool { k == kind ? live : SessionModel.isLive(parked[k]) }
    /// How many words are left in the unfinished session of a given kind
    func leftIn(_ k: Kind) -> Int {
        if k == kind { return live ? left : 0 }
        return parked[k].map { max(0, $0.total - $0.doneCount) } ?? 0
    }
    var focusLive: Bool { going(.focus) }
    var focusLeft: Int { leftIn(.focus) }

    /// New words being learned that haven't passed yet. Once answered they count as due today, but they belong to the new-word session and mustn't be counted as reviews too
    private var learning: Set<String> {
        if kind == .new { return live ? Set(queue + [cur].compactMap { $0 }) : [] }
        guard let r = parked[.new], SessionModel.isLive(r) else { return [] }
        return Set(r.queue + [r.cur].compactMap { $0 })
    }

    /// New words left to learn and reviews left to do today (the two numbers on the home page)
    var newCount: Int { going(.new) ? leftIn(.new) : store.newLeft }
    var reviewCount: Int {
        if going(.review) { return leftIn(.review) }
        let t = Day.today
        let mine = learning.filter { k in
            guard let p = store.data.prog[k], p.count >= 6 else { return false }
            return p[0] == St.learn && p[2] <= t
        }.count
        return max(0, store.reviewLeft - mine)
    }

    /// Resume an unfinished session if there is one, otherwise start a new one
    func go(_ k: Kind) {
        if going(k) { resume(k) } else if k == .focus { _ = startFocus() } else { _ = start(k) }
    }

    /// Resume an unfinished session of a given kind; if it is the parked one, swap it with the current one
    func resume(_ k: Kind) {
        clearUndo()
        let same = k == kind
        if k != kind, let p = parked[k], SessionModel.isLive(p) {
            if live { parked[kind] = capture() }
            parked[k] = nil
            history = []
            checked = false
            restore(p)
        }
        presented = true
        // Closed and reopened: restart the timer and read the word again (a swapped-in session already read its front in restore)
        shownAt = Date()
        if phase == .front { answeredAfter = nil }
        if spelling { saySpell() } else if same || phase == .back { sayCur() }
    }

    init(store: Store) {
        self.store = store
        store.onBookSwitch = { [weak self] in self?.discard() }
        // The study page is open and this word isn't up yet: hold the examples found and add them when the card changes
        store.holdExtra = { [weak self] k in
            guard let self = self else { return false }
            return self.presented && k != self.cur
        }
    }

    /// Drop the session when switching books (grades given are already saved)
    func discard() {
        clearUndo()
        presented = false
        clearRound()
        kind = .review
        parked = [:]
    }

    /// A new day: drop yesterday's unfinished sessions and schedule afresh. Grades were saved long ago, and words not reached will be scheduled again today
    func dropOld() {
        guard !presented else { return }
        let t = Day.today
        if parked.values.contains(where: { Day.number($0.started) != t }) {
            parked = parked.filter { Day.number($0.value.started) == t }
        }
        if live && Day.number(started) != t { clearRound() }
    }

    /// After merging study from another device, unfinished sessions may contain words already done, so drop and rebuild them (all grades are saved, nothing is lost)
    func dropAll() {
        guard !presented else { return }
        clearUndo()
        if live || !parked.isEmpty {
            clearRound()
            parked = [:]
        }
    }

    /// The daily limit has changed: drop an unfinished review session, so the next one has the right size (all grades are saved)
    func dropReview() {
        guard !presented else { return }
        parked[.review] = nil
        if kind == .review && live {
            clearUndo()
            clearRound()
        }
    }

    private func clearRound() {
        byEar = false
        peeked = false
        relisten = [:]
        spell = nil
        pending = []
        queue = []
        total = 0
        done = []
        doneCount = 0
        need = [:]
        cur = nil
        phase = .front
        pick = nil
        wrong = false
        finished = false
        checked = false
        tried = []
        nPass = 0
        nFirst = 0
        slowSecs = nil
        history = []
    }

    var live: Bool { total > 0 && !finished && cur != nil }
    var left: Int { max(0, total - doneCount) }

    /// Start a new-word session or a review session. extra: a few more after finishing today's new words, or today's share of the reviews
    @discardableResult
    func start(_ k: Kind, extra: Int = 0) -> Bool {
        store.rollDay()
        var q: [String] = []
        if k == .new {
            q = Array(store.eligibleNew().prefix(max(0, store.data.settings.daily - store.todayNew) + extra))
        } else {
            let t = Day.today, mine = learning
            var ws: [(k: String, p: [Int])] = []
            for (w, p) in store.data.prog where p.count >= 6 && p[0] == St.learn && p[2] <= t && store.byKey[w] != nil && !mine.contains(w) {
                ws.append((w, p))
            }
            // most easily forgotten first, so whatever is left over is the safest
            q = reviewOrder(ws, t)
            let cap = store.data.settings.revMax
            if cap > 0 {
                // Over the daily limit: the first ones in this order today, the rest on the next days.
                // Words already answered today were counted then and always stay in
                let again = Set(ws.filter { $0.p[5] == t }.map(\.k))
                var room = reviewShare(due: ws.count, again: again.count, done: store.today().rev, cap: cap) - again.count + extra
                q = q.filter { k in
                    if again.contains(k) { return true }
                    room -= 1
                    return room >= 0
                }
            }
        }
        guard !q.isEmpty else { return false }
        prepare(k)
        queue = q
        total = q.count
        done = []
        doneCount = 0
        need = [:]
        started = Date()
        nNew = 0
        nRev = 0
        nPass = 0
        nFirst = 0
        tried = []
        kind = k
        finished = false
        next()
        presented = true
        return true
    }

    /// Focus practice: pick a session from the hard words (not practised today and harder ones first), then shuffle.
    /// This is extra practice and leaves the forgetting curve alone; only its own results are kept, to decide when a word leaves the list
    @discardableResult
    func startFocus() -> Bool {
        store.rollDay()
        let list = store.hardWords()
        guard !list.isEmpty else { return false }
        // One session = the words still to practise today (same number as on the button), minus those due in today's reviews; if all are done, go through the whole list again as extra practice
        let notYet = list.filter(\.todo).map { $0.item.k }.shuffled()
        let q = notYet.isEmpty ? list.map { $0.item.k }.shuffled() : notYet
        prepare(.focus)
        queue = q
        total = q.count
        done = []
        doneCount = 0
        need = [:]
        started = Date()
        nNew = 0
        nRev = 0
        nPass = 0
        nFirst = 0
        tried = []
        kind = .focus
        finished = false
        next()
        presented = true
        return true
    }

    func next() {
        // Add the examples already looked up for the next few cards while this card changes
        store.flushExtras()
        if queue.isEmpty {
            let wasLive = cur != nil
            cur = nil
            if !focus && store.checkIn() { checked = true }
            finished = true
            if wasLive && !checked { Feedback.done(store.data.settings) }      // the celebration card plays the sound when the check-in is earned
            store.saveNow()
            return
        }
        cur = queue.removeFirst()
        phase = .front
        pick = nil
        wrong = false
        slowSecs = nil
        shownAt = Date()
        answeredAfter = nil
        peeked = false
        byEar = earOn && cur.map(canHear) == true
        let accent = store.data.settings.accent
        Speaker.shared.dropFollow()
        sayCur()
        // Fetch examples and audio for the next few cards ahead of time
        // Right after tapping Review, let the study page appear first; look-ups and downloads start a bit later
        let fetch = { [weak self] in
            guard let self = self, let k = self.cur else { return }
            Dict.ensure([k] + Array(self.queue.prefix(5)), store: self.store)
            Speaker.shared.prefetch(self.queue.prefix(3).compactMap { self.store.byKey[$0]?.w }, accent: accent)
        }
        if presented { fetch() } else { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: fetch) }
    }

    func answer(_ g: Answer) {
        guard phase == .front, let k = cur else { return }
        clearUndo()
        checkSlow(k, g)
        pick = g
        wrong = false
        phase = .back
        Feedback.answer(g, store.data.settings)
    }

    func commit(_ g: Answer) {
        guard let k = cur else { return }
        clearUndo()
        store.rollDay()
        pushStep(k)
        if let n = relisten[k], relistening(k) {
            // Just a replay: recognised means done; if not, one more time at most. The level doesn't change
            if (g == .yes && !peeked) || n >= 2 { finish(k) } else { listenAgain(k) }
            return advance()
        }
        let secs = clock(shownAt)
        if focus {
            commitFocus(k, g)
            return
        }
        // For words on the hard list, recognising them at first sight (and not slowly) in a normal review also counts as a day passed; forgetting restarts the count
        let wasHard = store.isHard(k)
        if g == .yes && slowSecs != nil { store.recordSlow(k) }
        let t = Day.today
        let p0 = store.data.prog[k]
        var base: [Int]? = nil
        if let p = p0, p.count >= 6, p[0] == St.learn || p[4] > 0 { base = p }
        let r = applyGrade(base, g, t, need[k])
        let p = r.need == 0 ? store.spread(r.p) : r.p
        store.mutate { d in
            d.prog[k] = p
            if kind == .new { d.stats.ns += secs } else { d.stats.rs += secs }
            guard r.first else { return }
            d.revs[k] = ReviewLog.add(d.revs[k], t, ReviewLog.code(g, slow: slowSecs != nil, practice: false), after: p0)
            if r.fresh {
                d.stats.nw += 1
                if kind == .new { d.stats.nc += 1 }
            } else {
                d.stats.rv += 1
                if kind == .review {
                    d.stats.rc += 1
                    if g == .yes { d.stats.ok += 1 }
                }
            }
        }
        if r.first {
            if r.fresh { nNew += 1 } else { nRev += 1 }
            // Heard as another word: not a pass, but the count isn't reset
            if wasHard { store.recordHardDay(k, g != .no, slow: slowSecs != nil || g == .fuzzy) }
            noteEar(k, g)
        }
        need[k] = r.need
        if r.need > 0 {
            let off = g == .no ? 3 : (g == .fuzzy ? 5 : 8)
            queue.insert(k, at: min(off, queue.count))
        } else if byEar && peeked && g == .yes {
            listenAgain(k)
        } else {
            finish(k)
        }
        advance()
    }

    private func finish(_ k: String) {
        done.insert(k)
        doneCount = done.count
        passed(k)
    }

    /// Known only after seeing the word: play it alone again a few cards later
    private func listenAgain(_ k: String) {
        relisten[k, default: 0] += 1
        queue.insert(k, at: min(8, queue.count))
    }

    /// Records whether the word was recognised by ear on the day's first answer. Words unknown even after being shown aren't a listening problem
    private func noteEar(_ k: String, _ g: Answer) {
        guard byEar else { return }
        if peeked { if g == .yes { store.recordEar(k, false) } } else if g != .no { store.recordEar(k, g == .yes) }
    }

    /// In a review, or a repeat within this session, taking too long to answer Know counts as slow.
    /// Words seen for the first time don't count, nor does coming back to the app after a while (over 90 seconds)
    private func checkSlow(_ k: String, _ g: Answer) {
        slowSecs = nil
        if byEar { return }         // listening mode has to play the word first, so speed is ignored
        if answeredAfter == nil { answeredAfter = Date().timeIntervalSince(shownAt) }
        let lim = store.data.settings.slowSec
        guard g == .yes, lim > 0, let secs = answeredAfter else { return }
        guard secs >= Double(lim), secs < 90 else { return }
        let p = store.data.prog[k]
        let reviewed = (p?.count ?? 0) >= 6 && (p?[4] ?? 0) > 0
        let again = (need[k] ?? 0) > 0
        let counts = focus ? !tried.contains(k) : (reviewed || again)
        guard counts else { return }
        slowSecs = Int(secs.rounded())
    }

    /// Grading in focus practice: missed words come back a few cards later and pass only when answered right; the first answer is recorded for the hard list
    private func commitFocus(_ k: String, _ g: Answer) {
        var n: Int
        if !tried.contains(k) {
            tried.insert(k)
            nRev += 1
            if g == .yes && slowSecs == nil { nFirst += 1 }
            let code = ReviewLog.code(g, slow: slowSecs != nil, practice: true)
            store.mutate { $0.revs[k] = ReviewLog.add($0.revs[k], Day.today, code, after: $0.prog[k]) }
            if store.recordHardDay(k, g != .no, slow: slowSecs != nil || g == .fuzzy) { nPass += 1 }
            noteEar(k, g)
            n = g == .yes ? 0 : (g == .fuzzy ? 1 : 2)
        } else {
            n = need[k] ?? 1
            switch g {
            case .yes: n -= 1
            case .fuzzy: n = max(n, 1)
            case .no: n = max(n, 2)
            }
        }
        n = max(0, n)
        need[k] = n
        if n > 0 {
            let off = g == .no ? 3 : (g == .fuzzy ? 5 : 8)
            queue.insert(k, at: min(off, queue.count))
        } else if byEar && peeked && g == .yes {
            listenAgain(k)
        } else {
            finish(k)
        }
        advance()
    }

    /// Cross off the current word; can be undone within 4 seconds
    func kill() {
        guard let k = cur else { return }
        let prev = store.data.prog[k]
        pushStep(k, kill: true)
        let p = prev ?? [St.new, 0, 0, 0, 0, -1]
        store.setProg(k, [St.known, p[1], p[2], p[3], p[4], p[5]])
        queue.removeAll { $0 == k }
        pending.removeAll { $0 == k }
        done.insert(k)
        doneCount = done.count
        undoWord = store.byKey[k]?.w ?? k
        undoToken += 1
        let token = undoToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self = self, self.undoToken == token else { return }
            self.undoWord = nil
        }
        Feedback.kill(store.data.settings)
        advance()
    }

    /// Undo in the bar shown after crossing off: reverts only that one
    func undoKill() {
        guard history.last?.kill == true else { clearUndo(); return }
        popStep()
    }

    /// Hide the "crossed off" bar
    private func clearUndo() {
        guard undoWord != nil else { return }
        undoWord = nil
        undoToken += 1
    }

    func close() {
        clearUndo()
        presented = false
        Speaker.shared.dropFollow()
        store.flushExtras()
        // Closed when only spelling was left: the session counts as finished, and unspelled words are spelled the next time they pass
        if spelling && queue.isEmpty { clearRound() }
        if finished {
            total = 0
            history = []
        }
        dropOld()
    }
}

/// Haptics and sound effects: sounds only on the study page, the sift page just vibrates
enum Feedback {
    private static let notif = UINotificationFeedbackGenerator()
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let light = UIImpactFeedbackGenerator(style: .light)

    // Study page
    static func answer(_ g: Answer, _ s: Settings) {
        if s.haptic {
            notif.notificationOccurred(g == .yes ? .success : (g == .fuzzy ? .warning : .error))
        }
        if s.sfx { SFX.play(g == .yes ? .yes : (g == .fuzzy ? .fuzzy : .no)) }
    }
    static func kill(_ s: Settings) {
        if s.haptic { rigid.impactOccurred(intensity: 1.0) }
        if s.sfx { SFX.play(.kill) }
    }
    static func done(_ s: Settings) {
        if s.haptic { notif.notificationOccurred(.success) }
        if s.sfx { SFX.play(.done) }
    }
    /// Everything finished for the day: a rising run of notes that opens into a chord; the haptics land with the tick
    static func party(_ s: Settings) {
        if s.sfx { SFX.play(.party) }
        guard s.haptic else { return }
        light.impactOccurred(intensity: 0.7)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { notif.notificationOccurred(.success) }
        for (i, d) in [0.62, 0.74, 0.86].enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + d) { light.impactOccurred(intensity: 0.6 - Double(i) * 0.15) }
        }
    }
    /// Swiping cards; a light bump when a swipe isn't possible
    static func swipe(_ s: Settings, ok: Bool) {
        if s.haptic { (ok ? light : rigid).impactOccurred(intensity: ok ? 0.8 : 0.5) }
    }
    /// The moment the drag passes the threshold: letting go now takes effect
    static func armed(_ s: Settings) {
        if s.haptic { light.impactOccurred(intensity: 0.6) }
    }
    /// Spelling keypad: a light tap per key
    static func tap(_ s: Settings) {
        if s.haptic { light.impactOccurred(intensity: 0.45) }
    }
    /// The bar at the bottom, shared by all pages, so it doesn't know the settings
    static var haptic = true
    static func dock() {
        guard haptic else { return }
        light.impactOccurred(intensity: 0.7)
        light.prepare()
    }
    static func prepare() {
        light.prepare()
        notif.prepare()
    }

    // Sift page: haptics only
    static func strike(_ s: Settings) {
        if s.haptic { medium.impactOccurred(intensity: 1.0) }
    }
    static func groupDone(_ s: Settings) {
        if s.haptic { notif.notificationOccurred(.success) }
    }
}

/// Short xylophone-like sounds synthesised in code, no audio files needed
enum SFX: CaseIterable {
    case yes, fuzzy, no, kill, done, party

    private static var players: [SFX: AVAudioPlayer] = [:]

    static func play(_ s: SFX) {
        Speaker.shared.ensureSession()
        // Played on the audio queue, off the main thread
        Speaker.shared.onAudio {
            if players[s] == nil, let p = try? AVAudioPlayer(data: s.data) {
                p.prepareToPlay()
                players[s] = p
            }
            guard let p = players[s] else { return }
            p.currentTime = 0
            p.play()
        }
    }

    private var data: Data {
        switch self {
        case .yes: return SFX.mallet([(1318.5, 0.0), (1975.5, 0.07)], vol: 0.42)    // ding-dong, going up
        case .fuzzy: return SFX.mallet([(987.8, 0.0)], vol: 0.32)                    // a single, softer note
        case .no: return SFX.mallet([(392.0, 0.0), (329.6, 0.08)], vol: 0.45, tau: 0.13) // a low note going down
        case .kill: return SFX.mallet([(1568.0, 0.0), (1046.5, 0.06)], vol: 0.36)
        case .done: return SFX.mallet([(1046.5, 0.0), (1318.5, 0.09), (1568.0, 0.18), (2093.0, 0.27)], vol: 0.42)
        case .party:
            return SFX.mallet([(523.3, 0.0), (659.3, 0.08), (784.0, 0.16), (1046.5, 0.24),
                               (1046.5, 0.36), (1318.5, 0.36), (1568.0, 0.36),
                               (2093.0, 0.62), (2637.0, 0.74), (3136.0, 0.86)], vol: 0.5, tau: 0.3)
        }
    }

    private static func mallet(_ notes: [(Double, Double)], vol: Double, tau: Double = 0.1) -> Data {
        let sr = 44100.0
        let ring = tau * 5
        let total = (notes.map { $0.1 }.max() ?? 0) + ring
        let n = Int(sr * total)
        var buf = [Double](repeating: 0, count: n)
        for (f, start) in notes {
            let s0 = Int(start * sr)
            let len = min(n - s0, Int(ring * sr))
            guard len > 0 else { continue }
            for i in 0..<len {
                let t = Double(i) / sr
                let attack = 1 - exp(-t / 0.0015)
                let body = sin(2 * .pi * f * t) * exp(-t / tau)
                let click = 0.18 * sin(2 * .pi * f * 3.93 * t) * exp(-t / 0.02)
                buf[s0 + i] += (body + click) * attack
            }
        }
        let peak = max(buf.map { abs($0) }.max() ?? 1, 1e-6)
        let samples = buf.map { Int16(max(-1.0, min(1.0, $0 / peak * vol)) * 32767) }
        return wav(samples, sampleRate: Int(sr))
    }

    private static func wav(_ samples: [Int16], sampleRate: Int) -> Data {
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        let dataLen = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + dataLen); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(dataLen)
        for v in samples { u16(UInt16(bitPattern: v)) }
        return d
    }
}

/// Pronunciation: words in recordings from Youdao Dictionary (kept on the device once played); sentences, and words without a recording or connection, in the system voice
final class Speaker: NSObject {
    static let shared = Speaker()
    /// Creating it the first time is slow, so it is created and used only on the audio queue
    private lazy var syn = AVSpeechSynthesizer()
    private let audioQueue = DispatchQueue(label: "brushup.audio")
    private var player: AVAudioPlayer?
    private var voiceCache: [String: AVSpeechSynthesisVoice] = [:]
    private var waiters: [String: [(Bool) -> Void]] = [:]
    /// Words without a recording, or with one that failed to play, since launch: go straight to the system voice instead of downloading again
    private var bad = Set<String>()
    private var token = 0
    /// The sentence to read after this one
    private var follow: (tok: Int, text: String, accent: String)?
    private var sessionReady = false

    private lazy var cacheDir: URL = {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    /// Set up the audio session once on a background queue so the main thread doesn't stall
    func ensureSession() {
        guard !sessionReady else { return }
        sessionReady = true
        audioQueue.async {
            let s = AVAudioSession.sharedInstance()
            try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? s.setActive(true)
        }
    }

    /// Get the voice ready early, so it isn't created on the first tap of Review
    func warm() {
        ensureSession()
        audioQueue.async {
            _ = self.syn
            _ = self.bestVoice("en-GB")
        }
    }

    /// Youdao has recordings of words and set phrases only, so sentences are not sent there
    private static func isSentence(_ text: String) -> Bool { text.split(separator: " ").count > 6 }

    private func file(_ text: String, _ accent: String) -> URL {
        var safe = text.lowercased().map { ($0.isLetter || $0.isNumber) ? String($0) : "_" }.joined()
        if safe.utf8.count > 90 {       // Sentences are too long for a file name: keep the beginning and add a computed id
            let h = text.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
            safe = String(safe.prefix(40)) + "-" + String(h, radix: 36)
        }
        return cacheDir.appendingPathComponent("\(accent == "us" ? "us" : "uk")-\(safe).mp3")
    }

    /// then: pause half a second after reading, then read this sentence; skipped if something else was read meanwhile
    func speak(_ text: String, accent: String, then: String? = nil) {
        ensureSession()
        token += 1
        let tok = token
        follow = then.map { (tok, $0, accent) }
        // Stopping and starting the system voice both go on the audio queue: on the main thread they would stall a moving card
        audioQueue.async { if self.syn.isSpeaking { self.syn.stopSpeaking(at: .immediate) } }
        let f = file(text, accent)
        if bad.contains(f.lastPathComponent) || Speaker.isSentence(text) {
            audioQueue.async { self.player?.stop() }
            tts(text, accent)
            return
        }
        if FileManager.default.fileExists(atPath: f.path) {
            playAsync(f, tok, text, accent)
            return
        }
        audioQueue.async { self.player?.stop() }
        download(text, accent) { [weak self] ok in
            guard let self = self, tok == self.token else { return }
            if ok { self.playAsync(f, tok, text, accent) } else { self.tts(text, accent) }
        }
    }

    /// Creates the player and plays on the background audio queue, off the main thread (no stutter while swiping); falls back to the system voice
    private func playAsync(_ f: URL, _ tok: Int, _ text: String, _ accent: String) {
        audioQueue.async {
            self.player?.stop()
            var made = try? AVAudioPlayer(contentsOf: f)
            if made == nil, let d = try? Data(contentsOf: f) {
                // Youdao sometimes serves something other than a standard MP3: don't guess by extension, let the system detect the format
                made = try? AVAudioPlayer(data: d)
            }
            guard let p = made else {
                try? FileManager.default.removeItem(at: f)
                DispatchQueue.main.async {
                    self.bad.insert(f.lastPathComponent)
                    if tok == self.token { self.tts(text, accent) }
                }
                return
            }
            self.player = p
            p.prepareToPlay()
            if p.play() {
                let secs = p.duration
                DispatchQueue.main.async { self.goOn(tok, after: secs) }
            } else {
                DispatchQueue.main.async { if tok == self.token { self.tts(text, accent) } }
            }
        }
    }

    private func goOn(_ tok: Int, after secs: TimeInterval) {
        guard let f = follow, f.tok == tok else { return }
        follow = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + secs + 0.5) { [weak self] in
            guard let self = self, self.token == tok else { return }
            self.speak(f.text, accent: f.accent)
        }
    }

    /// Card changed or study page closed: drop the example still to be read and stop the one being read
    func dropFollow() {
        follow = nil
        token += 1
        audioQueue.async {
            self.player?.stop()
            if self.syn.isSpeaking { self.syn.stopSpeaking(at: .immediate) }
        }
    }

    /// Sound effects share the same audio queue
    func onAudio(_ work: @escaping () -> Void) {
        audioQueue.async(execute: work)
    }

    func prefetch(_ words: [String], accent: String) {
        for w in words where !Speaker.isSentence(w) && !bad.contains(file(w, accent).lastPathComponent)
                            && !FileManager.default.fileExists(atPath: file(w, accent).path) {
            download(w, accent) { _ in }
        }
    }

    private func download(_ text: String, _ accent: String, done: @escaping (Bool) -> Void) {
        let f = file(text, accent)
        let key = f.lastPathComponent
        if waiters[key] != nil {
            waiters[key]?.append(done)
            return
        }
        waiters[key] = [done]
        var c = URLComponents(string: "https://dict.youdao.com/dictvoice")!
        c.queryItems = [URLQueryItem(name: "audio", value: text), URLQueryItem(name: "type", value: accent == "us" ? "2" : "1")]
        guard let url = c.url else {
            let ws = waiters.removeValue(forKey: key) ?? []
            ws.forEach { $0(false) }
            return
        }
        URLSession.shared.dataTask(with: URLRequest(url: url, timeoutInterval: 4)) { data, resp, err in
            var ok = false
            let none = (resp as? HTTPURLResponse).map { $0.statusCode != 200 } ?? false      // it answered, but has no recording
            if err == nil, let http = resp as? HTTPURLResponse, http.statusCode == 200,
               let d = data, d.count > 1000, !(http.mimeType ?? "").contains("html") {
                ok = (try? d.write(to: f, options: .atomic)) != nil
            }
            DispatchQueue.main.async {
                if none { self.bad.insert(key) }
                let ws = self.waiters.removeValue(forKey: key) ?? []
                ws.forEach { $0(ok) }
            }
        }.resume()
    }

    /// System voice: prepared and played on the audio queue (finding a voice and starting to speak can each take tens of milliseconds, enough to make a card stutter)
    private func tts(_ text: String, _ accent: String) {
        let lang = accent == "us" ? "en-US" : "en-GB"
        goOn(token, after: 1.2)
        audioQueue.async {
            let u = AVSpeechUtterance(string: text)
            u.voice = self.bestVoice(lang)
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.95
            if self.syn.isSpeaking { self.syn.stopSpeaking(at: .immediate) }
            self.syn.speak(u)
        }
    }

    /// Picks a natural voice: skips the cartoonish (Novelty) and robotic (Eloquence) ones and prefers high-quality ones such as Daniel / Samantha
    private func bestVoice(_ lang: String) -> AVSpeechSynthesisVoice? {
        if let v = voiceCache[lang] { return v }
        let preferred = lang == "en-GB"
            ? ["Daniel", "Kate", "Serena", "Arthur", "Martha", "Oliver", "Stephanie"]
            : ["Samantha", "Ava", "Allison", "Evan", "Nathan", "Zoe", "Susan", "Tom", "Joelle", "Noelle"]
        let all = AVSpeechSynthesisVoice.speechVoices().filter { v in
            v.language == lang
                && !v.voiceTraits.contains(.isNoveltyVoice)
                && !v.voiceTraits.contains(.isPersonalVoice)
                && !v.identifier.lowercased().contains("eloquence")
                && !v.identifier.contains("speech.synthesis.voice")
        }
        func rank(_ v: AVSpeechSynthesisVoice) -> Int {
            let i = preferred.firstIndex(of: v.name)
            return v.quality.rawValue * 100 + (i == nil ? 0 : 50 - i!)
        }
        let v = all.max(by: { rank($0) < rank($1) }) ?? AVSpeechSynthesisVoice(language: lang)
        voiceCache[lang] = v
        return v
    }
}
