import SwiftUI

struct FontSizePickerView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss

    var isSheet: Bool = false

    private let steps: [CGFloat] = [0.85, 1.0, 1.15, 1.3]

    @State private var sliderIndex: Double = 1

    var body: some View {
        VStack(spacing: 20) {
            Text("Font Size")
                .sheetTitle()

            wordCardPreview
                .padding(.horizontal, DesignSpacing.screenInset)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: themeStore.fontScale)

            VStack(spacing: 12) {
                Text(themeStore.fontScaleLabel)
                    .font(themeStore.medium(14))
                    .foregroundStyle(themeStore.secondaryText)
                    .animation(.none, value: themeStore.fontScale)

                HStack(spacing: 16) {
                    Text("A")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(themeStore.secondaryText)

                    GeometryReader { geo in
                        let trackWidth = geo.size.width
                        let stepCount = CGFloat(steps.count - 1)
                        let thumbSize: CGFloat = 28

                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(themeStore.secondaryText.opacity(0.15))
                                .frame(height: 4)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, (thumbSize - 4) / 2)

                            ForEach(0..<steps.count, id: \.self) { i in
                                let x = (trackWidth - thumbSize) * CGFloat(i) / stepCount + thumbSize / 2
                                Circle()
                                    .fill(CGFloat(i) <= sliderIndex
                                          ? themeStore.mainAccentColor
                                          : themeStore.secondaryText.opacity(0.3))
                                    .frame(width: 8, height: 8)
                                    .position(x: x, y: thumbSize / 2)
                            }

                            let activeWidth = (trackWidth - thumbSize) * CGFloat(sliderIndex) / stepCount
                            RoundedRectangle(cornerRadius: 2)
                                .fill(themeStore.mainAccentColor)
                                .frame(width: max(0, activeWidth + thumbSize / 2), height: 4)
                                .padding(.vertical, (thumbSize - 4) / 2)

                            let thumbX = (trackWidth - thumbSize) * CGFloat(sliderIndex) / stepCount
                            Circle()
                                .fill(themeStore.mainAccentColor)
                                .frame(width: thumbSize, height: thumbSize)
                                .offset(x: thumbX)
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            let raw = (value.location.x - thumbSize / 2) / (trackWidth - thumbSize) * stepCount
                                            let clamped = min(max(raw, 0), stepCount)
                                            let snapped = (clamped * 2).rounded() / 2
                                            withAnimation(.interactiveSpring()) {
                                                sliderIndex = snapped.rounded()
                                            }
                                            let newScale = steps[Int(sliderIndex.rounded())]
                                            if abs(themeStore.fontScale - newScale) > 0.01 {
                                                Haptics.fontSizeStep()
                                                themeStore.fontScale = newScale
                                            }
                                        }
                                )
                        }
                        .frame(height: thumbSize)
                    }
                    .frame(height: 28)

                    Text("A")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(themeStore.secondaryText)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
                )
                .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
            }
            .padding(.horizontal, DesignSpacing.screenInset)

            Spacer()
        }
        .padding(.bottom, 20)
        .background(themeStore.appBg.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if isSheet {
                    CloseButton()
                } else {
                    SettingsBackButton()
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .onAppear {
            sliderIndex = Double(currentStepIndex)
        }
    }

    private var wordCardPreview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Serendipity")
                .font(themeStore.bold(24))
                .foregroundStyle(themeStore.mainText)

            Text("/ˌsɛr.ənˈdɪp.ɪ.ti/")
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.mainText.opacity(0.8))

            Text("Noun")
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.mainText.opacity(0.8))
                .padding(.bottom, 2)

            Text("Happy accident", comment: "Meaning of the English word Serendipity on the font size sample card")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.mainText)

            Text(verbatim: "Finding that book was pure serendipity.")
                .font(themeStore.regular(16))
                .foregroundStyle(themeStore.mainText)
                .italic()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
    }

    private var currentStepIndex: Int {
        steps.enumerated().min(by: { abs($0.element - themeStore.fontScale) < abs($1.element - themeStore.fontScale) })?.offset ?? 1
    }
}

extension ThemeStore {
    var fontScaleLabel: String {
        switch fontScale {
        case ..<0.9: return String(localized: "Small")
        case 0.9..<1.1: return String(localized: "Default")
        case 1.1..<1.25: return String(localized: "Large")
        default: return String(localized: "Extra Large")
        }
    }
}

#Preview {
    NavigationStack {
        FontSizePickerView()
    }
    .environmentObject(ThemeStore())
}
