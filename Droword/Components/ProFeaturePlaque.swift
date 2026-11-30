import SwiftUI

struct ProFeaturePlaque: View {
    @EnvironmentObject private var themeStore: ThemeStore

    let features: [ProFeature]
    var sparklesMoving: Bool = true
    var onClose: () -> Void

    @State private var page: CGFloat
    @State private var drag: CGFloat = 0
    @State private var positioned = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(features: [ProFeature] = ProFeature.allCases, initial: ProFeature, sparklesMoving: Bool = true, onClose: @escaping () -> Void) {
        self.features = features
        self.sparklesMoving = sparklesMoving
        self.onClose = onClose
        _page = State(initialValue: CGFloat(features.firstIndex(of: initial) ?? 0))
    }

    private var selectedIndex: Int {
        min(max(Int(page.rounded()), 0), max(features.count - 1, 0))
    }

    private var activeFeature: ProFeature {
        features[selectedIndex]
    }

    var body: some View {
        GeometryReader { geo in
            let topHeight = min(geo.size.height * 0.7, geo.size.height - 200).rounded()
            ZStack(alignment: .topLeading) {
                pager(topHeight: topHeight, size: geo.size)

                PageCapsules(
                    count: features.count,
                    selection: selectedIndex,
                    usesThemeGlass: false,
                    tapered: true
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 32)

                closeButton
            }
        }
        .background(themeStore.appBg)
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .onChange(of: selectedIndex) { _, _ in
            Haptics.selection()
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func pager(topHeight: CGFloat, size: CGSize) -> some View {
        let width = size.width
        return HStack(spacing: 0) {
            ForEach(features) { feature in
                page(feature, topHeight: topHeight, width: width)
                    .frame(width: width, height: size.height)
            }
        }
        .offset(x: -page * width + drag)
        .frame(width: width, height: size.height, alignment: .leading)
        .clipped()
        .contentShape(Rectangle())
        .gesture(swipe(width: width))
        .transaction { transaction in
            if !positioned { transaction.disablesAnimations = true }
        }
        .onAppear {
            DispatchQueue.main.async { positioned = true }
        }
    }

    private func swipe(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                var translation = value.translation.width
                if page <= 0, translation > 0 { translation *= 0.35 }
                if page >= CGFloat(features.count - 1), translation < 0 { translation *= 0.35 }
                drag = translation
            }
            .onEnded { value in
                let travel = value.predictedEndTranslation.width
                var next = page
                if travel < -width * 0.15 { next += 1 }
                else if travel > width * 0.15 { next -= 1 }
                next = min(max(next, 0), CGFloat(features.count - 1))
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.32, dampingFraction: 0.86)) {
                    page = next
                    drag = 0
                }
            }
    }

    private func tint(_ feature: ProFeature) -> [Color] {
        switch feature {
        case .translations: return [themeStore.accentBlue, themeStore.accentBlue]
        case .voice: return [themeStore.accentPink, themeStore.accentPink]
        case .suggestions: return [themeStore.accentGold, themeStore.accentGold]
        case .stories: return [themeStore.accentPurple, themeStore.accentPurple]
        case .scans: return [themeStore.accentGreen, themeStore.accentGreen]
        case .themes: return [themeStore.accentPurple, themeStore.accentPink]
        case .seasonal: return [themeStore.accentRed, themeStore.accentRed]
        case .icons: return [themeStore.accentBlue, themeStore.accentGreen]
        }
    }

    private func backdrop(_ feature: ProFeature) -> some View {
        let colors = tint(feature)
        return ZStack {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                .opacity(0.85)
            ProSparkleField(moving: sparklesMoving)
        }
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.5),
                    .init(color: .clear, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func page(_ feature: ProFeature, topHeight: CGFloat, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                backdrop(feature)
                illustration(feature, topHeight: topHeight, width: width)
            }
            .frame(width: width, height: topHeight)

            VStack(spacing: 8) {
                Text(feature.title)
                    .font(themeStore.display(24))
                    .tracking(-0.4)
                    .foregroundStyle(themeStore.mainText)
                Text(feature.detail)
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
                    .minimumScaleFactor(0.85)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.bottom, 56)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func illustration(_ feature: ProFeature, topHeight: CGFloat, width: CGFloat) -> some View {
        let shot = ProFeatureShot(feature: feature, isActive: feature == activeFeature)
        if feature == .icons {
            shot
                .padding(.top, 24)
                .frame(width: width, height: topHeight)
        } else {
            let phoneWidth = min(250, width * 0.66)
            let bezel: CGFloat = 14
            let phoneHeight = (phoneWidth - bezel) * (852 / 393) + bezel
            shot
                .frame(width: phoneWidth, height: phoneHeight)
                .padding(.top, 72)
                .frame(width: width, height: topHeight, alignment: .top)
                .clipped()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0),
                            .init(color: .black, location: 0.72),
                            .init(color: .clear, location: 0.97)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
    }

    private var closeButton: some View {
        Button {
            Haptics.menuTap()
            onClose()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(Circle().fill(Color.white.opacity(0.28)))
        }
        .buttonStyle(.plain)
        .padding(16)
        .accessibilityLabel(Text("Close"))
    }
}

#Preview {
    ProFeaturePlaque(initial: .translations, onClose: {})
        .environmentObject(ThemeStore())
        .padding(.horizontal, 10)
        .padding(.top, 56)
}
