import SwiftUI

// Today's reviews and new words are all done: show a card with a gold tick, a burst of confetti, a sound and a line for the day.

/// What the card needs to say
struct Party: Equatable {
    let day: Int
    let streak: Int
    let rev: Int
    let new: Int
}

/// One line a day, rotated by date, with no repeats for about two months; round-number streaks get a special line
enum Cheer {
    static func line(day: Int, streak: Int) -> (text: String, from: String) {
        if let m = milestones[streak] { return (T(m.0, m.1), "") }
        if Lang.en { return (en[((day % en.count) + en.count) % en.count], "") }
        let p = zh[((day % zh.count) + zh.count) % zh.count].split(separator: "|", maxSplits: 1).map(String.init)
        return (p[0], p.count > 1 ? p[1] : "")
    }

    private static let milestones: [Int: (String, String)] = [
        1: ("第一天就背完了，开了个好头。", "Day one, done. That's a good start."),
        7: ("整整一周，一天没落。", "A whole week without a gap."),
        10: ("十天，两位数了。", "Ten days. Double digits."),
        14: ("两周了，这不是三分钟热度。", "Two weeks. This is no passing phase."),
        21: ("二十一天，背单词成了你的日常。", "Twenty-one days. This is just what you do now."),
        30: ("三十天。这一个月，你天天都在。", "Thirty days. You showed up for every one."),
        50: ("五十天，词书都被你翻薄了。", "Fifty days. The word book looks thinner."),
        66: ("六十六天，不背反而不习惯了吧。", "Sixty-six days. Skipping would feel strange by now."),
        100: ("一百天。名字叫刷百遍，你真的刷满了一百天。", "One hundred days. You really did brush up a hundred times."),
        200: ("两百天，厉害得很安静。", "Two hundred days, and hardly a word about it."),
        365: ("一整年。三百六十五天，天天背完。", "A full year. Every single day, finished."),
    ]

    // the source follows the vertical bar
    private static let zh = [
        "今天的词，都认得你了。",
        "遗忘曲线今天输了一局。",
        "学而时习之，不亦说乎？|《论语》",
        "又有一批生词变成了熟人。",
        "忘了再背，背了再忘，忘着忘着就记住了。",
        "旧书不厌百回读，熟读深思子自知。|苏轼",
        "收工。今天不欠单词的。",
        "难的不是背单词，是每天都来。你今天来了。",
        "人一能之，己百之；人十能之，己千之。|《中庸》",
        "出题人今天要睡不好了。",
        "合上手机，词还在脑子里。",
        "日知其所亡，月无忘其所能。|《论语》",
        "今天这一笔，刷得很漂亮。",
        "你刷过的每一遍，考场上都算数。",
        "温故而知新，可以为师矣。|《论语》",
        "生词本瘦了，你的词汇量胖了。",
        "慢一点没关系，没停就行。",
        "锲而不舍，金石可镂。|《荀子》",
        "听力里一闪而过的那个词，下次你抓得住。",
        "脑子今天加了班，让它早点下班。",
        "苟日新，日日新，又日新。|《大学》",
        "一遍生，两遍熟，百遍就是自己的。",
        "今天的难词，是明天的送分题。",
        "读书破万卷，下笔如有神。|杜甫",
        "别人说明天开始，你说今天背完。",
        "词典又薄了一页。",
        "绳锯木断，水滴石穿。|罗大经",
        "这些词以后在文章里见到你，会主动打招呼。",
        "最难的一步是打开它，你连最后一步都走完了。",
        "合抱之木，生于毫末。|《老子》",
        "作文里又多了几个拿得出手的词。",
        "好了，今天可以理直气壮地休息了。",
        "业精于勤，荒于嬉。|韩愈",
        "一天看不出变化，一百天吓自己一跳。",
        "今天的努力已存档。",
        "问渠那得清如许？为有源头活水来。|朱熹",
        "记性不是天生的，是一遍一遍刷出来的。",
        "日历上又多了一个金色的圆。",
        "千里之行，始于足下。|《老子》",
        "你和目标分数之间，又少了一段路。",
        "任务清空，心里也清空了。",
        "不积跬步，无以至千里。|《荀子》",
        "单词不会辜负人，它们只是来得晚。",
        "今天没说「算了」，很了不起。",
        "功崇惟志，业广惟勤。|《尚书》",
        "又赢了一天。",
        "背到最后一个词的人，今天是你。",
        "路漫漫其修远兮，吾将上下而求索。|屈原",
        "这股劲儿，写论文的时候也用得上。",
        "去走走吧，词会自己在脑子里归位。",
        "昨天的生词，今天已经是老朋友了。",
        "说到做到，这四个字今天归你。",
        "睡一觉，大脑会替你再复习一遍。",
        "词没有变简单，是你变强了。",
        "今天也没让日历空着。",
        "晚安之前，这件事已经做完了。",
    ]

