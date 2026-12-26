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

    private var trialDaysRemaining: Int? {
        guard !storeKit.isPurchased, hasUsedTrial else { return nil }
        return TrialPeriod.daysRemaining(startDay: trialStartDate)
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

    private var featureRows: [FeatureRow] { [
        FeatureRow(feature: .pathSteps, free: "1 / day", pro: "Unlimited"),
        FeatureRow(feature: .mistakeDrills, free: "AI cards", pro: "Unlimited"),
        FeatureRow(feature: .levelCheck, free: "Monthly", pro: "Any time"),
        FeatureRow(feature: .translations, free: "\(DailyLimitsManager.maxFreeTranslations) / day", pro: "Unlimited"),
        FeatureRow(feature: .voice, free: "\(DailyLimitsManager.maxFreeTTS) / day", pro: "Unlimited"),
        FeatureRow(feature: .suggestions, free: "\(DailyLimitsManager.maxFreeSuggestionFetches) / day", pro: "Unlimited"),
        FeatureRow(feature: .stories, free: "\(DailyLimitsManager.maxFreeStories) / day", pro: "Unlimited"),
        FeatureRow(feature: .scans, free: "\(DailyLimitsManager.maxFreePhotoScans) / day", pro: "Unlimited"),
        FeatureRow(feature: .themes, free: "Default only", pro: "All themes"),
        FeatureRow(feature: .seasonal, free: "—", pro: "All effects"),
    ] }

    private var isOnTrial: Bool {
        isPremium && !storeKit.isPurchased
    }

    private var showsPurchase: Bool {
        !isPremium || isOnTrial
    }

    var body: some View {
        Group {
            if asWall {
                NavigationStack {
                    premiumContent
                        .toolbar {
                            ToolbarItem(placement: .navigationBarLeading) {
                                CloseButton()
                                    .opacity(selectedFeature == nil ? 1 : 0.4)
                                    .allowsHitTesting(selectedFeature == nil)
                            }
                        }
                }
            } else {
                premiumContent
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            SettingsBackButton()
                                .opacity(selectedFeature == nil ? 1 : 0.4)
                                .allowsHitTesting(selectedFeature == nil)
                        }
                    }
                    .navigationBarBackButtonHidden(true)
                    .enableSwipeBack(selectedFeature == nil)
            }
        }
        .onAppear {
            Analytics.track("paywall_shown", ["wall": asWall ? "1" : "0"])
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
                    GeometryReader { geo in
                        VStack(spacing: 0) {
                            themeStore.appBg
                                .frame(height: geo.safeAreaInsets.top)
                            Spacer(minLength: 0)
                        }
                        .ignoresSafeArea()
                    }
                    .allowsHitTesting(false)
                    .transition(.identity)
                }
            }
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

    private var pinnedCTA: some View {
        VStack(spacing: 8) {
            if !isPremium && !hasUsedTrial {
                startTrialButton
            } else {
                subscribeButton(primary: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            VStack(spacing: 0) {
                LinearGradient(colors: [themeStore.appBg.opacity(0), themeStore.appBg], startPoint: .top, endPoint: .bottom)
                    .frame(height: 20)
                themeStore.appBg
            }
            .padding(.top, -20)
            .ignoresSafeArea(edges: .bottom)
        }
        .iPadContentWidth(600)
        .opacity(appeared ? 1.0 : 0)
    }

    private var premiumScroll: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                headerSection
                    .padding(.top, 28)

                if isPremium {
                    proActiveFeatures
                        .padding(.top, 32)

                    if isOnTrial {
                        sectionTitle("Keep PRO after the trial")
                            .padding(.top, 32)
                        plansSection
                            .padding(.top, 12)
                        restorePurchasesButton
                            .padding(.top, 16)
                        subscriptionDisclosure
                        legalLinks
                    } else {
                        activeSection
                            .padding(.top, 32)
                    }
                } else {
                    comparisonSection
                        .padding(.top, 32)

                    if !hasUsedTrial {
                        HStack {
                            VStack { Divider() }
                            Text("or subscribe")
                                .font(themeStore.regular(13))
                                .foregroundStyle(themeStore.secondaryText)
                            VStack { Divider() }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 28)
                    }

                    plansSection
                        .padding(.top, hasUsedTrial ? 28 : 16)

                    if !hasUsedTrial {
                        subscribeButton(primary: false)
                            .padding(.horizontal, 20)
                            .padding(.top, 16)
                    }

                    restorePurchasesButton
                        .padding(.top, 16)

                    subscriptionDisclosure

                    legalLinks
                }
            }
            .padding(.bottom, 24)
            .iPadContentWidth(600)
        }
        .overlay(alignment: .top) {
            LinearGradient(colors: [themeStore.appBg, themeStore.appBg.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: 18)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .toolbarBackground(themeStore.appBg, for: .navigationBar)
        .toolbarBackground(selectedFeature == nil ? .visible : .hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsPurchase {
                pinnedCTA
            }
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(themeStore.bold(20))
            .foregroundStyle(themeStore.mainText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
    }

    private func featurePlaque(_ feature: ProFeature) -> some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                ProFeaturePlaque(initial: feature) {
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
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.88)) {
            selectedFeature = feature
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
                        .font(themeStore.display(26))
                        .foregroundStyle(themeStore.mainText)
                }
                .scaleEffect(appeared ? 1.0 : 0.92)
                .opacity(appeared ? 1.0 : 0)

                if let days = trialDaysRemaining {
                    Text("Trial · \(days) days left", comment: "PRO trial countdown")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                } else {
                    Text("Your level grows faster")
                        .font(themeStore.regular(15))
                        .foregroundStyle(themeStore.secondaryText)
                }
            } else {
                proBadge
                    .scaleEffect(appeared ? 1.0 : 0.92)
                    .opacity(appeared ? 1.0 : 0)

                Text("Your level grows faster")
                    .font(themeStore.display(28))
                    .foregroundStyle(themeStore.mainText)
                    .multilineTextAlignment(.center)

                Text("Unlimited path steps, drills on your mistakes, and AI cards")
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
                        row.feature.titleText(accent: themeStore.mainAccentColor)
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
                titlePrefix: "Grow",
                titleAccent: "faster",
                rows: [
                    (.pathSteps, "Your path", "As many 2-minute steps as you want"),
                    (.mistakeDrills, "Mistake drills", "Fix what keeps tripping you up"),
                    (.levelCheck, "Level check", "Check your level any time")
                ]
            )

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
                    (.themes, "All themes", "Green Owl, Liquid Glass, 8-bit"),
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
                            (row.feature == .pathSteps ? row.feature.titleText(accent: themeStore.mainAccentColor) : Text(row.title))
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
            Haptics.selection()
            withAnimation(.easeOut(duration: 0.2)) {
                selectedPlan = plan
            }
        } label: {
            HStack {
                ZStack {
                    Circle()
                        .strokeBorder(selectedPlan == plan ? themeStore.mainAccentColor : themeStore.secondaryText.opacity(0.35), lineWidth: 2)
                        .background(Circle().fill(selectedPlan == plan ? themeStore.mainAccentColor : Color.clear))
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
                                .font(themeStore.bold(12))
                                .foregroundStyle(.white)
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
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .fill(selectedPlan == plan ? themeStore.mainAccentColor.opacity(0.1) : themeStore.cardBg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                    .strokeBorder(selectedPlan == plan ? themeStore.mainAccentColor : Color.clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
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
                Analytics.track("trial_started")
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
                .foregroundStyle(themeStore.secondaryText)
        }
    }

    private var restorePurchasesButton: some View {
        Button {
            Task { await storeKit.restorePurchases() }
        } label: {
            if storeKit.isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Text("Restore purchases")
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
        .disabled(storeKit.isLoading)
        .accessibilityLabel(Text("Restore purchases"))
    }

    private var selectedPlanPrice: String {
        switch selectedPlan {
        case .yearly:
            guard let product = storeKit.yearlyProduct else { return "" }
            return String(localized: "\(product.displayPrice) / year")
        case .monthly:
            guard let product = storeKit.monthlyProduct else { return "" }
            return String(localized: "\(product.displayPrice) / month")
        }
    }

    private func subscribeButton(primary: Bool) -> some View {
        VStack(spacing: 6) {
            Button {
                Task { await handlePurchase() }
            } label: {
                ZStack {
                    Text("Subscribe")
                        .foregroundStyle(.clear)

                    if storeKit.isLoading {
                        ProgressView()
                            .tint(primary ? .white : themeStore.mainText)
                    } else {
                        Text("Subscribe")
                    }
                }
                .modifier(SubscribeLabelStyle(primary: primary, isLoading: storeKit.isLoading))
            }
            .buttonStyle(Duo3DButtonStyle())
            .disabled(storeKit.isLoading)
            .accessibilityLabel(Text(storeKit.isLoading ? "Processing" : "Subscribe"))
            .accessibilityHint(Text("Subscribe to Droword PRO"))

            if primary, !selectedPlanPrice.isEmpty {
                Text(selectedPlanPrice)
                    .font(themeStore.regular(12))
                    .foregroundStyle(themeStore.secondaryText)
            }

            if let error = purchaseError {
                Text(error)
                    .font(themeStore.regular(12))
                    .foregroundStyle(themeStore.errorStrong)
                    .multilineTextAlignment(.center)
            }
        }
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

private struct SubscribeLabelStyle: ViewModifier {
    @EnvironmentObject private var themeStore: ThemeStore
    let primary: Bool
    let isLoading: Bool

    func body(content: Content) -> some View {
        if primary {
            content.duo3DStyle(themeStore.mainAccentColor, isDisabled: isLoading)
        } else {
            content.duo3DSecondaryStyle()
        }
    }
}
