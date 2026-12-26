import SwiftUI
import UniformTypeIdentifiers

struct DictionarySettingsView: View {
    @EnvironmentObject private var store: WordsStore
    @EnvironmentObject private var languageStore: LanguageStore
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.dismiss) private var dismiss

    @State private var csvFileURL: URL?
    @State private var showImportPicker = false
    @State private var importedCount: Int?
    @State private var importError: String?
    @State private var showClearConfirm = false
    @AppStorage(AppStorageKeys.iCloudSyncEnabled) private var iCloudSyncEnabled = true
    @State private var iCloudStatusNote: String?

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Dictionary")
                    .sheetTitle()

                sectionHeader("Home Screen")

                HomeExtrasToggleList()

                Text("Hide extras you don’t want on Home. Dictionary and lessons stay.")
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.horizontal, 4)
                    .padding(.top, -8)

                sectionHeader("Data")

                VStack(spacing: 0) {
                    settingsRow(icon: "square.and.arrow.up", color: themeStore.iconBlue, title: "Export Words") {
                        exportCSV()
                    }
                    settingsRow(icon: "square.and.arrow.down", color: themeStore.iconGreen, title: "Import Words") {
                        showImportPicker = true
                    }
                    iCloudSyncRow
                }
                .clipShape(RoundedRectangle(cornerRadius: themeStore.cardRadius, style: .continuous))
                .cleanCard(themeStore: themeStore, cornerRadius: themeStore.cardRadius)

                Text("Works with exports from Anki, Quizlet, and any CSV or TXT file. Minimum: a column named \"Word\". Translations will be added automatically if missing. iCloud keeps the dictionary in sync across your devices when enabled.")
                    .font(themeStore.regular(13))
                    .foregroundStyle(themeStore.secondaryText)
                    .padding(.horizontal, 4)
                    .padding(.top, -8)

                Button {
                    guard !store.words.isEmpty else { return }
                    Haptics.warning()
                    showClearConfirm = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Clear dictionary")
                    }
                    .duo3DStyle(themeStore.accentRed)
                }
                .buttonStyle(Duo3DButtonStyle())
                .disabled(store.words.isEmpty)
                .opacity(store.words.isEmpty ? 0.45 : 1)
            }
            .padding(.bottom, 20)
            .padding(.horizontal, DesignSpacing.screenInset)
        }
        .background(themeStore.appBg.ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                SettingsBackButton()
            }
        }
        .navigationBarBackButtonHidden(true)
        .enableSwipeBack()
        .onChange(of: csvFileURL) { _, newURL in
            guard let url = newURL else { return }
            let av = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
               let root = scene.windows.first?.rootViewController {
                var topVC = root
                while let presented = topVC.presentedViewController { topVC = presented }
                if let popover = av.popoverPresentationController {
                    popover.sourceView = topVC.view
                    popover.sourceRect = CGRect(x: topVC.view.bounds.midX, y: topVC.view.bounds.midY, width: 0, height: 0)
                    popover.permittedArrowDirections = []
                }
                topVC.present(av, animated: true)
            }
            csvFileURL = nil
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [.commaSeparatedText, .plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    importCSV(from: url)
                } else {
                    importError = String(localized: "No file selected.")
                }
            case .failure:
                importError = String(localized: "Couldn't open that file.")
            }
        }
        .fullScreenCover(isPresented: dictionaryAlertPresented) {
            dictionaryAlert
                .environmentObject(themeStore)
        }
    }

    private var dictionaryAlertPresented: Binding<Bool> {
        Binding(
            get: { showClearConfirm || importedCount != nil || importError != nil },
            set: { isPresented in
                if !isPresented {
                    showClearConfirm = false
                    importedCount = nil
                    importError = nil
                }
            }
        )
    }

    @ViewBuilder
    private var dictionaryAlert: some View {
        if showClearConfirm {
            CustomAlertView(
                icon: "trash",
                iconColor: themeStore.accentRed,
                title: "Clear dictionary?",
                message: "All words will be deleted and cannot be recovered.",
                primaryButton: .init(title: "Clear all", style: .destructive) {
                    store.clear()
                    showClearConfirm = false
                    Haptics.warning()
                },
                secondaryButton: .init(title: "Cancel", style: .cancel) {
                    showClearConfirm = false
                }
            )
        } else if let count = importedCount {
            CustomAlertView(
                icon: "checkmark.circle",
                iconColor: themeStore.accentGreen,
                title: "Import Complete",
                message: LocalizedStringKey(
                    count == 0
                        ? String(localized: "No new words to import.")
                        : String(localized: "\(count) words imported successfully.")
                ),
                primaryButton: .init(title: "OK", style: .primary) {
                    importedCount = nil
                }
            )
        } else if let importError {
            CustomAlertView(
                icon: "exclamationmark.triangle",
                iconColor: themeStore.accentGold,
                title: "Import failed",
                message: LocalizedStringKey(importError),
                primaryButton: .init(title: "OK", style: .primary) {
                    self.importError = nil
                }
            )
        }
    }

    private func sectionHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(themeStore.bold(18))
            .foregroundStyle(.primary)
    }

    private func settingsRow(icon: String, color: Color = .clear, title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.menuTap()
            action()
        } label: {
            HStack(spacing: 14) {
                MenuSymbol(
                    systemName: icon,
                    color: color == Color.accentRed ? Color.accentRed : nil
                )

                Text(title)
                    .font(themeStore.regular(16))
                    .foregroundStyle(color == Color.accentRed ? Color.accentRed : themeStore.mainText)

                Spacer()

                DisclosureChevron()
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
        }
        .buttonStyle(.plain)
    }

    private var iCloudSyncRow: some View {
        HStack(spacing: 14) {
            MenuSymbol(systemName: "icloud")

            VStack(alignment: .leading, spacing: 2) {
                Text("iCloud Sync")
                    .font(themeStore.regular(16))
                    .foregroundStyle(themeStore.mainText)
                if let iCloudStatusNote {
                    Text(iCloudStatusNote)
                        .font(themeStore.regular(12))
                        .foregroundStyle(themeStore.secondaryText)
                } else if !WordsICloudSync.isAvailable {
                    Text("Sign in to iCloud on this device to enable sync.")
                        .font(themeStore.regular(12))
                        .foregroundStyle(themeStore.secondaryText)
                }
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { iCloudSyncEnabled },
                set: { newValue in
                    Haptics.menuTap()
                    guard WordsICloudSync.isAvailable || !newValue else {
                        iCloudStatusNote = String(localized: "iCloud is unavailable on this device.")
                        return
                    }
                    iCloudSyncEnabled = newValue
                    WordsICloudSync.isEnabled = newValue
                    if newValue {
                        store.flushPendingSave()
                        store.reloadFromDisk(force: true)
                        iCloudStatusNote = String(localized: "Syncing with iCloud…")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            iCloudStatusNote = nil
                        }
                    } else {
                        iCloudStatusNote = nil
                    }
                }
            ))
            .labelsHidden()
            .tint(themeStore.mainAccentColor)
            .disabled(!WordsICloudSync.isAvailable && !iCloudSyncEnabled)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
    }

    private func exportCSV() {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("Droword_Dictionary.csv")
        do {
            try DictionaryCSV.export(store.words).write(to: fileURL, atomically: true, encoding: .utf8)
            csvFileURL = fileURL
        } catch {
            #if DEBUG
            print("Failed to write CSV:", error.localizedDescription)
            #endif
        }
    }

    private func importCSV(from url: URL) {
        guard url.startAccessingSecurityScopedResource() else {
            importError = String(localized: "Couldn't access that file.")
            return
        }
        defer { url.stopAccessingSecurityScopedResource() }

        let content: String
        if let utf8 = try? String(contentsOf: url, encoding: .utf8) {
            content = utf8
        } else if let latin1 = try? String(contentsOf: url, encoding: .isoLatin1) {
            content = latin1
        } else {
            importError = String(localized: "Couldn't read the file. Use UTF-8 CSV or TXT.")
            return
        }

        switch DictionaryCSV.words(
            from: content,
            existing: store.words,
            learningLanguage: languageStore.learningLanguage,
            nativeLanguage: languageStore.nativeLanguage
        ) {
        case .failure(.empty):
            importError = String(localized: "File is empty or has no data rows.")
        case .failure(.noWordColumn):
            importError = String(localized: "Need a column named \"Word\" (or Front / Term).")
        case .success(let words):
            words.forEach { store.add($0) }
            importedCount = words.count
            if !words.isEmpty {
                NotificationCenter.default.post(name: .triggerEnrichment, object: nil)
            }
        }
    }
}

#Preview {
    NavigationStack {
        DictionarySettingsView()
    }
    .environmentObject(WordsStore())
    .environmentObject(LanguageStore())
    .environmentObject(ThemeStore())
}
