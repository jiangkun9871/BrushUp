import SwiftUI

/// One month on the calendar
struct CalMonth: Hashable {
    let y: Int
    let m: Int

    init(y: Int, m: Int) { self.y = y; self.m = m }
    init(day: Int) {
        let c = Day.components(day)
        self.init(y: c.year ?? 2026, m: c.month ?? 1)
    }

    var next: CalMonth { m == 12 ? CalMonth(y: y + 1, m: 1) : CalMonth(y: y, m: m + 1) }
    /// Which day the 1st is
    var first: Int { Day.from(y, m, 1) }
    var count: Int { next.first - first }
    /// Blank cells before the 1st (weeks start on Monday)
    var lead: Int { Day.mondayIndex(first) }
    var rows: Int { (lead + count + 6) / 7 }
    /// The seven days of row r; nil for days outside this month
    func row(_ r: Int) -> [Int?] {
        (0..<7).map { c in
            let i = r * 7 + c - lead
            return i >= 0 && i < count ? first + i : nil
        }
    }
    var title: String {
        if Lang.en {
            let mons = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
            return "\(mons[max(0, min(11, m - 1))]) \(y)"
        }
        return "\(y)年\(m)月"
    }
}

/// What a day looks like on the calendar, each day a circle of its own: gold = checked in, pale = covered by a make-up card, a ring = studied but not finished
struct DayMark: View {
    enum Kind { case done, patched, part }
    let kind: Kind
    let size: CGFloat
    var body: some View {
        switch kind {
        case .done: Circle().fill(Theme.gold).frame(width: size, height: size)
        case .patched: Circle().fill(Theme.gold.opacity(0.3)).frame(width: size, height: size)
        case .part: Circle().strokeBorder(Theme.gold, lineWidth: size > 20 ? 2 : 1.5).frame(width: size, height: size)
        }
    }
}

/// A row of seven days, each with its own circle
struct DayRow: View {
    let days: [Int?]
    let log: CheckLog
    var pick: Int? = nil
    var small = false
    var tap: ((Int) -> Void)? = nil
    private var tall: CGFloat { small ? 38 : 48 }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                slot(days[i]).frame(maxWidth: .infinity)
            }
        }
        .frame(height: tall)
    }

    @ViewBuilder private func slot(_ d: Int?) -> some View {
        if let d = d {
            if let tap = tap, d <= Day.today {
                Button { tap(d) } label: { face(d).contentShape(Rectangle()) }
                    .buttonStyle(StillButton())
                    .accessibilityLabel(Day.label(d) + " " + log.state(d))
            } else {
                face(d)
            }
        } else {
            Color.clear.frame(height: tall)
        }
    }

    private func face(_ d: Int) -> some View {
        let t = Day.today
        let done = log.done.contains(d), patched = log.patched.contains(d)
        return ZStack {
            if done { DayMark(kind: .done, size: small ? 31 : 36) }
            if patched { DayMark(kind: .patched, size: small ? 31 : 36) }
            if log.part.contains(d) { DayMark(kind: .part, size: small ? 31 : 36) }
            if pick == d { Circle().stroke(Theme.brandInk, lineWidth: 1.5).frame(width: small ? 36 : 41, height: small ? 36 : 41) }
            Text("\(Day.components(d).day ?? 0)")
                .font(.system(size: (small ? 14 : 16) * ZOOM, weight: done ? .semibold : .regular, design: .serif))
                .monospacedDigit()
                .foregroundStyle(done ? Theme.onGold : (d > t ? Theme.newC : (patched ? Theme.sub : Theme.ink)))
            if d == t {
                Circle().fill(Theme.brandInk).frame(width: 4, height: 4).offset(y: small ? 11.5 : 13)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: tall)
    }
}

/// Monday to Sunday
struct WeekHead: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(Lang.en ? ["M", "T", "W", "T", "F", "S", "S"][i] : ["一", "二", "三", "四", "五", "六", "日"][i])
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Opened from the streak on the home page: the check-in calendar
struct CheckInView: View {
    var body: some View {
        ScrollView {
            CheckPanel(full: true)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
        }
        .background(Theme.paper)
        .flatBar(T("打卡", "Check-in"))
    }
}

