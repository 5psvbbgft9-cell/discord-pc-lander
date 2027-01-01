import SwiftUI
import UIKit

/// PreferenceKey collecting global-coordinate frames of interactive SwiftUI controls
/// inside a pass-through `SecureStealthOverlay`, eliminating per-touch `CALayer.render(in:)`
/// allocations and keeping RAM/CPU overhead at zero during Discord interaction.
struct StealthInteractiveRectsKey: PreferenceKey {
    static var defaultValue: [CGRect] = []

    static func reduce(value: inout [CGRect], nextValue: () -> [CGRect]) {
        value.append(contentsOf: nextValue())
    }
}

extension View {
    /// Marks this view's bounding box (accounting for any active `.offset(...)` translation)
    /// as an interactive hit-test target inside a pass-through `SecureStealthOverlay`.
    func stealthInteractiveHitArea(offset: CGSize = .zero) -> some View {
        background(
            GeometryReader { geo in
                let frame = geo.frame(in: .global).offsetBy(dx: offset.width, dy: offset.height)
                Color.clear.preference(key: StealthInteractiveRectsKey.self, value: [frame])
            }
        )
    }
}

@MainActor
final class StealthRectBox {
    var globalRects: [CGRect] = []
}

private struct StealthRootWrapper<Content: View>: View {
    let content: Content
    let rectBox: StealthRectBox
    let useExternalRects: Bool

    var body: some View {
        if useExternalRects {
            content
        } else {
            content
                .onPreferenceChange(StealthInteractiveRectsKey.self) { rects in
                    rectBox.globalRects = rects
                }
        }
    }
}

/// Hardware-level stealth overlay backed by an internal `UITextField(isSecureTextEntry: true)`
/// layout canvas (`_UITextLayoutCanvasView`). iOS WindowServer marks its canvas layer as
/// DRM-protected secure content.
///
/// Anything rendered inside `SecureStealthOverlay` remains crisp and fully
/// interactive to the user on the iPhone screen, while being completely
/// invisible in iOS screenshots, screen recordings, AirPlay, and ReplayKit /
/// Discord Go Live streams.
struct SecureStealthOverlay<Content: View>: UIViewControllerRepresentable {
    let passThroughTransparent: Bool
    let isProtected: Bool
    let clipAllHitsToRects: Bool
    let externalRectBox: StealthRectBox?
    @ViewBuilder let content: () -> Content

    init(
        passThroughTransparent: Bool = false,
        isProtected: Bool = true,
        clipAllHitsToRects: Bool = false,
        externalRectBox: StealthRectBox? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.passThroughTransparent = passThroughTransparent
        self.isProtected = isProtected
        self.clipAllHitsToRects = clipAllHitsToRects
        self.externalRectBox = externalRectBox
        self.content = content
    }

    func makeUIViewController(context: Context) -> StealthHostingController<Content> {
        StealthHostingController(
            rootView: content(),
            passThroughTransparent: passThroughTransparent,
            isProtected: isProtected,
            clipAllHitsToRects: clipAllHitsToRects,
            externalRectBox: externalRectBox
        )
    }

    func updateUIViewController(_ uiViewController: StealthHostingController<Content>, context: Context) {
        uiViewController.update(
            rootView: content(),
            passThroughTransparent: passThroughTransparent,
            isProtected: isProtected,
            clipAllHitsToRects: clipAllHitsToRects
        )
    }
}

@MainActor
final class StealthContainerView: UIView {
    var passThroughTransparent: Bool = false
    var clipAllHitsToRects: Bool = false
    weak var secureCanvas: UIView?
    weak var hostingView: UIView?
    weak var rectBox: StealthRectBox?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden, alpha > 0.01 else {
            return nil
        }
        guard self.point(inside: point, with: event) else {
            return nil
        }

        if passThroughTransparent && clipAllHitsToRects {
            let globalPoint = window.map { convert(point, to: $0) } ?? convert(point, to: nil)
            guard let rects = rectBox?.globalRects, !rects.isEmpty else {
                return nil
            }
            let hitInsideTracked = rects.contains { $0.insetBy(dx: -4, dy: -4).contains(globalPoint) }
            guard hitInsideTracked else {
                return nil
            }
            return super.hitTest(point, with: event)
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

        // Zero-allocation global CGRect hit-testing against registered SwiftUI controls.
        let globalPoint = window.map { convert(point, to: $0) } ?? convert(point, to: nil)
        if let rects = rectBox?.globalRects, !rects.isEmpty {
            return rects.contains(where: { $0.insetBy(dx: -6, dy: -6).contains(globalPoint) }) ? hit : nil
        }

        return nil
    }
}

@MainActor
final class StealthHostingController<Content: View>: UIViewController {
    private let containerView = StealthContainerView()
    private let secureField = UITextField(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
    private let rectBox: StealthRectBox
    private let useExternalRects: Bool
    private let hostingController: UIHostingController<StealthRootWrapper<Content>>
    private var isProtected: Bool

    init(
        rootView: Content,
        passThroughTransparent: Bool,
        isProtected: Bool,
        clipAllHitsToRects: Bool = false,
        externalRectBox: StealthRectBox? = nil
    ) {
        let activeBox = externalRectBox ?? StealthRectBox()
        self.rectBox = activeBox
        self.useExternalRects = (externalRectBox != nil)
        self.hostingController = UIHostingController(
            rootView: StealthRootWrapper(
                content: rootView,
                rectBox: activeBox,
                useExternalRects: externalRectBox != nil
            )
        )
        self.isProtected = isProtected
        super.init(nibName: nil, bundle: nil)
        self.containerView.passThroughTransparent = passThroughTransparent
        self.containerView.clipAllHitsToRects = clipAllHitsToRects
        self.containerView.rectBox = activeBox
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

    func update(
        rootView: Content,
        passThroughTransparent: Bool,
        isProtected: Bool,
        clipAllHitsToRects: Bool
    ) {
        if self.isProtected != isProtected {
            self.isProtected = isProtected
            secureField.isSecureTextEntry = isProtected
        }
        containerView.passThroughTransparent = passThroughTransparent
        containerView.clipAllHitsToRects = clipAllHitsToRects
        hostingController.rootView = StealthRootWrapper(
            content: rootView,
            rectBox: rectBox,
            useExternalRects: useExternalRects
        )
    }
}
