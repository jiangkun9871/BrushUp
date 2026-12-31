import SwiftUI

struct HomeView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    var session: SessionModel { relay.session }
    @EnvironmentObject var nav: Nav
    @Environment(\.accessibilityReduceMotion) private var calm
    /// The opening screen is gone
    private var up: Bool { true }
    @State private var confirmAll = false
    @State private var choosing = false

    var body: some View {
        let c = store.counts()
        NavigationStack {
            desk(c)
        }
        .confirmationDialog(T("把没筛的 \(grouped(c.un)) 个词都加入背诵？", "Add all \(grouped(c.un)) unsifted words to study?"), isPresented: $confirmAll, titleVisibility: .visible) {
            Button(T("加入背诵", "Add to study")) { store.setScreened(store.unscreenedKeys(), true) }
        } message: {
            Text(T("相当于把所有章节都标成「筛完」，以后不用再筛词。已经划掉的熟词不受影响；想改回来，可以在筛词页对某一章点「撤销」。",
                   "This marks every unit as sifted, so you won't need to sift again. Crossed-off words stay crossed off. To change it back, tap Undo on a unit in Sift."))
        }
    }

    /// Mac: two columns of cards that end level with each other and with the window. The two at the bottom take up what is left
    private func desk(_ c: Counts) -> some View {
        GeometryReader { g in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    BackupWarning()
                    HStack(alignment: .top, spacing: 16) {
                        VStack(spacing: 16) {
                            todayCard(c).rise(0, up)
                            siftCard(c).rise(1, up)
                            HStack(alignment: .top, spacing: 16) {
                                hardCard()
                                similarCard()
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .rise(2, up)
                            RecentCard().rise(3, up)
                        }
                        .frame(maxWidth: .infinity)
                        VStack(spacing: 16) {
                            CheckPanel(full: false).rise(1, up)
                            BookProgressCard().rise(3, up)
                        }
                        .frame(width: g.size.width > 1240 ? 400 : 350)
                    }
                    .frame(maxHeight: .infinity)
                }
                .padding(.horizontal, 28)
                .padding(.top, 4)
                .padding(.bottom, 28)
                .frame(maxWidth: 1480, minHeight: g.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
            .toolbar(.hidden, for: .navigationBar)
        }
        .safeAreaInset(edge: .top, spacing: 0) { macHeader }
        .background(Theme.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Top: the 刷百遍 wordmark and today's date, with the current book below (tap to switch)
    var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .lastTextBaseline) {
                // The Chinese interface uses a hand-drawn round-ended wordmark (the gold top stroke of 百 echoes the icon); the English one has the same round ends, with the gold bar set between the B and the h
                if Lang.en {
                    Image("WordmarkEN")
                        .renderingMode(.original)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 38)
                        .alignmentGuide(.lastTextBaseline) { $0.height * 0.78 }     // the tail of the p sits below the baseline
                        .accessibilityLabel("BrushUp")
                } else {
                    Image("Wordmark")
                        .renderingMode(.original)
                        .resizable()
                        .scaledToFit()
                        .frame(height: 34)
                        .foregroundStyle(Theme.ink)
                        .accessibilityLabel("刷百遍")
                }
                Spacer()
                Text(Date.now, format: .dateTime.month(.defaultDigits).day().weekday(.wide))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
            }
            bookMenu
        }
        .padding(.horizontal, 4)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    /// On the Mac the name and book are in the sidebar, so this only shows today's date
    var macHeader: some View {
        Text(Day.label(Day.today) + " " + Day.weekdayName(Day.today))
            .font(.system(size: 28 * ZOOM, weight: .bold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 30)
            .padding(.top, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: 1480, alignment: .leading)
            .frame(maxWidth: .infinity)
            .background(Theme.paper, ignoresSafeAreaEdges: .top)
    }

    var bookMenu: some View {
        Button { choosing = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "book.closed")
                    .font(.footnote)
                Text(store.bookName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(Theme.sub)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $choosing) {
            PickSheet(title: T("换词书", "Switch word book"),
                      items: store.shelf.books.map { (store.displayName($0), $0.id) },
                      picked: store.shelf.active,
                      more: (T("导入新词书", "Import a word book"), { nav.tab = 3 })) { id in
                store.switchBook(id)
            }
        }
        .accessibilityLabel(T("当前词书：\(store.bookName)，点按换书", "Current book: \(store.bookName). Tap to switch."))
    }

    /// Today: what is left in numbers, how far it has got as a brush stroke, and the buttons to go on
    func todayCard(_ c: Counts) -> some View {
        let new = session.newCount, rev = session.reviewCount
        let done = store.today(), did = done.new + done.rev, left = new + rev
        let log = store.checkLog()
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(left > 0 ? T("今天", "Today") : (log.done.contains(Day.today) ? T("今天已打卡", "Checked in today") : T("今天的任务完成了", "All done for today")))
                    .font(.system(size: 17 * ZOOM, weight: .bold)).foregroundStyle(.white)
                Spacer()
                if left > 0 {
                    Text(T("还要约 \(spanText(store.minutes(rev: rev, new: new)))", "About \(spanText(store.minutes(rev: rev, new: new))) left"))
                        .font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
                }
            }
            if left > 0 {
                HStack(alignment: .lastTextBaseline, spacing: 28) {
                    figure(rev, T("要复习", "to review"), 64, Theme.shine)
                    figure(new, T("新词", "new"), 44, .white)
                    Spacer(minLength: 0)
                }
            } else {
                HStack(spacing: 14) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 46 * ZOOM)).foregroundStyle(Theme.shine)
                    Text(T("今天背了 \(grouped(did)) 次", "\(grouped(did)) answers today")).font(.system(size: 20 * ZOOM, weight: .semibold)).foregroundStyle(.white).monospacedDigit()
                }
                .padding(.vertical, 6)
            }
            VStack(alignment: .leading, spacing: 7) {
                Painted(value: left == 0 ? 1 : Double(did), total: left == 0 ? 1 : Double(did + left), wet: up)
                if left > 0 {
                    Text(did > 0 ? T("已背 \(grouped(did))，还剩 \(grouped(left))", "\(grouped(did)) done, \(grouped(left)) to go") : T("开始背吧，每背一个，笔画就往前走一点", "Every word moves the brush along"))
                        .font(.footnote).foregroundStyle(.white.opacity(0.75)).monospacedDigit()
                }
            }
            // Reviews on the left and new words on the right, matching the numbers above; each is its own session
            HStack(spacing: 12) {
                if rev > 0 {
                    Button { session.go(.review) } label: { buttonText(session.going(.review) ? T("继续复习", "Continue review") : T("复习", "Review")) }
                        .buttonStyle(NightButton())
                } else if store.reviewHeld > 0 {
                    Button { _ = session.start(.review, extra: 50) } label: { buttonText(moreReviews) }
                        .buttonStyle(NightButton(gold: false))
                }       // reviews done: nothing here, so New takes the whole row
                if new > 0 {
                    Button { session.go(.new) } label: { buttonText(session.going(.new) ? T("继续新词", "Continue new") : T("新词", "New")) }
                        .buttonStyle(NightButton(gold: rev == 0))
                } else if c.neu > 0 {
                    Button { _ = session.start(.new, extra: 10) } label: { buttonText(T("再学 10 个新词", "10 more new")) }
                        .buttonStyle(NightButton(gold: false))
                } else if c.un > 0 {
                    Button { nav.openSift() } label: { buttonText(T("先去筛词", "Sift words")) }
                        .buttonStyle(NightButton(gold: rev == 0))
                }       // no words left in the book: nothing here, so Review takes the whole row
            }
            if store.reviewHeld > 0 {
                Text(heldNote).font(.footnote).foregroundStyle(.white.opacity(0.75)).monospacedDigit().fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .topTrailing) {
                Theme.night
                // The gold stroke of the wordmark, very large and faint
                BrushStroke().fill(.white.opacity(0.05)).frame(width: 330, height: 120).rotationEffect(.degrees(-24)).offset(x: 90, y: 4)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .shadow(color: Color(UIColor(hex: 0x18235A)).opacity(0.22), radius: 18, y: 10)
    }

    private func figure(_ n: Int, _ label: String, _ size: CGFloat, _ color: Color) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text("\(n)").font(Theme.num(size)).monospacedDigit().foregroundStyle(color)
                .contentTransition(.numericText(value: Double(n)))
                .animation(.spring(response: 0.5, dampingFraction: 0.85), value: n)
            Text(label).font(.subheadline).foregroundStyle(.white.opacity(0.75))
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    /// Words that still have to be sifted before they can be learned
    @ViewBuilder private func siftCard(_ c: Counts) -> some View {
        let daily = store.data.settings.daily
        if c.un > 0 {
            let short = max(0, daily - store.todayNew) > c.neu
            VStack(alignment: .leading, spacing: 8) {
                Text(!short ? T("还有 \(grouped(c.un)) 个词没筛，筛完后会排进新词。", "\(grouped(c.un)) words aren't sifted yet. They'll join your new words once sifted.")
                     : c.neu == 0
                     ? T("新词只从筛过的词里出，现在筛过、还没背的词没有了。可以先去「词库 → 筛词」，也可以把没筛的词直接加入背诵。",
                         "New words only come from words you've sifted, and none are left. Go to Words → Sift, or add the unsifted words to study directly.")
                     : T("每天新词设的是 \(daily) 个，但筛过、还没背的词只剩 \(c.neu) 个。新词只从筛过的词里出，所以今天最多排 \(c.neu) 个。",
                         "Your daily limit is \(daily) new words, but only \(c.neu) sifted words are left to learn. New words only come from sifted words, so today has at most \(c.neu)."))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if short {
                    Button(T("剩下 \(grouped(c.un)) 个没筛的词，也直接加入背诵", "Add the other \(grouped(c.un)) unsifted words to study too")) { confirmAll = true }
                        .font(.footnote.weight(.semibold))
                }
            }
            .cardBox()
        }
    }

    /// This week's check-ins on one line; opens the calendar
    private func streakCard() -> some View {
        let log = store.checkLog(), t = Day.today
        let back = (Calendar.current.component(.weekday, from: Date()) + 5) % 7        // days since Monday
        return Door(tab: Side.check) {
            CheckInView()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(T("连续打卡", "Day streak")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text("\(log.streak)").font(Theme.num(26)).monospacedDigit().foregroundStyle(Theme.hl).padding(.leading, 4)
                    Text(T("天", log.streak == 1 ? "day" : "days")).font(.footnote).foregroundStyle(Theme.sub)
                    Spacer()
                    more
                }
                WeekHead()
                DayRow(days: (0..<7).map { t - back + $0 }, log: log).padding(.vertical, -4)
            }
            .cardBox()
        }
        .buttonStyle(PressButton(by: 0.98))
    }

    private var more: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.newC)
    }

    private func buttonText(_ t: String) -> some View {
        Text(t).monospacedDigit().transaction { $0.animation = nil }
    }

    private var moreReviews: String {
        let n = min(50, store.reviewHeld)
        return T("再复习 \(n) 个", "\(n) more")
    }

    /// Words over the daily limit: how many wait, and when they will be done
    private var heldNote: String {
        let n = grouped(store.reviewHeld)
        guard let d = store.backlog()?.days else {
            return T("超出上限的 \(n) 个复习顺延到后面几天。", "\(n) reviews over your daily limit move to the next days.")
        }
        return T("超出上限的 \(n) 个复习顺延到后面几天，约 \(d) 天后清完。", "\(n) reviews over your daily limit move to the next days, cleared in about \(d) days.")
    }

    @ViewBuilder private func reviewButton(_ n: Int) -> some View {
        if n > 0 {
            Button { session.go(.review) } label: {
                buttonText(session.going(.review) ? T("继续复习", "Continue review") : T("复习", "Review"))
            }
            .buttonStyle(PrimaryButton())
        } else if store.reviewHeld > 0 {
            Button { _ = session.start(.review, extra: 50) } label: { buttonText(moreReviews) }
                .buttonStyle(QuietButton())
        }       // reviews done: nothing here, so New takes the whole row
    }

    /// How many words focus practice still needs and roughly how long; those already in today's reviews are listed separately, no need to do them twice
    private func hardNote(_ todo: Int, _ wait: Int) -> String {
        if wait > 0 && store.reviewHeld > 0 {       // with a daily limit some of them may come up later than today
            let rest = T("另有 \(wait) 个排在复习里", "\(wait) more are waiting in reviews")
            return todo > 0 ? T("今天要单独练 \(todo) 个，约 \(spanText(store.minutes(rev: todo, new: 0)))\n", "\(todo) to practise, about \(spanText(store.minutes(rev: todo, new: 0)))\n") + rest : rest
        }
        if todo > 0 {
            let span = spanText(store.minutes(rev: todo, new: 0))
            return wait > 0 ? T("今天要单独练 \(todo) 个，约 \(span)\n另有 \(wait) 个复习时会背到", "\(todo) to practise, about \(span)\n\(wait) more are in today's reviews")
                            : T("今天要单独练 \(todo) 个，约 \(span)", "\(todo) to practise, about \(span)")
        }
        return wait > 0 ? T("剩下的 \(wait) 个今天复习时会背到", "The other \(wait) are in today's reviews")
                        : T("今天都练过了 ✓ 明天接着来", "All practised today ✓")
    }

    /// Hard words: forgotten or reviewed many times, available for separate focus practice
    func hardCard() -> some View {
        let n = store.hardCount
        let todo = store.hardTodo, wait = store.hardInReview
        let busy = session.focusLive || todo > 0
        return VStack(alignment: .leading, spacing: 12) {
            Door(tab: Side.hard) {
                HardWordsView()
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "flame.fill").font(.subheadline).foregroundStyle(n > 0 ? Theme.red : Theme.newC)
                        Text(T("难词本", "Hard words")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        Spacer(minLength: 8)
                        Text("\(n)").font(Theme.num(30)).monospacedDigit().foregroundStyle(n > 0 ? Theme.red : Theme.sub)
                        more
                    }
                    .frame(height: 30)
                    Text(n == 0 ? T("背的时候反复忘的词，会自动收到这里", "Words you keep forgetting will collect here") : hardNote(todo, wait))
                        .font(.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressButton(by: 0.98))
            Spacer(minLength: 0)
            if n > 0 || session.focusLive {
                Button { session.go(.focus) } label: {
                    // The line above already says how many are left, so the button only says what to do
                    Text(session.focusLive
                          ? T("继续重点背 · 还剩 \(session.focusLeft) 个", "Continue focus · \(session.focusLeft) left")
                          : (todo > 0 ? T("开始重点背", "Start focus practice") : T("再练一轮", "Practise another round")))
                        .font(.system(size: 16 * ZOOM, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .foregroundStyle(busy ? Theme.red : Theme.sub)
                        .background(busy ? Theme.noSoft : Theme.accentSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressButton(by: 0.97))
            }
        }
        .cardBox(tall: true)
    }

    /// Compare book: all look-alikes and near-synonyms in the book, in groups
    func similarCard() -> some View {
        let mine = store.notebookWords().count
        let ready = SimilarBookCache.ready && SimilarBookCache.stamp == store.indexStamp
        return Door(tab: Side.similar) {
            SimilarBookView()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left.arrow.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.hl)
                    Text(T("辨析本", "Compare words")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    more
                }
                .frame(height: 30)
                if ready {
                    fact(SimilarBookCache.lookLeft, T("组形近音近", "alike"))
                    fact(SimilarBookCache.nearLeft, T("组意近词", "similar"))
                } else {
                    Text(T("形近、音近、意近的词，按组整理", "Words that look, sound or mean much the same")).font(.footnote).foregroundStyle(Theme.sub).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Text(mine > 0 ? T("词义本 \(grouped(mine)) 个词", "\(grouped(mine)) in your notebook")
                              : T("点单词旁的书本，收进词义本", "Tap the book next to a word to keep it"))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.leading)
            }
            .cardBox(tall: true)
        }
        .buttonStyle(PressButton(by: 0.97))
    }

    private func fact(_ n: Int, _ label: String) -> some View {
        HStack(alignment: .lastTextBaseline, spacing: 5) {
            Text(grouped(n)).font(Theme.num(24)).monospacedDigit().foregroundStyle(Theme.ink)
            Text(label).font(.footnote).foregroundStyle(Theme.sub)
        }
    }

    /// How much was studied in the last 7 days; opens the stats page
    func weekCard() -> some View {
        let week = store.history(days: 7)
        let sum = week.reduce(0) { $0 + $1.rev + $1.new }
        return Button { nav.tab = 1 } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Image(systemName: "chart.bar.fill").font(.footnote).foregroundStyle(Theme.hl)
                    Text(T("最近 7 天", "Last 7 days")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    more
                }
                fact(sum, T("次", "answers"))
                DayBars(days: week, width: 9, up: up).frame(minHeight: 54)
            }
            .cardBox(tall: true)
        }
        .buttonStyle(PressButton(by: 0.97))
    }
}

