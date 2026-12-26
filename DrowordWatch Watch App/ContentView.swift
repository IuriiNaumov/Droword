import SwiftUI
import WatchKit

struct ContentView: View {
    @EnvironmentObject private var store: WatchStore
    @State private var revealed = false

    private let accent = Color(red: 122 / 255, green: 90 / 255, blue: 248 / 255)
    private let green = Color(red: 34 / 255, green: 177 / 255, blue: 95 / 255)
    private let red = Color(red: 242 / 255, green: 72 / 255, blue: 61 / 255)

    var body: some View {
        NavigationStack {
            Group {
                if let card = store.current {
                    cardView(card)
                } else {
                    emptyView
                }
            }
            .navigationTitle("Droword")
        }
    }

    private func cardView(_ card: WatchCard) -> some View {
        ScrollView {
            VStack(spacing: 10) {
                Text("\(store.cards.count) to review")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Text(card.word)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)

                if let transcription = card.transcription {
                    Text(verbatim: "[\(transcription)]")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if revealed {
                    Text(card.translation)
                        .font(.headline)
                        .foregroundStyle(accent)
                        .multilineTextAlignment(.center)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))

                    HStack(spacing: 8) {
                        Button {
                            grade(card, remembered: false)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                        }
                        .tint(red)
                        .accessibilityLabel(Text("Forgot"))

                        Button {
                            grade(card, remembered: true)
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.headline)
                        }
                        .tint(green)
                        .accessibilityLabel(Text("I knew it"))
                    }
                    .buttonStyle(.borderedProminent)
                } else {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) { revealed = true }
                    } label: {
                        Text("Show answer")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(accent)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(green)
                .accessibilityHidden(true)
            Text(store.hasSynced ? "All caught up" : "Open Droword on your iPhone")
                .font(.headline)
                .multilineTextAlignment(.center)
            if store.doneToday > 0 {
                Text("\(store.doneToday) reviewed today")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if store.hasSynced {
                Text("Nothing to review right now")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func grade(_ card: WatchCard, remembered: Bool) {
        WKHaptic.play(remembered ? .success : .retry)
        withAnimation(.easeInOut(duration: 0.2)) {
            revealed = false
            store.grade(card, remembered: remembered)
        }
    }
}

private enum WKHaptic {
    static func play(_ type: WKHapticType) {
        WKInterfaceDevice.current().play(type)
    }
}

#Preview {
    ContentView()
        .environmentObject(WatchStore())
}
