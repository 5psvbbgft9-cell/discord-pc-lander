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
    let hookScale: Double

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, rectBox: rectBox)
    }

    private static let isolatedHookProcessPool = WKProcessPool()

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // v10.10 ANTI-CRASH ISOLATION: NEVER share DesktopWebView.sharedProcessPool!
        // Keeping StealthHookWebView in its own lightweight process prevents Hook UI blur/timers
        // from ever competing with or crashing Discord's WebContent process in a Voice Channel.
        config.processPool = Self.isolatedHookProcessPool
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
        webView.uiDelegate = context.coordinator

        context.coordinator.hookWebView = webView

        // v10.23 ANTI-JETSAM VRAM DIET: on 4 GB iPhones, disable full-screen transparent backdrop-filter
        // blur inside StealthHookWebView (saves ~20-35 MB of live IOSurface VRAM while Hook UI is open!).
        let lowRamHookCSS = ProcessInfo.processInfo.physicalMemory <= 4_831_838_208
            ? "#yex-root, #yex-root *, .ym-pop, .ym-pill { -webkit-backdrop-filter: none !important; backdrop-filter: none !important; }"
            : ""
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
          \(lowRamHookCSS)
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
        if abs(context.coordinator.lastAppliedHookScale - hookScale) > 0.001 {
            context.coordinator.lastAppliedHookScale = hookScale
            let js = String(format: "if(typeof window.__landerSetHookScale==='function')window.__landerSetHookScale(%.3f);", hookScale)
            uiView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stopMeterSync()
        coordinator.rectBox.globalRects = []
        DiscordNativeAudioStreamer.shared.onTrackPicked = nil
        DiscordNativeAudioStreamer.shared.onPickerStatus = nil
        let ucc = uiView.configuration.userContentController
        ucc.removeScriptMessageHandler(forName: Coordinator.bridgeHandlerName)
        ucc.removeScriptMessageHandler(forName: Coordinator.rectsHandlerName)
        ucc.removeAllUserScripts()
        uiView.navigationDelegate = nil
        uiView.uiDelegate = nil
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
        URLCache.shared.removeAllCachedResponses()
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
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        static let bridgeHandlerName = "stealthHookBridge"
        static let rectsHandlerName = "stealthHookRects"

        let controller: DesktopWebController
        let rectBox: StealthRectBox
        weak var hookWebView: WKWebView?
        private var meterTask: Task<Void, Never>?
        private var didCommitInitialLoad: Bool = false
        var lastAppliedHookScale: Double = -1.0

        init(controller: DesktopWebController, rectBox: StealthRectBox) {
            self.controller = controller
            self.rectBox = rectBox
            super.init()
        }

        private func topViewControllerForAlert() -> UIViewController? {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            let keyWin = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow }) ?? scenes.first?.windows.first
            var top = keyWin?.rootViewController
            while let presented = top?.presentedViewController {
                top = presented
            }
            return top
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            guard let top = topViewControllerForAlert() else {
                completionHandler()
                return
            }
            let ac = UIAlertController(title: "Audio Hook · Shakaz 510k", message: message, preferredStyle: .alert)
            ac.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
            top.present(ac, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            guard let top = topViewControllerForAlert() else {
                completionHandler(true)
                return
            }
            let ac = UIAlertController(title: "Audio Hook · Shakaz 510k", message: message, preferredStyle: .alert)
            ac.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in completionHandler(false) })
            ac.addAction(UIAlertAction(title: "Confirmar", style: .destructive) { _ in completionHandler(true) })
            top.present(ac, animated: true)
        }

        func webView(
            _ webView: WKWebView,
            requestMediaCapturePermissionFor origin: WKSecurityOrigin,
            initiatedByFrame frame: WKFrameInfo,
            type: WKMediaCaptureType,
            decisionHandler: @escaping (WKPermissionDecision) -> Void
        ) {
            // StealthHookWebView is strictly UI-only; NEVER request or steal iOS mic/camera from Discord!
            decisionHandler(.deny)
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
            if lower == "about:blank" || lower.hasPrefix("about:srcdoc") || lower.hasPrefix("blob:") || lower.hasPrefix("data:") {
                decisionHandler(.allow)
                return
            }
            // Allow the initial loadHTMLString(_, baseURL: "https://discord.com/") unconditionally
            // (webView.url can already be non-nil on iOS 17/18/26 when decidePolicyFor fires).
            // Block any subsequent reload/navigation so Reset (R) NEVER stacks a 2nd Discord page!
            if !didCommitInitialLoad && (lower == "https://discord.com/" || lower == "https://discord.com") {
                decisionHandler(.allow)
                return
            }
            decisionHandler(.cancel)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            didCommitInitialLoad = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            didCommitInitialLoad = true
            let currentHookScale = DiscordPreferences.shared.hookScale
            lastAppliedHookScale = currentHookScale
            // Guarantee #yex-root is expanded, scaled, & visible inside safe viewport bounds (never stuck minimized/killed/offscreen)
            let ensureVisibleJS = String(format: """
            (() => {
                try {
                    try { localStorage.setItem('yex_min_col', '0'); } catch (_) {}
                    if (document.documentElement) {
                        document.documentElement.classList.remove('lander-hook-hidden', 'lander-hook-stealth');
                    }
                    const root = document.getElementById('yex-root');
                    if (root) {
                        root.classList.remove('ym-min');
                        root.style.display = 'flex';
                        root.style.visibility = 'visible';
                        root.style.opacity = '1';
                    }
                    if (typeof window.__landerSetHookScale === 'function') {
                        window.__landerSetHookScale(%.3f);
                        setTimeout(() => window.__landerSetHookScale(%.3f), 120);
                        setTimeout(() => window.__landerSetHookScale(%.3f), 380);
                    }
                    if (typeof window.__landerReportStealthRects === 'function') {
                        window.__landerReportStealthRects();
                        setTimeout(window.__landerReportStealthRects, 120);
                        setTimeout(window.__landerReportStealthRects, 400);
                    }
                } catch (_) {}
            })();
            """, currentHookScale, currentHookScale, currentHookScale)
            webView.evaluateJavaScript(ensureVisibleJS, completionHandler: nil)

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
            // Re-sync any already-picked native 100MB+ tracks into #mp3Name / #mp3Name2 when Hook reopens
            for slot in [1, 2] {
                if let info = DiscordNativeAudioStreamer.shared.trackInfo(slot: slot) {
                    notifyStealthTrackPicked(info)
                }
            }
            bindNativeAudioPickerCallbacks()
            startMeterSync()
        }

        private func bindNativeAudioPickerCallbacks() {
            DiscordNativeAudioStreamer.shared.onTrackPicked = { [weak self] info in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.notifyStealthTrackPicked(info)
                    let payload: [String: Any] = [
                        "action": "nativeAudioReady",
                        "slot": info.slot,
                        "name": info.fileName,
                        "sizeBytes": info.fileSizeBytes,
                        "duration": info.durationSeconds,
                        "mode": info.isWebFallback ? "webFallback" : "pcm"
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: payload),
                       let jsonStr = String(data: data, encoding: .utf8) {
                        self.controller.forwardStealthHookMessage(jsonStr)
                    }
                }
            }
            DiscordNativeAudioStreamer.shared.onPickerStatus = { [weak self] slot, msg in
                Task { @MainActor [weak self] in
                    guard let self, msg != "cancel", let hookWV = self.hookWebView else { return }
                    hookWV.callAsyncJavaScript(
                        "if(window.__landerOnNativeAudioStatus)window.__landerOnNativeAudioStatus(slot,msg);",
                        arguments: ["slot": slot, "msg": msg],
                        in: nil,
                        in: .page,
                        completionHandler: nil
                    )
                }
            }
        }

        private func notifyStealthTrackPicked(_ info: DiscordNativeAudioStreamer.PickedTrackInfo) {
            guard let hookWV = hookWebView else { return }
            let sizeMB = Double(info.fileSizeBytes) / (1024.0 * 1024.0)
            hookWV.callAsyncJavaScript(
                "if(window.__landerOnNativeAudioPicked)window.__landerOnNativeAudioPicked(slot,name,sizeMB,dur);",
                arguments: [
                    "slot": info.slot,
                    "name": info.fileName,
                    "sizeMB": sizeMB,
                    "dur": info.durationSeconds
                ],
                in: nil,
                in: .page,
                completionHandler: nil
            )
        }

        func startMeterSync() {
            stopMeterSync()
            meterTask = Task { @MainActor [weak self] in
                var lastPayload = ""
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled, let self, let hookWV = self.hookWebView else { break }
                    // Save CPU/IPC/RAM while Hook UI is hidden or Go Live screen sharing is active
                    if hookWV.isHidden || !DiscordPreferences.shared.hookVisible || self.controller.isScreenSharing {
                        continue
                    }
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
                guard let payload = message.body as? [String: Any] else {
                    return
                }
                let action = payload["action"] as? String
                if action == "closeStealthUI" {
                    DiscordPreferences.shared.hookVisible = false
                    return
                }
                if action == "pickNativeAudio" {
                    let slot = (payload["slot"] as? NSNumber)?.intValue ?? 1
                    bindNativeAudioPickerCallbacks()
                    DiscordNativeAudioStreamer.shared.presentPicker(slot: slot)
                    return
                }
                if action == "stopMp3" {
                    DiscordNativeAudioStreamer.shared.stopStreaming(slot: 1)
                } else if action == "stopMp32" {
                    DiscordNativeAudioStreamer.shared.stopStreaming(slot: 2)
                }
                let ackKey = (action == "mp3Chunk") ? (payload["ackKey"] as? String) : nil
                let jsonStr: String? = autoreleasepool {
                    guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
                        return nil
                    }
                    return String(data: data, encoding: .utf8)
                }
                guard let jsonStr else {
                    if let ackKey, let hookWV = hookWebView {
                        hookWV.callAsyncJavaScript(
                            "if(window.__landerOnMp3ChunkAck)window.__landerOnMp3ChunkAck(k);",
                            arguments: ["k": ackKey],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                    return
                }
                if let ackKey {
                    controller.forwardStealthHookMessage(jsonStr) { [weak self] in
                        guard let hookWV = self?.hookWebView else { return }
                        hookWV.callAsyncJavaScript(
                            "if(window.__landerOnMp3ChunkAck)window.__landerOnMp3ChunkAck(k);",
                            arguments: ["k": ackKey],
                            in: nil,
                            in: .page,
                            completionHandler: nil
                        )
                    }
                } else {
                    controller.forwardStealthHookMessage(jsonStr)
                }

            default:
                break
            }
        }
    }
}