/// Today's brush stroke: painted from the start when the page first comes up, then moves on with every word
private struct Painted: View {
    let value: Double, total: Double
    let wet: Bool
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        InkProgress(value: wet ? value : 0, total: total, ink: Theme.shine, track: .white.opacity(0.16), height: 16)
            .animation(calm ? nil : .easeInOut(duration: 0.8).delay(0.35), value: wet)
            .accessibilityHidden(true)
    }
}

/// Reviews and new words day by day, as simple bars that fill the height they are given
struct DayBars: View {
    let days: [ForecastDay]
    var width: CGFloat = 18
    var names = false
    var up = true
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        let top = CGFloat(max(1, days.map { $0.rev + $0.new }.max() ?? 1))
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element.id) { i, d in
                VStack(spacing: 7) {
                    GeometryReader { g in
                        let n = CGFloat(d.rev + d.new), room = g.size.height - (names ? 18 : 0)
                        let h = n > 0 ? max(width, room * n / top) : 5
                        VStack(spacing: 3) {
                            Spacer(minLength: 0)
                            if names { Text(n > 0 ? "\(d.rev + d.new)" : "").font(.caption2.weight(.semibold)).foregroundStyle(Theme.sub).monospacedDigit().fixedSize() }
                            VStack(spacing: 0) {
                                Rectangle().fill(Theme.chart2).frame(height: n > 0 ? h * CGFloat(d.new) / n : 0)
                                Rectangle().fill(n > 0 ? Theme.chart1 : Theme.line)
                            }
                            .frame(width: width, height: h)
                            .clipShape(Capsule())
                            .scaleEffect(y: up ? 1 : 0.02, anchor: .bottom)
                            .animation(calm ? nil : .spring(response: 0.5, dampingFraction: 0.75).delay(0.2 + Double(i) * 0.035), value: up)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    if names {
                        Text(d.day == Day.today ? T("今天", "Today") : "\(Day.components(d.day).day ?? 0)")
                            .font(.caption2).foregroundStyle(d.day == Day.today ? Theme.ink : Theme.sub).monospacedDigit().fixedSize()
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Mac home page: the last two weeks. It grows with the window
private struct RecentCard: View {
    @EnvironmentObject private var relay: Relay
    @EnvironmentObject private var nav: Nav
    var body: some View {
        let days = relay.store.history(days: 14)
        let rev = days.reduce(0) { $0 + $1.rev }, new = days.reduce(0) { $0 + $1.new }
        Button { nav.tab = 1 } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 16) {
                    Text(T("最近 14 天背了 \(grouped(rev + new)) 次", "\(grouped(rev + new)) answers in the last 14 days")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    key(Theme.chart1, T("复习 \(grouped(rev))", "\(grouped(rev)) reviewed"))
                    key(Theme.chart2, T("新学 \(grouped(new))", "\(grouped(new)) new"))
                }
                .monospacedDigit()
                DayBars(days: days, names: true).frame(minHeight: 120, maxHeight: .infinity)
            }
            .cardBox(tall: true)
        }
        .buttonStyle(PressButton(by: 0.99))
    }

    private func key(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).font(.footnote).foregroundStyle(Theme.sub)
        }
    }
}

/// Mac home page: how much of the book is done
private struct BookProgressCard: View {
    @EnvironmentObject private var relay: Relay
    @EnvironmentObject private var nav: Nav
    var body: some View {
        let c = relay.store.counts()
        let solid = c.lv[SOLID_LV...MAX_LV].reduce(0, +)
        let share = c.total > 0 ? Int((Double(c.known + c.master + solid) / Double(c.total) * 100).rounded(.down)) : 0
        Button { nav.tab = 1 } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(T("这本书记住了", "Of this book you know")).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text("\(share)%").font(Theme.num(28)).monospacedDigit().foregroundStyle(Theme.hl)
                }
                SegBar(parts: [(c.known, Theme.known), (c.master, Theme.primary), (solid, Theme.gold), (c.learn - solid, Theme.gold.opacity(0.4)), (c.neu, Theme.newC), (c.un, Theme.line)], total: c.total, height: 10)
                levels(c)
                LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 10) {
                    key(Theme.known, T("划掉", "Crossed off"), c.known)
                    key(Theme.primary, T("已掌握", "Mastered"), c.master)
                    key(Theme.gold, T("记牢", "Solid"), solid)
                    key(Theme.gold.opacity(0.4), T("在学", "Learning"), c.learn - solid)
                    key(Theme.newC, T("待学", "To learn"), c.neu)
                    if c.un > 0 { key(Theme.line, T("未筛", "Unsifted"), c.un) }
                }
            }
            .cardBox(tall: true)
        }
        .buttonStyle(PressButton(by: 0.99))
    }

    /// Words on each level; the bars fill whatever height is left
    private func levels(_ c: Counts) -> some View {
        let top = CGFloat(max(1, c.lv[1...MAX_LV].max() ?? 1))
        return HStack(alignment: .bottom, spacing: 10) {
            ForEach(1...MAX_LV, id: \.self) { l in
                VStack(spacing: 6) {
                    GeometryReader { g in
                        VStack(spacing: 3) {
                            Spacer(minLength: 0)
                            Text(grouped(c.lv[l])).font(.caption2.weight(.semibold)).foregroundStyle(Theme.sub).monospacedDigit().fixedSize()
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(c.lv[l] == 0 ? Theme.line : Theme.gold.opacity(l >= SOLID_LV ? 1 : 0.4))
                                .frame(height: max(6, (g.size.height - 18) * CGFloat(c.lv[l]) / top))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Text(T("\(l) 级", "L\(l)")).font(.caption2).foregroundStyle(Theme.sub).fixedSize()
                }
            }
        }
        .frame(minHeight: 92, maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    private func key(_ c: Color, _ t: String, _ n: Int) -> some View {
        HStack(spacing: 6) {
            Circle().fill(c).frame(width: 8, height: 8)
            Text(t).foregroundStyle(Theme.sub)
            Text(grouped(n)).fontWeight(.semibold).foregroundStyle(Theme.ink).monospacedDigit()
        }
        .font(.footnote)
    }
}

/// Writes time as "45 min" or "1 h 50 min"; estimates aren't that exact, so anything over 10 minutes is rounded to 5
func spanText(_ m: Int) -> String {
    let n = m <= 10 ? max(1, m) : Int((Double(m) / 5).rounded()) * 5
    if n < 60 { return T("\(n) 分钟", "\(n) min") }
    let h = n / 60, r = n % 60
    return r == 0 ? T("\(h) 小时", "\(h) h") : T("\(h) 小时 \(r) 分", "\(h) h \(r) min")
}
