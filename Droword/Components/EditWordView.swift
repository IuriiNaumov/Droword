import SwiftUI

struct EditWordView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @EnvironmentObject private var store: WordsStore
    @Environment(\.dismiss) private var dismiss

    let word: StoredWord

    @State private var translation: String
    @State private var example: String
    @State private var comment: String
    @State private var type: String
    @State private var selectedTag: String?
    @State private var transcription: String
    @State private var context: String

    init(word: StoredWord) {
        self.word = word
        _translation = State(initialValue: word.translation ?? "")
        _example = State(initialValue: word.example ?? word.examples.first ?? "")
        _comment = State(initialValue: word.comment ?? "")
        _type = State(initialValue: word.type)
        _selectedTag = State(initialValue: word.tag)
        _transcription = State(initialValue: word.transcription ?? "")
        _context = State(initialValue: word.context ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text(word.word)
                        .sheetTitle()

                    labeledField("Translation", text: $translation)
                    labeledField("Example", text: $example)
                    labeledField("Transcription", text: $transcription)
                    labeledField("Type", text: $type)
                    labeledField("Comment", text: $comment)
                    labeledField("Where you met it", text: $context)

                    FormFieldLabel(title: "Tag")
                        .padding(.top, 4)

                    TagsView(
                        selectedTag: $selectedTag,
                        hasSuggestedWords: true,
                        showManagementControls: false,
                        wraps: true
                    )

                    Button {
                        save()
                    } label: {
                        Text("Save")
                            .duo3DStyle(themeStore.mainAccentColor)
                    }
                    .buttonStyle(Duo3DButtonStyle())
                    .padding(.top, 8)
                }
                .padding(20)
            }
            .background(themeStore.appBg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    CloseButton()
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func labeledField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            FormFieldLabel(title: LocalizedStringKey(title))
            FormTextField(title: String(localized: String.LocalizationValue(title)), text: text)
        }
    }

    private func save() {
        Haptics.buttonPress()
        var updated = word
        updated.translation = translation.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let trimmedExample = example.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.example = trimmedExample.nilIfEmpty
        updated.examples = trimmedExample.isEmpty ? [] : [trimmedExample]
        updated.comment = comment.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        updated.type = type.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "word"
            : type.trimmingCharacters(in: .whitespacesAndNewlines)
        updated.tag = selectedTag
        updated.transcription = transcription.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        updated.context = context.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        store.update(updated)
        dismiss()
    }
}

private extension String {
    var nilIfEmpty: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}

#Preview {
    EditWordView(
        word: StoredWord(
            word: "hola",
            type: "interjection",
            translation: "hello",
            example: "¡Hola!",
            fromLanguage: "Español",
            toLanguage: "English"
        )
    )
    .environmentObject(ThemeStore())
    .environmentObject(WordsStore())
}
