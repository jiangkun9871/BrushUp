import SwiftUI

/// Study card. Front: swipe left for Know, tap for Don't know. Back: swipe left for the next word; if it was marked Know but was wrong, tap to mark it wrong
struct StudyView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var s: SessionModel
    /// How far the finger has moved sideways; the card follows it
    @State private var dragX: CGFloat = 0
    /// Whether the drag has passed the threshold (letting go takes effect), so it vibrates only once
    @State private var armed = false
    /// The card is sliding out or in; new drags are ignored meanwhile
    @State private var flying = false
    /// Direction of the card change: -1 forward (old card leaves left, new one follows from the right), 1 back (the reverse)
    @State private var pushDir: CGFloat = -1
    /// How far the drag is between front and back (-1…1): left gradually reveals the answer, right (only when returning to the front) hides it
    @State private var revealDelta: CGFloat = 0
    /// The answer rises from below (Don't know); otherwise it slides in from the right (Know, in the direction of the swipe)
    @State private var fromBelow = false
    /// The celebration card when everything for the day is done
    @State private var party: Party? = nil
    /// How far the spelling page has been typed
    @StateObject private var speller = Speller()
    /// A line of explanation that appears at the bottom when spelling is switched on or off
    @State private var tip: String? = nil
    /// The word turns red briefly on Don't know
    @State private var flashRed = false
    /// Reduce Motion is on: cards fade into each other instead of sliding, and nothing tilts or bounces
    @Environment(\.accessibilityReduceMotion) private var calm
    /// Card change animation: old and new cards move together with no gap between them.
    /// It carries on from the finger's speed at release (it used to pause and then ease in, which felt like a hitch) and slows near the end; still 0.4 seconds in all
    private let push = Animation.timingCurve(0.25, 0.45, 0.3, 1, duration: 0.4)
    private let trigger: CGFloat = 60
    private var turn: AnyTransition {
        calm ? .opacity : .asymmetric(insertion: .move(edge: pushDir < 0 ? .trailing : .leading),
                                      removal: .move(edge: pushDir < 0 ? .leading : .trailing))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: MAC ? 10 : 12) {
                Button { s.close() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15 * ZOOM, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .frame(width: dot, height: dot)
                        .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                if MAC, !s.finished, s.cur != nil {
                    spellSwitch
                    if s.kind != .new, !s.spelling { earSwitch }
                }
                if let sr = s.spell {
                    InkProgress(value: Double(sr.done), total: Double(max(sr.total, 1)))
                } else {
                    InkProgress(value: Double(s.doneCount), total: Double(max(s.total, 1)))
                }
                Text(countText)
                    .font(.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .fixedSize()
                if !MAC, !s.finished, let k = s.cur {
                    moreMenu(k)
                } else if !s.finished, !s.spelling, let k = s.cur {
                    let hard = store.isHard(k)
                    Button { store.setHard(k, !hard) } label: {
                        Image(systemName: hard ? "flame.fill" : "flame")
                            .font(.system(size: 15 * ZOOM, weight: .semibold))
                            .foregroundStyle(hard ? Theme.hard : Theme.sub)
                            .frame(width: 36, height: 36)
                            .overlay(Circle().stroke(hard ? Theme.hard.opacity(0.5) : Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(hard ? T("移出难词本", "Remove from hard words") : T("加入难词本", "Add to hard words"))
                    Button { go(-1) { s.kill() } } label: {
                        Label(T("划掉", "Cross off"), systemImage: "strikethrough")
                            .font(.footnote.weight(.semibold))
                            .labelStyle(TightLabel())
                            .fixedSize()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.sub)
                    .accessibilityHint(T("这个词太熟了，以后不背", "I know this word well; stop studying it"))
                }
            }
            .padding(.top, MAC ? 18 : 8)
            .padding(.horizontal, MAC ? 20 : 0)

            if s.finished {
                Spacer(minLength: 12)
                finishedView
                    .frame(maxWidth: MAC ? 520 : .infinity)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 12)
            } else if let k = s.cur, store.byKey[k] != nil {
                // The word sits in the upper part of the screen; the back can scroll when there is a lot on it
                // How open the card is: 0 front, 1 back (in between while dragging)
                let rp = max(0, min(1, (s.phase == .back ? 1 : 0) + revealDelta))
                // The card sits in a fixed frame: during a change, old and new overlap in the same place and move together.
                // It used to sit directly in the vertical stack, so for those 0.4 seconds the cards were stacked: the new one appeared mid-screen
                // and jumped up once the old one had gone, which looked like a hitch
                ZStack(alignment: .top) {
                    if let sr = s.spell, let sk = sr.cur {
                        SpellCard(sp: speller, k: sk, step: sr.step)
                            .frame(maxWidth: MAC ? 760 : .infinity)
                            .frame(maxWidth: .infinity)
                            .offset(x: dragX)
                            .opacity(1 - min(0.5, Double(abs(dragX)) / 400))
                            .id(SpellCard.id(sk, sr.step))
                            .transition(turn)
                    } else {
                    ScrollView {
                        CardFace(k: k, rp: rp, flashRed: flashRed, fromBelow: fromBelow, veil: s.veiled)
                            .equatable()
                            .frame(maxWidth: MAC ? 760 : .infinity)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 16)
                    }
                    .scrollIndicators(.hidden)      // or the bar slides along with the card
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDisabled(s.phase == .front)
                    .rotationEffect(.degrees(calm ? 0 : Double(max(-3, min(3, dragX / 150)))), anchor: .bottom)
                    .contentShape(Rectangle())
                    // Tapping the card (blank areas included): front = Don't know, flip to see the answer;
                    // back = "I was wrong" (only after Know on the front), tap again to undo. The speaker button still only plays the word
                    .onTapGesture { tapCard() }
                    .offset(x: dragX)
                    .opacity(1 - min(0.5, Double(abs(dragX)) / 400))
                    // Front and back of the same word are one card (it opens in place); only a new word changes the card, like turning a page: the old one moves out and the new one follows from the other side
                    .id(k)
                    .transition(turn)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                Spacer()
                Text(T("没有要背的词", "Nothing to study")).foregroundStyle(Theme.sub)
                Spacer()
            }
            if let t = tip {
                Text(t)
                    .font(.subheadline)
                    .foregroundStyle(Theme.paper)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(Theme.ink, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
            if let w = s.undoWord {
                HStack(spacing: 14) {
                    Text(T("已划掉 \(w)", "Crossed off \(w)")).lineLimit(1)
                    Spacer(minLength: 8)
                    Button { go(1) { s.undoKill() } } label: {
                        Text(T("撤销", "Undo")).bold().underline()
                    }
                    .buttonStyle(.plain)
                }
                .font(.subheadline)
                .foregroundStyle(Theme.paper)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.ink, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.bottom, 10)
                .transition(calm ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
            actions
        }
        .padding(.horizontal, 16)
        .background(Theme.paper.ignoresSafeArea())
        .contentShape(Rectangle())
        // Swipe right: one step back (back → hide the answer; front → back of the previous word). Swipe left: front = Know (flip to check), back = Next
        .simultaneousGesture(
            DragGesture(minimumDistance: 8)
                .onChanged { v in
                    guard !flying, !speller.onPad else { return }
                    let dx = v.translation.width, dy = v.translation.height
                    guard abs(dx) > abs(dy) else { return }
                    if !s.finished {
                        // Revealing or hiding the answer: the card stays put and the answer follows the finger; changing words: the card moves with the finger
                        if isReveal(dx) {
                            if dx < 0 { fromBelow = false }
                            revealDelta = dx < 0 ? min(1, -dx / 220) : -min(1, dx / 220)
                            dragX = 0
                        } else {
                            dragX = calm ? dx * 0.15 : dx
                            revealDelta = 0
                        }
                    }
                    // A light tap when the drag passes the threshold, meaning that letting go takes effect
                    let over = abs(dx) > trigger
                    if over != armed {
                        armed = over
                        if over { Feedback.armed(store.data.settings) }
                    }
                }
                .onEnded { v in
                    guard !flying, !speller.onPad else { return }
                    let dx = v.translation.width, dy = v.translation.height
                    let vx = v.velocity.width
                    let flick = abs(vx) > 500 && abs(dx) > 20
                    let fire = abs(dx) > abs(dy) && (abs(dx) > trigger || flick)
                    armed = false
                    guard fire else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            dragX = 0
                            revealDelta = 0
                        }
                        return
                    }
                    if dx < 0 { stepForward() } else { stepBack() }
                }
        )
        .background { if MAC { KeyCatcher(typing: s.spelling) { key($0) } } }
        .overlay {
            if let p = party { CelebrateView(party: p, settings: store.data.settings) { party = nil } }
        }
        .onChange(of: s.checked) { _, on in party = on ? store.party() : nil }
        .onChange(of: s.spelling) { _, on in
            if on {
                show(T("刚过关的 \(s.spell?.total ?? 0) 个，拼一遍", s.spell?.total == 1 ? "Spell the word you just passed" : "Spell the \(s.spell?.total ?? 0) words you just passed"))
            } else if s.spellReport.tried > 0 {
                let r = s.spellReport
                show(r.right == r.tried ? T("\(r.tried) 个全拼对了", "All \(r.tried) spelled right")
                                        : T("拼对 \(r.right) 个，拼错的 \(r.tried - r.right) 个改天再考", "\(r.right) right. The other \(r.tried - r.right) will come back another day"))
            }
        }
        .onAppear { Feedback.prepare() }
        .accessibilityAction(named: T("退一步", "Step back")) { _ = s.goBack() }
        .accessibilityAction(named: T("认识 / 下一个", "Know / Next")) { _ = s.forward() }
        .accessibilityAction(named: s.veiled ? T("看单词", "Show the word") : T("不认识", "Don't know")) { if s.phase == .front { tapCard() } }
        .accessibilityAction(named: T("记错了", "Wrong")) { if s.phase == .back { markWrong() } }
        .animation(.easeOut(duration: 0.2), value: s.undoWord)
    }

    /// Swipe left or right arrow: front = Know, back = Next
    private func stepForward() {
        guard !flying else { return }
        guard s.canForward else { return bounce() }
        if s.spelling {
            // arrived automatically after spelling it right, or skipped
            let skip = speller.state != .right
            go(-1) {
                s.moveSpell(skip: skip)
                Feedback.swipe(store.data.settings, ok: true)
            }
            return
        }
        if s.phase == .front {
            // Swipe left on the front = Know: the answer continues to open (one movement)
            fromBelow = false
            reveal { _ = s.forward() }
        } else {
            // Swipe left on the back = Next: change the card
            go(-1) {
                _ = s.forward()
                Feedback.swipe(store.data.settings, ok: true)
            }
        }
    }

    /// Swipe right or left arrow: one step back
    private func stepBack() {
        guard !flying else { return }
        guard s.canGoBack else { return bounce() }
        if s.backIsFlip {
            // Only returning to the front: hide the answer
            reveal {
                _ = s.goBack()
                Feedback.swipe(store.data.settings, ok: true)
            }
        } else {
            // Returning to the previous word: change the card in reverse
            go(1) {
                _ = s.goBack()
                Feedback.swipe(store.data.settings, ok: true)
            }
        }
    }

    /// Mac keyboard: → Know / Next, ← back one step, Space Don't know / I was wrong, R pronounce, X cross off, Esc close
    private func key(_ k: KeyCatcher.Key) {
        if party != nil {
            if k == .enter || k == .esc || k == .space { party = nil }
            return
        }
        if s.spelling {
            switch k {
            case .char(let c): put(c)
            case .delete: speller.delete()
            case .tab: peek()
            case .space: say()
            case .right: stepForward()
            case .left: stepBack()
            case .esc: s.close()
            default: break
            }
            return
        }
        switch k {
        case .tab: if s.byEar { s.saySentence() }
        case .delete, .char: break
        case .right, .enter:
            if s.finished { if k == .enter { s.close() } } else { stepForward() }
        case .left: stepBack()
        case .space:
            guard !s.finished, s.cur != nil else { return }
            if s.phase == .front || s.pick == .yes { tapCard() } else { stepForward() }
        case .r:
            say()
        case .x:
            if !s.finished, s.cur != nil { go(-1) { s.kill() } }
        case .esc: s.close()
        }
    }

    /// Tapping the card (Space on the Mac): in listening mode it first reveals the word; front = Don't know; back = I was wrong
    private func tapCard() {
        if s.phase == .back { return markWrong() }
        guard s.veiled else { return dontKnow() }
        withAnimation(.easeOut(duration: 0.25)) { s.peek() }
    }

    private func say() {
        if let k = s.cur, let w = store.byKey[k]?.w { Speaker.shared.speak(w, accent: store.data.settings.accent) }
    }

    /// A letter typed on the spelling page: check once complete. If right, sweep a gold stroke, pause, and move on by itself
    private func put(_ c: Character) {
        guard let r = s.spell, let k = r.cur, speller.key == SpellCard.id(k, r.step) else { return }
        let clean = speller.clean
        switch speller.put(c) {
        case .none: Feedback.tap(store.data.settings)
        case .other:            // another word with the same meaning: not a mistake; say the word asked for again
            Feedback.answer(.fuzzy, store.data.settings)
            if store.data.settings.auto { say() }
        case .wrong:
            s.judgeSpell(false)
            Feedback.answer(.no, store.data.settings)
        case .right:
            if clean { s.judgeSpell(true) }
            Feedback.answer(.yes, store.data.settings)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                if s.spell?.step == r.step, s.spelling, speller.state == .right { stepForward() }
            }
        }
    }

    /// Showing the answer counts as not spelled
    private func peek() {
        guard s.spelling, speller.state != .right else { return }
        speller.peek()
        s.judgeSpell(false)
    }

    private var countText: String {
        if s.finished { return T("完成", "Done") }
        if let r = s.spell {
            let n = min(r.done + 1, r.total)
            return T("拼写 \(n)/\(r.total)", "Spell \(n)/\(r.total)")
        }
        return T("还剩 \(s.left)", "\(s.left) left")
    }

    /// Phone: one button for everything that isn't needed on every card, so the progress bar has room. First what applies to this word, then to the whole session.
    /// A dot on it means spelling or listening is on
    private func moreMenu(_ k: String) -> some View {
        let hard = store.isHard(k), on = s.spellOn || (s.kind != .new && s.earOn)
        return Menu {
            if !s.spelling {
                Section(T("这个词", "This word")) {
                    Button { store.setHard(k, !hard) } label: {
                        Label(hard ? T("移出难词本", "Remove from hard words") : T("加入难词本", "Add to hard words"), systemImage: hard ? "flame.slash" : "flame")
                    }
                    Button { go(-1) { s.kill() } } label: {
                        Label(T("划掉，以后不背", "Cross off for good"), systemImage: "strikethrough")
                    }
                }
            }
            Section(T("背诵方式", "How to study")) {
                Toggle(isOn: Binding(get: { s.spellOn }, set: { _ in toggleSpell() })) { Label(T("拼写", "Spelling"), systemImage: "keyboard") }
                if s.kind != .new, !s.spelling {
                    Toggle(isOn: Binding(get: { s.earOn }, set: { _ in toggleEar() })) { Label(T("听音认词", "By ear"), systemImage: "ear") }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: dot, height: dot)
                .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                .overlay(alignment: .topTrailing) {
                    if on { Circle().fill(Theme.hl).frame(width: 9, height: 9) }
                }
                .contentShape(Circle())
        }
        .menuOrder(.fixed)
        .accessibilityLabel(T("更多", "More"))
    }

    /// Top left: spelling on or off. It applies to the whole session, so it sits next to Close; the flame and cross-off on the right apply to this word only
    private var spellSwitch: some View {
        let on = s.spellOn
        return roundSwitch("keyboard", on, T("拼写", "Spelling")) { toggleSpell() }
    }

    private func toggleSpell() {
        let on = s.spellOn
        if on, s.spelling { go(-1) { s.setSpell(false) } } else { s.setSpell(!on) }
        show(on ? T("拼写关了", "Spelling is off")
               : T("拼写开了：过关的词每 \(store.data.settings.spellGroup) 个一组拼一遍", "Spelling is on: every \(store.data.settings.spellGroup) words you pass"))
    }

    /// Next to it: listening mode on or off (not for new words)
    private var earSwitch: some View {
        let on = s.earOn
        return roundSwitch("ear", on, T("听音认词", "By ear")) { toggleEar() }
    }

    private func toggleEar() {
        let on = s.earOn
        withAnimation(.easeOut(duration: 0.25)) { s.setEar(!on) }
        show(on ? T("听音认词关了", "Listening is off") : T("听音认词开了：先听，听不出再看单词", "Listening is on: hear it first, then look"))
    }

    /// Size of the round buttons in the top row
    private let dot: CGFloat = 40

    private func roundSwitch(_ icon: String, _ on: Bool, _ name: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Image(systemName: icon)
                .font(.system(size: 15 * ZOOM, weight: .semibold))
                .foregroundStyle(on ? Theme.onPrimary : Theme.sub)
                .frame(width: dot, height: dot)
                .background(on ? Theme.primary : Color.clear, in: Circle())
                .overlay(Circle().stroke(on ? Color.clear : Theme.line, lineWidth: 1))
        }
        .buttonStyle(StillButton())
        .accessibilityLabel(name)
        .accessibilityValue(on ? T("开", "On") : T("关", "Off"))
    }

    private func show(_ t: String) {
        withAnimation(.easeOut(duration: 0.15)) { tip = t }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if tip == t { withAnimation(.easeOut(duration: 0.25)) { tip = nil } }
        }
    }

    /// Whether this drag reveals or hides the answer (same word, front ↔ back) or changes the word
    private func isReveal(_ dx: CGFloat) -> Bool {
        if s.finished || s.cur == nil || s.spelling { return false }
        if dx < 0 { return s.phase == .front }   // swipe left on the front = Know → reveal the answer
        return s.backIsFlip                       // swipe right on the back = hide the answer, back to the front
    }

    /// Changing words: the old card moves out while the new one follows from the other side, always 0.4 seconds
    private func go(_ dir: CGFloat, _ act: @escaping () -> Void) {
        guard !flying else { return }
        flying = true
        // Set the direction first and let the card draw one frame with it, then change the content on the next frame, so the old card leaves the right way
        pushDir = dir
        DispatchQueue.main.async {
            withAnimation(calm ? .easeOut(duration: 0.2) : push) {
                act()
                dragX = 0
                revealDelta = 0
            } completion: {
                flying = false
            }
        }
    }

    /// Reveal or hide the answer in place: the word glides up and shrinks while the answer fades in, continuing from where the drag left off.
    /// Know: the answer slides in from the right, quickly (0.3 s); Don't know: it rises from below, more slowly (0.45 s)
    private func reveal(fromBelow below: Bool = false, _ act: @escaping () -> Void) {
        guard !flying else { return }
        flying = true
        // Decide which side the answer comes from, draw one frame, then open (it is still transparent, so the change of side isn't visible)
        fromBelow = below
        DispatchQueue.main.async {
            withAnimation(calm ? .easeOut(duration: 0.2) : .spring(response: below ? 0.45 : 0.3, dampingFraction: 0.9)) {
                act()
                revealDelta = 0
                dragX = 0
            } completion: {
                flying = false
            }
        }
    }

    /// Tap = Don't know: the answer rises from below and the word turns red briefly
    private func dontKnow() {
        guard !flying else { return }
        flashRed = true
        reveal(fromBelow: true) { s.answer(.no) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            withAnimation(.easeOut(duration: 0.5)) { flashRed = false }
        }
    }

    /// Tap on the back = I was wrong: the line turns red and the word flashes red; tap again to go back to Know (the line returns to navy)
    private func markWrong() {
        guard !flying, s.phase == .back, s.pick == .yes else { return }
        let on = !s.wrong
        if on { flashRed = true }
        withAnimation(.easeOut(duration: 0.25)) { _ = s.toggleWrong() }
        if on {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.easeOut(duration: 0.5)) { flashRed = false }
            }
        }
    }

    /// Can't move (before the first word or after the last): a small nudge and bounce back
    private func bounce() {
        Feedback.swipe(store.data.settings, ok: false)
        withAnimation(calm ? .easeOut(duration: 0.2) : .spring(response: 0.3, dampingFraction: 0.55)) {
            dragX = 0
            revealDelta = 0
        }
    }

    @ViewBuilder var actions: some View {
        if s.finished {
            Button { s.close() } label: {
                Text(T("回首页", "Back to Home")).frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButton())
            .frame(maxWidth: MAC ? 420 : .infinity)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 36)
        } else if s.cur != nil, s.spelling {
            spellActions
        } else if s.cur != nil, MAC {
            macActions
        } else if s.cur != nil {
            if s.phase == .front {
                // No buttons on the front: swipe left = Know, tap = Don't know; swipe right returns to the back of the previous word
                HStack {
                    Label(s.veiled ? T("左滑 听出来了", "Swipe left: Got it") : T("左滑 认识", "Swipe left: Know"), systemImage: "arrow.left")
                    Spacer(minLength: 12)
                    Label(s.veiled ? T("点卡片 看单词", "Tap card: Show word") : T("点卡片 不认识", "Tap card: Don't know"), systemImage: "hand.tap")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.sub)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 74)
                .padding(.bottom, 36)
            } else {
                // No buttons on the back either: swipe left = Next; after Know on the front, tap = I was wrong (tap again to undo)
                HStack {
                    Label(T("左滑 下一个", "Swipe left: Next"), systemImage: "arrow.left")
                    if s.pick == .yes {
                        Spacer(minLength: 12)
                        Label(s.wrong ? T("点卡片 改回认识", "Tap card: I knew it") : (s.veiled ? T("点卡片 听错了", "Tap card: Misheard") : T("点卡片 记错了", "Tap card: Wrong")),
                              systemImage: "hand.tap")
                            .foregroundStyle(s.wrong ? Theme.red : Theme.sub)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.sub)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 74)
                .padding(.bottom, 36)
            }
        }
    }

    /// Bottom of the spelling page: Show answer and Skip, plus the letter keypad on the phone
    private var spellActions: some View {
        VStack(spacing: MAC ? 16 : 14) {
            HStack(spacing: MAC ? 14 : 10) {
                Button { peek() } label: {
                    HStack(spacing: 10) {
                        Text(T("看答案", "Show answer"))
                        if MAC { KeyCap(text: "Tab") }
                    }
                    .frame(maxWidth: .infinity)
                }
                Button { stepForward() } label: {
                    HStack(spacing: 10) {
                        Text(T("跳过", "Skip"))
                        if MAC { KeyCap(text: "→") }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(PadButton())
            if MAC {
                HStack(spacing: 22) {
                    hint(T("字母", "A–Z"), T("直接打", "Type"))
                    hint(T("空格", "Space"), T("发音", "Listen"))
                    hint("←", T("退一步", "Back"))
                    hint("Esc", T("先不背了", "Close"))
                }
            } else {
                KeyPad(sp: speller) { k in
                    switch k {
                    case .char(let c): put(c)
                    case .delete:
                        speller.delete()
                        Feedback.tap(store.data.settings)
                    case .say: say()
                    }
                }
                .frame(height: 194)
                .padding(.horizontal, -12)      // the keypad is wider than the text, almost edge to edge, so the keys are big enough
            }
        }
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, MAC ? 34 : 14)
        .transition(.opacity)
    }

    /// Mac: two large buttons, usable with the mouse or the keyboard
    private var macActions: some View {
        let front = s.phase == .front
        return VStack(spacing: 16) {
            HStack(spacing: 14) {
                if front || s.pick == .yes {
                    Button { key(.space) } label: {
                        HStack(spacing: 10) {
                            Text(front ? (s.veiled ? T("看单词", "Show word") : T("不认识", "Don't know"))
                                 : (s.wrong ? T("改回认识", "I knew it") : (s.veiled ? T("听错了", "Misheard") : T("记错了", "Wrong"))))
                            KeyCap(text: T("空格", "Space"), on: front || s.wrong ? Theme.sub : Theme.red)
                        }
                        .foregroundStyle(front || s.wrong ? Theme.ink : Theme.red)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(QuietButton())
                }
                Button { key(.right) } label: {
                    HStack(spacing: 10) {
                        Text(front ? (s.veiled ? T("听出来了", "Got it") : T("认识", "Know")) : T("下一个", "Next"))
                        KeyCap(text: "→", on: Theme.onPrimary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
            }
            HStack(spacing: 22) {
                hint("←", T("退一步", "Back"))
                hint("R", T("发音", "Listen"))
                hint("X", T("划掉", "Cross off"))
                hint("Esc", T("先不背了", "Close"))
            }
        }
        .frame(maxWidth: 620)
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .padding(.bottom, 34)
    }

    private func hint(_ k: String, _ t: String) -> some View {
        HStack(spacing: 7) {
            KeyCap(text: k)
            Text(t).font(.footnote).foregroundStyle(Theme.sub)
        }
    }

    @ViewBuilder var finishedView: some View {
        if s.focus { focusFinished } else if s.checked { CheckedInView(go: party == nil) } else { roundFinished }
    }

    var focusFinished: some View {
        let left = store.hardCount
        let almost = store.hardAlmost
        let todo = store.hardTodo
        var zh = "", en = ""
        if left == 0 {
            zh = "难词本清空了。"
            en = "No hard words left."
        } else {
            if todo > 0 {
                zh += "今天还有 \(todo) 个没练。"
                en += "\(todo) still to practise today. "
            }
            zh += "难词本一共 \(left) 个。一个词要在不同的 \(HARD_PASS) 天都第一眼认出来才移出，同一天刷多少遍都只算一天，所以总数要过几天才会往下掉。"
            en += "\(left) hard words in total. A word leaves after you know it at first sight on \(HARD_PASS) different days; extra practice on the same day only counts once, so the total drops over the next few days."
            if almost > 0 {
                zh += "\n其中 \(almost) 个已经过关 \(HARD_PASS - 1) 天，明天第一眼认出来就移出。"
                en += "\n\(almost) of them have \(HARD_PASS - 1) days done and leave if you know them at first sight tomorrow."
            }
        }
        return VStack(spacing: 18) {
            Text(left > 0 && todo == 0 ? T("今天的难词练完了 ✓", "Done for today ✓") : T("重点背完了", "Focus round done"))
                .font(Theme.title(32))
            HStack(spacing: 28) {
                stat(s.nRev, T("练了", "Practised"))
                stat(s.nFirst, T("第一眼认出", "Knew at once"))
                stat(s.nPass, T("移出难词本", "Graduated"))
            }
            Text(T(zh, en))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
            if let k = [SessionModel.Kind.review, .new].first(where: { s.going($0) }) {
                Button { s.resume(k) } label: {
                    Text(k == .new ? T("回去学新词 · 还剩 \(s.leftIn(k)) 个", "Back to new words · \(s.leftIn(k)) left")
                                   : T("回去接着复习 · 还剩 \(s.leftIn(k)) 个", "Back to reviews · \(s.leftIn(k)) left")).frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
                .padding(.horizontal, 24)
            }
            if left > 0 {
                Button(todo > 0 ? T("接着练今天剩下的 \(todo) 个", "Practise the \(todo) left today")
                                : T("再来一轮（额外练习）", "Another round (extra practice)")) { _ = s.startFocus() }
                    .buttonStyle(QuietButton(wide: true))
                    .padding(.horizontal, 24)
            }
        }
    }

    var roundFinished: some View {
        let t = Day.today
        let cap = store.data.settings.revMax
        let due = store.data.prog.values.filter { $0.count > 2 && $0[0] == St.learn && $0[2] == t + 1 }.count
        let tomorrow = cap > 0 ? min(cap, due + store.reviewHeld) : due
        let mins = max(1, Int(Date().timeIntervalSince(s.started) / 60))
        // After finishing one kind, offer the other straight away
        let other: SessionModel.Kind = s.kind == .new ? .review : .new
        let more = other == .new ? s.newCount : s.reviewCount
        return VStack(spacing: 18) {
            Text(s.kind == .new ? T("新词学完了", "New words done") : T("复习完了", "Reviews done")).font(Theme.title(32))
            HStack(spacing: 28) {
                if s.kind == .new { stat(s.nNew, T("新学", "New")) } else { stat(s.nRev, T("复习", "Reviewed")) }
                stat(mins, T("分钟", "Minutes"))
            }
            Text(T("明天要复习 \(tomorrow) 个词。", "\(tomorrow) words due tomorrow.")).font(.footnote).foregroundStyle(Theme.sub)
            if more > 0 {
                Button { s.go(other) } label: {
                    Text(other == .new ? T("接着学新词 · \(more) 个", "Learn new words · \(more)")
                                       : T("接着复习 · \(more) 个", "Go on to reviews · \(more)")).frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
                .padding(.horizontal, 24)
            }
            if s.focusLive {
                Button(T("接着重点背 · 还剩 \(s.focusLeft) 个", "Back to focus · \(s.focusLeft) left")) { s.resume(.focus) }
                    .buttonStyle(QuietButton(wide: true))
                    .padding(.horizontal, 24)
            }
            if store.newLeft == 0 && store.counts().neu > 0 && !s.going(.new) {
                Button(T("再学 10 个新词", "Learn 10 more new words")) { _ = s.start(.new, extra: 10) }
                    .buttonStyle(QuietButton(wide: true))
                    .padding(.horizontal, 24)
            }
        }
    }

    func stat(_ n: Int, _ l: String) -> some View {
        VStack(spacing: 2) {
            Text("\(n)").font(Theme.num(30)).monospacedDigit()
            Text(l).font(.footnote).foregroundStyle(Theme.sub)
        }
    }
}

/// Content of one card: rp = 0 front, 1 back, in between half open (following the finger).
/// A view of its own: while a card is being dragged only its outer position changes, so the text isn't laid out again on every frame
struct CardFace: View, Equatable {
    @EnvironmentObject var store: Store
    @EnvironmentObject var s: SessionModel
    let k: String
    let rp: CGFloat
    let flashRed: Bool
    let fromBelow: Bool
    /// Listening mode: the word is still hidden and the front has just one big speaker button
    var veil = false
    @Environment(\.accessibilityReduceMotion) private var calm

    static func == (a: CardFace, b: CardFace) -> Bool {
        a.veil == b.veil && a.k == b.k && a.rp == b.rp && a.flashRed == b.flashRed && a.fromBelow == b.fromBelow
    }

    @ViewBuilder var body: some View {
        if let it = store.byKey[k] { face(it) }
    }

    private func face(_ it: WordItem) -> some View {
        let p = store.data.prog[k]
        let ex = store.data.extras[k] ?? []
        let lv = (p?.first == St.learn) ? (p?[1] ?? 0) : 0
        let again = (s.need[k] ?? 0) > 0
        let isNew = p == nil || (p?[4] ?? 0) == 0
        let usIpa = ex.count > 4 ? ex[4] : ""
        let exIpa = (store.data.settings.accent == "us" && !usIpa.isEmpty) ? usIpa : (ex.first ?? "")
        let ipa = !it.p.isEmpty ? it.p : (exIpa.isEmpty ? "" : "/\(exIpa)/")
        let meaning = !it.m.isEmpty ? it.m : (ex.count > 3 ? ex[3] : "")
        let sentence = ex.count > 1 ? ex[1] : ""
        let sentenceZh = ex.count > 2 ? ex[2] : ""
        let fullMeanings = ex.count > 5 ? ex[5] : ""
        let back = rp > 0.5
        let frontExOn = store.data.settings.frontEx && !sentence.isEmpty

        return VStack(spacing: 16) {
            HStack(spacing: 10) {
                if s.relistening(k) {
                    SealTag(text: T("再听一次", "Again"), color: Theme.hard)
                } else if again {
                    SealTag(text: T("再认一次", "Again"), color: Theme.hard)
                } else if veil {
                    SealTag(text: T("听音", "By ear"), color: s.focus ? Theme.hard : Theme.hl)
                } else if s.focus {
                    SealTag(text: T("重点", "Focus"), color: Theme.hard)
                } else if isNew {
                    SealTag(text: T("新词", "New"), color: Theme.hmm)
                } else {
                    SealTag(text: T("复习", "Review"), color: Theme.hl)
                }
                if s.focus {
                    let lap = (p?.count ?? 0) >= 6 ? (p?[3] ?? 0) : 0
                    if lap > 0 {
                        Text(T("忘过 \(lap) 次", "Forgotten \(lap)×")).font(.caption).foregroundStyle(Theme.sub)
                    }
                } else if back || !store.isShuffle && !veil {
                    Text(store.chapterName(it.c)).font(.caption).foregroundStyle(Theme.sub)
                }
                LevelDots(lv: lv)
                if !MAC, !s.focus, store.isHard(k) {        // on the Mac the flame button in the top row shows it
                    Image(systemName: "flame.fill").font(.caption).foregroundStyle(Theme.hard).accessibilityLabel(T("难词", "Hard word"))
                }
            }
            VStack(spacing: 16) {
            // The word is always there: it shrinks smoothly on opening (size 56 → 42) and the spare space above and below closes with it
            Text(it.w)
                .font(Theme.word(56))
                .foregroundStyle(flashRed && s.bad ? Theme.red : Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.4)
                .scaleEffect(1 - 0.25 * rp)
                .padding(.vertical, -9 * rp)
            // Your choice: a line under the word spreading from the middle, navy for Know, red for Don't know
            Capsule()
                .fill(s.bad ? Theme.red : Theme.hl)
                .frame(width: (s.pick == nil ? 0 : rp) * 56, height: 3)
                .padding(.vertical, -9.5)   // takes no extra room: the gap between the word and its phonetic stays the same
                .accessibilityElement()
                .accessibilityLabel(s.wrong ? T("你标了记错了", "You marked Wrong")
                                    : (s.pick == .no ? T("你选了不认识", "You picked Don't know")
                                       : (s.pick == .yes ? T("你选了认识", "You picked Know") : "")))
                .accessibilityHidden(s.pick == nil)
            HStack(spacing: 10) {
                if !ipa.isEmpty {
                    Text(ipa).font(.system(size: 17 * ZOOM)).foregroundStyle(Theme.sub)
                }
                Button {
                    Speaker.shared.speak(it.w, accent: store.data.settings.accent)
                } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 16 * ZOOM))
                        .foregroundStyle(Theme.hl)
                        .frame(width: 42, height: 42)
                        .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
                NoteButton(store: store, k: k)
            }
            }
            .opacity(veil ? Double(rp) : 1)
            .allowsHitTesting(!veil || back)
            .accessibilityHidden(veil && !back)
            .overlay(alignment: .top) {
                if veil { EarButton(word: it.w, sentence: sentence).opacity(Double(max(0, 1 - rp * 2.5))).allowsHitTesting(!back) }
            }
            // The example on the front and the answer on the back share one place: on opening, one fades out while the other fades in from below.
            // The back is laid out in advance, so opening it needs no layout work and drops no frames
            ZStack(alignment: .top) {
                if frontExOn && !veil {
                    VStack(spacing: 16) {
                        Rectangle().fill(Theme.line).frame(width: 40, height: 1).padding(.vertical, 6)
                        Text(highlight(sentence, it.w, size: 19))
                            .font(Theme.ex(19))
                            .foregroundStyle(Theme.ink)
                            .lineSpacing(4)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .opacity(Double(max(0, 1 - rp * 2.5)))
                }
                VStack(spacing: 16) {
                if meaning.isEmpty && fullMeanings.isEmpty {
                    Text(T("（没有释义）", "(no meaning)")).foregroundStyle(Theme.sub)
                } else {
                    MeaningList(lines: fullMeanings, key: meaning, fromBook: !it.m.isEmpty, builtin: store.isBuiltin)
                        .equatable()
                }
                if !sentence.isEmpty {
                    VStack(spacing: 6) {
                        Text(highlight(sentence, it.w, size: 18)).font(Theme.ex(18)).foregroundStyle(Theme.ink)
                        if !sentenceZh.isEmpty {
                            Text(sentenceZh).font(Theme.zh(15)).foregroundStyle(Theme.sub)
                        }
                    }
                    .padding(.horizontal, 8)
                    .multilineTextAlignment(.center)
                }
                if let sec = s.slowSecs, !s.wrong {
                    Label(T("想了 \(sec) 秒，记一次反应慢", "Took \(sec)s, counted as slow"), systemImage: "timer")
                        .font(.footnote)
                        .foregroundStyle(Theme.hard)
                }
                if s.byEar, s.pick == .yes, s.peeked || s.wrong, !s.relistening(k) {
                    Label(s.peeked ? T("没听出来，过几张再听一次", "Missed by ear. You'll hear it again soon")
                                   : T("听错了，过几张再听一次", "Misheard. You'll hear it again soon"), systemImage: "ear")
                        .font(.footnote)
                        .foregroundStyle(s.wrong ? Theme.red : Theme.hard)
                }
                RelatedWords(k: k, word: it.w, fold: !MAC)
                }
                .opacity(Double(rp))
                // Know: slides in from the right; Don't know: rises from below
                .offset(x: fromBelow || calm ? 0 : (1 - rp) * 70, y: fromBelow && !calm ? (1 - rp) * 40 : 0)
                .allowsHitTesting(back)
                .accessibilityHidden(!back)
            }
        }
        .padding(.top, 84 - 56 * rp)
        .frame(maxWidth: .infinity)
    }
}

/// Front of a listening card: a big speaker button, tap to hear it again
struct EarButton: View {
    @EnvironmentObject var store: Store
    let word: String
    var sentence = ""

    var body: some View {
        VStack(spacing: 18) {
            Button {
                Speaker.shared.speak(word, accent: store.data.settings.accent)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 38 * ZOOM))
                    .foregroundStyle(Theme.onPrimary)
                    .frame(width: 116, height: 116)
                    .background(Theme.primary, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(StillButton())
            .accessibilityLabel(T("再听一遍", "Play again"))
            Text(T("听到的是哪个词，什么意思？", "Which word is it, and what does it mean?"))
                .font(.footnote)
                .foregroundStyle(Theme.sub)
            if !sentence.isEmpty {
                Button {
                    Speaker.shared.speak(sentence, accent: store.data.settings.accent)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "text.quote").font(.system(size: 14 * ZOOM, weight: .semibold))
                        Text(T("听例句", "Hear it in a sentence"))
                        if MAC { KeyCap(text: "Tab") }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
                    .contentShape(Capsule())
                }
                .buttonStyle(StillButton())
                .padding(.top, 8)
            }
        }
        .fixedSize()
    }
}

/// Bottom of the answer page: look-alikes and near-synonyms (all from this book). Tap a word to hear it; where there are usage notes, tap to see the difference
struct RelatedWords: View {
    @EnvironmentObject var store: Store
    @ObservedObject private var ex = Explainer.shared
    let k: String
    let word: String
    let tell: Bool          // with the explanation, if there is one
    @State private var open: Bool
    /// Folded to one line that says what is there, until tapped. Each new card starts folded
    @State private var folded: Bool
    @Environment(\.accessibilityReduceMotion) private var calm

    init(k: String, word: String, open: Bool = false, told: Bool = true, fold: Bool = false) {
        self.k = k
        self.word = word
        tell = told
        _open = State(initialValue: open)
        _folded = State(initialValue: fold)
    }

    var body: some View {
        let look = Similar.lookAlike(k, store: store)
        let near = Similar.nearMeaning(k, store: store).filter { o in !look.contains { $0.k == o.k } }      // process / progress: once is enough
        let disc = Similar.discrimination(k, store: store)
        let told = tell && ExplainBlock.has(k, store)
        if told || !look.isEmpty || !near.isEmpty || !disc.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Rectangle().fill(Theme.line).frame(height: 1)
                if folded {
                    unfold(told, look.count, near.count, !disc.isEmpty)
                } else {
                if told {
                    section(T("详解", "In detail")) { ExplainBlock(k: k) }
                }
                if !look.isEmpty {
                    section(T("形近、音近", "Look or sound alike")) {
                        ForEach(look) { o in row(o, mark: Similar.diff(word, o.w)) }
                    }
                }
                if !near.isEmpty || !disc.isEmpty {
                    section(T("意近词", "Similar meaning")) {
                        ForEach(near) { o in row(o, mark: []) }
                        if !disc.isEmpty { discView(disc) }
                    }
                }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 4)
        }
    }

    private func unfold(_ told: Bool, _ look: Int, _ near: Int, _ disc: Bool) -> some View {
        var parts: [String] = []
        if told { parts.append(T("详解", "In detail")) }
        if look > 0 { parts.append(T("形近、音近 \(look)", "Look-alikes \(look)")) }
        if near > 0 { parts.append(T("意近词 \(near)", "Similar \(near)")) } else if disc { parts.append(T("辨析", "How they differ")) }
        // A tap gesture, not a Button: the card moves with the finger, so a swipe that starts here would end on the button and press it
        return HStack(spacing: 6) {
                Text(parts.joined(separator: " · ")).monospacedDigit()
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.hl)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(calm ? nil : .easeOut(duration: 0.25)) { folded = false } }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint(T("展开", "Shows them"))
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.sub)
            content()
        }
    }

    /// One word: the word itself (letters that differ in red for look-alikes) + its Chinese meaning in the book; tap to hear it
    private func row(_ o: WordItem, mark: Set<Int>) -> some View {
        Button {
            Speaker.shared.speak(o.w, accent: store.data.settings.accent)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(styled(o.w, mark))
                    .font(.system(size: 18 * ZOOM, design: .serif))
                Text(store.shownMeaning(o))
                    .font(Theme.zh(14))
                    .foregroundStyle(Theme.sub)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(T("播放发音", "Plays the pronunciation"))
    }

    private func styled(_ w: String, _ red: Set<Int>) -> AttributedString {
        var out = AttributedString()
        for (i, c) in w.enumerated() {
            var a = AttributedString(String(c))
            a.foregroundColor = red.contains(i) ? Theme.red : Theme.ink
            out += a
        }
        return out
    }

    /// Usage notes: collapsed by default; open to see what each word stresses
    private func discView(_ d: [(tran: String, usages: [(item: WordItem, usage: String)])]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { open.toggle() } label: {
                HStack(spacing: 4) {
                    Image(systemName: open ? "chevron.down" : "chevron.right")
                    Text(T("辨析", "How they differ"))
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.hl)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if open {
                ForEach(Array(d.enumerated()), id: \.offset) { _, g in
                    VStack(alignment: .leading, spacing: 8) {
                        if !g.tran.isEmpty {
                            Text(T("都有「\(g.tran)」的意思", "All mean “\(g.tran)”"))
                                .font(Theme.zh(14))
                                .foregroundStyle(Theme.sub)
                        }
                        ForEach(Array(g.usages.enumerated()), id: \.offset) { _, u in
                            (Text(u.item.w).font(.system(size: 15 * ZOOM, weight: .semibold, design: .serif)).foregroundColor(Theme.ink)
                             + Text("  " + u.usage).font(Theme.zh(14)).foregroundColor(Theme.sub))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }
}

struct AnswerButton: View {
    let title: String
    let color: Color
    var fg: Color = Theme.onFill
    var width: CGFloat? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 21 * ZOOM, weight: .bold))
                .tracking(1)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 6)
                .foregroundStyle(fg)
                .frame(maxWidth: width ?? .infinity, minHeight: 74)
                .background(color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// All meanings: one part of speech per line, senses covered by the book in bold
struct MeaningList: View, Equatable {
    let lines: String   // dictionary meanings, each line "pos\tmeaning"; empty until fetched
    let key: String     // the book's meaning, or the dictionary's when the book has none
    var fromBook = true // whether key is the book's own meaning
    var builtin = true  // whether this is the built-in book

    var body: some View {
        let m = MeaningList.prepared(lines: lines, key: key, fromBook: fromBook, builtin: builtin)
        VStack(alignment: .leading, spacing: 10) {
            // Part of speech in its own column: wrapped meanings align with the line above instead of running under it
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 9) {
                ForEach(Array(m.rows.enumerated()), id: \.offset) { _, r in
                    if r.pos.isEmpty {
                        Text(r.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .gridCellColumns(2)
                    } else {
                        GridRow {
                            Text(r.pos)
                                .font(r.special ? .footnote.weight(.semibold) : Theme.ex(16).italic())
                                .foregroundStyle(r.special ? Theme.accent : Theme.sub)
                                .fixedSize()
                            Text(r.text).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .font(Theme.zh(17))
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            if m.bold && !lines.isEmpty {
                Text(T("加粗的是词书里的意思", "Bold: senses listed in your book"))
                    .font(.caption2)
                    .foregroundStyle(Theme.sub)
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 2)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    /// Laid-out meanings (one attributed text per line), computed once per word and cached so card changes don't repeat the work
    struct Row {
        let pos: String
        let special: Bool        // the extra 词书 line
        let text: AttributedString
    }
    private static var memo: [String: (rows: [Row], bold: Bool)] = [:]

    static func prepared(lines: String, key: String, fromBook: Bool, builtin: Bool) -> (rows: [Row], bold: Bool) {
        let id = "\(Lang.en ? 1 : 0)\(fromBook ? 1 : 0)\(builtin ? 1 : 0)\u{1}\(key)\u{1}\(lines)"
        if let hit = memo[id] { return hit }
        let toks = fromBook ? keyTokens(key) : []
        let styledRows = rows(lines: lines, key: key, toks: toks, label: "词书").map { styled($0, toks) }
        let r = (rows: styledRows, bold: !toks.isEmpty)
        if memo.count > 400 { memo.removeAll() }
        memo[id] = r
        return r
    }

    /// Dictionary meanings; senses in the book but missing from the dictionary go on an extra 词书 line. Uses the book's meaning until the dictionary arrives
    static func rows(lines: String, key: String, toks: [String], label: String = "词书") -> [String] {
        // Dictionary meanings are normalised too; lines about names, like "【名】（Forge）（美）福格（人名）", aren't senses and are removed
        var rows = lines.split(separator: "\n").map(String.init)
            .filter { !$0.contains("【名】") && !$0.contains("（人名）") && !$0.contains("(人名)") }
            .prefix(8)
            .map { r -> String in
                let p = r.components(separatedBy: "\t")
                return p.count > 1 ? p[0] + "\t" + Meaning.clean(p[1]) : Meaning.clean(r)
            }
        if rows.isEmpty { return Meaning.lines(key).map { $0.pos + "\t" + $0.text } }
        let segs: [String] = rows.flatMap { r in cut(r.components(separatedBy: "\t").last ?? r).map { norm($0.text) } }
        // The extra line keeps the book's wording, usage hints and notes in brackets included: [英] 食堂, （鱼、蛙等的）卵
        var seen = Set<String>()
        let missing = senses(key).filter { s in !segs.contains { isKey($0, [s.core]) } && seen.insert(s.core).inserted }
        if !missing.isEmpty { rows.append(label + "\t" + missing.map(\.text).joined(separator: "；")) }
        return rows
    }

    /// Split at semicolons and commas, but not inside brackets: （鱼、蛙等的）卵 and [the ~] 大西洋 are each one sense.
    /// end is the punctuation that follows; the last piece has none
    static func cut(_ s: String, _ marks: String = "；;，,") -> [(text: String, end: Character?)] {
        var out: [(text: String, end: Character?)] = []
        var cur = "", deep = 0
        for c in s {
            if "（([".contains(c) { deep += 1 }
            if "）)]".contains(c) { deep = max(0, deep - 1) }
            if deep == 0, marks.contains(c) {
                out.append((cur, c))
                cur = ""
            } else {
                cur.append(c)
            }
        }
        if !cur.isEmpty { out.append((cur, nil)) }
        return out
    }

    /// Each sense in the book's meaning: text is the original, core drops hints and bracketed notes for comparison with the dictionary
    static func senses(_ m: String) -> [(text: String, core: String)] {
        Meaning.lines(m).flatMap { l in cut(l.text, "；;，,、/") }
            .map { (text: $0.text.trimmingCharacters(in: .whitespaces), core: norm($0.text)) }
            .filter { s in s.core.contains { $0.unicodeScalars.allSatisfy { (0x4E00...0x9FFF).contains($0.value) } } }
    }

    /// Strips notes in round brackets, usage hints in square brackets and ellipses, scanning character by character rather than with a regex (it runs hundreds of times per card)
    static func norm(_ s: String) -> String {
        let chars = Array(s)
        var out = ""
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == "（" || c == "(" || c == "[" {
                var j = i + 1
                while j < chars.count, !(c == "[" ? chars[j] == "]" : chars[j] == "）" || chars[j] == ")") { j += 1 }
                if j < chars.count {
                    i = j + 1   // skip a whole "(…)"
                    continue
                }
            }
            out.append(c)
            i += 1
        }
        if out.contains("…") { out = out.replacingOccurrences(of: "……", with: "") }
        if out.contains("...") { out = out.replacingOccurrences(of: "...", with: "") }
        return out.trimmingCharacters(in: .whitespaces)
    }

    static func keyTokens(_ m: String) -> [String] { senses(m).map(\.core) }

    static func isKey(_ seg: String, _ toks: [String]) -> Bool {
        let a = norm(seg)
        guard !a.isEmpty else { return false }
        return toks.contains { t in
            t == a || (t.count >= 2 && a.count >= 2 && (a.contains(t) || t.contains(a)))
        }
    }

    static func styled(_ line: String, _ toks: [String]) -> Row {
        let parts = line.components(separatedBy: "\t")
        let pos = parts.count > 1 ? parts[0] : ""
        let tran = parts.count > 1 ? parts[1] : parts[0]
        var out = AttributedString()
        let special = pos == "词书"
        let shown = pos == "词书" ? T("词书", "Book") : pos
        for (seg, end) in cut(tran) {
            var a = AttributedString(seg)
            if toks.isEmpty {
                a.foregroundColor = Theme.ink
            } else if isKey(seg, toks) {
                a.font = Theme.zh(17, bold: true)
                a.foregroundColor = Theme.ink
            } else {
                a.foregroundColor = Theme.sub
            }
            out += a
            if let e = end {
                var dl = AttributedString(String(e))
                dl.foregroundColor = Theme.sub
                out += dl
            }
        }
        return Row(pos: shown, special: special, text: out)
    }
}

/// Show answer and Skip on the spelling page: thin outlines, shorter on the phone to leave room for the keypad
struct PadButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16 * ZOOM, weight: .semibold))
            .foregroundStyle(Theme.ink)
            .frame(height: MAC ? 56 : 46)
            .background(configuration.isPressed ? Theme.ink.opacity(0.06) : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1.5))
            .contentShape(Rectangle())
    }
}

/// Icon and text closer together (the system's Label leaves too much space to fit on the phone)
struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
            configuration.title
        }
    }
}
