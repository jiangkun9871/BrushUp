import SwiftUI

@main
struct BrushUpApp: App {
    @StateObject private var store: Store
    @StateObject private var session: SessionModel
    @StateObject private var nav: Nav
    @StateObject private var relay: Relay

    init() {
        Theme.setupAppearance()
        let s = Store()
        let ses = SessionModel(store: s)
        Explainer.shared.attach(s)
        _store = StateObject(wrappedValue: s)
        _session = StateObject(wrappedValue: ses)
        let n = Nav()
        _nav = StateObject(wrappedValue: n)
        _relay = StateObject(wrappedValue: Relay(store: s, session: ses))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(session)
                .environmentObject(relay)
                .environmentObject(nav)
                .tint(Theme.accent)
                .foregroundStyle(Theme.ink)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu(T("前往", "Go")) {
                ForEach(Array(Side.items.enumerated()), id: \.offset) { i, it in
                    Button(it.name) { nav.tab = it.tab }
                        .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
            }
        }
    }
}

/// Pages reachable from the word list: the chapter list, and sifting a chapter
enum WordsRoute: Hashable { case list, group }

final class Nav: ObservableObject {
    /// 0 Home, 1 Stats, 2 Words, 3 Settings
    @Published var tab = 0
    /// The opening screen is gone and the first page can come up
    @Published var opened = false
    @Published var words: [WordsRoute] = []
    /// The shelf page in Settings is open
    @Published var books = false
    /// "Celebrate again" tapped in the check-in calendar
    @Published var party: Party? = nil

    /// Go straight to sifting (at the chapter where it stopped last time)
    func openSift() {
        words = [.list, .group]
        tab = 2
    }

    /// Go straight to the shelf in Settings, where new books are imported
    func openBooks() {
        books = true
        tab = 3
    }
}

struct ContentView: View {
    @EnvironmentObject var relay: Relay
    var store: Store { relay.store }
    var session: SessionModel { relay.session }
    @EnvironmentObject var nav: Nav
    @Environment(\.scenePhase) private var scenePhase

    /// Opening animation: once per fresh launch
    @State private var splash = true
    /// When the app went to the background
    @State private var leftAt: Date? = nil

    var body: some View {
        ZStack {
            pages
            if let p = nav.party {
                CelebrateView(party: p, settings: store.data.settings) { nav.party = nil }.zIndex(1)
            }
            if splash {
                SplashView(warm: warm) {
                    withAnimation(.easeOut(duration: 0.28)) { splash = false }
                    nav.opened = true
                }
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
    }

    /// The opening screen holds still for half a second once the text is out; use that time to prepare the sounds and the voice
    private func warm() {
        Feedback.prepare()
        Speaker.shared.warm()
    }

    /// Check with the other devices once and merge anything new. Not while a study page is open; wait until it closes
    private func sync() {
        let ses = session, st = store, cap = store.data.settings.revMax
        BackupCenter.shared.pull(st, ready: { !ses.presented }) { r in
            if r.prog { ses.dropAll() }
            if st.data.settings.revMax != cap { ses.dropReview() }
            if r.any {
                st.checkIn()
            }
        }
    }

    @State private var tick = Timer.publish(every: 20, on: .main, in: .common).autoconnect()

    @ViewBuilder private var shell: some View {
        MacShell()
    }

    var pages: some View {
        shell
        // Rebuild the whole interface when the language changes, so all text switches at once
        .id(store.data.settings.lang)
        .environment(\.locale, Locale(identifier: store.data.settings.lang == "en" ? "en_US" : "zh_Hans_CN"))
        .macType()
        .fullScreenCover(isPresented: Binding(get: { session.presented }, set: { session.presented = $0 })) {
            StudyView()
                .environmentObject(store)
                .environmentObject(session)
                .tint(Theme.accent)
                .foregroundStyle(Theme.ink)
                .macType()
        }
        .onChange(of: store.data.settings.haptic, initial: true) { _, on in Feedback.haptic = on }
        .onAppear {
            store.rollDay()
            session.dropOld()
            store.checkIn()
            // The icon picker is gone: anyone who had switched icons goes back to the default
            MacWindow.setup()
            // If the phone has already created the folder in iCloud Drive, use it directly without asking
            BackupCenter.shared.findOnMac(store) { _ in sync() }
        }
        // Back on the home page after a session: back up once
        .onChange(of: session.presented) { _, on in
            if !on {
                store.checkIn()
                BackupCenter.shared.run(store)
                sync()
            }
        }
        .onReceive(tick) { _ in
            guard scenePhase == .active else { return }
            sync()
            Explainer.shared.refresh()
            BackupCenter.shared.run(store)   // Windows stay open for long on the Mac, so write every so often instead of waiting for the app to quit
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                if let d = leftAt { session.away(Date().timeIntervalSince(d)) }
                leftAt = nil
                store.rollDay()
                session.dropOld()
                store.checkIn()
                sync()
                Explainer.shared.refresh()
                // A little later, once words marked and explained on the other device have come in
                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { Explainer.shared.catchUp() }
            } else {
                // Just pulling down notifications or Control Centre (inactive) shouldn't wait for saving; only really going to the background should
                store.saveNow(wait: phase == .background)
                if phase == .background {
                    leftAt = Date()
                    BackupCenter.shared.run(store)
                }
            }
        }
    }
}
