import SwiftUI
import UIKit
import WebKit

/// Hosts the user's EXACT original HTML/CSS/JS Hook UI (`lander_hook.js` / `#yex-root`)
/// inside a transparent `WKWebView` wrapped by `SecureStealthOverlay` (hardware DRM layer).
///
/// - On the user's iPhone screen: 100% pixel-identical original Hook UI (`by lander`)
/// - In iOS screenshots, screen recordings, AirPlay, ReplayKit, and Discord Go Live:
///   100% hardware-invisible (only visible to the user)
/// - Touches inside `#yex-root` / floating Hook pills interact natively with the Hook;
///   touches outside pass straight through to Discord underneath via `rectBox`.
struct StealthHookWebView: UIViewRepresentable {
    @ObservedObject var controller: DesktopWebController
    let rectBox: StealthRectBox

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, rectBox: rectBox)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = DesktopWebView.sharedProcessPool
        config.preferences.isFraudulentWebsiteWarningEnabled = false
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let userContent = WKUserContentController()
        let proxy = WeakStealthScriptProxy(delegate: context.coordinator)
        userContent.add(proxy, name: Coordinator.bridgeHandlerName)
        userContent.add(proxy, name: Coordinator.rectsHandlerName)

        if let stealthUIScript = DiscordUpdaterModule.shared.stealthHookUIUserScript() {
            userContent.addUserScript(stealthUIScript)
        }
        config.userContentController = userContent

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsLinkPreview = false
        webView.navigationDelegate = context.coordinator

        context.coordinator.hookWebView = webView

        let blankHTML = """
        <!doctype html>
        <html lang="es">
        <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover" />
        <style>
          html, body {
            margin: 0 !important;
            padding: 0 !important;
            width: 100% !important;
            height: 100% !important;
            background: transparent !important;
            overflow: hidden !important;
            -webkit-user-select: none;
            user-select: none;
          }
        </style>
        </head>
        <body></body>
        </html>
        """
        // Use discord.com baseURL so localStorage shares yex_params_v1 & saved themes directly
        webView.loadHTMLString(blankHTML, baseURL: URL(string: "https://discord.com/"))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.hookWebView = uiView
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stopMeterSync()
        coordinator.rectBox.globalRects = []
        let ucc = uiView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: Coordinator.bridgeHandlerName)
        ucc.removeScriptMessageHandler(forName: Coordinator.rectsHandlerName)
        ucc.removeAllUserScripts()
        uiView.navigationDelegate = nil
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
    }

    private final class WeakStealthScriptProxy: NSObject, WKScriptMessageHandler {
        weak var delegate: WKScriptMessageHandler?
        init(delegate: WKScriptMessageHandler) {
            self.delegate = delegate
        }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            delegate?.userContentController(userContentController, didReceive: message)
        }
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        static let bridgeHandlerName = "stealthHookBridge"
        static let rectsHandlerName = "stealthHookRects"

        let controller: DesktopWebController
        let rectBox: StealthRectBox
        weak var hookWebView: WKWebView?
        private var meterTask: Task<Void, Never>?

        init(controller: DesktopWebController, rectBox: StealthRectBox) {
            self.controller = controller
            self.rectBox = rectBox
            super.init()
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.cancel)
                return
            }
            let lower = url.absoluteString.lowercased()
            if lower == "about:blank" || lower.hasPrefix("about:srcdoc") {
                decisionHandler(.allow)
                return
            }
            // ONLY allow initial loadHTMLString(_, baseURL: "https://discord.com/") while webView.url == nil.
            // Cancel any reload or external/discord.com navigation so Reset (R) NEVER stacks a 2nd Discord app!
            if navigationAction.navigationType == .other,
               url.absoluteString == "https://discord.com/",
               webView.url == nil {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // Pull current live params from main Discord audio engine into Stealth UI
            controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.exportParams ? window.__landerHookBridge.exportParams() : null") { [weak self] raw in
                guard let self, let jsonStr = raw as? String, !jsonStr.isEmpty else { return }
                self.hookWebView?.callAsyncJavaScript(
                    "if(window.__landerImportEngineParams)window.__landerImportEngineParams(rawJson);",
                    arguments: ["rawJson": jsonStr],
                    in: nil,
                    in: .page,
                    completionHandler: nil
                )
            }
            startMeterSync()
        }

        func startMeterSync() {
            stopMeterSync()
            meterTask = Task { @MainActor [weak self] in
                var lastPayload = ""
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled, let self, let hookWV = self.hookWebView else { break }
                    self.controller.evaluateHookJS("window.__landerHookBridge && window.__landerHookBridge.getMeter ? window.__landerHookBridge.getMeter() : null") { raw in
                        guard let jsonStr = raw as? String, !jsonStr.isEmpty, jsonStr != lastPayload else { return }
                        lastPayload = jsonStr
                        hookWV.callAsyncJavaScript(
                            "if(window.__landerUpdateStealthMeter)window.__landerUpdateStealthMeter(rawJson);",
                            arguments: ["rawJson": jsonStr],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                }
            }
        }

        func stopMeterSync() {
            meterTask?.cancel()
            meterTask = nil
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            switch message.name {
            case Self.rectsHandlerName:
                guard let rawRects = message.body as? [[String: Any]],
                      let webView = hookWebView else {
                    return
                }
                let originInWindow = webView.window.map { webView.convert(CGPoint.zero, to: $0) }
                    ?? webView.convert(CGPoint.zero, to: nil)
                var mapped: [CGRect] = []
                mapped.reserveCapacity(rawRects.count)
                for item in rawRects {
                    let x = (item["x"] as? NSNumber)?.doubleValue ?? 0
                    let y = (item["y"] as? NSNumber)?.doubleValue ?? 0
                    let w = (item["w"] as? NSNumber)?.doubleValue ?? 0
                    let h = (item["h"] as? NSNumber)?.doubleValue ?? 0
                    guard w > 4, h > 4 else { continue }
                    mapped.append(CGRect(
                        x: originInWindow.x + CGFloat(x),
                        y: originInWindow.y + CGFloat(y),
                        width: CGFloat(w),
                        height: CGFloat(h)
                    ))
                }
                rectBox.globalRects = mapped

            case Self.bridgeHandlerName:
                guard let payload = message.body as? [String: Any],
                      let data = try? JSONSerialization.data(withJSONObject: payload),
                      let jsonStr = String(data: data, encoding: .utf8) else {
                    return
                }
                controller.forwardStealthHookMessage(jsonStr)

            default:
                break
            }
        }
    }
}
