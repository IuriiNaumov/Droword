import SwiftUI

struct ConjugationSheet: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var languageStore: LanguageStore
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

    private struct DrillItem: Equatable {
        let tense: String
        let person: String
        let form: String
    }

    @State private var phase: Phase = .loading
    @State private var tenses: [ConjugationTense] = []
    @State private var drill: [DrillItem] = []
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
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    content
                }
                .padding(.horizontal, DesignSpacing.screenInset)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) { footer }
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
        VStack(alignment: .leading, spacing: 6) {
            Text("Conjugation")
                .font(themeStore.display(28))
                .foregroundStyle(themeStore.mainText)
            if let word {
                Text(verbatim: [word.word, word.translation].compactMap { $0 }.joined(separator: " — "))
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.secondaryText)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text("Looking up the forms…")
                    .font(themeStore.regular(15))
                    .foregroundStyle(themeStore.secondaryText)
            }
            .padding(.top, 24)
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
                Button(action: status == .normal ? check : next) {
                    Text(status == .normal ? "Check" : "Continue")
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
        let items = tenses.flatMap { tense in
            tense.rows.map { DrillItem(tense: tense.name, person: $0.person, form: $0.form) }
        }
        drill = Array(items.shuffled().prefix(8))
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
        let expected = drill[drillIndex].form
        let typed = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return }
        if QuizAnswerMatching.isExactMatch(typed, expected: expected) {
            status = .correct
            correctCount += 1
            Haptics.quizCorrect(streak: correctCount)
        } else if QuizAnswerMatching.isAlmostMatch(typed, expected: expected) {
            status = .almost
            correctCount += 1
            Haptics.quizAlmost()
        } else {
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
