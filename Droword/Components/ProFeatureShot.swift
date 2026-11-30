import SwiftUI

struct ProFeatureShot: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let feature: ProFeature
    var isActive: Bool = true

    @State private var start = Date()

    private static let screenSize = CGSize(width: 393, height: 852)

    var body: some View {
        TimelineView(.animation(paused: !isActive || reduceMotion)) { context in
            let t = max(0, context.date.timeIntervalSince(start))
            if feature == .icons {
                ProFeatureIconCluster(t: t, still: reduceMotion)
            } else {
                phone {
                    ProFeatureScene(
                        feature: feature,
                        t: t,
                        still: reduceMotion,
                        live: isActive && !reduceMotion
                    )
                }
            }
        }
        .onChange(of: isActive) { _, _ in
            start = Date()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func phone<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let screen = Self.screenSize
        let body = content()
        return Color.clear
            .aspectRatio(screen.width / screen.height, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let scale = geo.size.width / screen.width
                    VStack(spacing: 0) {
                        statusBar
                        body
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                    .frame(width: screen.width, height: screen.height, alignment: .top)
                    .background(themeStore.appBg)
                    .scaleEffect(scale, anchor: .topLeading)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
            .padding(7)
            .background(
                RoundedRectangle(cornerRadius: 41, style: .continuous)
                    .fill(Color.black)
            )
    }

    private var statusBar: some View {
        ZStack {
            Capsule()
                .fill(Color.black)
                .frame(width: 126, height: 37)
            HStack {
                Text(verbatim: "9:41")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 80)
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "cellularbars")
                    Image(systemName: "wifi")
                    Image(systemName: "battery.100")
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 96)
            }
            .foregroundStyle(themeStore.mainText)
            .padding(.horizontal, 16)
        }
        .frame(height: 54)
        .padding(.top, 8)
    }
}

#Preview {
    ProFeatureShot(feature: .translations)
        .environmentObject(ThemeStore())
        .frame(width: 240)
        .padding()
        .background(Color.purple)
}
