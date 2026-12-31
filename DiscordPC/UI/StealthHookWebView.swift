import SwiftUI
import UIKit
import WebKit

/// Hosts the user's EXACT original HTML/CSS/JS Hook UI (`lander_hook.js` / `#yex-root`)
/// inside a transparent `WKWebView` wrapped by `SecureStealthOverlay` (hardware DRM layer).
///
/// v10.36 STABILITY & PERFORMANCE:
/// - Persists warm across open/close toggles (never tears down & reloads 706 KB JS on toggle)
/// - Full `webViewWebContentProcessDidTerminate` auto-recovery with backoff
/// - `didReceiveMemoryWarningNotification` guard pauses meter polling & trims caches
/// - Non-overlapping 220 ms (~4.5 Hz) meter sync paused whenever hidden, backgrounded, or streaming
struct StealthHookWebView: UIViewRepresentable {
    let controller: DesktopWebController
    let rectBox: StealthRectBox
    let hookScale: Double
    let isVisible: Bool
    let openNonce: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller, rectBox: rectBox)
    }

    private static let isolatedHookProcessPool = WKProcessPool()

    static func makeBlankHTML() -> String {
        // v10.36 ANTI-JETSAM VRAM DIET: disable live backdrop-filter blur inside the full-screen
        // transparent StealthHookWebView (saves ~25-40 MB of Metal IOSurface VRAM on 4 GB iPhones!).
        let lowRamHookCSS = "#yex-root, #yex-root *, .ym-pop, .ym-pill, .lvst { -webkit-backdrop-filter: none !important; backdrop-filter: none !important; }"
        return """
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
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // Keep StealthHookWebView in its own lightweight process so Hook UI never competes with
        // or destabilizes Discord's main WebContent process in a Voice Channel.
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
        webView.isHidden = !isVisible

        context.coordinator.hookWebView = webView
        context.coordinator.isVisibleState = isVisible
        context.coordinator.lastHandledOpenNonce = openNonce
        context.coordinator.installMemoryObserver()

        // Use discord.com baseURL so localStorage shares yex_params_v1 & saved themes directly
        webView.loadHTMLString(Self.makeBlankHTML(), baseURL: URL(string: "https://discord.com/"))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.hookWebView = uiView
        context.coordinator.setVisible(isVisible, openNonce: openNonce, in: uiView)
        if abs(context.coordinator.lastAppliedHookScale - hookScale) > 0.001 {
            context.coordinator.lastAppliedHookScale = hookScale
            let js = String(format: "if(typeof window.__landerSetHookScale==='function')window.__landerSetHookScale(%.3f);", hookScale)
            uiView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.teardown()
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
        private var crashRecoveryTask: Task<Void, Never>?
        private var memoryWarningObserver: NSObjectProtocol?
        private var orientationObserver: NSObjectProtocol?
        private var lastRawRects: [[String: Any]] = []
        private var didCommitInitialLoad: Bool = false
        private var isMeterInFlight: Bool = false
        private var memoryWarningPauseUntil: CFAbsoluteTime = 0
        private var consecutiveCrashCount: Int = 0
        private var lastCrashAt: CFAbsoluteTime = 0
        var isVisibleState: Bool = false
        var lastAppliedHookScale: Double = -1.0
        var lastHandledOpenNonce: Int = -1
        private var isHookMinimized: Bool = false

        init(controller: DesktopWebController, rectBox: StealthRectBox) {
            self.controller = controller
            self.rectBox = rectBox
            super.init()
        }

        func installMemoryObserver() {
            if memoryWarningObserver == nil {
                memoryWarningObserver = NotificationCenter.default.addObserver(
                    forName: UIApplication.didReceiveMemoryWarningNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.memoryWarningPauseUntil = CFAbsoluteTimeGetCurrent() + 3.0
                        URLCache.shared.removeAllCachedResponses()
                    }
                }
            }
            if orientationObserver == nil {
                orientationObserver = NotificationCenter.default.addObserver(
                    forName: UIDevice.orientationDidChangeNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, self.isVisibleState else { return }
                        self.remapStoredRects()
                        self.requestForcedRectReport()
                        for delay in [0.15, 0.45, 0.85] {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                                guard let self, self.isVisibleState else { return }
                                self.remapStoredRects()
                                self.requestForcedRectReport()
                            }
                        }
                    }
                }
            }
        }

        private func remapStoredRects() {
            guard isVisibleState, let webView = hookWebView, !webView.isHidden, !lastRawRects.isEmpty else { return }
            let originInWindow = webView.window.map { webView.convert(CGPoint.zero, to: $0) }
                ?? webView.convert(CGPoint.zero, to: nil)
            var mapped: [CGRect] = []
            mapped.reserveCapacity(lastRawRects.count)
            for item in lastRawRects {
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
        }

        private func requestForcedRectReport() {
            guard let webView = hookWebView, !webView.isHidden else { return }
            let js = "try{if(window.__landerResetStealthRectCache)window.__landerResetStealthRectCache();if(window.__landerApplyHookScaleAll)window.__landerApplyHookScaleAll(true);else if(window.__landerReportStealthRects)window.__landerReportStealthRects(true);}catch(_){}"
            webView.evaluateJavaScript(js, completionHandler: nil)
        }

        func teardown() {
            stopMeterSync()
            crashRecoveryTask?.cancel()
            crashRecoveryTask = nil
            if let obs = memoryWarningObserver {
                NotificationCenter.default.removeObserver(obs)
                memoryWarningObserver = nil
            }
            if let oObs = orientationObserver {
                NotificationCenter.default.removeObserver(oObs)
                orientationObserver = nil
            }
        }

        func setVisible(_ visible: Bool, openNonce: Int, in webView: WKWebView) {
            let changed = (isVisibleState != visible)
            let explicitOpen = visible && (openNonce != lastHandledOpenNonce)
            if visible {
                lastHandledOpenNonce = openNonce
            }
            isVisibleState = visible
            if webView.isHidden == visible {
                webView.isHidden = !visible
            }
            guard changed || explicitOpen else { return }

            if !visible {
                rectBox.globalRects = []
                stopMeterSync()
                webView.evaluateJavaScript("window.__landerStealthVisible=false;", completionHandler: nil)
                return
            }

            // v12.14: Preserve minimized pill (.ym-min) when returning from DC #2 -> DC #1!
            // Only remove .ym-min and run full engine param sync when the user explicitly opens Hook.
            let currentHookScale = DiscordPreferences.shared.hookScale
            lastAppliedHookScale = currentHookScale
            let expandFlag = explicitOpen ? "true" : "false"
            if explicitOpen {
                isHookMinimized = false
            }
            let revealJS = String(format: """
            (() => {
                try {
                    window.__landerStealthVisible = true;
                    if (document.documentElement) {
                        document.documentElement.classList.remove('lander-hook-hidden', 'lander-hook-stealth');
                    }
                    const root = document.getElementById('yex-root');
                    if (root) {
                        if (%@) {
                            root.classList.remove('ym-min');
                            try { localStorage.setItem('yex_min_col', '0'); } catch (_) {}
                        }
                        root.style.display = 'flex';
                        root.style.visibility = 'visible';
                        root.style.opacity = '1';
                    }
                    if (typeof window.__landerSetHookScale === 'function') {
                        window.__landerSetHookScale(%.3f);
                    }
                    if (typeof window.__landerResetStealthRectCache === 'function') {
                        window.__landerResetStealthRectCache();
                    }
                    if (typeof window.__landerReportStealthRects === 'function') {
                        window.__landerReportStealthRects(true);
                    }
                } catch (_) {}
            })();
            """, expandFlag, currentHookScale)
            remapStoredRects()
            webView.evaluateJavaScript(revealJS, completionHandler: nil)
            if explicitOpen {
                syncEngineParamsIntoStealth()
            }
            startMeterSync()
        }

        private func syncEngineParamsIntoStealth() {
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
            // Allow the initial (or post-crash recovery) loadHTMLString(_, baseURL: "https://discord.com/")
            // while blocking any subsequent accidental navigation so Reset (R) NEVER stacks a 2nd Discord page!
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
            isMeterInFlight = false
            let currentHookScale = DiscordPreferences.shared.hookScale
            lastAppliedHookScale = currentHookScale
            let visFlag = isVisibleState ? "true" : "false"
            let ensureVisibleJS = String(format: """
            (() => {
                try {
                    window.__landerStealthVisible = %@;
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
                        setTimeout(() => window.__landerSetHookScale(%.3f), 140);
                    }
                    if (window.__landerStealthVisible && typeof window.__landerReportStealthRects === 'function') {
                        window.__landerReportStealthRects();
                        setTimeout(window.__landerReportStealthRects, 140);
                        setTimeout(window.__landerReportStealthRects, 420);
                    }
                    if (typeof window.__landerMountRealMeterV123 === 'function') {
                        window.__landerMountRealMeterV123();
                    }
                } catch (_) {}
            })();
            """, visFlag, currentHookScale, currentHookScale)
            webView.evaluateJavaScript(Self.realMeterInstallerJS(), completionHandler: nil)
            webView.evaluateJavaScript(ensureVisibleJS, completionHandler: nil)

            syncEngineParamsIntoStealth()

            // Re-sync any already-picked native 100MB+ tracks into #mp3Name / #mp3Name2
            for slot in [1, 2] {
                if let info = DiscordNativeAudioStreamer.shared.trackInfo(slot: slot) {
                    notifyStealthTrackPicked(info)
                }
            }
            bindNativeAudioPickerCallbacks()
            if isVisibleState {
                startMeterSync()
            } else {
                rectBox.globalRects = []
                stopMeterSync()
            }
        }

        private static func realMeterInstallerJS() -> String {
            return #"""
            (() => {
                "use strict";
                if (window.__landerMountRealMeterV123) return;

                let peakHoldDb = -60.0;
                let peakHoldAt = 0;

                function injectMeterCSS() {
                    if (document.getElementById("lander-real-meter-css")) return;
                    const st = document.createElement("style");
                    st.id = "lander-real-meter-css";
                    st.textContent = `
                        #lander-real-meter {
                            margin: 5px 8px 6px 8px;
                            padding: 8px 10px 7px 10px;
                            border-radius: 12px;
                            background: linear-gradient(180deg, rgba(16, 20, 29, 0.96), rgba(9, 12, 18, 0.96));
                            border: 1px solid rgba(255, 255, 255, 0.11);
                            box-shadow: 0 6px 20px rgba(0, 0, 0, 0.42);
                            font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", sans-serif;
                            color: #eef2ff;
                            box-sizing: border-box;
                            flex-shrink: 0;
                            user-select: none;
                            -webkit-user-select: none;
                        }
                        #yex-root.ym-min #lander-real-meter,
                        #yex-root.ym-min #lander-over0-bar {
                            display: none !important;
                        }
                        #lander-real-meter .lrm-top {
                            display: flex;
                            align-items: center;
                            justify-content: space-between;
                            gap: 6px;
                            margin-bottom: 5px;
                        }
                        #lander-real-meter .lrm-pill {
                            display: inline-flex;
                            align-items: center;
                            gap: 6px;
                            padding: 3px 8px;
                            border-radius: 999px;
                            font-size: 9.5px;
                            font-weight: 800;
                            letter-spacing: 0.45px;
                            text-transform: uppercase;
                            background: rgba(239, 68, 68, 0.16);
                            border: 1px solid rgba(239, 68, 68, 0.48);
                            color: #fca5a5;
                            white-space: nowrap;
                        }
                        #lander-real-meter .lrm-pill.live {
                            background: rgba(34, 197, 94, 0.18);
                            border-color: rgba(34, 197, 94, 0.58);
                            color: #86efac;
                        }
                        #lander-real-meter .lrm-pill.wait {
                            background: rgba(245, 158, 11, 0.18);
                            border-color: rgba(245, 158, 11, 0.55);
                            color: #fde68a;
                        }
                        #lander-real-meter .lrm-dot {
                            width: 6px;
                            height: 6px;
                            border-radius: 50%;
                            background: currentColor;
                            box-shadow: 0 0 8px currentColor;
                        }
                        #lander-real-meter .lrm-chips {
                            display: flex;
                            align-items: center;
                            gap: 4px;
                        }
                        #lander-real-meter .lrm-chip {
                            padding: 2px 6px;
                            border-radius: 6px;
                            font-size: 8.5px;
                            font-weight: 800;
                            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                            background: rgba(255, 255, 255, 0.06);
                            border: 1px solid rgba(255, 255, 255, 0.10);
                            color: rgba(226, 232, 240, 0.72);
                        }
                        #lander-real-meter .lrm-chip.ok {
                            background: rgba(56, 189, 248, 0.16);
                            border-color: rgba(56, 189, 248, 0.45);
                            color: #7dd3fc;
                        }
                        #lander-real-meter .lrm-rst {
                            cursor: pointer;
                            padding: 2px 6px;
                            border-radius: 6px;
                            font-size: 8.5px;
                            font-weight: 800;
                            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                            background: rgba(255, 255, 255, 0.08);
                            border: 1px solid rgba(255, 255, 255, 0.14);
                            color: #e2e8f0;
                        }
                        #lander-real-meter .lrm-nums {
                            display: flex;
                            align-items: baseline;
                            justify-content: space-between;
                            gap: 8px;
                            margin-bottom: 5px;
                            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                        }
                        #lander-real-meter .lrm-tx {
                            font-size: 16px;
                            font-weight: 900;
                            letter-spacing: -0.3px;
                            color: #f8fafc;
                            font-variant-numeric: tabular-nums;
                        }
                        #lander-real-meter .lrm-tx.over {
                            color: #38bdf8;
                            text-shadow: 0 0 12px rgba(56, 189, 248, 0.45);
                        }
                        #lander-real-meter .lrm-sub {
                            font-size: 9px;
                            font-weight: 700;
                            color: rgba(148, 163, 184, 0.92);
                            font-variant-numeric: tabular-nums;
                            text-align: right;
                            overflow: hidden;
                            text-overflow: ellipsis;
                            white-space: nowrap;
                            max-width: 66%;
                        }
                        #lander-real-meter .lrm-track {
                            position: relative;
                            height: 11px;
                            border-radius: 999px;
                            background: rgba(255, 255, 255, 0.07);
                            border: 1px solid rgba(255, 255, 255, 0.09);
                            overflow: hidden;
                        }
                        #lander-real-meter .lrm-fill-lo {
                            position: absolute;
                            top: 0; left: 0; bottom: 0;
                            width: 0%;
                            background: linear-gradient(90deg, #16a34a 0%, #22c55e 72%, #eab308 100%);
                            transition: width 70ms linear;
                        }
                        #lander-real-meter .lrm-fill-hi {
                            position: absolute;
                            top: 0; left: 66.67%; bottom: 0;
                            width: 0%;
                            background: linear-gradient(90deg, #f59e0b 0%, #38bdf8 55%, #c084fc 100%);
                            box-shadow: 0 0 12px rgba(56, 189, 248, 0.55);
                            transition: width 70ms linear;
                        }
                        #lander-real-meter .lrm-zero {
                            position: absolute;
                            top: 0; bottom: 0;
                            left: 66.67%;
                            width: 2px;
                            background: #ffffff;
                            box-shadow: 0 0 6px rgba(255, 255, 255, 0.9);
                            z-index: 3;
                        }
                        #lander-real-meter .lrm-pk {
                            position: absolute;
                            top: 0; bottom: 0;
                            left: 0%;
                            width: 2px;
                            background: #38bdf8;
                            z-index: 4;
                            opacity: 0;
                            transition: left 80ms linear;
                        }
                        #lander-real-meter .lrm-scale {
                            display: flex;
                            justify-content: space-between;
                            margin-top: 4px;
                            font-size: 8.5px;
                            font-weight: 700;
                            font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
                            color: rgba(148, 163, 184, 0.78);
                        }
                        #lander-real-meter .lrm-scale .z {
                            color: #ffffff;
                            font-weight: 900;
                        }
                        #lander-real-meter .lrm-scale .ov {
                            color: #38bdf8;
                        }
                        .lander-legacy-hidden {
                            display: none !important;
                        }
                    `;
                    (document.head || document.documentElement).appendChild(st);
                }

                function hideLegacyMeterAndButtons() {
                    const root = document.getElementById("yex-root");
                    if (!root) return;
                    const oldMeter = document.getElementById("micLevelMeter");
                    if (oldMeter) oldMeter.classList.add("lander-legacy-hidden");
                    const oldOver0 = document.getElementById("lander-over0-bar");
                    if (oldOver0) oldOver0.classList.add("lander-legacy-hidden");
                    const nodes = root.querySelectorAll("button, div, span, p");
                    for (let i = 0; i < nodes.length; i++) {
                        const el = nodes[i];
                        if (!el || el.id === "lander-real-meter") continue;
                        if (el.closest("#lander-real-meter, .ym-hdr, .ym-pill, .ym-acts, .ym-pbtns")) continue;
                        const txt = (el.textContent || "").trim();
                        if (!txt || txt.length > 260) continue;
                        const isLegacyBtn = el.tagName === "BUTTON" && (/Probar\s+Native\s+UDP/i.test(txt) || /sin\s+romper\s+VC/i.test(txt));
                        const isLegacyWarn = (
                            (/L[IÍ]MITE\s+WEBKIT/i.test(txt) || /Side-tap:/i.test(txt) || /Fallback:\s*ws_close/i.test(txt) || /DAVE-SAFE/i.test(txt)) &&
                            el.children.length <= 4
                        );
                        const isLegacyScale = (
                            txt.indexOf("-60") !== -1 && txt.indexOf("0 dB") !== -1 && (txt.indexOf("+12") !== -1 || txt.indexOf("OPUS +") !== -1) &&
                            el.children.length <= 16
                        );
                        if (isLegacyBtn || isLegacyWarn || isLegacyScale) {
                            el.classList.add("lander-legacy-hidden");
                        }
                    }
                }

                function placeMeterAfterHeader(root, box) {
                    const hdr = root.querySelector(".ym-hdr");
                    if (hdr && hdr.parentNode) {
                        if (box.previousElementSibling !== hdr) {
                            hdr.parentNode.insertBefore(box, hdr.nextSibling);
                        }
                        return true;
                    }
                    const body = root.querySelector(".ym-body, .ym-main");
                    if (body && body.parentNode) {
                        if (box.nextElementSibling !== body) {
                            body.parentNode.insertBefore(box, body);
                        }
                        return true;
                    }
                    if (!box.parentNode) {
                        root.appendChild(box);
                    }
                    return false;
                }

                function ensureMinClearOfTopPills(rEl) {
                    if (!rEl) return;
                    try {
                        const pill = rEl.querySelector(".ym-pill");
                        if (pill && !pill.__landerTapReopen) {
                            pill.__landerTapReopen = true;
                            pill.addEventListener("click", (ev) => {
                                if (ev && ev.target && ev.target.closest && ev.target.closest("button")) return;
                                const exp = rEl.querySelector("#ym-p-exp");
                                if (exp && typeof exp.click === "function") exp.click();
                            });
                        }
                        if (rEl.classList && rEl.classList.contains("ym-min")) {
                            const curTop = parseFloat(rEl.style.top);
                            const curLeft = parseFloat(rEl.style.left);
                            const rect = (typeof rEl.getBoundingClientRect === "function") ? rEl.getBoundingClientRect() : null;
                            const topPx = isFinite(curTop) ? curTop : (rect ? rect.top : 0);
                            const leftPx = isFinite(curLeft) ? curLeft : (rect ? rect.left : 0);
                            // Keep minimized pill clear of top-left DC 1 / +DC 2 switcher (zIndex 9998 at y:8..48, x:8..210)
                            if (topPx < 58 && leftPx < 225) {
                                rEl.style.top = "60px";
                                if (typeof window.__landerResetStealthRectCache === "function") {
                                    window.__landerResetStealthRectCache();
                                }
                                if (typeof window.__landerReportStealthRects === "function") {
                                    window.__landerReportStealthRects(true);
                                }
                            }
                        }
                    } catch (_) {}
                }

                function mountRealMeter() {
                    injectMeterCSS();
                    const root = document.getElementById("yex-root");
                    if (!root) return;
                    hideLegacyMeterAndButtons();
                    let box = document.getElementById("lander-real-meter");
                    if (box) {
                        placeMeterAfterHeader(root, box);
                        ensureMinClearOfTopPills(root);
                        return;
                    }

                    box = document.createElement("div");
                    box.id = "lander-real-meter";
                    box.innerHTML = `
                        <div class="lrm-top">
                            <span class="lrm-pill" id="lrm-pill"><span class="lrm-dot"></span><span id="lrm-status">LIMITADO 0 dB</span></span>
                            <div class="lrm-chips">
                                <span class="lrm-chip ok">510k</span>
                                <span class="lrm-chip" id="lrm-dave">DAVE</span>
                                <button type="button" class="lrm-rst" id="lrm-rst">RST</button>
                            </div>
                        </div>
                        <div class="lrm-nums">
                            <span class="lrm-tx" id="lrm-tx">-inf dB</span>
                            <span class="lrm-sub" id="lrm-sub">PEAK -inf dB · TX 0</span>
                        </div>
                        <div class="lrm-track">
                            <div class="lrm-fill-lo" id="lrm-lo"></div>
                            <div class="lrm-fill-hi" id="lrm-hi"></div>
                            <div class="lrm-zero"></div>
                            <div class="lrm-pk" id="lrm-pk"></div>
                        </div>
                        <div class="lrm-scale">
                            <span>-60</span><span>-24</span><span>-6</span><span class="z">0 dB</span><span class="ov">+12</span><span class="ov">+24</span><span class="ov">+30</span>
                        </div>
                    `;

                    // Always place BELOW .ym-hdr ("by lander" + minimize/close buttons), NEVER above .ym-pill!
                    placeMeterAfterHeader(root, box);
                    ensureMinClearOfTopPills(root);

                    const rstBtn = document.getElementById("lrm-rst");
                    if (rstBtn) {
                        rstBtn.addEventListener("click", (e) => {
                            e.stopPropagation();
                            peakHoldDb = -60.0;
                            peakHoldAt = 0;
                            window.__landerNativeVoiceFallback = false;
                            window.__landerNativeVoiceFallbackAt = 0;
                            window.__landerLiveTxPeakDb = -80;
                            window.__landerLiveTxRmsDb = -80;
                            window.__landerLiveTxPeakAt = 0;
                            if (window.__landerShakazTapStats) {
                                window.__landerShakazTapStats.peakF32 = 0;
                                window.__landerShakazTapStats.peakDb = -80;
                                window.__landerShakazTapStats.peakAt = 0;
                            }
                        });
                    }

                    if (!root.__landerLegacyObs) {
                        root.__landerLegacyObs = true;
                        const reportMinState = () => {
                            try {
                                const minNow = root.classList.contains("ym-min");
                                if (root.__landerLastMinSent !== minNow) {
                                    root.__landerLastMinSent = minNow;
                                    const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.stealthHookBridge;
                                    if (h) h.postMessage({ action: "minimizedState", minimized: minNow });
                                }
                            } catch (_) {}
                        };
                        reportMinState();
                        setTimeout(() => {
                            hideLegacyMeterAndButtons();
                            const cur = document.getElementById("lander-real-meter");
                            if (cur) placeMeterAfterHeader(root, cur);
                            ensureMinClearOfTopPills(root);
                            reportMinState();
                        }, 550);
                        // v12.14: Observe ONLY #yex-root class changes (NEVER subtree+style, which re-scanned
                        // the entire Hook DOM with querySelectorAll on every meter bar width frame!).
                        const obs = new MutationObserver(() => {
                            ensureMinClearOfTopPills(root);
                            reportMinState();
                        });
                        obs.observe(root, { attributes: true, attributeFilter: ["class"] });
                    }
                }

                window.__landerMountRealMeterV123 = mountRealMeter;

                function readFiniteNum() {
                    for (let i = 0; i < arguments.length; i++) {
                        const v = arguments[i];
                        if (typeof v === "number" && isFinite(v) && v > -79.5) return v;
                    }
                    return -60.0;
                }

                window.__landerUpdateRealMeterV123 = function (nativeJson, nativeReady, nativeActive, hookMeterJson, nativeDiag) {
                    mountRealMeter();
                    const pill = document.getElementById("lrm-pill");
                    const stEl = document.getElementById("lrm-status");
                    const daveEl = document.getElementById("lrm-dave");
                    const txEl = document.getElementById("lrm-tx");
                    const subEl = document.getElementById("lrm-sub");
                    const loEl = document.getElementById("lrm-lo");
                    const hiEl = document.getElementById("lrm-hi");
                    const pkEl = document.getElementById("lrm-pk");
                    if (!pill || !txEl || !loEl || !hiEl) return;

                    let n = {};
                    try { n = JSON.parse(nativeJson || "{}"); } catch (_) {}
                    let h = {};
                    try { h = JSON.parse(hookMeterJson || "{}"); } catch (_) {}

                    const isLiveUDP = Boolean(nativeReady);
                    const isConnecting = !isLiveUDP && Boolean(nativeActive);
                    const daveReady = Boolean(n.daveReady);
                    const txPkts = Number(n.txPackets || 0);
                    const rxPkts = Number(n.rxPackets || 0);

                    // 100% HONEST REAL WIRE LEVEL:
                    // - On Shakaz UDP v8: real Float32 peak measured in Rust right before opus_encode_float -> UDP (up to +30.1 dBFS).
                    // - On WebKit: reads Hook's live `txDb` (or `shakazPeakDb`) and clamps honestly at 0.0 dBFS because WebKit clips >0 dB!
                    const rawNativeDb = readFiniteNum(n.txPeakDb);
                    const rawHookDb = readFiniteNum(h.txDb, h.shakazPeakDb, h.db, h.rmsDb);
                    const realDb = isLiveUDP
                        ? Math.max(-60.0, Math.min(30.1, rawNativeDb))
                        : Math.max(-60.0, Math.min(0.0, rawHookDb));

                    const now = Date.now();
                    if (realDb >= peakHoldDb || (now - peakHoldAt) > 1600) {
                        peakHoldDb = realDb;
                        peakHoldAt = now;
                    }

                    pill.className = "lrm-pill" + (isLiveUDP ? " live" : (isConnecting ? " wait" : ""));
                    if (stEl) {
                        stEl.textContent = isLiveUDP
                            ? "SHAKAZ UDP · SIN LÍMITE"
                            : (isConnecting ? "CONECTANDO SHAKAZ..." : "LIMITADO 0 dB · WEBKIT");
                    }
                    if (daveEl) {
                        daveEl.className = "lrm-chip" + (daveReady ? " ok" : "");
                        daveEl.textContent = daveReady ? "DAVE OK" : "DAVE";
                    }

                    const fmtDb = (v) => (v <= -59.5) ? "-inf dB" : ((v > 0.05 ? "+" : "") + v.toFixed(1) + " dB");
                    const fmtPk = (v) => (v <= -59.5) ? "-inf" : ((v > 0.05 ? "+" : "") + v.toFixed(1));

                    const overZero = isLiveUDP && realDb > 0.2;
                    txEl.className = "lrm-tx" + (overZero ? " over" : "");
                    txEl.textContent = fmtDb(realDb);
                    if (subEl) {
                        const diagStr = String(nativeDiag || h.nativeFallback || n.lastError || "").trim();
                        if (isLiveUDP) {
                            subEl.textContent = "PEAK " + fmtPk(peakHoldDb) + " dB · TX " + txPkts + " / RX " + rxPkts;
                        } else if (diagStr) {
                            subEl.textContent = "PK " + fmtPk(peakHoldDb) + " · " + diagStr.slice(0, 28);
                        } else {
                            subEl.textContent = "PEAK " + fmtPk(peakHoldDb) + " dB · TECHO 0.0 dB";
                        }
                    }

                    // Scale: -60..0 dB = 0%..66.67%; 0..+30 dB = 66.67%..100% (ONLY lit if isLiveUDP!)
                    const loPct = Math.max(0, Math.min(66.67, ((Math.min(0, realDb) + 60.0) / 60.0) * 66.67));
                    const hiPct = (isLiveUDP && realDb > 0) ? Math.max(0, Math.min(33.33, (realDb / 30.0) * 33.33)) : 0;
                    loEl.style.width = loPct.toFixed(1) + "%";
                    hiEl.style.width = hiPct.toFixed(1) + "%";

                    if (pkEl) {
                        const pkPos = Math.max(0, Math.min(99.2, ((peakHoldDb + 60.0) / 90.0) * 100.0));
                        pkEl.style.left = pkPos.toFixed(1) + "%";
                        pkEl.style.opacity = (peakHoldDb > -58.0) ? "0.95" : "0";
                    }
                };

                setTimeout(mountRealMeter, 120);
                setTimeout(mountRealMeter, 500);
                setTimeout(mountRealMeter, 1200);
            })();
            """#
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            LanderOTAUpdater.shared.recordWebProcessCrash()
            stopMeterSync()
            isMeterInFlight = false
            didCommitInitialLoad = false
            rectBox.globalRects = []
            URLCache.shared.removeAllCachedResponses()

            let now = CFAbsoluteTimeGetCurrent()
            if now - lastCrashAt < 12.0 {
                consecutiveCrashCount = min(6, consecutiveCrashCount + 1)
            } else {
                consecutiveCrashCount = 1
            }
            lastCrashAt = now
            let delayNs = UInt64(min(3.0, 0.45 * Double(consecutiveCrashCount)) * 1_000_000_000)

            crashRecoveryTask?.cancel()
            crashRecoveryTask = Task { @MainActor [weak self, weak webView] in
                try? await Task.sleep(nanoseconds: delayNs)
                guard !Task.isCancelled, let self, let wv = webView, wv === self.hookWebView else { return }
                self.didCommitInitialLoad = false
                wv.loadHTMLString(StealthHookWebView.makeBlankHTML(), baseURL: URL(string: "https://discord.com/"))
            }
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
            guard isVisibleState else { return }
            meterTask = Task { @MainActor [weak self] in
                var lastPayload = ""
                var lastRealKey = ""
                while !Task.isCancelled {
                    // v12.28 4GB RAM Turbo: 650ms active / 1400ms minimized, and skip JS bridge entirely when idle outside VC!
                    let sleepNs: UInt64 = (self?.isHookMinimized == true) ? 1_400_000_000 : 650_000_000
                    try? await Task.sleep(nanoseconds: sleepNs)
                    guard !Task.isCancelled, let self, let hookWV = self.hookWebView else { break }
                    let nativeActive = DiscordNativeVoiceEngine.shared.isActive
                    let voiceCallActive = DiscordVoiceModule.shared.isCallActive
                    let hasMp3Loaded = DiscordNativeAudioStreamer.shared.hasLoadedTrack(slot: 1)
                        || DiscordNativeAudioStreamer.shared.hasLoadedTrack(slot: 2)
                    if !self.isVisibleState
                        || self.isHookMinimized
                        || hookWV.isHidden
                        || !DiscordPreferences.shared.hookVisible
                        || self.controller.isDualDCBackground
                        || self.controller.isScreenSharing
                        || UIApplication.shared.applicationState != .active
                        || CFAbsoluteTimeGetCurrent() < self.memoryWarningPauseUntil
                        || self.isMeterInFlight
                        || (!nativeActive && !voiceCallActive && !hasMp3Loaded) {
                        continue
                    }
                    self.isMeterInFlight = true
                    let nativeStats = DiscordNativeVoiceEngine.shared.statsJSON()
                    let nativeReady = DiscordNativeVoiceEngine.shared.isTransportReady
                    let nativeErr = DiscordNativeVoiceEngine.shared.liveLastError
                    let nativeStage = DiscordNativeVoiceEngine.shared.liveStage
                    let nativeDiag = !nativeErr.isEmpty ? nativeErr : (nativeActive && !nativeReady ? nativeStage : "")
                    let probeExpr = "(()=>{var s=(window.__landerHookBridge&&window.__landerHookBridge.getMeter)?window.__landerHookBridge.getMeter():null;var fb=(window.__landerNativeVoiceStats&&window.__landerNativeVoiceStats.fallbackReason)||'';if(!s)return JSON.stringify({nativeFallback:fb});if(!fb)return s;try{var o=JSON.parse(s);o.nativeFallback=fb;return JSON.stringify(o);}catch(_){return s;}})()"
                    self.controller.evaluateHookJS(probeExpr) { [weak self] raw in
                        guard let self else { return }
                        self.isMeterInFlight = false
                        guard self.isVisibleState,
                              let currentHookWV = self.hookWebView,
                              !currentHookWV.isHidden else { return }
                        let jsonStr = (raw as? String) ?? "{}"
                        let realKey = "\(nativeReady)|\(nativeActive)|\(nativeDiag)|\(nativeStats)|\(jsonStr)"
                        if realKey != lastRealKey {
                            lastRealKey = realKey
                            currentHookWV.callAsyncJavaScript(
                                "if(window.__landerUpdateRealMeterV123)window.__landerUpdateRealMeterV123(nJson,nReady,nAct,hJson,nDiag);",
                                arguments: [
                                    "nJson": nativeStats,
                                    "nReady": nativeReady,
                                    "nAct": nativeActive,
                                    "hJson": jsonStr,
                                    "nDiag": nativeDiag
                                ],
                                in: nil,
                                in: .page,
                                completionHandler: nil
                            )
                        }
                        if !jsonStr.isEmpty && jsonStr != "{}" && jsonStr != lastPayload {
                            lastPayload = jsonStr
                            currentHookWV.callAsyncJavaScript(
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
        }

        func stopMeterSync() {
            meterTask?.cancel()
            meterTask = nil
            isMeterInFlight = false
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            switch message.name {
            case Self.rectsHandlerName:
                guard isVisibleState,
                      let rawRects = message.body as? [[String: Any]],
                      let webView = hookWebView,
                      !webView.isHidden else {
                    if !isVisibleState { rectBox.globalRects = [] }
                    return
                }
                lastRawRects = rawRects
                remapStoredRects()

            case Self.bridgeHandlerName:
                guard let payload = message.body as? [String: Any] else {
                    return
                }
                let action = payload["action"] as? String
                if action == "closeStealthUI" {
                    DiscordPreferences.shared.hookVisible = false
                    return
                }
                if action == "minimizedState" {
                    isHookMinimized = (payload["minimized"] as? Bool) ?? false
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
