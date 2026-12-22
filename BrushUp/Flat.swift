import SwiftUI
import UIKit

// Every button and control in the app uses the flat styles here, not the system's Liquid Glass

/// Doesn't dim when pressed or fade when its content changes. The system's .plain style fades on press and release,
/// and if the icon or text changes at that moment, old and new overlap and look like ghosting
struct StillButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.transaction { $0.animation = nil }
    }
}

/// Segmented picker: large corners, the selection is one navy block that slides over (a single block, so nothing fades in and out)
struct FlatSeg<V: Hashable>: View {
    @Binding var pick: V
    let items: [(String, V)]

    var body: some View {
        let at = items.firstIndex { $0.1 == pick }
        HStack(spacing: 0) {
            ForEach(items.indices, id: \.self) { i in
                let on = i == at
                Button {
                    if !on { pick = items[i].1 }
                } label: {
                    // same weight whether selected or not, so the text doesn't change shape
                    Text(items[i].0)
                        .font(.system(size: 13 * ZOOM, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .monospacedDigit()
                        .foregroundStyle(on ? Theme.onPrimary : Theme.sub)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(StillButton())
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .background(alignment: .leading) {
            GeometryReader { g in
                let w = g.size.width / CGFloat(max(1, items.count))
                if let at = at {
                    Capsule()
                        .fill(Theme.primary)
                        .frame(width: w)
                        .offset(x: w * CGFloat(at))
                        .animation(.easeOut(duration: 0.18), value: at)
                }
            }
        }
        .padding(3)
        .background(Theme.accentSoft, in: Capsule())
    }
}

/// Small toggle button (Hide meanings on the sift page): solid navy when on, light when off
struct FlatChip: View {
    let title: String
    @Binding var on: Bool

    var body: some View {
        Button { on.toggle() } label: {
            Text(title)
                .font(.system(size: 13 * ZOOM, weight: .semibold))
                .foregroundStyle(on ? Theme.onPrimary : Theme.sub)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(on ? Theme.primary : Theme.accentSoft, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(StillButton())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Switch
struct FlatToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        return HStack {
            configuration.label
            Spacer(minLength: 12)
            Capsule()
                .fill(on ? Theme.primary : Theme.known)
                .frame(width: 50, height: 30)
                .overlay(alignment: on ? .trailing : .leading) {
                    Circle().fill(Color.white).frame(width: 24, height: 24).padding(3)
                }
                .animation(.easeOut(duration: 0.18), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(on ? T("开", "On") : T("关", "Off"))
    }
}

/// Search field
struct FlatSearch: View {
    let prompt: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15 * ZOOM, weight: .semibold))
                .foregroundStyle(Theme.sub)
            TextField(prompt, text: $text)
                .font(.system(size: 16 * ZOOM))
                .foregroundStyle(Theme.ink)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.sub).frame(width: 30, height: 40).contentShape(Rectangle())
                }
                .buttonStyle(StillButton())
                .accessibilityLabel(T("清空", "Clear"))
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, text.isEmpty ? 14 : 6)
        .frame(height: 40)
        .background(Theme.accentSoft, in: Capsule())
    }
}

/// Top bar for inner pages: a back arrow (or Cancel) on the left, the title in the middle.
/// On the Mac, pages opened from the sidebar have no back button and a large left-aligned title
struct FlatBar: ViewModifier {
    let title: String
    let cancel: Bool
    var width: CGFloat = 960        // widest the content gets on the Mac
    @Environment(\.dismiss) private var dismiss
    @Environment(\.rootPage) private var root
    @Environment(\.isPresented) private var pushed

    func body(content: Content) -> some View {
        if root && !cancel {
            content.modifier(RootBar(title: title, width: width, back: pushed ? { dismiss() } : nil))
        } else {
            content
                .safeAreaInset(edge: .top, spacing: 0) { bar }
                .pageWidth()
                .toolbar(.hidden, for: .navigationBar)
                .background(SwipeBack())
        }
    }

    private var bar: some View {
        ZStack {
            Text(title)
                .font(.system(size: 17 * ZOOM, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .padding(.horizontal, 64)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button { dismiss() } label: {
                    Group {
                        if cancel {
                            Text(T("取消", "Cancel")).font(.system(size: 16 * ZOOM)).foregroundStyle(Theme.accent)
                        } else {
                            Image(systemName: "chevron.left").font(.system(size: 19 * ZOOM, weight: .semibold)).foregroundStyle(Theme.ink)
                        }
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(StillButton())
                .accessibilityLabel(cancel ? T("取消", "Cancel") : T("返回", "Back"))
                Spacer()
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 46)
        .frame(maxWidth: .infinity)
        .background(Theme.paper, ignoresSafeAreaEdges: .top)
    }
}

/// Title of a root page: large, left-aligned, in the same place as the wordmark on the home page
struct RootBar: ViewModifier {
    let title: String
    var width: CGFloat = 960
    var back: (() -> Void)? = nil      // inner pages on the Mac: a back button to the left of the title

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 12) {
                    if let back = back {
                        Button(action: back) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 20 * ZOOM, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(width: 28, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(StillButton())
                        .keyboardShortcut("[", modifiers: .command)
                        .accessibilityLabel(T("返回", "Back"))
                    }
                    Text(title)
                        .font(.system(size: 28 * ZOOM, weight: .bold))
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 24)
                    .padding(.top, MAC ? 22 : 12)
                    .padding(.bottom, 12)
                    .background(Theme.paper, ignoresSafeAreaEdges: .top)
            }
            .pageWidth(width)
            .toolbar(.hidden, for: .navigationBar)
    }
}

extension View {
    func flatBar(_ title: String, cancel: Bool = false, width: CGFloat = 960) -> some View {
        modifier(FlatBar(title: title, cancel: cancel, width: width))
    }
    func rootBar(_ title: String, width: CGFloat = 960) -> some View { modifier(RootBar(title: title, width: width)) }

    /// Mac windows are wide and long lines are hard to read, so content stays in a middle column; no effect on the phone
    func pageWidth(_ w: CGFloat = 960) -> some View {
        scrollIndicators(MAC ? .never : .automatic)     // on the Mac the scroll bar would land mid-page, so hide it
            .frame(maxWidth: MAC ? w : .infinity)
            .frame(maxWidth: .infinity)
            .background(Theme.paper.ignoresSafeArea())
    }
}

/// With the system bar hidden, swiping from the left edge to go back stops working; this brings it back
struct SwipeBack: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Hook { Hook() }
    func updateUIViewController(_ v: Hook, context: Context) {}

    final class Hook: UIViewController {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let g = navigationController?.interactivePopGestureRecognizer else { return }
            g.delegate = Gate.shared
            g.isEnabled = true
        }
    }

    /// Only allow the swipe when there really is a previous page
    final class Gate: NSObject, UIGestureRecognizerDelegate {
        static let shared = Gate()
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let nav = g.view?.next as? UINavigationController else { return false }
            return nav.viewControllers.count > 1 && nav.transitionCoordinator == nil
        }
    }
}

/// A list that comes up from the bottom, instead of the system's pop-up menu
struct PickSheet<V: Hashable>: View {
    let title: String
    let items: [(String, V)]
    let picked: V
    var more: (String, () -> Void)? = nil
    let onPick: (V) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: 17 * ZOOM, weight: .semibold)).foregroundStyle(Theme.ink).padding(.top, 22).padding(.bottom, 12)
            ScrollViewReader { sc in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            let on = items[i].1 == picked
                            Button {
                                dismiss()
                                if !on { onPick(items[i].1) }
                            } label: {
                                HStack(spacing: 12) {
                                    Text(items[i].0)
                                        .font(.system(size: 16 * ZOOM, weight: on ? .semibold : .regular))
                                        .foregroundStyle(on ? Theme.accent : Theme.ink)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 8)
                                    if on { Image(systemName: "checkmark").font(.system(size: 15 * ZOOM, weight: .bold)).foregroundStyle(Theme.accent) }
                                }
                                .frame(minHeight: 52)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(StillButton())
                            .accessibilityAddTraits(on ? .isSelected : [])
                            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 0.5) }
                            .id(i)
                        }
                        if let more = more {
                            Button {
                                dismiss()
                                more.1()
                            } label: {
                                Text(more.0).font(.system(size: 16 * ZOOM)).foregroundStyle(Theme.accent)
                                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(StillButton())
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                }
                .onAppear {
                    if let i = items.firstIndex(where: { $0.1 == picked }), i > 5 { sc.scrollTo(i, anchor: .center) }
                }
            }
        }
        .presentationDetents(items.count > 6 ? [.medium, .large] : [.height(CGFloat(items.count + (more == nil ? 0 : 1)) * 52 + 90)])
        .presentationBackground(Theme.paper)
        .presentationDragIndicator(.visible)
    }
}
