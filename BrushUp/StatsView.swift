import SwiftUI
import Charts

/// Stats: study history, upcoming load, overall progress and levels
struct StatsView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HistoryCard()
                    if MAC {
                        // The screen is wide, so the two blocks below sit side by side
                        HStack(alignment: .top, spacing: 40) {
                            ForecastCard()
                            ProgressCard()
                        }
                    } else {
                        ForecastCard()
                        ProgressCard()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            .background(Theme.paper)
            .bottomBar()
            .rootBar(T("统计", "Stats"))
        }
    }
}

/// 5833 → 5,833
func grouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "en_US"))) }

/// Overall progress: how many words are in each state, and the levels of those being learned
struct ProgressCard: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }

    var body: some View {
        let c = store.counts()
        let solid = c.lv[SOLID_LV...MAX_LV].reduce(0, +)
        VStack(alignment: .leading, spacing: 12) {
            Text(T("总进度 \(grouped(c.total)) 词", "Progress: \(grouped(c.total)) words")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                .frame(minHeight: MAC ? 36 : 0)      // on the Mac, level with the title of the block on the left
            SegBar(parts: [(c.known, Theme.known), (c.master, Theme.primary), (solid, Theme.gold), (c.learn - solid, Theme.gold.opacity(0.4)), (c.neu, Theme.newC), (c.un, Theme.line)],
                   total: c.total)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: Lang.en ? 132 : (MAC ? 124 : 100)), alignment: .leading)], alignment: .leading, spacing: 6) {
                legend(Theme.known, T("划掉", "Crossed off"), c.known)
                if c.master > 0 { legend(Theme.primary, T("已掌握", "Mastered"), c.master) }
                legend(Theme.gold, T("记牢", "Solid"), solid)
                legend(Theme.gold.opacity(0.4), T("在学", "Learning"), c.learn - solid)
                legend(Theme.newC, T("待学", "To learn"), c.neu)
                if c.un > 0 { legend(Theme.line, T("未筛", "Unsifted"), c.un) }
            }
            if c.learn > 0 { levelChart(c).padding(.top, 8) }
        }
        .cardBox()
    }

    /// Which level the learning words are on: the higher, the closer to mastered (at level 7, one more right answer after 60 days masters it)
    func levelChart(_ c: Counts) -> some View {
        let top = max(1, (1...MAX_LV).map { c.lv[$0] }.max() ?? 1)
        return VStack(alignment: .leading, spacing: 8) {
            Chart {
                ForEach(1...MAX_LV, id: \.self) { l in
                    BarMark(x: .value("等级", T("\(l)级", "L\(l)")), yStart: .value("词数", 0.0), yEnd: .value("词数", Double(c.lv[l])), width: .fixed(BAR_W))
                        .foregroundStyle(Theme.gold.opacity(l >= SOLID_LV ? 1 : 0.4))
                        .cornerRadius(BAR_R)
                        .annotation(position: .top, spacing: 3) {
                            Text("\(c.lv[l])")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(c.lv[l] > 0 ? Theme.ink : Theme.sub)
                                .monospacedDigit()
                        }
                }
            }
            .chartYScale(domain: 0...Double(top) * 1.3)
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks { v in
                    AxisValueLabel {
                        if let s = v.as(String.self) { Text(s).font(.caption2).foregroundStyle(Theme.sub) }
                    }
                }
            }
            .frame(height: 110)
            Text(T("4 级以上算记牢：隔了 4 天还认得。认对升一级，忘了回 1 级，各级之间隔 1、2、4、7、15、30、60 天，7 级再认对一次才算掌握，最快也要 118 天。",
                   "Level 4 and up counts as solid: you still knew it after 4 days. Correct reviews move a word up; forgetting sends it back to 1. Gaps are 1, 2, 4, 7, 15, 30 and 60 days. Mastering a word takes at least 118 days."))
                .font(.caption)
                .foregroundStyle(Theme.sub)
        }
    }

    func legend(_ col: Color, _ t: String, _ n: Int) -> some View {
        HStack(spacing: 5) {
            Circle().fill(col).frame(width: 8, height: 8)
            Text(t).foregroundStyle(Theme.sub)
            Text(grouped(n)).fontWeight(.semibold).monospacedDigit()
        }
        .font(.footnote)
    }
}

