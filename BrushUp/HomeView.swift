import SwiftUI

struct HomeView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    var session: SessionModel { relay.session }
    @EnvironmentObject var nav: Nav
    @State private var confirmAll = false
    @State private var choosing = false

    var body: some View {
        let c = store.counts()
        let daily = store.data.settings.daily
        NavigationStack {
            GeometryReader { g in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        BackupWarning()
                        // Two columns of cards that end level with each other and with the window.
                        // left: what to study today; right: the check-in calendar and the compare book
                        HStack(alignment: .top, spacing: 16) {
                            VStack(spacing: 16) {
                                todayCard(c, daily: daily)
                                hardCard()
                                weekCard()
                            }
                            .frame(maxWidth: .infinity)
                            VStack(spacing: 16) {
                                CheckPanel(full: false)
                                similarCard()
                            }
                            .frame(width: g.size.width > 860 ? 360 : 330)
                        }
                        .frame(maxHeight: .infinity)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .frame(maxWidth: 1240, minHeight: g.size.height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.top)
            }
            .safeAreaInset(edge: .top, spacing: 0) { macHeader }
            .background(Theme.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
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
        .padding(.top, 14)
        .padding(.bottom, 20)
    }

    /// On the Mac the name and book are in the sidebar, so this only shows today's date
    var macHeader: some View {
        Text(Day.label(Day.today) + " " + Day.weekdayName(Day.today))
            .font(.system(size: 28 * ZOOM, weight: .bold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 32)
            .padding(.top, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: 1240, alignment: .leading)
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
                      more: (T("导入新词书", "Import a word book"), { nav.openBooks() })) { id in
                store.switchBook(id)
            }
        }
        .accessibilityLabel(T("当前词书：\(store.bookName)，点按换书", "Current book: \(store.bookName). Tap to switch."))
    }

    func todayCard(_ c: Counts, daily: Int) -> some View {
        let new = session.newCount, rev = session.reviewCount
        let log = store.checkLog()
        return VStack(alignment: .leading, spacing: 14) {
            // The largest size that fits: four figures would otherwise push the whole page wider than the window
            ViewThatFits(in: .horizontal) {
                numbers(rev, new, log.streak, 80, 26)
                numbers(rev, new, log.streak, 70, 22)
                numbers(rev, new, log.streak, 60, 18)
                numbers(rev, new, log.streak, 48, 14)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 4)
            if new + rev > 0 {
                Text(T("复习和新词大约还要 \(spanText(store.minutes(rev: rev, new: new)))", "About \(spanText(store.minutes(rev: rev, new: new))) of reviews and new words left"))
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                // Reviews on the left and new words on the right, matching the numbers above; each is its own session
                HStack(spacing: 12) {
                    reviewButton(rev)
                    newButton(c, new)
                }
                if store.reviewHeld > 0 {
                    Text(heldNote).font(.footnote).foregroundStyle(Theme.sub).monospacedDigit()
                }
            } else if c.neu == 0 && c.un > 0 && store.reviewHeld == 0 {
                Button { nav.openSift() } label: {
                    Text(T("先去筛词", "Sift words first")).frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
            } else {
                Text(log.done.contains(Day.today) ? T("今天已打卡 ✓", "Checked in today ✓") : T("今天的任务完成了", "All done for today"))
                    .font(.headline)
                    .foregroundStyle(Theme.sub)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                if store.reviewHeld > 0 {
                    Text(heldNote).font(.footnote).foregroundStyle(Theme.sub).monospacedDigit()
                    Button(moreReviews) { _ = session.start(.review, extra: 50) }
                        .buttonStyle(QuietButton(wide: true))
                }
                if c.neu > 0 {
                    Button(T("再学 10 个新词", "Learn 10 more new words")) { _ = session.start(.new, extra: 10) }
                        .buttonStyle(QuietButton(wide: true))
                }
            }
            if c.un > 0 && max(0, daily - store.todayNew) > c.neu {
                VStack(alignment: .leading, spacing: 8) {
                    Text(c.neu == 0
                         ? T("新词只从筛过的词里出，现在筛过、还没背的词没有了。可以先去「词库 → 筛词」，也可以把没筛的词直接加入背诵。",
                             "New words only come from words you've sifted, and none are left. Go to Words → Sift, or add the unsifted words to study directly.")
                         : T("每天新词设的是 \(daily) 个，但筛过、还没背的词只剩 \(c.neu) 个。新词只从筛过的词里出，所以今天最多排 \(c.neu) 个。",
                             "Your daily limit is \(daily) new words, but only \(c.neu) sifted words are left to learn. New words only come from sifted words, so today has at most \(c.neu)."))
                        .font(.footnote)
                        .foregroundStyle(Theme.sub)
                    Button(T("剩下 \(grouped(c.un)) 个没筛的词，也直接加入背诵", "Add the other \(grouped(c.un)) unsifted words to study too")) { confirmAll = true }
                        .font(.footnote.weight(.semibold))
                }
            } else if c.un > 0 {
                Text(T("还有 \(grouped(c.un)) 个词没筛，筛完后会排进新词。", "\(grouped(c.un)) words aren't sifted yet. They'll join your new words once sifted."))
                    .font(.footnote).foregroundStyle(Theme.sub)
            }
        }
        .cardBox()
        .confirmationDialog(T("把没筛的 \(grouped(c.un)) 个词都加入背诵？", "Add all \(grouped(c.un)) unsifted words to study?"), isPresented: $confirmAll, titleVisibility: .visible) {
            Button(T("加入背诵", "Add to study")) { store.setScreened(store.unscreenedKeys(), true) }
        } message: {
            Text(T("相当于把所有章节都标成「筛完」，以后不用再筛词。已经划掉的熟词不受影响；想改回来，可以在筛词页对某一章点「撤销」。",
                   "This marks every unit as sifted, so you won't need to sift again. Crossed-off words stay crossed off. To change it back, tap Undo on a unit in Sift."))
        }
    }

    /// Both numbers mean "still to do today": each word studied takes one off
    private func numbers(_ rev: Int, _ new: Int, _ streak: Int, _ size: CGFloat, _ gap: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: gap) {
            tile("\(rev)", T("今天要复习", "Due today"), size: size, color: Theme.reviewInk)
            tile("\(new)", T("今日新词", "New today"), size: min(40, size * 0.6), color: Theme.gold)
            Door(tab: Side.check) {
                CheckInView()
            } label: {
                tile("\(streak)", T("连续打卡", "Day streak"), size: min(40, size * 0.6), more: true).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func buttonText(_ t: String) -> some View {
        Text(t).monospacedDigit().lineLimit(1).minimumScaleFactor(1).frame(maxWidth: .infinity).transaction { $0.animation = nil }
    }

    @ViewBuilder private func newButton(_ c: Counts, _ n: Int) -> some View {
        if n > 0 {
            Button { session.go(.new) } label: {
                buttonText(session.going(.new) ? T("继续新词", "Continue new") : T("新词", "New"))
            }
            .buttonStyle(PrimaryButton(fill: Theme.gold, on: Theme.onGold))
        } else if c.neu > 0 {
            Button { _ = session.start(.new, extra: 10) } label: { buttonText(T("再学 10 个", "10 more")) }
                .buttonStyle(QuietButton())
        } else if c.un > 0 {
            Button { nav.openSift() } label: { buttonText(T("先去筛词", "Sift first")) }
                .buttonStyle(QuietButton())
        }       // no words left in the book: nothing here, so Review takes the whole row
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
        return VStack(alignment: .leading, spacing: 12) {
            Door(tab: Side.hard) {
                HardWordsView()
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(T("难词本", "Hard words"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(n == 0
                             ? T("背的时候反复忘的词，会自动收到这里", "Words you keep forgetting will collect here")
                             : hardNote(todo, wait))
                            .font(.footnote)
                            .foregroundStyle(Theme.sub)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 8)
                    Text(grouped(n))
                        .font(Theme.num(40))
                        .monospacedDigit()
                        .foregroundStyle(n > 0 ? Theme.red : Theme.sub)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.sub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if n > 0 || session.focusLive {
                Button {
                    session.go(.focus)
                } label: {
                    // The line above already says how many are left, so the button only says what to do
                    let busy = session.focusLive || todo > 0
                    Label(session.focusLive
                          ? T("继续重点背 · 还剩 \(session.focusLeft) 个", "Continue focus · \(session.focusLeft) left")
                          : (todo > 0 ? T("开始重点背", "Start focus practice") : T("再练一轮", "Practise another round")),
                          systemImage: busy ? "flame.fill" : "arrow.counterclockwise")
                        .font(.system(size: 17 * ZOOM, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .foregroundStyle(busy ? Theme.red : Theme.sub)
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(busy ? Theme.red.opacity(0.6) : Theme.line, lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .cardBox()
    }

    /// Compare book: all look-alikes and near-synonyms in the book, in groups
    func similarCard() -> some View {
        let mine = store.notebookWords().count
        return Door(tab: Side.similar) {
            SimilarBookView()
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(T("辨析本", "Compare words"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                    Text(SimilarBookCache.ready && SimilarBookCache.stamp == store.indexStamp
                         ? T("形近音近 \(grouped(SimilarBookCache.lookLeft)) 组 · 意近词 \(grouped(SimilarBookCache.nearLeft)) 组",
                             "\(grouped(SimilarBookCache.lookLeft)) alike · \(grouped(SimilarBookCache.nearLeft)) similar-meaning groups")
                         : T("这本书里形近、音近、意近的词，按组整理", "Words in this book that look, sound or mean much the same"))
                        .font(.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.leading)
                    Text(mine > 0 ? T("词义本里有 \(grouped(mine)) 个词", "\(grouped(mine)) \(mine == 1 ? "word" : "words") in your notebook")
                                  : T("想细看的词，点单词旁边的书本图标收进来", "Tap the book next to a word to keep it here"))
                        .font(.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.sub)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardBox()
    }

    /// How much was studied in the last 7 days; opens the stats page
    func weekCard() -> some View {
        let week = store.history(days: 7)
        let rev = week.reduce(0) { $0 + $1.rev }, new = week.reduce(0) { $0 + $1.new }
        return Door(tab: 1) {
            StatsView()
        } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(T("最近 7 天背了 \(grouped(rev + new)) 次", "\(grouped(rev + new)) answers in the last 7 days"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(T("复习 \(grouped(rev)) · 新学 \(grouped(new))", "\(grouped(rev)) reviewed · \(grouped(new)) new"))
                            .font(.footnote)
                            .foregroundStyle(Theme.sub)
                    }
                    .monospacedDigit()
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.sub)
                }
                WeekBars(days: week).frame(minHeight: 110, maxHeight: .infinity)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .cardBox(tall: true)
    }

    func tile(_ n: String, _ label: String, sub: String = "", size: CGFloat = 40, color: Color = Theme.ink, more: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(n).font(Theme.num(size)).monospacedDigit().foregroundStyle(color)
                if !sub.isEmpty {
                    Text(sub).font(Theme.num(18)).foregroundStyle(Theme.sub)
                }
            }
            HStack(spacing: 3) {
                Text(label).font(.footnote)
                if more { Image(systemName: "chevron.right").font(.system(size: 9 * ZOOM, weight: .bold)) }
            }
            .foregroundStyle(Theme.sub)
        }
        .fixedSize()
    }
}

/// Mac: the last seven days as bars, reviews in navy with new words in gold on top. They fill the height they are given
private struct WeekBars: View {
    let days: [ForecastDay]
    var body: some View {
        let top = CGFloat(max(1, days.map { $0.rev + $0.new }.max() ?? 1))
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(days) { d in
                VStack(spacing: 7) {
                    GeometryReader { g in
                        let n = CGFloat(d.rev + d.new), h = n > 0 ? max(24, (g.size.height - 20) * n / top) : 5
                        VStack(spacing: 4) {
                            Spacer(minLength: 0)
                            if n > 0 { Text("\(d.rev + d.new)").font(.caption.weight(.semibold)).foregroundStyle(Theme.sub).monospacedDigit().fixedSize() }
                            VStack(spacing: 0) {
                                Rectangle().fill(Theme.chart2).frame(height: n > 0 ? h * CGFloat(d.new) / n : 0)
                                Rectangle().fill(n > 0 ? Theme.chart1 : Theme.line)
                            }
                            .frame(width: 24, height: h)
                            .clipShape(Capsule())
                        }
                        .frame(maxWidth: .infinity)
                    }
                    Text(d.day == Day.today ? T("今天", "Today") : Day.weekdayName(d.day))
                        .font(.caption).foregroundStyle(d.day == Day.today ? Theme.ink : Theme.sub).fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Writes time as "45 min" or "1 h 50 min"; estimates aren't that exact, so anything over 10 minutes is rounded to 5
func spanText(_ m: Int) -> String {
    let n = m <= 10 ? max(1, m) : Int((Double(m) / 5).rounded()) * 5
    if n < 60 { return T("\(n) 分钟", "\(n) min") }
    let h = n / 60, r = n % 60
    return r == 0 ? T("\(h) 小时", "\(h) h") : T("\(h) 小时 \(r) 分", "\(h) h \(r) min")
}
