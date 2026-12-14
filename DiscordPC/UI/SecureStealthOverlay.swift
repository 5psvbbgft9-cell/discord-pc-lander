import SwiftUI
import UIKit

/// Hardware-masked overlay container that uses an internal `UITextField` with
/// `isSecureTextEntry = true` so iOS WindowServer marks its canvas layer as
/// DRM-protected secure content.
///
/// Anything rendered inside `SecureStealthOverlay` remains crisp and fully
/// interactive to the user on the iPhone screen, while being completely
/// invisible in iOS screenshots, screen recordings, AirPlay, and ReplayKit /
/// Discord Go Live streams.
struct SecureStealthOverlay<Content: View>: UIViewControllerRepresentable {
    let passThroughTransparent: Bool
    let isProtected: Bool
    @ViewBuilder let content: () -> Content

    init(
        passThroughTransparent: Bool = false,
        isProtected: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.passThroughTransparent = passThroughTransparent
        self.isProtected = isProtected
        self.content = content
    }

    func makeUIViewController(context: Context) -> StealthHostingController<Content> {
        StealthHostingController(
            rootView: content(),
            passThroughTransparent: passThroughTransparent,
            isProtected: isProtected
        )
    }

    func updateUIViewController(_ uiViewController: StealthHostingController<Content>, context: Context) {
        uiViewController.update(
            rootView: content(),
            passThroughTransparent: passThroughTransparent,
            isProtected: isProtected
        )
    }
}

@MainActor
final class StealthContainerView: UIView {
    var passThroughTransparent: Bool = false
    weak var secureCanvas: UIView?
    weak var hostingView: UIView?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden, alpha > 0.01 else {
            return nil
        }
        guard self.point(inside: point, with: event) else {
            return nil
        }

        guard let hit = super.hitTest(point, with: event) else {
            return nil
        }

        guard passThroughTransparent else {
            return hit
        }

        // Empty container or secure canvas background passes through to Discord underneath.
        if hit === self || hit === secureCanvas {
            return nil
        }

        // Concrete UIKit subviews (e.g. UISlider, UISwitch, UITextField) are always interactive.
        if let hostingView, hit !== hostingView {
            return hit
        }

        // SwiftUI buttons/gestures often hit-test directly on `_UIHostingView`.
        // Sample the 1x1 pixel alpha at the tap point so transparent areas pass through
        // while visible SwiftUI controls receive touches cleanly.
        if let hostingView {
            let localPoint = convert(point, to: hostingView)
            return isPixelOpaque(at: localPoint, in: hostingView) ? hit : nil
        }

        return nil
    }

    private func isPixelOpaque(at point: CGPoint, in view: UIView) -> Bool {
        guard view.bounds.contains(point) else { return false }

        var pixel: [UInt8] = [0, 0, 0, 0]
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)

        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo.rawValue
        ) else {
            return true
        }

        context.translateBy(x: -point.x, y: -point.y)
        view.layer.render(in: context)
        return pixel[3] > 2
    }
}

@MainActor
final class StealthHostingController<Content: View>: UIViewController {
    private let containerView = StealthContainerView()
    private let secureField = UITextField(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
    private let hostingController: UIHostingController<Content>
    private var isProtected: Bool

    init(
        rootView: Content,
        passThroughTransparent: Bool,
        isProtected: Bool
    ) {
        self.hostingController = UIHostingController(rootView: rootView)
        self.isProtected = isProtected
        super.init(nibName: nil, bundle: nil)
        self.containerView.passThroughTransparent = passThroughTransparent
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = containerView
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        containerView.backgroundColor = .clear
        containerView.isUserInteractionEnabled = true

        // Materialize UIKit's internal `_UITextLayoutCanvasView` before extracting it.
        secureField.isSecureTextEntry = true
        secureField.isEnabled = false
        secureField.inputView = UIView()
        secureField.backgroundColor = .clear
        secureField.isUserInteractionEnabled = true
        secureField.layoutIfNeeded()

        let secureCanvas = secureField.subviews.first(where: {
            String(describing: type(of: $0)).contains("Canvas")
        }) ?? secureField.subviews.first ?? secureField

        secureField.isSecureTextEntry = isProtected

        if secureCanvas !== secureField {
            secureCanvas.removeFromSuperview()
            secureCanvas.subviews.forEach { $0.removeFromSuperview() }
        }

        secureCanvas.translatesAutoresizingMaskIntoConstraints = false
        secureCanvas.backgroundColor = .clear
        secureCanvas.isUserInteractionEnabled = true

        containerView.addSubview(secureCanvas)
        NSLayoutConstraint.activate([
            secureCanvas.topAnchor.constraint(equalTo: containerView.topAnchor),
            secureCanvas.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            secureCanvas.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            secureCanvas.trailingAnchor.constraint(equalTo: containerView.trailingAnchor)
        ])

        // Proper UIViewController containment so NavigationStack, toolbars, push/pop,
        // trait propagation, and lifecycle callbacks work identically to native sheets.
        addChild(hostingController)
        let hostView = hostingController.view!
        hostView.translatesAutoresizingMaskIntoConstraints = false
        hostView.backgroundColor = .clear
        secureCanvas.addSubview(hostView)

        NSLayoutConstraint.activate([
            hostView.topAnchor.constraint(equalTo: secureCanvas.topAnchor),
            hostView.bottomAnchor.constraint(equalTo: secureCanvas.bottomAnchor),
            hostView.leadingAnchor.constraint(equalTo: secureCanvas.leadingAnchor),
            hostView.trailingAnchor.constraint(equalTo: secureCanvas.trailingAnchor)
        ])
        hostingController.didMove(toParent: self)

        containerView.secureCanvas = secureCanvas
        containerView.hostingView = hostView
    }

    func update(rootView: Content, passThroughTransparent: Bool, isProtected: Bool) {
        self.isProtected = isProtected
        containerView.passThroughTransparent = passThroughTransparent
        secureField.isSecureTextEntry = isProtected
        hostingController.rootView = rootView
    }
}
