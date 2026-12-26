import Combine
import SwiftUI
import UIKit

@MainActor
final class ErrorToast: ObservableObject {
    static let shared = ErrorToast()

    @Published private(set) var message: String?
    weak var themeStore: ThemeStore?

    private var window: UIWindow?
    private var hideTask: Task<Void, Never>?
    private var lastShown: (text: String, at: Date)?

    func show(_ text: String) {
        if let last = lastShown, last.text == text, Date().timeIntervalSince(last.at) < 4, message != nil {
            return
        }
        lastShown = (text, Date())
        attachWindowIfNeeded()
        Haptics.error()
        withAnimation(DesignMotion.toast) { message = text }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(DesignMotion.toast) { self?.message = nil }
        }
    }

    func show(error: Error) {
        guard let text = Self.message(for: error) else { return }
        show(text)
    }

    nonisolated static func message(for error: Error) -> String? {
        if error is CancellationError { return nil }
        if let url = error as? URLError, url.code == .cancelled { return nil }
        if let api = error as? APIError {
            switch api {
            case .noConnection, .timeout:
                return api.errorDescription
            case .serverError(let code, _) where code == 429:
                return api.errorDescription
            case .serverError:
                break
            }
        }
        return String(localized: "Oops! Something went wrong.")
    }

    private func attachWindowIfNeeded() {
        if window?.windowScene != nil { return }
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        let host = UIHostingController(rootView: ErrorToastHost(center: self, themeStore: themeStore ?? ThemeStore()))
        host.view.backgroundColor = .clear
        let overlay = PassThroughWindow(windowScene: scene)
        overlay.windowLevel = .alert + 1
        overlay.backgroundColor = .clear
        overlay.rootViewController = host
        overlay.isHidden = false
        window = overlay
    }
}

private final class PassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === rootViewController?.view ? nil : hit
    }
}

private struct ErrorToastHost: View {
    @ObservedObject var center: ErrorToast
    @ObservedObject var themeStore: ThemeStore

    var body: some View {
        VStack {
            Spacer()
            if let message = center.message {
                AppToastChrome(
                    icon: AppToastType.error.icon,
                    text: message,
                    tint: AppToastType.error.tint(themeStore)
                )
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityAddTraits(.isStaticText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environmentObject(themeStore)
        .environment(\.locale, AppLanguage.locale)
        .allowsHitTesting(false)
        .onChange(of: center.message) { _, new in
            if let new { UIAccessibility.post(notification: .announcement, argument: new) }
        }
    }
}
