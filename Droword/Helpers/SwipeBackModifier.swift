import SwiftUI

struct SwipeBackModifier: ViewModifier {
    var isEnabled: Bool = true

    func body(content: Content) -> some View {
        content
            .background(SwipeBackHelper(isEnabled: isEnabled))
    }
}

extension View {
    func enableSwipeBack(_ isEnabled: Bool = true) -> some View {
        modifier(SwipeBackModifier(isEnabled: isEnabled))
    }
}

private struct SwipeBackHelper: UIViewControllerRepresentable {
    let isEnabled: Bool

    func makeUIViewController(context: Context) -> SwipeBackViewController {
        SwipeBackViewController()
    }

    func updateUIViewController(_ uiViewController: SwipeBackViewController, context: Context) {
        uiViewController.isSwipeEnabled = isEnabled
    }
}

private final class SwipeBackViewController: UIViewController {
    var isSwipeEnabled = true {
        didSet { applySwipe() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        navigationController?.interactivePopGestureRecognizer?.delegate = nil
        applySwipe()
    }

    private func applySwipe() {
        guard let navigationController else { return }
        navigationController.interactivePopGestureRecognizer?.isEnabled = isSwipeEnabled
        if #available(iOS 26.0, *) {
            navigationController.interactiveContentPopGestureRecognizer?.isEnabled = isSwipeEnabled
        }
    }
}
