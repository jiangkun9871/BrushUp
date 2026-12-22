import SwiftUI
import Combine

/// Home, Stats, Words and Settings each have one: a page follows data changes only while it is visible.
/// Each refresh of these pages sorts thousands of words (and redraws charts). Tapping Review used to
/// recompute the hidden pages too, so the button felt dead; the same happened while a study page was open.
/// Now a hidden page just takes a note and refreshes once when you switch to it.
final class Relay: ObservableObject {
    let store: Store
    let session: SessionModel
    private let nav: Nav?
    private let tab: Int
    private var stale = false
    private var bag = Set<AnyCancellable>()

    /// Without nav it counts as visible on any page (used at the outermost level)
    init(store: Store, session: SessionModel, nav: Nav? = nil, tab: Int = 0) {
        self.store = store
        self.session = session
        self.nav = nav
        self.tab = tab
        store.objectWillChange
            .sink { [weak self] _ in self?.poke() }
            .store(in: &bag)
        session.objectWillChange
            .sink { [weak self] _ in self?.poke() }
            .store(in: &bag)
        // When the study page closes, refresh the visible page beneath once
        session.$presented
            .removeDuplicates()
            .filter { !$0 }
            .sink { [weak self] _ in
                guard let self = self else { return }
                if self.shown { self.fire() } else { self.stale = true }
            }
            .store(in: &bag)
        nav?.$tab
            .removeDuplicates()
            .sink { [weak self] t in
                guard let self = self, t == self.tab, self.stale, !self.session.presented else { return }
                self.fire()
            }
            .store(in: &bag)
    }

    private var shown: Bool { nav.map { $0.tab == tab } ?? true }

    private func fire() {
        stale = false
        objectWillChange.send()
    }

    private func poke() {
        if shown && !session.presented { fire() } else { stale = true }
    }
}

/// One Relay for each of the four root pages
final class TabRelays: ObservableObject {
    let list: [Relay]
    init(store: Store, session: SessionModel, nav: Nav) {
        list = (0..<4).map { Relay(store: store, session: session, nav: nav, tab: $0) }
    }
}