    private static let en = [
        "The forgetting curve lost today.",
        "Every word today knows your name now.",
        "Slow is fine. Stopping is the problem, and you didn't.",
        "The examiners won't sleep well tonight.",
        "Close the app. The words stay.",
        "Forget, review, forget, review, know.",
        "You owe today nothing.",
        "The hard part is showing up. You did.",
        "Others start tomorrow. You finished today.",
        "Today's hard words are tomorrow's easy marks.",
        "One more gold dot on the calendar.",
        "That word that slipped past you in listening? Got it next time.",
        "Your essays just gained a few good words.",
        "Memory isn't a gift. It's reps.",
        "Go for a walk. The words will settle.",
        "Sleep on it. Your brain will do one more round.",
        "The words didn't get easier. You got better.",
        "Another day won.",
        "Nothing left on the list. Enjoy that.",
        "You'll meet these words again, as friends.",
        "Small today, startling in a hundred days.",
        "You said you would, and you did.",
        "The dictionary is one page thinner.",
        "Rest without guilt. It's done.",
    ]
}

/// The celebration card: tap 收下 or outside it to close
struct CelebrateView: View {
    let party: Party
    let settings: Settings
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown = false
    @State private var medal = false
    @State private var tick: CGFloat = 0
    @State private var ring = false
    @State private var brush: CGFloat = 0
    @State private var burst: Date? = nil
    @State private var leaving = false

    var body: some View {
        let line = Cheer.line(day: party.day, streak: party.streak)
        ZStack {
            Color.black.opacity(shown ? 0.55 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { leave() }
            if let b = burst { Confetti(start: b).ignoresSafeArea().allowsHitTesting(false) }
            card(line.text, line.from)
                .scaleEffect(shown ? 1 : (calm ? 1 : 0.7))
                .offset(y: shown || calm ? 0 : 60)
                .opacity(shown ? 1 : 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onAppear(perform: play)
    }

    private func card(_ text: String, _ from: String) -> some View {
        VStack(spacing: 0) {
            Text(party.day == Day.today ? T("今天背完了", "All done today")
                                        : T("\(Day.label(party.day))背完了", "Done on \(Day.label(party.day))"))
                .font(.system(size: 17 * ZOOM, weight: .semibold))
                .foregroundStyle(Theme.sub)
                .padding(.top, 62)
            Text(text)
                .font(.system(size: 23 * ZOOM, weight: .bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .lineSpacing(7)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
            if !from.isEmpty {
                Text(from).font(.subheadline).foregroundStyle(Theme.sub).padding(.top, 8)
            }
            BrushStroke()
                .fill(Theme.brush)
                .frame(width: 120, height: 13)
                .modifier(Wipe(p: brush, w: 120))
                .padding(.top, 16)
            HStack(spacing: 0) {
                stat(party.streak, T("连续打卡", "Day streak"))
                stat(party.rev, T("复习", "Reviewed"))
                stat(party.new, T("新学", "New"))
            }
            .padding(.top, 20)
            Button { leave() } label: { Text(T("收下", "Nice")).frame(maxWidth: .infinity) }
                .buttonStyle(PrimaryButton())
                .keyboardShortcut(.defaultAction)
                .padding(.top, 24)
        }
        .padding(.horizontal, 26)
        .padding(.bottom, 24)
        .frame(width: MAC ? 380 : 324)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(alignment: .top) { seal.offset(y: -46) }
    }

    /// The gold seal on the top edge of the card, with a tick drawn stroke by stroke
    private var seal: some View {
        ZStack {
            Circle()
                .stroke(Theme.gold, lineWidth: 3)
                .scaleEffect(ring ? 1.75 : 1)
                .opacity(ring ? 0 : 0.8)
            Circle().fill(Color(UIColor(hex: 0xF0B93A)))
            Circle().stroke(Theme.card, lineWidth: 6)
            Tick()
                .trim(from: 0, to: tick)
                .stroke(Color(UIColor(hex: 0x1E2D6B)), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                .frame(width: 42, height: 32)
        }
        .frame(width: 92, height: 92)
        .scaleEffect(medal || calm ? 1 : 0.2)
        .opacity(medal || calm ? 1 : 0)
        .accessibilityHidden(true)
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)").font(Theme.num(26)).monospacedDigit().foregroundStyle(Theme.hl)
            Text(label).font(.footnote).foregroundStyle(Theme.sub)
        }
        .frame(maxWidth: .infinity)
    }

    private func play() {
        Feedback.party(settings)
        guard !calm else {
            withAnimation(.easeOut(duration: 0.2)) { shown = true }
            tick = 1
            brush = 1
            return
        }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.7)) { shown = true }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.55).delay(0.16)) { medal = true }
        withAnimation(.easeOut(duration: 0.3).delay(0.34)) { tick = 1 }
        withAnimation(.easeOut(duration: 0.7).delay(0.42)) { ring = true }
        withAnimation(.easeInOut(duration: 0.5).delay(0.55)) { brush = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { burst = Date() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34 + Confetti.life) { burst = nil }
    }

    private func leave() {
        guard !leaving else { return }
        leaving = true
        withAnimation(.easeIn(duration: 0.18)) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: close)
    }
}