/// The small label shown when tapping a chart: date + reviewed / new
struct ChartCallout: View {
    let title: String
    let rev: Int
    let new: Int
    var revWord = T("复习", "Reviewed")
    var newColor = Theme.chart2

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(Theme.sub)
            HStack(spacing: 8) {
                dot(Theme.chart1, "\(revWord) \(grouped(rev))")
                dot(newColor, T("新学 \(grouped(new))", "New \(grouped(new))"))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .monospacedDigit()
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Theme.card)
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        )
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(Theme.line, lineWidth: 0.5))
        .fixedSize()
    }

    private func dot(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(c).frame(width: 7, height: 7)
            Text(t)
        }
    }
}

/// Selecting a day on a chart:
/// · tap a bar (or near a dot on the curve) to select; tap the same day, an empty spot or anywhere outside to dismiss
/// · drag sideways: follows the finger day by day and stays on the last one; dragging vertically still scrolls the page
private struct TapLayer: View {
    let proxy: ChartProxy
    @Binding var sel: String?
    /// Tappable height for each day (bars: the top; curve: the two dots)
    let marks: [String: [Double]]
    var bars = true

    var body: some View {
        GeometryReader { geo in
            ChartTouch(active: sel != nil,
                       onTap: { tap($0, geo) },
                       onScrub: { scrub($0, geo) },
                       onOutside: { withAnimation(.easeOut(duration: 0.15)) { sel = nil } })
        }
    }

    private func scrub(_ loc: CGPoint, _ geo: GeometryProxy) {
        guard let plot = proxy.plotFrame else { return }
        let frame = geo[plot]
        let x = min(max(loc.x - frame.origin.x, 0), max(0, frame.width - 0.5))
        if let v: String = proxy.value(atX: x), marks[v] != nil, sel != v { sel = v }
    }

    private func tap(_ loc: CGPoint, _ geo: GeometryProxy) {
        guard let plot = proxy.plotFrame else { return }
        let frame = geo[plot]
        let x = loc.x - frame.origin.x, y = loc.y - frame.origin.y
        var hit: String? = nil
        if x >= 0, x <= frame.width, let v: String = proxy.value(atX: x), let ys = marks[v] {
            for val in ys {
                guard let py = proxy.position(forY: val) else { continue }
                if bars {
                    // Bars: from a little above the top all the way down counts as a hit
                    if y >= py - 18 { hit = v }
                } else if let px = proxy.position(forX: v), hypot(px - x, py - y) <= 30 {
                    hit = v
                }
            }
        }
        withAnimation(.easeOut(duration: 0.15)) {
            sel = (hit == nil || sel == hit) ? nil : hit
        }
    }
}

/// Gestures on the chart. Uses a system recogniser rather than SwiftUI's DragGesture, which blocks vertical scrolling inside a scrolling page
private struct ChartTouch: UIViewRepresentable {
    let active: Bool
    let onTap: (CGPoint) -> Void
    let onScrub: (CGPoint) -> Void
    let onOutside: () -> Void

    func makeUIView(context: Context) -> ChartTouchView { ChartTouchView() }

    func updateUIView(_ v: ChartTouchView, context: Context) {
        v.onTap = onTap
        v.onScrub = onScrub
        v.onOutside = onOutside
        v.outside.isEnabled = active
    }
}

private final class ChartTouchView: UIView, UIGestureRecognizerDelegate {
    var onTap: (CGPoint) -> Void = { _ in }
    var onScrub: (CGPoint) -> Void = { _ in }
    var onOutside: () -> Void = {}
    /// Attached to the whole window, active only while a day is selected; doesn't affect buttons and other taps
    let outside = UITapGestureRecognizer()
    private let pan = UIPanGestureRecognizer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        addGestureRecognizer(tap)
        pan.addTarget(self, action: #selector(panned(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        addGestureRecognizer(pan)
        outside.addTarget(self, action: #selector(tappedOutside))
        outside.cancelsTouchesInView = false
        outside.delegate = self
        outside.isEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        outside.view?.removeGestureRecognizer(outside)
        window?.addGestureRecognizer(outside)
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) { onTap(g.location(in: self)) }

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        if g.state == .began || g.state == .changed { onScrub(g.location(in: self)) }
    }

    @objc private func tappedOutside() { onOutside() }

    /// Accepts horizontal drags only; lets go of vertical ones at once so the page can scroll
    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard g === pan else { return true }
        let v = pan.velocity(in: self)
        return abs(v.x) > abs(v.y)
    }

    /// The page's scrolling waits for this to decide the direction, so the page doesn't move during a horizontal drag
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        g === pan && other is UIPanGestureRecognizer && other.view is UIScrollView
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        g === outside
    }

    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard g === outside else { return true }
        return !bounds.contains(touch.location(in: self))
    }
}

