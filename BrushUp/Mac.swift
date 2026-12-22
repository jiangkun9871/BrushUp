import SwiftUI
import UIKit

// Parts specific to the Mac version (Mac Catalyst): sidebar, keyboard, window. All other pages share their code with the phone.

private struct RootPageKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Pages opened straight from the sidebar: no back arrow, large left-aligned title
    var rootPage: Bool {
        get { self[RootPageKey.self] }
        set { self[RootPageKey.self] = newValue }
    }
}

/// Pages in the sidebar. 0…3 match the phone's bottom bar; on the phone the rest are reached from the home page
enum Side {
    static let hard = 5, similar = 6, check = 7
    struct Item: Identifiable {
        let tab: Int
        let name: String
        let icon: String
        var id: Int { tab }
    }
    static var items: [Item] {
        [Item(tab: 0, name: T("首页", "Home"), icon: "house"),
         Item(tab: hard, name: T("难词本", "Hard words"), icon: "flame"),
         Item(tab: similar, name: T("辨析本", "Compare words"), icon: "arrow.left.arrow.right"),
         Item(tab: 2, name: T("词库", "Words"), icon: "books.vertical"),
         Item(tab: 1, name: T("统计", "Stats"), icon: "chart.bar"),
         Item(tab: check, name: T("打卡", "Check-in"), icon: "calendar"),
         Item(tab: 3, name: T("设置", "Settings"), icon: "gearshape")]
    }
}

/// An entry on the home page: pushes a page on the phone, switches to the matching sidebar item on the Mac
struct Door<D: View, L: View>: View {
    let tab: Int
    @ViewBuilder let dest: () -> D
    @ViewBuilder let label: () -> L
    @EnvironmentObject private var nav: Nav

    var body: some View {
        if MAC {
            Button { nav.tab = tab } label: { label() }.buttonStyle(.plain)
        } else {
            NavigationLink { dest() } label: { label() }.buttonStyle(.plain)
        }
    }
}

/// Sidebar on the left, current page on the right
struct MacShell: View {
    @EnvironmentObject var nav: Nav

    var body: some View {
        HStack(spacing: 0) {
            MacSidebar().frame(width: 248)
            Rectangle().fill(Theme.line).frame(width: 1).ignoresSafeArea()
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.paper.ignoresSafeArea())
                .environment(\.rootPage, true)
        }
        .background(Theme.paper.ignoresSafeArea())
    }

    @ViewBuilder private var page: some View {
        switch nav.tab {
        case 1: StatsView()
        case 2: WordsView()
        case 3: SettingsView()
        case Side.hard: NavigationStack { HardWordsView() }
        case Side.similar: NavigationStack { SimilarBookView() }
        case Side.check: NavigationStack { CheckInView() }
        default: HomeView()
        }
    }
}

struct MacSidebar: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    @EnvironmentObject var nav: Nav
    @ObservedObject private var center = BackupCenter.shared
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Just the name, as on the phone's home page
            Group {
                if Lang.en {
                    Image("WordmarkEN").renderingMode(.original).resizable().scaledToFit().frame(height: 35)
                        .accessibilityLabel("BrushUp")
                } else {
                    Image("Wordmark").renderingMode(.original).resizable().scaledToFit().frame(height: 32)
                        .accessibilityLabel("刷百遍")
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 22)
            .padding(.bottom, 26)

            ForEach(Side.items) { it in row(it) }

            Spacer(minLength: 20)

            Button { choosing = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "book.closed").font(.footnote)
                    Text(store.bookName).font(.subheadline.weight(.medium)).lineLimit(1)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.semibold))
                }
                .foregroundStyle(Theme.sub)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .popover(isPresented: $choosing) {
                PickSheet(title: T("换词书", "Switch word book"),
                          items: store.shelf.books.map { (store.displayName($0), $0.id) },
                          picked: store.shelf.active) { store.switchBook($0) }
                    .frame(width: 320, height: CGFloat(store.shelf.books.count) * 52 + 90)
            }

            Button { nav.tab = 3 } label: {
                HStack(spacing: 8) {
                    Circle().fill(syncOn ? Theme.gold : Theme.red).frame(width: 7, height: 7)
                    Text(syncText).font(.footnote).lineLimit(2).multilineTextAlignment(.leading).monospacedDigit()
                }
                .foregroundStyle(Theme.sub)
                .padding(.horizontal, 14)
                .padding(.bottom, 20)
                .padding(.top, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.side.ignoresSafeArea())
    }

    private var syncOn: Bool { center.place != nil && center.error == nil }
    private var syncText: String {
        guard center.place != nil else { return T("还没和手机同步，点这里打开", "Not syncing with your phone. Click to turn on.") }
        if center.error != nil { return T("上次同步没成功，点这里看看", "The last sync failed. Click to check.") }
        guard let p = center.peers.last else { return T("在等手机的数据", "Waiting for your phone") }
        // Show only the time for today, so it fits on one line
        let d = Date(timeIntervalSince1970: p.at)
        let when = Calendar.current.isDateInToday(d)
            ? String(format: "%02d:%02d", Calendar.current.component(.hour, from: d), Calendar.current.component(.minute, from: d))
            : center.text(p.at)
        return T("手机数据到 \(when)", "Phone data as of \(when)")
    }

    private func row(_ it: Side.Item) -> some View {
        let on = nav.tab == it.tab
        return Button {
            if it.tab == 2 { nav.words = [] }
            nav.tab = it.tab
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on && it.tab != Side.similar && it.tab != Side.check ? it.icon + ".fill" : it.icon)
                    .font(.system(size: 17, weight: .medium))
                    .frame(width: 24)
                Text(it.name).font(.system(size: 17, weight: on ? .semibold : .regular))
                Spacer(minLength: 0)
            }
            .foregroundStyle(on ? Theme.onPrimary : Theme.ink)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(on ? Theme.primary : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(StillButton())
        .accessibilityAddTraits(on ? .isSelected : [])
        .padding(.bottom, 3)
    }
}

