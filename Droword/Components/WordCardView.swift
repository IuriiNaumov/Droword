import SwiftUI
import AVFoundation
import UIKit

extension Notification.Name {
    static let dismissReactionPicker = Notification.Name("dismissReactionPicker")
    static let exitDictionarySelect = Notification.Name("exitDictionarySelect")
}

struct WordCardView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var store: WordsStore
    @Environment(\.colorScheme) private var colorScheme

    let word: String
    let translation: String?
    let type: String?
    let example: String?
    let transcription: String?
    let comment: String?
    let explanation: String?
    let breakdown: String?
    let tag: String?
    let collocations: [String]
    let synonyms: [String]
    let antonyms: [String]
    let reaction: String?
    let storedWord: StoredWord?
    let forms: [String]
    let isAdding: Bool
    let onDelete: (() -> Void)?
    let onReaction: ((String?) -> Void)?
    let onAdd: (() -> Void)?
    let onSkip: (() -> Void)?
    var expanded: Binding<Bool>?

    static let availableReactions = ["❤️", "👍", "🔥", "⭐️", "🤔", "😅"]

    init(word: String, translation: String?, type: String?, example: String?, transcription: String?, comment: String?, explanation: String?, breakdown: String?, tag: String?, collocations: [String] = [], synonyms: [String] = [], antonyms: [String] = [], mnemonic _: String? = nil, reaction: String? = nil, storedWord: StoredWord? = nil, forms: [String] = [], isAdding: Bool = false, onDelete: (() -> Void)? = nil, onReaction: ((String?) -> Void)? = nil, onAdd: (() -> Void)? = nil, onSkip: (() -> Void)? = nil, expanded: Binding<Bool>? = nil) {
        self.word = word
        self.translation = translation
        self.type = type
        self.example = example
        self.transcription = transcription
        self.comment = comment
        self.explanation = explanation
        self.breakdown = breakdown
        self.tag = tag
        self.collocations = collocations
        self.synonyms = synonyms
        self.antonyms = antonyms
        self.reaction = reaction
        self.storedWord = storedWord
        self.forms = forms
        self.isAdding = isAdding
        self.onDelete = onDelete
        self.onReaction = onReaction
        self.onAdd = onAdd
        self.onSkip = onSkip
        self.expanded = expanded
    }

    private var allowsFocusActions: Bool {
        storedWord != nil || onReaction != nil
    }

    @State private var cardID = UUID()
    @State private var expandedFallback = true

    private var isExpanded: Bool {
        expanded?.wrappedValue ?? expandedFallback
    }
    @State private var isPlaying = false
    @State private var isHoldingAudio = false
    @State private var holdStartedAt: Date?
    @State private var ignoreCardTapUntil: Date?
    @State private var showReactionPicker = false
    @State private var showEmojiKeyboard = false
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false
    @AppStorage(DailyLimitsManager.ttsKey) private var ttsUsedToday: Int = 0
    @State private var limitKind: DailyLimitKind?
    @State private var voiceLimitPending = false
    @State private var showShareSheet = false
    @State private var shareImage: UIImage?
    @State private var showEditWord = false
    @State private var conjugationWordID: ConjugationTarget?
    @ObservedObject private var network = NetworkMonitor.shared

    private var pickerReactions: [String] {
        guard let reaction = reaction, !Self.availableReactions.contains(reaction) else {
            return Self.availableReactions
        }
        return [reaction] + Self.availableReactions
    }

    var body: some View {
        cardContent
            .overlay(alignment: .topTrailing) {
                if let reaction = reaction {
                    Button {
                        openReactionPicker()
                    } label: {
                        Text(reaction)
                            .font(.system(size: DesignChip.emoji))
                            .frame(width: DesignChip.circle, height: DesignChip.circle)
                            .background(
                                Circle()
                                    .fill(colorScheme == .dark ? themeStore.accentBlue : themeStore.accentBlueSoft)
                            )
                    }
                    .buttonStyle(ReactionButtonStyle())
                    .offset(x: 8, y: -22)
                    .zIndex(20)
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.2, anchor: .center).combined(with: .opacity),
                        removal: .scale(scale: 0.6).combined(with: .opacity)
                    ))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("\(word), \(translation ?? "")"))
            .accessibilityHint(Text("Double tap for heart. Press and hold for reactions and actions"))
        .animation(.spring(response: 0.4, dampingFraction: 0.58), value: reaction)
        .animation(.spring(response: 0.32, dampingFraction: 0.72), value: showReactionPicker)
        .padding(.top, reaction != nil ? 14 : 12)
        .padding(.bottom, 0)
        .zIndex(reaction != nil ? 5 : 0)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.22, maximumDistance: 12)
                .onEnded { _ in
                    guard allowsFocusActions else { return }
                    openReactionPicker(strongHaptic: true)
                }
        )
        .onTapGesture(count: 2) {
            guard onReaction != nil else { return }
            if let until = ignoreCardTapUntil, Date() < until { return }

            NotificationCenter.default.post(name: .dismissReactionPicker, object: cardID)
            let heart = "❤️"
            if reaction == heart {
                Haptics.softTap()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.7)) {
                    onReaction?(nil)
                }
            } else {
                Haptics.success()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.7)) {
                    onReaction?(heart)
                }
            }
        }
        .onTapGesture {
            if let until = ignoreCardTapUntil, Date() < until { return }

            NotificationCenter.default.post(name: .dismissReactionPicker, object: cardID)
            if isExpanded {
                Haptics.cardCollapse()
            } else {
                Haptics.cardExpand()
            }
            withAnimation(DesignMotion.card) {
                if let expanded {
                    expanded.wrappedValue.toggle()
                } else {
                    expandedFallback.toggle()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dismissReactionPicker)) { note in
            guard showReactionPicker else { return }
            if let senderID = note.object as? UUID, senderID == cardID { return }
            closeReactionPicker()
        }
        .onDisappear {
            showReactionPicker = false
            showEmojiKeyboard = false
        }
        .onAppear {
            TTSPlayer.prefetch(word, language: storedWord?.fromLanguage)
        }
        .task(id: storedWord?.id) {
            guard let id = storedWord?.id else { return }
            store.scheduleFormLookup(id: id)
        }
        .dailyLimitCover($limitKind)
        .onChange(of: voiceLimitPending) { _, pending in
            guard pending else { return }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.6))
                var waited = 0
                while isPlaying, waited < 40 {
                    try? await Task.sleep(for: .seconds(0.25))
                    waited += 1
                }
                guard voiceLimitPending else { return }
                voiceLimitPending = false
                limitKind = .voice
            }
        }
        .fullScreenCover(isPresented: $showReactionPicker) {
            WordCardFocusOverlay(
                word: word,
                translation: translation,
                type: type,
                tag: tag,
                reactions: pickerReactions,
                currentReaction: reaction,
                canEdit: storedWord != nil,
                canShare: storedWord != nil,
                canDelete: onDelete != nil,
                allowsReactions: onReaction != nil,
                onReaction: { emoji in
                    if reaction == emoji {
                        Haptics.softTap()
                        onReaction?(nil)
                    } else {
                        Haptics.success()
                        onReaction?(emoji)
                    }
                    closeReactionPicker()
                },
                onCustomReaction: {
                    Haptics.softTap()
                    showEmojiKeyboard = true
                },
                onCopy: {
                    UIPasteboard.general.string = word
                    closeReactionPicker()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        NotificationCenter.default.post(name: .copiedToClipboard, object: nil)
                    }
                },
                onCopyTranslation: {
                    guard let translation, !translation.isEmpty else { return }
                    UIPasteboard.general.string = translation
                    closeReactionPicker()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        NotificationCenter.default.post(name: .copiedToClipboard, object: nil)
                    }
                },
                onCopyAll: {
                    closeReactionPicker()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        copyAllFields()
                    }
                },
                onShare: {
                    closeReactionPicker()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        shareWord()
                    }
                },
                onEdit: {
                    closeReactionPicker()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        showEditWord = true
                    }
                },
                onDelete: {
                    closeReactionPicker()
                    Haptics.warning()
                    onDelete?()
                },
                onDismiss: {
                    closeReactionPicker()
                }
            )
            .environmentObject(themeStore)
            .presentationBackground(.clear)
            .overlay {
                EmojiKeyboardField(isPresented: $showEmojiKeyboard) { emoji in
                    Haptics.success()
                    onReaction?(emoji)
                    closeReactionPicker()
                }
                .frame(width: 0, height: 0)
                .opacity(0)
            }
        }
        .sheet(item: $conjugationWordID) { target in
            ConjugationSheet(wordID: target.id) {
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.4))
                    limitKind = .aiCards
                }
            }
            .environmentObject(store)
            .environmentObject(themeStore)
            .tint(themeStore.mainAccentColor)
        }
        .sheet(isPresented: $showEditWord) {
            if let storedWord {
                EditWordView(word: storedWord)
                    .environmentObject(themeStore)
                    .environmentObject(store)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .modernSheet()
            }
        }
    }

    private func openReactionPicker(strongHaptic: Bool = false) {
        ignoreCardTapUntil = Date().addingTimeInterval(0.55)
        if strongHaptic {
            Haptics.heavyImpact()
        } else {
            Haptics.open()
        }
        NotificationCenter.default.post(name: .dismissReactionPicker, object: cardID)
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            showReactionPicker = true
        }
    }

    private func closeReactionPicker() {
        showEmojiKeyboard = false
        showReactionPicker = false
    }

    private func copyAllFields() {
        var parts: [String] = [word]
        if let transcription = transcription, !transcription.isEmpty { parts.append(transcription) }
        if let translation = translation, !translation.isEmpty { parts.append(translation) }
        if let type = type, !type.isEmpty { parts.append(WordTypeLabel.display(type).capitalized) }
        if let example = example, !example.isEmpty { parts.append(example) }
        if let explanation = explanation, !explanation.isEmpty { parts.append(explanation) }
        if let comment = comment, !comment.isEmpty { parts.append(comment) }
        UIPasteboard.general.string = parts.joined(separator: "\n")
        NotificationCenter.default.post(name: .copiedToClipboard, object: nil)
    }

    private var conjugationAction: (() -> Void)? {
        guard let id = storedWord?.id, onAdd == nil, VerbDetector.isVerb(type: type) else { return nil }
        return {
            ignoreCardTapUntil = Date().addingTimeInterval(0.45)
            conjugationWordID = ConjugationTarget(id: id)
        }
    }

    private var cardContent: some View {
        WordCardFace(
            word: word,
            translation: translation,
            type: type,
            example: isExpanded ? example.flatMap { $0.isEmpty ? nil : highlightedSentence($0) } : nil,
            transcription: transcription,
            comment: comment,
            explanation: explanation,
            breakdown: breakdown,
            tag: tag,
            collocations: collocations,
            synonyms: synonyms,
            antonyms: antonyms,
            context: liveContext,
            isExpanded: isExpanded,
            isAdding: isAdding,
            onAdd: onAdd.map { add in
                {
                    ignoreCardTapUntil = Date().addingTimeInterval(0.45)
                    withAnimation(.spring()) {
                        add()
                    }
                }
            },
            onSkip: onSkip.map { skip in
                {
                    ignoreCardTapUntil = Date().addingTimeInterval(0.45)
                    withAnimation(.easeInOut) {
                        skip()
                    }
                }
            },
            onConjugation: conjugationAction
        ) {
            wavesControl
                .accessibilityElement()
                .accessibilityLabel(Text("Play pronunciation"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    guard canSpeakWord else { return }
                    playAudio()
                }
        }
    }

    private var wavesControl: some View {
        SoundWavesView(isPlaying: isPlaying, locked: voiceLocked)
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
            .opacity(canSpeakWord ? 1 : 0.35)
            .allowsHitTesting(canSpeakWord)
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard canSpeakWord, !voiceLocked else { return }
                        guard !isHoldingAudio else { return }
                        ignoreCardTapUntil = Date().addingTimeInterval(0.45)
                        holdStartedAt = Date()
                        isHoldingAudio = true
                        TTSPlayer.beginHold(
                            word: word,
                            language: storedWord?.fromLanguage,
                            isPremium: isPremium,
                            onNeedsPremium: { limitKind = .voice },
                            onUsedLastFree: { voiceLimitPending = true },
                            onPlayingChanged: { isPlaying = $0 }
                        )
                    }
                    .onEnded { _ in
                        ignoreCardTapUntil = Date().addingTimeInterval(0.45)
                        if voiceLocked, !isHoldingAudio {
                            Haptics.softTap()
                            limitKind = .voice
                            return
                        }
                        guard isHoldingAudio else { return }
                        let elapsed = Date().timeIntervalSince(holdStartedAt ?? Date())
                        isHoldingAudio = false
                        holdStartedAt = nil
                        TTSPlayer.endHold(onPlayingChanged: { isPlaying = $0 })
                        if elapsed < 0.22 {
                            playAudio()
                        }
                    }
            )
            .accessibilityLabel(Text("Pronunciation"))
            .accessibilityHint(
                Text(!canSpeakWord
                     ? "Needs an internet connection"
                     : voiceLocked
                        ? "Free voice is used up for today"
                        : "Tap to play, or hold to hear while pressed")
            )
    }

    private var voiceLocked: Bool {
        _ = ttsUsedToday
        return DailyLimitsManager.isTTSLocked(for: word, isPremium: isPremium)
    }

    private var canSpeakWord: Bool {
        TTSPlayer.canPlay(word: word, online: network.isConnected, language: storedWord?.fromLanguage)
    }

    private func playAudio() {
        guard canSpeakWord else { return }
        TTSPlayer.play(
            word: word,
            language: storedWord?.fromLanguage,
            isPremium: isPremium,
            onNeedsPremium: { limitKind = .voice },
            onUsedLastFree: { voiceLimitPending = true },
            onPlayingChanged: { isPlaying = $0 }
        )
    }

    private func shareWord() {
        guard let stored = storedWord else { return }
        Haptics.softTap()

        let link = SharedWordLink.url(for: stored)
        guard let image = ShareWordCardView.renderImage(for: stored, themeStore: themeStore, link: link) else { return }

        let text = "\(stored.word) — \(stored.translation ?? "")"
        var items: [Any] = [image, text]
        Analytics.track("word_shared")
        if let link {
            items.append(link)
        }

        let ac = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let root = windowScene.keyWindow?.rootViewController {
            if let popover = ac.popoverPresentationController {
                popover.sourceView = root.view
                popover.sourceRect = CGRect(x: root.view.bounds.midX, y: root.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            root.present(ac, animated: true)
        }
    }

    private var liveContext: String? {
        if let id = storedWord?.id, let live = store.words.first(where: { $0.id == id }) {
            return live.context
        }
        return storedWord?.context
    }

    private var resolvedForms: [String] {
        if let id = storedWord?.id,
           let live = store.words.first(where: { $0.id == id }) {
            return live.forms
        }
        if let stored = storedWord, !stored.forms.isEmpty {
            return stored.forms
        }
        return forms
    }

    private func highlightedSentence(_ sentence: String) -> AttributedString {
        WordCardFace<EmptyView>.highlightedExample(sentence, word: word, forms: resolvedForms, themeStore: themeStore)
    }
}

private struct WordCardFocusOverlay: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme

    let word: String
    let translation: String?
    let type: String?
    let tag: String?
    let reactions: [String]
    let currentReaction: String?
    let canEdit: Bool
    let canShare: Bool
    let canDelete: Bool
    let allowsReactions: Bool

    let onReaction: (String) -> Void
    let onCustomReaction: () -> Void
    let onCopy: () -> Void
    let onCopyTranslation: () -> Void
    let onCopyAll: () -> Void
    let onShare: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onDismiss: () -> Void

    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black
                .opacity(appeared ? (colorScheme == .dark ? 0.55 : 0.28) : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(spacing: 14) {
                if allowsReactions {
                    ReactionPickerBar(
                        reactions: reactions,
                        current: currentReaction,
                        onSelect: onReaction,
                        onCustom: onCustomReaction
                    )
                    .scaleEffect(appeared ? 1 : 0.88)
                    .opacity(appeared ? 1 : 0)
                }

                collapsedCard
                    .scaleEffect(appeared ? 1 : 0.94)
                    .opacity(appeared ? 1 : 0)

                actionMenu
                    .frame(maxWidth: 260, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .scaleEffect(appeared ? 1 : 0.94)
                    .opacity(appeared ? 1 : 0)
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: 420)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.spring(response: 0.17, dampingFraction: 0.78)) {
                appeared = true
            }
        }
    }

    private var collapsedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let tag, !tag.isEmpty {
                TagBadge(text: tag)
            }

            Text(word)
                .font(themeStore.semibold(24))
                .tracking(themeStore.isPixel ? 0 : -0.2)
                .foregroundStyle(themeStore.mainText)
                .lineLimit(2)

            if let type, !type.isEmpty {
                Text(WordTypeLabel.display(type).capitalized)
                    .font(themeStore.regular(14))
                    .foregroundStyle(themeStore.secondaryText)
            }

            if let translation, !translation.isEmpty {
                Text(translation)
                    .font(themeStore.medium(18))
                    .foregroundStyle(themeStore.mainText)
                    .lineLimit(2)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                .fill(themeStore.isGlass ? Color.clear : themeStore.cardBg)
        )
        .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
        .modifier(GlassCardModifier(isGlass: themeStore.isGlass, cornerRadius: themeStore.cardRadius))
        .pixelFrame(themeStore)
        .shadow(color: themeStore.isPixel ? .clear : .black.opacity(0.16), radius: themeStore.isPixel ? 0 : 20, y: themeStore.isPixel ? 0 : 10)
    }

    private var actionMenu: some View {
        VStack(spacing: 0) {
            menuRow(title: "Copy word", systemImage: "doc.on.doc", action: onCopy)

            if !(translation ?? "").isEmpty {
                menuDivider
                menuRow(title: "Copy translation", systemImage: "character.textbox", action: onCopyTranslation)
            }

            menuDivider
            menuRow(title: "Copy all", systemImage: "square.on.square", action: onCopyAll)

            if canShare {
                menuDivider
                menuRow(title: "Share", systemImage: "square.and.arrow.up", action: onShare)
            }

            if canEdit {
                menuDivider
                menuRow(title: "Edit", systemImage: "square.and.pencil", action: onEdit)
            }

            if canDelete {
                menuDivider
                menuRow(title: "Delete", systemImage: "trash", destructive: true, action: onDelete)
            }
        }
        .modifier(FocusPanel(shape: .roundedRect(themeStore.cardRadius)))
    }

    private var menuDivider: some View {
        Rectangle()
            .fill(themeStore.dividerColor.opacity(0.5))
            .frame(height: 1)
            .padding(.leading, 18)
    }

    private func menuRow(
        title: LocalizedStringKey,
        systemImage: String,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(title)
                    .font(themeStore.regular(17))
                    .foregroundStyle(destructive ? themeStore.accentRed : themeStore.mainText)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Image(systemName: systemImage)
                    .font(.system(size: 17, weight: .regular))
                    .symbolRenderingMode(.monochrome)
                    .foregroundStyle(destructive ? themeStore.accentRed : themeStore.mainText)
                    .frame(width: 24, alignment: .trailing)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle(scale: 0.98))
    }
}