/// The bar shared by all bar charts: 14 wide, round at both ends
private let BAR_W: CGFloat = 14
private let BAR_R: CGFloat = 7

private func shortDay(_ day: Int) -> String {
    let c = Day.components(day)
    return "\(c.month ?? 0)/\(c.day ?? 0)"
}

/// Which dates to show on the horizontal axis: 7 at most, always including the first and last
private func axisDays(_ days: [Int]) -> [String] {
    guard days.count > 7 else { return days.map(String.init) }
    let step = Int((Double(days.count - 1) / 6).rounded(.up))
    var out: [String] = []
    var i = 0
    while i < days.count - 1 { out.append(String(days[i])); i += step }
    if days.count - 1 - (i - step) < step / 2, !out.isEmpty { out.removeLast() }
    out.append(String(days[days.count - 1]))
    return out
}

/// Study history: past 7 days / 30 days / all, reviews and new words per day. Tap a bar to see that day's numbers.
/// One bar = everything studied that day: dark reviews below, light new words above; days off leave a small dot at the bottom
struct HistoryCard: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var range = 7          // 7, 30, 0 = all
    @State private var sel: String? = nil
    @State private var plotW: CGFloat = 300

    private static let weekdays = ["日", "一", "二", "三", "四", "五", "六"]

    var body: some View {
        let data = store.history(days: range == 0 ? nil : range)
        let totalRev = data.reduce(0) { $0 + $1.rev }
        let totalNew = data.reduce(0) { $0 + $1.new }
        let active = data.filter { $0.rev + $0.new > 0 }.count
        let top = Double(max(1, data.map { $0.rev + $0.new }.max() ?? 1))
        let gap = top * 0.008                  // only a thin gap between the review and new-word parts
        let week = data.count <= 7
        // The three pages share one bar: 14 at the widest, round at both ends; it narrows in proportion when there are many days, still round
        let slot = plotW / CGFloat(max(1, data.count))
        let w = max(2, min(BAR_W, (slot * 0.6).rounded(.down)))
        let barW: MarkDimension = .fixed(w)
        let radius: CGFloat = w / 2
        let stub = top * 1.55 * Double(min(w, 6)) / 150     // days off: a small dot at the bottom
        let today = Day.today
        let avgs = store.averages()
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(T("学习记录", "Study log"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                FlatSeg(pick: $range, items: [(T("一周", "Week"), 7), (T("一个月", "Month"), 30), (T("全部", "All"), 0)])
                .accessibilityLabel(T("范围", "Range"))
                .frame(width: 200)
            }
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                stat(grouped(totalRev + totalNew), T("次", "answers"))
                legend(T("复习", "Reviewed"), totalRev, Theme.chart1)
                legend(T("新学", "New"), totalNew, Theme.chart2)
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            Chart {
                ForEach(data) { d in
                    let key = String(d.day)
                    let fade = sel != nil && sel != key ? 0.3 : 1.0
                    if d.rev + d.new == 0 {
                        // days off: a small dot at the bottom, so the rhythm isn't broken
                        BarMark(x: .value("日期", key), yStart: .value("词数", 0.0), yEnd: .value("词数", stub), width: barW)
                            .foregroundStyle(Theme.line)
                            .cornerRadius(radius)
                    } else {
                        // reviews below (navy), new words above (yellow), both rounded, with a gap between
                        if d.rev > 0 {
                            BarMark(x: .value("日期", key), yStart: .value("词数", 0.0), yEnd: .value("词数", max(stub, Double(d.rev))), width: barW)
                                .foregroundStyle(Theme.chart1.opacity(0.9 * fade))
                                .cornerRadius(radius)
                        }
                        if d.new > 0 {
                            let lo = d.rev > 0 ? max(stub, Double(d.rev)) + gap : 0.0     // one or two new words still show as a dot, not a hairline
                            BarMark(x: .value("日期", key), yStart: .value("词数", lo), yEnd: .value("词数", max(stub, Double(d.new)) + lo), width: barW)
                                .foregroundStyle(Theme.chart2.opacity(0.9 * fade))
                                .cornerRadius(radius)
                        }
                    }
                }
                // The selected day (days off included): a label with the date and numbers pops up above.
                // Drawn after all the bars so the label sits on top and fully covers the ones behind it
                if let s = sel, let d = data.first(where: { String($0.day) == s }) {
                    let tipY = d.rev + d.new > 0 ? Double(d.rev + d.new) + gap : stub
                    RuleMark(x: .value("日期", s), yStart: .value("词数", tipY), yEnd: .value("词数", tipY))
                        .foregroundStyle(.clear)
                        .annotation(position: .top, spacing: 4,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            ChartCallout(title: d.day == today ? T("今天", "Today") : Day.label(d.day), rev: d.rev, new: d.new)
                        }
                }
            }
            .chartYScale(domain: 0...top * 1.55)
            .chartYAxis(.hidden)
            .chartXAxis {
                // Week: weekdays below; month and all: no dates (too crowded), shown in the label on tap
                if week {
                    AxisMarks(values: data.map { String($0.day) }) { v in
                        AxisValueLabel {
                            if let s = v.as(String.self), let d = Int(s) {
                                Text(label(d, today: today, week: true))
                                    .font(.caption2)
                                    .foregroundStyle(d == today ? Theme.ink : Theme.sub)
                            }
                        }
                    }
                }
            }
            .chartOverlay { proxy in
                TapLayer(proxy: proxy, sel: $sel,
                         marks: Dictionary(uniqueKeysWithValues: data.map { (String($0.day), [Double($0.rev + $0.new)]) }))
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plotW = $0 }
            .sensoryFeedback(.selection, trigger: sel) { _, new in new != nil }
            .frame(height: 170)
            .onChange(of: range) { _, _ in sel = nil }
            // The average covers the current page only
            Text(active == 0 && avgs.all == 0
                 ? T("还没有记录。", "Nothing recorded yet.")
                 : (range == 7 ? T("周平均 \(grouped(avgs.week))", "Weekly average \(grouped(avgs.week))")
                    : range == 30 ? T("月平均 \(grouped(avgs.month))", "Monthly average \(grouped(avgs.month))")
                    : T("总平均 \(grouped(avgs.all))", "Overall average \(grouped(avgs.all))")))
                .font(.caption)
                .foregroundStyle(Theme.sub)
                .monospacedDigit()
            rates(store.tally(days: range == 0 ? nil : range))
        }
        .cardBox()
    }

    /// Recognition rate: share of reviews recognised at first sight; plus the share recognised by ear if listening mode has been used
    @ViewBuilder private func rates(_ s: Stats) -> some View {
        if s.rc > 0 {
            let p = Int((Double(s.ok) / Double(s.rc) * 100).rounded())
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 24) {
                    rate(p, T("第一眼认识", "Known at first sight"))
                    if s.en > 0 { rate(Int((Double(s.eo) / Double(s.en) * 100).rounded()), T("听音认出", "Known by ear")) }
                }
                Text(s.rc < 100 ? T("现在只记了 \(s.rc) 次，多背一些才准。", "Only \(s.rc) answers so far; it gets more accurate as you go.")
                     : (p < 80 ? T("低于 80%，忘得有点多：可以少学点新词，先把复习背完。", "Below 80%: try fewer new words and finish your reviews first.")
                        : T("80% 以上，现在的量和间隔合适。", "Above 80%: your pace and gaps are about right.")))
                    .font(.caption)
                    .foregroundStyle(Theme.sub)
            }
            .padding(.top, 6)
        }
    }

    private func rate(_ p: Int, _ t: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("\(p)%").font(Theme.num(22)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(t).font(.footnote).foregroundStyle(Theme.sub)
        }
    }

    private func label(_ d: Int, today: Int, week: Bool) -> String {
        if d == today { return T("今天", "Today") }
        if week, !Lang.en {
            let wd = (Day.components(d).weekday ?? 1) - 1
            return "周" + HistoryCard.weekdays[max(0, min(6, wd))]
        }
        return shortDay(d)
    }

    private func stat(_ n: String, _ unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(n).font(Theme.num(26)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(unit).font(.footnote).foregroundStyle(Theme.sub)
        }
    }

    private func legend(_ t: String, _ n: Int, _ c: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).foregroundStyle(Theme.sub)
            Text(grouped(n)).fontWeight(.semibold).monospacedDigit()
        }
        .font(.footnote)
    }
}

