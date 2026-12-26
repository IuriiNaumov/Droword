import SwiftUI

struct ProfileHeaderView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme
    var onOpenProgress: (() -> Void)? = nil
    @State private var showSettings = false
    @State private var avatarImage: UIImage?
    private let cuteTags: [String] = [
        "keep it up",
        "proud of you",
        "nice progress",
        "you got this",
        "so consistent",
        "shining today",
        "looking sharp",
        "on a roll",
        "love your vibe",
        "crushing it"
    ]
    @AppStorage(AppStorageKeys.selectedCuteTag) private var storedCuteTag: String = "cutie"
    @AppStorage(AppStorageKeys.selectedCuteTagDate) private var storedCuteTagDate: String = ""
    @AppStorage(AppStorageKeys.userName) private var storedUserName: String = ""
    @AppStorage(AppStorageKeys.daysUsedCount) private var daysUsedCount: Int = 0
    @AppStorage(AppStorageKeys.lastActiveDay) private var lastActiveDay: String = ""
    @AppStorage(AppStorageKeys.firstUseDate) private var firstUseDate: String = ""
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false

    private var displayName: String {
        let name = storedUserName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return String(localized: "Hi there!") }
        return name.components(separatedBy: " ").first ?? name
    }

    private var cuteTagPalettes: [(bg: Color, text: Color)] {[
        (themeStore.accentGold.opacity(0.3), themeStore.mainText),
        (themeStore.accentGreen.opacity(0.3), themeStore.mainText),
        (themeStore.accentBlue.opacity(0.3), themeStore.mainText),
        (themeStore.accentPink.opacity(0.3), themeStore.mainText),
        (themeStore.accentPurple.opacity(0.3), themeStore.mainText),
        (themeStore.accentBlue.opacity(0.25), themeStore.mainText)
    ]}

    @State private var cuteTagBackground: Color = Color("MonoLight").opacity(0.3)
    @State private var cuteTagTextColor: Color = Color("MainBlack")

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                VStack(alignment: .center, spacing: 6) {
                    ZStack {
                        if let avatarImage {
                            Image(uiImage: avatarImage)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 58, height: 58)
                                .clipped()
                                .clipShape(Circle())
                        } else {
                            AvatarPlaceholder(name: storedUserName, size: 58)
                        }
                    }
                    .contentShape(Circle())
                    .onTapGesture { showSettings = true }
                    .accessibilityLabel(Text("Profile photo"))
                    .accessibilityHint(Text("Opens settings"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("home.settings")
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        Text(displayName)
                            .font(themeStore.display(20))
                            .foregroundStyle(themeStore.mainText)
                            .tracking(-0.4)

                        if isPremium {
                            MenuSymbol(
                                systemName: "sparkle",
                                color: themeStore.accentBlue,
                                size: 16,
                                weight: .medium,
                                frameSize: 20
                            )
                            .accessibilityLabel(Text("PRO"))
                        }
                    }

                    Text("\(usageDurationString()) with Droword")
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }

                Spacer()

                if let onOpenProgress {
                    Button {
                        Haptics.softTap()
                        onOpenProgress()
                    } label: {
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(themeStore.mainText)
                            .frame(width: 44, height: 44)
                            .background(
                                Circle().fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
                            )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(Text("Your progress"))
                    .accessibilityIdentifier("home.progress")
                }
            }

        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .onAppear {
            let today = DateFormatting.todayString
            if firstUseDate.isEmpty { firstUseDate = today }

            if lastActiveDay != today {
                daysUsedCount += 1
                lastActiveDay = today
            }

            Task.detached(priority: .userInitiated) {
                let loaded = self.loadAvatarFromDisk()
                await MainActor.run { avatarImage = loaded }
            }
            let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
            let colorIndex = dayOfYear % cuteTagPalettes.count
            cuteTagBackground = cuteTagPalettes[colorIndex].bg
            cuteTagTextColor = cuteTagPalettes[colorIndex].text

            if storedCuteTagDate != today {
                let index = dayOfYear % cuteTags.count
                storedCuteTag = cuteTags[index]
                storedCuteTagDate = today
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .avatarDidChange)) { _ in
            Task.detached(priority: .userInitiated) {
                let loaded = self.loadAvatarFromDisk()
                await MainActor.run { avatarImage = loaded }
            }
        }
        .onChange(of: showSettings) { _, open in
            AppLanguage.settingsOpen = open
        }
        .task {
            guard AppLanguage.reopenSettings else { return }
            try? await Task.sleep(for: .milliseconds(600))
            guard AppLanguage.reopenSettings, !Task.isCancelled else { return }
            AppLanguage.reopenSettings = false
            AppLanguage.openLanguagePair = true
            showSettings = true
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(store)
                .environmentObject(themeStore)
                .tint(themeStore.mainAccentColor)
                .preferredColorScheme(colorScheme)
        }
    }

    private func usageDurationString() -> String {
        guard let start = DateFormatting.dayFormatter.date(from: firstUseDate), let end = DateFormatting.dayFormatter.date(from: DateFormatting.todayString) else {
            return String(localized: "\(0) days")
        }
        let comps = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: start, to: end)
        let years = max(0, comps.year ?? 0)
        let months = max(0, comps.month ?? 0)
        let days = max(0, comps.day ?? 0)

        if years >= 1 {
            if months > 0 {
                let y = String(localized: "\(years) years")
                let m = String(localized: "\(months) months")
                return "\(y) \(m)"
            } else {
                return String(localized: "\(years) years")
            }
        } else if months >= 1 {
            return String(localized: "\(months) months")
        } else {
            return String(localized: "\(days + 1) days")
        }
    }

    private nonisolated func loadAvatarFromDisk() -> UIImage? {
        let url = avatarFileURL()
        guard let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else { return nil }
        return image
    }

    private nonisolated func avatarFileURL() -> URL {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("user_avatar.jpg")
        }
        return docs.appendingPathComponent("user_avatar.jpg")
    }
}

private struct CuteTagBubbleShape: Shape {
    var cornerRadius: CGFloat = 10
    var notchWidth: CGFloat = 12
    var notchHeight: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let r = min(cornerRadius, min(rect.width, rect.height) / 2)
        let nw = min(notchWidth, rect.width / 3)
        let nh = min(notchHeight, rect.height / 2)
        var p = Path()

        p.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX - nw / 2, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY - nh))
        p.addLine(to: CGPoint(x: rect.midX + nw / 2, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.minY + r), radius: r, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: CGPoint(x: rect.maxX - r, y: rect.maxY - r), radius: r, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.maxY - r), radius: r, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.minX + r, y: rect.minY + r), radius: r, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)

        p.closeSubpath()
        return p
    }
}

extension Color {
    init(hexRGB: UInt) {
        let r = Double((hexRGB >> 16) & 0xFF) / 255
        let g = Double((hexRGB >> 8) & 0xFF) / 255
        let b = Double(hexRGB & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

extension Notification.Name {
    static let avatarDidChange = Notification.Name("avatarDidChange")
}

#Preview {
    ProfileHeaderView().environmentObject(WordsStore())
}
