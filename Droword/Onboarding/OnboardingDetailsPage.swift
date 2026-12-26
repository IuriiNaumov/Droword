import SwiftUI

struct OnboardingDetailsPage: View {
    @EnvironmentObject private var themeStore: ThemeStore

    @AppStorage(AppStorageKeys.userName) private var userName: String = ""

    @State private var tempName: String = ""

    var body: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 24) {
                OnboardingHeader(
                    title: "What should I call you?",
                    subtitle: "Optional. I'll greet you by name on Home."
                )

                VStack(alignment: .leading, spacing: 8) {
                    FormFieldLabel(title: "Name", counter: "\(tempName.count)/40", counterIsOver: tempName.count > 40)

                    FormTextField(
                        title: String(localized: "Enter your name"),
                        text: $tempName,
                        maxLength: 40,
                        status: tempName.count > 40 ? .wrong : .normal,
                        autocapitalization: .words,
                        disableAutocorrection: true
                    )

                }

            }
            .padding(.horizontal, 10)
            .padding(.top, 54)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(themeStore.appBg)
        .onAppear {
            tempName = userName
        }
        .onChange(of: tempName) { _, newValue in
            if newValue.count <= 40 {
                userName = newValue
            }
        }
    }
}

struct OnboardingDetailsPage_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            OnboardingDetailsPage()
                .environment(\.colorScheme, .light)
            OnboardingDetailsPage()
                .environment(\.colorScheme, .dark)
        }
    }
}
