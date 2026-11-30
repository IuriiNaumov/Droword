import SwiftUI
import StoreKit

struct PremiumView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(AppStorageKeys.hasUsedTrial) private var hasUsedTrial: Bool = false
    @AppStorage(AppStorageKeys.trialStartDate) private var trialStartDate: String = ""
    @StateObject private var storeKit = StoreKitManager.shared

    var asWall: Bool = false

    @State private var selectedPlan: Plan = .yearly
    @State private var appeared = false
    @State private var purchaseError: String?
    @State private var selectedFeature: ProFeature?
    @State private var sparklesMoving = false

    private var trialDaysRemaining: Int? {
        guard hasUsedTrial, !trialStartDate.isEmpty,
              let start = DateFormatting.dayFormatter.date(from: trialStartDate) else { return nil }
        let daysPassed = Calendar.current.dateComponents([.day], from: start, to: Date()).day ?? 0
        let remaining = 7 - daysPassed
        return remaining > 0 ? remaining : nil
    }

    private enum Plan: String {
        case monthly, yearly
    }

    private var monthlyPrice: String {
        storeKit.monthlyProduct?.displayPrice ?? "—"
    }
    private var yearlyPrice: String {
        storeKit.yearlyProduct?.displayPrice ?? "—"
    }

    private var yearlyMonthly: String {
        guard let product = storeKit.yearlyProduct else { return "—" }
        return (product.price / 12).formatted(product.priceFormatStyle)
    }

    private var yearlySavingsText: String? {
        guard let monthly = storeKit.monthlyProduct, let yearly = storeKit.yearlyProduct else { return nil }
        let full = monthly.price * 12
        guard full > yearly.price else { return nil }
        let percent = Int(NSDecimalNumber(decimal: (full - yearly.price) / full * 100).doubleValue.rounded())
        guard percent > 0 else { return nil }
        return String(format: String(localized: "Save %lld%%"), percent)
    }

    private struct FeatureRow: Identifiable {
        let feature: ProFeature
        let free: LocalizedStringKey
        let pro: LocalizedStringKey
        var id: ProFeature { feature }
    }

    private static let baseFeatureRows: [FeatureRow] = [
        FeatureRow(feature: .translations, free: "\(DailyLimitsManager.maxFreeTranslations) / day", pro: "Unlimited"),
        FeatureRow(feature: .voice, free: "\(DailyLimitsManager.maxFreeTTS) / day", pro: "Unlimited"),
        FeatureRow(feature: .suggestions, free: "\(DailyLimitsManager.maxFreeSuggestionFetches) / day", pro: "Unlimited"),
        FeatureRow(feature: .stories, free: "\(DailyLimitsManager.maxFreeStories) / day", pro: "Unlimited"),
        FeatureRow(feature: .scans, free: "\(DailyLimitsManager.maxFreePhotoScans) / day", pro: "Unlimited"),
        FeatureRow(feature: .themes, free: "Default only", pro: "All themes"),
        FeatureRow(feature: .seasonal, free: "—", pro: "All effects"),
    ]

    private var featureRows: [FeatureRow] {
        Self.baseFeatureRows
    }

    var body: some View {
        Group {
            if asWall {
                NavigationStack {
                    premiumContent
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                CloseButton()
                            }
                        }
                }
            } else {
                premiumContent
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            SettingsBackButton()
                        }
                    }
                    .navigationBarBackButtonHidden(true)
                    .enableSwipeBack(selectedFeature == nil)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4)) {
                appeared = true
            }
        }
        .task {
            await storeKit.loadProducts()
        }
    }

    private var premiumContent: some View {
        premiumScroll
            .accessibilityHidden(selectedFeature != nil)
            .overlay {
                if selectedFeature != nil {
                    Color.black.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture { setFeature(nil) }
                        .transition(.opacity)
                }
            }
            .overlay {
                if let selectedFeature {
                    featurePlaque(selectedFeature)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                }
            }
            .background(themeStore.appBg.ignoresSafeArea())
    }

    private var premiumScroll: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 28)

                if isPremium {
                    proActiveFeatures
                        .padding(.top, 32)

                    activeSection
                        .padding(.top, 32)
                } else {
                    comparisonSection
                        .padding(.top, 32)

                    if !hasUsedTrial {
                        startTrialButton
                            .padding(.top, 24)

                        HStack {
                            VStack { Divider() }
                            Text("or subscribe")
                                .font(themeStore.regular(13))
                                .foregroundStyle(themeStore.secondaryText)
                            VStack { Divider() }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                    }

                    plansSection
                        .padding(.top, hasUsedTrial ? 28 : 16)

                    subscribeButton
                        .padding(.top, 24)

                    Button {
                        Task { await storeKit.restorePurchases() }
                    } label: {
                        Text("Restore purchases")
                            .font(themeStore.regular(13))
                            .foregroundStyle(themeStore.secondaryText)
                    }
                    .disabled(storeKit.isLoading)
                    .padding(.top, 12)

                    subscriptionDisclosure

                    legalLinks
                }
            }
            .padding(.bottom, 50)
            .iPadContentWidth(600)
        }
    }

    private func featurePlaque(_ feature: ProFeature) -> some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ProFeaturePlaque(initial: feature, sparklesMoving: sparklesMoving) {
                    setFeature(nil)
                }
                .frame(height: (geo.size.height * 0.7).rounded())
                .padding(.horizontal, 10)
                .iPadContentWidth(520)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea()
    }

    private func setFeature(_ feature: ProFeature?) {
        sparklesMoving = false
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.88)) {
            selectedFeature = feature
        } completion: {
            guard feature != nil, selectedFeature == feature else { return }
            sparklesMoving = true
        }
    }

    private var proBadge: some View {
        StickerProBadge(height: isPremium ? 40 : 52)
            .accessibilityLabel(Text("Droword PRO"))
    }

    private var headerSection: some View {
        VStack(spacing: 18) {
            if isPremium {
                HStack(spacing: 10) {
                    proBadge
                    Text("is yours")
                        .font(themeStore.bold(26))
                        .foregroundStyle(themeStore.mainText)
                }
                .scaleEffect(appeared ? 1.0 : 0.92)
                .opacity(appeared ? 1.0 : 0)

                if let days = trialDaysRemaining {
                    Text("Trial · \(days) days left", comment: "PRO trial countdown")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                } else {
                    Text("Unlimited AI, themes, and extras")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                }
            } else {
                proBadge
                    .scaleEffect(appeared ? 1.0 : 0.92)
                    .opacity(appeared ? 1.0 : 0)

                Text("Add without a daily cap")
                    .font(themeStore.bold(28))
                    .foregroundStyle(themeStore.mainText)
                    .multilineTextAlignment(.center)

                Text("Unlimited AI cards, scans, voice, and stories")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
    }

    private var comparisonSection: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("Free")
                    .font(themeStore.medium(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .frame(width: 68)
                Text("PRO")
                    .font(themeStore.bold(13))
                    .foregroundStyle(themeStore.mainAccentColor)
                    .frame(width: 68)
                Color.clear
                    .frame(width: 28, height: 1)
            }
            .padding(.leading, 20)
            .padding(.trailing, 8)
            .padding(.bottom, 12)

            ForEach(featureRows) { row in
                Button {
                    Haptics.menuTap()
                    setFeature(row.feature)
                } label: {
                    HStack(spacing: 0) {
                        Text(row.feature.title)
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.mainText)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Text(row.free)
                            .font(themeStore.regular(13))
                            .foregroundStyle(themeStore.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: 68)

                        Text(row.pro)
                            .font(themeStore.medium(13))
                            .foregroundStyle(themeStore.mainAccentColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: 68)

                        DisclosureChevron()
                    }
                    .padding(.vertical, 8)
                    .padding(.leading, 20)
                    .padding(.trailing, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 20)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.mainAccentColor.opacity(0.10))
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .padding(.horizontal, 16)
        .opacity(appeared ? 1.0 : 0)
        .offset(y: appeared ? 0 : 12)
    }

    private var proActiveFeatures: some View {
        VStack(spacing: 12) {
            proFeatureCard(
                titlePrefix: "Unlimited",
                titleAccent: "AI",
                rows: [
                    (.translations, "AI translations", "No daily cap — translate whenever"),
                    (.voice, "Voice pronunciation", "Unlimited TTS playback"),
                    (.suggestions, "Word suggestions", "Fresh ideas without limits")
                ]
            )

            proFeatureCard(
                titlePrefix: "More",
                titleAccent: "style",
                rows: [
                    (.themes, "All themes", "Sunset, Green Owl, Liquid Glass"),
                    (.seasonal, "Seasonal effects", "Atmosphere that matches the season"),
                    (.icons, "App icons", "A whole shelf of icons, most of them PRO")
                ]
            )
        }
        .padding(.horizontal, 16)
        .opacity(appeared ? 1.0 : 0)
    }

    private func proFeatureCard(
        titlePrefix: LocalizedStringKey,
        titleAccent: LocalizedStringKey,
        rows: [(feature: ProFeature, title: LocalizedStringKey, subtitle: LocalizedStringKey)]
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text(titlePrefix)
                    .font(themeStore.bold(20))
                    .foregroundStyle(themeStore.mainText)
                Text(" ")
                Text(titleAccent)
                    .font(themeStore.bold(20))
                    .foregroundStyle(themeStore.mainAccentColor)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 8)

            ForEach(rows, id: \.feature) { row in
                Button {
                    Haptics.menuTap()
                    setFeature(row.feature)
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: row.feature.symbol)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(themeStore.mainText)
                            .frame(width: 28, height: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(themeStore.medium(16))
                                .foregroundStyle(themeStore.mainText)
                            Text(row.subtitle)
                                .font(themeStore.regular(13))
                                .foregroundStyle(themeStore.secondaryText)
                        }

                        Spacer(minLength: 0)
                        DisclosureChevron()
                    }
                    .padding(.leading, 18)
                    .padding(.trailing, 8)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 8)
        }
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
    }

    private var plansSection: some View {
        VStack(spacing: 12) {
            planCard(
                plan: .yearly,
                title: "Yearly",
                price: yearlyPrice,
                detail: "\(yearlyMonthly)/mo",
                badge: yearlySavingsText
            )

            planCard(
                plan: .monthly,
                title: "Monthly",
                price: monthlyPrice,
                detail: "per month",
                badge: nil
            )

        }
        .padding(.horizontal, 20)
        .opacity(appeared ? 1.0 : 0)
        .offset(y: appeared ? 0 : 16)
    }

    private func planCard(plan: Plan, title: LocalizedStringKey, price: String, detail: LocalizedStringKey, badge: String?) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) {
                selectedPlan = plan
            }
        } label: {
            HStack {
                ZStack {
                    Circle()
                        .fill(selectedPlan == plan ? themeStore.mainAccentColor : Color(.separator).opacity(0.35))
                        .frame(width: 22, height: 22)

                    if selectedPlan == plan {
                        Circle()
                            .fill(themeStore.appBg)
                            .frame(width: 8, height: 8)
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(themeStore.medium(16))
                            .foregroundStyle(themeStore.mainText)

                        if let badge {
                            Text(badge)
                                .font(themeStore.bold(10))
                                .foregroundStyle(themeStore.appBg)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(themeStore.mainAccentColor))
                        }
                    }
                    Text(detail)
                        .font(themeStore.regular(13))
                        .foregroundStyle(themeStore.secondaryText)
                }

                Spacer()

                Text(price)
                    .font(themeStore.bold(18))
                    .foregroundStyle(themeStore.mainText)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: DesignRadius.small, style: .continuous)
                    .fill(
                        selectedPlan == plan
                            ? themeStore.mainAccentColor.opacity(0.14)
                            : themeStore.cardBg.opacity(0.85)
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(plan == .yearly ? "Yearly plan, \(price)" : "Monthly plan, \(price)"))
        .accessibilityAddTraits(selectedPlan == plan ? .isSelected : [])
    }

    private var startTrialButton: some View {
        VStack(spacing: 6) {
            Button {
                let today = DateFormatting.dayFormatter.string(from: Date())
                hasUsedTrial = true
                trialStartDate = today
                isPremium = true
                TrialKeychain.save(startDate: today)
                Haptics.success()
                dismiss()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "gift")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Start 7-Day Free Trial")
                }
                .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .accessibilityLabel(Text("Start 7-day free trial"))
            .accessibilityHint(Text("Activates all PRO features for 7 days"))

            Text("No credit card required")
                .font(themeStore.regular(12))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .opacity(appeared ? 1.0 : 0)
    }

    private var subscribeButton: some View {
        VStack(spacing: 8) {
            Button {
                Task { await handlePurchase() }
            } label: {
                ZStack {
                    Text("Subscribe")
                        .foregroundStyle(.clear)

                    if storeKit.isLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Subscribe")
                    }
                }
                .duo3DStyle(themeStore.mainAccentColor, isDisabled: storeKit.isLoading)
            }
            .buttonStyle(Duo3DButtonStyle())
            .disabled(storeKit.isLoading)
            .accessibilityLabel(Text(storeKit.isLoading ? "Processing" : "Subscribe"))
            .accessibilityHint(Text("Subscribe to Droword PRO"))

            if let error = purchaseError {
                Text(error)
                    .font(themeStore.regular(12))
                    .foregroundStyle(Color.accentRed)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .opacity(appeared ? 1.0 : 0)
    }

    private var activeSection: some View {
        VStack(spacing: 16) {
            VStack(spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(themeStore.mainAccentColor)
                        .frame(width: 36, height: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("PRO is active")
                            .font(themeStore.bold(17))
                            .foregroundStyle(themeStore.mainText)
                        Text("Unlimited access to all features")
                            .font(themeStore.regular(13))
                            .foregroundStyle(themeStore.secondaryText)
                    }

                    Spacer()
                }

                Rectangle()
                    .fill(themeStore.dividerColor.opacity(0.4))
                    .frame(height: 1)

                VStack(spacing: 10) {
                    subscriptionDetailRow(label: "Plan", value: activePlanName)
                    subscriptionDetailRow(label: "Price", value: activePriceString)
                    subscriptionDetailRow(label: "Renews", value: nextRenewalDateString)
                }
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
            )
            .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
            .padding(.horizontal, 16)

            Button {
                openSubscriptionManagement()
            } label: {
                HStack(spacing: 8) {
                    Text("Manage Subscription")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .bold))
                }
                .duo3DStyle(themeStore.mainAccentColor)
            }
            .buttonStyle(Duo3DButtonStyle())
            .padding(.horizontal, 16)

            Text("Subscription renews automatically. You can cancel anytime in Settings → Apple ID → Subscriptions.")
                .font(themeStore.regular(12))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.top, 4)
        }
    }

    private func handlePurchase() async {
        purchaseError = nil
        let product: Product?
        switch selectedPlan {
        case .monthly: product = storeKit.monthlyProduct
        case .yearly:  product = storeKit.yearlyProduct
        }

        guard let product else {
            purchaseError = String(localized: "Product not available. Check your connection.")
            return
        }

        do {
            let success = try await storeKit.purchase(product)
            if success {
                dismiss()
            }
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    private func subscriptionDetailRow(label: LocalizedStringKey, value: String) -> some View {
        HStack {
            Text(label)
                .font(themeStore.regular(14))
                .foregroundStyle(themeStore.secondaryText)
            Spacer()
            Text(value)
                .font(themeStore.medium(14))
                .foregroundStyle(themeStore.mainText)
        }
    }

    private var activePlanName: String {
        if storeKit.purchasedProductIDs.contains(StoreKitManager.monthlyID) {
            return String(localized: "Monthly")
        } else if storeKit.purchasedProductIDs.contains(StoreKitManager.yearlyID) {
            return String(localized: "Yearly")
        }
        return "—"
    }

    private var activePriceString: String {
        if storeKit.purchasedProductIDs.contains(StoreKitManager.monthlyID),
           let product = storeKit.monthlyProduct {
            return String(localized: "\(product.displayPrice) / month")
        } else if storeKit.purchasedProductIDs.contains(StoreKitManager.yearlyID),
                  let product = storeKit.yearlyProduct {
            return String(localized: "\(product.displayPrice) / year")
        }
        return "—"
    }

    private var nextRenewalDateString: String {
        return String(localized: "See Apple Settings")
    }

    private var subscriptionDisclosure: some View {
        Text("Payment will be charged to your Apple ID account at confirmation of purchase. Subscription automatically renews unless it is canceled at least 24 hours before the end of the current period. Your account will be charged for renewal within 24 hours prior to the end of the current period. You can manage and cancel your subscriptions in your App Store account settings.")
            .font(themeStore.regular(11))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 8)
    }

    private var legalLinks: some View {
        HStack(spacing: 4) {
            NavigationLink("Terms of Use") {
                TermsOfUseView()
                    .environmentObject(themeStore)
            }
            Text("·")
            NavigationLink("Privacy Policy") {
                PrivacyPolicyView()
                    .environmentObject(themeStore)
            }
        }
        .font(themeStore.regular(12))
        .foregroundStyle(.secondary)
        .padding(.top, 8)
    }

    private func openSubscriptionManagement() {
        if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
            UIApplication.shared.open(url)
        }
    }
}

#Preview {
    NavigationStack {
        PremiumView()
    }
    .environmentObject(ThemeStore())
}
