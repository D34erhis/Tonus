import Accessibility
import SwiftUI
import TonusCore
import UIKit

/// Zeigt Mitteilungen und Fehler in einem eigenen Fenster, damit sie auch über geöffneten Blättern erscheinen.
@MainActor
final class OverlayPresenter {
    private var window: UIWindow?

    func install(for app: AppModel) {
        guard window == nil, let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first else { return }
        let window = PassthroughWindow(windowScene: scene)
        window.windowLevel = .statusBar - 1
        let host = UIHostingController(rootView: OverlayContent().environment(app))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.isHidden = false
        self.window = window
    }

    /// Lässt alle Berührungen durch, die nicht einem Hinweisdialog gelten.
    private final class PassthroughWindow: UIWindow {
        override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
            guard rootViewController?.presentedViewController != nil else { return nil }
            return super.hitTest(point, with: event)
        }
    }
}

private struct OverlayContent: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        @Bindable var app = app
        ToastView(toast: $app.toast)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .alert(item: $app.problem) { Alert(title: Text($0.title), message: Text($0.message), dismissButton: .default(Text("OK"))) }
            .preferredColorScheme(app.settings.appearance.scheme)
    }
}

private struct ToastView: View {
    @Binding var toast: Toast?

    var body: some View {
        ZStack {
            if let toast {
                Text(toast.text)
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Palette.onInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Palette.ink, in: .rect(cornerRadius: 22, style: .continuous))
                    .padding(.horizontal, Space.page)
                    .padding(.bottom, 76)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: toast) {
                        AccessibilityNotification.Announcement(toast.text).post()
                        try? await Task.sleep(for: .seconds(2.4))
                        if !Task.isCancelled { self.toast = nil }
                    }
            }
        }
        .animation(.snappy, value: toast)
    }
}
