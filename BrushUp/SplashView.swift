import SwiftUI

/// Opening screen: the line "词刷百遍，其义自见", a gold stroke sweeping across, then a fade to the home page.
/// Only on a fresh launch, one and a half seconds in all, tap to skip
struct SplashView: View {
    /// Called once when all the text is out and the picture is still, to prepare other pages in the gap
    var warm: () -> Void = {}
    var done: () -> Void
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var line1: CGFloat = 0
    @State private var brush: CGFloat = 0
    @State private var line2: CGFloat = 0

    var body: some View {
        ZStack {
            Theme.paper
            slogan.offset(y: -64)
            VStack {
                Spacer()
                brand.padding(.bottom, 82)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { done() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(T("刷百遍", "BrushUp"))
        .task { await play() }
    }

    @ViewBuilder private var slogan: some View {
        if Lang.en {
            // The English name has the same round ends, and a gold bar over "rus" that echoes the one on 百
            VStack(alignment: .leading, spacing: 8) {
                Image("SloganEN1")
                    .renderingMode(.original)
                    .modifier(Wipe(p: line1, w: 213))
                    .background(alignment: .topLeading) { mark(width: 199, x: -6, y: 24) }
                Image("SloganEN2")
                    .renderingMode(.template)
                    .modifier(Wipe(p: line2, w: 330))
            }
            .foregroundStyle(Theme.brandInk)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                // the top stroke of 百 is gold, same as the wordmark on the home page
                Image("Slogan1")
                    .renderingMode(.original)
                    .modifier(Wipe(p: line1, w: 232))
                    // the brush stroke runs under 刷百遍
                    .background(alignment: .topLeading) { mark(width: 187, x: 53, y: 40) }
                Image("Slogan2")
                    .renderingMode(.template)
                    .modifier(Wipe(p: line2, w: 232))
            }
            .foregroundStyle(Theme.brandInk)
        }
    }

    private func mark(width: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        BrushStroke()
            .fill(Theme.brush)
            .frame(width: width, height: 32)
            .modifier(Wipe(p: brush, w: width))
            .offset(x: x, y: y)
    }

    /// Only the icon below: the name is already in the line above
    private var brand: some View {
        Image("BrandMark")
            .resizable()
            .scaledToFit()
            .frame(height: 38)
    }

    private func play() async {
        if calm {
            line1 = 1; brush = 1; line2 = 1
            warm()
            try? await Task.sleep(for: .seconds(0.8))
        } else {
            // wait until the home page is drawn so the animation doesn't drop frames
            try? await Task.sleep(for: .seconds(0.08))
            withAnimation(.easeOut(duration: 0.4)) { line1 = 1 }
            withAnimation(.easeInOut(duration: 0.45).delay(0.28)) { brush = 1 }
            withAnimation(.easeOut(duration: 0.4).delay(0.5)) { line2 = 1 }
            try? await Task.sleep(for: .seconds(0.95))
            guard !Task.isCancelled else { return }
            warm()
            try? await Task.sleep(for: .seconds(0.47))
        }
        guard !Task.isCancelled else { return }
        done()
    }
}

/// Reveals from left to right with a soft edge. p: how much is showing (0 to 1), w: content width
struct Wipe: ViewModifier {
    let p: CGFloat
    let w: CGFloat
    private let soft: CGFloat = 28

    func body(content: Content) -> some View {
        content.mask(alignment: .leading) {
            HStack(spacing: 0) {
                Rectangle().frame(width: w)
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing).frame(width: soft)
            }
            .offset(x: -(1 - p) * (w + soft))
        }
    }
}
