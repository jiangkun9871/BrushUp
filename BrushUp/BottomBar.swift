import SwiftUI

/// The four entries at the bottom: a full-width bar on the screen edge with a thin line on top; the selected icon is filled (not the system's floating glass bar).
/// Only on the four root pages; gone once you go deeper, as in WeChat
struct BottomBar: View {
    @EnvironmentObject var nav: Nav
    /// Hidden while typing, otherwise the keyboard pushes it up
    @State private var typing = false
    /// The tab just tapped: lights up first and switches the page on the next frame, so a tap responds at once
    @State private var lit: Int? = nil

    private var items: [(name: String, icon: String)] {
        [(T("首页", "Home"), "house"),
         (T("统计", "Stats"), "chart.bar"),
         (T("词库", "Words"), "books.vertical"),
         (T("设置", "Settings"), "gearshape")]
    }

    var body: some View {
        VStack(spacing: 0) {
            if !typing {
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { i in
                        item(i)
                    }
                }
                .padding(.top, 5)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 0.5) }
                .background(Theme.card, ignoresSafeAreaEdges: .bottom)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
    }

    private func item(_ i: Int) -> some View {
        let on = (lit ?? nav.tab) == i
        let it = items[i]
        return Button {
            guard i != nav.tab else { return }
            lit = i
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.016) {
                nav.tab = i
                lit = nil
            }
        } label: {
            VStack(spacing: 3) {
                Image(systemName: on ? it.icon + ".fill" : it.icon)
                    .font(.system(size: 21, weight: .regular))
                    .frame(height: 26)
                Text(it.name)
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundStyle(on ? Theme.accent : Theme.sub)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(StillButton())
        .accessibilityLabel(it.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

extension View {
    /// For the four root pages: puts the bar above at the bottom
    @ViewBuilder func bottomBar() -> some View {
        if MAC { self } else { safeAreaInset(edge: .bottom, spacing: 0) { BottomBar() } }
    }
}