private struct FocusPanel: ViewModifier {
    let shape: GlassShapeStyle

    private var clip: AnyShape {
        switch shape {
        case .roundedRect(let radius): return AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        case .capsule: return AnyShape(Capsule())
        case .circle: return AnyShape(Circle())
        }
    }

    func body(content: Content) -> some View {
        content
            .clipShape(clip)
            .drowordGlassEffect(in: shape, interactive: true)
            .shadow(color: Color.black.opacity(0.14), radius: 20, y: 10)
    }
}

private struct ReactionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.82 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
    }
}

private struct ReactionPickerBar: View {
    let reactions: [String]
    let current: String?
    let onSelect: (String) -> Void
    let onCustom: () -> Void

    @EnvironmentObject private var themeStore: ThemeStore
    @State private var appeared = false

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(reactions.enumerated()), id: \.element) { index, emoji in
                Button {
                    onSelect(emoji)
                } label: {
                    Text(emoji)
                        .font(.system(size: 28))
                        .padding(4)
                        .background(
                            Circle()
                                .fill(current == emoji ? themeStore.mainAccentColor.opacity(0.16) : Color.clear)
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(current == emoji ? themeStore.mainAccentColor : Color.clear, lineWidth: 2)
                        )
                }
                .buttonStyle(ReactionButtonStyle())
                .scaleEffect(appeared ? 1 : 0.2)
                .opacity(appeared ? 1 : 0)
                .animation(cascade(index), value: appeared)
            }

            Button {
                onCustom()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(themeStore.secondaryText)
                    .frame(width: 36, height: 36)
                    .background(
                        Circle()
                            .fill(themeStore.mainText.opacity(0.08))
                    )
            }
            .buttonStyle(ReactionButtonStyle())
            .scaleEffect(appeared ? 1 : 0.2)
            .opacity(appeared ? 1 : 0)
            .animation(cascade(reactions.count), value: appeared)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .modifier(FocusPanel(shape: .capsule))
        .onAppear { appeared = true }
    }

    private func cascade(_ index: Int) -> Animation {
        .spring(response: 0.17, dampingFraction: 0.6)
        .delay(Double(index) * 0.018)
    }
}

