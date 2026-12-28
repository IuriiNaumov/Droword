import SwiftUI

struct ConjugationSheet: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var store: WordsStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppStorageKeys.isPremium) private var isPremium: Bool = false

    let wordID: UUID
    var onLimit: () -> Void = {}

    private enum Phase: Equatable {
        case loading
        case table
        case notVerb
        case failed
        case drill
        case finished
    }

    @State private var panelTitle = ""
    @State private var phase: Phase = .loading
    @State private var tenses: [ConjugationTense] = []
    @State private var drill: [ConjugationDrill.Item] = []
    @State private var drillIndex = 0
    @State private var answer = ""
    @State private var status: FormTextFieldStatus = .normal
    @State private var correctCount = 0
    @FocusState private var fieldFocused: Bool

    private var word: StoredWord? {
        store.words.first { $0.id == wordID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if phase == .loading {
                    loadingView
                } else {
                    CenteredPage(centered: phase != .table, spacing: 20) {
                        header
                    } content: {
                        content
                    }
                }
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                Group {
                    if phase == .drill, status != .normal {
                        QuizAnswerPanel(
                            outcome: status == .wrong ? .wrong : (status == .almost ? .almost : .correct),
                            title: panelTitle,
                            onContinue: next
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    } else {
                        footer
                    }
                }
                .animation(.spring(response: 0.38, dampingFraction: 0.82), value: status)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Haptics.softTap()
                        dismiss()
                    } label: {
                        CloseButtonIcon()
                    }
                    .accessibilityLabel(Text("Close"))
                }
            }
        }
        .task { await load() }
    }

    private var header: some View {
        PageTitle(
            title: Text("Conjugation"),
            subtitle: word.map { Text(verbatim: [$0.word, $0.translation].compactMap { $0 }.joined(separator: " — ")) }
        )
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text("Looking up the forms…")
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.secondaryText)
                .multilineTextAlignment(.center)
                .storyShimmer(active: !reduceMotion)
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            EmptyView()
        case .notVerb:
            message("This doesn't look like a verb, so there's nothing to conjugate.")
        case .failed:
            message("Couldn't get the forms. Check your connection and try again.")
        case .table:
            ForEach(tenses, id: \.self) { tense in
                tenseCard(tense)
            }
        case .drill:
            drillCard
        case .finished:
            VStack(spacing: 10) {
                StickerSymbol(systemName: "checkmark.circle.fill", size: 64)
                Text("\(correctCount) of \(drill.count) right")
                    .font(themeStore.bold(22))
                    .foregroundStyle(themeStore.mainText)
                Text("Forms stick after a few rounds. Come back to this verb tomorrow.")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 32)
        }
    }

    private func message(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(themeStore.regular(16))
            .foregroundStyle(themeStore.secondaryText)
            .padding(.top, 16)
    }

    private func tenseCard(_ tense: ConjugationTense) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: tense.name)
                    .font(themeStore.semibold(17))
                    .foregroundStyle(themeStore.mainText)
                if !tense.original.isEmpty, tense.original.lowercased() != tense.name.lowercased() {
                    Text(verbatim: tense.original)
                        .font(themeStore.regular(14))
                        .foregroundStyle(themeStore.secondaryText)
                }
            }
            VStack(spacing: 0) {
                ForEach(Array(tense.rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 {
                        Divider().overlay(themeStore.dividerColor)
                    }
                    HStack(alignment: .firstTextBaseline) {
                        Text(verbatim: row.person)
                            .font(themeStore.regular(15))
                            .foregroundStyle(themeStore.secondaryText)
                            .frame(minWidth: 96, alignment: .leading)
                        Text(verbatim: row.form)
                            .font(themeStore.semibold(16))
                            .foregroundStyle(themeStore.mainText)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(DesignSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cleanCard(themeStore: themeStore)
    }

    private var drillCard: some View {
        let item = drill[drillIndex]
        return VStack(alignment: .leading, spacing: 14) {
            Text("\(drillIndex + 1) of \(drill.count)")
                .font(themeStore.medium(13))
                .foregroundStyle(themeStore.secondaryText)
            Text(verbatim: item.tense)
                .font(themeStore.medium(15))
                .foregroundStyle(themeStore.secondaryText)
            Text(verbatim: item.person)
                .font(themeStore.bold(26))
                .foregroundStyle(themeStore.mainText)
            FormTextField(
                title: String(localized: "Type the form"),
                text: $answer,
                status: status,
                isDisabled: status != .normal,
                autocapitalization: .never,
                disableAutocorrection: true,
                submitLabel: .go,
                onSubmit: check,
                externalFocus: $fieldFocused
            )
            if status == .wrong || status == .almost {
                HStack(spacing: 10) {
                    Text(verbatim: item.form)
                        .font(themeStore.medium(16))
                        .foregroundStyle(themeStore.successStrong.inkTone)
                    Spacer(minLength: 0)
                    StatusMark(kind: .correct, tint: themeStore.successStrong)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, 18)
                .background(
                    RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous)
                        .fill(themeStore.successSoft)
                )
            }
        }
        .onAppear { fieldFocused = true }
    }

    @ViewBuilder
    private var footer: some View {
        Group {
            switch phase {
            case .table:
                Button(action: startDrill) {
                    Text("Practice these forms")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
            case .drill:
                Button(action: check) {
                    Text("Check")
                        .duo3DStyle(themeStore.mainAccentColor, isDisabled: status == .normal && answer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .buttonStyle(Duo3DButtonStyle())
                .disabled(status == .normal && answer.trimmingCharacters(in: .whitespaces).isEmpty)
            case .finished:
                VStack(spacing: DesignSpacing.buttonGap) {
                    Button(action: startDrill) {
                        Text("Once more")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    Button {
                        phase = .table
                    } label: {
                        Text("Back to the table")
                            .duo3DSecondaryStyle()
                    }
                    .buttonStyle(Duo3DButtonStyle())
                }
            case .failed:
                Button {
                    Task { await load() }
                } label: {
                    Text("Try Again")
                        .duo3DStyle(themeStore.mainAccentColor)
                }
                .buttonStyle(Duo3DButtonStyle())
            case .loading, .notVerb:
                EmptyView()
            }
        }
        .padding(.horizontal, DesignSpacing.screenInset)
        .padding(.bottom, 8)
        .background(themeStore.appBg.opacity(phase == .loading || phase == .notVerb ? 0 : 1))
    }

    private func load() async {
        guard let word else { return }
        if let cached = word.conjugations, !cached.isEmpty {
            tenses = cached
            phase = .table
            return
        }
        guard isPremium || DailyLimitsManager.canTranslate else {
            dismiss()
            onLimit()
            return
        }
        phase = .loading
        do {
            let result = try await ClaudeConjugate.fetch(
                word: word.word,
                translation: word.translation,
                learningLanguage: word.fromLanguage,
                nativeLanguage: languageStore.nativeLanguage,
                level: languageStore.learningLevel
            )
            if !isPremium {
                DailyLimitsManager.recordTranslation()
            }
            guard result.isVerb, !result.tenses.isEmpty else {
                phase = .notVerb
                return
            }
            var updated = word
            updated.conjugations = result.tenses
            store.update(updated)
            tenses = result.tenses
            Analytics.track("conjugation_opened")
            withAnimation(.easeOut(duration: 0.25)) { phase = .table }
        } catch {
            phase = .failed
        }
    }

    private func startDrill() {
        drill = ConjugationDrill.items(from: tenses)
        guard !drill.isEmpty else { return }
        drillIndex = 0
        correctCount = 0
        answer = ""
        status = .normal
        Haptics.buttonPress()
        Analytics.track("conjugation_drill")
        phase = .drill
    }

    private func check() {
        guard phase == .drill, status == .normal else { return }
        switch ConjugationDrill.grade(answer, item: drill[drillIndex]) {
        case .normal:
            return
        case .correct:
            panelTitle = DuoChaosCopy.correct()
            status = .correct
            correctCount += 1
            Haptics.quizCorrect(streak: correctCount)
        case .almost:
            panelTitle = DuoChaosCopy.almost()
            status = .almost
            correctCount += 1
            Haptics.quizAlmost()
        case .wrong:
            panelTitle = DuoChaosCopy.wrongReveal(drill[drillIndex].form)
            status = .wrong
            Haptics.quizWrong()
        }
    }

    private func next() {
        if drillIndex + 1 < drill.count {
            drillIndex += 1
            answer = ""
            status = .normal
            fieldFocused = true
        } else {
            StudyActivityStore.shared.recordStudy()
            Haptics.success()
            withAnimation(.easeOut(duration: 0.25)) { phase = .finished }
        }
    }
}