/// Content of the check-in calendar. full = false: the right side of the Mac home page, calendar and selected day only
struct CheckPanel: View {
    let full: Bool
    @EnvironmentObject private var nav: Nav
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var month = CalMonth(day: Day.today)
    @State private var pick = Day.today

    var body: some View {
        let log = store.checkLog()
        let months = monthList(log)
        VStack(alignment: .leading, spacing: 0) {
            if full {
                HStack(alignment: .top, spacing: 12) {
                    stat(log.streak, T("连续打卡", "Current streak"), Theme.hl)
                    stat(log.longest, T("最长连续", "Longest"), Theme.ink)
                    stat(monthCount(log), T("\(month.m)月打卡", "This month"), Theme.ink)
                }
                .padding(.horizontal, 6)
                .padding(.top, 12)
                .padding(.bottom, 18)
                calendar(log, months).cardBox()
                detail(log).cardBox().padding(.top, 12)
                cards(log).cardBox().padding(.top, 12)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    calendar(log, months)
                    Rectangle().fill(Theme.line).frame(height: 1)
                    detail(log)
                }
                .cardBox(tall: true)
            }
        }
    }

    private func stat(_ n: Int, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(n)").font(Theme.num(44)).monospacedDigit().foregroundStyle(color)
            Text(label).font(.footnote).foregroundStyle(Theme.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transaction { $0.animation = nil }     // swap the numbers directly when the month changes, no ghosting
    }

    private func calendar(_ log: CheckLog, _ months: [CalMonth]) -> some View {
        let at = months.firstIndex(of: month) ?? months.count - 1
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Text(month.title).font(.headline).foregroundStyle(Theme.ink).transaction { $0.animation = nil }
                Spacer()
                arrow("chevron.left", T("上个月", "Previous month"), at > 0) { month = months[at - 1] }
                arrow("chevron.right", T("下个月", "Next month"), at < months.count - 1) { month = months[at + 1] }
            }
            WeekHead()
            grid(month, log)
            HStack(spacing: 18) {
                legend(T("背完了", "Done")) { DayMark(kind: .done, size: 14) }
                legend(T("背了，没背完", "Partly done")) { DayMark(kind: .part, size: 14) }
                legend(T("补签", "Covered")) { DayMark(kind: .patched, size: 14) }
            }
            .padding(.top, 4)
        }
    }

    private func grid(_ m: CalMonth, _ log: CheckLog) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<m.rows, id: \.self) { r in
                DayRow(days: m.row(r), log: log, pick: pick, small: !full) { pick = $0 }
                    .frame(minHeight: full ? 48 : 38, maxHeight: full ? 48 : 70)
            }
        }
    }

    private func arrow(_ icon: String, _ name: String, _ on: Bool, _ go: @escaping () -> Void) -> some View {
        Button { withAnimation { go() } } label: {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(on ? Theme.ink : Theme.newC)
                .frame(width: 44, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(StillButton())
        .disabled(!on)
        .accessibilityLabel(name)
    }

    private func legend<V: View>(_ t: String, @ViewBuilder _ dot: () -> V) -> some View {
        HStack(spacing: 6) {
            dot().frame(width: 16, height: 16)
            Text(t).font(.footnote).foregroundStyle(Theme.sub)
        }
    }

    /// How much was studied on the selected day
    private func detail(_ log: CheckLog) -> some View {
        let c = store.studied(pick), rev = c.rev, new = c.new
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(Day.label(pick) + " " + Day.weekdayName(pick)).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                Text(rev + new > 0 ? T("复习 \(rev) · 新学 \(new)", "\(rev) reviewed · \(new) new") : log.done.contains(pick) ? T("这天打过卡，没有留下数字", "Checked in, no numbers kept") : T("这天没背", "Nothing studied"))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
            }
            Spacer(minLength: 8)
            if let p = store.party(pick) {
                // On a finished day: watch that day's celebration again
                Button { nav.party = p } label: {
                    Text(T("再庆祝一次", "Celebrate again"))
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.onGold)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(Theme.gold, in: Capsule())
                }
                .buttonStyle(StillButton())
            } else {
                Text(log.state(pick)).font(.footnote).foregroundStyle(Theme.sub)
            }
        }
    }

    private func cards(_ log: CheckLog) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(T("补签卡 \(log.cards) 张", "\(log.cards) cover cards")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).monospacedDigit()
            Text(T("当天的复习和新词都背完，就自动打卡；设了复习上限，背完上限就算。每连续打卡 7 天攒 1 张补签卡，最多存 \(CHECK_CARDS) 张；漏了一天会自动用掉一张，连续天数不断，但那天不计入。",
                   "Finish the day's reviews (up to your daily limit) and new words and you're checked in. Every 7 days in a row earns a cover card (up to \(CHECK_CARDS)). Miss a day and one is used automatically: your streak holds, but that day doesn't add to it."))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
        }
    }

    private func monthList(_ log: CheckLog) -> [CalMonth] {
        let last = CalMonth(day: Day.today)
        var m = CalMonth(day: log.first)
        var out = [m]
        while m != last && out.count < 240 {
            m = m.next
            out.append(m)
        }
        return out
    }

    private func monthCount(_ log: CheckLog) -> Int {
        let a = month.first, b = month.next.first
        return log.done.filter { $0 >= a && $0 < b }.count
    }
}