#Preview {
    VStack(spacing: 20) {

        WordCardView(
            word: "Sabroso",
            translation: "Вкусный",
            type: "adjective",
            example: "Este plato es muy sabroso y delicioso.",
            transcription: nil,
            comment: "Мое любимое слово!",
            explanation: "Используется для описания вкусной еды или напитков.",
            breakdown: "Происходит от sabor (вкус) + -oso (обладающий качеством)",
            tag: "Suggested",
            reaction: "😅",
            onDelete: {}
        )

        WordCardView(
            word: "Chido",
            translation: "Круто",
            type: "adjective",
            example: "La fiesta estuvo chido y divertida.",
            transcription: nil,
            comment: nil,
            explanation: "Мексиканский разговорный термин, означающий что-то классное или приятное.",
            breakdown: nil,
            tag: "Slang",
            onDelete: {}
        )

        WordCardView(
            word: "食べ物",
            translation: "Еда",
            type: "noun",
            example: "この食べ物はとてもおいしいです。",
            transcription: nil,
            comment: nil,
            explanation: "Общее слово для обозначения еды или продуктов питания.",
            breakdown: "食 (есть) + べる (глагольная основа) + 物 (вещь) — буквально: 'то, что едят'",
            tag: "Chat",
            onDelete: {}
        )

    }
    .padding()
    .environmentObject(ThemeStore())
    .environmentObject(WordsStore())
}

#Preview("Focus") {
    WordCardFocusOverlay(
        word: "Sabroso",
        translation: "Вкусный",
        type: "adjective",
        tag: "Food",
        reactions: WordCardView.availableReactions,
        currentReaction: "🔥",
        canEdit: true,
        canShare: true,
        canDelete: true,
        allowsReactions: true,
        onReaction: { _ in },
        onCustomReaction: {},
        onCopy: {},
        onCopyTranslation: {},
        onCopyAll: {},
        onShare: {},
        onEdit: {},
        onDelete: {},
        onDismiss: {}
    )
    .background(Color(.systemGroupedBackground))
    .environmentObject(ThemeStore())
}

private struct ConjugationTarget: Identifiable {
    let id: UUID
}
