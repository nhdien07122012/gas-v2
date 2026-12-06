import SwiftUI
import UIKit

final class GasSlotHostView: UIView {
    var isActiveSlot: Bool = false {
        didSet {
            if isActiveSlot {
                pushSafeAreaInsets()
                onReadyToAttach?(self)
            }
        }
    }

    var onReadyToAttach: ((GasSlotHostView) -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && isActiveSlot {
            pushSafeAreaInsets()
            onReadyToAttach?(self)
        }
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        if isActiveSlot {
            pushSafeAreaInsets()
        }
    }

    private func pushSafeAreaInsets() {
        let insets = safeAreaInsets
        Task { @MainActor in
            GasBridgeController.shared.updateSafeAreaInsets(
                top: insets.top,
                bottom: insets.bottom
            )
        }
    }
}

struct GasWebSlotView: UIViewRepresentable {
    let page: GasWebPage
    let isActive: Bool

    func makeUIView(context: Context) -> GasSlotHostView {
        let host = GasSlotHostView()
        host.backgroundColor = .clear
        host.isActiveSlot = isActive
        host.onReadyToAttach = { [page] slotView in
            Task { @MainActor in
                GasBridgeController.shared.attachWebView(to: slotView, for: page)
            }
        }
        return host
    }

    func updateUIView(_ uiView: GasSlotHostView, context: Context) {
        uiView.onReadyToAttach = { [page] slotView in
            Task { @MainActor in
                GasBridgeController.shared.attachWebView(to: slotView, for: page)
            }
        }
        uiView.isActiveSlot = isActive
        if isActive {
            Task { @MainActor in
                GasBridgeController.shared.attachWebView(to: uiView, for: page)
            }
        }
    }
}

extension UIView {
    func nearestViewController() -> UIViewController? {
        var responder: UIResponder? = self
        while let current = responder {
            if let vc = current as? UIViewController {
                return vc
            }
            responder = current.next
        }
        return nil
    }
}