/// Keyboard input for the study page. More reliable than SwiftUI shortcuts: scroll views can't steal arrows and space
struct KeyCatcher: UIViewRepresentable {
    enum Key: Equatable { case right, left, space, enter, esc, r, x, tab, delete, char(Character) }
    var typing = false          // letter keys all type while spelling
    let hit: (Key) -> Void

    func makeUIView(context: Context) -> Catcher {
        let v = Catcher()
        v.hit = hit
        v.typing = typing
        return v
    }
    func updateUIView(_ v: Catcher, context: Context) {
        v.hit = hit
        v.typing = typing
        v.grab()
    }

    final class Catcher: UIView {
        var hit: (Key) -> Void = { _ in }
        var typing = false
        override var canBecomeFirstResponder: Bool { true }

        func grab() {
            guard window != nil, !isFirstResponder else { return }
            DispatchQueue.main.async { [weak self] in _ = self?.becomeFirstResponder() }
        }
        override func didMoveToWindow() {
            super.didMoveToWindow()
            grab()
        }

        private static let table: [(String, Key)] = [
            (UIKeyCommand.inputRightArrow, .right), (UIKeyCommand.inputLeftArrow, .left), (" ", .space),
            ("\r", .enter), (UIKeyCommand.inputEscape, .esc), ("r", .r), ("x", .x), ("\t", .tab),
        ]
        /// Letters and backspace are read straight from the key press, bypassing the input method, so spelling works with a Chinese input method on
        override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
            var rest = presses
            if typing {
                for p in presses {
                    guard let key = p.key, key.modifierFlags.isDisjoint(with: [.command, .control, .alternate]) else { continue }
                    if key.keyCode == .keyboardDeleteOrBackspace {
                        hit(.delete)
                        rest.remove(p)
                    } else if key.charactersIgnoringModifiers.count == 1,        // Esc and the arrows arrive as long names here and must not be taken for letters
                              let c = key.charactersIgnoringModifiers.first, c.isASCII, c.isLetter || c.isNumber {
                        hit(.char(c))
                        rest.remove(p)
                    }
                }
            }
            if !rest.isEmpty { super.pressesBegan(rest, with: event) }
        }
        override var keyCommands: [UIKeyCommand]? {
            Catcher.table.filter { !typing || ($0.1 != .r && $0.1 != .x) }.map { t in
                let c = UIKeyCommand(input: t.0, modifierFlags: [], action: #selector(fire(_:)))
                c.wantsPriorityOverSystemBehavior = true
                return c
            }
        }
        @objc private func fire(_ c: UIKeyCommand) {
            if let k = Catcher.table.first(where: { $0.0 == c.input })?.1 { hit(k) }
        }
    }
}

/// Key hint: the key name in a small box
struct KeyCap: View {
    let text: String
    var on = Theme.sub
    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(on)
            .padding(.horizontal, 8)
            .frame(minWidth: 28, minHeight: 24)
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(on.opacity(0.5), lineWidth: 1))
    }
}

/// The window: minimum size, size on first launch, no text in the title bar
enum MacWindow {
    static func setup() {
        #if targetEnvironment(macCatalyst)
        for case let s as UIWindowScene in UIApplication.shared.connectedScenes {
            s.sizeRestrictions?.minimumSize = CGSize(width: 1080, height: 700)
            s.titlebar?.titleVisibility = .hidden
            s.titlebar?.toolbar = nil
            if !UserDefaults.standard.bool(forKey: "macSized") {
                UserDefaults.standard.set(true, forKey: "macSized")
                s.requestGeometryUpdate(.Mac(systemFrame: CGRect(x: 160, y: 120, width: 1280, height: 840)))
            }
        }
        #endif
    }
}