/// Reviews and new words over the next N days (estimate). Tap to see a day's numbers on the chart
struct ForecastCard: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @State private var days = 14
    @State private var sel: String? = nil

    var body: some View {
        let data = store.forecast(days: days)
        let totalRev = data.reduce(0) { $0 + $1.rev }
        let totalNew = data.reduce(0) { $0 + $1.new }
        let top = max(1, data.map { max($0.rev, $0.new) }.max() ?? 1)
        let shown = axisDays(data.map { $0.day })
        let today = Day.today
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(T("接下来 \(days) 天", "Next \(days) days"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                FlatSeg(pick: $days, items: [(T("7 天", "7 days"), 7), (T("14 天", "14 days"), 14), (T("30 天", "30 days"), 30)])
                .accessibilityLabel(T("天数", "Days"))
                .frame(width: 190)
            }
            HStack(spacing: 18) {
                legend(T("复习", "Reviews"), T("\(grouped(totalRev)) 次", grouped(totalRev)), Theme.chart1)
                legend(T("新学", "New"), T("\(grouped(totalNew)) 个", grouped(totalNew)), Theme.chart2)
                Spacer()
            }
            // When a day is selected, the others fade as in the bar chart above (no dashed line) and only that day stays bright
            let lineFade = sel != nil ? 0.3 : 1.0
            Chart {
                ForEach(data) { d in
                    let key = String(d.day)
                    let fade = sel != nil && sel != key ? 0.3 : 1.0
                    AreaMark(x: .value("日期", key), y: .value("词数", d.rev), series: .value("类型", "复习"))
                        .foregroundStyle(LinearGradient(colors: [Theme.chart1.opacity(0.16 * lineFade), Theme.chart1.opacity(0.02)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("日期", key), y: .value("词数", d.rev), series: .value("类型", "复习"))
                        .foregroundStyle(Theme.chart1.opacity(lineFade))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("日期", key), y: .value("词数", d.rev))
                        .foregroundStyle(Theme.chart1.opacity(fade))
                        .symbolSize(days <= 14 ? 28 : 14)
                    LineMark(x: .value("日期", key), y: .value("词数", d.new), series: .value("类型", "新学"))
                        .foregroundStyle(Theme.chart2.opacity(lineFade))
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("日期", key), y: .value("词数", d.new))
                        .foregroundStyle(Theme.chart2.opacity(fade))
                        .symbolSize(days <= 14 ? 28 : 14)
                }
                if let s = sel, let d = data.first(where: { String($0.day) == s }) {
                    PointMark(x: .value("日期", s), y: .value("词数", d.new))
                        .foregroundStyle(Theme.chart2)
                        .symbolSize(90)
                    PointMark(x: .value("日期", s), y: .value("词数", d.rev))
                        .foregroundStyle(Theme.chart1)
                        .symbolSize(90)
                        .annotation(position: .top, spacing: 8,
                                    overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                            ChartCallout(title: d.day == today ? T("今天", "Today") : Day.label(d.day),
                                         rev: d.rev, new: d.new, revWord: T("复习", "Reviews"))
                        }
                }
            }
            .chartYScale(domain: 0...Double(top) * 1.4)
            .chartXAxis {
                // 7 days: show dates; 14 and 30 are too crowded, so dates appear in the label on tap
                if days <= 7 {
                    AxisMarks(values: shown) { v in
                        AxisValueLabel {
                            if let s = v.as(String.self), let d = Int(s) {
                                Text(d == today ? T("今天", "Today") : shortDay(d))
                                    .font(.caption2)
                            }
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                        .foregroundStyle(Theme.line)
                    AxisValueLabel()
                }
            }
            .chartOverlay { proxy in
                TapLayer(proxy: proxy, sel: $sel,
                         marks: Dictionary(uniqueKeysWithValues: data.map { (String($0.day), [Double($0.rev), Double($0.new)]) }),
                         bars: false)
            }
            .sensoryFeedback(.selection, trigger: sel) { _, new in new != nil }
            .frame(height: 200)
            .onChange(of: days) { _, _ in sel = nil }
            Text(T("按你的认识率 \(Int((store.recall * 100).rounded()))% 估算，已经算上错开高峰\(store.data.settings.revMax > 0 ? "和每天 \(store.data.settings.revMax) 个的复习上限" : "")。点图上某一天看数字，横着滑可以逐天看。",
                   "Based on your recall rate of \(Int((store.recall * 100).rounded()))%, with busy days spread out\(store.data.settings.revMax > 0 ? " and at most \(store.data.settings.revMax) reviews a day" : ""). Tap a day to see its numbers, or slide across to go day by day."))
                .font(.caption)
                .foregroundStyle(Theme.sub)
        }
        .cardBox()
    }

    func legend(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).foregroundStyle(Theme.sub)
            Text(v).fontWeight(.semibold).monospacedDigit()
        }
        .font(.footnote)
    }
}