private struct Tick: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.52))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}

/// Confetti: little brush strokes shot up from both sides that flutter down
struct Confetti: View {
    static let life = 3.8
    let start: Date
    @State private var bits = Bit.make()

    struct Bit {
        let left: Bool
        let angle, speed, fall, spin, phase, sway, w, h, delay: Double
        let color: Int

        static func make() -> [Bit] {
            (0..<130).map { i in
                Bit(left: i % 2 == 0,
                    angle: .random(in: 48...84) * .pi / 180,
                    speed: .random(in: 0.75...1.75),
                    fall: .random(in: 170...300),
                    spin: .random(in: 3...9),
                    phase: .random(in: 0...6.28),
                    sway: .random(in: 10...34),
                    w: .random(in: 15...28),
                    h: .random(in: 7...11),
                    delay: .random(in: 0...0.28),
                    color: Int.random(in: 0...4))
            }
        }
    }

    private static let colors: [Color] = [0xF0B93A, 0xF7D88A, 0xFFFFFF, 0x7F96F2, 0xE3A21A].map { Color(UIColor(hex: $0)) }

    var body: some View {
        TimelineView(.animation) { tl in
            Canvas { ctx, size in
                let now = tl.date.timeIntervalSince(start)
                let k = 2.0         // air drag: fast at first, then slows quickly
                let wide = max(0.9, min(1.7, Double(size.width / max(size.height, 1))))     // wider windows shoot further
                for b in bits {
                    let t = now - b.delay
                    guard t > 0 else { continue }
                    let e = (1 - exp(-k * t)) / k
                    let v = b.speed * Double(size.height)
                    let drift = sin(t * 2.4 + b.phase) * b.sway * min(1, t)
                    let dx = cos(b.angle) * v * e * wide + drift
                    let x = b.left ? dx - 12 : Double(size.width) + 12 - dx
                    let y = Double(size.height) * 0.78 - sin(b.angle) * v * e + b.fall * (t - e)
                    guard y < Double(size.height) + 30 else { continue }
                    var c = ctx
                    c.opacity = max(0, min(1, (Confetti.life - 0.1 - now) / 0.7))
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(b.phase + t * b.spin * 0.4 * (b.left ? 1 : -1)))
                    c.scaleBy(x: 1, y: cos(t * b.spin + b.phase))      // flips over
                    c.fill(BrushStroke().path(in: CGRect(x: -b.w / 2, y: -b.h / 2, width: b.w, height: b.h)), with: .color(Confetti.colors[b.color]))
                }
            }
        }
    }
}