/// End page after finishing everything for the day: a gold stroke sweeps under the streak
struct CheckedInView: View {
    var go = true           // the gold stroke waits until the celebration card is closed
    @EnvironmentObject var store: Store
    @EnvironmentObject var s: SessionModel
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var brush: CGFloat = 0

    var body: some View {
        let log = store.checkLog()
        let n = log.streak
        let t = Day.today
        let monday = t - Day.mondayIndex(t)
        let w = 96 + 48 * CGFloat("\(n)".count)
        VStack(spacing: 0) {
            Text(T("今天背完了", "All done today")).font(Theme.title(28)).foregroundStyle(Theme.ink)
            Text(T("复习 \(store.today().rev) · 新学 \(store.today().new)", "\(store.today().rev) reviewed · \(store.today().new) new"))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
                .monospacedDigit()
                .padding(.top, 6)
            Text("\(n)")
                .font(Theme.num(112))
                .monospacedDigit()
                .foregroundStyle(Theme.brandInk)
                .background(alignment: .bottom) {
                    BrushStroke()
                        .fill(Theme.brush)
                        .frame(width: w, height: 62)
                        .modifier(Wipe(p: brush, w: w))
                }
                .padding(.top, 18)
            Text(T("连续打卡 \(n) 天", "\(n)-day streak")).font(.headline).foregroundStyle(Theme.ink).monospacedDigit().padding(.top, 14)
            VStack(spacing: 4) {
                WeekHead()
                DayRow(days: (0..<7).map { monday + $0 }, log: log)
            }
            .padding(.horizontal, 24)
            .padding(.top, 26)
            Text(note(log))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
                .padding(.top, 14)
            VStack(spacing: 14) {
                if s.focusLive {
                    Button(T("接着重点背 · 还剩 \(s.focusLeft) 个", "Back to focus · \(s.focusLeft) left")) { s.resume(.focus) }
                        .buttonStyle(QuietButton(wide: true))
                }
                if store.counts().neu > 0 {
                    Button(T("再学 10 个新词", "Learn 10 more new words")) { _ = s.start(.new, extra: 10) }
                        .buttonStyle(QuietButton(wide: true))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
        }
        .onChange(of: go, initial: true) { _, on in
            guard on else { return }
            if calm { brush = 1 } else { withAnimation(.easeInOut(duration: 0.55).delay(0.25)) { brush = 1 } }
        }
    }

    private func note(_ log: CheckLog) -> String {
        var a: String
        if log.streak >= log.longest {
            a = log.streak <= 1 ? T("第一天，明天继续。", "Day one. See you tomorrow.") : T("这是你的最长记录。", "Your longest streak yet.")
        } else {
            a = T("再坚持 \(log.longest - log.streak) 天，追平最长记录 \(log.longest) 天。", "\(log.longest - log.streak) more days to match your best of \(log.longest).")
        }
        if log.earned { a += T("\n攒到一张补签卡，现在有 \(log.cards) 张。", "\nYou earned a cover card. You have \(log.cards).") }
        return a
    }
}
